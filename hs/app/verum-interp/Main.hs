{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE NoOverloadedStrings #-}

-- | The reference interpreter of Verum, for scripts/check-verum-differential.sh.
-- It writes a header and then traces, one JSON object on each line. `syntax`
-- runs nothing: it writes each function as the parser of the compiler read it.
--
-- Exit codes: 0; 1, this command was not used as it says; 2, a program or a
-- trace that makes no sense; 3, something that the interpreter does not
-- support; 4, a claim that the verifier proves is false; 5, a function or a
-- step that was never accepted, so that nothing is known of it.
module Main (main) where

import Control.Monad
import qualified Data.Aeson as A
import qualified Data.Aeson.Types as A
import qualified Data.ByteString.Lazy.Char8 as BL
import System.Environment
import System.Exit
import System.IO
import Text.Read (readMaybe)
import VerumCalls
import VerumInterp
import VerumSyntax

main :: IO ()
main =
  getArgs >>= \case
    ["generate", seed, count, len, fp]
      | Just s <- readMaybe seed
        , Just n <- readMaybe count
        , Just l <- readMaybe len
        , n > 0
        , l > 0 -> do
        pr <- program fp
        let ts = traces largest s n l pr
        write pr ts
        let cs = coverage pr ts
        forM_ cs $ \(f, (yes, no)) ->
          hPutStrLn stderr $ "  " <> f <> ": " <> show yes <> " accepted, " <> show no <> " refused"
        let never = [f | (f, (0, _)) <- cs]
        unless (null never) $ quit 5 (fp <> ": never accepted: " <> unwords never)
    ["run", fp] -> do
      pr <- program fp
      ls <- filter (not . BL.null) . BL.lines <$> BL.getContents
      cs <- forM ls $ \l -> either (quit 2) return (A.eitherDecode l >>= A.parseEither decode)
      when (null cs) $ quit 2 "no traces"
      write pr (map (rerun pr) cs)
    ["syntax", fp] ->
      (syntax fp <$> readFile fp) >>= \case
        Left e -> quit 2 (fp <> ": " <> e)
        Right fs -> do
          BL.putStrLn $ A.encode $ syntaxHeader fp
          forM_ fs $ BL.putStrLn . A.encode
    _ -> quit 1 "usage: verum-interp generate SEED TRACES CALLS FILE.verum\n       verum-interp run FILE.verum < TRACES\n       verum-interp syntax FILE.verum"
  where
    -- Ethereum's
    largest = 2 ^ (256 :: Integer) - 1
    program fp = do
      r <- load largest fp <$> readFile fp
      BL.putStrLn $ A.encode $ header fp r
      either (\e -> quit (code e) (fp <> ": " <> showStop e)) return r
    write pr ts = do
      forM_ ts $ BL.putStrLn . A.encode . encode pr
      forM_ (take 1 [(t, e) | t <- ts, (_, Stopped e) <- t_steps t]) $ \(t, e) ->
        quit (code e) $
          unlines $
            ("sequence " <> show (t_number t) <> ": " <> showStop e) : ["  " <> callText c | (c, _) <- t_steps t]
    code = \case
      FalseClaim _ _ -> 4
      Unsupported _ _ -> 3
      _ -> 2
    quit n m = do
      hFlush stdout
      hPutStrLn stderr m
      exitWith (ExitFailure n)
