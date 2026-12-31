-- | Run tests that are written in Verum: @verumc --test FILE.test.verum@.
--
-- Each program that the tests import is verified and compiled by a new process
-- of this same compiler. Its bytecode has to have the digest that is in its
-- report. "Reach.VerumTest.Translate" writes the tests as Solidity, and @forge@
-- runs them.
--
-- A failed test and a test that did not run are kept apart: only the first says
-- something about the contract. Whatever goes wrong here is 'NotRun', and a
-- test that @forge@ says nothing of did not run.
module Reach.VerumTest
  ( verumTestMain
  )
where

import Control.Concurrent
import Control.Exception
import Control.Monad
import Data.Aeson
import qualified Data.Aeson.KeyMap as KM
import Data.Aeson.Types (Parser, parseEither)
import Data.ByteArray.Encoding (Base (..), convertFromBase)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Lazy as BL
import Data.Foldable (toList)
import Data.List (intercalate, isInfixOf, isPrefixOf, sort)
import Data.List.Extra (chunksOf, splitOn)
import qualified Data.Map.Strict as M
import Data.Maybe
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import qualified Data.Text.Encoding.Error as TE
import Options.Applicative (eitherReader, execParser, failureCode, fullDesc, header, help, helper, info, long, metavar, option, progDesc, showDefault, strOption, value, (<**>))
import Reach.Inputs (sha256Hex)
import Reach.Reproduce (clean, runGroup)
import Reach.Verum.Syntax (Pos (..), VerumError (..))
import Reach.VerumTest.Translate
import System.Directory
import System.Environment
import System.Exit
import System.FilePath
import System.IO
import System.IO.Temp
import System.Posix.Signals
import System.Process
import Text.Read (readMaybe)

data TestArgs = TestArgs
  { ta_file :: FilePath
  , ta_seed :: Integer
  , ta_runs :: Integer
  }

getTestArgs :: String -> IO TestArgs
getTestArgs versionCliDisp =
  execParser $
    info
      (parser <**> helper)
      (fullDesc
         <> progDesc "Run tests that are written in Verum, with Foundry, on the contracts that `verumc --sol` emits. Exits with 0 if they pass, 1 if one fails, and 2 if they did not all run. Tests are not a proof"
         <> header versionCliDisp
         <> failureCode 2)
  where
    parser =
      TestArgs
        <$> strOption (long "test" <> metavar "FILE.test.verum" <> help "The tests. They import the programs that they test")
        <*> option (within 0 (2 ^ (64 :: Int) - 1)) (long "seed" <> metavar "N" <> value 1 <> showDefault <> help "Which random values the parameters of tests have")
        <*> option (within 1 1000000) (long "runs" <> metavar "N" <> value 256 <> showDefault <> help "How many random values each test with parameters has")
    within a b = eitherReader $ \s -> case readMaybe s of
      Just n | a <= n && n <= b -> Right n
      _ -> Left $ "this must be a number from " <> show a <> " to " <> show b <> ": " <> s

-- | Why tests did not run
newtype NotRun = NotRun [String]
  deriving (Show)

instance Exception NotRun

notRun :: [String] -> IO a
notRun = throwIO . NotRun

data Failure = Failure
  { fa_line :: Int
  , fa_message :: [String]
  }

-- Reading -----------------------------------------------------------------------

readText :: FilePath -> IO String
readText f =
  try (BS.readFile f) >>= \case
    Left (e :: IOException) -> notRun [clean $ show e]
    Right b -> either (const $ notRun [clean f <> " is not text in UTF-8"]) (return . T.unpack) $ TE.decodeUtf8' b

readJson :: FromJSON a => FilePath -> IO a
readJson f =
  try (eitherDecodeFileStrict f) >>= \case
    Left (e :: IOException) -> notRun [clean $ show e]
    Right (Left e) -> notRun [clean $ takeFileName f <> " is not as expected: " <> e]
    Right (Right v) -> return v

-- | Like the compiler, with the line
inFile :: FilePath -> String -> Either VerumError a -> IO a
inFile f src = \case
  Right a -> return a
  Left VerumError {..} ->
    notRun $
      (f <> ":" <> show ve_line <> maybe "" ((":" <>) . show) ve_col <> ": " <> ve_msg) :
        ["  " <> show ve_line <> "| " <> clean l | l <- take 1 $ drop (ve_line - 1) $ lines src]

