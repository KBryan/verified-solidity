{-# LANGUAGE OverloadedStrings #-}

module Reach.Test_Inputs
  ( spec_inputs
  )
where

import Control.Monad
import Data.Aeson
import qualified Data.Aeson.Key as K
import qualified Data.Aeson.KeyMap as KM
import qualified Data.ByteString as BS
import qualified Data.ByteString.Char8 as B
import Data.List (isInfixOf)
import Data.Maybe
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import Numeric (readHex)
import Reach.Inputs
import Reach.Test_VerifySchema
import System.Directory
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

list :: Value -> [Value]
list = from

-- | Compile under @--sol@ in the given directory, and read the report if there
-- is one.
run :: FilePath -> [String] -> IO (ExitCode, String, Maybe Value)
run dir args = do
  let cmd = (proc "verumc" $ ["--disable-reporting", "--sol", "--no-smt-cache", "-o", "out"] <> args) {cwd = Just dir}
  (ec, o, e) <- readCreateProcessWithExitCode cmd ""
  let f = dir </> "out" </> "index.main.verify.json"
  there <- doesFileExist f
  r <- if there then either fail (return . Just) =<< eitherDecodeFileStrict f else return Nothing
  forM_ r checkReport
  return (ec, o <> e, r)

verified :: FilePath -> [String] -> IO Value
verified dir args =
  run dir args >>= \case
    (ExitSuccess, _, Just r) -> return r
    (_, out, _) -> fail out

app :: [String] -> [String] -> String
app imports body =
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

-- | Install a package with one file in @src@, and say which commit it is.
package :: FilePath -> FilePath -> String -> IO String
package d name content = do
  let rev = replicate 40 'a'
  let dot = d </> ".reach"
  let pkg = dot </> "rev" </> ("@github.com:u:r:" <> rev)
  mapM_ (createDirectoryIfMissing True) [pkg </> "src", dot </> "bare"]
  forM_ [".gitignore", ".dockerignore"] $ \f -> writeFile (dot </> f) ""
  let repo r = object ["gr_host" .= ("github.com" :: String), "gr_user" .= ("u" :: String), "gr_repo" .= ("r" :: String), "gr_rev" .= (r :: String)]
  encodeFile (dot </> "lock.json") $ object ["lf_vers" .= (1 :: Int), "lf_revs" .= [[repo "main", repo rev]]]
  writeFile (pkg </> "src" </> name) content
  return rev

-- | A Verum program that uses an imported @same@, and one that does not.
verumApp, verumApp' :: [String]
verumApp = verumProtocol "assert(same(x) == x, \"same\")"
verumApp' = verumProtocol ""

verumProtocol :: String -> [String]
verumProtocol body =
  [ "protocol main {"
  , "  setOptions({ connectors: [ETH] })"
  , "  participant A { x: UInt }"
  , "  at A { let x = reveal(interact.x) }"
  , "  A publishes x { " <> body <> " }"
  , "}"
  ]

lib :: String
lib = "'reach 0.1';\nexport const same = (x) => x;\n"

-- | What the report must say about a file of this content
entry :: String -> FilePath -> BS.ByteString -> Value
entry role path b = object ["role" .= role, "path" .= path, "sha256" .= sha256Hex b]

entryOf :: FilePath -> String -> FilePath -> IO Value
entryOf dir role path = entry role path <$> BS.readFile (dir </> path)

unhex :: T.Text -> BS.ByteString
unhex = BS.pack . map (fst . head . readHex . T.unpack) . T.chunksOf 2

spec_inputs :: Spec
spec_inputs = describe "what a report was made from" $ do
  it "gives paths from the program's folder" $ do
    pathFrom "/a/b" "/a/b/c/d.rsh" `shouldBe` "c/d.rsh"
    pathFrom "/a/b" "/a/x/d.sol" `shouldBe` "../x/d.sol"
    pathFrom "/a/b" "/a/bc/d.sol" `shouldBe` "../bc/d.sol"
  it "names a file of a package as an import does" $ do
    packageName "/p/.reach" "/p/.reach/rev/@github.com:u:r:abc/src/x.rsh" `shouldBe` Just "@github.com:u/r#abc:src/x.rsh"
    packageName "/p/.reach" "/p/src/x.rsh" `shouldBe` Nothing
    packageName "/p/.reach" "/p/.reach/rev/x.rsh" `shouldBe` Nothing
  it "refuses a file that changed between two uses" $
    withSystemTempDirectory "inputs" $ \d -> do
      recordInput IR_Import (d </> "x") "one"
      recordInput IR_Import (d </> "x") "one"
      recordInput IR_Import (d </> "x") "two" `shouldThrow` anyIOException
  it "lists the program, its imports and the files of a companion, also those that only solc reads" $
    withSystemTempDirectory "inputs" $ \d -> do
      createDirectory $ d </> "lib"
      -- Names and text outside ASCII, and one file that is imported twice
      writeFile (d </> "lib" </> "é a.rsh") $ lib <> "// ünï\n"
      writeFile (d </> "b.rsh") "'reach 0.1';\nimport { same } from './lib/é a.rsh';\nexport const twice = (x) => same(same(x));\n"
      writeFile (d </> "Math.sol") "pragma solidity ^0.8.0;\nlibrary Math { function id(uint256 x) internal pure returns (uint256) { return x; } }\n"
      writeFile (d </> "C.sol") "pragma solidity ^0.8.0;\nimport './Math.sol';\ncontract C { function f(uint256 x) external pure returns (uint256 y) { y = Math.id(x); assert(y == x); } }\n"
      writeFile (d </> "index.rsh") $
        app
          ["import { same } from './lib/é a.rsh';", "import { twice } from './b.rsh';"]
          [ "  assert(twice(x) == same(x), 'same');"
          , "  const c = new Contract(ContractCode({ ETH: 'C.sol:C' }), {})();"
          , "  const y = remote(c, { f: Fun([UInt], UInt) }).f(x);"
          ]
      r <- verified d ["index.rsh"]
      want <-
        sequence
          [ entryOf d "source" "index.rsh"
          , entryOf d "import" "b.rsh"
          , entryOf d "import" $ "lib" </> "é a.rsh"
          , entryOf d "companion" "C.sol"
          , entryOf d "companion" "Math.sol"
          ]
      list (r .:. "vr_inputs") `shouldBe` want
      -- Every other file in the output folder has its digest in the report.
      let files = list $ r .:. "vr_outputs" .:. "files"
      forM_ files $ \f -> do
        let n = from $ f .:. "file"
        b <- BS.readFile $ d </> "out" </> n
        f .:. "sha256" `shouldBe` toJSON (sha256Hex b)
      there <- listDirectory $ d </> "out"
      length files `shouldBe` length there - 1
  it "names a package by its commit" $
    withSystemTempDirectory "inputs" $ \d -> do
      rev <- package d "x.rsh" lib
      writeFile (d </> "index.rsh") $ app ["import { same } from '@github.com:u/r#main:src/x.rsh';"] ["  assert(same(x) == x);"]
      r <- verified d ["index.rsh"]
      list (r .:. "vr_inputs") `shouldContain` [entry "package" ("@github.com:u/r#" <> rev <> ":src/x.rsh") $ B.pack lib]
  it "takes only Verum with --verum-only, also from packages" $
    withSystemTempDirectory "inputs" $ \d -> do
      let program imp = writeFile (d </> "index.verum") $ unlines $ ["verum 0.1", "import \"" <> imp <> "\" (same)"] <> verumApp
      let refuses imp says = do
            program imp
            (ec, out, mr) <- run d ["--verum-only", "index.verum"]
            (out, ec, isNothing mr) `shouldBe` (out, ExitFailure 1, True)
            forM_ ("error[RP0015]" : "./index.verum:2:" : says) $ \s -> (out, s `isInfixOf` out) `shouldBe` (out, True)
      _ <- package d "x.rsh" lib
      refuses "@github.com:u/r#main:src/x.rsh" ["`@github.com:u/r#main:src/x.rsh`, because"]
      refuses "@github.com:u/r#main" ["`@github.com:u/r#main`, which is the file `index.rsh`"]
      rev <- package d "x.verum" $ unlines $ ["verum 0.1", "pub fn same(n: UInt) -> UInt = n"] <> verumApp'
      program "@github.com:u/r#main:src/x.verum"
      plain <- verified d ["index.verum"]
      only <- verified d ["--verum-only", "index.verum"]
      -- The option is not in the report, and changes nothing in it.
      only `shouldBe` plain
      map (\i -> (from $ i .:. "role", from $ i .:. "path")) (list $ only .:. "vr_inputs")
        `shouldBe` [("source" :: String, "index.verum" :: String), ("package", "@github.com:u/r#" <> rev <> ":src/x.verum")]
      let again = (proc "verumc" ["--reproduce", "out/index.main.verify.json"]) {cwd = Just d}
      (ec, o, e) <- readCreateProcessWithExitCode again ""
      (o <> e, ec) `shouldBe` (o <> e, ExitSuccess)
  it "has the settings that make the bytecode again, and does not depend on the folder" $
    withSystemTempDirectory "inputs" $ \top0 -> do
      top <- canonicalizePath top0
      let d = top </> "here"
      createDirectory d
      createDirectory $ top </> "elsewhere"
      writeFile (d </> "index.rsh") $ app [] []
      r <- verified d ["--verify-timeout", "5000", "index.rsh", "main"]
      let opts = r .:. "vr_options"
      opts .:. "source" `shouldBe` "index.rsh"
      opts .:. "sol" `shouldBe` Bool True
      opts .:. "exports" `shouldBe` toJSON ["main" :: String]
      opts .:. "verifyTimeout" `shouldBe` toJSON (5000 :: Int)
      opts .:. "companionCheck" `shouldBe` "require"
      sol <- TE.decodeUtf8 <$> BS.readFile (d </> "out" </> "index.main.sol")
      let settings = case r .:. "vr_solc" .:. "settings" of
            Object o -> Object $ KM.insert "outputSelection" (object ["*" .= object ["*" .= ["evm.bytecode.object" :: String]]]) o
            _ -> error "no settings"
      let req = object ["language" .= ("Solidity" :: String), "sources" .= object ["x" .= object ["content" .= sol]], "settings" .= settings]
      encodeFile (d </> "req.json") req
      out <- readCreateProcess (shell "solc --standard-json < req.json") {cwd = Just d} ""
      let v = either error id $ eitherDecodeStrict $ B.pack out
      let code = from $ v .:. "contracts" .:. "x" .:. "ReachContract" .:. "evm" .:. "bytecode" .:. "object"
      let code' = r .:. "vr_outputs" .:. "creationCode"
      code' .:. "sha256" `shouldBe` toJSON (sha256Hex $ unhex code)
      -- From another folder: the same inputs and bytecode
      m <- verified (top </> "elsewhere") [d </> "index.rsh"]
      m .:. "vr_inputs" `shouldBe` r .:. "vr_inputs"
      m .:. "vr_outputs" .:. "creationCode" `shouldBe` code'
      m .:. "vr_options" .:. "source" `shouldBe` Null
      m .:. "vr_options" .:. "exports" `shouldBe` Null
  it "says what failed to verify, and that nothing was compiled" $
    withSystemTempDirectory "inputs" $ \d -> do
      writeFile (d </> "index.rsh") $ app [] ["  assert(x == 0);"]
      (ec, _, mr) <- run d ["index.rsh"]
      ec `shouldBe` ExitFailure 1
      let r = fromJust mr
      e <- entryOf d "source" "index.rsh"
      list (r .:. "vr_inputs") `shouldBe` [e]
      (r .:. "vr_verified", r .:. "vr_solc", r .:. "vr_outputs") `shouldBe` (Bool False, Null, Null)
  it "refuses a program that is not UTF-8, and makes no report" $
    withSystemTempDirectory "inputs" $ \d -> do
      BS.writeFile (d </> "index.rsh") $ B.pack (app [] []) <> "// \xff\n"
      (ec, out, mr) <- run d ["index.rsh"]
      (ec, isNothing mr) `shouldBe` (ExitFailure 1, True)
      out `shouldSatisfy` isInfixOf "not valid UTF-8"
