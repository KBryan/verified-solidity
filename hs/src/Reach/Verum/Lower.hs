{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE NoOverloadedStrings #-}

-- | Lowering of a parsed @.verum@ module to @.rsh@ source text.
--
-- The output keeps every construct on the line it was written on, so errors
-- and verification failures point at the @.verum@ line. Every operation is
-- printed in full parentheses, so JavaScript's precedence never applies.
--
-- The safety rules of the language are enforced here:
--
-- * every protocol starts with @setOptions({ verifyArithmetic: true })@ and
--   no program can switch it off;
-- * annotations lower only to value-level @is(v, T)@, which Reach documents
--   as a negative position (a refinement there is an assert); the output
--   never contains @assume@, and never a refinement inside a function type;
-- * @init@, @commit@ and @exit@ are inserted from the protocol's structure:
--   a consensus block (the braces after @publishes@, @pays@ or @call@) ends
--   with @commit()@ unless it ends with @next@;
-- * names are never reassigned or shadowed, and functions do not recurse.
module Reach.Verum.Lower
  ( lowerModule
  )
where

import Control.Monad
import Control.Monad.State.Strict
import qualified Data.IntMap.Strict as IM
import Data.List (intercalate, intersperse)
import qualified Data.Set as S
import Numeric (showHex)
import Reach.Verum.Syntax

data LS = LS
  { ls_lines :: IM.IntMap String
  , ls_cur :: Int
  , ls_scopes :: [S.Set String]
  , ls_ctors :: S.Set String
  , ls_refined :: S.Set String -- type aliases that contain a refinement
  , ls_types :: S.Set String -- types declared in this module
  , ls_match :: Int -- counter for match temporaries
  }

type L = StateT LS (Either VerumError)

lowerModule :: Module -> Either VerumError (IM.IntMap String)
lowerModule (Module vp v is) =
  ls_lines <$> execStateT go (LS IM.empty 1 [S.empty] S.empty S.empty S.empty 0)
  where
    go = do
      at vp
      txt $ "'reach " <> v <> "';"
      mapM_ topItem is

--- Output

txt :: String -> L ()
txt s = modify $ \o -> o {ls_lines = IM.insertWith (\new old -> old <> new) (ls_cur o) s (ls_lines o)}

-- | Move the cursor to a line. It only moves forward, so text that the
-- lowering reorders stays in source order on the current line.
goto :: Int -> L ()
goto n = modify $ \o -> o {ls_cur = max (ls_cur o) n}

at :: Pos -> L ()
at = goto . p_line

failAt :: Pos -> String -> L a
failAt (Pos l c) m = lift $ Left $ VerumError l (Just c) m

commaSep :: (a -> L ()) -> [a] -> L ()
commaSep f = sequence_ . intersperse (txt ", ") . map f

jsStr :: String -> String
jsStr s = "\"" <> concatMap esc s <> "\""
  where
    esc = \case
      '"' -> "\\\""
      '\\' -> "\\\\"
      '\n' -> "\\n"
      '\t' -> "\\t"
      c
        | c < ' ' || c == '\DEL' || c == '\x2028' || c == '\x2029' ->
          -- Never copy a raw control or line-separator character: JavaScript
          -- may read it as a line break, which would move later lines.
          "\\u" <> pad4 (showHex (fromEnum c) "")
        | otherwise -> [c]
    pad4 h = replicate (4 - length h) '0' <> h

--- Scopes

withScope :: L a -> L a
withScope act = do
  modify $ \o -> o {ls_scopes = S.empty : ls_scopes o}
  r <- act
  modify $ \o -> o {ls_scopes = drop 1 (ls_scopes o)}
  return r

bind :: Pos -> String -> L ()
bind p x = do
  when (x == "reveal") $
    failAt p "`reveal` is built in (it lowers to `declassify`) and may not be redefined"
  ss <- gets ls_scopes
  when (any (S.member x) ss) $
    failAt p $ "`" <> x <> "` is already bound: Verum does not allow shadowing; choose another name"
  modify $ \o -> case ls_scopes o of
    s : r -> o {ls_scopes = S.insert x s : r}
    [] -> o {ls_scopes = [S.singleton x]}

bindPat :: Pos -> Pat -> L ()
bindPat p = \case
  PName x -> bind p x
  PWild -> return ()
  PTuple ps -> mapM_ (bindPat p) ps
  PRec xs -> mapM_ (bind p) xs

--- Module items

topItem :: Item -> L ()
topItem it@(Item p k) = case k of
  IImportList s xs -> do
    at p
    mapM_ (bind p) xs
    txt $ "import { " <> intercalate ", " xs <> " } from " <> jsStr s <> ";"
  IImportAs s x -> do
    at p
    bind p x
    txt $ "import * as " <> x <> " from " <> jsStr s <> ";"
  ILet {} -> item Pure True it
  IFn ex f ps r b -> fnItem True ex p f ps r b
  IType ex t d -> typeItem ex p t d
  IInterface ex n fs cp -> do
    at p
    bind p n
    txt $ expo ex <> "const " <> n <> " = {"
    fields fs
    at cp
    txt " };"
  IProtocol n ds ss cp -> protocol p n ds ss cp
  IExpr _ -> item Pure True it
  _ -> failAt p "protocol steps belong inside a `protocol` block"

expo :: Bool -> String
expo ex = if ex then "export " else ""

typeItem :: Bool -> Pos -> String -> TypeDef -> L ()
typeItem ex p t d = do
  at p
  bind p t
  modify $ \o -> o {ls_types = S.insert t (ls_types o)}
  case d of
    TDAlias ty -> do
      r <- refinedType ty
      when r $ modify $ \o -> o {ls_refined = S.insert t (ls_refined o)}
      txt $ expo ex <> "const " <> t <> " = "
      pType ty
      txt ";"
    TDData vs -> do
      txt $ expo ex <> "const " <> t <> " = Data({ "
      commaSep variant vs
      txt " });"
      forM_ vs $ \(vp, c, pl) -> do
        ctors <- gets ls_ctors
        when (S.member c ctors) $ failAt vp $ "constructor `" <> c <> "` is already defined in this module"
        bind vp c
        modify $ \o -> o {ls_ctors = S.insert c (ls_ctors o)}
        txt $ " " <> expo ex <> "const " <> c <> " = " <> t <> "." <> c <> (case pl of PNone -> "()"; _ -> "") <> ";"
  where
    variant (vp, c, pl) = do
      txt $ c <> ": "
      case pl of
        PNone -> txt "Null"
        PType ty -> noRefine vp "a constructor payload" ty >> pType ty
        PlRec fs -> do
          mapM_ (noRefine vp "a constructor payload" . snd) fs
          pType (Type vp (TRec fs))

-- | Built-in Reach types: none of them is refined.
builtinTypes :: [String]
builtinTypes =
  [ "UInt"
  , "UInt256"
  , "Bool"
  , "Address"
  , "Null"
  , "Bytes"
  , "BytesDyn"
  , "StringDyn"
  , "Digest"
  , "Token"
  , "Contract"
  , "Array"
  , "Tuple"
  , "Object"
  , "Struct"
  , "Data"
  , "Maybe"
  , "Either"
  ]

-- | Might a type contain a refinement, directly or through an alias? A type
-- Verum cannot see (imported, or bound by `let`) might, so it counts as
-- refined.
refinedType :: Type -> L Bool
refinedType (Type _ t) = case t of
  TRefine {} -> return True
  TName n as -> do
    rs <- gets ls_refined
    ts <- gets ls_types
    xs <- forM as $ \case
      TAType ty -> refinedType ty
      TANum _ -> return False
    let opaque = not (n `elem` builtinTypes || S.member n ts)
    return $ S.member n rs || opaque || or xs
  TUnit -> return False
  TFun ds r -> or <$> mapM refinedType (r : ds)
  TRec fs -> or <$> mapM (refinedType . snd) fs
  TTuple ts -> or <$> mapM refinedType ts

-- | Refinements are proved only where Reach asserts them: in value-level
-- `is`. Anywhere else (an interface, a function type, a payload) Reach would
-- assume them, so they are refused.
noRefine :: Pos -> String -> Type -> L ()
noRefine p what ty = do
  r <- refinedType ty
  when r $
    failAt p $
      "a refinement type may not appear in " <> what
        <> ": Reach would assume it rather than prove it; check the value with `check` where it is received."
        <> " A type declared outside this module counts as possibly refined here: restate it with `type`"

fields :: [Field] -> L ()
fields fs = forM_ (zip [0 :: Int ..] fs) $ \(i, f) -> do
  when (i > 0) $ txt ","
  case f of
    Field p n ty -> do
      noRefine p "an interface, participant or api field" ty
      at p
      txt $ " " <> n <> ": "
      pType ty
    FInclude p e -> at p >> txt " ..." >> pE e

--- Functions

fnItem :: Bool -> Bool -> Pos -> String -> [Param] -> Maybe Type -> Body -> L ()
fnItem top ex p f ps r b = do
  at p
  when (S.member f (namesBody b)) $
    failAt p $ "`" <> f <> "` calls itself: recursion is not part of Verum; write a `loop` or unroll it"
  when top $
    forM_ ps $ \(Param pp x mt) -> case mt of
      Nothing -> failAt pp $ "parameter `" <> x <> "` of a module-level function needs a type, as in `" <> x <> ": UInt`"
      Just _ -> return ()
  bind p f
  txt $ expo ex <> "const " <> f <> " = "
  lambdaBody ps r b
  txt ";"

-- | @(a$arg, b) => { const a = is(a$arg, T); ...; return is(e, R); }@
lambdaBody :: [Param] -> Maybe Type -> Body -> L ()
lambdaBody ps r b = withScope $ do
  forM_ ps $ \(Param pp x _) -> bind pp x
  txt $ "(" <> intercalate ", " [argName x mt | Param _ x mt <- ps] <> ") => {"
  forM_ ps $ \(Param _ x mt) -> forM_ mt $ \ty -> do
    txt $ " const " <> x <> " = is(" <> x <> "$arg, "
    pType ty
    txt ");"
  let ret e = do
        at (exprPos e)
        txt " return ("
        case r of
          Nothing -> pE e
          Just ty -> txt "is(" >> pE e >> txt ", " >> pType ty >> txt ")"
        txt ");"
  case b of
    BodyExpr e -> ret e >> txt " }"
    BodyBlock (Block is cp) -> do
      tl <- itemsWithTail FnBody is
      case (tl, r) of
        (Just e, _) -> ret e
        (Nothing, Just _) -> failAt cp "a function with a result type must end with an expression"
        (Nothing, Nothing) -> return ()
      at cp
      txt " }"
  where
    argName x = \case
      Nothing -> x
      Just _ -> x <> "$arg"

-- | Lower the items of a function body or an expression block; the last item,
-- when it is an expression, is returned to the caller to print as a value.
itemsWithTail :: Ctx -> [Item] -> L (Maybe Expr)
itemsWithTail c is = case reverse is of
  Item _ (IExpr e) : rest -> mapM_ (item c False) (reverse rest) >> return (Just e)
  Item _ (IIf cnd t (Just e)) : rest
    | pureIf cnd t e -> mapM_ (item c False) (reverse rest) >> return (Just (ifExpr cnd t e))
  _ -> mapM_ (item c False) is >> return Nothing
  where
    pureIf _ t e = isValueBlock t && either (\(Item _ x) -> case x of IIf c' t' (Just e') -> pureIf c' t' e'; _ -> False) isValueBlock e
    isValueBlock (Block xs _) = case reverse xs of
      Item _ (IExpr _) : rest -> all simple rest
      _ -> False
    simple (Item _ x) = case x of
      ILet {} -> True
      IFn {} -> True
      IExpr _ -> True
      _ -> False
    ifExpr cnd t e = Expr (exprPos cnd) (EIf cnd t (either toBlock id e))
    toBlock it@(Item ip x) = case x of
      IIf c' t' (Just e') -> Block [Item ip (IExpr (ifExpr c' t' e'))] ip
      _ -> Block [it] ip