abiP :: Value -> Parser Abi
abiP = withArray "ABI" $ \es -> do
  xs <- forM (toList es) $
    withObject "entry" $ \o -> do
      t <- o .: "type"
      case t :: String of
        "constructor" -> (\is -> Abi is []) <$> types o "inputs"
        "function" -> (\n is os -> Abi [] [(n, is, os)]) <$> o .: "name" <*> types o "inputs" <*> types o "outputs"
        _ -> return $ Abi [] []
  return $ Abi (concatMap abi_constructor xs) (concatMap abi_functions xs)
  where
    types o k = mapM type_ =<< o .: k
    type_ = withObject "type" $ \o -> AbiType <$> o .: "type" <*> (maybe (return []) (mapM type_) =<< o .:? "components")

reasonsP :: Value -> Parser [Reason]
reasonsP = withObject "errors" $ \o -> do
  e <- o .: "error"
  unless (e == ("ReachError(uint256)" :: String)) $ fail "it is about another error"
  mapM one =<< o .: "errors"
  where
    one = withObject "error" $ \o -> do
      s <- o .:? "source"
      re_source <- forM s $ \x -> (,,) <$> x .: "file" <*> x .: "line" <*> x .: "excerpt"
      Reason <$> o .: "number" <*> o .:? "message" <*> return re_source

-- Contracts -----------------------------------------------------------------------

-- | Something that is run, and what it said
runLogged :: FilePath -> CreateProcess -> IO (ExitCode, String)
runLogged logf p = do
  ec <- withFile "/dev/null" ReadMode $ \nothing -> withFile logf WriteMode $ \logh ->
    runGroup $ p {std_in = UseHandle nothing, std_out = UseHandle logh, std_err = UseHandle logh}
  (,) ec . T.unpack . TE.decodeUtf8With TE.lenientDecode <$> BS.readFile logf

-- | Verify a program and compile it to this folder.
compileProgram :: FilePath -> FilePath -> IO ()
compileProgram src out = do
  createDirectoryIfMissing True $ out </> "tmp"
  self <- getExecutablePath
  env0 <- getEnvironment
  let ours = [("TMPDIR", out </> "tmp")]
  let drops = ["REACH_DEBUG", "REACH_ACCURSED_UNUTTERABLE_DISABLE_VERIFICATION_AND_LOSE_ALL_YOUR_MONEY_AND_YOUR_USERS_MONEY"]
  (ec, said) <-
    runLogged (out </> "log") $
      (proc self ["--disable-reporting", "--sol", "--dir-dot-reach", out </> ".reach", "-o", out, "--", takeFileName src])
        { cwd = Just $ takeDirectory src
        , env = Just $ ours <> filter ((`notElem` (map fst ours <> drops)) . fst) env0
        }
  unless (ec == ExitSuccess) $
    notRun $ (clean src <> " does not compile, or is not verified:") : map (("  " <>) . clean) (lines said)

data Report = Report
  { rp_app :: Value
  , rp_settings :: Object
  , rp_creationCode :: String
  , rp_theorems :: Int
  }

reportP :: Value -> Parser Report
reportP = withObject "report" $ \o -> do
  ok <- o .: "vr_verified"
  unless ok $ fail "the program is not verified"
  by <- o .: "vr_deployedBy"
  unless (by == Null) $ fail "tests cannot deploy a contract that another one deploys"
  s <- o .: "vr_solc"
  c <- (.: "creationCode") =<< o .: "vr_outputs"
  Report <$> o .: "vr_app" <*> s .: "settings" <*> c .: "sha256" <*> o .: "vr_succeeded"

-- | The creation code of a contract, which is the one that its report is about,
-- as an artifact that Foundry can read
emitted :: FilePath -> Report -> FilePath -> IO Value
emitted solc (Report {..}) sol = do
  source <- readText sol
  let output = object ["*" .= object ["*" .= ["abi" :: String, "evm.bytecode.object"]]]
  let request =
        object
          [ "language" .= ("Solidity" :: String)
          , "sources" .= object ["emitted.sol" .= object ["content" .= source]]
          , "settings" .= KM.insert "outputSelection" output rp_settings
          ]
  let ask = sol <> ".request.json"
  let answer = sol <> ".answer.json"
  BL.writeFile ask $ encode request
  ec <- withFile ask ReadMode $ \i -> withFile answer WriteMode $ \o -> withFile "/dev/null" WriteMode $ \e ->
    runGroup $ (proc solc ["--standard-json"]) {std_in = UseHandle i, std_out = UseHandle o, std_err = UseHandle e}
  unless (ec == ExitSuccess) $ notRun ["solc failed on " <> takeFileName sol]
  v <- readJson answer
  let get =
        withObject "answer" $ \o -> do
          c <- (.: "ReachContract") =<< (.: "emitted.sol") =<< o .: "contracts"
          code <- (.: "object") =<< (.: "bytecode") =<< c .: "evm"
          abi <- c .: "abi"
          return (abi :: Value, code :: T.Text)
  (abi, code) <- either (\e -> notRun ["solc gave no contract for " <> takeFileName sol <> ": " <> clean e]) return $ parseEither get v
  case convertFromBase Base16 (TE.encodeUtf8 code) of
    Right b | sha256Hex b == rp_creationCode -> return ()
    _ -> notRun ["solc gives other bytecode for " <> takeFileName sol <> " than the report is about. Is it the solc that verumc used?"]
  return $ object ["abi" .= abi, "bytecode" .= object ["object" .= ("0x" <> code)]]

