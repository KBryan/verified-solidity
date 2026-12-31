module Reach.Test_Diagnostics
  ( spec_diagnostics
  )
where

import Control.Monad
import Data.Aeson
import qualified Data.Aeson.Key as K
import qualified Data.Aeson.KeyMap as KM
import Data.Char (isDigit)
import Data.List (isInfixOf, isPrefixOf, isSuffixOf, sort, stripPrefix, tails)
import Data.Maybe
import qualified Data.Set as S
import qualified Data.Text as T
import Numeric (showHex)
import Reach.BuildInfo
import Reach.Test_VerifySchema
import Reach.Tools
import Reach.Version (solcVersionStr)
import System.Directory
import System.Environment
import System.Exit
import System.FilePath
import System.IO.Temp
import System.Process
import Test.Hspec

playground :: FilePath
playground = "../examples/verum"

-- | Compile a program under @--sol@ in a fresh directory. Returns the exit
-- code, the diagnostics document, and the names of the artifacts.
compileWith :: [(String, String)] -> [String] -> FilePath -> IO (ExitCode, Value, [FilePath])
compileWith env args src = (\(ec, _, d, arts) -> (ec, d, map fst arts)) <$> compileAll env args src

-- | The same, with what the compiler says on stderr, and with the contents of
-- the artifacts that are JSON.
compileAll :: [(String, String)] -> [String] -> FilePath -> IO (ExitCode, String, Value, [(FilePath, Maybe Value)])
compileAll env args src =
  withSystemTempDirectory "diag" $ \tmp -> compileIn tmp env args src

-- | The same, leaving the artifacts in @build@ in the given directory.
compileIn :: FilePath -> [(String, String)] -> [String] -> FilePath -> IO (ExitCode, String, Value, [(FilePath, Maybe Value)])
compileIn tmp env args src = do
  env0 <- getEnvironment
  let out = tmp </> "build"
  let doc = tmp </> "diagnostics.json"
  -- A document from an earlier run must be replaced.
  writeFile doc "stale"
  let cp =
        (proc "verumc" $
           ["--disable-reporting", "--sol", "--diagnostics", doc, "-o", out, "--dir-dot-reach", tmp </> ".reach"]
             <> args
             <> [src])
          { env = Just $ env <> filter ((`notElem` map fst env) . fst) env0
          }
  (ec, _, err) <- readCreateProcessWithExitCode cp ""
  d <- either fail return =<< eitherDecodeFileStrict doc
  fs <- sort <$> listDirectory out
  vs <- mapM (decodeFileStrict . (out </>)) fs
  forM_ (filter (".verify.json" `isSuffixOf`) fs) $ checkReportFile . (out </>)
  return (ec, err, d, zip fs vs)

(.:.) :: Value -> String -> Value
v .:. k = case v of
  Object o -> fromMaybe (error $ "no field " <> k) $ KM.lookup (K.fromString k) o
  _ -> error $ "not an object, at " <> k

items :: Value -> [Value]
items = \case
  Array a -> foldr (:) [] a
  v -> error $ "not an array: " <> show v

str :: String -> Value
str = String . T.pack

errorsOf :: Value -> [Value]
errorsOf d = filter ((== str "error") . (.:. "severity")) $ items $ d .:. "diagnostics"

theError :: Value -> IO Value
theError d = case errorsOf d of
  [e] -> return e
  es -> fail $ "expected one error, but there are " <> show (length es)

-- | A directory with a `z3` that answers every query with `unknown`, for the
-- given reason. A real query that Z3 gives up on would not do: Z3 checks its
-- time limit only now and then, and can run far past it.
withUnsureSolver :: String -> (FilePath -> IO a) -> IO a
withUnsureSolver why f =
  withSystemTempDirectory "bin" $ \d -> do
    let z3 = d </> "z3"
    writeFile z3 $
      unlines
        [ "#!/bin/sh"
        , "while read -r l; do"
        , "  case \"$l\" in"
        , "    *check-sat-using*) echo unknown ;;"
        , "    *:reason-unknown*) echo '(:reason-unknown \"" <> why <> "\")' ;;"
        , "    '(exit'*) exit 0 ;;"
        , "    *:version*) echo '(:version \"stub\")' ;;"
        , "    *) echo success ;;"
        , "  esac"
        , "done"
        ]
    p <- getPermissions z3
    setPermissions z3 $ setOwnerExecutable True p
    f d

