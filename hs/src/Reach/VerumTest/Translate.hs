{-# LANGUAGE NoOverloadedStrings #-}

-- | Tests that are written in Verum, as Solidity for Foundry.
--
-- One pass gives each expression a type and writes it. What it does not
-- support is refused, with its line, and never left out: a test that ran only
-- in part would say that a contract is right when nobody looked.
--
-- Of the compiler it uses the lexer, the parser and the syntax tree, and
-- nothing else. A mistake in the lowering would otherwise be in the contract
-- and in its test, and a test reads these imports. How to call a contract
-- comes from its @abi.json@, and why it refuses a call from its @errors.json@.
--
-- No text of the test file gets into the Solidity. Names are numbered, and a
-- failure gives the number of its 'Site', which has the rest.
module Reach.VerumTest.Translate
  ( Abi (..)
  , AbiType (..)
  , Reason (..)
  , Step (..)
  , App (..)
  , Program (..)
  , Ty (..)
  , Site (..)
  , What (..)
  , Test (..)
  , Translated (..)
  , parseFile
  , stepsOf
  , flat
  , solidityType
  , imports
  , protocols
  , accountAddress
  , translate
  )
where

import Control.Monad
import Control.Monad.State.Strict
import Crypto.Hash (Digest, Keccak_256, hash)
import qualified Data.ByteString.Char8 as B
import Data.Char
import Data.List (intercalate, isPrefixOf, nub, sort, stripPrefix, tails, (\\))
import qualified Data.Map.Strict as M
import Data.Maybe
import qualified Data.Set as S
import Numeric (readHex, showHex)
import Reach.Verum.Lexer (lexVerum)
import Reach.Verum.Parser (parseVerum)
import Reach.Verum.Syntax

--- What is known of the contracts

-- | A type of the ABI: its name, and its parts if it is a tuple.
data AbiType = AbiType String [AbiType]
  deriving (Eq, Show)

data Abi = Abi
  { abi_constructor :: [AbiType]
  , -- | name, arguments, answers
    abi_functions :: [(String, [AbiType], [AbiType])]
  }
  deriving (Eq, Show)

-- | Why a contract refuses a call: an entry of @errors.json@.
data Reason = Reason
  { re_number :: Integer
  , re_message :: Maybe String
  , -- | file, line and text
    re_source :: Maybe (FilePath, Int, String)
  }
  deriving (Eq, Show)

-- | A step after the first, which is a function of the contract with a number.
data Step = Step
  { sp_number :: Integer
  , -- | What the contract calls the state in which it waits for this step
    sp_state :: Integer
  , -- | Its line in the program, unless the standard library has written it
    sp_line :: Maybe Int
  , -- | Whether it is possible only from some time on
    sp_late :: Bool
  }
  deriving (Eq, Show)

data App = App
  { app_abi :: Abi
  , app_reasons :: [Reason]
  , app_steps :: [Step]
  }

-- | A program that a test file imports, with the contract of each protocol.
data Program = Program
  { pr_module :: Module
  , pr_apps :: M.Map String App
  }

-- | The steps of a contract, from its Solidity. The compiler chooses their
-- numbers. Each step starts with a check of the state, and has one of the time
-- if it has a limit; the reasons of these checks have their lines.
--
-- Of each line, what is before its comment is read. The comment can have text
-- of the program.
stepsOf :: [Reason] -> String -> [Step]
stepsOf reasons = go . lines
  where
    go = \case
      [] -> []
      l : ls
        | Just (n, '(' : _) <- numberAfter "  function _reachi_" l ->
          let (b, rest) = break (== "    }") ls in step n b <> go rest
        | otherwise -> go ls
    step n b =
      [ Step n s ((\(_, l, _) -> l) <$> re_source r) (any late b)
      | (s, m) <- take 1 $ mapMaybe waits b
      , r <- reasons
      , re_number r == m
      , re_message r == Just "state check"
      ]
    waits l = do
      (s, r) <- numberAfter "    reachRequire((current_step == uint256(" l
      (m, _) <- numberAfter ")), uint256(" r
      return (s, m)
    -- A program can compare the time too, but not with this reason.
    late l =
      any (`isPrefixOf` l) ["    reachRequire((uint256(block." <> t <> ") >= " | t <- ["number", "timestamp"]]
        && take 1 [n | Just (n, r) <- map (numberAfter ", uint256(") (tails l), ") /*" `isPrefixOf` r]
          `elem` [[re_number r] | r <- reasons, re_message r == Just "timeout check"]
    numberAfter a l = case span isDigit <$> stripPrefix a l of
      Just (d@(_ : _), r) -> Just (read d, r)
      _ -> Nothing

--- What comes out

data Ty
  = TyUInt
  | TyBool
  | TyAddress
  | TyDigest
  | TyBytes Int
  | TyUnit
  | TyTuple [Ty]
  | -- | A contract, by its number in 'tr_apps'
    TyApp Int
  deriving (Eq, Show)

-- | A place where a test can fail.
data Site = Site
  { si_line :: Int
  , si_what :: What
  }
  deriving (Eq, Show)

data What
  = -- | The label. If it compares two values, their type: then they are known.
    WExpect String (Maybe Ty)
  | -- | Something that the contract has to accept: which contract, and what
    WAccept Int String
  | -- | A reason, and what was called
    WRefuse Int String String
  | -- | A calculation in the test itself
    WArithmetic String
  deriving (Eq, Show)

data Test = Test
  { te_name :: String
  , te_line :: Int
  , -- | Its function in the Solidity
    te_function :: String
  , -- | What it takes: Foundry chooses the values
    te_params :: [(String, Ty)]
  }
  deriving (Eq, Show)

data Translated = Translated
  { tr_solidity :: String
  , -- | The name of an import, and the protocol. The creation code of number N
    -- has to be in @appN.emitted.json@.
    tr_apps :: [(String, String)]
  , tr_sites :: [Site]
  , tr_tests :: [Test]
  , -- | To show an address by its name
    tr_accounts :: [(String, String)]
  }

--- Reading files

parseFile :: FilePath -> String -> Either VerumError Module
parseFile fp src = lexVerum src >>= parseVerum fp

refuse :: Pos -> String -> Either VerumError a
refuse (Pos l c) = Left . VerumError l (Just c)

-- | The programs that a test file imports, by the name that it gives them.
imports :: Module -> Either VerumError [(Pos, String, FilePath)]
imports m = do
  is <- concat <$> forM (m_items m) one
  when (null is) $
    refuse (m_versionPos m) "there is nothing to test: import a program, as in `import \"index.verum\" as Program`"
  forM_ (zip is (drop 1 $ scanl (flip (:)) [] [n | (_, n, _) <- is])) $ \((p, n, _), ns) ->
    when (length (filter (== n) ns) > 1) $ refuse p $ "`" <> n <> "` is already imported"
  return is
  where
    one (Item p k) = case k of
      IImportAs f n
        | not (".verum" `isSuffix` f) || ".test.verum" `isSuffix` f ->
          refuse p "a test file imports only `.verum` programs"
        | n `elem` builtins -> refuse p $ "`" <> n <> "` is a function of test files; choose another name"
        | otherwise -> return [(p, n, f)]
      IImportList _ _ -> refuse p "import the whole program, as in `import \"index.verum\" as Program`: a test that uses the program's own functions would check it against itself"
      _ -> return []
    isSuffix a b = reverse a `isPrefixOf` reverse b

protocols :: Module -> [String]
protocols m = [n | Item _ (IProtocol n _ _ _) <- m_items m]

--- The translation

-- | A value: Solidity that has no effect, and is the same wherever it stands.
data Val
  = VS Ty String
  | VTuple [Val]
  | VUnit

type Env = M.Map String Val

data St = St
  { st_next :: Int
  , st_sites :: [Site]
  , st_out :: [String]
  , st_accounts :: M.Map String String
  }

type Tr = StateT St (Either VerumError)

data Fn = Fn
  { fn_pos :: Pos
  , fn_params :: [(String, Ty)]
  , fn_result :: Ty
  , fn_solidity :: String
  }

data Ctx = Ctx
  { cx_programs :: M.Map String Program
  , cx_apps :: [(String, String)]
  , cx_globals :: [(String, Expr)]
  , cx_fns :: M.Map String Fn
  }

builtins :: [String]
builtins = ["account", "deploy", "send", "refused", "publish", "timeout", "expect", "balance", "now", "wait", "waitSecs", "digest", "UInt", "App"]

no :: Pos -> String -> Tr a
no p = lift . refuse p

emit :: String -> Tr ()
emit s = modify $ \st -> st {st_out = s : st_out st}

-- | What this writes, instead of writing it
capture :: Tr a -> Tr (a, [String])
capture m = do
  old <- gets st_out
  modify $ \st -> st {st_out = []}
  a <- m
  new <- gets st_out
  modify $ \st -> st {st_out = old}
  return (a, reverse new)

fresh :: Tr String
fresh = do
  n <- gets st_next
  modify $ \st -> st {st_next = n + 1}
  return $ "v" <> show n

site :: Pos -> What -> Tr String
site p w = do
  n <- gets (length . st_sites)
  modify $ \st -> st {st_sites = Site (p_line p) w : st_sites st}
  return $ show n

typeOf :: Val -> Ty
typeOf = \case
  VS t _ -> t
  VTuple vs -> TyTuple (map typeOf vs)
  VUnit -> TyUnit

-- | The words of a value, each with its type
wordsOf :: Val -> [(Ty, String)]
wordsOf = \case
  VS t s -> [(t, s)]
  VTuple vs -> concatMap wordsOf vs
  VUnit -> []

solidityType :: Ty -> String
solidityType = \case
  TyUInt -> "uint256"
  TyDigest -> "uint256"
  TyBool -> "bool"
  TyAddress -> "address"
  TyBytes n -> "bytes" <> show n
  TyApp _ -> "address"
  _ -> error "not one word"

flat :: Ty -> [Ty]
flat = \case
  TyUnit -> []
  TyTuple ts -> concatMap flat ts
  t -> [t]

-- | A value of this type in new variables, and the variables
variables :: Ty -> Tr (Val, [(Ty, String)])
variables t = do
  v <- go t
  return (v, wordsOf v)
  where
    go = \case
      TyUnit -> return VUnit
      TyTuple ts -> VTuple <$> mapM go ts
      t' -> VS t' <$> fresh

declare :: [(Ty, String)] -> [String]
declare ws = [solidityType t <> " " <> v | (t, v) <- ws]

-- | Keep a value of this type, which this Solidity gives.
bind :: Ty -> String -> Tr Val
bind t s = do
  (v, ws) <- variables t
  emit $ case ws of
    [] -> s <> ";"
    [_] -> concat (declare ws) <> " = " <> s <> ";"
    _ -> "(" <> commas (declare ws) <> ") = " <> s <> ";"
  return v

commas :: [String] -> String
commas = intercalate ", "

showTy :: Ctx -> Ty -> String
showTy cx = \case
  TyUInt -> "UInt"
  TyBool -> "Bool"
  TyAddress -> "Address"
  TyDigest -> "Digest"
  TyBytes n -> "Bytes(" <> show n <> ")"
  TyUnit -> "()"
  TyTuple ts -> "(" <> commas (map (showTy cx) ts) <> ")"
  TyApp i -> let (p, a) = cx_apps cx !! i in "the contract " <> p <> "." <> a

number :: String -> Maybe Integer
number s = case filter (/= '_') s of
  '0' : x : h | x `elem` "xX" -> case readHex h of
    [(n, "")] -> Just n
    _ -> Nothing
  d | not (null d) && all isDigit d -> Just (read d)
  _ -> Nothing

largest :: Integer
largest = 2 ^ (256 :: Integer) - 1

keccak :: String -> String
keccak s = show (hash (B.pack s) :: Digest Keccak_256)

accountAddress :: String -> String
accountAddress n = "0x" <> drop 24 (keccak $ "verum account " <> concatMap (\c -> showHex (ord c) " ") n)

--- Types

-- | A type of a program or of a test file. `named` knows the other names.
typeIn :: (Pos -> String -> Either VerumError Ty) -> Type -> Either VerumError Ty
typeIn named (Type p k) = case k of
  TName "UInt" [] -> return TyUInt
  TName "Bool" [] -> return TyBool
  TName "Address" [] -> return TyAddress
  TName "Digest" [] -> return TyDigest
  TName "Bytes" [TANum n]
    | Just i <- number n, 1 <= i && i <= 32 -> return $ TyBytes (fromInteger i)
    | otherwise -> refuse p "tests support `Bytes` only up to `Bytes(32)`"
  TName n [] -> named p n
  TName n _ -> refuse p $ "tests do not support `" <> n <> "`"
  TUnit -> return TyUnit
  TTuple ts -> TyTuple <$> mapM (typeIn named) ts
  TRefine _ t _ -> typeIn named t
  TFun _ _ -> refuse p "tests do not support functions as values"
  TRec _ -> refuse p "tests do not support records as values"

-- | A type that a program gives to an argument or an answer. A refusal is
-- about the line of the test, so it has the name of the function.
programType :: Module -> Type -> Either String Ty
programType m t = either (Left . ve_msg) Right $ go [] t
  where
    go seen = typeIn $ \p n -> case [d | Item _ (IType _ n' (TDAlias d)) <- m_items m, n == n'] of
      [d] | n `notElem` seen -> go (n : seen) d
      _ -> refuse p $ "tests do not support the type `" <> n <> "`"

fits :: Ty -> AbiType -> Bool
fits t (AbiType n parts) = case t of
  TyTuple ts -> n == "tuple" && length ts == length parts && and (zipWith fits ts parts)
  TyUnit -> False
  _ -> n == solidityType t

signature :: String -> [AbiType] -> String
signature f ts = f <> "(" <> intercalate "," (map abiName ts) <> ")"
  where
    abiName (AbiType n parts)
      | n == "tuple" = "(" <> intercalate "," (map abiName parts) <> ")"
      | otherwise = n

--- Whole files

translate :: M.Map String Program -> Module -> Either VerumError Translated
translate cx_programs m = do
  let cx_apps = [(n, a) | (n, p) <- M.toAscList cx_programs, a <- M.keys (pr_apps p)]
  let bodies = [(p, f, ps, r, b) | Item p (IFn _ f ps r b) <- m_items m]
  forM_ (m_items m) $ \(Item p k) -> case k of
    IImportAs _ _ -> return ()
    IFn False _ _ _ _ -> return ()
    ILet False (PName _) _ -> return ()
    ILet False _ _ -> refuse p "outside of functions, `let` gives one name to one value"
    _ -> refuse p "a test file has only imports, `let` and functions"
  let cx_globals = [(x, e) | Item _ (ILet _ (PName x) e) <- m_items m]
  let names = [(p, x) | Item p (ILet _ (PName x) _) <- m_items m] <> [(p, f) | (p, f, _, _, _) <- bodies]
  forM_ (zip names (scanl (flip (:)) (M.keys cx_programs) (map snd names))) $ \((p, x), before) -> do
    when (x `elem` builtins) $ refuse p $ "`" <> x <> "` is a function of test files; choose another name"
    when (x `elem` before) $ refuse p $ "`" <> x <> "` is already the name of something else"
  let cx0 = Ctx {cx_fns = M.empty, ..}
  fns <- forM (zip [0 :: Int ..] bodies) $ \(i, (p, f, ps, r, _)) -> do
    let isT = isTest f
    when (isT && isJust r) $ refuse p "a test has no result"
    ts <- forM ps $ \(Param q x mt) -> case mt of
      Nothing -> refuse q $ "`" <> x <> "` needs a type"
      Just t -> do
        t' <- testType cx0 $ if isT then unrefined t else t
        when (isT && (null (flat t') || any isApp (flat t'))) $
          refuse q $ "a test cannot have " <> showTy cx0 t' <> " as a parameter: there are no random values of it"
        return (x, t')
    res <- maybe (return TyUnit) (testType cx0) r
    return (f, Fn p ts res ((if isT then "test_" else "fn_") <> show i))
  let cx = cx0 {cx_fns = M.fromList fns}
  let calls = M.fromList [(f, called (M.keysSet $ cx_fns cx) b) | (_, f, _, _, b) <- bodies]
  forM_ bodies $ \(p, f, _, _, _) -> do
    when (f `S.member` reach calls (calls M.! f)) $ refuse p $ "`" <> f <> "` calls itself: functions do not recurse"
    unless (isTest f || any (S.member f) (M.elems calls)) $
      refuse p $ "`" <> f <> "` is never called. The name of a test starts with `test_`"
    when (any (S.member f) (M.elems calls) && isTest f) $
      refuse p $ "`" <> f <> "` is a test, so no function can call it"
  let texts = M.fromList [(f, called (S.fromList looks) b) | (_, f, _, _, b) <- bodies]
  forM_ bodies $ \(p, f, _, _, _) ->
    when (isTest f && all (S.null . (texts M.!)) (f : S.toList (reach calls (calls M.! f)))) $
      refuse p $ "`" <> f <> "` tests nothing: it has no " <> commas (map (\l -> "`" <> l <> "`") $ init looks) <> " or `" <> last looks <> "`"
  let tests = [Test f (p_line p) (fn_solidity fn) (fn_params fn) | (p, f, _, _, _) <- bodies, isTest f, let fn = cx_fns cx M.! f]
  when (null tests) $
    refuse (m_versionPos m) "there are no tests: the name of a test starts with `test_`"
  (sol, st) <- runStateT (concat <$> mapM (function cx) bodies) $ St 0 [] [] M.empty
  -- Also those that no test uses, so that a mistake in one is found
  _ <- runStateT (forM_ cx_globals $ \(x, e) -> global cx (posOf e) x) st
  return $
    Translated
      { tr_solidity = unlines $ prelude <> map ("    " <>) sol <> ["}"]
      , tr_apps = cx_apps
      , tr_sites = reverse $ st_sites st
      , tr_tests = tests
      , tr_accounts = [(a, n) | (n, a) <- M.toList $ st_accounts st]
      }
  where
    isTest = ("test_" `isPrefixOf`)
    looks = ["expect", "send", "publish", "timeout", "refused"]
    isApp = \case
      TyApp _ -> True
      _ -> False
    posOf (Expr p _) = p
    reach calls = go S.empty . S.toList
      where
        go seen [] = seen
        go seen (x : xs)
          | x `S.member` seen = go seen xs
          | otherwise = go (S.insert x seen) (S.toList (M.findWithDefault S.empty x calls) <> xs)

testType :: Ctx -> Type -> Either VerumError Ty
testType cx t0 = refinements t0 >> typeIn named t0
  where
    -- Otherwise it would be ignored, and the author would think that it holds.
    refinements (Type p k) = case k of
      TRefine _ _ _ -> refuse p "a refinement is not supported here, but only as the whole type of a test's parameter"
      TTuple ts -> mapM_ refinements ts
      _ -> return ()
    apps = zip (cx_apps cx) [0 ..]
    named p = \case
      "App" -> case apps of
        [(_, i)] -> return $ TyApp i
        _ -> refuse p $ "there are several contracts, so say which: " <> intercalate " or " [q <> "." <> a | ((q, a), _) <- apps]
      n | [i] <- [i | ((q, a), i) <- apps, q <> "." <> a == n] -> return $ TyApp i
      n -> refuse p $ "tests do not support the type `" <> n <> "`"

-- | The type of a test's parameter, without the condition for its values
unrefined :: Type -> Type
unrefined = \case
  Type _ (TRefine _ t _) -> t
  t -> t

-- | Which of these functions a body calls
called :: S.Set String -> Body -> S.Set String
called names = body
  where
    body = \case
      BodyExpr e -> inExpr e
      BodyBlock b -> block b
    block (Block is _) = foldMap item is
    item (Item _ k) = case k of
      ILet _ _ e -> inExpr e
      IExpr e -> inExpr e
      IIf c t e -> inExpr c <> block t <> maybe mempty (either item block) e
      _ -> mempty
    inExpr (Expr _ k) = case k of
      ECall f as -> (case f of Expr _ (EName x) | x `S.member` names -> S.singleton x; _ -> inExpr f) <> foldMap arg as
      ETuple es -> foldMap inExpr es
      EArr as -> foldMap arg as
      ERec fs -> foldMap field fs
      ECtorRec _ fs -> foldMap field fs
      EBin _ a b -> inExpr a <> inExpr b
      ENot a -> inExpr a
      EDot a _ -> inExpr a
      EIndex a b -> inExpr a <> inExpr b
      EIf c a b -> inExpr c <> block a <> block b
      EPipe a b -> inExpr a <> inExpr b
      _ -> mempty
    arg = \case
      ASpread e -> inExpr e
      AExpr e -> inExpr e
    field = \case
      RSpread e -> inExpr e
      RKV _ e -> inExpr e
      RShort _ -> mempty

function :: Ctx -> (Pos, String, [Param], Maybe Type, Body) -> Tr [String]
function cx (p, f, ps, _, b) = do
  let Fn {..} = cx_fns cx M.! f
  bound <- forM (zip ps fn_params) $ \(Param q _ _, (x, t)) -> do
    (v, ws) <- variables t
    return ((q, x, v), ws)
  (env, chosen) <- capture $ do
    let isRandom = "test_" `isPrefixOf` f
    forM_ [a | isRandom, (_, ws) <- bound, (TyAddress, a) <- ws] $ \a -> emit $ "_given(" <> a <> ");"
    foldM (\e (((q, x, v), _), Param _ _ mt) -> when isRandom (condition1 e v mt) >> name cx q x v e) M.empty (zip bound ps)
  (_, ls) <- capture $ case fn_result of
    TyUnit -> statements cx env b
    t -> do
      v <- case b of
        BodyExpr e -> expr cx env e
        BodyBlock bl -> blockValue cx env bl
      same cx p ("the result of `" <> f <> "`") t v
      emit $ "return (" <> commas (map snd $ wordsOf v) <> ");"
  let args = commas $ concatMap (declare . snd) bound
  let isT = "test_" `isPrefixOf` f
  let results = case flat fn_result of
        [] -> ""
        ts -> " returns (" <> commas (map solidityType ts) <> ")"
  return $
    ["", "// line " <> show (p_line p), "function " <> fn_solidity <> "(" <> args <> ") " <> (if isT then "public" else "internal") <> results <> " {"]
      <> map ("    " <>) (["_begin();" | isT] <> chosen <> ls)
      <> ["}"]
  where
    -- A refinement says which values the test is for. It can use the parameters
    -- before this one.
    condition1 env v = \case
      Just (Type q (TRefine x _ e)) -> do
        onlyPure cx e
        env' <- name cx q x v env
        c <- condition cx env' e
        emit $ "vm.assume(" <> c <> ");"
      _ -> return ()

-- | Give a value a name. Names are not used twice.
name :: Ctx -> Pos -> String -> Val -> Env -> Tr Env
name cx p x v env
  | x == "_" = return env
  | x `elem` builtins = no p $ "`" <> x <> "` is a function of test files; choose another name"
  | x `M.member` env || x `elem` map fst (cx_globals cx) || x `M.member` cx_fns cx || x `M.member` cx_programs cx =
    no p $ "`" <> x <> "` is already bound: Verum does not allow shadowing; choose another name"
  | otherwise = return $ M.insert x v env

same :: Ctx -> Pos -> String -> Ty -> Val -> Tr ()
same cx p what t v =
  unless (typeOf v == t) $
    no p $ what <> " must be " <> showTy cx t <> ", and this is " <> showTy cx (typeOf v)

--- Statements

statements :: Ctx -> Env -> Body -> Tr ()
statements cx env = \case
  BodyExpr e -> effect cx env e
  BodyBlock (Block is _) -> items cx env is

items :: Ctx -> Env -> [Item] -> Tr ()
items cx env = \case
  [] -> return ()
  Item p k : is -> case k of
    ILet _ pt e -> do
      v <- expr cx env e
      env' <- pattern_ cx p pt v env
      items cx env' is
    IExpr e -> effect cx env e >> items cx env is
    IIf c t e -> do
      cv <- condition cx env c
      ((), a) <- capture $ statements cx env (BodyBlock t)
      ((), b) <- capture $ case e of
        Nothing -> return ()
        Just (Left i) -> items cx env [i]
        Just (Right b) -> statements cx env (BodyBlock b)
      branch cv a b
      items cx env is
    _ -> no p "tests do not support this step: they have `let`, `if` and calls of functions"

branch :: String -> [String] -> [String] -> Tr ()
branch c a b = do
  emit $ "if (" <> c <> ") {"
  mapM_ (emit . ("    " <>)) a
  unless (null b) $ emit "} else {" >> mapM_ (emit . ("    " <>)) b
  emit "}"

pattern_ :: Ctx -> Pos -> Pat -> Val -> Env -> Tr Env
pattern_ cx p pt v env = case (pt, v) of
  (PWild, _) -> return env
  (PName x, _) -> name cx p x v env
  (PTuple ps, VTuple vs)
    | length ps == length vs -> foldM (\e (q, w) -> pattern_ cx p q w e) env (zip ps vs)
  (PTuple _, _) -> no p $ "this pattern does not fit " <> showTy cx (typeOf v)
  (PRec _, _) -> no p "tests do not support records as values"

-- | An expression that stands alone. If it only gives a value, the author
-- probably wanted to check it.
effect :: Ctx -> Env -> Expr -> Tr ()
effect cx env e@(Expr p k) = case k of
  ECall (Expr _ (EName f)) _
    | f `elem` ["deploy", "send", "publish", "timeout", "refused", "expect", "wait", "waitSecs"] || f `M.member` cx_fns cx ->
      void $ expr cx env e
  EUnit -> return ()
  EIf c a b -> items cx env [Item p (IIf c a (Just (Right b)))]
  _ -> do
    -- For the reason that this is wrong in another way, if there is one
    _ <- expr cx env e
    no p "nothing is done with this value: to check it, write `expect(..., \"what it means\")`"

-- | The value of a block's last expression
blockValue :: Ctx -> Env -> Block -> Tr Val
blockValue cx env0 (Block is0 end) = go env0 is0
  where
    go env = \case
      [Item _ (IExpr e)] -> expr cx env e
      [Item p (IIf c a (Just (Right b)))] -> expr cx env (Expr p (EIf c a b))
      [Item p (IIf c a (Just (Left i)))] -> expr cx env (Expr p (EIf c a (Block [i] p)))
      Item p (ILet _ pt e) : is@(_ : _) -> do
        v <- expr cx env e
        env' <- pattern_ cx p pt v env
        go env' is
      i : is@(_ : _) -> items cx env [i] >> go env is
      _ -> no end "this block needs a value as its last line"

--- Expressions

global :: Ctx -> Pos -> String -> Tr Val
global cx _ x = do
  let (before, rest) = break ((== x) . fst) (cx_globals cx)
  let e = snd (head rest)
  -- It is written again where it is used, so it must mean the same everywhere.
  onlyPure cx e
  expr (cx {cx_globals = before}) M.empty e

-- | Refuse what depends on when it is computed, or changes something.
onlyPure :: Ctx -> Expr -> Tr ()
onlyPure cx e@(Expr p _) =
  forM_ (S.toList $ called (S.fromList $ builtins <> M.keys (cx_fns cx)) (BodyExpr e)) $ \f ->
    unless (f `elem` ["account", "digest"]) $
      no p $ "`" <> f <> "` can only be used in the body of a function"

condition :: Ctx -> Env -> Expr -> Tr String
condition cx env e@(Expr p _) =
  expr cx env e >>= \case
    VS TyBool s -> return s
    v -> no p $ "this must be Bool, and is " <> showTy cx (typeOf v)

uint :: Ctx -> Env -> Expr -> Tr String
uint cx env e@(Expr p _) =
  expr cx env e >>= \case
    VS TyUInt s -> return s
    v -> no p $ "this must be UInt, and is " <> showTy cx (typeOf v)

address :: Ctx -> Env -> Expr -> Tr String
address cx env e@(Expr p _) =
  expr cx env e >>= \case
    VS TyAddress s -> return s
    v -> no p $ "this must be Address, and is " <> showTy cx (typeOf v)

expr :: Ctx -> Env -> Expr -> Tr Val
expr cx env (Expr p k) = case k of
  ENum s -> case number s of
    Just n | n <= largest -> return $ VS TyUInt $ "uint256(" <> show n <> ")"
    _ -> no p "this number is larger than UInt.max"
  EBool b -> return $ VS TyBool $ if b then "true" else "false"
  EUnit -> return VUnit
  EStr s
    | not (all isAscii s) -> no p "as a value, a string has only ASCII letters"
    | null s || length s > 32 -> no p "as a value, a string has 1 to 32 letters"
    | otherwise ->
      return $ VS (TyBytes (length s)) $ "bytes" <> show (length s) <> "(hex\"" <> concatMap hex2 s <> "\")"
  EName x
    | Just v <- M.lookup x env -> return v
    | x `elem` map fst (cx_globals cx) -> global cx p x
    | x `M.member` cx_programs cx -> no p $ "`" <> x <> "` is a program: deploy it, as in `deploy(" <> x <> ".main, owner, {})`"
    | x `elem` builtins || x `M.member` cx_fns cx -> no p $ "`" <> x <> "` is a function: call it"
    | otherwise -> no p $ "`" <> x <> "` is not bound"
  EDot (Expr _ (EName "UInt")) "max" -> return $ VS TyUInt "type(uint256).max"
  EDot _ _ -> no p "tests cannot read this. A view is called, as in `app.View.f()`"
  ETuple es -> VTuple <$> mapM (expr cx env) es
  ENot a -> VS TyBool . (\s -> "!(" <> s <> ")") <$> condition cx env a
  EBin o a b
    | o `elem` ["&&", "||"] -> logical o a b
    | o `elem` ["==", "!="] -> do
      x <- expr cx env a
      y <- expr cx env b
      VS TyBool <$> equal cx p o x y
    | o `elem` ["<", "<=", ">", ">="] -> do
      x <- uint cx env a
      y <- uint cx env b
      return $ VS TyBool $ "(" <> x <> " " <> o <> " " <> y <> ")"
    | Just f <- lookup o [("+", "_add"), ("-", "_sub"), ("*", "_mul"), ("/", "_div"), ("%", "_mod")] -> do
      x <- uint cx env a
      y <- uint cx env b
      i <- site p $ WArithmetic o
      bind TyUInt $ f <> "(" <> commas [x, y, i] <> ")"
    | otherwise -> no p $ "tests do not support `" <> o <> "`"
  EIf c a b -> do
    cv <- condition cx env c
    (x, as) <- capture $ blockValue cx env a
    (y, bs) <- capture $ blockValue cx env b
    same cx p "both branches of an `if`" (typeOf x) y
    (v, ws) <- variables (typeOf x)
    forM_ (declare ws) $ \d -> emit $ d <> ";"
    let set w = [t <> " = " <> s <> ";" | ((_, t), (_, s)) <- zip ws (wordsOf w)]
    branch cv (as <> set x) (bs <> set y)
    return v
  ECall (Expr _ (EName f)) as -> do
    es <- plain as
    if f `M.member` cx_fns cx then own f es else builtin f es
  ECall (Expr _ (EDot (Expr _ (EDot a v)) f)) as -> plain as >>= view a v f
  ECall _ _ -> no p "tests can call only their own functions, those of test files, and the contract"
  EPipe _ _ -> no p "tests do not support `|>`"
  EMatch _ _ _ -> no p "tests do not support `match`"
  ELam _ _ -> no p "tests do not support functions as values"
  EArr _ -> no p "tests do not support arrays"
  EIndex _ _ -> no p "tests do not support `[ ]`"
  ERec _ -> no p "tests do not support records as values"
  ECtorRec _ _ -> no p "tests do not support data types"
  where
    hex2 c = let h = showHex (ord c) "" in replicate (2 - length h) '0' <> h

    plain = mapM $ \case
      AExpr e -> return e
      ASpread (Expr q _) -> no q "tests do not support `..`"

    logical o a b = do
      x <- condition cx env a
      (y, ls) <- capture $ condition cx env b
      case ls of
        [] -> return $ VS TyBool $ "(" <> x <> " " <> o <> " " <> y <> ")"
        _ -> do
          v <- bind TyBool x
          let t = concatMap snd (wordsOf v)
          branch (if o == "&&" then t else "!" <> t) (ls <> [t <> " = " <> y <> ";"]) []
          return v

    own f es = do
      let Fn {..} = cx_fns cx M.! f
      unless (length es == length fn_params) $
        no p $ "`" <> f <> "` takes " <> show (length fn_params) <> " arguments, and this has " <> show (length es)
      vs <- forM (zip es fn_params) $ \(e@(Expr q _), (x, t)) -> do
        v <- expr cx env e
        same cx q ("`" <> x <> "`") t v
        return v
      bind fn_result $ fn_solidity <> "(" <> commas (map snd $ concatMap wordsOf vs) <> ")"

    view a v f es = do
      (i, app) <- contract a
      let (what, args, res, ds) = member cx i (v, f)
      case ds of
        Left m -> no p m
        Right True -> no p $ "`" <> what <> "` changes the contract: use `send(app." <> what <> "(...), { from: who })`"
        Right False -> do
          vs <- arguments what args es
          t <- answer what res
          sig <- selector i what vs t
          s <- site p $ WAccept i what
          r <- fresh
          emit $ "bytes memory " <> r <> " = _view(" <> commas [app, sig, words_ t, s] <> ");"
          decode t r

    contract a@(Expr q _) =
      expr cx env a >>= \case
        VS (TyApp i) s -> return (i, s)
        v' -> no q $ "this must be a contract, and is " <> showTy cx (typeOf v')

    words_ t = show (length (flat t))

    decode t r = case flat t of
      [] -> return $ unitOf t
      ts -> bind t $ "abi.decode(" <> r <> ", (" <> commas (map solidityType ts) <> "))"
    unitOf = \case
      TyTuple ts -> VTuple (map unitOf ts)
      _ -> VUnit

    arguments what args es = do
      unless (length args == length es) $
        no p $ "`" <> what <> "` takes " <> show (length args) <> " arguments, and this has " <> show (length es)
      forM (zip es args) $ \(e@(Expr q _), t0) -> do
        t <- either (\m -> no q $ "`" <> what <> "`: " <> m) return t0
        v <- expr cx env e
        same cx q ("this argument of `" <> what <> "`") t v
        return v
    answer what = either (\m -> no p $ "`" <> what <> "`: " <> m) return

    -- The data of a call. The contract must have such a function: the source
    -- says one thing of it, and the ABI another.
    selector i what vs t = do
      let app = theApp cx i
      let f = map (\c -> if c == '.' then '_' else c) what
      case [(is, os) | (n, is, os) <- abi_functions (app_abi app), n == f] of
        [(is, os)]
          | length is == length vs
            , and (zipWith fits (map typeOf vs) is)
            , (case (t, os) of
                 (TyUnit, []) -> True
                 (TyUnit, [AbiType "bool" _]) -> True
                 (_, [o]) -> fits t o
                 _ -> False) ->
            return $ encoded ("bytes4(0x" <> take 8 (keccak $ signature f is) <> ")") vs
        _ -> no p $ "the contract has no function that fits `" <> what <> "`"

    encoded sel vs = case concatMap wordsOf vs of
      [] -> "abi.encodePacked(" <> sel <> ")"
      ws -> "abi.encodeWithSelector(" <> commas (sel : map snd ws) <> ")"

    -- What `send` and `refused` call
    apiCall (Expr q ck) = case ck of
      ECall (Expr _ (EDot (Expr _ (EDot a v)) f)) as -> do
        (i, app) <- contract a
        let (what, args, res, ds) = member cx i (v, f)
        case ds of
          Left m -> no q m
          Right False -> no q $ "`" <> what <> "` is a view: anyone can read it, without `send`"
          Right True -> do
            es <- plain as
            vs <- arguments what args es
            t <- answer what res
            sig <- selector i what vs t
            return (i, what, app, sig, t)
      _ -> no q "this must be a call of an `api`, as in `app.Api.f(...)`"

    options allowed needed e = do
      fs <- case e of
        Nothing -> return []
        Just r -> record r
      forM_ fs $ \(x, Expr q _) ->
        unless (x `elem` allowed) $
          no q $ "there is no option `" <> x <> "` here, only " <> intercalate " and " (map (\a -> "`" <> a <> "`") allowed)
      forM_ needed $ \x -> when (isNothing $ lookup x fs) $ no p $ "say who calls, as in `{ " <> x <> ": owner }`"
      return fs

    record (Expr q rk) = case rk of
      ERec fs -> do
        kvs <- forM fs $ \case
          RKV x e -> return (x, e)
          RShort x -> return (x, Expr q (EName x))
          RSpread _ -> no q "tests do not support `..`"
        let xs = map fst kvs
        unless (nub xs == xs) $ no q "a name is here twice"
        return kvs
      _ -> no q "this must be a record, as in `{ from: owner }`"

    payment fs = maybe (return "0") (uint cx env) (lookup "pay" fs)

    literal what (Expr q lk) = case lk of
      EStr s -> return s
      _ -> no q $ what <> " must be a string"

    deployment = \case
      target : who : rest | length rest `elem` [1, 2] -> do
        let Expr q tk = target
        i <- case tk of
          EDot (Expr _ (EName pn)) a
            | Just i <- lookup (pn, a) (zip (cx_apps cx) [0 ..]) -> return i
          _ -> no q $ "this must be one of the contracts " <> commas [a <> "." <> b | (a, b) <- cx_apps cx]
        by <- address cx env who
        given <- record (head rest)
        ns <- either (no q) return $ published (pr_module $ cx_programs cx M.! fst (cx_apps cx !! i)) (snd $ cx_apps cx !! i)
        unless (sort (map fst given) == sort ns) $
          no p $
            "the first step publishes " <> (if null ns then "nothing, so write `{}`" else "{ " <> commas ns <> " }")
              <> concat [", and `" <> x <> "` is missing" | x <- take 1 (ns \\ map fst given)]
              <> concat [", and not `" <> x <> "`" | x <- take 1 (map fst given \\ ns)]
        -- In the order in which they are written, like everything else
        vs0 <- forM given $ \(x, e) -> (,) x <$> expr cx env e
        let vs = [fromJust $ lookup n vs0 | n <- ns]
        case abi_constructor (app_abi $ theApp cx i) of
          [AbiType "tuple" (AbiType "uint256" _ : ts)] | length ts == length vs ->
            forM_ (zip3 ns vs ts) $ \(n, v, t@(AbiType tn _)) ->
              unless (fits (typeOf v) t) $
                no p $ "`" <> n <> "` is " <> tn <> " in the contract, and this is " <> showTy cx (typeOf v)
          _ -> no p "tests do not support what the first step of this program publishes"
        fs <- options ["pay"] [] (listToMaybe $ drop 1 rest)
        pay <- payment fs
        -- The first number is a time, and 0 is any.
        return (i, commas [show i, by, pay, "abi.encode(" <> commas ("uint256(0)" : map snd (concatMap wordsOf vs)) <> ")"])
      _ -> no p "write `deploy(Program.main, who, { what the first step publishes })`, and perhaps `{ pay: n }` after it"

    -- A step of a participant, or the one after a time limit: which contract,
    -- what to call it, and the arguments of `_call`
    step q f es = case (f, es) of
      ("publish", [Expr _ (EDot a who), given, o]) -> do
        (i, app) <- contract a
        let ps = participants cx i
        unless (who `elem` ps) $ no q $ "the program has no participant `" <> who <> "`. It has: " <> commas ps
        fs <- record given
        vs0 <- forM fs $ \(x, e) -> (,) x <$> expr cx env e
        let mine = [(l, ns) | (l, w, Just ns) <- stepsIn cx i, w == who]
        let here = [(l, ns) | (l, ns) <- mine, sort ns == sort (map fst fs)]
        when (null here) $
          no q $
            "there is no step in which `" <> who <> "` publishes " <> showNames (map fst fs) <> ". "
              <> (if null mine then "" else "It publishes: " <> intercalate "; " (nub $ map (showNames . snd) mine) <> ". ")
              <> (if null [() | (_, w, Nothing) <- stepsIn cx i, w == who] then "" else "Tests do not support its cases in a `fork` or a `reduce`")
        let found = [(l, ns, s) | (l, ns) <- nub here, s <- app_steps (theApp cx i), sp_line s == Just l]
        when (null found) $
          no q $
            "the contract has no function for this step (line " <> show (fst $ head here) <> " of the program)"
              <> ": the first step is taken by `deploy`"
        apart q [s | (_, _, s) <- found]
        let what = who <> " publishes " <> showNames (snd $ head here)
        sigs <- forM found $ \(_, ns, s) -> (,) s <$> stepCall q s i [(n, fromJust $ lookup n vs0) | n <- ns]
        finish i what app sigs o
      ("publish", [_, _, _]) -> no q "say whose step it is, as in `publish(app.Bob, { guess: true }, { from: bob })`"
      ("timeout", [a, o]) -> do
        (i, app) <- contract a
        let late = filter sp_late $ app_steps (theApp cx i)
        let alone = [s | s <- late, stepTypes i s == Just []]
        when (null alone) $
          no q $
            if null late
              then "this program has no step that is possible after a time limit"
              else "the step after a time limit publishes something, or is of an `api`: use `publish` or `send`"
        apart q alone
        sigs <- forM alone $ \s -> (,) s <$> stepCall q s i []
        finish i "timeout" app sigs o
      (_, _) | f == "publish" -> no q "write `publish(app.Bob, { what the step publishes }, { from: bob })`, with `pay` too if the step pays"
      _ -> no q "write `timeout(app, { from: who })`"
      where
        finish i what app sigs o = do
          fs <- options ["from", "pay"] ["from"] (Just o)
          who <- address cx env (fromJust $ lookup "from" fs)
          pay <- payment fs
          dat <- case sigs of
            [(_, c)] -> return c
            _ -> do
              -- The same step can be several functions: one for each state in
              -- which the contract waits for it. What it waits for is known
              -- only when the test runs.
              r <- fresh
              let n = show $ length sigs
              emit $ "uint256[] memory " <> r <> "s = new uint256[](" <> n <> ");"
              emit $ "bytes[] memory " <> r <> "c = new bytes[](" <> n <> ");"
              forM_ (zip [0 :: Int ..] sigs) $ \(ix, (s, c)) -> do
                emit $ r <> "s[" <> show ix <> "] = " <> show (sp_state s) <> ";"
                emit $ r <> "c[" <> show ix <> "] = " <> c <> ";"
              emit $ "bytes memory " <> r <> " = _step(" <> commas [app, r <> "s", r <> "c"] <> ");"
              return r
          return (i, what, commas [app, who, pay, dat])

    showNames = \case
      [] -> "()"
      [n] -> n
      ns -> "(" <> commas ns <> ")"

    -- In one state, only one step may fit, or the test would not say which.
    apart q ss =
      case [(a, b) | (n, a) <- zip [0 :: Int ..] ss, b <- drop (n + 1) ss, sp_state a == sp_state b] of
        (a, b) : _ ->
          no q $
            "two steps of the program fit, and the contract waits for both at once: "
              <> intercalate " and " (map (maybe "one of the standard library" (("line " <>) . show) . sp_line) [a, b])
              <> ". If they are on one line, put `within` on a line of its own"
        [] -> return ()

    -- What a step takes after the time, which is its first number
    stepTypes i s = case [is | (n, is, _) <- abi_functions (app_abi $ theApp cx i), n == stepName s] of
      [[AbiType "tuple" (AbiType "uint256" _ : ts)]] -> Just ts
      _ -> Nothing
    stepName s = "_reachp_" <> show (sp_number s)

    stepCall q s i vs = case stepTypes i s of
      Just ts | length ts == length vs -> do
        forM_ (zip vs ts) $ \((n, v), t@(AbiType tn _)) ->
          unless (fits (typeOf v) t) $
            no q $ "`" <> n <> "` is " <> tn <> " in the contract, and this is " <> showTy cx (typeOf v)
        let sig = signature (stepName s) [AbiType "tuple" (AbiType "uint256" [] : ts)]
        -- The first number is a time, and 0 is any.
        return $ encoded ("bytes4(0x" <> take 8 (keccak sig) <> ")") $ VS TyUInt "uint256(0)" : map snd vs
      _ -> no q "tests do not support what this step publishes"

    reason i e = do
      s <- literal "the reason" e
      let rs = app_reasons (theApp cx i)
      let Expr q _ = e
      case [re_number r | r <- rs, reasonText r == Just s] of
        [] ->
          no q $
            "the contract never refuses with " <> show s <> ". Its reasons are: "
              <> intercalate "; " (map show $ nub $ mapMaybe reasonText [r | r <- rs, isJust (re_source r)])
        ns -> return (s, ns)

    mustRefuse i what s ns r = do
      j <- site p $ WRefuse i s what
      a <- fresh
      emit $ "uint256[] memory " <> a <> " = new uint256[](" <> show (length ns) <> ");"
      forM_ (zip [0 :: Int ..] ns) $ \(ix, n) -> emit $ a <> "[" <> show ix <> "] = " <> show n <> ";"
      emit $ "_refused(" <> commas [r <> "ok", r, a, j] <> ");"
      return VUnit

    builtin f es = case (f, es) of
      ("account", [e]) -> do
        n <- literal "the name of an account" e
        let a = accountAddress n
        modify $ \st -> st {st_accounts = M.insert n a (st_accounts st)}
        return $ VS TyAddress $ "address(uint160(0x00" <> drop 2 a <> "))"
      ("expect", [c, l]) -> do
        s <- literal "the label" l
        (cv, shown) <- compared c
        i <- site p $ WExpect s (fst <$> shown)
        emit $ "if (!(" <> cv <> ")) _no(" <> commas [i, "\"e\"", maybe "\"\"" snd shown] <> ");"
        return VUnit
      ("expect", [_]) -> no p "say what this means, as in `expect(total == 3, \"the total of two tips\")`"
      ("balance", [e]) -> do
        s <-
          expr cx env e >>= \case
            VS TyAddress s -> return s
            VS (TyApp _) s -> return s
            v -> no p $ "this must be an account or a contract, and is " <> showTy cx (typeOf v)
        bind TyUInt $ s <> ".balance"
      ("now", []) -> bind TyUInt "vm.getBlockNumber()"
      ("wait", [e]) -> later "+" "_wait" e
      ("waitSecs", [e]) -> later "+" "_waitSecs" e
      ("digest", _ : _) -> do
        vs <- mapM (expr cx env) es
        when (null $ concatMap wordsOf vs) $ no p "there is nothing here to make a digest of"
        return $ VS TyDigest $ "uint256(keccak256(abi.encode(" <> commas (map snd $ concatMap wordsOf vs) <> ")))"
      ("send", [c, o]) -> do
        (i, what, app, sig, t) <- apiCall c
        fs <- options ["from", "pay"] ["from"] (Just o)
        who <- address cx env (fromJust $ lookup "from" fs)
        pay <- payment fs
        s <- site p $ WAccept i what
        r <- fresh
        emit $ "bytes memory " <> r <> " = _send(" <> commas [app, who, pay, sig, words_ t, s] <> ");"
        decode t r
      ("send", [_]) -> no p "say who calls, as in `send(app.Api.f(), { from: owner })`"
      (_, _) | f `elem` ["publish", "timeout"] -> do
        (i, what, args) <- step p f es
        s <- site p $ WAccept i what
        emit $ "_send(" <> commas [args, "0", s] <> ");"
        return VUnit
      ("deploy", _) -> do
        (i, args) <- deployment es
        s <- site p $ WAccept i "deploy"
        bind (TyApp i) $ "_deploy(" <> args <> ", " <> s <> ")"
      ("refused", [Expr _ (ECall (Expr _ (EName "deploy")) as), why]) -> do
        (i, args) <- deployment =<< plain as
        (s, ns) <- reason i why
        r <- fresh
        emit $ "(address " <> r <> "a, bytes memory " <> r <> ") = _create(" <> args <> ");"
        emit $ "bool " <> r <> "ok = " <> r <> "a != address(0);"
        mustRefuse i "deploy" s ns r
      ("refused", [Expr q (ECall (Expr _ (EName f')) as), why]) | f' `elem` ["publish", "timeout"] -> do
        (i, what, args) <- step q f' =<< plain as
        (s, ns) <- reason i why
        r <- fresh
        emit $ "(bool " <> r <> "ok, bytes memory " <> r <> ") = _call(" <> args <> ");"
        mustRefuse i what s ns r
      ("refused", [c, o, why]) -> do
        (i, what, app, sig, _) <- apiCall c
        fs <- options ["from", "pay"] ["from"] (Just o)
        who <- address cx env (fromJust $ lookup "from" fs)
        pay <- payment fs
        (s, ns) <- reason i why
        r <- fresh
        emit $ "(bool " <> r <> "ok, bytes memory " <> r <> ") = _call(" <> commas [app, who, pay, sig] <> ");"
        mustRefuse i what s ns r
      ("refused", _) -> no p "say why, as in `refused(app.Api.f(), { from: who }, \"the reason\")` or `refused(deploy(...), \"the reason\")`, and so for `publish` and `timeout`"
      _
        | f `elem` builtins -> no p $ "`" <> f <> "` does not take these arguments"
        | otherwise -> no p $ "`" <> f <> "` is not bound"

    later o f e = do
      n <- uint cx env e
      i <- site p $ WArithmetic o
      emit $ f <> "(" <> n <> ", " <> i <> ");"
      return VUnit

    -- If an `expect` compares two words, then it can say what they were.
    compared e = case e of
      Expr q (EBin o a b) | o `elem` ["==", "!=", "<", "<=", ">", ">="] -> do
        x <- expr cx env a
        y <- expr cx env b
        c <- case o `elem` ["==", "!="] of
          True -> equal cx q o x y
          False -> do
            same cx q "this" TyUInt x
            same cx q "this" TyUInt y
            return $ "(" <> one x <> " " <> o <> " " <> one y <> ")"
        return $ case (x, y) of
          (VS t@(TyApp _) _, _) -> t `seq` (c, Nothing)
          (VS t s, VS _ s') -> (c, Just (t, "abi.encode(" <> commas [s, s'] <> ")"))
          _ -> (c, Nothing)
      _ -> flip (,) Nothing <$> condition cx env e
    one = concatMap snd . wordsOf

equal :: Ctx -> Pos -> String -> Val -> Val -> Tr String
equal cx p o x y = do
  same cx p "both sides" (typeOf x) y
  let each = ["(" <> a <> " == " <> b <> ")" | ((_, a), (_, b)) <- zip (wordsOf x) (wordsOf y)]
  let all_ = if null each then "true" else "(" <> intercalate " && " each <> ")"
  return $ if o == "==" then all_ else "!" <> all_

reasonText :: Reason -> Maybe String
reasonText (Reason {..}) = case re_message of
  Just m -> Just m
  Nothing -> (\(_, _, t) -> t) <$> re_source

theApp :: Ctx -> Int -> App
theApp cx i = let (p, a) = cx_apps cx !! i in pr_apps (cx_programs cx M.! p) M.! a

participants :: Ctx -> Int -> [String]
participants cx i = [n | Item _ (IProtocol a ds _ _) <- appItems cx i, a == snd (cx_apps cx !! i), DParticipant _ n _ _ <- ds]

appItems :: Ctx -> Int -> [Item]
appItems cx i = m_items $ pr_module (cx_programs cx M.! fst (cx_apps cx !! i))

-- | The steps in which one participant publishes or pays: the line, who, and
-- what is published. That is not given for a case of a `fork` or a `reduce`:
-- its function takes the choice of the case too, which tests do not support.
stepsIn :: Ctx -> Int -> [(Int, String, Maybe [String])]
stepsIn cx i = concat [concatMap item is | Item _ (IProtocol a _ is _) <- appItems cx i, a == snd (cx_apps cx !! i)]
  where
    block (Block is _) = concatMap item is
    opt = maybe [] block
    named p who ns = [(p_line p, w, ns) | Expr _ (EName w) <- [who]]
    clauses c = maybe [] (else_ . snd) (c_within c)
    else_ = \case
      ElseExpr _ -> []
      ElseBlock b -> block b
    item (Item p k) = case k of
      IPublish who ns c b -> named p who (Just ns) <> clauses c <> opt b
      IPays who _ c b -> named p who (Just []) <> clauses c <> opt b
      ICall _ _ c _ b -> clauses c <> opt b
      ILoop _ _ _ b -> block b
      IReduce _ _ _ hs t _ -> concatMap handler hs <> maybe [] reduceTimeout t
      IFork hs t _ -> concatMap handler hs <> maybe [] (\(_, _, e) -> else_ e) t
      IIf _ a b -> block a <> maybe [] (either item block) b
      _ -> []
    handler = \case
      Handler _ _ _ c _ b t -> clauses c <> block b <> opt t
      HCase p who _ _ _ _ c b t -> named p who Nothing <> clauses c <> block b <> opt t
    reduceTimeout (ReduceTimeout _ _ who@(Expr p _) b) = named p who (Just []) <> opt b

-- | A function of a contract: its name, its arguments, its answer, and whether
-- it is of an `api` or of a view.
member :: Ctx -> Int -> (String, String) -> (String, [Either String Ty], Either String Ty, Either String Bool)
member cx i (v, f) = case found of
  [(isApi, Type _ (TFun as r))] -> (what, map (programType m) as, programType m r, Right isApi)
  [(isApi, t)] -> (what, [], programType m t, Right isApi)
  _ -> (what, [], Right TyUnit, Left $ "the contract has no `" <> what <> "`. It has: " <> commas (map (\(_, a, b, _) -> a <> "." <> b) every))
  where
    what = v <> "." <> f
    (p, a0) = cx_apps cx !! i
    m = pr_module (cx_programs cx M.! p)
    every =
      concat
        [ [(True, a, x, t) | DApi _ a _ fs _ <- ds, Field _ x _ t <- fs] <> [(False, a, x, t) | DView _ a fs _ <- ds, Field _ x _ t <- fs]
        | Item _ (IProtocol n ds _ _) <- m_items m
        , n == a0
        ]
    found = [(k, t) | (k, a, x, t) <- every, (a, x) == (v, f)]

-- | The names that the first step publishes
published :: Module -> String -> Either String [String]
published m a = case [is | Item _ (IProtocol n _ is _) <- m_items m, n == a] of
  [is] -> go is
  _ -> Left "there is no such protocol"
  where
    go = \case
      Item _ (IPublish _ ns _ _) : _ -> Right ns
      Item _ (IPays _ _ _ _) : _ -> Right []
      Item _ k : is | local k -> go is
      _ -> Left "tests support only programs whose first step is of a participant"
    local = \case
      ILet _ _ _ -> True
      IFn _ _ _ _ _ -> True
      IAt _ _ -> True
      IEach _ _ -> True
      IExpr _ -> True
      _ -> False

-- | What every test uses. It has the names that no other function has.
prelude :: [String]
prelude =
  [ "// SPDX-License-Identifier: UNLICENSED"
  , "pragma solidity ^0.8.20;"
  , ""
  , "interface Vm {"
  , "    function deal(address who, uint256 balance) external;"
  , "    function prank(address sender) external;"
  , "    function roll(uint256 number) external;"
  , "    function warp(uint256 seconds_) external;"
  , "    function assume(bool condition) external pure;"
  , "    function getBlockNumber() external view returns (uint256);"
  , "    function getBlockTimestamp() external view returns (uint256);"
  , "    function getCode(string calldata artifact) external view returns (bytes memory);"
  , "    function toString(uint256 value) external pure returns (string memory);"
  , "    function toString(bytes calldata value) external pure returns (string memory);"
  , "}"
  , ""
  , "contract VerumTest {"
  , "    Vm constant vm = Vm(address(uint160(uint256(keccak256(\"hevm cheat code\")))));"
  , ""
  , "    // The random accounts of this test"
  , "    address[] _accounts;"
  , ""
  , "    // Like any other account, a random one starts with nothing. It is no"
  , "    // contract, and none of the addresses that Ethereum or Foundry use."
  , "    function _given(address a) internal {"
  , "        vm.assume(uint160(a) > 0xffff && a.code.length == 0 && a.balance == 0);"
  , "        vm.assume(a != address(uint160(0x00000000000000000000636f6e736f6c652e6c6f67)));"
  , "        _accounts.push(a);"
  , "    }"
  , ""
  , "    function _begin() internal {"
  , "        vm.roll(1000);"
  , "        vm.warp(1000000);"
  , "    }"
  , ""
  , "    // The number of a place in the test, what happened there, and data"
  , "    function _no(uint256 site, string memory what, bytes memory data) internal pure {"
  , "        if (data.length > 64) assembly { mstore(data, 64) }"
  , "        revert(string.concat(\"VT|\", vm.toString(site), \"|\", what, \"|\", vm.toString(data)));"
  , "    }"
  , ""
  , "    function _add(uint256 a, uint256 b, uint256 site) internal pure returns (uint256 c) {"
  , "        unchecked { c = a + b; }"
  , "        if (c < a) _no(site, \"m\", \"\");"
  , "    }"
  , ""
  , "    function _sub(uint256 a, uint256 b, uint256 site) internal pure returns (uint256) {"
  , "        if (b > a) _no(site, \"m\", \"\");"
  , "        unchecked { return a - b; }"
  , "    }"
  , ""
  , "    function _mul(uint256 a, uint256 b, uint256 site) internal pure returns (uint256 c) {"
  , "        unchecked { c = a * b; }"
  , "        if (a != 0 && c / a != b) _no(site, \"m\", \"\");"
  , "    }"
  , ""
  , "    function _div(uint256 a, uint256 b, uint256 site) internal pure returns (uint256) {"
  , "        if (b == 0) _no(site, \"m\", \"\");"
  , "        return a / b;"
  , "    }"
  , ""
  , "    function _mod(uint256 a, uint256 b, uint256 site) internal pure returns (uint256) {"
  , "        if (b == 0) _no(site, \"m\", \"\");"
  , "        return a % b;"
  , "    }"
  , ""
  , "    function _wait(uint256 n, uint256 site) internal {"
  , "        vm.roll(_add(vm.getBlockNumber(), n, site));"
  , "    }"
  , ""
  , "    function _waitSecs(uint256 n, uint256 site) internal {"
  , "        vm.warp(_add(vm.getBlockTimestamp(), n, site));"
  , "    }"
  , ""
  , "    // The sender gets what they pay, and loses it again if they are refused."
  , "    function _call(address app, address who, uint256 pay, bytes memory data) internal returns (bool ok, bytes memory ret) {"
  , "        uint256 had = who.balance;"
  , "        require(pay <= type(uint256).max - had, \"VT|money\");"
  , "        vm.deal(who, had + pay);"
  , "        vm.prank(who);"
  , "        (ok, ret) = app.call{value: pay}(data);"
  , "        if (!ok) vm.deal(who, had);"
  , "    }"
  , ""
  , "    function _send(address app, address who, uint256 pay, bytes memory data, uint256 answers, uint256 site)"
  , "        internal"
  , "        returns (bytes memory)"
  , "    {"
  , "        (bool ok, bytes memory ret) = _call(app, who, pay, data);"
  , "        if (!ok) _no(site, \"r\", ret);"
  , "        if (ret.length < 32 * answers) _no(site, \"s\", ret);"
  , "        return ret;"
  , "    }"
  , ""
  , "    // The call that fits the state of the contract. If none does, then all"
  , "    // must be refused, so any will do."
  , "    function _step(address app, uint256[] memory states, bytes[] memory calls) internal view returns (bytes memory) {"
  , "        (bool ok, bytes memory ret) = app.staticcall(abi.encodeWithSignature(\"_reachCurrentState()\"));"
  , "        require(ok && ret.length >= 32, \"the contract does not say its state\");"
  , "        uint256 state = abi.decode(ret, (uint256));"
  , "        for (uint256 i = 0; i < states.length; i++) {"
  , "            if (states[i] == state) return calls[i];"
  , "        }"
  , "        return calls[0];"
  , "    }"
  , ""
  , "    function _view(address app, bytes memory data, uint256 answers, uint256 site) internal view returns (bytes memory) {"
  , "        (bool ok, bytes memory ret) = app.staticcall(data);"
  , "        if (!ok) _no(site, \"r\", ret);"
  , "        if (ret.length < 32 * answers) _no(site, \"s\", ret);"
  , "        return ret;"
  , "    }"
  , ""
  , "    function _create(uint256 app, address who, uint256 pay, bytes memory args) internal returns (address a, bytes memory ret) {"
  , "        bytes memory code = abi.encodePacked(vm.getCode(string.concat(\"app\", vm.toString(app), \".emitted.json\")), args);"
  , "        uint256 had = who.balance;"
  , "        require(pay <= type(uint256).max - had, \"VT|money\");"
  , "        vm.deal(who, had + pay);"
  , "        vm.prank(who);"
  , "        assembly {"
  , "            a := create(pay, add(code, 0x20), mload(code))"
  , "        }"
  , "        if (a == address(0)) {"
  , "            assembly {"
  , "                let n := returndatasize()"
  , "                ret := mload(0x40)"
  , "                mstore(ret, n)"
  , "                returndatacopy(add(ret, 0x20), 0, n)"
  , "                mstore(0x40, and(add(add(ret, 0x3f), n), not(0x1f)))"
  , "            }"
  , "            vm.deal(who, had);"
  , "        }"
  , "        for (uint256 i = 0; i < _accounts.length; i++) vm.assume(_accounts[i] != a);"
  , "    }"
  , ""
  , "    function _deploy(uint256 app, address who, uint256 pay, bytes memory args, uint256 site) internal returns (address a) {"
  , "        bytes memory ret;"
  , "        (a, ret) = _create(app, who, pay, args);"
  , "        if (a == address(0)) _no(site, \"r\", ret);"
  , "    }"
  , ""
  , "    // Refused for one of these reasons, and for no other"
  , "    function _refused(bool ok, bytes memory ret, uint256[] memory reasons, uint256 site) internal pure {"
  , "        if (ok) _no(site, \"a\", \"\");"
  , "        for (uint256 i = 0; i < reasons.length; i++) {"
  , "            if (keccak256(ret) == keccak256(abi.encodeWithSignature(\"ReachError(uint256)\", reasons[i]))) return;"
  , "        }"
  , "        _no(site, \"r\", ret);"
  , "    }"
  ]