-- Running -----------------------------------------------------------------------

data Ran = Ran
  { ra_ok :: Bool
  , ra_reason :: Maybe String
  , -- | How many random values it passed with, if it takes any
    ra_runs :: Maybe Integer
  , -- | The data of the call that failed
    ra_call :: Maybe String
  }

-- | The results, by the name of the function
resultsP :: Value -> Parser (M.Map String Ran)
resultsP v = do
  suites <- parseJSON v
  case M.toList (suites :: M.Map String Value) of
    [(_, s)] -> withObject "suite" (\o -> mapM one =<< o .: "test_results") s
    ss -> fail $ "there are " <> show (length ss) <> " suites, and not one"
  where
    one = withObject "result" $ \o -> do
      s <- o .: "status"
      r <- o .:? "reason"
      k <- o .: "kind"
      ra_runs <- mapM (.: "runs") =<< k .:? "Fuzz"
      c <- o .:? "counterexample"
      ra_call <- join <$> mapM (\x -> mapM (.: "calldata") =<< x .:? "Single") c
      case s :: String of
        "Success" -> return $ Ran {ra_ok = True, ra_reason = r, ..}
        "Failure" -> return $ Ran {ra_ok = False, ra_reason = r, ..}
        _ -> fail $ "a test has the status " <> show s

forgeToml :: TestArgs -> FilePath -> String
forgeToml (TestArgs {..}) solc =
  unlines
    [ "[profile.default]"
    , "src = \"src\""
    , "test = \"test\""
    , "out = \"out\""
    , "libs = []"
    , "solc = " <> show solc
    , "offline = true"
    , "evm_version = \"paris\""
    , "via_ir = true"
    , "optimizer = true"
    , "ffi = false"
    , "fs_permissions = [{ access = \"read\", path = \"./\" }]"
    , "[fuzz]"
    , "runs = " <> show ta_runs
    , "seed = " <> show (show ta_seed)
    ]

-- | A test as Foundry names it
signature :: Test -> String
signature (Test {..}) = te_function <> "(" <> intercalate "," (map solidityType $ concatMap (flat . snd) te_params) <> ")"

runForge :: TestArgs -> FilePath -> FilePath -> FilePath -> Translated -> IO (M.Map String Ran)
runForge args forge solc dir (Translated {..}) = do
  forM_ ["src", "test"] $ createDirectoryIfMissing True . (dir </>)
  writeFile (dir </> "foundry.toml") $ forgeToml args solc
  writeFile (dir </> "test" </> "Verum.t.sol") tr_solidity
  env0 <- getEnvironment
  let quiet (k, _) = not $ any (`isPrefixOf` k) ["FOUNDRY_", "DAPP_", "FORGE_", "ETH_"]
  let out = dir </> "results.json"
  let err = dir </> "log"
  ec <- withFile "/dev/null" ReadMode $ \nothing -> withFile out WriteMode $ \o -> withFile err WriteMode $ \e ->
    runGroup $
      (proc forge ["test", "--json", "--root", dir])
        { cwd = Just dir
        , env = Just $ filter quiet env0
        , std_in = UseHandle nothing
        , std_out = UseHandle o
        , std_err = UseHandle e
        }
  said <- BS.readFile out
  complaints <- T.unpack . TE.decodeUtf8With TE.lenientDecode . (said <>) <$> BS.readFile err
  let failed why = notRun $ ("forge " <> why) : map (("  " <>) . clean) (take 40 $ lines complaints)
  rs <- either (const $ failed "gave no results") return $ parseEither resultsP =<< eitherDecodeStrict said
  let want = sort $ map signature tr_tests
  unless (M.keys rs == want) $
    failed $ "ran " <> show (M.size rs) <> " tests, and not the " <> show (length want) <> " that there are"
  forM_ tr_tests $ \t -> do
    let Ran {..} = rs M.! signature t
    let wanted = if null (te_params t) then Nothing else Just (ta_runs args)
    when (ra_ok && ra_runs /= wanted) $
      failed $ "did not run " <> te_name t <> " with each of its random values"
  let code = if all ra_ok rs then ExitSuccess else ExitFailure 1
  unless (ec == code) $ failed $ "exited with " <> show ec <> ", which does not fit its results"
  return rs