-- | The numbers that a contract can give to `ReachError`, each with the
-- comment next to it.
numbersIn :: String -> [(Integer, String)]
numbersIn sol = mapMaybe number $ zip (tails sol) $ inits' sol
  where
    inits' s = scanl (flip (:)) [] s
    -- `7 /*'token.x'*/` in the library, and `uint256(7) /*'...'*/` elsewhere
    number (rest, prev) = do
      c <- stripPrefix " /*'" rest
      let n = reverse $ takeWhile isDigit $ dropWhile (== ')') prev
      guard $ not $ null n
      return (read n, takeUntil "'*/" c)
    takeUntil e = \case
      [] -> []
      s | e `isPrefixOf` s -> []
      x : s -> x : takeUntil e s

spec_diagnostics :: Spec
spec_diagnostics = describe "verumc --diagnostics" $ do
  it "gives every rejected playground variant the category it expects, and emits no Solidity" $ do
    ds <- filterM (doesDirectoryExist . (playground </>)) =<< listDirectory playground
    fs <- forM ds $ \d -> map ((playground </> d) </>) . filter isRejected <$> listDirectory (playground </> d)
    length (concat fs) `shouldSatisfy` (>= 13)
    forM_ (sort $ concat fs) $ \f -> do
      src <- readFile f
      let expected = listToMaybe $ mapMaybe (stripPrefix "// expect: ") $ lines src
      (ec, d, arts) <- compileWith [] [] f
      (f, ec) `shouldBe` (f, ExitFailure 1)
      (f, d .:. "outcome", d .:. "verified") `shouldBe` (f, str "rejected", Bool False)
      let es = errorsOf d
      (f, map (.:. "category") $ take 1 es) `shouldBe` (f, maybe [] (pure . str) expected)
      forM_ es $ \e -> do
        e .:. "status" `shouldBe` str "failed"
        -- The line is one the user wrote.
        case e .:. "source" .:. "line" of
          Number l -> e .:. "source" .:. "excerpt" `shouldBe` str (dropWhile (== ' ') $ lines src !! (round l - 1))
          v -> expectationFailure $ "no line: " <> show v
      filter (".sol" `isSuffixOf`) arts `shouldBe` []
  it "says where --verum-only refuses an import" $ do
    (ec, d, arts) <- compileWith [] ["--verum-only"] "t/n/verum_only_indirect.verum"
    (ec, arts) `shouldBe` (ExitFailure 1, [])
    d .:. "outcome" `shouldBe` str "rejected"
    forM_ (errorsOf d) $ \e -> do
      (e .:. "code", e .:. "category") `shouldBe` (str "RP0015", str "import")
      -- In the file that has the import, not the one that was compiled
      e .:. "source" .:. "excerpt" `shouldBe` str "import \"verum_helper_interface.rsh\" (I)"
    length (errorsOf d) `shouldBe` 1
  it "says how to run a file of tests" $ do
    let f = "t/verum-test/forms.test.verum"
    (ec, d, arts) <- compileWith [] [] f
    (ec, arts) `shouldBe` (ExitFailure 1, [])
    d .:. "outcome" `shouldBe` str "rejected"
    e <- theError d
    (e .:. "code", e .:. "category") `shouldBe` (str "RP0016", str "import")
    case e .:. "message" of
      String m -> T.unpack m `shouldSatisfy` (("verumc --test " <> f) `isInfixOf`)
      v -> expectationFailure $ "no message: " <> show v
  it "reports a verified program with no errors" $ do
    (ec, d, arts) <- compileWith [] [] $ playground </> "merchant-treasury/index.verum"
    ec `shouldBe` ExitSuccess
    (d .:. "schemaVersion", d .:. "outcome", d .:. "verified") `shouldBe` (str "1.0", str "success", Bool True)
    errorsOf d `shouldBe` []
    arts `shouldBe` ["index.main.abi.json", "index.main.errors.json", "index.main.sol", "index.main.verify.json"]
  it "gives a failed proof a counterexample and an obligation" $ do
    (_, d, _) <- compileWith [] [] $ playground </> "merchant-treasury/rejected-overspend.verum"
    e <- theError d
    -- The obligation and the counterexample use the names in the source.
    e .:. "obligation" `shouldBe` str "amount <= netBalance"
    take 1 (map (.:. "name") $ items $ e .:. "counterexample") `shouldBe` [str "amount"]
  it "reports an error inside the standard library at the line that calls it" $
    withSystemTempDirectory "diag" $ \tmp -> do
      src <- readFile $ playground </> "08-escrow/index.verum"
      let f = tmp </> "index.verum"
      writeFile f $ unlines $ filter (not . ("checking {" `isInfixOf`)) $ lines src
      (_, d, _) <- compileWith [] [] f
      e <- theError d
      e .:. "category" `shouldBe` str "arithmetic_underflow"
      e .:. "source" .:. "excerpt" `shouldBe` str "within absoluteTime(deadline) else closeTo(Buyer, fn() => ()) {"

  forM_ [("canceled", "timeout"), ("(incomplete (theory arithmetic))", "unknown")] $ \(why, status) ->
    it ("rejects claims the solver leaves undecided, as " <> status <> " when it says " <> why) $
      withUnsureSolver why $ \bin -> do
        path <- getEnv "PATH"
        (ec, d, arts) <- compileWith [("PATH", bin <> ":" <> path)] [] $ playground </> "merchant-treasury/index.verum"
        ec `shouldBe` ExitFailure 1
        (d .:. "outcome", d .:. "verified") `shouldBe` (str "undecided", Bool False)
        let es = errorsOf d
        length es `shouldSatisfy` (> 0)
        forM_ es $ \e ->
          (e .:. "status", e .:. "counterexample", e .:. "solverReason") `shouldBe` (str status, Null, str why)
        filter (".sol" `isSuffixOf`) arts `shouldBe` []
  it "refuses to compile Verum with verification disabled" $ do
    let off = "REACH_ACCURSED_UNUTTERABLE_DISABLE_VERIFICATION_AND_LOSE_ALL_YOUR_MONEY_AND_YOUR_USERS_MONEY"
    let f = playground </> "merchant-treasury/rejected-overspend.verum"
    env0 <- getEnvironment
    withSystemTempDirectory "off" $ \tmp -> do
      (ec, _, _) <-
        readCreateProcessWithExitCode
          (proc "verumc" ["--disable-reporting", "-o", tmp, f]) {env = Just $ (off, "1") : env0}
          ""
      ec `shouldBe` ExitFailure 1
      listDirectory tmp `shouldReturn` []
  it "warns that money can get stuck as each program expects, in the text and both documents" $ do
    fs <- filter (\f -> "stuck_funds_" `isPrefixOf` f && takeExtension f /= ".txt") <$> listDirectory "t/y"
    length fs `shouldSatisfy` (>= 32)
    forM_ (sort fs) $ \f -> do
      ls <- lines <$> readFile ("t/y" </> f)
      let expected = takeWhile (/= '.') $ fromMaybe "" $ listToMaybe $ mapMaybe (stripPrefix "// expect: ") ls
      (ec, err, d, arts) <- compileAll [] [] $ "t/y" </> f
      -- It is only a warning.
      (f, ec, d .:. "outcome", d .:. "verified") `shouldBe` (f, ExitSuccess, str "success", Bool True)
      let report = concat [items $ v .:. "vr_stuckFunds" | (a, Just v) <- arts, ".verify.json" `isSuffixOf` a]
      let warnings = filter ((== str "stuck_funds") . (.:. "category")) $ items $ d .:. "diagnostics"
      let diags = concatMap (items . (.:. "stuckFunds")) warnings
      let whose k = map (\s -> case s .:. k of String t -> T.unpack t; _ -> "nobody")
      (f, whose "sf_needs" report) `shouldBe` (f, if expected == "no warning" then [] else T.unpack <$> T.splitOn ", " (T.pack expected))
      (f, whose "needs" diags) `shouldBe` (f, whose "sf_needs" report)
      map (.:. "currency") diags `shouldBe` map (.:. "sf_currency") report
      map (.:. "onlyPayer") diags `shouldBe` map (.:. "sf_onlyPayer") report
      map (length . items . (.:. "waitsAt")) diags `shouldBe` map (length . items . (.:. "sf_at")) report
      map (\w -> (w .:. "severity", w .:. "status", w .:. "code")) warnings
        `shouldBe` [(str "warning", str "possible", str "RW0007") | not $ null report]
      (f, "Money can get stuck" `isInfixOf` err) `shouldBe` (f, not $ null report)
  it "does not look for stuck money in a program that fails to verify" $ do
    (ec, err, d, arts) <- compileAll [] [] $ playground </> "09-auction/rejected-keeps-losing-bid.verum"
    ec `shouldBe` ExitFailure 1
    [v .:. "vr_stuckFunds" | (_, Just v) <- arts] `shouldBe` [Null]
    filter ((== str "stuck_funds") . (.:. "category")) (items $ d .:. "diagnostics") `shouldBe` []
    err `shouldSatisfy` (not . isInfixOf "get stuck")
  it "warns about vacuous proofs as each program expects, in the text and both documents" $ do
    fs <- filter (\f -> "vacuous_" `isPrefixOf` f && takeExtension f /= ".txt") <$> listDirectory "t/y"
    length fs `shouldSatisfy` (>= 8)
    forM_ (sort fs) $ \f -> do
      ls <- lines <$> readFile ("t/y" </> f)
      let expected = fromMaybe "" $ listToMaybe $ mapMaybe (stripPrefix "// expect: ") ls
      (ec, err, d, arts) <- compileAll [] [] $ "t/y" </> f
      -- It is only a warning.
      (f, ec, d .:. "outcome", d .:. "verified") `shouldBe` (f, ExitSuccess, str "success", Bool True)
      let reports = [v | (a, Just v) <- arts, ".verify.json" `isSuffixOf` a]
      map (.:. "vr_vacuousUndecided") reports `shouldBe` [Number 0]
      let report = concatMap (items . (.:. "vr_vacuous")) reports
      let warnings = filter ((== str "vacuous_proof") . (.:. "category")) $ items $ d .:. "diagnostics"
      let diags = concatMap (items . (.:. "vacuous")) warnings
      let honest v = case v .:. "participantModel" of
            String m | "ALL participants are honest" `T.isSuffixOf` m -> ", honest"
            _ -> ""
      let line v = case v .:. "source" .:. "line" of
            Number n -> show (round n :: Int)
            _ -> "?"
      let label v = case v .:. "label" of
            String l -> T.unpack l
            _ -> "?"
      (f, ["line " <> line v <> ", " <> label v <> honest v | v <- diags]) `shouldBe` (f, [expected | expected /= "no warning"])
      let both k k' = (f, map (.:. k) diags) `shouldBe` (f, map (.:. k') report)
      both "label" "label"
      both "cause" "cause"
      both "participantModel" "mode"
      map (\w -> (w .:. "severity", w .:. "status", w .:. "code")) warnings
        `shouldBe` [(str "warning", str "possible", str "RW0010") | not $ null report]
      (f, "Some proofs hold only because" `isInfixOf` err) `shouldBe` (f, not $ null report)
  it "does not look for vacuous proofs in a program that fails to verify" $ do
    (ec, err, d, arts) <- compileAll [] [] "t/n/honest_conflict.rsh"
    ec `shouldBe` ExitFailure 1
    [(v .:. "vr_vacuous", v .:. "vr_vacuousUndecided") | (_, Just v) <- arts] `shouldBe` [(Null, Null)]
    filter ((== str "vacuous_proof") . (.:. "category")) (items $ d .:. "diagnostics") `shouldBe` []
    err `shouldSatisfy` (not . isInfixOf "Some proofs")
  it "explains every number that a contract can give to ReachError" $
    forM_ (map (playground </>) ["01-hello/index.verum", "07-merchant-shop/index.verum", "08-escrow/index.verum", "13-token-vault/index.verum"] <> ["t/y/sol_only_token_payment.rsh", "t/y/sol_companion.rsh"]) $ \f ->
      withSystemTempDirectory "errors" $ \tmp -> do
        (ec, _, _, arts) <- compileIn tmp [] [] f
        (f, ec) `shouldBe` (f, ExitSuccess)
        t <- maybe (fail "no table") return $ join $ listToMaybe [v | (a, v) <- arts, ".errors.json" `isSuffixOf` a]
        sol <- readFile $ tmp </> "build" </> (takeBaseName f <> ".main.sol")
        t .:. "sol" .:. "file" `shouldBe` str (takeBaseName f <> ".main.sol")
        let es = items $ t .:. "errors"
        let used = numbersIn sol
        length used `shouldSatisfy` (> 10)
        let number :: Value -> Integer
            number e = case e .:. "number" of
              Number n -> round n
              v -> error $ show v
        -- Each number is there once, and is one that the contract uses.
        (f, map number es) `shouldBe` (f, S.toAscList $ S.fromList $ map fst used)
        forM_ es $ \e -> do
          let why = case e .:. "message" of
                String m -> T.unpack m
                -- `check` or `require`, without a message
                Null -> "],Nothing)"
                v -> error $ show v
          let c = fromJust $ lookup (number e) used
          -- The message is in the contract, next to the number.
          (f, number e, why `isInfixOf` c) `shouldBe` (f, number e, True)
          src <- readFile f
          case e .:. "source" of
            Null -> (f, why, takeBaseName f `isInfixOf` c) `shouldBe` (f, why, False)
            s -> case s .:. "line" of
              Number l -> s .:. "excerpt" `shouldBe` str (dropWhile (== ' ') $ lines src !! (round l - 1))
              v -> error $ show v
  it "explains a failed `check` with its message and its line" $
    withSystemTempDirectory "errors" $ \tmp -> do
      (_, _, _, arts) <- compileIn tmp [] [] $ playground </> "07-merchant-shop/index.verum"
      let es = concat [items $ t .:. "errors" | (a, Just t) <- arts, ".errors.json" `isSuffixOf` a]
      -- It fails inside the standard library, but the program's line is given.
      [e .:. "source" .:. "excerpt" | e <- es, e .:. "message" == str "not enough stock"]
        `shouldBe` [str "checking { check(quantity <= left, \"not enough stock\") }"]
  it "leaves no table from an earlier compile when a program is rejected" $
    withSystemTempDirectory "errors" $ \tmp -> do
      src <- readFile $ playground </> "merchant-treasury/rejected-overspend.verum"
      let f = tmp </> "index.verum"
      writeFile f src
      createDirectory $ tmp </> "build"
      writeFile (tmp </> "build" </> "index.main.errors.json") "{}"
      (ec, _, _, arts) <- compileIn tmp [] [] f
      ec `shouldBe` ExitFailure 1
      map fst arts `shouldBe` ["index.main.verify.json"]
  it "keeps the text of a program out of the code of its contract" $
    withSystemTempDirectory "text" $ \tmp -> do
      let hex :: String -> String
          hex = concatMap (\c -> showHex (fromEnum c `div` 16) $ showHex (fromEnum c `mod` 16) "")
      let program connector msg =
            unlines
              [ "'reach 0.1';"
              , "export const main = Reach.App(() => {"
              , "  setOptions({ connectors: [" <> connector <> "] });"
              , "  const A = Participant('A', { x: UInt });"
              , "  const E = Events({ e: [StringDyn] });"
              , "  init();"
              , "  A.only(() => { const x = declassify(interact.x); check(x < 5); });"
              , "  A.publish(x);"
              , "  check(x < 5, Bytes.fromHex('0x" <> hex msg <> "'));"
              , if connector == "ETH" then "  E.e(StringDyn(\"it's'); EVIL; ('\"));" else ""
              , "  commit();"
              , "  exit();"
              , "});"
              ]
      let f = tmp </> "index.rsh"
      -- The comment must not end early: what follows would be code.
      writeFile f $ program "ETH" "small */); EVIL; (0 /*"
      let verumc args out = readProcessWithExitCode "verumc" (["--disable-reporting", "-o", out, "--dir-dot-reach", tmp </> ".reach"] <> args <> [f]) ""
      (ec, _, _) <- verumc ["--sol"] $ tmp </> "build"
      ec `shouldBe` ExitSuccess
      sol <- readFile $ tmp </> "build" </> "index.main.sol"
      sol `shouldSatisfy` isInfixOf "small * /); EVIL"
      sol `shouldSatisfy` isInfixOf "'it\\'s\\'); EVIL; (\\''"
      sol `shouldSatisfy` (not . isInfixOf "small */")
      writeFile f $ program "ALGO" "small\nEVIL"
      let out = tmp </> "algo"
      (ec', _, _) <- verumc ["--intermediate-files"] out
      ec' `shouldBe` ExitSuccess
      teal <- readFile $ out </> "index.main.appApproval.teal"
      filter (isInfixOf "EVIL") (lines teal) `shouldBe` ["// ^ Claim: small EVIL"]
  it "names a missing solver as a fault of the environment, not of the program" $ do
    verumc <- maybe (fail "verumc is not on PATH") return =<< findExecutable "verumc"
    withSystemTempDirectory "bin" $ \tmp -> do
      createFileLink verumc $ tmp </> "verumc"
      (ec, d, _) <- compileWith [("PATH", tmp)] [] $ playground </> "merchant-treasury/index.verum"
      ec `shouldNotBe` ExitSuccess
      d .:. "outcome" `shouldBe` str "environment_error"
      e <- theError d
      e .:. "category" `shouldBe` str "environment"
      message e `shouldContain` "cannot find `z3`"
  it "looks for solc before it proves anything" $ do
    [verumc, z3] <- forM ["verumc", "z3"] $ \t ->
      maybe (fail $ t <> " is not on PATH") return =<< findExecutable t
    withSystemTempDirectory "bin" $ \tmp -> do
      createFileLink verumc $ tmp </> "verumc"
      createFileLink z3 $ tmp </> "z3"
      (ec, d, arts) <- compileWith [("PATH", tmp)] [] $ playground </> "01-hello/index.verum"
      ec `shouldBe` ExitFailure 1
      d .:. "outcome" `shouldBe` str "environment_error"
      d .:. "apps" `shouldBe` toJSON ([] :: [Value])
      arts `shouldBe` []
      e <- theError d
      message e `shouldContain` ("cannot find `solc`, which it needs to compile Solidity. Install version " <> solcVersionStr)
  it "warns, once, about a solver that is another version, and says which compiler ran" $
    withSystemTempDirectory "bin" $ \tmp -> do
      real <- maybe (fail "z3 is not on PATH") return =<< findExecutable "z3"
      let z3 = tmp </> "z3"
      writeFile z3 $
        unlines
          [ "#!/bin/sh"
          , "[ \"$1\" = --version ] && { echo 'Z3 version 4.8.0 - 64 bit'; exit 0; }"
          , "exec '" <> real <> "' \"$@\""
          ]
      setPermissions z3 . setOwnerExecutable True =<< getPermissions z3
      path <- fromMaybe "" <$> lookupEnv "PATH"
      (ec, d, _) <- compileWith [("PATH", tmp <> ":" <> path)] [] $ playground </> "01-hello/index.verum"
      ec `shouldBe` ExitSuccess
      d .:. "outcome" `shouldBe` str "success"
      d .:. "compiler" `shouldBe` compilerJson
      [w] <- return $ filter ((== str "RW0008") . (.:. "code")) $ items $ d .:. "diagnostics"
      w .:. "severity" `shouldBe` str "warning"
      w .:. "category" `shouldBe` str "environment"
      message w `shouldContain` "is version 4.8.0"
  it "reads the versions that the tools print" $ do
    toolVersion T_Z3 "Z3 version 4.12.5 - 64 bit\n" `shouldBe` Just "4.12.5"
    toolVersion T_Solc "solc, the solidity compiler commandline interface\nVersion: 0.8.26+commit.8a97fa7a.Linux.g++\n" `shouldBe` Just "0.8.26"
    toolVersion T_Solc "" `shouldBe` Nothing
  where
    message v = case v .:. "message" of
      String t -> T.unpack t
      _ -> ""
    isRejected f = "rejected-" `isPrefixOf` f && ".verum" `isSuffixOf` f
