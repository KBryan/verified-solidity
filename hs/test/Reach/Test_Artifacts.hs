{-# LANGUAGE OverloadedStrings #-}

module Reach.Test_Artifacts
  ( spec_artifacts
  )
where

import Control.Monad
import Data.Aeson
import qualified Data.Aeson.Key as K
import qualified Data.Aeson.KeyMap as KM
import qualified Data.ByteString as BS
import Data.List (isInfixOf, isPrefixOf, isSuffixOf, sort, stripPrefix)
import Data.Maybe
import Reach.Inputs (sha256Hex)
import Reach.Test_VerifySchema
import System.Directory
import System.Environment
import System.Exit
import System.FilePath
import System.IO.Temp
import System.Process
import Test.Hspec

(.:.) :: Value -> String -> Value
v .:. k = case v of
  Object o -> fromMaybe (error $ "no field " <> k) $ KM.lookup (K.fromString k) o
  _ -> error $ "not an object, at " <> k

from :: FromJSON a => Value -> a
from v = case fromJSON v of
  Success x -> x
  Error e -> error e

withDir :: (FilePath -> IO a) -> IO a
withDir f = withSystemTempDirectory "artifacts" $ f <=< canonicalizePath

-- | A folder with a stand-in for a tool, a shell script that is told where the
-- real one is. It gives the variables that make the compiler use it.
standIn :: FilePath -> String -> (String -> [String]) -> IO [(String, String)]
standIn d tool script = do
  let bin = d </> "bin"
  createDirectoryIfMissing True bin
  real <- fromMaybe "/nowhere" <$> findExecutable tool
  writeFile (bin </> tool) $ unlines $ "#!/bin/sh" : script real
  getPermissions (bin </> tool) >>= setPermissions (bin </> tool) . setOwnerExecutable True
  path <- getEnv "PATH"
  return [("PATH", bin <> ":" <> path)]

verumc :: FilePath -> [(String, String)] -> [String] -> IO (ExitCode, String)
verumc dir vars args = do
  env0 <- getEnvironment
  let vars' = vars <> filter ((`notElem` map fst vars) . fst) env0
  let cmd = (proc "verumc" $ ["--disable-reporting", "--no-smt-cache", "-o", "out"] <> args) {cwd = Just dir, env = Just vars'}
  (ec, o, e) <- readCreateProcessWithExitCode cmd ""
  return (ec, o <> e)

sol :: FilePath -> [(String, String)] -> [String] -> IO (ExitCode, String)
sol dir vars args = verumc dir vars $ "--sol" : args <> ["index.rsh"]

-- | The files that it says it wrote
wrote :: String -> [FilePath]
wrote = mapMaybe (stripPrefix "Wrote ") . lines

out :: FilePath -> IO [FilePath]
out dir = do
  let o = dir </> "out"
  there <- doesDirectoryExist o
  if there then sort <$> listDirectory o else return []

reportOf :: FilePath -> String -> IO Value
reportOf dir name = do
  r <- either fail return =<< eitherDecodeFileStrict (dir </> "out" </> "index." <> name <> ".verify.json")
  checkReport r
  return r

-- | What each entry for a companion says: its source, and its copy.
companions :: Value -> [(String, Maybe String)]
companions r = map (\m -> (from $ m .:. "smr_path", from $ m .:. "smr_artifact")) $ from $ r .:. "vr_solidity"

-- | Every copy of a companion is its source, as it was when it was verified.
copiesAreSources :: FilePath -> Value -> IO ()
copiesAreSources dir r = do
  let digests :: Value -> String -> [(String, String)]
      digests v k = [(from $ x .:. k, from $ x .:. "sha256") | x <- from v]
  let ins = digests (r .:. "vr_inputs") "path"
  let outs = digests (r .:. "vr_outputs" .:. "files") "file"
  forM_ (companions r) $ \(src, mcopy) -> do
    let copy = fromMaybe (error "no copy") mcopy
    b <- BS.readFile $ dir </> "out" </> copy
    lookup src ins `shouldBe` Just (sha256Hex b)
    lookup copy outs `shouldBe` Just (sha256Hex b)

contract :: String -> Int -> String
contract name n = "// SPDX-License-Identifier: MIT\npragma solidity ^0.8.0;\ncontract " <> name <> " { function net(uint256 a) external pure returns (uint256) { return a / " <> show n <> "; } }\n"

-- | An app that deploys and calls each of these companions
app :: String -> [String] -> [String]
app decl codes =
  [ decl <> "Reach.App(() => {"
  , "  setOptions({ connectors: [ETH] });"
  , "  const D = Participant('D', {});"
  , "  init();"
  , "  D.publish();"
  ]
    <> concat
      [ [ "  const c" <> show i <> " = new Contract(" <> c <> ", {})();"
        , "  const r" <> show i <> " = remote(c" <> show i <> ", { net: Fun([UInt], UInt) }).net(4);"
        ]
      | (i, c) <- zip [0 :: Int ..] codes
      ]
    <> ["  commit();", "  exit();", "});"]

-- | A contract that calls a library in the file that it imports by this path
importer :: FilePath -> String
importer x = "// SPDX-License-Identifier: MIT\npragma solidity ^0.8.0;\nimport {L} from \"" <> x <> "\";\ncontract Vault { function net(uint256 a) external pure returns (uint256) { return L.f(a); } }\n"

divider :: Int -> String
divider n = "// SPDX-License-Identifier: MIT\npragma solidity ^0.8.0;\nlibrary L { function f(uint256 a) internal pure returns (uint256) { return a / " <> show n <> "; } }\n"

-- | An app that uses the companion of a module in each of these folders. They have
-- the same text, and import a file that divides by the number.
sameTextIn :: FilePath -> [(String, Int)] -> IO ()
sameTextIn d ms = do
  forM_ ms $ \(m, n) -> do
    createDirectory $ d </> m
    writeFile (d </> m </> "V.sol") $ importer "./X.sol"
    writeFile (d </> m </> "X.sol") $ divider n
    writeFile (d </> m </> "m.rsh") $ unlines ["'reach 0.1';", "export const code = () => " <> code "V.sol:Vault" <> ";"]
  index d $
    ["import * as " <> m <> " from './" <> m <> "/m.rsh';" | (m, _) <- ms]
      <> app "export const main = " [m <> ".code()" | (m, _) <- ms]

code :: String -> String
code c = "ContractCode({ ETH: '" <> c <> "' })"

index :: FilePath -> [String] -> IO ()
index d = writeFile (d </> "index.rsh") . unlines . ("'reach 0.1';" :)

simple :: FilePath -> [String] -> IO ()
simple d body =
  index d $
    [ "export const main = Reach.App(() => {"
    , "  setOptions({ connectors: [ETH] });"
    , "  const A = Participant('A', { x: UInt });"
    , "  init();"
    , "  A.only(() => { const x = declassify(interact.x); });"
    , "  A.publish(x);"
    ]
      <> body
      <> ["  commit();", "  exit();", "});"]

refusedNaming :: (ExitCode, String) -> [String] -> IO ()
refusedNaming (ec, said) words_ = do
  (said, ec) `shouldBe` (said, ExitFailure 1)
  forM_ words_ $ \w -> (said, w, w `isInfixOf` said) `shouldBe` (said, w, True)

-- | Nothing that could be deployed is there, and no report says `verified`.
nothingVerified :: FilePath -> IO ()
nothingVerified d = do
  fs <- out d
  filter (not . (".verify.json" `isSuffixOf`)) fs `shouldBe` []
  forM_ fs $ \f -> do
    r <- either fail return =<< eitherDecodeFileStrict (d </> "out" </> f)
    r .:. "vr_verified" `shouldBe` Bool False

spec_artifacts :: Spec
spec_artifacts = describe "what a compile leaves in the output folder" $ do
  describe "copies of companions" $ do
    forM_
      [ ("of one name", "Vault", "Vault")
      , ("whose names differ only in case, as some file systems do not tell them apart", "Vault", "VAULT")
      ]
      $ \(what, n1, n2) ->
        it ("are refused for two different contracts " <> what) $
          withDir $ \d -> do
            mapM_ (createDirectory . (d </>)) ["a", "b"]
            writeFile (d </> "a" </> "V.sol") $ contract n1 1
            writeFile (d </> "b" </> "V.sol") $ contract n2 2
            index d $ app "export const main = " [code $ "a/V.sol:" <> n1, code $ "b/V.sol:" <> n2]
            r <- sol d [] []
            r `refusedNaming` ["a/V.sol:" <> n1, "b/V.sol:" <> n2]
            nothingVerified d
            -- Without --sol there are no copies, so nothing is confused.
            fst <$> verumc d [] ["index.rsh"] `shouldReturn` ExitSuccess
    it "are refused for contracts with the same text that import different files" $
      withDir $ \d -> do
        sameTextIn d [("a", 2), ("b", 3)]
        r <- sol d [] []
        r `refusedNaming` ["a/V.sol:Vault", "b/V.sol:Vault"]
        nothingVerified d
    it "are refused for one file that imports different files from different folders" $
      withDir $ \d -> do
        -- An import without `./` is from the folder of the module that names the
        -- companion. Without the analysis, only its sources tell the two apart.
        sameTextIn d [("a", 2)]
        writeFile (d </> "a" </> "V.sol") $ importer "X.sol"
        writeFile (d </> "X.sol") $ divider 3
        index d $ "import * as a from './a/m.rsh';" : app "export const main = " ["a.code()", code "a/V.sol:Vault"]
        r <- sol d [] ["--companion-check=warn", "--companion-check-no-solver"]
        r `refusedNaming` ["different companion contracts", "a/V.sol:Vault"]
        nothingVerified d
    it "can be one file for contracts that are the same, with what they import" $
      withDir $ \d -> do
        sameTextIn d [("a", 2), ("b", 2)]
        fst <$> sol d [] [] `shouldReturn` ExitSuccess
        r <- reportOf d "main"
        map snd (companions r) `shouldBe` replicate 2 (Just "index.main.companion.Vault.sol")
    it "can be one file for the same source, used twice or on two EVMs" $
      withDir $ \d -> do
        writeFile (d </> "V.sol") $ contract "Vault" 1
        index d $ app "export const main = " [code "V.sol:Vault", code "V.sol:Vault", "ContractCode({ ETH: { sol: 'V.sol:Vault', evmVersion: 'cancun' } })"]
        fst <$> sol d [] [] `shouldReturn` ExitSuccess
        r <- reportOf d "main"
        companions r `shouldBe` replicate 2 ("V.sol", Just "index.main.companion.Vault.sol")
        copiesAreSources d r
        -- Each file of the folder is listed once.
        fs <- out d
        length (from $ r .:. "vr_outputs" .:. "files" :: [Value]) `shouldBe` length fs - 1
    it "are of two contracts with other names" $
      withDir $ \d -> do
        writeFile (d </> "V.sol") $ contract "Vault" 1
        writeFile (d </> "W.sol") $ contract "Other" 2
        index d $ app "export const main = " [code "V.sol:Vault", code "W.sol:Other"]
        fst <$> sol d [] [] `shouldReturn` ExitSuccess
        copiesAreSources d =<< reportOf d "main"
    it "are of a source that is a link" $
      withDir $ \d -> do
        createDirectory $ d </> "real"
        writeFile (d </> "real" </> "R.sol") $ contract "Vault" 1
        createFileLink ("real" </> "R.sol") $ d </> "V.sol"
        index d $ app "export const main = " [code "V.sol:Vault"]
        fst <$> sol d [] [] `shouldReturn` ExitSuccess
        copiesAreSources d =<< reportOf d "main"
  describe "a companion that changes while it is compiled" $ do
    let project d = do
          writeFile (d </> "V.sol") $ contract "Vault" 1
          index d $ app "export const main = " [code "V.sol:Vault"]
    it "is refused if the change comes with the proofs, before the copy" $
      withDir $ \d -> do
        project d
        vars <- standIn d "z3" $ \z3 -> ["case \"$*\" in *--version*) ;; *) echo '// later' >> '" <> d </> "V.sol" <> "' ;; esac", "exec '" <> z3 <> "' \"$@\""]
        r <- sol d vars []
        r `refusedNaming` ["V.sol changed while it was being compiled"]
        nothingVerified d
    it "is refused if only SMTChecker saw another file" $
      withDir $ \d -> do
        project d
        let v = "'" <> d </> "V.sol" <> "'"
        vars <- standIn d "solc" $ \solc ->
          [ "case \"$*\" in *--standard-json*) ;; *) exec '" <> solc <> "' \"$@\" ;; esac"
          , "in=$(cat)"
          , "case \"$in\" in *modelChecker*V.sol*) cp " <> v <> " " <> v <> ".was; echo '// other' >> " <> v <> " ;; esac"
          , "printf '%s' \"$in\" | '" <> solc <> "' \"$@\"; r=$?"
          , "[ ! -e " <> v <> ".was ] || mv " <> v <> ".was " <> v
          , "exit $r"
          ]
        r <- sol d vars []
        r `refusedNaming` ["V.sol changed while it was being compiled"]
        nothingVerified d
  describe "the companions in a report" $ do
    let one = [("V.sol", ())]
    let sources = map (\(s, _) -> (s, ())) . companions
    it "are those of the app, and not of an app that it deploys" $
      withDir $ \d -> do
        writeFile (d </> "V.sol") $ contract "Vault" 1
        writeFile (d </> "W.sol") $ contract "Other" 2
        index d $
          app "const Kid = " [code "W.sol:Other"]
            <> init (init $ init $ app "export const main = " [code "V.sol:Vault"])
            <> ["  const kid = new Contract(Kid)();", "  commit();", "  exit();", "});"]
        fst <$> sol d [] [] `shouldReturn` ExitSuccess
        m <- reportOf d "main"
        k <- reportOf d "Kid"
        sources m `shouldBe` one
        sources k `shouldBe` [("W.sol", ())]
        mapM_ (copiesAreSources d) [m, k]
    let deploying kid k = init (init $ init k) <> ["  const kid = new Contract(" <> kid <> ")();", "  commit();", "  exit();", "});"]
    let deploys r = [(from $ x .:. "app", [(from $ y .:. "path", from $ y .:. "contract") | y <- from $ x .:. "unproven"]) | x <- from $ r .:. "vr_deploys"] :: [(String, [(String, String)])]
    let generations d = do
          forM_ (zip ["V", "W", "X"] [1 ..]) $ \(n, i) -> writeFile (d </> n <> ".sol") $ contract n i
          index d $
            app "const Baby = " [code "X.sol:X"]
              <> deploying "Baby" (app "const Kid = " [code "W.sol:W"])
              <> deploying "Kid" (app "export const aa = " [code "V.sol:V"])
              <> deploying "Kid" (app "export const bb = " [])
    let names = ["Baby", "Kid", "aa", "bb"]
    it "are named for the app that deploys theirs, if they are not proven" $
      withDir $ \d -> do
        generations d
        fst <$> sol d [] ["--companion-check=warn", "--companion-check-no-solver"] `shouldReturn` ExitSuccess
        let baby = ("Baby", [("X.sol", "X")])
        let kid = ("Kid", [("W.sol", "W")])
        -- `bb` finds `Kid` compiled already, and says the same about it.
        map deploys <$> mapM (reportOf d) names `shouldReturn` [[], [baby], [kid, baby], [kid, baby]]
    it "are not named for the app that deploys theirs, if they are proven" $
      withDir $ \d -> do
        generations d
        fst <$> sol d [] [] `shouldReturn` ExitSuccess
        map deploys <$> mapM (reportOf d) names `shouldReturn` [[], [("Baby", [])], [("Kid", []), ("Baby", [])], [("Kid", []), ("Baby", [])]]
    it "include one that is outside every app, for each app" $
      withDir $ \d -> do
        writeFile (d </> "V.sol") $ contract "Vault" 1
        writeFile (d </> "a.teal") "#pragma version 6\nint 1\nreturn\n"
        -- Outside an app there must be code for each network.
        vars <- standIn d "goal" $ \_ ->
          [ "for o; do :; done"
          , "printf '\\006\\201\\001C' > \"$o\""
          , "echo '{\"version\":3,\"sources\":[],\"names\":[],\"mappings\":\"\"}' > \"$o.map\""
          ]
        index d $
          ["const CC = ContractCode({ ETH: 'V.sol:Vault', ALGO: { approval: 'a.teal', clearState: 'a.teal' } });"]
            <> app "export const aa = " ["CC"]
            <> app "export const bb = " ["CC"]
        fst <$> sol d vars [] `shouldReturn` ExitSuccess
        forM_ ["aa", "bb"] $ \a -> do
          r <- reportOf d a
          sources r `shouldBe` one
          copiesAreSources d r
  describe "a report of an earlier compile" $ do
    let fails =
          [ ("it does not parse", \d -> appendFile (d </> "index.rsh") "(" >> return [])
          , ("it does not have a type", \d -> simple d ["  const y = x + true;"] >> return [])
          , ("a claim is false", \d -> simple d ["  assert(x == 0);"] >> return [])
          , ("solc fails", \d -> standIn d "solc" $ \solc -> ["case \"$*\" in *--standard-json*) exit 7 ;; esac", "exec '" <> solc <> "' \"$@\""])
          , ("the solver gives up", \d -> standIn d "z3" $ \z3 -> ["[ \"$1\" != --version ] || exec '" <> z3 <> "' --version", "while IFS= read -r l; do case \"$l\" in *check-sat*) echo '(echo \"unknown\")' ;; '(exit'*) printf '%s\\n' \"$l\"; break ;; *) printf '%s\\n' \"$l\" ;; esac; done | '" <> z3 <> "' \"$@\""])
          ]
    forM_ [["--sol"], ["--verify-report"]] $ \mode ->
      forM_ fails $ \(what, breakIt) ->
        it ("does not stay with " <> unwords mode <> " if " <> what) $
          withDir $ \d -> do
            simple d ["  assert(x > 5 || x < 9);"]
            fst <$> verumc d [] (mode <> ["index.rsh"]) `shouldReturn` ExitSuccess
            was <- reportOf d "main"
            was .:. "vr_verified" `shouldBe` Bool True
            vars <- breakIt d
            (ec, _) <- verumc d vars (mode <> ["index.rsh"])
            ec `shouldNotBe` ExitSuccess
            fs <- out d
            forM_ (filter (".verify.json" `isSuffixOf`) fs) $ \f -> do
              r <- either fail return =<< eitherDecodeFileStrict (d </> "out" </> f)
              r .:. "vr_verified" `shouldBe` Bool False
            when (mode == ["--sol"]) $ nothingVerified d
    let family d = do
          writeFile (d </> "V.sol") $ contract "Vault" 1
          index d $
            app "const Kid = " [code "V.sol:Vault"]
              <> app "export const other = " [code "V.sol:Vault"]
              <> init (init $ init $ app "export const main = " [])
              <> ["  const kid = new Contract(Kid)();", "  commit();", "  exit();", "});"]
    let ofApp a = filter (("index." <> a <> ".") `isPrefixOf`)
    forM_ [["index.rsh"], ["index.rsh", "main", "other"]] $ \first ->
      it ("does not stay for an app that the named one deploys, and does for others, after " <> unwords first) $
        withDir $ \d -> do
          family d
          fst <$> verumc d [] ("--sol" : first) `shouldReturn` ExitSuccess
          by <- forM ["Kid", "main", "other"] $ \a -> from . (.:. "vr_deployedBy") <$> reportOf d a
          by `shouldBe` [Just ("main" :: String), Nothing, Nothing]
          others <- ofApp "other" <$> out d
          length others `shouldBe` 5
          appendFile (d </> "index.rsh") "("
          fst <$> verumc d [] ["--sol", "index.rsh", "main"] `shouldReturn` ExitFailure 1
          out d `shouldReturn` others
    it "does not stay for an app that the named one deploys, without --sol" $
      withDir $ \d -> do
        family d
        fst <$> verumc d [] ["--verify-report", "index.rsh"] `shouldReturn` ExitSuccess
        appendFile (d </> "index.rsh") "("
        fst <$> verumc d [] ["index.rsh", "main"] `shouldReturn` ExitFailure 1
        filter (".verify.json" `isSuffixOf`) <$> out d `shouldReturn` ["index.other.verify.json"]
    it "is made again for an app that the named one deploys" $
      withDir $ \d -> do
        family d
        replicateM_ 2 $ fst <$> verumc d [] ["--sol", "index.rsh", "main"] `shouldReturn` ExitSuccess
        length . ofApp "Kid" <$> out d `shouldReturn` 5
    it "is listed with all that --sol wrote, once each" $
      withDir $ \d -> do
        family d
        (ec, said) <- verumc d [] ["--sol", "index.rsh"]
        ec `shouldBe` ExitSuccess
        fs <- out d
        sort (wrote said) `shouldBe` map ("out" </>) fs
        length fs `shouldBe` 14
        t <- either fail return =<< eitherDecodeFileStrict (d </> "out" </> "index.main.errors.json")
        r <- reportOf d "main"
        t .:. "compiler" .:. "name" `shouldBe` "verumc"
        r .:. "vr_compiler" .:. "name" `shouldBe` "verumc"
    it "is not listed if the program is refused, also after one that was not" $
      withDir $ \d -> do
        simple d []
        (_, first) <- sol d [] []
        length (wrote first) `shouldBe` 4
        simple d ["  assert(x == 0);"]
        (ec, said) <- sol d [] []
        ec `shouldBe` ExitFailure 1
        wrote said `shouldBe` []
    it "is not listed if a later app is refused" $
      withDir $ \d -> do
        let bad = init (init $ init $ app "export const z = " []) <> ["  assert(balance() == 1);", "  commit();", "  exit();", "});"]
        index d $ app "export const a = " [] <> bad
        (ec, said) <- sol d [] []
        ec `shouldBe` ExitFailure 1
        filter ("Compiling" `isPrefixOf`) (lines said) `shouldBe` ["Compiling `a`...", "Compiling `z`..."]
        wrote said `shouldBe` []
    it "is not listed without --sol" $
      withDir $ \d -> do
        simple d []
        (ec, said) <- verumc d [] ["index.rsh"]
        ec `shouldBe` ExitSuccess
        wrote said `shouldBe` []
    it "does not stay if the next compile, that fails, is not asked for one" $
      withDir $ \d -> do
        simple d []
        fst <$> verumc d [] ["--verify-report", "index.rsh"] `shouldReturn` ExitSuccess
        simple d ["  assert(x == 0);"]
        fst <$> verumc d [] ["index.rsh"] `shouldReturn` ExitFailure 1
        filter (".verify.json" `isSuffixOf`) <$> out d `shouldReturn` []
    it "stays if nothing is compiled, and so do the files of others" $
      withDir $ \d -> do
        simple d []
        fst <$> verumc d [] ["--verify-report", "index.rsh"] `shouldReturn` ExitSuccess
        writeFile (d </> "out" </> "other.main.verify.json") "{}"
        fst <$> verumc d [] ["--stop-after-eval", "index.rsh"] `shouldReturn` ExitSuccess
        filter (".verify.json" `isSuffixOf`) <$> out d `shouldReturn` ["index.main.verify.json", "other.main.verify.json"]
        fst <$> verumc d [] ["index.rsh"] `shouldReturn` ExitSuccess
        filter ("other" `isPrefixOf`) <$> out d `shouldReturn` ["other.main.verify.json"]