--- Items by context

-- | Where an item appears, which decides what it may be.
data Ctx
  = Pure -- module level, expression blocks
  | FnBody -- the body of a fn or lambda
  | Local -- an `at` or `each` block, a `checking` block
  | Cons -- a consensus block
  | Step -- a protocol body or loop body, between consensus blocks
  deriving (Eq)

-- | An item that is not a protocol step.
item :: Ctx -> Bool -> Item -> L ()
item c top (Item p k) = case k of
  ILet ex pt e -> do
    at p
    txt $ expo ex <> "const " <> pPat pt <> " = "
    pE e
    txt ";"
    bindPat p pt
  IFn ex f ps r b -> fnItem top ex p f ps r b
  IExpr e -> at p >> pStmtExpr e >> txt ";"
  IIf cnd t e -> ifStmt c p cnd t e
  IEach who b | c /= Cons -> localBlock p "each(" who ", () => {" b
  IAt who b | c /= Cons -> at p >> pPostTarget who >> localBlock' ".only(() => {" b
  ITransfer a w | c `elem` [Cons, FnBody] -> do
    at p
    txt "transfer("
    pE a
    txt ").to("
    pE w
    txt ");"
  IMapSet m kx v | c `elem` [Cons, FnBody] -> do
    at p
    pPostTarget m >> txt "[" >> pE kx >> txt "] = " >> pE v >> txt ";"
  IMapDel m kx | c `elem` [Cons, FnBody] -> at p >> txt "delete " >> pPostTarget m >> txt "[" >> pE kx >> txt "];"
  IEach {} -> failAt p "`each` is a step: close the consensus block first"
  IAt {} -> failAt p "`at` is a step: close the consensus block first"
  ITransfer {} -> failAt p "`transfer` may only appear in a consensus block"
  IMapSet {} -> failAt p "a map may only be updated in a consensus block"
  IMapDel {} -> failAt p "a map may only be updated in a consensus block"
  IPublish {} -> stepHere
  IPays {} -> stepHere
  ICall {} -> stepHere
  ILoop {} -> failAt p "`loop` may only appear in a consensus block"
  IReduce {} -> failAt p "`reduce` may only appear in a consensus block"
  INext {} -> failAt p "`next` may only end the last consensus block of a `loop` body or a `reduce` case"
  _ -> failAt p "this declaration may only appear at the top level of a module"
  where
    stepHere = failAt p $ case c of
      Cons -> "a consensus block may not contain another step: close it first (its `}` commits)"
      _ -> "protocol steps (`publishes`, `pays`, `call`) may only appear in a protocol body or a loop body, not inside a branch or a function"

