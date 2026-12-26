module Reach.Test_EvmCode (spec_evmCode) where

import Control.Monad
import qualified Data.ByteString as BS
import Data.Word (Word8)
import Reach.EvmCode
import Test.Hspec

-- | The opcodes that EIPs and the execution specs give for Osaka, written out
-- apart from the table in the module.
osaka :: [Word8]
osaka =
  [0x00 .. 0x0b]
    <> [0x10 .. 0x1d]
    <> [0x1e, 0x20]
    <> [0x30 .. 0x3f]
    <> [0x40 .. 0x4a]
    <> [0x50 .. 0x5f]
    <> [0x60 .. 0x7f]
    <> [0x80 .. 0x8f]
    <> [0x90 .. 0x9f]
    <> [0xa0 .. 0xa4]
    <> [0xf0, 0xf1, 0xf2, 0xf3, 0xf4, 0xf5, 0xfa, 0xfd, 0xfe, 0xff]

refused :: [(Word8, String, EvmReason)]
refused =
  [ (0x31, "BALANCE", ER_Balance)
  , (0x47, "SELFBALANCE", ER_Balance)
  , (0x54, "SLOAD", ER_Storage)
  , (0x55, "SSTORE", ER_Storage)
  , (0x5a, "GAS", ER_Gas)
  , (0x5c, "TLOAD", ER_Storage)
  , (0x5d, "TSTORE", ER_Storage)
  , (0xa0, "LOG0", ER_Acts)
  , (0xa1, "LOG1", ER_Acts)
  , (0xa2, "LOG2", ER_Acts)
  , (0xa3, "LOG3", ER_Acts)
  , (0xa4, "LOG4", ER_Acts)
  , (0xf0, "CREATE", ER_Acts)
  , (0xf1, "CALL", ER_Acts)
  , (0xf2, "CALLCODE", ER_Removes)
  , (0xf4, "DELEGATECALL", ER_Removes)
  , (0xf5, "CREATE2", ER_Acts)
  , (0xfa, "STATICCALL", ER_Acts)
  , (0xff, "SELFDESTRUCT", ER_Removes)
  ]

spec_evmCode :: Spec
spec_evmCode = describe "the code of an evmRead" $ do
  let rd = readEvmCode . BS.pack
  let clean = EvmCode [] []
  it "refuses each opcode that has no place in a read, and says where" $
    forM_ refused $ \(b, name, why) ->
      rd [0x5f, b, 0x00] `shouldBe` EvmCode [EvmRefused 1 name why] []
  it "refuses no other opcode of Osaka, and does not know the rest" $
    forM_ [minBound .. maxBound] $ \b -> do
      let EvmCode {..} = rd [b]
      null ec_refused `shouldBe` (b `notElem` map (\(x, _, _) -> x) refused)
      ec_unknown `shouldBe` [(0, b) | b `notElem` osaka]
  it "skips the data of each PUSH, and nothing more" $
    forM_ [1 .. 32] $ \n -> do
      let push = 0x5f + fromIntegral n : replicate n 0xff
      rd push `shouldBe` clean
      rd (push <> [0xff]) `shouldBe` EvmCode [EvmRefused (n + 1) "SELFDESTRUCT" ER_Removes] []
  it "has no data after PUSH0" $
    rd [0x5f, 0xff] `shouldBe` EvmCode [EvmRefused 1 "SELFDESTRUCT" ER_Removes] []
  it "ends in the data of a PUSH that is cut off" $
    rd (0x7f : replicate 5 0xff) `shouldBe` clean
  it "reads what comes after the code has ended" $
    forM_ [0x00, 0xf3, 0xfd, 0xfe] $ \end ->
      rd [end, 0xff] `shouldBe` EvmCode [EvmRefused 1 "SELFDESTRUCT" ER_Removes] []
  it "says where an unknown opcode is, and still reads the bytes after it" $
    rd [0x00, 0x0c, 0xff] `shouldBe` EvmCode [EvmRefused 2 "SELFDESTRUCT" ER_Removes] [(1, 0x0c)]
  -- If 0x0c had one byte of data, this would run SELFDESTRUCT.
  it "can miss an opcode after an unknown one, and then there is an unknown one to report" $
    rd ([0x0c, 0x7f, 0xff] <> replicate 31 0x00) `shouldBe` EvmCode [] [(0, 0x0c)]
  it "stays in step after the data that EIP-8024 allows" $
    forM_ [0xe6, 0xe7, 0xe8] $ \op ->
      forM_ ([0x00 .. 0x5a] <> [0x80 .. 0xff]) $ \x ->
        EvmRefused 2 "SELFDESTRUCT" ER_Removes `elem` ec_refused (rd [op, x, 0xff]) `shouldBe` True
  it "finds nothing in no code" $
    rd [] `shouldBe` clean
