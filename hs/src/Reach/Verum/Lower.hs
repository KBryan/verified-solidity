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
import Data.Char (isAlphaNum, isAscii, isDigit, isUpper)
import qualified Data.IntMap.Strict as IM
import Data.List (findIndex, intercalate, intersperse, isInfixOf, isPrefixOf, nub)
import qualified Data.Map.Strict as M
import qualified Data.Set as S
import Numeric (readHex)
import Reach.Verum.Syntax

data LS = LS
  { ls_lines :: IM.IntMap String
  , ls_cur :: Int
  , ls_scopes :: [S.Set String]
  , ls_ctors :: S.Set String
  , ls_refined :: S.Set String -- type aliases that contain a refinement
  , ls_types :: S.Set String -- types declared in this module
  , ls_match :: Int -- counter for match temporaries
  , ls_views :: S.Set String -- views declared by the protocol
  , ls_parts :: S.Set String -- participants declared by the protocol
  , ls_acted :: S.Set String -- those with a step so far
  , ls_apis :: M.Map String Callers -- APIs declared by the protocol
  , ls_proved :: Bool -- inside a type whose refinements Reach proves
  , ls_ifaces :: M.Map String (S.Set String) -- interfaces whose fields are all known
  , ls_this :: String -- what `this` is printed as: see 'requireRule'
  }

-- | Who may call the functions of an API: @by P@, @by anyone@ or @by rule@.
data Callers
  = OnlyBy String
  | Anyone
  | ByRule

-- | The rule for the callers of an API function: the condition, its message,
-- and, for a rule written with @allowing@, the condition that the verifier
-- must show to refuse some account (see 'requireRule').
data Rule = Rule Expr String (Maybe Expr)

type L = StateT LS (Either VerumError)

lowerModule :: Module -> Either VerumError (IM.IntMap String)
lowerModule (Module vp v is) =
  ls_lines <$> execStateT go (LS IM.empty 1 [S.empty] S.empty S.empty S.empty 0 S.empty S.empty S.empty M.empty False stdInterfaces "this")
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

-- | The lexer admits no character here that would need an escape (a quote, a
-- backslash or a line break). None may be written: Reach does not decode
-- escapes, so an escaped character would become several.
jsStr :: String -> String
jsStr s = "\"" <> s <> "\""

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

-- | Refuse a name written twice. Reach would keep one and drop the other
-- without a word.
once :: Pos -> String -> [String] -> L ()
once p what xs =
  forM_ (take 1 [x | (i, x) <- zip [0 :: Int ..] xs, x `elem` take i xs]) $ \x ->
    failAt p $ "`" <> x <> "` is written twice in " <> what <> ": only one of them would count"

-- | A spread replaces the fields before it that it also has. Reach would do
-- so without a word.
replaces :: Pos -> String -> L ()
replaces p x =
  failAt p $ "this would replace the field `" <> x <> "` written before it: rename one of them, or remove the one that should not count"

-- | As 'replaces', for a spread whose fields Verum cannot see.
mayReplace :: Pos -> String -> L ()
mayReplace p x =
  failAt p $ "this could replace the field `" <> x <> "` written before it, as Verum cannot see its fields here: write it first, as in `{ ..r, " <> x <> ": ... }`, so that the field written by name counts"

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
    fields "an interface, participant or api field" fs
    known <- fieldNames fs
    forM_ known $ \ns -> modify $ \o -> o {ls_ifaces = M.insert n ns (ls_ifaces o)}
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
      forM_ vs $ \(vp, c, _) ->
        unless (isUpper (head c)) $
          failAt vp ("constructor names start with a capital letter (`" <> c <> "`): inside a pattern, a lowercase name binds a value")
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
    -- A length is a number, so its name is not a type's.
    let ofTypes = case n of
          "Bytes" -> []
          "Array" -> take 1 as
          _ -> as
    xs <- forM ofTypes $ \case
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

-- | The interfaces of Reach's standard library, with their fields.
stdInterfaces :: M.Map String (S.Set String)
stdInterfaces =
  M.fromList
    [ ("hasRandom", S.singleton "random")
    , ("hasConsoleLogger", S.singleton "log")
    ]

-- | The names of an interface's fields, or Nothing when it includes
-- something whose fields Verum cannot see.
fieldNames :: [Field] -> L (Maybe (S.Set String))
fieldNames fs = fmap (fmap S.unions . sequence) $
  forM fs $ \case
    Field _ n _ _ -> return $ Just $ S.singleton n
    FInclude _ (Expr _ (EName x)) -> gets (M.lookup x . ls_ifaces)
    FInclude {} -> return Nothing

fields :: String -> [Field] -> L ()
fields what fs = forM_ (zip [0 :: Int ..] fs) $ \(i, f) -> do
  when (i > 0) $ txt ","
  case f of
    Field p n _ _
      | n `elem` [m | Field _ m _ _ <- take i fs] -> once p "this list of fields" [n, n]
    Field p n ex ty -> do
      forM_ ex exactName
      noRefine p what ty
      at p
      txt $ " " <> n <> ": "
      pType ty
    FInclude p e -> do
      let before = [m | Field _ m _ _ <- take i fs]
      known <- fieldNames [f]
      case known of
        Just ns -> forM_ (take 1 $ filter (`S.member` ns) before) $ replaces p
        Nothing -> forM_ (take 1 before) $ mayReplace p
      at p >> txt " ..." >> pE e
  where
    exactName (q, x)
      | what `notElem` ["an api field", "a view's field"] =
        failAt q "`as` gives a function its name in the contract's ABI, so it is only for a function of an `api`, or a field of a `view`"
      | not (isAbiName x) =
        failAt q $ "`" <> x <> "` cannot be a name in the contract's ABI: write letters, digits and `_`, not starting with a digit or with `_reach`"
      | otherwise = return ()