localBlock :: Pos -> String -> Expr -> String -> Block -> L ()
localBlock p pre who post b = do
  at p
  txt pre
  pE who
  localBlock' post b

localBlock' :: String -> Block -> L ()
localBlock' post (Block is cp) = do
  txt post
  -- `at` and `each` blocks are phases, not scopes: their bindings stay
  -- visible in the participant's later blocks, as in Reach.
  mapM_ (item Local False) is
  at cp
  txt " });"

ifStmt :: Ctx -> Pos -> Expr -> Block -> Maybe (Either Item Block) -> L ()
ifStmt c p cnd (Block t tc) e = do
  at p
  txt "if ("
  pE cnd
  txt ") {"
  withScope $ mapM_ (item c False) t
  at tc
  txt " }"
  forM_ e $ \case
    Left (Item q (IIf c2 t2 e2)) -> txt " else " >> ifStmt c q c2 t2 e2
    Left (Item q _) -> failAt q "expected `if` or `{` after `else`"
    Right (Block eb ec) -> do
      txt " else {"
      withScope $ mapM_ (item c False) eb
      at ec
      txt " }"

--- Protocols

protocol :: Pos -> String -> [Decl] -> [Item] -> Pos -> L ()
protocol p n ds ss cp = do
  at p
  bind p n
  txt $ "export const " <> n <> " = Reach.App(() => { setOptions({ verifyArithmetic: true });"
  withScope $ do
    forM_ ds decl
    txt " init();"
    m <- steps StepsTop ss
    case m of
      MStep -> return ()
      MCons -> failAt cp "internal error: protocol ends in consensus"
    at cp
    txt " exit(); });"

