{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE NoOverloadedStrings #-}

-- | Random calls of a Verum program, and what "VerumInterp" says must happen.
--
-- A test in @examples/verum/foundry-test/replay@ makes the same calls on the
-- emitted contract. The same seed always gives the same calls.
module VerumCalls
  ( Sequence (..)
  , Step (..)
  , sequences
  , coverage
  , encode
  , accounts
  )
where

import Control.Monad
import Control.Monad.State.Strict
import qualified Crypto.Hash as H
import qualified Data.Aeson as A
import qualified Data.Aeson.Key as K
import Data.Bits
import qualified Data.ByteString.Char8 as B
import qualified Data.ByteString.Lazy as BL
import Data.List (intercalate)
import qualified Data.Map.Strict as M
import Data.Maybe (fromMaybe)
import Data.Word
import Numeric (showHex)
import VerumInterp

-- | Deployed once, and called many times.
data Sequence = Sequence
  { s_number :: Int
  , s_published :: [Val]
  , s_deployed :: Either String [Reading]
  , s_steps :: [Step]
  }

data Step = Step
  { t_call :: Call
  , t_result :: Either String Result
  , t_reads :: [Reading]
  }

-- | As in the other tests of the playground: the first one deploys.
accounts :: [(String, Integer)]
accounts = [("host", 0x4057), ("alice", 0xA11CE), ("bob", 0xB0B), ("carol", 0xCA401), ("payee", 0x9A7EE)]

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

argument :: Integer -> Program -> Maybe Live -> ArgT -> Gen Val
argument mx pr ml = \case
  TUInt -> VUInt <$> amount mx (maybe [] numbers ml) (literals pr)
  TBool -> VBool . (== 1) <$> below 2
  TAddress -> do
    k <- below 2
    VAddr <$> case maybe [] addresses ml of
      as@(_ : _) | k == 0 -> oneOf as
      _ -> oneOf (map snd accounts)
  TNone -> return VUnit

--- Sequences

-- | Many sequences of calls. Stops at the first claim that is false, or at the
-- first thing that cannot be run, and says what led to it.
sequences :: Integer -> Word64 -> Int -> Int -> Program -> Either String [Sequence]
sequences mx seed count len pr = forM [0 .. count - 1] $ \i ->
  -- Each sequence has its own seed, so that one can be made on its own.
  evalState (sequence1 mx len pr i) (seed * 1000003 + fromIntegral i)

sequence1 :: Integer -> Int -> Program -> Int -> Gen (Either String Sequence)
sequence1 mx len pr i = do
  refusable <- (== 0) <$> below 8
  let inputs_ = mapM (argument mx pr Nothing . snd) (inputs pr)
      publish = publication pr host <$> inputs_
      try = (>>= start pr host 0)
  dep <- search (if refusable then 1 else 200) try publish
  case dep of
    (Left e, _) -> return $ Left $ told [] "before the deployment" e
    (Right pub, Left (Refused why)) -> return $ Right $ Sequence i pub (Left why) []
    (Right pub, Left e) -> return $ Left $ told [] ("deploy" <> show pub) e
    (Right pub, Right l) -> fmap (Sequence i pub (Right (reads_ l))) <$> steps l [] len
  where
    host = snd (head accounts)
    reads_ = look (map snd accounts)
    told done c e =
      intercalate "\n" $
        ["sequence " <> show i <> ": " <> showStop e] <> map ("  " <>) (reverse (c : map (describe . t_call) done))
    steps _ done 0 = return $ Right (reverse done)
    steps l done n = do
      c <- choose l
      case call l c of
        Right (l', r) -> steps l' (Step c (Right r) (reads_ l') : done) (n - 1 :: Int)
        Left (Refused why) -> steps l (Step c (Left why) (reads_ l) : done) (n - 1)
        Left e -> return $ Left $ told done (describe c) e
    choose l = do
      f <- oneOf (funs pr)
      k <- below 8
      (c, r) <- search (if k < 2 then 1 else 100) (call l) (random l f)
      -- Sometimes a call that is accepted, but for one thing.
      case r of
        Right _ | k == 2 || k == 3 -> spoil l f c
        _ -> return c
    random l f = do
      who <- oneOf (map snd accounts)
      as <- mapM (argument mx pr (Just l)) (f_args f)
      let c = Call (f_name f) who 0 as
      k <- below 12
      -- Nobody can send more than there is.
      let owed = min mx $ fromMaybe 0 (due l c)
      return c {c_value = max 0 $ min mx $ owed + (if k == 0 then 1 else if k == 1 then -1 else 0)}
    spoil l f c = do
      k <- below (2 + length (c_args c))
      case k of
        0 -> (\w -> c {c_who = w}) <$> oneOf (map snd accounts)
        1 -> return c {c_value = if c_value c == mx then 0 else c_value c + 1}
        _ -> do
          v <- argument mx pr (Just l) (f_args f !! (k - 2))
          let as = [if j == k - 2 then v else a | (j, a) <- zip [0 ..] (c_args c)]
              c' = c {c_args = as}
          return c' {c_value = min mx $ fromMaybe (c_value c) (due l c')}

-- | Try candidates until one is not refused. A failure ends the search too.
search :: Int -> (a -> Either Stop b) -> Gen a -> Gen (a, Either Stop b)
search n try gen = do
  x <- gen
  case try x of
    Left (Refused _) | n > 1 -> search (n - 1) try gen
    r -> return (x, r)

-- | How often each function was accepted and refused.
coverage :: Program -> [Sequence] -> [(String, (Int, Int))]
coverage pr ss = [(f_name f, M.findWithDefault (0, 0) (f_name f) m) | f <- funs pr]
  where
    m = M.fromListWith (\(a, b) (c, d) -> (a + c, b + d)) [(c_fun (t_call t), either (const (0, 1)) (const (1, 0)) (t_result t)) | s <- ss, t <- s_steps s]

--- For the test on the contract

describe :: Call -> String
describe (Call f who v as) =
  f <> "(" <> intercalate ", " (map named as) <> ") from " <> named (VAddr who) <> (if v == 0 then "" else " paying " <> show v)
  where
    named = \case
      VAddr a | Just n <- lookup a [(x, y) | (y, x) <- accounts] -> n
      x -> show x

hex :: Integer -> String
hex n = let h = showHex n "" in replicate (64 - length h) '0' <> h

wordOf :: Val -> String
wordOf = \case
  VUInt n -> hex n
  VBool b -> hex (if b then 1 else 0)
  VAddr a -> hex a
  -- A call that answers `()` gives a Bool that is false.
  VUnit -> hex 0
  v -> error ("not one word: " <> show v)

calldata :: String -> [ArgT] -> [Val] -> String
calldata f ts vs = "0x" <> take 8 (show (H.hashWith H.Keccak_256 (B.pack sig))) <> concatMap wordOf vs
  where
    sig = f <> "(" <> intercalate "," (map abi ts) <> ")"
    abi = \case
      TUInt -> "uint256"
      TBool -> "bool"
      TAddress -> "address"
      TNone -> error "an argument without a value"

readData :: Reading -> (String, String)
readData = \case
  ReadView f ts vs r -> (calldata f ts vs, either (const "0x") (("0x" <>) . wordOf) r)
  -- `Maybe` in the ABI: which one it is, `None`'s nothing, `Some`'s value.
  ReadMap n a mv ->
    ( calldata ("_reachm_" <> show n <> "Ref") [TAddress] [VAddr a]
    , "0x" <> concat [hex (maybe 0 (const 1) mv), hex 0, maybe (hex 0) wordOf mv]
    )

-- | One line of JSON, with a column for each thing that the test needs.
-- @reads@ are made after the deployment and after each call; @seen@ has their
-- answers, in that order.
encode :: Program -> Sequence -> BL.ByteString
encode pr s =
  A.encode $
    A.object
      [ K.fromString "number" A..= s_number s
      , K.fromString "published" A..= ("0x" <> hex 0 <> concatMap wordOf (s_published s))
      , K.fromString "deployed" A..= either (const False) (const True) (s_deployed s)
      , K.fromString "what" A..= map (describe . t_call) steps
      , K.fromString "who" A..= map (address . c_who . t_call) steps
      , K.fromString "value" A..= map (show . c_value . t_call) steps
      , K.fromString "data" A..= [calldata (c_fun c) (types c) (c_args c) | t <- steps, let c = t_call t]
      , K.fromString "why" A..= map (either id (const "") . t_result) steps
      , K.fromString "answer" A..= map (("0x" <>) . either (const "") (wordOf . res_answer) . t_result) steps
      , K.fromString "paid" A..= [show (either (const 0) (M.findWithDefault 0 a . res_paid) (t_result t)) | t <- steps, (_, a) <- accounts]
      , K.fromString "held" A..= drop 1 (scanl (\b t -> either (const b) (show . res_balance) (t_result t)) "0" steps)
      , K.fromString "reads" A..= map (fst . readData) first
      , K.fromString "seen" A..= map (snd . readData) (first <> concatMap t_reads steps)
      ]
  where
    steps = s_steps s
    first = either (const []) id (s_deployed s)
    types c = concat [f_args f | f <- funs pr, f_name f == c_fun c]
    address a = "0x" <> drop 24 (hex a)
