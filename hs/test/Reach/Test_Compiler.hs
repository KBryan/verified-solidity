module Reach.Test_Compiler
  ( test_examples
  , test_yes
  , test_no
  , test_printKeywordInfo
  )
where

import Data.Aeson (Value (..), decodeFileStrict)
import qualified Data.Aeson.KeyMap as KM
import qualified Data.ByteString as BS
import qualified Data.ByteString.Lazy as BSL
import Data.List (intercalate, intersperse, isInfixOf, isPrefixOf, isSuffixOf, sort)
import qualified Data.Set as S
import qualified Data.Text.Encoding as TE
import Reach.Test_VerifySchema
import Reach.Util
import System.Directory
import System.Exit
import System.FilePath
import System.Process
import Test.Tasty
import Test.Tasty.Golden

type Output = BS.ByteString

type CompileOutput = Either Output Output

type Expect = CompileOutput -> IO Output

-- | Replace all instances of findThis in inThis with replaceWithThis
replaceBs :: Output -> Output -> Output -> Output
replaceBs findThis replaceWithThis = go
  where
    go inThis = case BS.breakSubstring findThis inThis of
      (bs0, bs1) -> case BS.stripPrefix findThis bs1 of
        Just bs1' -> bs0 <> replaceWithThis <> go bs1'
        Nothing -> inThis

stripCallStack :: Output -> Output
stripCallStack x =
  fst $ BS.breakSubstring "CallStack (from HasCallStack):" x

filterOutLines :: Output -> Output -> Output
filterOutLines prefix bs0 = bs'
  where
    bs1s = BS.split 10 bs0
    p = not . BS.isPrefixOf prefix
    bs2s = intersperse (BS.singleton 10) $ filter p bs1s
    bs' = BS.concat $ bs2s

-- Fixtures named sol_only* / sol_companion* are compiled in `--sol` mode and
-- their goldens additionally record which product artifacts the compile left
-- in build/. sol_companion* fixtures reference a fixture-adjacent companion
-- .sol file; the *skip* variants force the solver-unavailable path (with the
-- level lowered to warn) so their goldens don't depend on the host's libz3.
-- sol_only_oversized* fixtures are allowed to be too large to deploy.
solOnlyArgs :: FilePath -> [String]
solOnlyArgs afp
  | "sol_only_oversized" `isPrefixOf` b = ["--sol", "--allow-oversized"]
  | "sol_only" `isPrefixOf` b = ["--sol"]
  | "sol_companion" `isPrefixOf` b =
    ["--sol"]
      <> case "skip" `isInfixOf` b of
        True -> ["--companion-check", "warn", "--companion-check-no-solver"]
        False -> []
  | otherwise = []
  where
    b = takeBaseName afp

-- Fixtures named algo_strict* must fail if they cannot work on Algorand.
algoStrictArgs :: FilePath -> [String]
algoStrictArgs afp =
  ["--algo-strict" | "algo_strict" `isPrefixOf` takeBaseName afp]

-- Fixtures named verum_only* may consist of .verum files only. So may the one
-- that is named for the error.
verumOnlyArgs :: FilePath -> [String]
verumOnlyArgs afp =
  ["--verum-only" | any (`isPrefixOf` takeBaseName afp) ["verum_only", "Err_Parse_NotVerum"]]