decl :: Decl -> L ()
decl = \case
  DParticipant p n fs cp -> named p n "Participant" fs cp
  DApi p n fs cp -> named p n "API" fs cp
  DOptions p e@(Expr _ ek) -> do
    case ek of
      ECall (Expr _ (EName "setOptions")) [AExpr (Expr _ (ERec rs))] ->
        forM_ rs $ \case
          RKV key _
            | key `elem` ["verifyArithmetic", "verifyPerConnector"] ->
              failAt p $ "`" <> key <> "` is fixed by Verum: arithmetic is always verified"
          RKV _ _ -> return ()
          _ -> failAt p "`setOptions` takes a record of `key: value` fields"
      _ -> failAt p "`setOptions` takes one record, as in `setOptions({ connectors: [ETH] })`"
    at p
    txt " "
    pE e
    txt ";"
  where
    named p n ctor fs cp = do
      at p
      bind p n
      txt $ " const " <> n <> " = " <> ctor <> "(" <> jsStr n <> ", {"
      fields fs
      at cp
      txt " });"

data Mode = MStep | MCons
  deriving (Eq)

-- | Where a sequence of steps appears.
data Steps
  = StepsTop -- the protocol body: starts and must end in step mode
  | StepsLoop [String] -- a loop body: starts in consensus, ends with `next`

-- | Lower a sequence of protocol items, tracking whether each runs as a step
-- or in consensus, and inserting @commit()@ where consensus ends.
steps :: Steps -> [Item] -> L Mode
steps sk is0 = go start is0
  where
    start = case sk of
      StepsTop -> MStep
      StepsLoop _ -> MCons
    loopState = case sk of
      StepsLoop st -> Just st
      StepsTop -> Nothing
    go m [] = return m
    go m (it@(Item p k) : rest) = do
      let lastOne = null rest
      case k of
        _
          | isStep k -> do
            -- In a loop body, the first step ends the consensus the body
            -- starts in.
            when (m == MCons) $ do
              at p
              txt " commit();"
            m' <- step (if lastOne then loopState else Nothing) it
            go m' rest
        INext e -> case (loopState, m, lastOne) of
          (Just st, MCons, True) -> nextLoop p st e >> return MCons
          _ -> failAt p "`next` may only end the last consensus block of a `loop` body or a `reduce` case"
        _ -> do
          case m of
            MCons -> consItem it
            MStep -> item Step False it
          go m rest

