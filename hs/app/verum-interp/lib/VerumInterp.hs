{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE NoOverloadedStrings #-}

-- | A reference interpreter for a part of Verum.
--
-- It runs a program from its syntax tree, as the language reference describes
-- it, so that the emitted contract can be compared with the program that was
-- written: see @specs/verum-reference-interpreter.md@. It shares the lexer and
-- the parser with the compiler, and must use nothing else of it: a mistake in
-- the lowering would otherwise be on both sides. A test reads these imports.
--
-- It is slow and simple on purpose. It also evaluates every claim that the
-- verifier proves, so a false one shows a mistake in the verifier.
module VerumInterp
  ( Stop (..)
  , Val (..)
  , Program
  , Fun (..)
  , ArgT (..)
  , Live
  , Call (..)
  , Result (..)
  , load
  , funs
  , inputs
  , publication
  , start
  , call
  , due
  , numbers
  , addresses
  , literals
  , Reading (..)
  , look
  , showStop
  )
where

import Control.Monad
import Control.Monad.State.Strict
import Data.List (sortOn)
import qualified Data.Map.Strict as M
import Data.Maybe (fromMaybe, isNothing)
import qualified Data.Set as S
import Numeric (readHex)
import Reach.Verum.Lexer (lexVerum)
import Reach.Verum.Parser (parseVerum)
import Reach.Verum.Syntax

-- | Why a run stopped.
data Stop
  = -- | A `check`, an `enforce`, the caller's rule or the payment refuses the
    -- call. Nothing changes.
    Refused String
  | -- | Something that the verifier proves is false.
    FalseClaim Pos String
  | -- | The interpreter does not support this. It is never skipped.
    Unsupported Pos String
  | -- | The program or the interpreter makes no sense here.
    Broken Pos String
  deriving (Eq, Show)

showStop :: Stop -> String
showStop = \case
  Refused m -> "refused: " <> m
  FalseClaim p m -> "a claim that the verifier proves is false, " <> at p m
  Unsupported p m -> "not supported by the interpreter, " <> at p m
  Broken p m -> "cannot run, " <> at p m
  where
    at (Pos l _) m = "line " <> show l <> ": " <> m

data Val
  = VUInt Integer
  | VBool Bool
  | VAddr Integer
  | VUnit
  | VStr String
  | VTuple [Val]
  | VRec (M.Map String Val)
  | VData String (Maybe Val)
  | VFun ([Val] -> Run Val)
  | VMap Int

instance Show Val where
  show = \case
    VUInt n -> show n
    VBool b -> if b then "true" else "false"
    VAddr a -> "account " <> show a
    VUnit -> "()"
    VStr s -> show s
    VTuple vs -> show vs
    VRec m -> show (M.toList m)
    VData c mv -> c <> maybe "" (\v -> "(" <> show v <> ")") mv
    VFun _ -> "a function"
    VMap i -> "map " <> show i

data World = World
  { w_balance :: Integer
  , w_paid :: M.Map Integer Integer
  , w_maps :: M.Map Int (M.Map Integer Val)
  , w_answer :: Maybe Val
  , w_views :: M.Map (String, String) Val
  }

-- | A refusal or a failure discards the world, so that nothing changes.
type Run = StateT World (Either Stop)

data Env = Env
  { e_vars :: M.Map String Val
  , e_types :: M.Map String Type
  , e_max :: Integer
  }

stop :: Stop -> Run a
stop = lift . Left

--- Expressions

bind :: [(String, Val)] -> Env -> Env
bind xs e = e {e_vars = M.union (M.fromList xs) (e_vars e)}

-- | The literals are written in decimal or in hexadecimal.
number :: String -> Integer
number s = case filter (/= '_') s of
  '0' : x : h | x `elem` "xX" -> fst (head (readHex h))
  d -> read d

expr :: Env -> Expr -> Run Val
expr env (Expr p k) = case k of
  EName x -> case M.lookup x (e_vars env) of
    Just v -> return v
    Nothing -> stop $ Broken p ("`" <> x <> "` has no value here")
  ENum n -> return $ VUInt (number n)
  EStr s -> return $ VStr s
  EBool b -> return $ VBool b
  EUnit -> return VUnit
  ETuple es -> VTuple <$> mapM (expr env) es
  ERec fs -> record env fs
  ECtorRec c fs -> VData c . Just <$> record env fs
  EBin o a b -> binary env p o a b
  ENot a -> VBool . not <$> bool env a
  -- Its argument is a type.
  ECall (Expr _ (EDot (Expr _ (EName "Map")) "new")) _ -> do
    n <- gets $ M.size . w_maps
    modify $ \w -> w {w_maps = M.insert n M.empty (w_maps w)}
    return $ VMap n
  ECall f as -> args env as >>= apply env f
  EDot (Expr _ (EName "UInt")) "max" -> return $ VUInt (e_max env)
  EDot a f ->
    expr env a >>= \case
      VRec m | Just v <- M.lookup f m -> return v
      v -> stop $ Unsupported p ("`." <> f <> "` of " <> show v)
  EIndex a i -> do
    m <- expr env a
    ix <- expr env i
    case (m, ix) of
      (VMap n, VAddr key) -> do
        es <- gets $ M.findWithDefault M.empty n . w_maps
        return $ maybe (VData "None" Nothing) (VData "Some" . Just) (M.lookup key es)
      (VTuple vs, VUInt n) | n < fromIntegral (length vs) -> return $ vs !! fromIntegral n
      _ -> stop $ Unsupported p ("an index of " <> show m)
  ELam ps b -> return $ lambda env ps Nothing b
  EIf c t e -> do
    x <- bool env c
    value env (if x then t else e)
  EMatch e arms _ -> expr env e >>= match env p arms
  -- `x |> f(a)` is `f(x, a)`.
  EPipe x (Expr _ (ECall f as)) -> do
    v <- expr env x
    vs <- args env as
    apply env f (v : vs)
  EPipe x f -> expr env x >>= \v -> apply env f [v]
  EArr _ -> stop $ Unsupported p "arrays"

args :: Env -> [Arg] -> Run [Val]
args env = mapM $ \case
  AExpr e -> expr env e
  ASpread (Expr p _) -> stop $ Unsupported p "a spread argument"

record :: Env -> [RField] -> Run Val
record env fs = VRec <$> foldM field M.empty fs
  where
    field m = \case
      RSpread e@(Expr p _) ->
        expr env e >>= \case
          VRec r -> return $ M.union r m
          _ -> stop $ Broken p "a spread of something that is not a record"
      RKV key e -> (\v -> M.insert key v m) <$> expr env e
      RShort key -> (\v -> M.insert key v m) <$> expr env (Expr (Pos 0 0) (EName key))

bool :: Env -> Expr -> Run Bool
bool env e@(Expr p _) =
  expr env e >>= \case
    VBool b -> return b
    v -> stop $ Broken p ("expected a Bool, and found " <> show v)

uint :: Env -> Expr -> Run Integer
uint env e@(Expr p _) =
  expr env e >>= \case
    VUInt n -> return n
    v -> stop $ Broken p ("expected a UInt, and found " <> show v)

binary :: Env -> Pos -> String -> Expr -> Expr -> Run Val
binary env p o a b = case o of
  -- The right side counts only when the left side does not decide.
  "&&" -> bool env a >>= \x -> if x then VBool <$> bool env b else return (VBool False)
  "||" -> bool env a >>= \x -> if x then return (VBool True) else VBool <$> bool env b
  "==" -> VBool <$> same
  "!=" -> VBool . not <$> same
  "<" -> order (<)
  "<=" -> order (<=)
  ">" -> order (>)
  ">=" -> order (>=)
  "+" -> exact (\x y -> Just (x + y)) "an addition overflows"
  "-" -> exact (\x y -> Just (x - y)) "a subtraction underflows"
  "*" -> exact (\x y -> Just (x * y)) "a multiplication overflows"
  "/" -> exact (\x y -> if y == 0 then Nothing else Just (x `div` y)) "a division by zero"
  "%" -> exact (\x y -> if y == 0 then Nothing else Just (x `mod` y)) "a remainder of a division by zero"
  _ -> stop $ Unsupported p ("the operator `" <> o <> "`")
  where
    order f = (\x y -> VBool (f x y)) <$> uint env a <*> uint env b
    exact f m = do
      x <- uint env a
      y <- uint env b
      case f x y of
        Just z | z >= 0 && z <= e_max env -> return $ VUInt z
        _ -> stop $ FalseClaim p (m <> ": " <> show x <> " " <> o <> " " <> show y)
    same = do
      x <- expr env a
      y <- expr env b
      maybe (stop $ Broken p ("a comparison of " <> show x <> " and " <> show y)) return (equal x y)

-- | Equality of two values of the same type.
equal :: Val -> Val -> Maybe Bool
equal x y = case (x, y) of
  (VUInt a, VUInt b) -> Just $ a == b
  (VBool a, VBool b) -> Just $ a == b
  (VAddr a, VAddr b) -> Just $ a == b
  (VUnit, VUnit) -> Just True
  (VTuple as, VTuple bs) | length as == length bs -> and <$> zipWithM equal as bs
  (VRec a, VRec b) | M.keys a == M.keys b -> and <$> zipWithM equal (M.elems a) (M.elems b)
  _ -> Nothing

-- | A call of a built-in function, or of a function of the program.
apply :: Env -> Expr -> [Val] -> Run Val
apply env f@(Expr p k) vs = case (k, vs) of
  (EName "assert", VBool b : m) -> claim b ("assert" <> message m) >> return VUnit
  (EName "check", VBool b : m) -> require b ("check" <> message m) >> return VUnit
  (EName "enforce", VBool b : m) -> require b ("enforce" <> message m) >> return VUnit
  (EName "reveal", [v]) -> return v
  (EName "balance", []) -> VUInt <$> gets w_balance
  (EName "isSome", [VData c _]) -> return $ VBool (c == "Some")
  (EName "isNone", [VData c _]) -> return $ VBool (c == "None")
  (EName "fromSome", [VData "Some" (Just v), _]) -> return v
  (EName "fromSome", [VData "None" _, d]) -> return d
  -- The verifier proves that the order of the entries does not matter.
  (EDot (Expr _ (EName "Map")) "reduce", [VMap n, z, VFun g]) -> do
    es <- gets $ M.findWithDefault M.empty n . w_maps
    foldM (\acc v -> g [acc, v]) z (M.elems es)
  _ | builtin -> stop $ Unsupported p ("this use of a built-in function, on " <> show vs)
  _ ->
    expr env f >>= \case
      VFun g -> g vs
      v -> stop $ Broken p ("a call of " <> show v)
  where
    builtin = case k of
      EName x -> x `S.member` functions
      EDot (Expr _ (EName "Map")) _ -> True
      _ -> False
    claim b m = unless b $ stop (FalseClaim p m)
    require b m = unless b $ stop (Refused m)
    message = \case
      VStr s : _ -> ": " <> s
      _ -> ""

functions :: S.Set String
functions = S.fromList ["assert", "check", "enforce", "reveal", "balance", "isSome", "isNone", "fromSome"]

lambda :: Env -> [Param] -> Maybe Type -> Body -> Val
lambda env ps r b = VFun $ \vs -> do
  let env' = bind [(x, v) | (Param _ x _, v) <- zip ps vs] env
  when (length vs /= length ps) $ stop (Broken (Pos 0 0) "a call with another number of arguments")
  forM_ (zip ps vs) $ \(Param _ _ mt, v) -> mapM_ (hasType env' v) mt
  v <- body env' b
  mapM_ (hasType env' v) r
  return v

body :: Env -> Body -> Run Val
body env = \case
  BodyExpr e -> expr env e
  BodyBlock b -> value env b

-- | An annotation proves the refinements in its type. The compiler has checked
-- the rest of the type.
hasType :: Env -> Val -> Type -> Run ()
hasType env v (Type _ t) = case (t, v) of
  (TName n [], _) | Just t' <- M.lookup n (e_types env) -> hasType env v t'
  (TRefine x t' c@(Expr p _), _) -> do
    hasType env v t'
    ok <- bool (bind [(x, v)] env) c
    unless ok $ stop (FalseClaim p ("a refinement, of " <> show v))
  (TRec fs, VRec m) -> forM_ fs $ \(f, t') -> mapM_ (\x -> hasType env x t') (M.lookup f m)
  (TTuple ts, VTuple vs) -> zipWithM_ (hasType env) vs ts
  _ -> return ()

--- Patterns

-- | The first arm whose pattern matches, and whose guard holds, runs.
match :: Env -> Pos -> [Arm] -> Val -> Run Val
match env p arms v = case arms of
  [] -> stop $ Broken p ("no arm matches " <> show v)
  Arm _ pt g b : rest -> case pattern pt v of
    Nothing -> match env p rest v
    Just bs -> do
      let env' = bind bs env
      ok <- maybe (return True) (bool env') g
      if ok then body env' b else match env p rest v

pattern :: MPat -> Val -> Maybe [(String, Val)]
pattern pt v = case (pt, v) of
  (MWild, _) -> Just []
  (MVar x, _) -> Just [(x, v)]
  (MLit _ (LNum n), VUInt m) | number n == m -> Just []
  (MLit _ (LBool b), VBool b') | b == b' -> Just []
  (MTuple ps, VTuple vs) | length ps == length vs -> concat <$> zipWithM pattern ps vs
  (MCtor c pl, VData c' mv) | c == c' -> case (pl, mv) of
    (MPNone, _) -> Just []
    (MPOne q, Just x) -> pattern q x
    (MPRec fs, Just (VRec m)) -> concat <$> mapM (\(f, q) -> M.lookup f m >>= pattern q) fs
    _ -> Nothing
  _ -> Nothing

letPattern :: Pos -> Pat -> Val -> Run [(String, Val)]
letPattern p pt v = case (pt, v) of
  (PName x, _) -> return [(x, v)]
  (PWild, _) -> return []
  (PTuple ps, VTuple vs) | length ps == length vs -> concat <$> zipWithM (letPattern p) ps vs
  (PRec xs, VRec m) | Just vs <- mapM (`M.lookup` m) xs -> return $ zip xs vs
  _ -> stop $ Broken p ("a pattern that does not fit " <> show v)

--- Blocks

value :: Env -> Block -> Run Val
value env (Block is _) = snd <$> items env is

-- | Run items in order. The value is that of the last one, if it is an
-- expression, or an `if` with an `else`.
items :: Env -> [Item] -> Run (Env, Val)
items env0 = foldM (\(env, _) i -> item env i) (env0, VUnit)

item :: Env -> Item -> Run (Env, Val)
item env (Item p k) = case k of
  ILet _ pt e -> do
    v <- expr env e
    bs <- letPattern p pt v
    return (bind bs env, VUnit)
  IFn _ f ps r b -> return (bind [(f, lambda env ps r b)] env, VUnit)
  IType _ t d -> return $ case d of
    TDAlias ty -> (env {e_types = M.insert t ty (e_types env)}, VUnit)
    TDData vs -> (bind [(c, constructor c pl) | (_, c, pl) <- vs] env, VUnit)
  IExpr e -> (,) env <$> expr env e
  IIf c t e -> do
    x <- bool env c
    v <- case (x, e) of
      (True, _) -> value env t
      (False, Just (Right b)) -> value env b
      (False, Just (Left i)) -> snd <$> item env i
      (False, Nothing) -> return VUnit
    return (env, v)
  ITransfer a w ->
    ((,) <$> expr env a <*> expr env w) >>= \case
      (VUInt n, VAddr to) -> do
        b <- gets w_balance
        when (n > b) $ stop (FalseClaim p ("a transfer of " <> show n <> " out of " <> show b))
        modify $ \s -> s {w_balance = b - n, w_paid = M.insertWith (+) to n (w_paid s)}
        done
      _ -> stop $ Unsupported p "a transfer of anything but the network's token to an account"
  IMapSet m i e -> do
    (n, key) <- entry m i
    v <- expr env e
    modify $ \w -> w {w_maps = M.adjust (M.insert key v) n (w_maps w)}
    done
  IMapDel m i -> do
    (n, key) <- entry m i
    modify $ \w -> w {w_maps = M.adjust (M.delete key) n (w_maps w)}
    done
  IViewSet _ v f e -> do
    x <- expr env e
    modify $ \w -> w {w_views = M.insert (v, f) x (w_views w)}
    done
  _ -> stop $ Unsupported p "this step here"
  where
    done = return (env, VUnit)
    entry m i =
      ((,) <$> expr env m <*> expr env i) >>= \case
        (VMap n, VAddr key) -> return (n, key)
        _ -> stop $ Unsupported p "a map whose keys are not addresses"

constructor :: String -> Payload -> Val
constructor c = \case
  PNone -> VData c Nothing
  _ -> VFun $ \case
    [v] -> return $ VData c (Just v)
    _ -> stop $ Broken (Pos 0 0) ("`" <> c <> "` takes one value")

--- Programs

data ArgT = TUInt | TBool | TAddress | TNone
  deriving (Eq, Show)

-- | A function of an API: its name in the ABI, its arguments and its result.
data Fun = Fun
  { f_name :: String
  , f_args :: [ArgT]
  , f_res :: ArgT
  }
  deriving (Eq, Show)

data ReduceP = ReduceP
  { r_state :: [(String, Expr)]
  , r_invs :: [Expr]
  }

data Program = Program
  { p_env :: Env
  , p_inputs :: [(String, ArgT)]
  , p_views :: [(String, String, [ArgT], ArgT)]
  , p_host :: String
  , p_local :: [Item]
  , p_names :: [String]
  , p_clauses :: Clauses
  , p_before :: [Item]
  , p_reduce :: ReduceP
  , p_cases :: M.Map String (Fun, Maybe Expr, Handler)
  , p_maps :: [ArgT] -- in the order in which they are made; TNone: not a word
  , p_literals :: [Integer]
  }

funs :: Program -> [Fun]
funs p = [f | (f, _, _) <- M.elems (p_cases p)]

-- | What the participant that deploys gives to the program.
inputs :: Program -> [(String, ArgT)]
inputs = p_inputs

literals :: Program -> [Integer]
literals = p_literals

-- | Reading a program, for a network whose largest `UInt` is given. It is refused
-- if any part of it is not supported.
load :: Integer -> FilePath -> String -> Either Stop Program
load mx fp src = do
  m <- either (\(VerumError l c e) -> Left $ Broken (Pos l (fromMaybe 0 c)) e) return (lexVerum src >>= parseVerum fp)
  let Seen names used bad nums = foldMap seenItem (m_items m)
      known = S.unions [names, functions, S.fromList ["this", "interact"]]
      unknown = [(p, "`" <> x <> "`") | (p, x) <- used, not (x `S.member` known)]
  forM_ (take 1 $ sortOn (\(Pos l c, _) -> (l, c)) $ bad <> unknown) $ \(p, x) -> Left $ Unsupported p x
  let isProtocol (Item _ k) = case k of IProtocol {} -> True; _ -> False
      top = filter (not . isProtocol) (m_items m)
      env0 = Env M.empty M.empty mx
  env <- fst <$> evalStateT (items env0 top) nowhere
  case filter isProtocol (m_items m) of
    [Item _ (IProtocol _ ds ss _)] -> protocol env nums ds ss
    _ -> Left $ Unsupported (Pos 1 1) "a file without exactly one protocol"

protocol :: Env -> [Integer] -> [Decl] -> [Item] -> Either Stop Program
protocol env p_literals ds ss = do
  let p_env = env
  parts <- sequence [(,) n <$> mapM input fs | DParticipant _ n fs _ <- ds]
  p_views <-
    concat
      <$> sequence
        [ forM fs $ \case
          Field _ f (Type _ (TFun as r)) -> (,,,) v f <$> mapM word as <*> word r
          Field _ f t -> (,,,) v f [] <$> word t
          FInclude p _ -> Left $ Unsupported p "an included interface"
        | DView _ v fs _ <- ds
        ]
  apis <- fmap concat $
    forM [(a, w, fs) | DApi _ a w fs _ <- ds] $ \(a, w, fs) -> forM fs $ \case
      Field _ f (Type _ (TFun as r)) -> do
        fun <- Fun (a <> "_" <> f) <$> mapM word as <*> word r
        return ((a, f), (fun, snd <$> w))
      Field p _ _ -> Left $ Unsupported p "an API's field that is not a function"
      FInclude p _ -> Left $ Unsupported p "an included interface"
  let locals = [(who, is) | Item _ (IAt (Expr _ (EName who)) (Block is _)) <- ss]
      isAt (Item _ k) = case k of IAt {} -> True; _ -> False
  (p_host, p_names, p_clauses, is) <- case dropWhile isAt ss of
    [Item _ (IPublish (Expr _ (EName who)) ns cl (Just (Block is _)))] -> return (who, ns, cl, is)
    _ : Item p _ : _ -> Left $ Unsupported p "a step after the one that deploys the program"
    Item p _ : _ -> Left $ Unsupported p "a program that does not start with `P publishes ... { ... }`"
    [] -> Left $ Unsupported (Pos 1 1) "a program that does nothing"
  p_inputs <- maybe (Left $ Broken (Pos 1 1) (p_host <> " is not a participant")) return (lookup p_host parts)
  let p_local = concat [xs | (who, xs) <- locals, who == p_host]
      isReduce (Item _ k) = case k of IReduce {} -> True; _ -> False
      (p_before, after) = break isReduce is
  (p_reduce, hs) <- case after of
    [Item _ (IReduce st invs (Expr _ (EBool True)) hs Nothing _)] ->
      return (ReduceP st [e | e : _ <- invs], hs)
    Item p (IReduce _ _ _ _ (Just _) _) : _ -> Left $ Unsupported p "a time limit"
    Item p _ : _ -> Left $ Unsupported p "a `reduce` that ends (its condition must be `true`)"
    [] -> Left $ Unsupported (Pos 1 1) "a program without a `reduce`"
  p_cases <- fmap M.fromList $
    forM hs $ \h -> case h of
      Handler p (Expr _ (EDot (Expr _ (EName a)) f)) _ cl _ _ Nothing -> case lookup (a, f) apis of
        Nothing -> Left $ Broken p (a <> "." <> f <> " is not declared")
        Just (fun, who) -> do
          -- `by P`: only P. `by rule`: what `allowing` says. `by anyone`.
          let rule = case who of
                Just w | w `notElem` ["anyone", "rule"] -> Just $ Expr p (EBin "==" (Expr p (EName "this")) (Expr p (EName w)))
                _ -> c_allow cl
          return (f_name fun, (fun, rule, h))
      Handler p _ _ _ _ _ _ -> Left $ Unsupported p "this case"
      HCase p _ _ _ _ _ _ _ _ -> Left $ Unsupported p "a case in which a participant publishes"
  let p_maps =
        [ case t of
          [AExpr (Expr q (EName n))] -> either (const TNone) id (word (Type q (TName n [])))
          _ -> TNone
        | Item _ (ILet _ _ (Expr _ (ECall (Expr _ (EDot (Expr _ (EName "Map")) "new")) t))) <- p_before
        ]
  return Program {..}
  where
    input = \case
      Field _ f t -> (,) f <$> word t
      FInclude p _ -> Left $ Unsupported p "an included interface"

-- | A type whose values are one word in the ABI.
word :: Type -> Either Stop ArgT
word (Type p t) = case t of
  TName "UInt" [] -> return TUInt
  TName "Bool" [] -> return TBool
  TName "Address" [] -> return TAddress
  TUnit -> return TNone
  _ -> Left $ Unsupported p "this type in an interface: only UInt, Bool, Address and ()"

--- What a program uses

-- | The names it binds, the names it uses, what is not supported in it, and
-- its number literals. No name is bound twice in a scope, and the compiler has
-- checked the scopes, so one set of names is enough here.
data Seen = Seen (S.Set String) [(Pos, String)] [(Pos, String)] [Integer]

instance Semigroup Seen where
  Seen a b c d <> Seen a' b' c' d' = Seen (a <> a') (b <> b') (c <> c') (d <> d')

instance Monoid Seen where
  mempty = Seen mempty mempty mempty mempty

binds :: [String] -> Seen
binds xs = Seen (S.fromList xs) [] [] []

uses :: Pos -> String -> Seen
uses p x = Seen S.empty [(p, x)] [] []

refuse :: Pos -> String -> Seen
refuse p x = Seen S.empty [] [(p, x)] []

seenItem :: Item -> Seen
seenItem (Item p k) = case k of
  IImportList _ _ -> refuse p "`import`"
  IImportAs _ _ -> refuse p "`import`"
  ILet _ pt e -> binds (patNames pt) <> seenE e
  IFn _ f ps r b -> binds [f] <> seenLambda ps r b
  IType _ t d ->
    binds [t] <> case d of
      TDAlias ty -> seenT ty
      TDData vs -> binds [c | (_, c, _) <- vs] <> foldMap (\(_, _, pl) -> payload pl) vs
  IInterface _ _ _ _ -> refuse p "`interface`"
  IProtocol n ds ss _ -> binds [n] <> foldMap decl ds <> foldMap seenItem ss
  IExpr e -> seenE e
  IAt _ b -> seenB b
  IEach _ _ -> refuse p "`each`"
  IPublish who ns cl mb -> seenE who <> binds ns <> clauses cl <> foldMap seenB mb
  IPays {} -> refuse p "`pays`"
  ICall {} -> refuse p "`call`"
  ITransfer a b -> seenE a <> seenE b
  ILoop {} -> refuse p "`loop`"
  IReduce st invs c hs t _ ->
    binds (map fst st) <> foldMap (seenE . snd) st <> foldMap (foldMap seenE) invs <> seenE c
      <> foldMap handler hs
      <> (if isNothing t then mempty else refuse p "a time limit")
  IFork {} -> refuse p "`fork`"
  INext e -> seenE e
  IMapSet a b c -> foldMap seenE [a, b, c]
  IMapDel a b -> foldMap seenE [a, b]
  IViewSet _ _ _ e -> seenE e
  IIf c t e -> seenE c <> seenB t <> foldMap (either seenItem seenB) e
  where
    payload = \case
      PNone -> mempty
      PType t -> seenT t
      PlRec fs -> foldMap (seenT . snd) fs
    decl = \case
      DParticipant _ n fs _ -> binds [n] <> foldMap field fs
      DApi _ n _ fs _ -> binds [n] <> foldMap field fs
      DView _ n fs _ -> binds [n] <> foldMap field fs
      DEvents q _ _ _ -> refuse q "`events`"
      DOptions _ _ -> mempty
    field = \case
      Field _ _ t -> seenT t
      FInclude q _ -> refuse q "an included interface"
    clauses (Clauses a c e w) =
      foldMap seenE a <> foldMap seenB c <> foldMap seenE e <> foldMap (\(Expr q _, _) -> refuse q "a time limit") w
    handler = \case
      Handler _ f ps cl kn b t -> seenE f <> binds (kn : ps) <> clauses cl <> seenB b <> foldMap seenB t
      HCase q _ _ _ _ _ _ _ _ -> refuse q "a case in which a participant publishes"

seenB :: Block -> Seen
seenB (Block is _) = foldMap seenItem is

seenLambda :: [Param] -> Maybe Type -> Body -> Seen
seenLambda ps r b = foldMap (\(Param _ x t) -> binds [x] <> foldMap seenT t) ps <> foldMap seenT r <> seenBody b

seenBody :: Body -> Seen
seenBody = \case
  BodyExpr e -> seenE e
  BodyBlock b -> seenB b

seenT :: Type -> Seen
seenT (Type p t) = case t of
  TName n as
    | n `elem` ["UInt", "Bool", "Address"] -> mempty
    | null as -> uses p n
    | otherwise -> refuse p ("the type `" <> n <> "`")
  TUnit -> mempty
  TFun ts r -> foldMap seenT (r : ts)
  TRec fs -> foldMap (seenT . snd) fs
  TRefine x ty e -> binds [x] <> seenT ty <> seenE e
  TTuple ts -> foldMap seenT ts

seenE :: Expr -> Seen
seenE (Expr p k) = case k of
  EName x -> uses p x
  ENum n -> Seen S.empty [] [] [number n]
  EStr _ -> mempty
  EBool _ -> mempty
  EUnit -> mempty
  ETuple es -> foldMap seenE es
  EArr _ -> refuse p "arrays"
  ERec fs -> foldMap field fs
  ECtorRec c fs -> uses p c <> foldMap field fs
  EBin _ a b -> seenE a <> seenE b
  ENot a -> seenE a
  ECall (Expr _ (EDot (Expr _ (EName "Map")) "new")) as -> case as of
    [AExpr (Expr q (EName t))] -> seenT (Type q (TName t []))
    _ -> refuse p "this kind of `Map.new`"
  ECall f as -> callee f <> foldMap arg as
  EDot (Expr _ (EName "UInt")) "max" -> mempty
  EDot a _ -> seenE a
  EIndex a i -> seenE a <> seenE i
  ELam ps b -> seenLambda ps Nothing b
  EIf c t e -> seenE c <> seenB t <> seenB e
  EMatch e as _ -> seenE e <> foldMap arm as
  EPipe x f@(Expr _ (ECall _ _)) -> seenE x <> seenE f
  EPipe x f -> seenE x <> callee f
  where
    callee = \case
      Expr _ (EDot (Expr _ (EName "Map")) "reduce") -> mempty
      Expr q (EDot (Expr _ (EName x)) f) -> refuse q ("`" <> x <> "." <> f <> "`")
      Expr q (EDot _ f) -> refuse q ("the method `" <> f <> "`")
      f -> seenE f
    arg = \case
      AExpr e -> seenE e
      ASpread (Expr q _) -> refuse q "a spread argument"
    field = \case
      RSpread e -> seenE e
      RKV _ e -> seenE e
      RShort x -> uses p x
    arm (Arm _ pt g b) = binds (matchNames pt) <> foldMap seenE g <> seenBody b

patNames :: Pat -> [String]
patNames = \case
  PName x -> [x]
  PWild -> []
  PTuple ps -> concatMap patNames ps
  PRec xs -> xs

matchNames :: MPat -> [String]
matchNames = \case
  MWild -> []
  MVar x -> [x]
  MLit _ _ -> []
  MTuple ps -> concatMap matchNames ps
  MCtor _ pl -> case pl of
    MPNone -> []
    MPOne q -> matchNames q
    MPRec fs -> concatMap (matchNames . snd) fs

--- Running

-- | A deployed program: everything that the contract would remember.
data Live = Live
  { l_program :: Program
  , l_env :: Env
  , l_state :: [Val]
  , l_world :: World
  }

data Call = Call
  { c_fun :: String
  , c_who :: Integer
  , c_value :: Integer
  , c_args :: [Val]
  }

data Result = Result
  { res_answer :: Val
  , res_paid :: M.Map Integer Integer
  , res_balance :: Integer
  }
  deriving (Show)

-- | No network has more money than this.
allMoney :: Integer
allMoney = 2 ^ (256 :: Integer) - 1

pay :: Env -> Maybe Expr -> Integer -> Run ()
pay env mp sent = do
  owed <- maybe (return 0) price mp
  when (sent /= owed) $ stop (Refused ("the payment is " <> show owed))
  b <- gets w_balance
  when (b + sent > allMoney) $ stop (Refused "nobody has that much")
  modify $ \w -> w {w_balance = b + sent}
  where
    price e@(Expr p _) =
      expr env e >>= \case
        VUInt n -> return n
        _ -> stop $ Unsupported p "a payment in anything but the network's token"

nowhere :: World
nowhere = World 0 M.empty M.empty Nothing M.empty

-- | The program's names for the account that runs a step.
acting :: Program -> Integer -> Env
acting pr who = bind [(p_host pr, VAddr who), ("this", VAddr who)] (p_env pr)

-- | What the participant that deploys publishes, given its inputs.
publication :: Program -> Integer -> [Val] -> Either Stop [Val]
publication pr who vs = flip evalStateT nowhere $ do
  let interact_ = VRec $ M.fromList $ zip (map fst (p_inputs pr)) vs
  (env, _) <- items (bind [("interact", interact_)] (acting pr who)) (p_local pr)
  forM (p_names pr) $ \x -> expr env (Expr (Pos 0 0) (EName x))

-- | Deploy the program, from an account, with a payment and what is published.
start :: Program -> Integer -> Integer -> [Val] -> Either Stop Live
start pr who sent pub = do
  let env = bind (zip (p_names pr) pub) (acting pr who)
      run = do
        mapM_ (value env) (c_check (p_clauses pr))
        pay env (c_pay (p_clauses pr)) sent
        (env', _) <- items env (p_before pr)
        st <- mapM (expr env' . snd) (r_state (p_reduce pr))
        invariants pr env' st
        return (env', st)
  ((env', st), w) <- runStateT run nowhere
  return $ Live pr env' st w

inState :: Program -> Env -> [Val] -> Env
inState pr env st = bind (zip (map fst (r_state (p_reduce pr))) st) env

invariants :: Program -> Env -> [Val] -> Run ()
invariants pr env st = forM_ (r_invs (p_reduce pr)) $ \e@(Expr p _) -> do
  ok <- bool (inState pr env st) e
  unless ok $ stop (FalseClaim p "an invariant")

-- | What a call runs with: its environment, the rule on who may call, its
-- clauses, the name of its answer, and its block.
ready :: Live -> Call -> Either Stop (Env, Maybe Expr, Clauses, String, [Item])
ready (Live pr env st _) (Call fn who _ vs) = case M.lookup fn (p_cases pr) of
  Just (_, rule, Handler _ _ ps cl kn (Block is _) _) ->
    return (bind (("this", VAddr who) : zip ps vs) (inState pr env st), rule, cl, kn, is)
  _ -> Left $ Broken (Pos 0 0) ("no function " <> fn)

-- | What a call has to pay, if that can be said.
due :: Live -> Call -> Maybe Integer
due l c = case ready l c of
  Right (env, _, Clauses {c_pay = Just e}, _, _) -> case evalStateT (expr env e) (l_world l) of
    Right (VUInt n) -> Just n
    _ -> Nothing
  Right _ -> Just 0
  Left _ -> Nothing

-- | Make a call. A refused one leaves the program as it was.
call :: Live -> Call -> Either Stop (Live, Result)
call l@(Live pr env0 st0 w0) c = do
  (env, rule, cl, kn, is) <- ready l c
  let answer = VFun $ \case
        [v] -> modify (\w -> w {w_answer = Just v}) >> return VUnit
        _ -> stop $ Broken (Pos 0 0) "an answer is one value"
      run = do
        forM_ rule $ \e -> do
          ok <- bool env e
          unless ok $ stop (Refused "the rule on who may call")
        mapM_ (value env) (c_check cl)
        pay env (c_pay cl) (c_value c)
        case reverse is of
          Item p (INext e) : before -> do
            (env', _) <- items (bind [(kn, answer)] env) (reverse before)
            v <- expr env' e
            st <- case (length st0, v) of
              (0, VUnit) -> return []
              (1, _) -> return [v]
              (n, VTuple vs) | length vs == n -> return vs
              _ -> stop $ Broken p "a new state of another size"
            invariants pr env0 st
            return st
          _ -> stop $ Broken (Pos 0 0) "a case without `next`"
  (st, w) <- runStateT run w0 {w_paid = M.empty, w_answer = Nothing}
  a <- maybe (Left $ Broken (Pos 0 0) (c_fun c <> " gave no answer")) return (w_answer w)
  return (Live pr env0 st w, Result a (w_paid w) (w_balance w))

--- What can be seen

-- | The numbers in the state, to choose arguments near them.
numbers :: Live -> [Integer]
numbers l = w_balance (l_world l) : concatMap go (remembered l)
  where
    go = \case
      VUInt n -> [n]
      VTuple vs -> concatMap go vs
      VRec m -> concatMap go (M.elems m)
      VData _ mv -> maybe [] go mv
      _ -> []

addresses :: Live -> [Integer]
addresses l = concatMap go (remembered l)
  where
    go = \case
      VAddr a -> [a]
      VTuple vs -> concatMap go vs
      VRec m -> concatMap go (M.elems m)
      VData _ mv -> maybe [] go mv
      _ -> []

remembered :: Live -> [Val]
remembered l =
  l_state l
    <> concatMap M.elems (M.elems (w_maps (l_world l)))
    <> [v | x <- p_names (l_program l), Just v <- [M.lookup x (e_vars (l_env l))]]

-- | Something that anyone can read from the contract.
data Reading
  = -- | a view's function and its arguments
    ReadView String [ArgT] [Val] (Either Stop Val)
  | -- | an entry of the map with this number
    ReadMap Int Integer (Maybe Val)

-- | Every view, for each of the accounts and some numbers, and every map whose
-- values are one word.
look :: [Integer] -> Live -> [Reading]
look who l = concatMap view (p_views pr) <> concat (zipWith entries [0 ..] (p_maps pr))
  where
    pr = l_program l
    w = l_world l
    view (v, f, ts, _) =
      [ ReadView (v <> "_" <> f) ts vs $ case M.lookup (v, f) (w_views w) of
        Nothing -> Left $ Refused "a view that is not set"
        Just (VFun g) -> evalStateT (g vs) w
        Just x -> return x
      | vs <- mapM samples ts
      ]
    samples = \case
      TUInt -> map VUInt [0, 1, e_max (p_env pr)]
      TBool -> map VBool [False, True]
      _ -> map VAddr who
    entries _ TNone = []
    entries n _ = [ReadMap n a (M.lookup a (M.findWithDefault M.empty n (w_maps w))) | a <- who]
