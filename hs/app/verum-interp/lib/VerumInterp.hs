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
  ( Pos (..)
  , Stop (..)
  , Why (..)
  , Val (..)
  , Program
  , Fun (..)
  , ArgT (..)
  , Live
  , Call (..)
  , Result (..)
  , load
  , funs
  , stepNames
  , parts
  , notEvaluated
  , eventNames
  , begin
  , call
  , due
  , Open (..)
  , open
  , ended
  , heldBy
  , elsewhere
  , honest
  , deviate
  , numbers
  , addresses
  , literals
  , timed
  , Reading (..)
  , look
  , remembered
  , showStop
  , whyName
  )
where

import Control.Monad
import Control.Monad.State.Strict
import Data.List (nub, sortOn)
import qualified Data.Map.Strict as M
import Data.Maybe (fromMaybe, isJust, mapMaybe)
import qualified Data.Set as S
import Numeric (readHex)
import Reach.Verum.Lexer (lexVerum)
import Reach.Verum.Parser (parseVerum)
import Reach.Verum.Syntax

-- | Why a run stopped.
data Stop
  = -- | The program refuses the call. Nothing changes.
    Refused Why String
  | -- | Something that the verifier proves is false.
    FalseClaim Pos String
  | -- | The interpreter does not support this. It is never skipped.
    Unsupported Pos String
  | -- | The program or the interpreter makes no sense here.
    Broken Pos String
  deriving (Eq, Show)

-- | What refuses a call.
data Why
  = -- | the program does not wait for this step, or has ended
    ByState
  | -- | too early, or too late
    ByTime
  | -- | the rule on who may call
    ByCaller
  | -- | a `check` or an `enforce`
    ByCheck
  | ByPayment
  | -- | a commitment that is opened with other values
    ByCommitment
  deriving (Eq, Show)

whyName :: Why -> String
whyName = \case
  ByState -> "state"
  ByTime -> "time"
  ByCaller -> "caller"
  ByCheck -> "check"
  ByPayment -> "payment"
  ByCommitment -> "commitment"

showStop :: Stop -> String
showStop = \case
  Refused _ m -> "refused: " <> m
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
  | VToken Integer
  | -- | A hash: of these values, or a number that is the hash of nothing known.
    -- Two hashes are equal only if the values are: collisions are not modelled.
    VDigest (Either Integer [Val])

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
    VToken t -> "token " <> show t
    VDigest (Left n) -> "digest " <> show n
    VDigest (Right vs) -> "digest of " <> show vs

-- | The network's token, or another one.
type Currency = Maybe Integer

data World = World
  { w_balances :: M.Map Currency Integer
  , w_paid :: [(Integer, Currency, Integer)] -- the last one first
  , w_maps :: M.Map Int (M.Map Integer Val)
  , w_answer :: Maybe Val
  , w_views :: M.Map (String, String) Val
  , w_events :: [(String, [Val])] -- the last one first
  , -- | code that a participant runs before its next step, the last one first.
    -- It only chooses what to publish: the contract does not know of it.
    w_local :: [(String, Env, Block)]
  , -- | the number of the block of this call. Nothing: there is no call yet.
    w_now :: Maybe Integer
  }

-- | A refusal or a failure discards the world, so that nothing changes.
type Run = StateT World (Either Stop)