isStep :: ItemK -> Bool
isStep = \case
  IPublish {} -> True
  IPays {} -> True
  ICall {} -> True
  IAt {} -> True
  IEach {} -> True
  _ -> False

-- | A step. @loopState@ is set when the step is the last item of a loop body,
-- where its consensus block must end with @next@.
step :: Maybe [String] -> Item -> L Mode
step loopState (Item p k) = case k of
  IAt who b -> at p >> pPostTarget who >> localBlock' ".only(() => {" b >> return MStep
  IEach who b -> localBlock p "each(" who ", () => {" b >> return MStep
  IPublish who as cl mb -> do
    at p
    pPostTarget who
    txt $ ".publish(" <> intercalate ", " as <> ")"
    clauses Nothing cl
    txt ";"
    consensus mb
  IPays who amt cl mb -> do
    at p
    pPostTarget who
    txt ".pay("
    pE amt
    txt ")"
    clauses Nothing cl
    txt ";"
    consensus mb
  ICall f ps cl kn mb -> do
    at p
    txt $ "const [[" <> intercalate ", " ps <> "], " <> kn <> "] = call("
    pE f
    txt ")"
    clauses (Just ps) cl
    txt ";"
    mapM_ (bind p) ps
    bind p kn
    consensus mb
  _ -> failAt p "internal error: not a step"
  where
    consensus = \case
      Nothing -> txt " commit();" >> return MStep
      Just (Block is cp) -> do
        endsNext <- consBlock loopState is
        case endsNext of
          True -> return MCons
          False -> at cp >> txt " commit();" >> return MStep

-- | The clauses of a step. @checking@ is Reach's @.check@, which is both
-- assumed for honest participants and required by the contract, for
-- @publishes@ and for @call@ alike. For @call@, the check and the payment are
-- functions of the call's arguments, and there is no @within@ (Reach's
-- @call@ has no @.timeout@).
clauses :: Maybe [String] -> Clauses -> L ()
clauses call (Clauses ch pay w) = do
  forM_ ch $ \(Block is cp) -> do
    txt $ case call of
      Nothing -> ".check(() => {"
      Just ps -> ".check((" <> intercalate ", " ps <> ") => {"
    withScope $ mapM_ (item Local False) is
    at cp
    txt " })"
  forM_ pay $ \e -> case call of
    Nothing -> txt ".pay(" >> pE e >> txt ")"
    Just ps -> txt (".pay((" <> intercalate ", " ps <> ") => ") >> pE e >> txt ")"
  forM_ w $ \(t, h) -> do
    when (call /= Nothing) $
      failAt (exprPos t) "`call` has no `within`: an API call waits until it is made"
    txt ".timeout("
    pE t
    txt ", () => "
    case h of
      ElseExpr e -> pE e
      ElseBlock (Block is bp) -> do
        -- A timeout block is steps, like a protocol body: it starts and
        -- ends in step mode, and it ends the program, as `closeTo` does
        -- (Reach continues a timeout block like the enclosing function).
        txt "{"
        m <- withScope $ steps StepsTop is
        case m of
          MStep -> return ()
          MCons -> failAt bp "internal error: timeout block ends in consensus"
        at bp
        txt " exit(); }"
    txt ")"

-- | The items of a consensus block; True when it ends with @next@ (allowed
-- only when @loopState@ is set).
consBlock :: Maybe [String] -> [Item] -> L Bool
consBlock loopState is = do
  let (body, lst) = case reverse is of
        Item q (INext e) : r -> (reverse r, Just (q, e))
        _ -> (is, Nothing)
  mapM_ consItem body
  case (lst, loopState) of
    (Nothing, _) -> return False
    (Just (q, e), Just st) -> nextLoop q st e >> return True
    (Just (q, _), Nothing) ->
      failAt q "`next` may only end the last consensus block of a `loop` body or a `reduce` case"