-- What a failure means ------------------------------------------------------------

explain :: Translated -> (Int -> [Reason]) -> Test -> Maybe String -> Failure
explain (Translated {..}) reasons (Test {..}) mr = case splitOn "|" $ fromMaybe "" mr of
  ["VT", n, what, '0' : 'x' : dat]
    | Just i <- readMaybe n
      , Just (Site {..}) <- listToMaybe (drop i tr_sites) ->
      Failure si_line $ case (si_what, what) of
        (WExpect l t, _) -> clean l : values t dat
        (WArithmetic o, _) -> ["`" <> o <> "` in the test itself is less than 0, more than UInt.max, or divides by 0"]
        (WAccept a f, "s") -> ["`" <> f <> "` gave no answer that can be read, from " <> contract a]
        (WAccept a f, _) -> ["`" <> f <> "` was refused: " <> why a dat]
        (WRefuse _ r f, "a") -> ["`" <> f <> "` was accepted", "it must be refused: " <> clean r]
        (WRefuse a r f, _) -> ["`" <> f <> "` was refused for another reason: " <> why a dat, "the test expects:  " <> clean r]
  ["VT", "money"] -> Failure te_line ["an account cannot have more than UInt.max"]
  [m]
    | "vm.assume" `isInfixOf` m ->
      Failure te_line ["too few random values fit the refinements of its parameters, so nothing is known"]
  _ -> Failure te_line ["it failed in a way that this does not know: " <> clean (fromMaybe "no reason" mr)]
  where
    contract a = let (p, n) = tr_apps !! a in p <> "." <> n
    why a dat
      | "100960cb" `isPrefixOf` dat
        , length dat == 72
        , n <- hexNumber (drop 8 dat)
        , r : _ <- [r | r <- reasons a, re_number r == n] =
        let place = maybe "" (\(f, l, _) -> " (" <> clean f <> ":" <> show l <> ")") $ re_source r
            text = fromMaybe (maybe "no message" (\(_, _, t) -> t) $ re_source r) $ re_message r
         in clean text <> place
      | null dat = "no reason was given"
      | otherwise = "the data 0x" <> dat
    values t dat = case (t, splitAt 64 dat) of
      (Just ty, (a, b)) | length a == 64 && length b == 64 -> ["left:  " <> word ty a, "right: " <> word ty b]
      _ -> []
    word = showWord tr_accounts

showWord :: [(String, String)] -> Ty -> String -> String
showWord accounts ty w = case ty of
  TyUInt -> show $ hexNumber w
  TyBool -> if hexNumber w == 0 then "false" else "true"
  TyAddress -> let a = "0x" <> drop 24 w in maybe a (\n -> "account " <> show n) $ lookup a accounts
  TyBytes n -> "0x" <> take (2 * n) w
  _ -> "0x" <> w

hexNumber :: String -> Integer
hexNumber = foldl (\n c -> n * 16 + maybe 0 toInteger (lookup c $ zip "0123456789abcdef" [0 :: Int ..])) 0

-- | The random values with which a test failed, by the names of its parameters
given :: [(String, String)] -> Test -> Maybe String -> [String]
given accounts (Test {..}) = \case
  Just ('0' : 'x' : dat) | length dat == 8 + 64 * length (concatMap (flat . snd) te_params) -> go te_params (chunksOf 64 $ drop 8 dat)
  _ -> []
  where
    go [] _ = []
    go ((x, t) : ps) ws =
      let (here, rest) = splitAt (length (flat t)) ws
          shown = zipWith (showWord accounts) (flat t) here
       in ("with " <> x <> " = " <> (if length shown == 1 then concat shown else "(" <> intercalate ", " shown <> ")")) : go ps rest

-- The command ----------------------------------------------------------------------

tool :: String -> String -> IO FilePath
tool t hint = findExecutable t >>= maybe (notRun [t <> " is not on the PATH." <> hint]) makeAbsolute

