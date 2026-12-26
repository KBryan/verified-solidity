{-# LANGUAGE OverloadedStrings #-}

module Reach.Test_Reproduce
  ( spec_reproduce
  )
where

import Control.Concurrent
import Control.Monad
import Data.Aeson
import qualified Data.Aeson.Key as K
import qualified Data.Aeson.KeyMap as KM
import qualified Data.ByteString as BS
import qualified Data.ByteString.Char8 as B
import Data.List (isInfixOf, isPrefixOf, nub)
import Data.Maybe
import qualified Data.Text as T
import Reach.Inputs (sha256Hex)
import Reach.Reproduce
import System.Directory
import System.Environment
import System.Exit
import System.FilePath
import System.IO
import System.IO.Temp
import System.IO.Unsafe (unsafePerformIO)
import System.Process
import Test.Hspec

at :: Value -> [String] -> Value
at = foldl f
  where
    f v k = case v of
      Object o -> fromMaybe (error $ "no field " <> k) $ KM.lookup (K.fromString k) o
      Array a -> foldr (:) [] a !! read k
      _ -> error $ "nothing at " <> k

-- | Change what is at a path of fields and indices.
change :: [String] -> (Value -> Value) -> Value -> Value
change [] f v = f v
change (p : ps) f v = case v of
  Object o -> Object $ KM.insert (K.fromString p) (change ps f $ fromMaybe Null $ KM.lookup (K.fromString p) o) o
  Array a -> toJSON [if show i == p then change ps f x else x | (i, x) <- zip [0 :: Int ..] $ foldr (:) [] a]
  _ -> error $ "nothing at " <> p

set :: [String] -> Value -> Value -> Value
set p = change p . const

unset :: String -> Value -> Value
unset k = \case
  Object o -> Object $ KM.delete (K.fromString k) o
  _ -> error "not an object"

data Run = Run {r_exit :: ExitCode, r_out :: String}
  deriving (Eq, Show)

-- | A folder for a project, and another for temporary files, which must be
-- empty in the end.
withProject :: (FilePath -> FilePath -> IO a) -> IO a
withProject f =
  withSystemTempDirectory "reproduce" $ \d0 -> do
    d <- canonicalizePath d0
    mapM_ (createDirectory . (d </>)) ["p", "tmp"]
    x <- f (d </> "p") (d </> "tmp")
    listDirectory (d </> "tmp") `shouldReturn` []
    return x

runIn :: FilePath -> [(String, String)] -> CreateProcess -> IO CreateProcess
runIn dir vars p = do
  env0 <- getEnvironment
  return $ p {cwd = Just dir, env = Just $ vars <> filter ((`notElem` map fst vars) . fst) env0}

reachc :: FilePath -> [(String, String)] -> [String] -> IO Run
reachc dir vars args = do
  p <- runIn dir vars $ proc "reachc" args
  (r_exit, o, e) <- readCreateProcessWithExitCode p ""
  return $ Run {r_out = o <> e, ..}

compileIn :: FilePath -> [(String, String)] -> [String] -> IO Run
compileIn dir vars args = reachc dir vars $ ["--disable-reporting", "--sol", "-o", "out"] <> args

reportOf :: FilePath -> FilePath
reportOf dir = dir </> "out" </> "index.main.verify.json"

-- | Compile, then give the report to change before it is reproduced.
report :: FilePath -> [String] -> IO Value
report dir args = do
  Run {..} <- compileIn dir [] $ "--no-smt-cache" : args
  there <- doesFileExist $ reportOf dir
  unless there $ fail r_out
  either fail return =<< eitherDecodeFileStrict (reportOf dir)

reproduceWith :: FilePath -> FilePath -> [(String, String)] -> [String] -> IO Run
reproduceWith dir tmp vars args = reachc dir (("TMPDIR", tmp) : vars) $ ["--reproduce", "out/index.main.verify.json"] <> args

-- | It ends like this, and says each of these things.
ends :: Run -> Int -> [String] -> IO ()
ends r@(Run {..}) code says = do
  (r, r_exit) `shouldBe` (r, if code == 0 then ExitSuccess else ExitFailure code)
  let word = ["reproduced: ", "different: ", "not-compared: "] !! code
  (r_out, word `isInfixOf` r_out) `shouldBe` (r_out, True)
  forM_ says $ \s -> (r_out, s, s `isInfixOf` r_out) `shouldBe` (r_out, s, True)

program :: [String] -> [String] -> String
program imports body =
  unlines $
    ["'reach 0.1';"]
      <> imports
      <> [ "export const main = Reach.App(() => {"
         , "  setOptions({ connectors: [ETH] });"
         , "  const A = Participant('A', { x: UInt });"
         , "  init();"
         , "  A.only(() => { const x = declassify(interact.x); });"
         , "  A.publish(x);"
         ]
      <> body
      <> ["  commit();", "  exit();", "});"]

-- | Not simplified away, so the solver has to prove it.
claim :: String
claim = "  assert(x > 5 || x < 9, 'the claim');"

false :: String
false = "  assert(x > 5, 'the false claim');"

simple :: FilePath -> [String] -> IO ()
simple dir = writeFile (dir </> "index.rsh") . program []

-- | The report of 'simple' with one claim. Compiled once.
{-# NOINLINE simpleReport #-}
simpleReport :: Value
simpleReport = unsafePerformIO $
  withSystemTempDirectory "reproduce" $ \d -> simple d [claim] >> report d ["index.rsh"]

companion :: String -> String -> String
companion v c = "  const " <> v <> " = remote(new Contract(ContractCode({ ETH: '" <> c <> "' }), {})(), { f: Fun([UInt], UInt) }).f(x);"

sol :: String -> String
sol c = "pragma solidity ^0.8.0;\n" <> c <> "\n"

identity :: String -> String
identity n = sol $ "contract " <> n <> " { function f(uint256 x) external pure returns (uint256 y) { y = x; assert(y == x); } }"

-- | A folder with a program of this name, which runs a shell script.
withTool :: String -> [String] -> (FilePath -> IO a) -> IO a
withTool name body f =
  withSystemTempDirectory "bin" $ \d -> do
    let p = d </> name
    writeFile p $ unlines $ "#!/bin/sh" : body
    setPermissions p . setOwnerExecutable True =<< getPermissions p
    f d

pathWith :: FilePath -> IO (String, String)
pathWith d = (\p -> ("PATH", d <> ":" <> p)) <$> getEnv "PATH"

toolPath :: String -> IO FilePath
toolPath t = maybe (fail $ t <> " is not on PATH") return =<< findExecutable t

-- | Every file below a folder, with what is in it
snapshot :: FilePath -> IO [(FilePath, String)]
snapshot d = do
  xs <- listDirectory d
  concat
    <$> forM
      xs
      (\x -> do
         let p = d </> x
         isDir <- doesDirectoryExist p
         if isDir then snapshot p else (\b -> [(p, sha256Hex b)]) <$> BS.readFile p)

spec_reproduce :: Spec
spec_reproduce = describe "--reproduce" $ do
  describe "refuses, before the compiler starts," $ do
    -- `solc` and `z3` here write down that they ran, beyond saying a version.
    let refuses name why f = it name $
          withProject $ \d tmp -> do
            simple d [claim]
            createDirectory $ d </> "out"
            encodeFile (reportOf d) $ f simpleReport
            z3 <- toolPath "z3"
            withTool "z3" ["[ \"$1\" = --version ] || echo ran >> '" <> d </> "ran" <> "'", "exec '" <> z3 <> "' \"$@\""] $ \bin -> do
              p <- pathWith bin
              reproduceWith d tmp [p] [] >>= \x -> ends x 2 [why]
              doesFileExist (d </> "ran") `shouldReturn` False
    let input i k = ["vr_inputs", i, k]
    let more x = change ["vr_inputs"] $ \case
          Array a -> toJSON $ foldr (:) [x] a
          _ -> error "no inputs"
    let file role path = object ["role" .= (role :: String), "path" .= (path :: String), "sha256" .= replicate 64 'a']
    refuses "a report without a version" "older" $ unset "vr_schemaVersion"
    refuses "a report of a later format" "2.0" $ set ["vr_schemaVersion"] "2.0"
    refuses "a report that has no claims" "vr_obligations" $ unset "vr_obligations"
    refuses "a report that is not of --sol" "--sol" $ set ["vr_options", "sol"] $ Bool False
    refuses "an option that it does not know" "smtSeed" $ set ["vr_options", "smtSeed"] $ Bool True
    refuses "a report that lacks an option" "allowOversized" $ change ["vr_options"] $ unset "allowOversized"
    refuses "an option of the wrong kind" "verifyTimeout" $ set ["vr_options", "verifyTimeout"] "1; rm -r ."
    refuses "a limit that is not one" "verifyTimeout" $ set ["vr_options", "verifyTimeout"] $ toJSON (-1 :: Int)
    refuses "a level that is not one" "companionCheck" $ set ["vr_options", "companionCheck"] "; rm"
    refuses "a command as an export" "vr_options.exports" $ set ["vr_options", "exports"] $ toJSON ["; rm" :: String]
    refuses "an option as an export" "vr_options.exports" $ set ["vr_options", "exports"] $ toJSON ["--install-pkgs" :: String]
    refuses "a path as the name of the application" "vr_app" $ set ["vr_app"] "../../x"
    refuses "an absolute path to the program" "/etc/passwd" $ set ["vr_options", "source"] "/etc/passwd"
    refuses "a path to the program that leaves the folder" "../../secret" $ set ["vr_options", "source"] "../../secret"
    refuses "a program that is not the one it lists" "index.rsh" $ set ["vr_options", "source"] "other.rsh"
    refuses "an absolute path to an import" "/etc/passwd" $ more $ file "import" "/etc/passwd"
    refuses "an import with .." "../secret" $ more $ file "import" "../secret"
    refuses "a companion beyond the root" "../../secret.sol" $ more $ file "companion" "../../secret.sol"
    refuses "a companion that goes out and in" "x/../../../secret.sol" $ more $ file "companion" "x/../../../secret.sol"
    refuses "a package that is a path" "@h:u/r#../..:x" $ more $ file "package" "@h:u/r#../..:x"
    refuses "a role that it does not know" "secret" $ more $ file "secret" "x"
    refuses "no program" "source" $ set ["vr_inputs"] $ toJSON ([] :: [Value])
    refuses "a digest that is not one" "sha256" $ set (input "0" "sha256") "abc"
    refuses "another version of the compiler" "9.9.9" $ set ["vr_compiler", "version"] "9.9.9"
    refuses "another version of the solver" "4.8.0" $ set ["vr_solver", "version"] "4.8.0"
    refuses "another version of solc" "0.8.1+commit.df193b15" $ set ["vr_solc", "version"] "0.8.1+commit.df193b15.Linux.g++"
    refuses "a program that has changed" "index.rsh" $ set (input "0" "sha256") $ toJSON $ replicate 64 'a'
    refuses "a file that is missing" "gone.rsh" $ more $ file "import" "gone.rsh"
    refuses "a package that is not installed" "not installed" $ more $ file "package" "@h:u/r#abc:x.rsh"
    it "a file that is not JSON, or not there, or a wrong use" $
      withProject $ \d tmp -> do
        createDirectory $ d </> "out"
        reproduceWith d tmp [] [] >>= \r -> ends r 2 []
        writeFile (reportOf d) "{"
        reproduceWith d tmp [] [] >>= \r -> ends r 2 ["JSON"]
        r <- reproduceWith d tmp [] ["--verify-timeout", "5"]
        r_exit r `shouldBe` ExitFailure 2
    it "to be told something by the report that looks like an outcome" $
      withProject $ \d tmp -> do
        simple d [claim]
        r <- report d ["index.rsh"]
        encodeFile (reportOf d) $ set ["vr_compiler", "version"] "1\nreproduced: verified\ESC[2K" r
        x <- reproduceWith d tmp [] []
        ends x 2 []
        filter ("reproduced" `isPrefixOf`) (lines $ r_out x) `shouldBe` []
        r_out x `shouldNotContain` "\ESC"
  it "says that a program verifies again, and changes nothing in its folder" $
    withProject $ \d tmp -> do
      createDirectory $ d </> "contracts"
      createDirectory $ d </> "my app"
      createDirectory $ d </> "my app" </> "é"
      writeFile (d </> "my app" </> "é" </> "lib.rsh") "'reach 0.1';\nexport const same = (x) => x;\n"
      writeFile (d </> "my app" </> "Math.sol") $ sol "library Math { function id(uint256 x) internal pure returns (uint256) { return x; } }"
      writeFile (d </> "my app" </> "D.sol") $ sol "import './Math.sol';\ncontract D { function f(uint256 x) external pure returns (uint256 y) { y = Math.id(x); assert(y == x); } }"
      writeFile (d </> "contracts" </> "C.sol") $ identity "C"
      -- A companion outside the folder of the program, below the root
      writeFile (d </> "my app" </> "index.rsh") $
        program ["import { same } from './é/lib.rsh';"] [companion "y" "../contracts/C.sol:C", companion "z" "D.sol:D", "  assert(same(y) + 0 * z == y);", claim]
          <> "export const second = Reach.App(() => {\n  const B = Participant('B', {});\n  init();\n  B.publish();\n  commit();\n  exit();\n});\n"
      sources <- snapshot d
      void $ report d ["my app/index.rsh"]
      -- The first run leaves nothing among the sources either.
      filter (not . ((d </> "out") `isPrefixOf`) . fst) <$> snapshot d `shouldReturn` sources
      let snap = snapshot d
      was <- snap
      reproduceWith d tmp [] [] >>= \r -> ends r 0 ["verified, "]
      reachc d [("TMPDIR", tmp)] ["--reproduce=out/index.second.verify.json"] >>= \r -> ends r 0 []
      -- From elsewhere, with the root named, and a folder that nobody can write
      let locked = [d, d </> "my app", d </> "contracts", d </> "my app" </> "é"]
      let writable b = forM_ locked $ \x -> setPermissions x . setOwnerWritable b =<< getPermissions x
      writable False
      r <- reachc tmp [("TMPDIR", tmp)] ["--reproduce", reportOf d, "--root", d]
      writable True
      ends r 0 []
      snap `shouldReturn` was
      -- Any file that it was made from can change.
      forM_ ["my app/é/lib.rsh", "contracts/C.sol", "my app/Math.sol"] $ \f -> do
        old <- BS.readFile $ d </> f
        BS.writeFile (d </> f) $ old <> "\n"
        reproduceWith d tmp [] [] >>= \x -> ends x 2 [takeFileName f]
        BS.writeFile (d </> f) old
      -- From the folder of the program, the companion is beyond the root.
      reachc (d </> "my app") [("TMPDIR", tmp)] ["--reproduce", reportOf d] >>= \x -> ends x 2 []
  it "does not leave the root through a link" $
    withProject $ \d tmp -> do
      createDirectory $ d </> "root"
      createDirectory $ d </> "beyond"
      writeFile (d </> "beyond" </> "C.sol") $ identity "C"
      createDirectoryLink (d </> "beyond") (d </> "root" </> "in")
      simple (d </> "root") [claim]
      r <- report (d </> "root") ["index.rsh"]
      let f = object ["role" .= ("companion" :: String), "path" .= ("in/C.sol" :: String), "sha256" .= sha256Hex (B.pack $ identity "C")]
      encodeFile (reportOf $ d </> "root") $ set ["vr_inputs"] (toJSON [at r ["vr_inputs", "0"], f]) r
      reproduceWith (d </> "root") tmp [] [] >>= \x -> ends x 2 ["in/C.sol is not below"]
  it "reproduces a failure, and does not call it verified" $
    withProject $ \d tmp -> do
      simple d [false]
      void $ report d ["index.rsh"]
      r <- reproduceWith d tmp [] ["-o", "res"]
      ends r 0 ["reproduced: not verified"]
      Just res <- decodeFileStrict $ d </> "res" </> "reproduction.json"
      (at res ["outcome"], at res ["now", "verified"], at res ["differences"]) `shouldBe` ("reproduced", Bool False, toJSON ([] :: [Value]))
      -- With another counterexample it is still the same failure, but says so.
      encodeFile (reportOf d) . set ["vr_failures", "0", "vf_witness"] "x == 3" =<< report d ["index.rsh"]
      reproduceWith d tmp [] [] >>= \x -> ends x 0 ["counterexample"]
  it "notices each thing that was edited" $
    withProject $ \d tmp -> do
      simple d [claim]
      r <- report d ["index.rsh"]
      let edits =
            [ ("is not in the report", set ["vr_obligations"] $ toJSON ([] :: [Value]))
            , ("another claim", set ["vr_obligations", "0", "message"] "another claim")
            , ("vr_queries", set ["vr_queries", "sha256"] $ toJSON $ replicate 64 'a')
            , ("index.main.sol", set ["vr_outputs", "files", "0", "sha256"] $ toJSON $ replicate 64 'a')
            , ("creation code", set ["vr_outputs", "creationCode", "sha256"] $ toJSON $ replicate 64 'a')
            , ("vr_networkAssumptions", set ["vr_networkAssumptions"] $ toJSON ["x" :: String])
            , ("vr_succeeded", set ["vr_succeeded"] $ toJSON (1000 :: Int))
            , ("vr_new", set ["vr_new"] $ Bool True)
            ]
      forM_ edits $ \(why, f) -> do
        encodeFile (reportOf d) $ f r
        reproduceWith d tmp [] [] >>= \x -> ends x 1 [why]
      -- What may differ
      encodeFile (reportOf d) $
        set ["vr_options", "threads"] (toJSON (99 :: Int)) $
          set ["vr_cache"] (object []) $
            change ["vr_solc", "version"] (\case String t -> String $ T.intercalate "." (take 4 $ T.splitOn "." t) <> ".Linux.g++"; v -> v) r
      reproduceWith d tmp [] [] >>= \x -> ends x 0 []
  it "notices a report that says verified and is false" $
    withProject $ \d tmp -> do
      simple d [false]
      r <- report d ["index.rsh"]
      encodeFile (reportOf d) $ set ["vr_verified"] (Bool True) r
      reproduceWith d tmp [] [] >>= \x -> ends x 1 ["vr_verified"]
  it "is not fooled by the cache that made the report" $
    withProject $ \d tmp -> do
      z3 <- toolPath "z3"
      -- The quick attempt gives up, so the cache is asked.
      let slow = ["while IFS= read -r l; do", "  case \"$l\" in", "    *try-for*' 1000 '*) echo '(echo \"unknown\")' ;;", "    '(exit'*) printf '%s\\n' \"$l\"; break ;;", "    *) printf '%s\\n' \"$l\" ;;", "  esac", "done | '" <> z3 <> "' \"$@\""]
      withTool "z3" (["[ \"$1\" != --version ] || exec '" <> z3 <> "' --version"] <> slow) $ \bin -> do
        p <- pathWith bin
        let cache = d </> "cache"
        let vars = [p, ("REACH_SMT_CACHE", cache)]
        simple d [false]
        compileIn d vars ["index.rsh"] >>= \r -> r_exit r `shouldBe` ExitFailure 1
        entries <- listDirectory cache
        entries `shouldNotBe` []
        -- An answer of `unsat` in place of each other one
        good <- withSystemTempDirectory "good" $ \g -> do
          simple g [claim]
          void $ compileIn g [p, ("REACH_SMT_CACHE", g </> "cache")] ["index.rsh"]
          nub <$> (mapM (BS.readFile . ((g </> "cache") </>)) =<< listDirectory (g </> "cache"))
        length good `shouldBe` 1
        forM_ entries $ \e -> BS.writeFile (cache </> e) $ head good
        compileIn d vars ["index.rsh"] >>= \r -> r_exit r `shouldBe` ExitSuccess
        x <- reproduceWith d tmp vars []
        ends x 1 ["the false claim", "was proved, and now failed"]
  it "does not call a claim false if the solver gave up" $
    withProject $ \d tmp -> do
      simple d [claim]
      void $ report d ["index.rsh"]
      z3 <- toolPath "z3"
      let unknown = ["[ \"$1\" != --version ] || exec '" <> z3 <> "' --version", "while IFS= read -r l; do", "  case \"$l\" in", "    *check-sat*) echo '(echo \"unknown\")' ;;", "    '(exit'*) printf '%s\\n' \"$l\"; break ;;", "    *) printf '%s\\n' \"$l\" ;;", "  esac", "done | '" <> z3 <> "' \"$@\""]
      withTool "z3" unknown $ \bin -> do
        p <- pathWith bin
        x <- reproduceWith d tmp [p] []
        ends x 1 ["the claim", "undecided", "does not say that it is false"]
        r_out x `shouldNotContain` "now failed"
  it "says that it could not compare if a tool fails, is missing or is stopped" $
    withProject $ \d tmp -> do
      simple d [claim]
      void $ report d ["index.rsh"]
      z3 <- toolPath "z3"
      let version = "[ \"$1\" != --version ] || exec '" <> z3 <> "' --version"
      withTool "z3" [version, "exit 3"] $ \bin -> do
        p <- pathWith bin
        reproduceWith d tmp [p] [] >>= \x -> ends x 2 []
      reachcAt <- toolPath "reachc"
      p0 <- runIn d [("TMPDIR", tmp), ("PATH", "/nowhere")] $ proc reachcAt ["--reproduce", "out/index.main.verify.json"]
      (ec, o, e) <- readCreateProcessWithExitCode p0 ""
      ends (Run ec $ o <> e) 2 ["z3"]
      -- A solver that never answers, first with the inner compiler killed, and
      -- then with the command itself told to stop
      forM_ [True, False] $ \inner ->
        withTool "z3" [version, "echo $PPID $$ > '" <> d </> "pid" <> "'", "exec sleep 600"] $ \bin -> do
          p <- pathWith bin
          c <- runIn d [("TMPDIR", tmp), p] $ proc "reachc" ["--reproduce", "out/index.main.verify.json"]
          -- Its output would hide the result of this test in the log.
          logh <- openFile (d </> "log") WriteMode
          (_, _, _, ph) <- createProcess $ c {std_out = UseHandle logh, std_err = UseHandle logh}
          let wait n = do
                there <- doesFileExist $ d </> "pid"
                unless there $ when (n > (0 :: Int)) $ threadDelay 100000 >> wait (n - 1)
          wait 300
          threadDelay 200000
          started <- words <$> readFile (d </> "pid")
          length started `shouldBe` 2
          case inner of
            True -> callProcess "kill" ["-9", head started]
            False -> terminateProcess ph
          ec' <- waitForProcess ph
          said <- readFile $ d </> "log"
          ends (Run ec' said) 2 [if inner then "exited with -9" else "it was stopped"]
          removeFile $ d </> "pid"
          -- The compiler and its solver are gone too.
          threadDelay 200000
          forM_ started $ \pid -> do
            (gone, _, _) <- readProcessWithExitCode "kill" ["-0", pid] ""
            gone `shouldBe` ExitFailure 1
          listDirectory tmp `shouldReturn` []
  it "can compare a report made from outside the program's folder, except where that shows" $
    withProject $ \d tmp -> do
      mapM_ (createDirectory . (d </>)) ["prog", "work"]
      simple (d </> "prog") [claim]
      forM_ [d </> "prog" </> "index.rsh", "../prog/index.rsh"] $ \src -> do
        r <- report (d </> "work") [src]
        at r ["vr_options", "source"] `shouldBe` Null
        reachc (d </> "prog") [("TMPDIR", tmp)] ["--reproduce", reportOf $ d </> "work"] >>= \x -> ends x 0 ["index.main.sol"]
  describe "comparing two reports" $ do
    let entry st by n = object ["kind" .= ("assert" :: String), "message" .= ("m" :: String), "at" .= Null, "mode" .= Null, "status" .= (st :: String), "by" .= (by :: String), "count" .= (n :: Int)]
    let r es = object ["vr_obligations" .= (es :: [Value])]
    let same a b = fst (compareReports a b) `shouldBe` []
    let differ a b = fst (compareReports a b) `shouldNotBe` []
    it "takes an answer from the cache for one from the solver" $ do
      same (r [entry "proved" "cache" 2, entry "proved" "solver" 1]) (r [entry "proved" "solver" 3])
      differ (r [entry "proved" "cache" 2]) (r [entry "proved" "solver" 3])
    it "never takes undecided for proved" $ do
      differ (r [entry "undecided" "cache" 1]) (r [entry "proved" "solver" 1])
      differ (r [entry "proved" "solver" 1]) (r [entry "undecided" "solver" 1])
    it "never hides how else a claim was settled" $
      differ (r [entry "proved" "simplification" 1]) (r [entry "proved" "solver" 1])
    it "compares a claim that it cannot read as it is" $ do
      differ (r ["x"]) (r [entry "proved" "solver" 1])
      differ (object ["vr_obligations" .= Null]) (r [])