consItem :: Item -> L ()
consItem it@(Item p k) = case k of
  ILoop st invs cnd (Block b cp) -> do
    at p
    case st of
      [(x, e)] -> txt ("var " <> x <> " = ") >> pE e
      _ -> txt ("var [" <> intercalate ", " (map fst st) <> "] = [") >> commaSep (pE . snd) st >> txt "]"
    txt ";"
    mapM_ (bind p . fst) st
    forM_ invs $ \as -> txt " invariant(" >> commaSep pE as >> txt ");"
    txt " while ("
    pE cnd
    txt ") {"
    m <- withScope $ steps (StepsLoop (map fst st)) b
    when (m /= MCons) $
      failAt cp "a `loop` body must end with `next` in its last consensus block"
    at cp
    txt " }"
  IReduce st invs cnd hs tmo cp -> do
    at p
    txt $ "const [" <> intercalate ", " (map fst st) <> "] = parallelReduce(["
    commaSep (pE . snd) st
    txt "])"
    mapM_ (bind p . fst) st
    forM_ invs $ \as -> txt ".invariant(" >> commaSep pE as >> txt ")"
    txt ".while("
    pE cnd
    txt ")"
    forM_ hs $ handler (map fst st)
    forM_ tmo $ reduceTimeout (map fst st)
    at cp
    txt ";"
  _ -> item Cons False it