runTests :: TestArgs -> IO Bool
runTests args@(TestArgs {ta_file = file, ..}) = do
  unless (".test.verum" `isExtensionOf` file) $ notRun [clean file <> ": the name of a test file ends with .test.verum"]
  src <- readText file
  m <- inFile file src $ parseFile file src
  is <- inFile file src $ imports m
  let place = takeDirectory file
  parsed <- forM is $ \(p, n, f) -> do
    let path = normalise $ place </> f
    there <- doesFileExist path
    unless there $ inFile file src $ Left $ VerumError (p_line p) (Just $ p_col p) $ "there is no file " <> path
    text <- readText path
    pm <- inFile path text $ parseFile path text
    when (null $ protocols pm) $ inFile file src $ Left $ VerumError (p_line p) (Just $ p_col p) $ path <> " has no protocol to test"
    return (n, path, pm)
  solc <- tool "solc" ""
  forge <- tool "forge" " To install Foundry, see https://getfoundry.sh"
  withSystemTempDirectory "reach-test" $ \tmp0 -> do
    tmp <- canonicalizePath tmp0
    programs <- forM (zip [0 :: Int ..] parsed) $ \(i, (n, path, pm)) -> do
      let out = tmp </> ("program" <> show i)
      full <- makeAbsolute path
      hPutStrLn stderr $ "Verifying " <> clean path
      compileProgram full out
      apps <- forM (protocols pm) $ \a -> do
        let base = out </> (takeBaseName path <> "." <> a)
        let parseAs :: String -> (Value -> Parser x) -> IO x
            parseAs ext f = do
              let g = base <> ext
              readJson g >>= either (\e -> notRun [takeFileName g <> ": " <> clean e]) return . parseEither f
        rp <- parseAs ".verify.json" reportP
        app_abi <- parseAs ".abi.json" abiP
        app_reasons <- parseAs ".errors.json" reasonsP
        code <- emitted solc rp $ base <> ".sol"
        app_steps <- stepsOf app_reasons <$> readText (base <> ".sol")
        return (a, (App {..}, code, rp_theorems rp))
      return (n, path, Program pm (M.fromList [(a, x) | (a, (x, _, _)) <- apps]), M.fromList apps)
    t@(Translated {..}) <- inFile file src $ translate (M.fromList [(n, p) | (n, _, p, _) <- programs]) m
    let extra (p, a) = head [as M.! a | (n, _, _, as) <- programs, n == p]
    let dir = tmp </> "forge"
    createDirectory dir
    forM_ (zip [0 :: Int ..] tr_apps) $ \(i, x) ->
      let (_, code, _) = extra x in BL.writeFile (dir </> ("app" <> show i <> ".emitted.json")) $ encode code
    rs <- runForge args forge solc dir t
    forM_ programs $ \(_, path, _, as) ->
      putStrLn $ clean path <> ": verified, " <> show (sum [k | (_, _, k) <- M.elems as]) <> " claims proved"
    let reasons i = let (App {..}, _, _) = extra (tr_apps !! i) in app_reasons
    forM_ tr_tests $ \te@(Test {..}) -> do
      let Ran {..} = rs M.! signature te
      case ra_ok of
        True -> putStrLn $ "ok    " <> te_name
        False -> do
          let Failure {..} = explain t reasons te ra_reason
          putStrLn $ "FAIL  " <> te_name <> " (" <> clean file <> ":" <> show fa_line <> ")"
          forM_ (fa_message <> given tr_accounts te ra_call) $ putStrLn . ("      " <>)
    unless (all (null . te_params) tr_tests) $
      putStrLn $ "Tests with parameters had " <> show ta_runs <> " random values each, from seed " <> show ta_seed <> "."
    let bad = length $ filter (not . ra_ok) $ M.elems rs
    let n = M.size rs
    putStrLn $ show (n - bad) <> " of " <> show n <> " tests passed. Tests are examples, and not a proof."
    return $ bad == 0

-- | The whole command. It never returns.
verumTestMain :: String -> IO a
verumTestMain versionCliDisp = do
  args <- getTestArgs versionCliDisp
  -- Paths can have any letter, whatever the terminal is set to.
  forM_ [stdout, stderr] $ flip hSetEncoding utf8
  -- To be stopped is to end, so that the folder and the processes go too.
  me <- myThreadId
  forM_ [sigTERM, sigHUP] $ \s -> installHandler s (CatchOnce $ throwTo me $ NotRun ["it was stopped"]) Nothing
  r <- try $ runTests args <* hFlush stdout
  case r of
    Right True -> exitSuccess
    Right False -> exitWith $ ExitFailure 1
    Left (e :: SomeException) -> do
      let ws = case (fromException e, fromException e) of
            (Just (NotRun xs), _) -> xs
            (_, Just UserInterrupt) -> ["it was stopped"]
            _ -> [clean $ show e]
      hPutStrLn stderr $ "not-run: " <> intercalate "\n" ws
      exitWith $ ExitFailure 2