data Env = Env
  { e_vars :: M.Map String Val
  , e_types :: M.Map String Type
  , e_max :: Integer
  , -- | what `next` does, in a `loop` or a `reduce`
    e_next :: Maybe (Val -> Run Wait)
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
  -- Proved about who knows what, which a run does not show: `notEvaluated`.
  ECall (Expr _ (EName "unknowable")) _ -> return VUnit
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
  -- Only in an amount: see `seenAmount`.
  EArr es -> VTuple <$> args env es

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
  (VToken a, VToken b) -> Just $ a == b
  (VDigest (Left a), VDigest (Left b)) -> Just $ a == b
  (VDigest (Right a), VDigest (Right b)) -> equal (VTuple a) (VTuple b)
  (VDigest _, VDigest _) -> Just False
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
  (EName "balance", []) -> VUInt <$> held Nothing
  (EName "balance", [VToken t]) -> VUInt <$> held (Just t)
  (EName "thisConsensusTime", []) ->
    gets w_now >>= maybe (stop $ Broken p "a time before any call") (return . VUInt)
  (EName "makeEnum", [VUInt n]) ->
    return $ VTuple (VFun (isBelow n) : map VUInt [x | n > 0, x <- [0 .. n - 1]])
  (EName "makeCommitment", [VRec i, x]) | Just (VFun random) <- M.lookup "random" i -> do
    salt <- random []
    return $ VTuple [VDigest (Right [salt, x]), salt]
  (EName "checkCommitment", [c, salt, x]) -> do
    unless (equal c (VDigest (Right [salt, x])) == Just True) $
      stop (Refused ByCommitment "the commitment is to other values")
    return VUnit
  (EName "isSome", [VData c _]) -> return $ VBool (c == "Some")
  (EName "isNone", [VData c _]) -> return $ VBool (c == "None")
  (EName "fromSome", [VData "Some" (Just v), _]) -> return v
  (EName "fromSome", [VData "None" _, d]) -> return d
  -- The verifier proves that the order of the entries does not matter.
  (EDot (Expr _ (EName "Map")) "reduce", [VMap n, z, VFun g]) -> do
    es <- gets $ M.findWithDefault M.empty n . w_maps
    foldM (\acc v -> g [acc, v]) z (M.elems es)
  (EDot (Expr _ (EName "Map")) "count", [VMap n, VFun g]) -> do
    es <- gets $ M.findWithDefault M.empty n . w_maps
    has <- forM (M.elems es) $ \v ->
      g [v] >>= \case
        VBool b -> return b
        x -> stop $ Broken p ("a count of " <> show x)
    return $ VUInt (fromIntegral (length (filter id has)))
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
    require b m = unless b $ stop (Refused ByCheck m)
    isBelow n = \case
      [VUInt x] -> return $ VBool (x < n)
      _ -> stop $ Broken p "an enumeration of something that is not a UInt"
    message = \case
      VStr s : _ -> ": " <> s
      _ -> ""

functions :: S.Set String
functions =
  S.fromList
    ["assert", "check", "enforce", "reveal", "balance", "thisConsensusTime", "isSome", "isNone", "fromSome", "makeEnum", "makeCommitment", "checkCommitment"]

held :: Currency -> Run Integer
held c = gets $ M.findWithDefault 0 c . w_balances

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
      (v, VAddr to) | Just as <- amounts v -> forM_ as (give p to) >> done
      _ -> stop $ Broken p "a transfer of something that is not an amount, or not to an account"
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

-- | What `paying` and `transfer` are given: `n`, or `[n, [m, token]]`.
amounts :: Val -> Maybe [(Currency, Integer)]
amounts = \case
  VUInt n -> Just [(Nothing, n)]
  VTuple vs -> forM vs $ \case
    VUInt n -> Just (Nothing, n)
    VTuple [VUInt n, VToken t] -> Just (Just t, n)
    _ -> Nothing
  _ -> Nothing

give :: Pos -> Integer -> (Currency, Integer) -> Run ()
give p to (c, n) = do
  b <- held c
  when (n > b) $ stop (FalseClaim p ("a transfer of " <> show n <> " out of " <> show b))
  modify $ \s -> s {w_balances = M.insert c (b - n) (w_balances s), w_paid = (to, c, n) : w_paid s}

constructor :: String -> Payload -> Val
constructor c = \case
  PNone -> VData c Nothing
  _ -> VFun $ \case
    [v] -> return $ VData c (Just v)
    _ -> stop $ Broken (Pos 0 0) ("`" <> c <> "` takes one value")

--- Programs

-- | Types whose values are one word in the ABI.
data ArgT = TUInt | TBool | TAddress | TToken | TDigest | TBytes Int | TNone
  deriving (Eq, Show)

-- | A function of an API: its name in the ABI, its arguments and its result.
data Fun = Fun
  { f_name :: String
  , f_args :: [ArgT]
  , f_res :: ArgT
  }
  deriving (Eq, Show)

-- | What the steps of a protocol need to know of its declarations.
data Decls = Decls
  { d_parts :: [(String, [(String, Bool, ArgT)])]
  , -- | by API and function; and the participant that alone may call it
    d_apis :: M.Map (String, String) (Fun, Maybe String)
  , d_end :: Pos
  }

data Program = Program
  { p_env :: Env
  , p_decls :: Decls
  , p_views :: [(String, String, [ArgT], ArgT)]
  , p_events :: [(String, [ArgT])]
  , p_funs :: [Fun]
  , p_steps :: [String]
  , p_first :: (Wait, World)
  , p_maps :: [ArgT] -- in the order in which they are made; TNone: not a word
  , p_literals :: [Integer]
  , p_timed :: Bool
  , p_notEvaluated :: [(Pos, String)]
  }

-- | The functions of its APIs that some step waits for.
funs :: Program -> [Fun]
funs = p_funs

-- | The steps of participants, and those after a time limit, in the order of
-- the text and without the one that deploys. Each is named after its line.
stepNames :: Program -> [String]
stepNames = p_steps

-- | What each participant's frontend gives to it. True: a function.
parts :: Program -> [(String, [(String, Bool, ArgT)])]
parts = d_parts . p_decls

literals :: Program -> [Integer]
literals = p_literals

timed :: Program -> Bool
timed = p_timed

eventNames :: Program -> [(String, [ArgT])]
eventNames = p_events

-- | Claims that running the program says nothing about.
notEvaluated :: Program -> [(Pos, String)]
notEvaluated = p_notEvaluated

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
      env0 = Env M.empty M.empty mx Nothing
  env <- fst <$> evalStateT (items env0 top) nowhere
  case filter isProtocol (m_items m) of
    [Item _ (IProtocol _ ds ss end)] -> protocol env nums ds ss end
    _ -> Left $ Unsupported (Pos 1 1) "a file without exactly one protocol"

protocol :: Env -> [Integer] -> [Decl] -> [Item] -> Pos -> Either Stop Program
protocol env p_literals ds ss d_end = do
  d_parts <- sequence [(,) n <$> mapM input fs | DParticipant _ n fs _ <- ds]
  let tokens = [() | (_, fs) <- d_parts, (_, _, TToken) <- fs]
  when (length tokens > 1) $ Left $ Unsupported (Pos 1 1) "a program with more than one token"
  p_views <-
    concat
      <$> sequence
        [ forM fs $ \case
          Field _ f _ (Type _ (TFun as r)) -> (,,,) v f <$> mapM word as <*> word r
          Field _ f _ t -> (,,,) v f [] <$> word t
          FInclude p _ -> Left $ Unsupported p "an included interface"
        | DView _ v fs _ <- ds
        ]
  d_apis <- fmap (M.fromList . concat) $
    forM [(a, w, fs) | DApi _ a w fs _ <- ds] $ \(a, w, fs) -> forM fs $ \case
      Field _ f _ (Type _ (TFun as r)) -> do
        fun <- Fun (a <> "_" <> f) <$> mapM word as <*> word r
        let only = case w of
              Just (_, x) | x `notElem` ["anyone", "rule"] -> Just x
              _ -> Nothing
        return ((a, f), (fun, only))
      Field p _ _ _ -> Left $ Unsupported p "an API's field that is not a function"
      FInclude p _ -> Left $ Unsupported p "an included interface"
  p_events <- sequence [(,) (e <> "_" <> f) <$> mapM word ts | DEvents _ e fs _ <- ds, (_, f, ts) <- fs]
  let emit e f = VFun $ \vs -> modify (\w -> w {w_events = (e <> "_" <> f, vs) : w_events w}) >> return VUnit
      p_env = bind [(e, VRec $ M.fromList [(f, emit e f) | (_, f, _) <- fs]) | DEvents _ e fs _ <- ds] env
      p_decls = Decls {..}
      found = foldMap stepsIn ss
      p_funs = nub [f | FApi a <- found, Just (f, _) <- [M.lookup a d_apis]]
      p_timed = or [True | FLimit <- found]
      p_notEvaluated = [(p, x) | FClaim p x <- found]
      isAt (Item _ k) = case k of IAt {} -> True; _ -> False
      p_steps = drop 1 [who <> "@" <> show l | FStep who (Pos l _) <- found]
      linesUsed = [p | FStep _ p <- found]
  forM_ (zip linesUsed (drop 1 linesUsed)) $ \(Pos l _, p@(Pos l' _)) ->
    when (l == l') $ Left $ Unsupported p "two steps on one line"
  first <- case dropWhile isAt ss of
    Item _ (IPublish _ _ (Clauses {c_within = Nothing}) b) : _ -> return $ maybe [] itemsOf b
    Item p _ : _ -> Left $ Unsupported p "a program that does not start with `P publishes ... { ... }`"
    [] -> Left $ Unsupported (Pos 1 1) "a program that does nothing"
  p_first <- runStateT (steps p_decls p_env ss (const (finish p_decls))) nowhere
  let p_maps =
        [ case t of
          [AExpr (Expr q (EName n))] -> either (const TNone) id (word (Type q (TName n [])))
          _ -> TNone
        | Item _ (ILet _ _ (Expr _ (ECall (Expr _ (EDot (Expr _ (EName "Map")) "new")) t))) <- first
        ]
  return Program {..}
  where
    input = \case
      Field _ f _ (Type _ (TFun _ r)) -> (,,) f True <$> word r
      Field _ f _ t -> (,,) f False <$> word t
      -- The only included interface that `seenItem` lets through.
      FInclude _ _ -> return ("random", True, TUInt)

-- | A type whose values are one word in the ABI.
word :: Type -> Either Stop ArgT
word (Type p t) = case t of
  TName "UInt" [] -> return TUInt
  TName "Bool" [] -> return TBool
  TName "Address" [] -> return TAddress
  TName "Token" [] -> return TToken
  TName "Digest" [] -> return TDigest
  TName "Bytes" [TANum n] | number n >= 1 && number n <= 32 -> return $ TBytes (fromIntegral (number n))
  TUnit -> return TNone
  _ -> Left $ Unsupported p "this type in an interface: only UInt, Bool, Address, Token, Digest, Bytes of up to 32 and ()"

itemsOf :: Block -> [Item]
itemsOf (Block is _) = is

-- | What the steps of a protocol are, from its text.
data Found
  = FStep String Pos
  | FApi (String, String)
  | FLimit
  | FClaim Pos String

stepsIn :: Item -> [Found]
stepsIn (Item p k) = case k of
  IPublish (Expr _ (EName who)) _ cl b -> FStep who p : limit cl <> block b
  ICall f _ _ _ b -> called f <> block b
  IFork hs _ _ -> foldMap handler hs
  ILoop _ _ _ b -> block (Just b)
  IReduce _ _ _ hs t _ -> foldMap handler hs <> foldMap after t
  IIf _ t e -> block (Just t) <> foldMap (either stepsIn (block . Just)) e
  IExpr (Expr _ (ECall (Expr _ (EName "unknowable")) _)) -> [FClaim p "`unknowable`"]
  _ -> []
  where
    block = foldMap (foldMap stepsIn . itemsOf)
    limit cl = case c_within cl of
      Just (_, ElseExpr (Expr q _)) -> [FLimit, FStep "closeTo" q]
      _ -> []
    called = \case
      Expr _ (EDot (Expr _ (EName a)) f) -> [FApi (a, f)]
      _ -> []
    handler = \case
      Handler _ f _ _ _ b t -> called f <> block (Just b) <> block t
      _ -> []
    after = \case
      ReduceTimeout _ _ (Expr q (EName who)) b -> FLimit : FStep who q : block b
      _ -> []

--- Steps

-- | What a program waits for. Nothing open: it has ended.
data Wait = Wait
  { wt_open :: [Step]
  , wt_env :: Env
  }

-- | Something that may happen next.
data Step = Step
  { s_name :: String
  , -- | the participant that takes it, and the names of what it publishes
    s_part :: Maybe (String, [String])
  , -- | who may take it; Nothing: anyone
    s_who :: Maybe [Integer]
  , -- | possible before this time (False), or from then on (True)
    s_limit :: Maybe (Bool, Integer)
  , s_env :: Integer -> [Val] -> Env
  , s_rule :: Maybe Expr
  , s_clauses :: Clauses
  , s_then :: Env -> Run Wait
  }

-- | Run steps until the program waits. What is given last is what follows them.
steps :: Decls -> Env -> [Item] -> (Env -> Run Wait) -> Run Wait
steps d env is0 k = case is0 of
  [] -> k env
  Item p i : is ->
    let rest e = steps d e is k
        within e b = steps d e (maybe [] itemsOf b) rest
     in case i of
          IAt (Expr _ (EName who)) b -> do
            modify $ \w -> w {w_local = (who, env, b) : w_local w}
            rest env
          IPublish (Expr _ (EName who)) ns cl b -> do
            l <- mapM (timeLimit env . fst) (c_within cl)
            late <- case (l, snd <$> c_within cl) of
              (Just t, Just (ElseExpr (Expr q (ECall _ (AExpr to : _))))) -> return [closing d env q to t]
              (Nothing, _) -> return []
              _ -> stop $ Unsupported p "this after a time limit"
            return $ Wait (publish env p who ns cl ((,) False <$> l) (`within` b) : late) env
          ICall f ps cl kn b -> do
            s <- api d env p f ps cl kn Nothing (`within` b)
            return $ Wait [s] env
          IFork hs Nothing _ -> do
            ss <- forM hs $ \case
              Handler q f ps cl kn b t -> api d env q f ps cl kn Nothing $ \e ->
                steps d e (itemsOf b) $ \e' -> case t of
                  Nothing -> rest e'
                  Just (Block js _) -> steps d e' js (const (finish d))
              HCase q _ _ _ _ _ _ _ _ -> stop $ Unsupported q "a case in which a participant publishes"
            return $ Wait ss env
          ILoop st invs c b -> loop env st invs c (\e -> steps d e (itemsOf b) noNext) rest
          IReduce st invs c hs t _ -> loop env st invs c (cases hs t) rest
          INext e | null is, Just next <- e_next env -> expr env e >>= next
          INext _ -> stop $ Broken p "`next` where no round ends"
          -- It may hold steps, or a `next`.
          IIf c t e -> do
            x <- bool env c
            let branch = case (x, e) of
                  (True, _) -> itemsOf t
                  (False, Just (Right b)) -> itemsOf b
                  (False, Just (Left j)) -> [j]
                  (False, Nothing) -> []
            steps d env branch (const (rest env))
          _ -> item env (Item p i) >>= rest . fst
  where
    noNext _ = stop $ Broken (d_end d) "a round without `next`"
    cases hs t e = do
      l <- forM t $ \(ReduceTimeout _ x _ _) -> timeLimit e x
      ss <- forM hs $ \case
        Handler q f ps cl kn b Nothing -> api d e q f ps cl kn ((,) False <$> l) $ \e' -> steps d e' (itemsOf b) noNext
        Handler q _ _ _ _ _ _ -> stop $ Unsupported q "this case"
        HCase q _ _ _ _ _ _ _ _ -> stop $ Unsupported q "a case in which a participant publishes"
      late <- case (t, l) of
        (Just (ReduceTimeout _ _ (Expr q (EName who)) b), Just n) ->
          return [publish e q who [] noClauses (Just (True, n)) $ \e' -> steps d e' (maybe [] itemsOf b) noNext]
        (Just (ReduceTimeout q _ _ _), _) -> stop $ Unsupported q "a time limit that no participant ends"
        (Nothing, _) -> return []
      return $ Wait (ss <> late) e

timeLimit :: Env -> Expr -> Run Integer
timeLimit env = \case
  Expr _ (ECall _ [AExpr e]) -> uint env e
  Expr p _ -> stop $ Unsupported p "this kind of time limit"

-- | A round starts here: the invariants hold, and the condition says whether
-- there is another one.
loop :: Env -> [(String, Expr)] -> [[Expr]] -> Expr -> (Env -> Run Wait) -> (Env -> Run Wait) -> Run Wait
loop env st invs c again after = mapM (expr env . snd) st >>= start
  where
    start vs = do
      let env' = bind (zip (map fst st) vs) env
      forM_ [e | e : _ <- invs] $ \e@(Expr p _) -> do
        ok <- claimed p $ bool env' e
        unless ok $ stop (FalseClaim p "an invariant")
      more <- bool env' c
      if more then again env' {e_next = Just (next c)} else after env'
    next (Expr p _) v = case (length st, v) of
      (0, VUnit) -> start []
      (1, _) -> start [v]
      (n, VTuple vs) | length vs == n -> start vs
      _ -> stop $ Broken p "a new state of another size"
    -- The contract does not have the invariant, so nothing refuses the call if
    -- a check in it fails: the verifier has to prove that it does not.
    claimed p m = StateT $ \w -> case runStateT m w of
      Left (Refused _ why) -> Left $ FalseClaim p ("a check in an invariant: " <> why)
      r -> r

-- | A participant is whoever takes its first step, and nobody else later.
publish :: Env -> Pos -> String -> [String] -> Clauses -> Maybe (Bool, Integer) -> (Env -> Run Wait) -> Step
publish env (Pos l _) who ns cl s_limit s_then =
  Step
    { s_name = who <> "@" <> show l
    , s_part = Just (who, ns)
    , s_who = case M.lookup who (e_vars env) of
        Just (VAddr a) -> Just [a]
        _ -> Nothing
    , s_env = \a vs -> bind ([(who, VAddr a), ("this", VAddr a)] <> zip ns vs) env
    , s_rule = Nothing
    , s_clauses = cl
    , ..
    }

-- | `closeTo(P, ...)`: any participant ends the program, and P is paid. While a
-- participant has taken no step, anyone may still become it.
closing :: Decls -> Env -> Pos -> Expr -> Integer -> Step
closing d env p@(Pos l _) to t =
  Step
    { s_name = "closeTo@" <> show l
    , s_part = Nothing
    , s_who = forM (map fst (d_parts d)) $ \x -> case M.lookup x (e_vars env) of
        Just (VAddr a) -> Just a
        _ -> Nothing
    , s_limit = Just (True, t)
    , s_env = \a _ -> bind [("this", VAddr a)] env
    , s_rule = Nothing
    , s_clauses = noClauses
    , s_then = \e ->
        expr e to >>= \case
          VAddr a -> do
            gets w_balances >>= mapM_ (give p a) . M.toList
            finish d
          _ -> stop $ Broken p "`closeTo` something that is not an account"
    }

api :: Decls -> Env -> Pos -> Expr -> [String] -> Clauses -> String -> Maybe (Bool, Integer) -> (Env -> Run Wait) -> Run Step
api d env p f ps cl kn s_limit s_then = case f of
  Expr _ (EDot (Expr _ (EName a)) x) | Just (fun, only) <- M.lookup (a, x) (d_apis d) -> do
    let answer = VFun $ \case
          [v] -> modify (\w -> w {w_answer = Just v}) >> return VUnit
          _ -> stop $ Broken p "an answer is one value"
        isOnly w = Expr p (EBin "==" (Expr p (EName "this")) (Expr p (EName w)))
    return
      Step
        { s_name = f_name fun
        , s_part = Nothing
        , s_who = Nothing
        , s_env = \who vs -> bind ([("this", VAddr who), (kn, answer)] <> zip ps vs) env
        , s_rule = maybe (c_allow cl) (Just . isOnly) only
        , s_clauses = cl
        , ..
        }
  _ -> stop $ Broken p "an API that is not declared"

-- | The verifier proves that nothing is left.
finish :: Decls -> Run Wait
finish d = do
  bs <- gets w_balances
  when (any (/= 0) bs) $ stop (FalseClaim (d_end d) ("nothing is left when the program ends: " <> show (M.elems bs)))
  return $ Wait [] (Env M.empty M.empty 0 Nothing)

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
  ICall f ps cl kn mb -> apiName f <> binds (kn : ps) <> clauses cl <> foldMap seenB mb
  ITransfer a b -> seenAmount a <> seenE b
  ILoop st invs c b ->
    binds (map fst st) <> foldMap (seenE . snd) st <> foldMap (foldMap seenE) invs <> seenE c <> seenB b
  IReduce st invs c hs t _ ->
    binds (map fst st) <> foldMap (seenE . snd) st <> foldMap (foldMap seenE) invs <> seenE c
      <> foldMap handler hs
      <> foldMap (\(ReduceTimeout _ l who mb) -> limit l <> seenE who <> foldMap seenB mb) t
  IFork hs t _ ->
    foldMap handler hs <> foldMap (\(q, _, _) -> refuse q "a time limit on a `fork`") t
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
      DParticipant _ n fs _ -> binds (n : fieldNames "interact" fs) <> foldMap field fs
      DApi _ n _ fs _ -> binds (n : fieldNames n fs) <> foldMap field fs
      DView _ n fs _ -> binds [n] <> foldMap field fs
      DEvents _ n fs _ -> binds (n : [n <> "." <> f | (_, f, _) <- fs]) <> foldMap (\(_, _, ts) -> foldMap seenT ts) fs
      DOptions _ _ -> mempty
    fieldNames n fs = [n <> "." <> f | Field _ f _ _ <- fs]
    field = \case
      Field _ _ _ t -> seenT t
      FInclude _ (Expr _ (EName "hasRandom")) -> mempty
      FInclude q _ -> refuse q "an included interface"
    clauses (Clauses a c e w) =
      foldMap seenE a <> foldMap seenB c <> foldMap seenAmount e
        <> foldMap (\(l, h) -> limit l <> late h) w
    limit = \case
      Expr _ (ECall (Expr _ (EName "absoluteTime")) [AExpr e]) -> seenE e
      Expr q _ -> refuse q "a time limit that is not `absoluteTime(...)`"
    late = \case
      ElseExpr (Expr _ (ECall (Expr _ (EName "closeTo")) [AExpr who, AExpr (Expr _ (ELam [] (BodyExpr (Expr _ EUnit))))])) -> seenE who
      ElseExpr (Expr q _) -> refuse q "what happens after a time limit, unless it is `closeTo(P, fn() => ())`"
      ElseBlock (Block _ q) -> refuse q "a block of steps after a time limit"
    apiName = \case
      Expr _ (EDot (Expr q (EName a)) f) -> uses q (a <> "." <> f)
      Expr q _ -> refuse q "a `call` of something that is not in an API"
    handler = \case
      Handler _ f ps cl kn b t -> apiName f <> binds (kn : ps) <> clauses cl <> seenB b <> foldMap seenB t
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
    | n `elem` ["UInt", "Bool", "Address", "Token"] -> mempty
    | n == "Bytes" -> mempty
    | null as -> uses p n
    | otherwise -> refuse p ("the type `" <> n <> "`")
  TUnit -> mempty
  TFun ts r -> foldMap seenT (r : ts)
  TRec fs -> foldMap (seenT . snd) fs
  TRefine x ty e -> binds [x] <> seenT ty <> seenE e
  TTuple ts -> foldMap seenT ts

-- | An amount may be a list with other tokens. Elsewhere a list is an array.
seenAmount :: Expr -> Seen
seenAmount e = case e of
  Expr _ (EArr as) -> flip foldMap as $ \case
    AExpr (Expr _ (EArr [AExpr n, AExpr t])) -> seenE n <> seenE t
    AExpr n -> seenE n
    ASpread (Expr q _) -> refuse q "a spread argument"
  _ -> seenE e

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
  ECall (Expr _ (EName "unknowable")) _ -> mempty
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
      Expr _ (EDot (Expr _ (EName "Map")) f) | f `elem` ["reduce", "count"] -> mempty
      -- An event, or what a frontend gives: `decl` binds these.
      Expr q (EDot (Expr _ (EName x)) f) -> uses q (x <> "." <> f)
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

-- | A program between two calls: everything that the contract would remember,
-- and what the participants keep to themselves.
data Live = Live
  { l_program :: Program
  , l_wait :: Wait
  , l_world :: World
  , l_private :: M.Map String (M.Map String Val)
  , -- | participants that published something else than their code says
    l_deviated :: S.Set String
  }

data Call = Call
  { c_fun :: String
  , c_who :: Integer
  , c_value :: Integer
  , -- | how much of the program's token the caller has, and allows it to take
    c_tokens :: Integer
  , c_time :: Integer
  , c_args :: [Val]
  }

data Result = Result
  { res_answer :: Val
  , res_paid :: [(Integer, Maybe Integer, Integer)] -- in order
  , res_owed :: [(Maybe Integer, Integer)] -- what the caller paid
  , res_held :: M.Map (Maybe Integer) Integer
  , res_events :: [(String, [Val])]
  }
  deriving (Show)

-- | No network has more money than this. The verifier assumes it of ether, and
-- of a token: see "The size of payments" in the guide's guarantees.
allMoney :: Integer
allMoney = 2 ^ (256 :: Integer) - 1

-- | How much money there can be outside the contract.
elsewhere :: Live -> Integer
elsewhere l = allMoney - M.findWithDefault 0 Nothing (heldBy l)

nowhere :: World
nowhere = World M.empty [] M.empty Nothing M.empty [] [] Nothing

-- | The program before anything happens. The first call deploys it.
begin :: Program -> Live
begin pr = Live pr w s M.empty S.empty
  where
    (w, s) = p_first pr

ended :: Live -> Bool
ended = null . wt_open . l_wait

-- | What the contract holds.
heldBy :: Live -> M.Map (Maybe Integer) Integer
heldBy = w_balances . l_world

price :: Env -> Clauses -> Run [(Currency, Integer)]
price env cl = case c_pay cl of
  Nothing -> return []
  Just e@(Expr p _) -> expr env e >>= maybe (stop $ Broken p "a payment that is not an amount") return . amounts

-- | What a call has to pay, if that can be said: money, and tokens.
due :: Live -> Call -> Maybe (Integer, Integer)
due l c = do
  s <- lookup (c_fun c) [(s_name s, s) | s <- wt_open (l_wait l)]
  case evalStateT (price (s_env s (c_who c) (c_args c)) (s_clauses s)) (l_world l) of
    Right as -> Just (sum [n | (Nothing, n) <- as], sum [n | (Just _, n) <- as])
    Left _ -> Nothing

-- | Make a call. A refused one leaves the program as it was.
call :: Live -> Call -> Either Stop (Live, Result)
call l c = do
  s <- case [s | s <- wt_open (l_wait l), s_name s == c_fun c] of
    s : _ -> return s
    [] -> Left $ Refused ByState (if ended l then "the program has ended" else "the program does not wait for this")
  let env = s_env s (c_who c) (c_args c)
      cl = s_clauses s
      run = do
        forM_ (s_limit s) $ \(late, t) ->
          unless (if late then c_time c >= t else c_time c < t) $
            stop (Refused ByTime (if late then "before the time limit" else "after the time limit"))
        forM_ (s_who s) $ \as -> unless (c_who c `elem` as) $ stop (Refused ByCaller "another participant's step")
        forM_ (s_rule s) $ \e -> do
          ok <- bool env e
          unless ok $ stop (Refused ByCaller "the rule on who may call")
        mapM_ (value env) (c_check cl)
        owed <- price env cl
        pay owed
        w <- s_then s env
        return (w, [(cur, n) | (cur, n) <- owed, n > 0])
  ((wt, res_owed), w) <- runStateT run (l_world l) {w_paid = [], w_answer = Nothing, w_events = [], w_now = Just (c_time c)}
  res_answer <- case s_part s of
    _ | isJust (w_answer w) -> return $ fromMaybe VUnit (w_answer w)
    Nothing | c_fun c `elem` map f_name (p_funs (l_program l)) -> Left $ Broken (Pos 0 0) (c_fun c <> " gave no answer")
    _ -> return VUnit
  return
    ( l {l_wait = wt, l_world = w}
    , Result {res_paid = reverse (w_paid w), res_held = w_balances w, res_events = reverse (w_events w), ..}
    )
  where
    pay owed = do
      let money = sum [n | (Nothing, n) <- owed]
      when (c_value c /= money) $ stop (Refused ByPayment ("the payment is " <> show money))
      forM_ (M.toList (M.fromListWith (+) owed)) $ \(cur, n) -> do
        when (isJust cur && n > c_tokens c) $ stop (Refused ByPayment ("the payment is " <> show n <> " tokens"))
        b <- held cur
        when (b + n > allMoney) $
          stop $ case cur of
            -- The program does not refuse it: it cannot happen.
            Nothing -> Broken (Pos 0 0) "a payment of more money than there is"
            Just _ -> Refused ByPayment "the token refuses: nobody has that much"
        modify $ \w -> w {w_balances = M.insert cur (b + n) (w_balances w)}

-- | Something that the program waits for now.
data Open = Open
  { op_name :: String
  , -- | a call of an API, and not a step
    op_api :: Bool
  , op_who :: Maybe [Integer]
  , op_limit :: Maybe (Bool, Integer)
  }

open :: Live -> [Open]
open l =
  [ Open (s_name s) (s_name s `elem` map f_name (p_funs (l_program l))) (s_who s) (s_limit s)
  | s <- wt_open (l_wait l)
  ]

-- | What an honest participant publishes in a step, given its account and what
-- its frontend answers. This only chooses a call: what the call must do never
-- depends on it.
honest :: Live -> Integer -> [(String, Val)] -> String -> Either Stop ([Val], Live)
honest l who answers name = case [x | s <- wt_open (l_wait l), s_name s == name, Just x <- [s_part s]] of
  [] -> return ([], l)
  (part, ns) : _ -> mapLeft part $ do
    let interact_ = VRec $ M.fromList answers
        mine = [(e, b) | (x, e, b) <- reverse (w_local (l_world l)), x == part]
        local priv (e, b) = do
          let e0 = bind (M.toList priv <> [("interact", interact_), ("this", VAddr who)]) e
          (e1, _) <- items e0 (itemsOf b)
          return $ M.union (M.difference (e_vars e1) (e_vars e0)) priv
    (priv, vs) <- flip evalStateT (l_world l) $ do
      priv <- foldM local (M.findWithDefault M.empty part (l_private l)) mine
      vs <- forM ns $ \x -> expr (bind (M.toList priv) (wt_env (l_wait l))) (Expr (Pos 0 0) (EName x))
      return (priv, vs)
    let w = l_world l
    return
      ( vs
      , l
          { l_private = M.insert part priv (l_private l)
          , l_world = w {w_local = [x | x@(y, _, _) <- w_local w, y /= part]}
          }
      )
  where
    -- What is proved of a participant's code is proved for an honest one.
    mapLeft part = \case
      Left (FalseClaim _ m) | part `S.member` l_deviated l -> Left $ Refused ByCheck m
      r -> r

-- | The participant of this step published something else than `honest` says.
deviate :: String -> Live -> Live
deviate name l = l {l_deviated = S.union (S.fromList [takeWhile (/= '@') name]) (l_deviated l)}

--- What can be seen

-- | The values that the program has names for, and its maps.
remembered :: Live -> [(String, Val)]
remembered l =
  [ (x, v)
  | not (ended l)
  , (x, v) <- M.toList $ M.difference (e_vars (wt_env (l_wait l))) (e_vars (p_env (l_program l)))
  , x /= "this"
  , isData v
  ]
    <> [ ("map " <> show n <> ", account " <> show a, v)
       | (n, m) <- M.toList (w_maps (l_world l))
       , (a, v) <- M.toList m
       ]
  where
    isData = \case
      VFun _ -> False
      VMap _ -> False
      VTuple vs -> all isData vs
      VRec m -> all isData m
      _ -> True

leaves :: (Val -> Maybe a) -> Val -> [a]
leaves f v = case v of
  VTuple vs -> concatMap (leaves f) vs
  VRec m -> concatMap (leaves f) (M.elems m)
  VData _ mv -> maybe [] (leaves f) mv
  _ -> mapMaybe f [v]

-- | The numbers in the state, to choose arguments near them.
numbers :: Live -> [Integer]
numbers l = M.elems (w_balances (l_world l)) <> concatMap (leaves n . snd) (remembered l)
  where
    n = \case
      VUInt x -> Just x
      _ -> Nothing

addresses :: Live -> [Integer]
addresses = concatMap (leaves a . snd) . remembered
  where
    a = \case
      VAddr x -> Just x
      _ -> Nothing

-- | Something that anyone can read from the contract.
data Reading
  = -- | a view's function and its arguments
    ReadView String [ArgT] [Val] (Either Stop Val)
  | -- | an entry of the map with this number
    ReadMap Int Integer (Maybe Val)

-- | Every view, for each of the accounts and some numbers, and every map whose
-- values are one word. A view cannot be read before it is set, nor after the
-- program ends.
look :: [Integer] -> Live -> [Reading]
look who l = concatMap view (p_views pr) <> concat (zipWith entries [0 ..] (p_maps pr))
  where
    pr = l_program l
    w = l_world l
    view (v, f, ts, _) =
      [ ReadView (v <> "_" <> f) ts vs $ case M.lookup (v, f) (w_views w) of
        _ | ended l -> Left $ Refused ByState "the program has ended"
        Nothing -> Left $ Refused ByState "a view that is not set"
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
