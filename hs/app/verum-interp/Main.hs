{-# LANGUAGE NoOverloadedStrings #-}

-- | Writes random calls of a Verum program, and what must happen, as lines of
-- JSON. Used by scripts/check-verum-interpreter.sh.
module Main (main) where

import Control.Monad
import qualified Data.ByteString.Lazy.Char8 as BL
import System.Environment
import System.Exit
import System.IO
import Text.Read (readMaybe)
import VerumCalls
import VerumInterp

main :: IO ()
main =
  getArgs >>= \as -> case as of
    [seed, count, len, fp]
      | Just s <- readMaybe seed
        , Just n <- readMaybe count
        , Just l <- readMaybe len
        , n > 0
        , l > 0 ->
        run s n l fp
    _ -> die "usage: verum-interp SEED SEQUENCES CALLS FILE.verum"
  where
    -- Ethereum's
    largest = 2 ^ (256 :: Integer) - 1
    run s n l fp = do
      src <- readFile fp
      pr <- either (die . (fp <>) . (": " <>) . showStop) return (load largest fp src)
      ss <- either (die . (fp <>) . (": " <>)) return (sequences largest s n l pr)
      -- Written only when everything could be run: no output is not agreement.
      forM_ ss $ BL.putStrLn . encode pr
      let cs = coverage pr ss
      forM_ cs $ \(f, (yes, no)) ->
        hPutStrLn stderr $ "  " <> f <> ": " <> show yes <> " accepted, " <> show no <> " refused"
      let never = [f | (f, (0, _)) <- cs]
      unless (null never) $ die (fp <> ": never accepted: " <> unwords never)
