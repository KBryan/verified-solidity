-- | The other programs that the compiler runs: whether they are there, and
-- whether they are the versions that it is tested with.
module Reach.Tools
  ( Tool (..)
  , requireTool
  , runSolc
  , toolVersion
  )
where

import Control.Exception
import Control.Monad
import qualified Data.ByteString as BS
import Data.IORef
import Data.List (stripPrefix)
import Data.Maybe
import Reach.Diagnostics (recordEnvironment)
import Reach.Util
import Reach.Version (solcVersionStr, z3VersionStr)
import Reach.Warning
import System.Directory (findExecutable)
import System.Exit
import System.IO
import System.IO.Unsafe (unsafePerformIO)
import System.Process.ByteString (readProcessWithExitCode)

data Tool = T_Z3 | T_Solc
  deriving (Eq, Show)

toolName :: Tool -> String
toolName = \case
  T_Z3 -> "z3"
  T_Solc -> "solc"

toolPinned :: Tool -> String
toolPinned = \case
  T_Z3 -> z3VersionStr
  T_Solc -> solcVersionStr

toolUse :: Tool -> String
toolUse = \case
  T_Z3 -> "to verify programs"
  T_Solc -> "to compile Solidity"

toolSource :: Tool -> String
toolSource t = case t of
  T_Z3 -> "https://github.com/Z3Prover/z3/releases/tag/z3-" <> toolPinned t
  T_Solc -> "https://github.com/ethereum/solidity/releases/tag/v" <> toolPinned t

-- | The version in what the tool prints for `--version`
toolVersion :: Tool -> String -> Maybe String
toolVersion t out = listToMaybe $ mapMaybe (fmap number . stripPrefix pre) $ lines out
  where
    number = takeWhile (`elem` ('.' : ['0' .. '9']))
    pre = case t of
      T_Z3 -> "Z3 version "
      T_Solc -> "Version: "

checkedR :: IORef [Tool]
checkedR = unsafePerformIO $ newIORef []
{-# NOINLINE checkedR #-}

-- | Stop, with what to do about it, if the tool is missing, and warn if it is
-- another version. Looks only once.
requireTool :: Tool -> IO ()
requireTool t = do
  checked <- readIORef checkedR
  unless (t `elem` checked) $ do
    findExecutable (toolName t) >>= \case
      Nothing -> do
        let msg = "reachc: cannot find `" <> toolName t <> "`, which it needs " <> toolUse t <> ". Install version " <> toolPinned t <> " from " <> toolSource t <> " and put it on your PATH."
        recordEnvironment msg
        hPutStrLn stderr msg
        exitWith $ ExitFailure 1
      Just p -> do
        r <- try $ readProcessWithExitCode p ["--version"] BS.empty
        let found = case r of
              Right (ExitSuccess, out, _) -> toolVersion t $ bunpack out
              Right _ -> Nothing
              -- It cannot be run; the caller's own attempt will say why.
              Left (_ :: IOException) -> Nothing
        unless (found == Just (toolPinned t)) $
          emitWarning Nothing $ W_ToolVersion (toolName t) found $ toolPinned t
    modifyIORef checkedR (t :)

runSolc :: [String] -> BS.ByteString -> IO (ExitCode, BS.ByteString, BS.ByteString)
runSolc args stdin_ = do
  requireTool T_Solc
  readProcessWithExitCode "solc" args stdin_
