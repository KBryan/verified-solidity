-- | Reads the EVM code that a program gives to `Contract.evmRead`, and says
-- which of its opcodes are refused and which are not known here.
--
-- The contract only ever makes a `STATICCALL` to this code, so nothing in it can
-- hurt the contract itself. But anyone can call it with an ordinary `CALL`, and
-- then it can do whatever its bytes say. If it can destroy itself, a stranger can
-- remove it, and every later read gets an answer without any bytes.
--
-- `GAS`, `BALANCE` and `SELFBALANCE` are refused because of what they answer.
-- Whoever calls the program chooses the gas, and anyone can send ETH to the code
-- or another account, so each could choose the answer. `BALANCE` is refused for
-- every account, because `ADDRESS BALANCE` is `SELFBALANCE`, and the account is
-- not known here. Without `GAS`, too little gas can only make the call fail, and
-- then the step reverts.
--
-- The bytes are read in order, and the data after `PUSH1` to `PUSH32` is skipped.
-- The EVM finds the valid jump targets in the same way, so nothing that it can
-- run is hidden in that data. Whether a refused opcode can be reached is not
-- considered.
--
-- That reading is only certain up to the first opcode that is not known, since
-- that one may have data after it, which is then taken for opcodes. A `7f` in
-- that data would skip 32 bytes that do run.
--
-- `DUPN`, `SWAPN` and `EXCHANGE` (EIP-8024, not final) have one byte of data. It
-- cannot hide a refused opcode: the EIP does not allow the bytes `5b` to `7f`
-- there, so it is never a `PUSH`, and reading it as an opcode of one byte leaves
-- the rest in step. With a byte that is not allowed, the EVM stops, and the valid
-- jump targets after it are still those that are found here. They are not in the
-- table until the EIP is final, so they are reported as not known. Data such as
-- `f4` is refused, although it would do no harm.
module Reach.EvmCode
  ( EvmCode (..)
  , EvmRefused (..)
  , EvmReason (..)
  , readEvmCode
  , showOpcode
  )
where

import qualified Data.ByteString as BS
import Data.Word (Word8)
import Numeric (showHex)

data EvmReason
  = -- | Someone who calls the code directly could remove it
    ER_Removes
  | -- | It calls, creates or logs, and code for a read only computes
    ER_Acts
  | -- | It uses the storage of the code, and not that of the contract
    ER_Storage
  | -- | Whoever calls the program chooses what it gives
    ER_Gas
  | -- | Anyone can change what it gives, by sending ETH
    ER_Balance
  deriving (Eq, Show)

data EvmRefused = EvmRefused
  { er_offset :: Int
  , er_name :: String
  , er_reason :: EvmReason
  }
  deriving (Eq, Show)

data EvmCode = EvmCode
  { -- | In order. Those after the first unknown opcode may be data.
    ec_refused :: [EvmRefused]
  , -- | The offset and byte of each opcode that is not known, in order
    ec_unknown :: [(Int, Word8)]
  }
  deriving (Eq, Show)

data Opcode
  = Known
  | Push Int
  | Refused String EvmReason
  | Unknown

-- | The opcodes of the hardforks up to Osaka.
opcode :: Word8 -> Opcode
opcode b
  | b >= 0x60 && b <= 0x7f = Push $ fromIntegral b - 0x5f
  | b >= 0xa0 && b <= 0xa4 = Refused ("LOG" <> show (b - 0xa0)) ER_Acts
  | otherwise =
    case b of
      0x31 -> Refused "BALANCE" ER_Balance
      0x47 -> Refused "SELFBALANCE" ER_Balance
      0x54 -> Refused "SLOAD" ER_Storage
      0x55 -> Refused "SSTORE" ER_Storage
      0x5a -> Refused "GAS" ER_Gas
      0x5c -> Refused "TLOAD" ER_Storage
      0x5d -> Refused "TSTORE" ER_Storage
      0xf0 -> Refused "CREATE" ER_Acts
      0xf1 -> Refused "CALL" ER_Acts
      0xf2 -> Refused "CALLCODE" ER_Removes
      0xf4 -> Refused "DELEGATECALL" ER_Removes
      0xf5 -> Refused "CREATE2" ER_Acts
      0xfa -> Refused "STATICCALL" ER_Acts
      0xff -> Refused "SELFDESTRUCT" ER_Removes
      _
        | known -> Known
        | otherwise -> Unknown
  where
    known =
      or
        [ b <= 0x0b -- STOP to SIGNEXTEND
        , b >= 0x10 && b <= 0x1e -- LT to CLZ
        , b == 0x20 -- KECCAK256
        , b >= 0x30 && b <= 0x4a -- ADDRESS to BLOBBASEFEE, without those above
        , b >= 0x50 && b <= 0x5f -- POP to PUSH0, without those above
        , b >= 0x80 && b <= 0x9f -- DUP1 to SWAP16
        , b == 0xf3 -- RETURN
        , b == 0xfd -- REVERT
        , b == 0xfe -- INVALID
        ]

readEvmCode :: BS.ByteString -> EvmCode
readEvmCode code = go 0
  where
    go i
      | i >= BS.length code = EvmCode [] []
      | otherwise =
        case opcode b of
          Known -> go $ i + 1
          Push n -> go $ i + 1 + n
          Refused name why -> rest {ec_refused = EvmRefused i name why : ec_refused rest}
          Unknown -> rest {ec_unknown = (i, b) : ec_unknown rest}
      where
        b = BS.index code i
        rest = go $ i + 1

showOpcode :: Word8 -> String
showOpcode b = (if b < 0x10 then "0x0" else "0x") <> showHex b ""