-- | @on api A.f(ps) checking { c } paying e as k { body; next s }@ is
-- @.api_(A.f, (ps) => { c; return [e, (k) => { body; return [s]; }]; })@.
handler :: [String] -> Handler -> L ()
handler st (HCase p who loc pp as mw (Clauses ch pay w) (Block is cp)) = do
  -- @on P { local } publishes xs when e paying e2 { body; next s }@ is
  -- @.case(P, (() => { local; return { msg: xs, when: e }; }),
  --   ((xs) => e2), ((xs) => { body; return [s]; }))@.
  -- A @check@ in the body is required of whoever publishes; the verifier
  -- must prove an honest P meets it whenever its @when@ holds, so nothing
  -- about P's input is assumed.
  at p
  forM_ w $ \(t, _) -> failAt (exprPos t) withinMsg
  forM_ ch $ \(Block _ cp') ->
    failAt cp' "a `reduce` case has no `checking`: write its `check`s first in the case's block, where they are required of whoever publishes"
  txt ".case("
  pE who
  txt ", (() => {"
  withScope $ do
    forM_ loc $ \(Block ls lp) -> do
      forM_ ls $ \l@(Item q lk) -> case lk of
        IAt {} -> failAt q localStepMsg
        IEach {} -> failAt q localStepMsg
        _ -> item Local False l
      at lp
    at pp
    txt " return {"
    let fs =
          [txt (" msg: " <> msgE) | not (null as)]
            <> [txt " when: " >> pE e | Just e <- [mw]]
    sequence_ (intersperse (txt ",") fs)
    txt " }; })"
  forM_ pay $ \e -> do
    txt $ ", ((" <> msgP <> ") => "
    withScope $ mapM_ (bind p) as >> pE e
    txt ")"
  txt $ ", ((" <> msgP <> ") => {"
  withScope $ do
    mapM_ (bind p) as
    reduceBody "a `reduce` case" st is cp
  at cp
  txt " }))"
  where
    msgE = case as of
      [x] -> x
      _ -> "[" <> intercalate ", " as <> "]"
    msgP = case as of
      [] -> "_"
      [x] -> x
      _ -> "[" <> intercalate ", " as <> "]"
handler st (Handler p f ps (Clauses ch pay w) kn (Block is cp)) = do
  at p
  forM_ w $ \(t, _) -> failAt (exprPos t) withinMsg
  txt ".api_("
  pE f
  txt $ ", (" <> intercalate ", " ps <> ") => {"
  withScope $ do
    mapM_ (bind p) ps
    forM_ ch $ \(Block cs _) -> mapM_ (item Local False) cs
    txt " return ["
    forM_ pay $ \e -> pE e >> txt ", "
    txt $ "(" <> kn <> ") => {"
    withScope $ do
      bind p kn
      reduceBody "a `reduce` case" st is cp
    at cp
    txt " }]; })"

localStepMsg :: String
localStepMsg = "a `reduce` case's local block already runs at its participant: write its statements directly, without `at` or `each`"

withinMsg :: String
withinMsg = "a `reduce` case has no `within`: give the whole `reduce` a time limit after its last case, `within t else P publishes ()`"

-- | The consensus body of a @reduce@ case: items, then @next s@, which
-- returns the new state.
reduceBody :: String -> [String] -> [Item] -> Pos -> L ()
reduceBody what st is cp = case reverse is of
  Item q (INext e) : r -> do
    -- One race is one consensus step: a nested loop would add steps that
    -- wait on participants with no time limit.
    forM_ r $ \(Item lp lk) -> case lk of
      ILoop {} -> failAt lp $ what <> " is one consensus step and may not contain a `loop`; return to the enclosing loop with `next`"
      IReduce {} -> failAt lp $ what <> " is one consensus step and may not contain a `reduce`"
      _ -> return ()
    mapM_ consItem (reverse r)
    at q
    txt " return ("
    nextVal st e
    txt ");"
  _ -> failAt cp $ what <> " must end with `next`, giving the new state"

-- | @within t else P publishes () { body; next s }@ is
-- @.timeout(t, () => { P.publish(); body; return [s]; })@; without a block
-- the state is returned unchanged.
reduceTimeout :: [String] -> ReduceTimeout -> L ()
reduceTimeout st (ReduceTimeout p t who mb) = do
  at p
  txt ".timeout("
  pE t
  txt ", () => {"
  at (exprPos who)
  txt " "
  pPostTarget who
  txt ".publish();"
  withScope $ case mb of
    Nothing -> txt $ " return [" <> intercalate ", " st <> "];"
    Just (Block is cp) -> reduceBody "a `reduce` time limit's block" st is cp >> at cp
  txt " })"

nextLoop :: Pos -> [String] -> Expr -> L ()
nextLoop p st e = do
  at p
  case st of
    [x] -> txt (" " <> x <> " = ") >> pE e
    _ -> txt (" [" <> intercalate ", " st <> "] = ") >> pE e
  txt "; continue;"

-- | The new state of a @reduce@, always an array.
nextVal :: [String] -> Expr -> L ()
nextVal st e@(Expr _ ek) = case (st, ek) of
  ([_], _) -> txt "[" >> pE e >> txt "]"
  ([], EUnit) -> txt "[]"
  _ -> pE e

--- Types

pType :: Type -> L ()
pType (Type p t) = case t of
  TName n [] -> txt n
  TName n as -> do
    txt $ n <> "("
    commaSep targ as
    txt ")"
  TUnit -> txt "Null"
  TFun ds r -> do
    mapM_ (noRefine p "a function type") (r : ds)
    txt "Fun(["
    commaSep pType ds
    txt "], "
    pType r
    txt ")"
  TRec fs -> do
    txt "Object({ "
    commaSep (\(k, ty) -> txt (k <> ": ") >> pType ty) fs
    txt " })"
  TRefine x ty e -> do
    txt "Refine("
    pType ty
    txt $ ", ((" <> x <> ") => "
    withScope $ bind p x >> pE e
    txt "))"
  TTuple ts -> do
    txt "Tuple("
    commaSep pType ts
    txt ")"
  where
    targ = \case
      TAType ty -> pType ty
      TANum n -> txt n

--- Expressions

exprPos :: Expr -> Pos
exprPos (Expr p _) = p

pPat :: Pat -> String
pPat = \case
  PName x -> x
  PWild -> "_"
  PTuple ps -> "[" <> intercalate ", " (map pPat ps) <> "]"
  PRec xs -> "{ " <> intercalate ", " xs <> " }"

-- | An expression statement: a record would start a JavaScript block.
pStmtExpr :: Expr -> L ()
pStmtExpr e@(Expr _ k) = case k of
  ERec _ -> txt "(" >> pE e >> txt ")"
  _ -> pE e

pPostTarget :: Expr -> L ()
pPostTarget e@(Expr _ k) = case k of
  ERec _ -> txt "(" >> pE e >> txt ")"
  ENum _ -> txt "(" >> pE e >> txt ")"
  _ -> pE e

pE :: Expr -> L ()
pE (Expr p k) =
  at p >> case k of
    EName x -> txt x
    ENum n -> txt n
    EStr s -> txt $ jsStr s
    EBool b -> txt $ if b then "true" else "false"
    EUnit -> txt "null"
    ETuple es -> txt "[" >> commaSep pE es >> txt "]"
    EArr as -> txt "[" >> commaSep pArg as >> txt "]"
    ERec [] -> txt "{}"
    ERec fs -> txt "{ " >> commaSep pRF fs >> txt " }"
    ECtorRec c fs -> txt (c <> "({ ") >> commaSep pRF fs >> txt " })"
    EBin o a b -> txt "(" >> pE a >> txt (" " <> o <> " ") >> pE b >> txt ")"
    ENot a -> txt "(!" >> pE a >> txt ")"
    ECall (Expr _ (EName "reveal")) as -> txt "declassify(" >> commaSep pArg as >> txt ")"
    ECall (Expr _ (EDot (Expr _ (EName c)) "new")) as
      | c `elem` ["Map", "Set"] -> txt ("new " <> c <> "(") >> commaSep pArg as >> txt ")"
    ECall f as -> pPostTarget f >> txt "(" >> commaSep pArg as >> txt ")"
    EDot a f -> pPostTarget a >> txt ("." <> f)
    EIndex a i -> pPostTarget a >> txt "[" >> pE i >> txt "]"
    ELam ps b -> txt "(" >> lambdaBody ps Nothing b >> txt ")"
    EIf c t e -> do
      txt "("
      pE c
      txt " ? "
      valueBlock t
      txt " : "
      valueBlock e
      txt ")"
    EMatch e arms -> do
      n <- gets ls_match
      modify $ \o -> o {ls_match = n + 1}
      let m = "m$" <> show n
      txt $ "(() => { const " <> m <> " = "
      pE e
      txt $ "; return " <> m <> ".match({ "
      commaSep arm arms
      txt " }); })()"
    EPipe x f@(Expr fp fk) -> case fk of
      ECall g as -> pPostTarget g >> txt "(" >> commaSep pArg (AExpr x : as) >> txt ")"
      EName _ -> pE f >> txt "(" >> pE x >> txt ")"
      EDot {} -> pE f >> txt "(" >> pE x >> txt ")"
      _ -> failAt fp "the right side of `|>` must be a function or a call, as in `xs |> Array.map(f)`"
  where
    pArg = \case
      ASpread e -> txt "..." >> pE e
      AExpr e -> pE e
    pRF = \case
      RSpread e -> txt "..." >> pE e
      RKV key e -> txt (key <> ": ") >> pE e
      RShort key -> txt key
    arm (Arm armP pt b) = do
      at armP
      case pt of
        MWild -> txt "default: (_) => "
        MCtor c bd -> txt (c <> ": (" <> binder bd <> ") => ")
      withScope $ do
        case pt of
          MCtor _ (MBVar v) -> bind armP v
          MCtor _ (MBRec vs) -> mapM_ (bind armP) vs
          _ -> return ()
        armBody b
    binder = \case
      MBNone -> "_"
      MBVar v -> v
      MBRec vs -> "{ " <> intercalate ", " vs <> " }"
    armBody = \case
      BodyExpr e -> txt "{ return (" >> pE e >> txt "); }"
      BodyBlock (Block is cp) -> do
        txt "{"
        tl <- itemsWithTail FnBody is
        forM_ tl $ \e -> at (exprPos e) >> txt " return (" >> pE e >> txt ");"
        at cp
        txt " }"

-- | A block used as a value: its last item is the value.
valueBlock :: Block -> L ()
valueBlock (Block is cp) = case is of
  [Item _ (IExpr e)] -> pE e
  _ -> withScope $ do
    txt "(() => {"
    tl <- itemsWithTail Pure is
    case tl of
      Just e -> at (exprPos e) >> txt " return (" >> pE e >> txt ");"
      Nothing -> failAt cp "this block is used as a value, so it must end with an expression"
    at cp
    txt " })()"

--- Free names, for the recursion check

namesBody :: Body -> S.Set String
namesBody = \case
  BodyExpr e -> namesE e
  BodyBlock b -> namesBlock b

namesBlock :: Block -> S.Set String
namesBlock (Block is _) = S.unions (map namesItem is)

namesItem :: Item -> S.Set String
namesItem (Item _ k) = case k of
  ILet _ _ e -> namesE e
  IFn _ _ _ _ b -> namesBody b
  IExpr e -> namesE e
  IAt w b -> namesE w <> namesBlock b
  IEach w b -> namesE w <> namesBlock b
  ITransfer a b -> namesE a <> namesE b
  INext e -> namesE e
  IMapSet a b c -> namesE a <> namesE b <> namesE c
  IMapDel a b -> namesE a <> namesE b
  IIf c t e -> namesE c <> namesBlock t <> maybe S.empty (either namesItem namesBlock) e
  _ -> S.empty

namesE :: Expr -> S.Set String
namesE (Expr _ k) = case k of
  EName x -> S.singleton x
  ETuple es -> S.unions (map namesE es)
  EArr as -> S.unions (map arg as)
  ERec fs -> S.unions (map rf fs)
  ECtorRec c fs -> S.insert c (S.unions (map rf fs))
  EBin _ a b -> namesE a <> namesE b
  ENot a -> namesE a
  ECall f as -> namesE f <> S.unions (map arg as)
  EDot a _ -> namesE a
  EIndex a i -> namesE a <> namesE i
  ELam _ b -> namesBody b
  EIf c t e -> namesE c <> namesBlock t <> namesBlock e
  EMatch e as -> namesE e <> S.unions [namesBody b | Arm _ _ b <- as]
  EPipe x f -> namesE x <> namesE f
  _ -> S.empty
  where
    arg = \case
      ASpread e -> namesE e
      AExpr e -> namesE e
    rf = \case
      RSpread e -> namesE e
      RKV _ e -> namesE e
      RShort x -> S.singleton x
