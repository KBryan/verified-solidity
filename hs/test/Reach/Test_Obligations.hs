{-# LANGUAGE OverloadedStrings #-}

module Reach.Test_Obligations
  ( spec_obligations
  )
where

import Control.Monad
import Data.Aeson
import qualified Data.Aeson.Key as K
import qualified Data.Aeson.KeyMap as KM
import Data.List (sort)
import Data.Maybe
import Reach.Test_VerifySchema
import System.Directory
import System.FilePath
import System.IO.Temp
import System.Process
import Test.Hspec

(.:.) :: Value -> String -> Value
v .:. k = case v of
  Object o -> fromMaybe (error $ "no field " <> k) $ KM.lookup (K.fromString k) o
  _ -> error $ "not an object, at " <> k

list :: Value -> [Value]
list v = case fromJSON v of
  Success x -> x
  Error e -> error e

-- | Compile in the given folder, and read the report.
report :: FilePath -> [String] -> [String] -> IO Value
report dir args ls = do
  createDirectoryIfMissing True dir
  writeFile (dir </> "index.rsh") $ unlines ls
  let cmd = proc "reachc" $ ["--disable-reporting", "--sol", "--no-smt-cache", "-o", "out"] <> args <> ["index.rsh"]
  (_, out, err) <- readCreateProcessWithExitCode (cmd {cwd = Just dir}) ""
  let f = dir </> "out" </> "index.main.verify.json"
  there <- doesFileExist f
  unless there $ fail $ out <> err
  r <- either fail return =<< eitherDecodeFileStrict f
  checkReport r
  return r

-- | The body starts at line 9.
app :: [String] -> [String]
app body =
  [ "'reach 0.1';"
  , "export const main = Reach.App(() => {"
  , "  const A = Participant('A', { x: UInt, s: UInt });"
  , "  const B = Participant('B', {});"
  , "  init();"
  , "  A.only(() => { const _s = interact.s; const _x = interact.x; const x = declassify(_x); });"
  , "  A.publish(x);"
  , "  commit();"
  ]
    <> body
    <> ["  exit();", "});"]

-- | The claims with this message: status, what settled it, mode, count and place
about :: String -> Value -> [(Value, Value, Value, Value, Value)]
about msg r =
  [ (o .:. "status", o .:. "by", o .:. "mode", o .:. "count", o .:. "at")
  | o <- list $ r .:. "vr_obligations"
  , o .:. "message" == toJSON msg
  ]

honest, nobody :: Value
honest = "generic connector: ALL participants are honest"
nobody = "generic connector: NO participants are honest"

spec_obligations :: Spec
spec_obligations = describe "the claims in a report" $ do
  it "say how each ended, what settled it, and where it is" $
    withSystemTempDirectory "claims" $ \d -> do
      r <-
        report d [] $
          app
            [ "  assert(x > 5 || x < 9, 'true for ünï');"
            , "  assert(x == 7, 'false for all');"
            , "  B.publish();"
            , "  commit();"
            , "  unknowable(B, A(_s), 'secret');"
            , "  unknowable(B, A(_x), 'public');"
            , "  assert(1 < 2, 'folded');"
            ]
      about "true for ünï" r
        `shouldBe` [ ("proved", "solver", nobody, Number 1, "./index.rsh:9:9:application")
                   , ("proved", "weaker-mode", honest, Number 1, "./index.rsh:9:9:application")
                   ]
      -- A failure is not passed on: it was asked again with everybody honest.
      sort [show (s, b, m) | (s, b, m, _, _) <- about "false for all" r]
        `shouldBe` sort [show (s, b, m) | (s, b, m) <- [("failed", "solver", honest), ("failed", "solver", nobody)] :: [(Value, Value, Value)]]
      [(s, b, m) | (s, b, m, _, _) <- about "secret" r] `shouldBe` [("proved", "knowledge", Null)]
      [(s, b, m) | (s, b, m, _, _) <- about "public" r] `shouldBe` [("failed", "knowledge", Null)]
      -- It is counted, but only as one that the compiler found to be true.
      about "folded" r `shouldBe` []
      [o .:. "at" | o <- list $ r .:. "vr_obligations", o .:. "by" == "simplification"] `shouldBe` [Null]
  it "list payments of the network token apart from those of others" $
    withSystemTempDirectory "claims" $ \d -> do
      r <-
        report d [] $
          app
            [ "  A.only(() => { const t = declassify(interact.x); });"
            , "  A.pay(x);"
            , "  transfer(x).to(A);"
            , "  commit();"
            ]
      [(a .:. "ba_at", a .:. "ba_kind") | a <- list $ r .:. "vr_networkAssumptions"]
        `shouldBe` [("./index.rsh:10:5:dot", "networkPayment")]
      r .:. "vr_assumptions" `shouldBe` toJSON ([] :: [Value])
      none <- report d [] $ app []
      none .:. "vr_networkAssumptions" `shouldBe` toJSON ([] :: [Value])
  it "have a digest of what was asked, which only the claims change" $
    withSystemTempDirectory "claims" $ \top -> do
      let program c = app ["  assert(" <> c <> ", 'the same');"]
      let ask dir args c = (.:. "vr_queries") <$> report (top </> dir) args (program c)
      q <- ask "a" [] "x > 5 || x < 9"
      ask "a" [] "x > 5 || x < 9" `shouldReturn` q
      ask "another" ["--verify-timeout", "5000"] "x > 5 || x < 9" `shouldReturn` q
      ask "a" ["+RTS", "-N1", "-RTS"] "x > 5 || x < 9" `shouldReturn` q
      -- The message and the place are the same, but not the claim.
      r <- report (top </> "a") [] $ program "x > 5 || x < 9"
      w <- report (top </> "a") [] $ program "x > 5 || x < 8"
      length (about "the same" r) `shouldBe` 2
      about "the same" w `shouldBe` about "the same" r
      w .:. "vr_queries" `shouldNotBe` q