solOnlyArtifacts :: FilePath -> FilePath -> IO Output
solOnlyArtifacts dir afp =
  case solOnlyArgs afp of
    [] -> return ""
    _ -> do
      let bd = dir </> "build"
      e <- doesDirectoryExist bd
      fs <- case e of
        True -> listDirectory bd
        False -> return []
      let base = takeBaseName afp <> "."
      let fs' = sort $ filter (base `isPrefixOf`) fs
      let reports = filter (".verify.json" `isSuffixOf`) fs'
      mapM_ (checkReportFile . (bd </>)) reports
      assumptions <- mconcat <$> mapM (reportAssumptions . (bd </>)) reports
      return $ bpack ("Artifacts: " <> intercalate " " fs' <> "\n") <> assumptions

-- | One line per vr_assumptions entry of a verify.json, so goldens lock what
-- the report says the verifier assumed.
reportAssumptions :: FilePath -> IO Output
reportAssumptions fp =
  decodeFileStrict fp >>= \case
    Just (Object o)
      | Just (Array as) <- KM.lookup "vr_assumptions" o ->
        return $ mconcat $ map line $ foldr (:) [] as
    _ -> return ""
  where
    field k = \case
      Object a | Just (String s) <- KM.lookup k a -> s
      _ -> "?"
    line a =
      TE.encodeUtf8 $
        "Assumption: " <> field "ba_kind" a <> " " <> field "ba_callee" a
          <> " at "
          <> field "ba_at" a
          <> ": "
          <> field "ba_assumed" a
          <> "\n"

testCompileOut :: FilePath -> FilePath -> IO CompileOutput
testCompileOut cwd afp = do
  cfp <- canonicalizePath $ cwd </> afp
  let dir = takeDirectory cfp
  (ec, outs, errs) <-
    withCurrentDirectory dir $ do
      rfp <- makeRelativeToCurrentDirectory cfp
      readProcessWithExitCode "verumc" (["--disable-reporting"] <> solOnlyArgs afp <> algoStrictArgs afp <> verumOnlyArgs afp <> [rfp]) ""
  arts <- solOnlyArtifacts dir afp
  let out = bpack outs
  let err = bpack errs
  let fmt0 = out <> err <> arts
  let fmt1 = stripCallStack fmt0
  let fmt2 = replaceBs (bpack dir) "." fmt1
  let fmt3 = filterOutLines "*Premium*" fmt2
  let fmt = fmt3
  case ec of
    ExitSuccess -> return $ Right fmt
    ExitFailure _ -> return $ Left fmt

goldenTests :: FilePath -> (FilePath -> Expect) -> IO TestTree
goldenTests subdir expect =
  withCurrentDirectory subdir $ do
    -- .rmo and .verum programs are lowered to .rsh by the parser, so they share the goldens.
    fs <- findByExtension [".rsh", ".rmo", ".verum"] "."
    -- Tests are not programs: scripts/check-verum-tests.py runs them.
    let fs' = filter (\f -> not $ ".reach" `isInfixOf` f || ".test.verum" `isSuffixOf` f) fs
    cwd <- getCurrentDirectory
    let cmd r n = ["diff", "-u", r, n]
    let mkTest fp = do
          let gfp = replaceExtension fp ".txt"
          let f = BSL.fromStrict <$> (expect fp =<< testCompileOut cwd fp)
          return $ goldenVsStringDiff (subdir </> fp) cmd (cwd </> gfp) f
    testGroup subdir <$> mapM mkTest fs'

o2s :: Output -> String
o2s = bunpack

testFail :: Expect
testFail = \case
  Left s -> return s
  Right s -> fail $ o2s $ "Expected failure, but did not fail.\n" <> s

testSucc :: Expect
testSucc = \case
  Left s -> fail $ o2s $ "Expected success, but failed.\n" <> s
  Right s -> return s

test_yes :: IO TestTree
test_yes = goldenTests "t/y" (const testSucc)

test_no :: IO TestTree
test_no = goldenTests "t/n" (const testFail)

test_examples :: IO TestTree
test_examples = goldenTests "../examples" f
  where
    fails =
      S.fromList $
        [ "./pkg/index.rsh"
        , "./pkg/local.rsh"
        , "./pkg/index-master.rsh"
        , "./rps-4-attack/index-bad.rsh"
        , "./rps-4-attack/index-fails.rsh"
        , "./overview/index-error.rsh"
        , "./rsvp-5-cede/index-fail.rsh"
        ]
    -- The Verum playground keeps its broken variants beside each example.
    rejected fp = "rejected-" `isPrefixOf` takeBaseName fp
    f fp =
      case S.member fp fails || rejected fp of
        True -> testFail
        False -> testSucc

test_printKeywordInfo :: IO TestTree
test_printKeywordInfo = do
  cwd <- getCurrentDirectory
  return $
    goldenVsStringDiff
      "print-keyword-info"
      (\ref new -> ["diff", "-u", ref, new])
      (cwd </> "../vsce/data/print-keyword-info.json")
      $ (readProcess "verumc" ["--print-keyword-info"] "") >>= (return . lbpack)