-- | Can a function have this name in a contract's ABI? The names that start
-- with @_reach@ are the compiler's.
isAbiName :: String -> Bool
isAbiName x = case x of
  c : _ -> all ok x && not (isDigit c) && not ("_reach" `isPrefixOf` x)
  [] -> False
  where
    ok c = isAscii c && (isAlphaNum c || c == '_')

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
      -- a branch that itself ends in an `if` with an `else`
      Item _ (IIf c' t' (Just e')) : rest -> pureIf c' t' e' && all simple rest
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
  IExpr e -> do
    at p
    pStmtExpr e
    txt ";"
    case e of
      -- `P.set(a)` gives the participant an address, as acting does.
      Expr _ (ECall (Expr _ (EDot who "set")) _) -> acts who
      _ -> return ()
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
  IViewSet vp v f e -> do
    vs <- gets ls_views
    unless (S.member v vs) $
      failAt vp "values are immutable: a name cannot be reassigned; thread state with `loop ... next` (only a map entry or a view's field can be set)"
    unless (c `elem` [Cons, FnBody]) $
      failAt p "a view may only be set in a consensus block"
    at p
    txt (v <> "." <> f <> ".set(")
    pE e
    txt ");"
  IEach {} -> failAt p "`each` is a step: close the consensus block first"
  IAt {} -> failAt p "`at` is a step: close the consensus block first"
  ITransfer {} -> failAt p "`transfer` may only appear in a consensus block"
  IMapSet {} -> failAt p "a map may only be updated in a consensus block"
  IMapDel {} -> failAt p "a map may only be updated in a consensus block"
  IPublish {} -> stepHere
  IPays {} -> stepHere
  ICall {} -> stepHere
  IFork {} -> stepHere
  ILoop {} -> failAt p "`loop` may only appear in a consensus block"
  IReduce {} -> failAt p "`reduce` may only appear in a consensus block"
  INext {} -> failAt p "`next` may only end the last consensus block of a `loop` body or a `reduce` case"
  _ -> failAt p "this declaration may only appear at the top level of a module"
  where
    stepHere = failAt p $ case c of
      Cons -> "a consensus block may not contain another step: close it first (its `}` commits)"
      _ -> "protocol steps (`publishes`, `pays`, `call`, `fork`) may only appear in a protocol body or a loop body, not inside a branch or a function"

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
  cond cnd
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
  -- views are the protocol's own: another protocol's `V.f = e` must not
  -- treat a name of its own as one (found by independent review)
  outer <- gets ls_views
  modify $ \o -> o {ls_views = S.empty, ls_parts = S.fromList [x | DParticipant _ x _ _ <- ds], ls_acted = S.empty, ls_apis = M.empty}
  withScope $ do
    forM_ ds decl
    txt " init();"
    m <- steps StepsTop ss
    at cp
    case m of
      MStep -> txt " exit();"
      MDone -> return ()
      MCons -> failAt cp "internal error: protocol ends in consensus"
    txt " });"
  modify $ \o -> o {ls_views = outer}

decl :: Decl -> L ()
decl = \case
  DParticipant p n fs cp -> named p n "Participant" fs cp
  DApi p n who fs cp -> do
    w <- callers p n who
    modify $ \o -> o {ls_apis = M.insert n w (ls_apis o)}
    named p n "API" fs cp
  DView p n fs cp -> do
    named p n "View" fs cp
    modify $ \o -> o {ls_views = S.insert n (ls_views o)}
  DEvents p n es cp -> do
    at p
    bind p n
    txt $ " const " <> n <> " = Events(" <> jsStr n <> ", {"
    forM_ (zip [0 :: Int ..] es) $ \(i, (q, e, ts)) -> do
      when (i > 0) $ txt ","
      when (e `elem` [d | (_, d, _) <- take i es]) $ once q "this list of events" [e, e]
      mapM_ (noRefine q "an event's field") ts
      at q
      txt $ " " <> e <> ": ["
      commaSep pType ts
      txt "]"
    at cp
    txt " });"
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
      fields what fs
      at cp
      txt " }"
      -- The names that the ABI has as well. For a view, Reach's third
      -- argument has names that come after the view's, as `V_x`.
      unless (null exact) $
        case ctor of
          "View" -> txt ", {}, {" >> commaSep (\(f, x) -> txt $ " " <> f <> ": [" <> jsStr x <> "]") exact >> txt " }"
          _ -> txt ", {" >> commaSep (\(f, x) -> txt $ " " <> f <> ": " <> jsStr x) exact >> txt " }"
      txt ");"
      where
        exact = [(f, x) | Field _ f (Just (_, x)) _ <- fs]
        what = case ctor of
          "View" -> "a view's field"
          "API" -> "an api field"
          _ -> "an interface, participant or api field"

-- | MDone: every path has ended the program (a fork whose cases all end).
data Mode = MStep | MCons | MDone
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
    go MDone (Item p _ : _) =
      failAt p "this can never run: every case of the `fork` before it ends the program"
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
            _ -> item Step False it
          go m rest

isStep :: ItemK -> Bool
isStep = \case
  IPublish {} -> True
  IPays {} -> True
  ICall {} -> True
  IFork {} -> True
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
    acts who
    pPostTarget who
    txt $ ".publish(" <> intercalate ", " as <> ")"
    clauses Nothing cl
    txt ";"
    consensus (return ()) mb
  IPays who amt cl mb -> do
    at p
    acts who
    pPostTarget who
    txt ".pay("
    pE amt
    txt ")"
    clauses Nothing cl
    txt ";"
    consensus (return ()) mb
  ICall f ps cl kn mb -> do
    at p
    txt $ "const [[" <> intercalate ", " ps <> "], " <> kn <> "] = call("
    pApiFun f
    txt ")"
    rule <- callerRule f ps cl (maybe [] pure mb)
    clauses (Just (ps, rule)) cl
    txt ";"
    mapM_ (bind p) ps
    bind p kn
    consensus (requireRule "assert" rule) mb
  IFork hs tmo cp -> do
    -- `fork().case(...)...timeout(...)`: the cases race once; whichever
    -- wins runs its consensus block, and all rejoin after the fork, where
    -- the consensus step commits.
    when (null hs) $ failAt cp "a `fork` needs a case, as in `on P publishes x { ... }`"
    -- Reach runs a one-case fork in the scope after it, so the case's names
    -- would stay bound there; it is a plain step anyway.
    case hs of
      [h] -> failAt (handlerPos h) "a `fork` with one case is a single step: write `P publishes x ...` or `call A.f(...) as k { ... }`"
      _ -> return ()
    -- Reach groups a participant's cases only when they are adjacent.
    let who = [(q, x) | HCase q (Expr _ (EName x)) _ _ _ _ _ _ _ <- hs]
    forM_ (zip3 [0 :: Int ..] who (Nothing : map (Just . snd) who)) $ \(i, (q, x), prev) ->
      when (prev /= Just x && x `elem` map snd (take i who)) $
        failAt q ("the cases of `" <> x <> "` must be next to each other in a `fork`")
    at p
    txt "fork()"
    forM_ hs $ handler "a `fork` case" (\_ -> forkBody)
    forM_ tmo $ \(tp, t, h) -> at tp >> clauses Nothing (noClauses {c_within = Just (t, h)})
    at cp
    -- When every case ends the program, nothing rejoins: Reach is then in
    -- step mode after the fork, and nothing may follow it.
    case all (not . null . handlerThen) hs of
      True -> txt ";" >> return MDone
      False -> txt "; commit();" >> return MStep
  _ -> failAt p "internal error: not a step"
  where
    consensus :: L () -> Maybe Block -> L Mode
    consensus before = \case
      Nothing -> before >> txt " commit();" >> return MStep
      Just (Block is cp) -> do
        before
        endsNext <- consBlock loopState is
        case endsNext of
          True -> return MCons
          False -> at cp >> txt " commit();" >> return MStep

--- Who may call an API

-- | What an API's declaration says about its callers. It must say something.
callers :: Pos -> String -> Maybe (Pos, String) -> L Callers
callers p n = \case
  Nothing ->
    failAt p $
      "`api " <> n <> "` does not say who may call it. Write `api " <> n <> " by P` if only the participant P may, or `api " <> n <> " by anyone` if everyone may. For a set of accounts, or one chosen while the program runs, write `by rule` and give each function `allowing <condition on this>`"
  Just (q, w) -> do
    isPart <- gets (S.member w . ls_parts)
    case w of
      _
        | w `elem` ["anyone", "rule"] && isPart ->
          failAt q $ "`by " <> w <> "` has a meaning of its own, and a participant is called `" <> w <> "` too: rename the participant"
      "anyone" -> return Anyone
      "rule" -> return ByRule
      _
        | isPart -> return $ OnlyBy w
        | otherwise ->
          failAt q $ "`" <> w <> "` is not a participant of this protocol, and no other account is known here. Write `by rule`, and `allowing this == ...` on each function"

-- | The rule for the callers of an API function, or Nothing when anyone may
-- call. @ps@ are the call's arguments and @bs@ the blocks that run in the
-- call. Refuses a rule that cannot mean what it says.
callerRule :: Expr -> [String] -> Clauses -> [Block] -> L (Maybe Rule)
callerRule f ps cl bs = do
  who <- case f of
    Expr p (EDot (Expr _ (EName a)) _) ->
      gets (M.lookup a . ls_apis) >>= \case
        Just w -> return w
        -- another name for an API would lose its rule
        Nothing -> failAt p $ "`" <> a <> "` is not an `api` of this protocol"
    Expr p _ -> failAt p "expected `A.f`, a function of an `api`"
  case (who, c_allow cl) of
    (OnlyBy _, Just e) -> failAt (exprPos e) (already "names the only account that may call it")
    (Anyone, Just e) -> failAt (exprPos e) (already "says that anyone may call it")
    (OnlyBy x, Nothing) -> do
      let q = exprPos f
          e = Expr q (EBin "==" (Expr q (EName "this")) (Expr q (EName x)))
      known q e
      return $ Just (Rule e ("only " <> x <> " may call " <> apiName f) Nothing)
    (Anyone, Nothing) -> open >> return Nothing
    (ByRule, Nothing) ->
      failAt (exprPos f) $
        "who may call `" <> apiName f <> "`? Its `api` is declared `by rule`, so write `allowing <condition on this>`, or `allowing true` if anyone may call it"
    (ByRule, Just (Expr _ (EBool True))) -> open >> return Nothing
    (ByRule, Just e) -> do
      unless (S.member "this" (namesE e)) $
        failAt (exprPos e) $
          "this rule says nothing about who calls `" <> apiName f <> "`: write a condition on `this`, or `allowing true` if anyone may call it. Put other conditions in `checking`"
      -- The caller chooses the arguments, so a part that decides on the
      -- caller must not read them: with `this == who`, each caller passes
      -- its own address. A limit on an amount, such as
      -- `amount <= balanceOf(this)`, may.
      let args = S.fromList ps
      forM_ (take 1 [(exprPos d, x) | d <- ruleParts e, decidesCaller d, x <- ps, S.member x (namesE d)]) $ \(q, x) ->
        failAt q $
          "this rule reads `" <> x <> "`, an argument of `" <> apiName f <> "`, to decide on the caller, but the caller chooses the arguments: with `allowing this == Owner or this == who`, anyone may call by passing its own address as `who`. Write the rule about `this` and the state only, and put conditions on the arguments in `checking`; or write `allowing true` if anyone may call it"
      known (exprPos e) e
      -- What must refuse some account: the rule, where each part that reads
      -- an argument passes. Unless each `this` is in such a part, a limit
      -- on an amount: then nothing is shown to be refused.
      let stranger = passing args True e
      return $ Just (Rule e ("the `allowing` rule of " <> apiName f) (if S.member "this" (namesE stranger) then Just stranger else Nothing))
  where
    already what = "`allowing` may not be used here: the declaration of this `api` " <> what <> ". Declare it `by rule` to give each function a rule of its own"
    known q e = do
      unknown <- gets (\o -> S.toList (S.intersection (namesE e) (ls_parts o) `S.difference` ls_acted o))
      forM_ (take 1 unknown) $ \x ->
        failAt q $ "`" <> x <> "` has not acted yet, so its address is not known here: let it publish or pay first"
    -- `by anyone` must not hide a rule: it would be missing from the
    -- declaration, and nothing would prove that it is enforced.
    open = forM_ (take 1 $ filter decidesCaller $ concatMap (concatMap runtimeChecks . exprsBlock) (maybe id (:) (c_check cl) bs)) $ \e ->
      failAt (exprPos e) $
        "this condition decides who may call `" <> apiName f <> "`, which says that anyone may: declare the `api` `by rule`, and write the condition as `allowing ...`"

-- | The conditions that a call enforces when it runs.
runtimeChecks :: Expr -> [Expr]
runtimeChecks (Expr _ k) = case k of
  ECall (Expr _ (EName c)) (AExpr e : _) | enforces c -> [e]
  EPipe e (Expr _ (EName c)) | enforces c -> [e]
  EPipe e (Expr _ (ECall (Expr _ (EName c)) _)) | enforces c -> [e]
  _ -> []
  where
    enforces = (`elem` ["check", "enforce", "require"])

-- | Is some part of the condition about who the caller is? One that puts
-- things in order, such as @amount <= held(this)@, only limits an amount.
-- This looks at the text, so it can be avoided: see the guarantees page.
decidesCaller :: Expr -> Bool
decidesCaller = any about . ruleParts
  where
    about d@(Expr _ k) = case k of
      EBin o _ _ | o `elem` ["<", "<=", ">", ">="] -> False
      _ -> S.member "this" (namesE d)

-- | The parts of a condition, split at @and@, @or@ and @not@.
ruleParts :: Expr -> [Expr]
ruleParts e@(Expr _ k) = case k of
  EBin o a b | o `elem` ["&&", "||"] -> ruleParts a <> ruleParts b
  ENot a -> ruleParts a
  _ -> [e]

-- | A condition that is true for an account whenever the rule is true for it
-- with some arguments @args@: each part that reads one becomes @true@, or
-- @false@ under an odd number of @not@s.
passing :: S.Set String -> Bool -> Expr -> Expr
passing args pos e@(Expr q k) = case k of
  EBin o a b | o `elem` ["&&", "||"] -> Expr q (EBin o (passing args pos a) (passing args pos b))
  ENot a -> Expr q (ENot (passing args (not pos) a))
  _
    | S.null (S.intersection args (namesE e)) -> e
    | otherwise -> Expr q (EBool pos)

-- | A caller's rule becomes both a @check@, which the contract requires, and
-- an @assert@ at the start of the consensus block, which the verifier must
-- prove from that check. So losing the check would be noticed.
--
-- A rule written with @allowing@ must also refuse some account, or it only
-- looks like a restriction (@anybody(this)@, @this == this@): where the block
-- starts, the verifier must find an account, @who$@, that the rule refuses in
-- some state that reaches the call, whatever the arguments. So the parts that
-- read them are taken to pass ('passing'), and @this@ is @who$@. This comes
-- before the @assert@, which, if it failed, would leave no state to find.
requireRule :: String -> Maybe Rule -> L ()
requireRule how rule = forM_ rule $ \(Rule e msg stranger) -> do
  forM_ (if how == "assert" then stranger else Nothing) $ \s -> do
    txt " forall(Address, (who$) => possible((!"
    old <- gets ls_this
    modify $ \o -> o {ls_this = "who$"}
    cond s
    modify $ \o -> o {ls_this = old}
    txt $ "), " <> jsStr (msg <> " lets every account call: write `allowing true` if anyone may call it") <> "));"
  txt $ " " <> how <> "("
  pE e
  txt $ ", " <> jsStr (msg <> after) <> ");"
  where
    after = if how == "assert" then " (when its block starts, after any payment)" else ""

-- | The function @A.f@ that a step waits for; 'callerRule' has its rule.
pApiFun :: Expr -> L ()
pApiFun = \case
  Expr p (EDot (Expr q (EName a)) f) -> at p >> at q >> txt (a <> "." <> f)
  Expr p _ -> failAt p "expected `A.f`, a function of an `api`"

apiName :: Expr -> String
apiName = \case
  Expr _ (EDot (Expr _ (EName a)) f) -> a <> "." <> f
  _ -> "this function"

-- | Remember that a participant has acted, so its address is known.
acts :: Expr -> L ()
acts = \case
  Expr _ (EName x) -> modify $ \o -> o {ls_acted = S.insert x (ls_acted o)}
  _ -> return ()

-- | The clauses of a step. @checking@ is Reach's @.check@, which is both
-- assumed for honest participants and required by the contract, for
-- @publishes@ and for @call@ alike. For @call@, the check and the payment are
-- functions of the call's arguments, and there is no @within@ (Reach's
-- @call@ has no @.timeout@).
clauses :: Maybe ([String], Maybe Rule) -> Clauses -> L ()
clauses api (Clauses _ ch pay w) = do
  let call = fst <$> api
  let rule = snd =<< api
  unless (null rule && null ch) $ do
    txt $ case call of
      Nothing -> ".check(() => {"
      Just ps -> ".check((" <> intercalate ", " ps <> ") => {"
    requireRule "check" rule
    forM_ ch $ \(Block is cp) -> do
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
        at bp
        endProgram bp m
        txt " }"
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
    cond cnd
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
    cond cnd
    txt ")"
    forM_ hs $ \h -> forM_ (handlerThen h) $ \(Block _ tp) ->
      failAt tp "only a `fork` case may continue with `then { ... }`: a `reduce` case returns to the loop with `next`"
    forM_ hs $ handler "a `reduce` case" (\_ -> reduceBody "a `reduce` case" (map fst st))
    forM_ tmo $ reduceTimeout (map fst st)
    at cp
    txt ";"
  _ -> item Cons False it

-- | @on api A.f(ps) checking { c } paying e as k { body; next s }@ is
-- @.api_(A.f, (ps) => { c; return [e, (k) => { body; return [s]; }]; })@.
handler :: String -> ([String] -> [Item] -> Pos -> L ()) -> Handler -> L ()
handler what body (HCase p who loc pp as mw (Clauses _ ch pay w) (Block is cp) mthen) = do
  -- @on P { local } publishes xs when e paying e2 { body; next s }@ is
  -- @.case(P, (() => { local; return { msg: xs, when: e }; }),
  --   ((xs) => e2), ((xs) => { body; return [s]; }))@.
  -- A @check@ in the body is required of whoever publishes; the verifier
  -- must prove an honest P meets it whenever its @when@ holds, so nothing
  -- about P's input is assumed.
  at p
  forM_ w $ \(t, _) -> failAt (exprPos t) (withinMsg what)
  forM_ ch $ \(Block _ cp') ->
    failAt cp' (what <> " has no `checking`: write its `check`s first in the case's block, where they are required of whoever publishes")
  acts who
  txt ".case("
  pE who
  txt ", (() => {"
  withScope $ do
    forM_ loc $ \(Block ls lp) -> do
      forM_ ls $ \l@(Item q lk) -> case lk of
        IAt {} -> failAt q (localStepMsg what)
        IEach {} -> failAt q (localStepMsg what)
        _ -> item Local False l
      at lp
    at pp
    txt " return {"
    let fs =
          [txt (" msg: " <> msgE) | not (null as)]
            <> [txt " when: " >> cond e | Just e <- [mw]]
    sequence_ (intersperse (txt ",") fs)
    txt " }; })"
  forM_ pay $ \e -> do
    txt $ ", ((" <> msgP <> ") => "
    withScope $ mapM_ (bind p) as >> pE e
    txt ")"
  txt $ ", ((" <> msgP <> ") => {"
  withScope $ do
    mapM_ (bind p) as
    body as is cp
    thenSteps cp mthen
  txt " }))"
  where
    msgE = case as of
      [x] -> x
      _ -> "[" <> intercalate ", " as <> "]"
    msgP = case as of
      [] -> "_"
      [x] -> x
      _ -> "[" <> intercalate ", " as <> "]"
handler what body (Handler p f ps cl@(Clauses _ ch pay w) kn (Block is cp) mthen) = do
  at p
  rule <- callerRule f ps cl [Block is cp]
  forM_ w $ \(t, _) -> failAt (exprPos t) (withinMsg what)
  txt ".api_("
  pApiFun f
  txt $ ", (" <> intercalate ", " ps <> ") => {"
  withScope $ do
    mapM_ (bind p) ps
    requireRule "check" rule
    forM_ ch $ \(Block cs _) -> mapM_ (item Local False) cs
    txt " return ["
    forM_ pay $ \e -> pE e >> txt ", "
    txt $ "(" <> kn <> ") => {"
    withScope $ do
      bind p kn
      requireRule "assert" rule
      body ps is cp
      thenSteps cp mthen
    txt " }]; })"

handlerPos :: Handler -> Pos
handlerPos = \case
  Handler q _ _ _ _ _ _ -> q
  HCase q _ _ _ _ _ _ _ _ -> q

handlerThen :: Handler -> Maybe Block
handlerThen = \case
  Handler _ _ _ _ _ _ t -> t
  HCase _ _ _ _ _ _ _ _ t -> t

-- | After a case's consensus block (which ends at @cp@), @then { steps }@:
-- the block commits, the steps run in step mode, and the program ends, as
-- in a timeout block. The steps see the names the case published or bound.
thenSteps :: Pos -> Maybe Block -> L ()
thenSteps cp = \case
  Nothing -> at cp
  Just (Block ts tp) -> do
    at cp
    txt " commit();"
    m <- steps StepsTop ts
    at tp
    endProgram tp m

-- | End the program after steps that end in step mode, unless they already
-- ended it.
endProgram :: Pos -> Mode -> L ()
endProgram p = \case
  MStep -> txt " exit();"
  MDone -> return ()
  MCons -> failAt p "internal error: steps end in consensus"

localStepMsg :: String -> String
localStepMsg what = what <> "'s local block already runs at its participant: write its statements directly, without `at` or `each`"

withinMsg :: String -> String
withinMsg what
  | what == "a `fork` case" = "a `fork` case has no `within`: give the whole `fork` a time limit after its last case, `within t else ...`"
  | otherwise = what <> " has no `within`: give the whole `reduce` a time limit after its last case, `within t else P publishes ()`"

-- | The consensus body of a @fork@ case: one consensus step, after which
-- the cases rejoin.
forkBody :: [Item] -> Pos -> L ()
forkBody is cp = do
  forM_ is $ \(Item lp lk) -> case lk of
    ILoop {} -> failAt lp "a `fork` case is one consensus step and may not contain a `loop`: write it after the `fork`, in a later step"
    IReduce {} -> failAt lp "a `fork` case is one consensus step and may not contain a `reduce`: write it after the `fork`, in a later step"
    INext {} -> failAt lp "a `fork` case does not end with `next`: the cases rejoin after the `fork`"
    _ -> return ()
  mapM_ consItem is
  at cp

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
    once p "this record type" (map fst fs)
    txt "Object({ "
    commaSep (\(k, ty) -> txt (k <> ": ") >> pType ty) fs
    txt " })"
  TRefine x ty e -> do
    txt "Refine("
    pType ty
    txt $ ", ((" <> x <> ") => "
    withScope $ bind p x >> pE e
    -- The message is how a failed proof says that it is about a refinement.
    txt $ "), " <> jsStr ("refinement on `" <> x <> "`") <> ")"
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

-- | A condition, printed as @is(c, Bool)@. Reach's evaluator is not strict,
-- so for a @c@ that is not a Bool it takes the first branch of @c ? a : b@
-- and of @if (c)@, makes @c && d@ be @d@, and never tests @c@ in the
-- contract: a @Maybe@ from @m[k]@ would pass every rule. `is` refuses it
-- when the program compiles. (`is` is built in, and no program can bind
-- that name.) A comparison, @not@, @and@ or @or@ is a Bool already: Reach
-- refuses @<@ on a value that is not a number, and the others check their
-- operands here.
cond :: Expr -> L ()
cond e@(Expr _ k) = case k of
  -- already a Bool, or refused if its operands are not
  EBool _ -> pE e
  ENot _ -> pE e
  EBin o _ _ | o `elem` ["==", "!=", "<", "<=", ">", ">=", "&&", "||"] -> pE e
  _ -> txt "is(" >> pE e >> txt ", Bool)"

pE :: Expr -> L ()
pE (Expr p k) =
  at p >> case k of
    EName x -> name x
    ENum n -> txt n
    EStr s -> txt $ jsStr s
    EBool b -> txt $ if b then "true" else "false"
    EUnit -> txt "null"
    ETuple es -> txt "[" >> commaSep pE es >> txt "]"
    EArr as -> txt "[" >> commaSep pArg as >> txt "]"
    ERec [] -> txt "{}"
    ERec fs -> recOnce fs >> txt "{ " >> commaSep pRF fs >> txt " }"
    ECtorRec c fs -> recOnce fs >> txt (c <> "({ ") >> commaSep pRF fs >> txt " })"
    EBin o a b
      -- Reach's `==` compares values of different types and finds them
      -- unequal, so `b == 0` for a Bool would be false rather than an
      -- error. Both sides must have the same type. (The operands are the
      -- lambda's arguments, never inside its body, so nested comparisons
      -- do not shadow `p$`/`q$`.)
      | o `elem` ["==", "!="] ->
        txt ("(((p$, q$) => p$ " <> o <> " is(q$, typeOf(p$)))(") >> pE a >> txt ", " >> pE b >> txt "))"
      | o `elem` ["&&", "||"] -> txt "(" >> cond a >> txt (" " <> o <> " ") >> cond b >> txt ")"
      | otherwise -> txt "(" >> pE a >> txt (" " <> o <> " ") >> pE b >> txt ")"
    ENot a -> txt "(!" >> cond a >> txt ")"
    ECall (Expr _ (EName "reveal")) as -> txt "declassify(" >> commaSep pArg as >> txt ")"
    ECall f as -> call f as
    -- The value given to a constructor of `Maybe(T)` is proved to be a `T`.
    EDot (Expr _ (ECall (Expr _ (EName c)) as)) f
      | c `elem` ["Maybe", "Either"] -> do
        txt $ c <> "("
        provedType $ commaSep pArg as
        txt $ ")." <> f
    EDot (Expr q (EName "Map")) f -> do
      when (f == "new") $ failAt q (onlyCalled "Map.new" "Map.new(T)")
      at q
      txt $ "Map." <> f
    EDot a f -> pPostTarget a >> txt ("." <> f)
    EIndex a i -> pPostTarget a >> txt "[" >> pE i >> txt "]"
    ELam ps b -> txt "(" >> lambdaBody ps Nothing b >> txt ")"
    EIf c t e -> do
      txt "("
      cond c
      txt " ? "
      valueBlock t
      txt " : "
      valueBlock e
      txt ")"
    EMatch e arms cp -> do
      n <- fresh
      let m = "m$" <> show n
      forM_ arms $ \(Arm ap' pt _ _) -> patOnce ap' pt
      txt $ "(() => { const " <> m <> " = "
      pE e
      -- A lowercase name at the top of an arm binds. It was a constructor
      -- before, and an imported `.rsh` type may have lowercase constructors
      -- Verum cannot see, so unless the match tests literals (and so is on a
      -- UInt or Bool), such a name may only end the match, unguarded, where
      -- it catches exactly what that constructor would have.
      let onLits = not (null [() | Arm _ (MLit {}) _ _ <- arms])
      unless onLits $
        forM_ (zip [1 :: Int ..] arms) $ \(i, Arm ap' pt g _) -> case pt of
          MVar v
            | i < length arms || not (null g) ->
              failAt ap' ("`" <> v <> "` binds the matched value here; outside a match on literals, a lowercase name at the top of an arm may only be the last arm, without a guard (it could be a lowercase constructor of an imported type): write `_` and use the matched value")
          _ -> return ()
      -- `_` only last: two `default:` keys would let the last one win
      let wildLast = and [False | (Arm _ MWild _ _, i) <- zip arms [1 :: Int ..], i < length arms]
      case all simpleArm arms && wildLast && distinct [c | Arm _ (MCtor c _) _ _ <- arms] of
        True -> do
          -- One arm per constructor and no guards: Reach's `.match` as is.
          txt $ "; return " <> m <> ".match({ "
          commaSep arm arms
          txt " }); })()"
        False -> do
          -- Nested patterns or guards. Each arm's guard and body become
          -- functions on the arm's own line; the dispatch, a tree of
          -- `.match` calls that only calls them, goes on the closing line.
          txt ";"
          rows <- forM (zip [0 :: Int ..] arms) $ \(i, Arm armP pt g b) -> do
            at armP
            vs <- patVars armP pt
            let sfx = show n <> "_" <> show i
                params = "(" <> intercalate ", " vs <> ") => "
            withScope $ do
              mapM_ (bind armP) vs
              forM_ g $ \ge -> txt (" const g$" <> sfx <> " = " <> params <> "(") >> cond ge >> txt ");"
              txt $ " const a$" <> sfx <> " = " <> params
              armBody b
              txt ";"
            return $ Row [pt] [] ("a$" <> sfx) (("g$" <> sfx) <$ g) vs armP
          d <- dispatch cp [m] rows
          -- An arm the dispatch never calls can never match: refuse it (an
          -- earlier arm, perhaps a binding meant as a constructor, already
          -- catches every value it would).
          forM_ rows $ \r ->
            unless ((r_arm r <> "(") `isInfixOf` d) $
              failAt (r_pos r) "this arm can never match: an earlier arm already matches every value it would (an equal literal, `_`, or a lowercase name, which binds a value: constructors start with a capital letter)"
          at cp
          txt $ " return (" <> d <> "); })()"
    EPipe x f@(Expr fp fk) -> case fk of
      ECall g as -> call g (AExpr x : as)
      EName _ -> pE f >> txt "(" >> pE x >> txt ")"
      EDot {} -> pE f >> txt "(" >> pE x >> txt ")"
      _ -> failAt fp "the right side of `|>` must be a function or a call, as in `xs |> Array.map(f)`"
  where
    provedType :: L () -> L ()
    provedType act = do
      old <- gets ls_proved
      modify $ \o -> o {ls_proved = True}
      act
      modify $ \o -> o {ls_proved = old}
    -- A name used as a value. `array` and `Map.new` may only be called, where
    -- `seen` checks their type: another name for one would avoid the check.
    name x = do
      when (x == "array") $ failAt p (onlyCalled "array" "array(T, [a, b])")
      when (x == "Map") $ failAt p (onlyCalled "Map" "Map.new(T)")
      -- Code that is given an API could call it without its rule.
      api <- gets (M.member x . ls_apis)
      when api $ failAt p $ "`" <> x <> "` is an `api`, and not a value: use it in `call " <> x <> ".f(...)` or `on api " <> x <> ".f(...)`, where its rule about who may call applies"
      refined <- gets (S.member x . ls_refined)
      proved <- gets ls_proved
      when (refined && not proved) $ failAt p (unprovedMsg x)
      txt =<< renamed x
    call f as = case (f, as) of
      -- `is(v, T)` proves the refinements of `T`.
      (Expr _ (EName "is"), [v, t]) -> do
        pPostTarget f
        txt "("
        pArg v
        txt ", "
        provedType (pArg t)
        txt ")"
      (Expr q (EName "array"), _) -> do
        mapM_ (seen q) (take 1 as)
        at q
        txt "array(" >> commaSep pArg as >> txt ")"
      (Expr q (EDot (Expr _ (EName c)) "new"), _)
        | c `elem` ["Map", "Set"] -> do
          mapM_ (seen q) as
          at q
          txt ("new " <> c <> "(") >> commaSep pArg as >> txt ")"
      _ -> pPostTarget f >> txt "(" >> commaSep pArg as >> txt ")"
    -- Reach neither proves nor assumes a refinement in the type of an array's
    -- elements or a map's entries. A type Verum cannot see might have one.
    seen fp = \case
      AExpr e@(Expr q _) -> do
        r <- or <$> mapM (\n -> refinedType (Type q (TName n []))) (S.toList (typeNames e))
        when r $
          failAt q $ "this type may have a refinement, which would not be proved of an array's elements or a map's entries: use a type without one, declared with `type`, and `check` or `assert` the condition"
      ASpread _ -> failAt fp "write the type here, not a spread: Verum must see that it has no refinement, which would not be proved of an array's elements or a map's entries"
    recOnce fs = do
      let keys = concatMap (\case RKV key _ -> [key]; RShort key -> [key]; RSpread _ -> [])
      once p "this record" $ keys fs
      forM_ (zip [0 :: Int ..] fs) $ \case
        (i, RSpread e) -> forM_ (take 1 $ keys $ take i fs) $ mayReplace (exprPos e)
        _ -> return ()
    patOnce q = \case
      MTuple ps -> mapM_ (patOnce q) ps
      MCtor _ (MPOne x) -> patOnce q x
      MCtor _ (MPRec fs) -> once q "this pattern" (map fst fs) >> mapM_ (patOnce q . snd) fs
      _ -> return ()
    pArg = \case
      ASpread e -> txt "..." >> pE e
      AExpr e -> pE e
    pRF = \case
      RSpread e -> txt "..." >> pE e
      RKV key e -> txt (key <> ": ") >> pE e
      RShort key -> do
        key' <- renamed key
        when (key' /= key) $ txt (key <> ": ")
        name key
    arm (Arm armP pt _ b) = do
      at armP
      case pt of
        MCtor c pay -> txt (c <> ": (" <> binder pay <> ") => ")
        _ -> txt "default: (_) => "
      withScope $ do
        case pt of
          MCtor _ (MPOne (MVar v)) -> bind armP v
          MCtor _ (MPRec fs) -> mapM_ (bind armP . fst) fs
          _ -> return ()
        armBody b
    binder = \case
      MPOne (MVar v) -> v
      MPRec fs -> "{ " <> intercalate ", " (map fst fs) <> " }"
      _ -> "_"
    distinct xs = length (nub xs) == length xs
    armBody = \case
      BodyExpr e -> txt "{ return (" >> pE e >> txt "); }"
      BodyBlock (Block is cp) -> do
        txt "{"
        tl <- itemsWithTail FnBody is
        forM_ tl $ \e -> at (exprPos e) >> txt " return (" >> pE e >> txt ");"
        at cp
        txt " }"

-- | How a name is printed: @this@ is another account while 'requireRule'
-- asks whether a rule refuses someone.
renamed :: String -> L String
renamed = \case
  "this" -> gets ls_this
  x -> return x

onlyCalled :: String -> String -> String
onlyCalled x eg =
  "`" <> x <> "` may only be called, as in `" <> eg <> "`: under another name, Verum would not see a refinement in its type, which would not be proved"

unprovedMsg :: String -> String
unprovedMsg x =
  "the refinement type `" <> x <> "` may not be used as a value here: its condition would not be proved. Annotate a parameter or a result with it, or write `is(v, " <> x <> ")`"

fresh :: L Int
fresh = do
  n <- gets ls_match
  modify $ \o -> o {ls_match = n + 1}
  return n

-- | An arm Reach's `.match` takes directly: a constructor binding at most one
-- name or its record fields by name, or `_`, with no guard.
simpleArm :: Arm -> Bool
simpleArm (Arm _ pt g _) =
  null g && case pt of
    MWild -> True
    MCtor _ pay -> case pay of
      MPNone -> True
      MPOne MWild -> True
      MPOne (MVar _) -> True
      MPRec fs -> and [k == v | (k, MVar v) <- fs] && all (\(_, q) -> isVar q) fs
      MPOne _ -> False
    _ -> False
  where
    isVar = \case MVar _ -> True; _ -> False

-- | The names a pattern binds, left to right; a name bound twice is refused.
patVars :: Pos -> MPat -> L [String]
patVars p pt = do
  let vs = go pt
  forM_ (dups vs) $ \v -> failAt p $ "`" <> v <> "` is bound twice in this pattern"
  return vs
  where
    go = \case
      MWild -> []
      MVar v -> [v]
      MTuple ps -> concatMap go ps
      MLit {} -> []
      MCtor _ MPNone -> []
      MCtor _ (MPOne q) -> go q
      MCtor _ (MPRec fs) -> concatMap (go . snd) fs
    dups vs = nub [v | (i, v) <- zip [0 :: Int ..] vs, v `elem` take i vs]

-- | A row of the pattern matrix: the patterns still to test (one per
-- occurrence), the names already bound to occurrences, the arm and guard
-- functions, the arm's names in order, and its position.
data Row = Row
  { r_pats :: [MPat]
  , r_binds :: [(String, String)]
  , r_arm :: String
  , r_guard :: Maybe String
  , r_vars :: [String]
  , r_pos :: Pos
  }

-- | Compile the rows, tried in order, to a tree of `.match` calls over the
-- occurrences (JavaScript expressions for the values being tested).
-- A `.match` lists only the constructors some row names, plus `default` when
-- some row has a wildcard there, so Reach's own coverage check still rejects
-- a constructor no arm handles.
dispatch :: Pos -> [String] -> [Row] -> L String
dispatch cp occs = \case
  [] ->
    failAt cp "this `match` has no arm for some values (every arm that could apply has a guard that may be false): end it with `_ => ...`"
  rows@(r : rest) -> case findIndex needsTest (r_pats r) of
    Nothing -> do
      let bs = r_binds r <> [(x, o) | (MVar x, o) <- zip (r_pats r) occs]
      args <- forM (r_vars r) $ \v -> maybe (failAt (r_pos r) "internal error: unbound pattern name") return (lookup v bs)
      let call f = f <> "(" <> intercalate ", " args <> ")"
      case r_guard r of
        Nothing -> return $ call (r_arm r)
        Just g -> do
          k <- dispatch cp occs rest
          return $ "(" <> call g <> " ? " <> call (r_arm r) <> " : " <> k <> ")"
    Just i -> do
      let o = occs !! i
          at_ row = r_pats row !! i
          splice xs ys = take i xs <> ys <> drop (i + 1) xs
          bindHere row = [(x, o) | MVar x <- [at_ row]]
          -- every row must test this value the same way: as a tuple, by
          -- constructor, or against literals
          kind = \case MTuple _ -> Just "a tuple pattern"; MCtor {} -> Just "a constructor"; MLit _ (LNum _) -> Just "a number"; MLit _ (LBool _) -> Just "`true` or `false`"; _ -> Nothing
          -- with the value tested: drop its column, binding a name there
          drop_ row = row {r_pats = splice (r_pats row) [], r_binds = r_binds row <> bindHere row}
          dflts = [drop_ row | row <- rows, null (kind (at_ row))]
          -- in order, the rows a value satisfying `p` can reach
          rowsWhere p = [drop_ row | row <- rows, maybe True (const (p (at_ row))) (kind (at_ row))]
      forM_ rows $ \row -> case (kind (at_ r), kind (at_ row)) of
        (Just a, Just b) | a /= b -> failAt (r_pos row) (b <> " and " <> a <> " cannot match the same value")
        _ -> return ()
      case at_ r of
        MLit _ (LNum _) -> do
          -- `(o == 1 ? ... : (o == 2 ? ... : ...))`, literals compared by
          -- value so that a repeated one leaves its arm unreachable
          let lits = nubOn fst [(numVal n, n) | row <- rows, MLit _ (LNum n) <- [at_ row]]
              isLit v = \case MLit _ (LNum n) -> numVal n == v; _ -> False
          when (null dflts) $
            failAt cp "a match on numbers needs a last arm for every other value, such as `_ => ...`"
          others <- dispatch cp (splice occs []) dflts
          foldM
            (\k (v, n) -> do
               t <- dispatch cp (splice occs []) (rowsWhere (isLit v))
               -- `is` because Reach's `==` would compare a value of any
               -- other type with a number, and find it unequal
               return $ "(is(" <> o <> ", UInt) == " <> n <> " ? " <> t <> " : " <> k <> ")")
            others
            (reverse lits)
        MLit _ (LBool _) -> do
          let arm_ b = case rowsWhere (\case MLit _ (LBool b') -> b' == b; _ -> False) of
                [] -> failAt cp ("this match has no arm for `" <> (if b then "true" else "false") <> "`")
                xs -> dispatch cp (splice occs []) xs
          t <- arm_ True
          f <- arm_ False
          return $ "(is(" <> o <> ", Bool) ? " <> t <> " : " <> f <> ")"
        MTuple ps -> do
          let k = length ps
          rows' <- forM rows $ \row -> case at_ row of
            MTuple qs
              | length qs == k -> return row {r_pats = splice (r_pats row) qs}
              | otherwise -> failAt (r_pos row) "tuple patterns in the same position must have the same length"
            _ -> return row {r_pats = splice (r_pats row) (replicate k MWild), r_binds = r_binds row <> bindHere row}
          -- Destructure through a parameter so Reach checks the tuple's
          -- length against the pattern's.
          ts <- forM [1 .. k] $ \_ -> ("t$" <>) . show <$> fresh
          body <- dispatch cp (splice occs ts) rows'
          return $ "(([" <> intercalate ", " ts <> "]) => " <> body <> ")(" <> o <> ")"
        _ -> do
          let ctors = nub [c | row <- rows, MCtor c _ <- [at_ row]]
              isDefault row = case at_ row of MCtor {} -> False; _ -> True
          branches <- forM ctors $ \c -> do
            b <- ("b$" <>) . show <$> fresh
            let pays = [pay | row <- rows, MCtor c' pay <- [at_ row], c' == c]
                whole = not (null [() | MPOne _ <- pays])
                fnames = nub [f | MPRec fs <- pays, (f, _) <- fs]
                width = length fnames + (if whole then 1 else 0)
                sub = \case
                  MPNone -> replicate width MWild
                  MPOne q -> q : replicate (length fnames) MWild
                  MPRec fs -> [MWild | whole] <> [maybe MWild id (lookup f fs) | f <- fnames]
                rows' =
                  [ case at_ row of
                    MCtor _ pay -> row {r_pats = splice (r_pats row) (sub pay)}
                    _ -> row {r_pats = splice (r_pats row) (replicate width MWild), r_binds = r_binds row <> bindHere row}
                  | row <- rows
                  , case at_ row of MCtor c' _ -> c' == c; _ -> True
                  ]
            body <- dispatch cp (splice occs ([b | whole] <> [b <> "." <> f | f <- fnames])) rows'
            return $ c <> ": (" <> b <> ") => " <> body
          dflt <- case filter isDefault rows of
            [] -> return []
            _ -> do
              body <- dispatch cp (splice occs []) dflts
              return ["default: (_) => " <> body]
          return $ o <> ".match({ " <> intercalate ", " (branches <> dflt) <> " })"
  where
    needsTest = \case MCtor {} -> True; MTuple _ -> True; MLit {} -> True; _ -> False
    nubOn f = foldr (\x acc -> x : filter ((/= f x) . f) acc) []
    numVal :: String -> Integer
    numVal = \case
      '0' : x : h | x `elem` ("xX" :: String) -> fst (head (readHex h))
      d -> read d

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

-- | Every expression in a block, outermost first. A nested @loop@, @reduce@ or
-- @fork@ is left out: there, @this@ is another caller.
exprsBlock :: Block -> [Expr]
exprsBlock (Block is _) = concatMap exprsItem is

exprsItem :: Item -> [Expr]
exprsItem (Item _ k) = case k of
  ILet _ _ e -> exprsE e
  IFn _ _ _ _ b -> exprsBody b
  IExpr e -> exprsE e
  ITransfer a b -> exprsE a <> exprsE b
  INext e -> exprsE e
  IMapSet a b c -> exprsE a <> exprsE b <> exprsE c
  IMapDel a b -> exprsE a <> exprsE b
  IViewSet _ _ _ e -> exprsE e
  IIf c t e -> exprsE c <> exprsBlock t <> maybe [] (either exprsItem exprsBlock) e
  _ -> []

exprsBody :: Body -> [Expr]
exprsBody = \case
  BodyExpr e -> exprsE e
  BodyBlock b -> exprsBlock b

exprsE :: Expr -> [Expr]
exprsE e0@(Expr _ k) =
  e0 : case k of
    ETuple es -> concatMap exprsE es
    EArr as -> concatMap arg as
    ERec fs -> concatMap rf fs
    ECtorRec _ fs -> concatMap rf fs
    EBin _ a b -> exprsE a <> exprsE b
    ENot a -> exprsE a
    ECall f as -> exprsE f <> concatMap arg as
    EDot a _ -> exprsE a
    EIndex a i -> exprsE a <> exprsE i
    ELam _ b -> exprsBody b
    EIf c t e -> exprsE c <> exprsBlock t <> exprsBlock e
    EMatch e as _ -> exprsE e <> concat [maybe [] exprsE g <> exprsBody b | Arm _ _ g b <- as]
    EPipe x f -> exprsE x <> exprsE f
    _ -> []
  where
    arg = \case
      ASpread e -> exprsE e
      AExpr e -> exprsE e
    rf = \case
      RSpread e -> exprsE e
      RKV _ e -> exprsE e
      RShort _ -> []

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
  EMatch e as _ -> namesE e <> S.unions [maybe S.empty namesE g <> namesBody b | Arm _ _ g b <- as]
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

-- | The names in a type written as an expression, without those of lengths,
-- which are numbers: the `N` of `Bytes(N)` and `Array(T, N)`.
typeNames :: Expr -> S.Set String
typeNames e@(Expr _ k) = case k of
  ECall (Expr _ (EName "Bytes")) [AExpr _] -> S.empty
  ECall (Expr _ (EName "Array")) [AExpr t, AExpr _] -> typeNames t
  ECall (Expr _ (EName c)) as
    | c `elem` builtinTypes -> S.unions [case a of AExpr t -> typeNames t; ASpread t -> namesE t | a <- as]
  ERec fs -> S.unions [case f of RKV _ t -> typeNames t; RSpread t -> namesE t; RShort x -> S.singleton x | f <- fs]
  _ -> namesE e
