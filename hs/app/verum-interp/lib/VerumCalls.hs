{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE NoOverloadedStrings #-}

-- | Random calls of a Verum program, and what "VerumInterp" says must happen,
-- as traces in JSON.
--
-- A test in @examples/verum/foundry-test/replay@ makes the same calls on the
-- emitted contract. The same seed always gives the same calls, and a trace can
-- be run again: see @research/verum/assurance/differential-testing.md@.
module VerumCalls
  ( Trace (..)
  , Outcome (..)
  , traces
  , rerun
  , coverage
  , header
  , encode
  , callText
  , decode
  , accounts
  , theToken
  , firstBlock
  )
where

import Control.Monad
import Control.Monad.State.Strict
import qualified Crypto.Hash as H
import qualified Data.Aeson as A
import qualified Data.Aeson.Key as K
import qualified Data.Aeson.Types as A
import Data.Bits
import qualified Data.ByteString.Char8 as B
import Data.Char (ord)
import Data.List (intercalate, nub)
import qualified Data.Map.Strict as M
import Data.Maybe (fromMaybe, isJust)
import Data.Word
import Numeric (readHex, showHex)
import VerumInterp

-- | Calls of one contract, of which the first deploys it. The last one may have
-- stopped the interpreter, because a claim is false or it cannot be run.
data Trace = Trace
  { t_number :: Int
  , t_steps :: [(Call, Outcome)]
  }

data Outcome
  = Accepted Result Live
  | Rejected Why String Live
  | Stopped Stop

-- | As in the other tests of the playground: the first one deploys.
accounts :: [(String, Integer)]
accounts = [("host", 0x4057), ("alice", 0xA11CE), ("bob", 0xB0B), ("carol", 0xCA401), ("payee", 0x9A7EE)]

-- | Where the test puts its token.
theToken :: Integer
theToken = 0x70CE4

-- | Time is the number of the block. This is when a program is deployed.
firstBlock :: Integer
firstBlock = 1000

--- Random choices

type Gen = State Word64

-- | splitmix64
random64 :: Gen Word64
random64 = do
  s <- (+ 0x9E3779B97F4A7C15) <$> get
  put s
  let a = (s `xor` (s `shiftR` 30)) * 0xBF58476D1CE4E5B9
      b = (a `xor` (a `shiftR` 27)) * 0x94D049BB133111EB
  return $ b `xor` (b `shiftR` 31)

below :: Int -> Gen Int
below n = fromIntegral . (`mod` fromIntegral n) <$> random64

oneOf :: [a] -> Gen a
oneOf xs = (xs !!) <$> below (length xs)

-- | A number near one that matters. A uniform one would nearly always be huge.
amount :: Integer -> [Integer] -> [Integer] -> Gen Integer
amount mx here text = do
  k <- below 10
  n <- case k of
    _
      | k < 5 && not (null here) -> oneOf here
      | k < 7 && not (null text) -> oneOf text
      | k == 7 -> oneOf [0, 1, mx]
      | k == 8 && not (null here) -> (mx -) <$> oneOf here
      | otherwise -> fromIntegral <$> below 100
  d <- oneOf [0, 0, 0, 1, -1]
  return $ max 0 (min mx (n + d))

argument :: Integer -> Program -> Integer -> Live -> ArgT -> Gen Val
argument mx pr time l = \case
  TUInt -> VUInt <$> number
  TBool -> VBool . (== 1) <$> below 2
  TAddress -> do
    k <- below 2
    VAddr <$> case addresses l of
      as@(_ : _) | k == 0 -> oneOf as
      _ -> oneOf (map snd accounts)
  TToken -> return $ VToken theToken
  TDigest -> VDigest . Left <$> number
  TBytes n -> VStr <$> replicateM n (oneOf ['a' .. 'z'])
  TNone -> return VUnit
  where
    -- Deadlines that a few calls can reach.
    number = do
      k <- below 3
      if timed pr && k == 0 then (time +) <$> oneOf [2, 5, 10, 20] else amount mx (numbers l) (literals pr)

-- | Another value of the same type.
another :: Integer -> Program -> Integer -> Live -> Val -> Gen Val
another mx pr time l v = case v of
  VUInt _ -> go TUInt
  VBool _ -> go TBool
  VAddr _ -> go TAddress
  VDigest _ -> go TDigest
  _ -> return v
  where
    go = argument mx pr time l

--- Traces

-- | Many sequences of calls, each with a seed of its own.
traces :: Integer -> Word64 -> Int -> Int -> Program -> [Trace]
traces mx seed count len pr = [evalState (trace1 mx len pr i) (seed * 1000003 + fromIntegral i) | i <- [0 .. count - 1]]

outcome :: Live -> Call -> Outcome
outcome l c = case call l c of
  Right (l', r) -> Accepted r l'
  Left (Refused w m) -> Rejected w m l
  Left e -> Stopped e

-- | Run the calls of a trace again. What the trace says about them is not read.
rerun :: Program -> (Int, [Call]) -> Trace
rerun pr (n, calls) = Trace n $ case calls of
  [] -> []
  c : cs ->
    let o = outcome (begin pr) c
     in (c, o) : case o of
          Accepted _ l -> go (c_time c) l cs
          _ -> []
  where
    go _ _ [] = []
    go time l (c : cs)
      | c_time c < time = [(c, Stopped (Broken (Pos 0 0) "time goes back"))]
      | otherwise =
        let o = outcome l c
         in (c, o) : case o of
              Accepted _ l' -> go (c_time c) l' cs
              Rejected _ _ l' -> go (c_time c) l' cs
              Stopped _ -> []

-- | A call, and the program once its participant has chosen what to publish. Or
-- why its own code stops.
type Candidate = Either (Call, Stop) (Call, Live)

trace1 :: Integer -> Int -> Program -> Int -> Gen Trace
trace1 mx len pr i = do
  refusable <- (== 0) <$> below 8
  late <- below 8
  -- Mostly deploy a program in which something is possible before its limits.
  let begun l = late == 0 || ended l || not (null (early firstBlock l))
  first <- search begun (if refusable then 1 else 200) $ concat <$> forM (open start) (\x -> pure <$> candidate firstBlock start (op_name x) (Just host))
  fmap (Trace i) $ case first of
    Nothing -> return []
    Just (Left (c, e)) -> return [(c, Stopped e)]
    Just (Right (c, l)) -> case outcome l c of
      o@(Accepted _ l') -> ((c, o) :) <$> go len firstBlock l' [] (0 :: Int)
      o -> return [(c, o)]
  where
    start = begin pr
    host = snd (head accounts)
    apis = map f_name (funs pr)
    go 0 _ _ _ _ = return []
    -- Nothing more can happen: a few calls show that.
    go _ _ _ _ 3 = return []
    go n time l old over =
      lasting (2 :: Int) (choose time l old) >>= \case
        Nothing -> go (n - 1 :: Int) time l old over
        Just (Left (c, e)) -> return [(c, Stopped e)]
        Just (Right (c, l1)) -> do
          let o = outcome l1 c
              next l' = ((c, o) :) <$> go (n - 1) (c_time c) l' (c : old) (if ended l' then over + 1 else over)
          case o of
            Accepted _ l' -> next l'
            Rejected _ _ _ -> next l
            Stopped _ -> return [(c, o)]

    early time l = [op_name o | o <- open l, maybe True (\(after, t) -> not after && time < t) (op_limit o)]

    -- Mostly prefer a call after which something can still happen.
    lasting m gen =
      gen >>= \case
        Just (Right (c, l1)) | m > 0
                               , Accepted _ l' <- outcome l1 c
                               , ended l' -> do
          k <- below 4
          if k == 0 then return (Just (Right (c, l1))) else lasting (m - 1) gen
        r -> return r

    choose time l old = do
      again <- below 12
      late <- below 6
      other <- below 8
      -- Steps after a time limit mostly end the program: take them seldom,
      -- until nothing else is possible. Sometimes call what is not awaited.
      let afterwards = [op_name o | o <- open l, maybe False fst (op_limit o)]
          names
            | other == 0 && not (null apis) = apis
            | null (early time l) || late == 0 && not (null afterwards) = afterwards <> [f | null afterwards, f <- apis]
            | otherwise = early time l
      if (again == 0 || null names) && not (null old)
        then (\c -> Just $ Right (c {c_time = max time (c_time c), c_value = min (elsewhere l) (c_value c)}, strays (c_fun c) l)) <$> oneOf old
        else
          if null names
            then return Nothing
            else do
              f <- oneOf names
              k <- below 8
              found <- search (const True) (if k < 2 then 1 else 100) (pure <$> candidate time l f Nothing)
              -- Sometimes a call that is accepted, but for one thing.
              case found of
                Just (Right (c, l1)) | k == 2 || k == 3, Accepted _ _ <- outcome l1 c -> Just . Right <$> spoil l1 c
                _ -> return found

    -- What it publishes is not what its own code chose.
    strays f l = if f `elem` apis then l else deviate f l

    -- A call of an API, or a step of a participant. Nothing: the participant's
    -- own code refuses what its frontend answers.
    candidate :: Integer -> Live -> String -> Maybe Integer -> Gen (Maybe Candidate)
    candidate time l f as_ = do
      let here = [x | x <- open l, op_name x == f]
      who <- case (as_, here) of
        (Just w, _) -> return w
        (_, x : _) | Just ws <- op_who x -> do
          k <- below 6
          oneOf (if k == 0 then map snd accounts else ws)
        _ -> oneOf (map snd accounts)
      t <- if isJust as_ then return time else later time l (or [late | x <- here, Just (late, _) <- [op_limit x]])
      let c0 = Call f who 0 0 t []
      case [x | x <- funs pr, f_name x == f] of
        x : _ -> do
          vs <- mapM (argument mx pr t l) (f_args x)
          Just . Right . flip (,) l <$> pays l c0 {c_args = vs}
        [] -> do
          let given = fromMaybe [] (lookup (takeWhile (/= '@') f) (parts pr))
          answers <- forM given $ \(n, isFun, ty) -> do
            v <- argument mx pr t l ty
            return (n, if isFun then VFun (const (return v)) else v)
          case honest l who answers f of
            Left (Refused _ _) -> return Nothing
            Left e -> return $ Just $ Left (c0, e)
            Right (vs, l') -> do
              k <- below 8
              if k == 0 && not (null vs)
                then do
                  vs' <- change t l vs
                  Just . Right . flip (,) (strays f l') <$> pays l' c0 {c_args = vs'}
                else Just . Right . flip (,) l' <$> pays l' c0 {c_args = vs}

    change t l vs = do
      j <- below (length vs)
      forM (zip [0 ..] vs) $ \(j', v) -> if j == j' then another mx pr t l v else return v

    -- Mostly what the call has to pay.
    pays l c = do
      -- Nobody can send more than there is.
      let (money, tokens) = fromMaybe (0, 0) (due l c)
          near n = \case
            0 -> n + 1
            1 -> n - 1
            _ -> n
      k <- below 12
      j <- below 12
      return c {c_value = max 0 $ min (elsewhere l) $ near money k, c_tokens = if tokens == 0 then 0 else max 0 $ min mx $ near tokens j}

    later time l late = do
      k <- below 8
      let soon = [n + d | n <- numbers l, d <- [-1, 0, 1], n + d >= time, n + d <= time + 1000]
      case k of
        _
          | not (null soon) && (k == 7 || late && k > 1) -> oneOf soon
          | k == 6 -> return $ time + 1
          | otherwise -> return time

    spoil l c = do
      let n = length (c_args c)
          -- Just before and just after its time limit.
          limits = [t + d | o <- open l, op_name o == c_fun c, Just (_, t) <- [op_limit o], d <- [-1, 0], t + d >= c_time c, t + d <= c_time c + 1000]
      atLimit <- below 2
      k <- if atLimit == 0 && not (null limits) then return 3 else below (4 + n)
      case k of
        0 -> (\w -> (c {c_who = w}, l)) <$> oneOf (map snd accounts)
        1 -> return (c {c_value = if c_value c >= elsewhere l then 0 else c_value c + 1}, l)
        2 -> return (c {c_tokens = max 0 (c_tokens c - 1)}, l)
        3 -> (\t -> (c {c_time = t}, l)) <$> (if null limits then later (c_time c) l True else oneOf limits)
        _ -> do
          vs <- change (c_time c) l (c_args c)
          let c' = c {c_args = vs}
              (money, tokens) = fromMaybe (c_value c, c_tokens c) (due l c')
          return (c' {c_value = min (elsewhere l) money, c_tokens = min mx tokens}, strays (c_fun c) l)

    -- Try candidates until one is accepted, with a good result. Something false ends the search
    -- too. Nothing: the participant's code refused every answer.
    search :: (Live -> Bool) -> Int -> Gen [Maybe Candidate] -> Gen (Maybe Candidate)
    search good = attempt (400 :: Int)
      where
        attempt 0 _ _ = return Nothing
        attempt m n gen =
          gen >>= \case
            Just r@(Right (c, l)) : _
              | n > 1, again (outcome l c) -> attempt (m - 1) (n - 1) gen
              | otherwise -> return $ Just r
            Just r : _ -> return $ Just r
            _ -> attempt (m - 1) n gen
        again = \case
          Rejected _ _ _ -> True
          Accepted _ l -> not (good l)
          Stopped _ -> False

-- | How often each function and each step was accepted and refused.
coverage :: Program -> [Trace] -> [(String, (Int, Int))]
coverage pr ts = [(f, M.findWithDefault (0, 0) f m) | f <- map f_name (funs pr) <> stepNames pr]
  where
    m = M.fromListWith (\(a, b) (c, d) -> (a + c, b + d)) $ do
      t <- ts
      (c, o) <- t_steps t
      case o of
        Accepted _ _ -> [(c_fun c, (1, 0))]
        Rejected _ _ _ -> [(c_fun c, (0, 1))]
        Stopped _ -> []

--- For a person

callText :: Call -> String
callText (Call f who v toks time as) =
  f <> "(" <> intercalate ", " (map named as) <> ") from " <> named (VAddr who)
    <> (if v == 0 then "" else " paying " <> show v)
    <> (if toks == 0 then "" else " with " <> show toks <> " tokens")
    <> " in block "
    <> show time
  where
    named = \case
      VAddr a | Just n <- lookup a [(x, y) | (y, x) <- accounts] -> n
      x -> show x

--- For the contract

hex :: Integer -> String
hex n = let h = showHex n "" in replicate (64 - length h) '0' <> h

keccak :: String -> String
keccak = show . H.hashWith H.Keccak_256 . B.pack

bytesOf :: String -> String
bytesOf = \case
  a : b : r -> toEnum (fst (head (readHex [a, b]))) : bytesOf r
  _ -> ""

wordOf :: Val -> String
wordOf = \case
  VUInt n -> hex n
  VBool b -> hex (if b then 1 else 0)
  VAddr a -> hex a
  VToken t -> hex t
  -- A call that answers `()` gives a Bool that is false.
  VUnit -> hex 0
  VStr s -> take 64 $ concatMap (\c -> let h = showHex (ord c) "" in replicate (2 - length h) '0' <> h) s <> replicate 64 '0'
  VDigest (Left n) -> hex n
  VDigest (Right vs) -> keccak (bytesOf (concatMap wordOf vs))
  v -> error ("not one word: " <> show v)

signature :: [ArgT] -> String
signature ts = "(" <> intercalate "," (concatMap abi ts) <> ")"
  where
    abi = \case
      TUInt -> ["uint256"]
      TDigest -> ["uint256"]
      TBool -> ["bool"]
      TAddress -> ["address"]
      TToken -> ["address"]
      TBytes n -> ["bytes" <> show n]
      TNone -> []

typeOf :: Val -> ArgT
typeOf = \case
  VBool _ -> TBool
  VAddr _ -> TAddress
  VToken _ -> TToken
  VDigest _ -> TDigest
  VStr s -> TBytes (length s)
  _ -> TUInt

readData :: Reading -> (String, String)
readData = \case
  ReadView f ts vs r -> (selected f ts vs, either (const "0x") (("0x" <>) . wordOf) r)
  -- `Maybe` in the ABI: which one it is, `None`'s nothing, `Some`'s value.
  ReadMap n a mv ->
    ( selected ("_reachm_" <> show n <> "Ref") [TAddress] [VAddr a]
    , "0x" <> concat [hex (maybe 0 (const 1) mv), hex 0, maybe (hex 0) wordOf mv]
    )
  where
    selected f ts vs = "0x" <> take 8 (keccak (f <> signature ts)) <> concatMap wordOf vs

--- JSON

infixr 8 .=

(.=) :: A.ToJSON a => String -> a -> A.Pair
k .= v = K.fromString k A..= v

address :: Integer -> String
address a = "0x" <> drop 24 (hex a)

valJson :: Val -> A.Value
valJson = \case
  VUInt n -> one "UInt" (show n)
  VBool b -> one "Bool" b
  VAddr a -> one "Address" (address a)
  VToken a -> one "Token" (address a)
  VUnit -> one "Unit" A.Null
  VStr s -> one "Bytes" s
  VTuple vs -> one "Tuple" (map valJson vs)
  VRec m -> one "Record" (fields (M.toList m))
  VData c mv -> one "Data" (A.object ["constructor" .= c, "payload" .= fmap valJson mv])
  VDigest (Left n) -> one "Digest" (show n)
  VDigest (Right vs) -> one "Digest" (map valJson vs)
  v -> one "Other" (show v)
  where
    one k v = A.object [k .= v]

fields :: [(String, Val)] -> A.Value
fields xs = A.object [x .= valJson v | (x, v) <- xs]

-- | The values that a call can have.
valFrom :: A.Value -> A.Parser Val
valFrom = A.withObject "a value" $ \o ->
  msum
    [ VUInt <$> (key o "UInt" >>= decimal)
    , VBool <$> key o "Bool"
    , VAddr <$> (key o "Address" >>= hexadecimal)
    , VToken <$> (key o "Token" >>= hexadecimal)
    , VStr <$> key o "Bytes"
    , VDigest . Left <$> (key o "Digest" >>= decimal)
    , VDigest . Right <$> (key o "Digest" >>= mapM valFrom)
    ]

key :: A.FromJSON a => A.Object -> String -> A.Parser a
key o k = o A..: K.fromString k

decimal, hexadecimal :: String -> A.Parser Integer
decimal s
  | not (null s), all (`elem` ['0' .. '9']) s, read s <= (2 ^ (256 :: Integer) - 1 :: Integer) = return (read s)
  | otherwise = fail ("not a number: " <> s)
hexadecimal = \case
  '0' : 'x' : h | length h == 40, [(n, "")] <- readHex h -> return n
  s -> fail ("not an address: " <> s)

-- | The calls of a trace. The rest of it is what they did, and is not read.
decode :: A.Value -> A.Parser (Int, [Call])
decode = A.withObject "a trace" $ \o -> (,) <$> key o "number" <*> (key o "steps" >>= mapM step)
  where
    step = A.withObject "a step" $ \o -> do
      c_fun <- key o "action"
      c_who <- key o "caller" >>= hexadecimal
      c_value <- key o "payment" >>= decimal
      c_tokens <- key o "tokens" >>= decimal
      c_time <- key o "time"
      c_args <- key o "args" >>= mapM valFrom
      return Call {..}

stopJson :: Stop -> A.Value
stopJson e = A.object ["kind" .= kind, "line" .= l, "column" .= c, "message" .= showStop e]
  where
    (kind, Pos l c) = case e of
      Refused _ _ -> ("refused", Pos 0 0)
      FalseClaim p _ -> ("false-claim", p)
      Unsupported p _ -> ("unsupported", p)
      Broken p _ -> ("broken", p)

-- | What does not change from one trace of a program to the next.
header :: FilePath -> Either Stop Program -> A.Value
header fp r =
  A.object $
    ["format" .= "verum-trace/1", "program" .= fp] <> case r of
      Left e -> ["stop" .= stopJson e]
      Right pr ->
        [ "functions" .= map f_name (funs pr)
        , "steps" .= stepNames pr
        , "notEvaluated" .= [A.object ["line" .= l, "claim" .= m] | (Pos l _, m) <- notEvaluated pr]
        , "accounts" .= A.object [n .= address a | (n, a) <- accounts]
        , "token" .= address theToken
        , "eventTopics" .= nub [topic e | e <- eventNames pr]
        , "reads" .= map (fst . readData) (look (map snd accounts) (begin pr))
        ]

topic :: (String, [ArgT]) -> String
topic (e, ts) = "0x" <> keccak (e <> signature ts)

-- | @evm@ has what the contract is called with, and what must be seen then.
encode :: Program -> Trace -> A.Value
encode pr (Trace n ss) = A.object ["number" .= n, "steps" .= zipWith3 step (True : repeat False) (start : map after ss) ss]
  where
    start = begin pr
    after = \case
      (_, Accepted _ l) -> l
      (_, Rejected _ _ l) -> l
      (_, Stopped _) -> start
    currency = maybe "network" address
    stateOf l =
      A.object
        [ "values" .= fields (remembered l)
        , "terminated" .= ended l
        , "waitsFor" .= map op_name (open l)
        ]
    step deploys before (c, o) =
      A.object $
        [ "action" .= c_fun c
        , "text" .= callText c
        , "caller" .= address (c_who c)
        , "payment" .= show (c_value c)
        , "tokens" .= show (c_tokens c)
        , "time" .= c_time c
        , "args" .= map valJson (c_args c)
        , "before" .= stateOf before
        ]
          <> case o of
            Stopped e -> ["status" .= "stopped", "stop" .= stopJson e]
            Accepted r l ->
              [ "status" .= "accepted"
              , "returns" .= valJson (res_answer r)
              , "transfers" .= [A.object ["to" .= address a, "currency" .= currency cur, "amount" .= show k] | (a, cur, k) <- res_paid r]
              , "events" .= [A.object ["name" .= e, "args" .= map valJson vs] | (e, vs) <- res_events r]
              , "after" .= stateOf l
              ]
                <> seen r l
            Rejected w m l ->
              [ "status" .= "rejected"
              , "category" .= whyName w
              , "reason" .= m
              , "after" .= stateOf l
              ]
                <> seen (Result VUnit [] [] (heldBefore l) []) l
      where
        heldBefore l = heldBy l
        types = case [f_args f | f <- funs pr, f_name f == c_fun c] of
          ts : _ -> ts
          [] -> map typeOf (c_args c)
        isApi = c_fun c `elem` map f_name (funs pr)
        given :: Maybe Integer -> Integer -> Integer
        given cur a
          | a /= c_who c = 0
          | cur == Nothing = c_value c
          | otherwise = c_tokens c
        balance r cur a =
          given cur a
            - (if a == c_who c then sum [k | (cur', k) <- res_owed r, cur' == cur] else 0)
            + sum [k | (b, cur', k) <- res_paid r, a == b, cur' == cur]
        seen r l =
          [ "balanceChanges"
              .= A.object
                [ x .= A.object ["network" .= show (balance r Nothing a - given Nothing a), "token" .= show (balance r tok a - given tok a)]
                | (x, a) <- accounts
                ]
          , "evm"
              .= A.object
                [ "signature" .= if isApi then c_fun c <> signature types else "(" <> signature (TUInt : types) <> ")"
                , -- A step has no name in the contract, but a line in the source
                  "line" .= if isApi || deploys then A.Null else A.toJSON (read (drop 1 (dropWhile (/= '@') (c_fun c))) :: Int)
                , "arguments" .= ("0x" <> (if isApi then "" else hex 0) <> concat [wordOf v | v <- c_args c, isWord v])
                , "returned" .= case o of
                    Accepted _ _ | not deploys -> "0x" <> wordOf (res_answer r)
                    _ -> "0x"
                , "balances" .= [show (balance r Nothing a) | (_, a) <- accounts]
                , "tokenBalances" .= [show (balance r tok a) | (_, a) <- accounts]
                , "held" .= show (M.findWithDefault 0 Nothing (res_held r))
                , "tokensHeld" .= show (M.findWithDefault 0 tok (res_held r))
                , "events" .= [A.object ["topic" .= topic (e, map typeOf vs), "data" .= ("0x" <> concatMap wordOf vs)] | (e, vs) <- res_events r]
                , "terminated" .= ended l
                , "seen" .= map (snd . readData) (look (map snd accounts) l)
                ]
          ]
        tok = Just theToken
        isWord = \case
          VUnit -> False
          _ -> True
