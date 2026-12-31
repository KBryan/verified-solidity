module Main (main) where

import Control.Exception
import Control.Monad
import Data.Aeson
import Data.ByteString.Lazy.Char8 (pack, unpack)
import Data.Either.Extra
import Data.List.Extra (isPrefixOf)
import Data.Maybe
import qualified Data.Set as S
import qualified Data.Text as T
import Data.Typeable (cast)
import Reach.AST.Base
import Reach.BuildInfo
import Reach.CommandLine
import Reach.Compiler
import Reach.Connector.ETH_SolCheck
import Reach.Diagnostics
import Reach.Report
import Reach.Reproduce
import Reach.Version
import Reach.VerumTest
import Safe
import System.Directory
import System.Environment
import System.Exit
import System.FilePath
import System.IO
import System.IO.Temp
import System.Process

shouldReport :: CompilerToolArgs -> CompilerToolEnv -> Bool
shouldReport CompilerToolArgs {..} CompilerToolEnv {..} =
  not cta_disableReporting
    && all emptyish [cte_CI, cte_GITHUB_ACTIONS, cte_TF_BUILD]
  where
    emptyish Nothing = True
    emptyish (Just x) = x == ""

apMA :: Monad m => m (a -> m b) -> a -> m b
apMA f = join . ap f . pure

main :: IO ()
main = do
  env@CompilerToolEnv {..} <- getCompilerEnv
  -- A release knows its commit; other builds take what `reach` tells them.
  let mhash = maybe cte_REACHC_HASH Just buildCommit
  let hashStr = case mhash of
        Just hash -> " (" <> hash <> ")"
        Nothing -> ""
  let versionCliDisp = ("verumc " <> versionStr <> hashStr <> " - Verum compiler")
  rawArgs <- getArgs
  when ("--version" `elem` rawArgs) $ do
    putStrLn versionCliDisp
    exitSuccess
  when ("--numeric-version" `elem` rawArgs) $ do
    putStrLn versionStr
    exitSuccess
  when ("--hash" `elem` rawArgs) $ do
    maybe exitFailure putStrLn mhash
    exitSuccess
  when ("--report" `elem` rawArgs) $ do
    rid <- lookupEnv "REACHC_ID"
    (startReport rid "compile" `apMA`) =<< case atMay rawArgs 2 of
      Nothing -> do
        putStrLn "Missing reportable compilation result."
        exitWith $ ExitFailure 1
      Just e' ->
        (pure . eitherDecode' $ pack e') >>= \case
          Right (e'' :: Either CompileErrorException ()) ->
            pure $ mapLeft SomeException e''
          Left x -> do
            print x
            exitWith $ ExitFailure 1
    exitSuccess
  -- These take other options, and exit with other codes, than a compile.
  let isCommand c a = a == c || (c <> "=") `isPrefixOf` a
  when (any (isCommand "--reproduce") $ takeWhile (/= "--") rawArgs) $
    reproduceMain versionCliDisp
  when (any (isCommand "--test") $ takeWhile (/= "--") rawArgs) $
    verumTestMain versionCliDisp
  args@CompilerToolArgs {..} <- getCompilerArgs versionCliDisp
  let CompilerOpts {..} = cta_co
  let ccSource = co_source
  let ccInstallPkgs = co_installPkgs
  let ccVerifyFirstFailQuit = co_verifyFirstFailQuit
  let ccVerifyTimeout = co_verifyTimeout
  let ccStopAfterEval = co_stopAfterEval
  let ccSolOnly = co_solOnly
  let ccVerifyReport = co_verifyReport
  ccCompanionCheck <-
    case co_companionCheck of
      Nothing -> return $ if co_solOnly then CCL_Require else CCL_Warn
      Just s ->
        case parseCompanionCheckLevel s of
          Just l -> return l
          Nothing -> do
            hPutStrLn stderr $ "verumc: invalid --companion-check level " <> show s <> "; expected require, warn, or off"
            exitWith $ ExitFailure 1
  let ccCompanionNoSolver = co_companionNoSolver
  let ccAllowOversized = co_allowOversized
  let ccAlgoStrict = co_algoStrict
  let ccVerumOnly = co_verumOnly
  let ccShouldVerify = not cte_REACH_ACCURSED_UNUTTERABLE_DISABLE_VERIFICATION_AND_LOSE_ALL_YOUR_MONEY_AND_YOUR_USERS_MONEY
  ccDotReachDir <- makeAbsolute $ fromMaybe (takeDirectory co_source </> ".reach") co_mdirDotReach
  -- REACH_SMT_CACHE lets programs and checkouts share one solver cache.
  -- --no-smt-cache overrides it: a cached `unsat` is trusted, so whoever can
  -- write to the directory can make a false claim pass.
  ccSmtCacheDir <-
    case co_noSmtCache of
      True -> return Nothing
      False -> Just <$> makeAbsolute (fromMaybe (ccDotReachDir </> "smt-cache") cte_REACH_SMT_CACHE)
  let outd = fromMaybe (takeDirectory co_source </> "build") co_moutputDir
  createDirectoryIfMissing True outd
  let ccTops = if null co_topl then Nothing else Just (S.fromList co_topl)
  -- A document left by an earlier run must not survive a crash of this one.
  forM_ co_diagnostics $ \f -> do
    stale <- doesFileExist f
    when stale $ removeFile f
  (e :: Either SomeException ()) <-
    try $
      case co_printKeywordInfo of
        True -> printKeywordInfo
        False ->
          withSystemTempDirectory "verumc" $ \tmp -> do
            let ccOutput opt f = (wr, p)
                  where
                    wr = opt || co_intermediateFiles || cte_REACH_DEBUG
                    p = (if wr then outd else tmp) </> T.unpack f
            compile $ CompilerConfig {..}
  forM_ co_diagnostics $ \f ->
    writeDiagnostics f co_source $ case e of
      Left x | fromException x /= Just ExitSuccess -> Just x
      _ -> Nothing
  case shouldReport args env of
    False -> pure ()
    True -> case e of
      Right _ -> report $ Right ()
      Left (SomeException i) -> case (cast i :: Maybe CompileErrorException) of
        Just i' -> report $ Left i'
        Nothing -> startReport cte_REACHC_ID "compile" `apMA` e
  case e of
    Left exn -> throwIO exn
    Right _ -> return ()
  where
    report :: Either CompileErrorException () -> IO ()
    report a = do
      x <- getExecutablePath
      -- Not through a shell, because the path can have a space.
      void . createProcess $ proc x ["--error-format-json", "--report", unpack $ encode a]
