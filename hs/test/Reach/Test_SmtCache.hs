module Reach.Test_SmtCache
  ( spec_smtCache
  )
where

import Control.Monad
import Data.Aeson
import qualified Data.Aeson.Key as K
import qualified Data.Aeson.KeyMap as KM
import qualified Data.ByteString as B
import Data.List (delete, nub, sort)
import Data.Maybe
import Reach.Test_VerifySchema
import System.Directory
import System.Environment
import System.Exit
import System.FilePath
import System.IO.Temp
import System.Process
import Test.Hspec

good, bad :: FilePath
good = "../examples/verum/merchant-treasury/index.verum"
bad = "../examples/verum/merchant-treasury/rejected-overspend.verum"

data Run = Run
  { r_exit :: ExitCode
  , r_verified :: Bool
  , r_enabled :: Bool
  , r_hits :: Int
  , r_misses :: Int
  , r_solver :: Value
  , r_sol :: Bool
  , r_queries :: Value
  , -- | What settled the claims, without repeats
    r_by :: [String]
  }
  deriving (Eq, Show)

-- | The cache is consulted only for queries that Z3's quick attempt leaves
-- undecided, which is none of them in a small program. This `z3` answers
-- `unknown` to each quick attempt (the one with the 1000 ms limit) and passes
-- everything else to the real one, so every query consults the cache. It stops
-- at `(exit)`, or the compiler would wait for it forever.
withSlowSolver :: (FilePath -> IO a) -> IO a
withSlowSolver f = do
  real <- maybe (fail "z3 is not on PATH") return =<< findExecutable "z3"
  withSystemTempDirectory "bin" $ \d -> do
    let z3 = d </> "z3"
    writeFile z3 $
      unlines
        [ "#!/bin/sh"
        , "while IFS= read -r l; do"
        , "  case \"$l\" in"
        , "    *try-for*' 1000 '*) echo '(echo \"unknown\")' ;;"
        , "    '(exit'*) printf '%s\\n' \"$l\"; break ;;"
        , "    *) printf '%s\\n' \"$l\" ;;"
        , "  esac"
        , "done | '" <> real <> "' \"$@\""
        ]
    p <- getPermissions z3
    setPermissions z3 $ setOwnerExecutable True p
    f d

-- | Compile under @--sol@ with the slow solver and the given shared cache.
run :: FilePath -> FilePath -> [String] -> FilePath -> IO Run
run bin cache args src =
  withSystemTempDirectory "smtcache" $ \tmp -> do
    env0 <- getEnvironment
    path <- getEnv "PATH"
    let env' = [("PATH", bin <> ":" <> path), ("REACH_SMT_CACHE", cache)]
    let out = tmp </> "build"
    let dot = tmp </> ".reach"
    (r_exit, _, _) <-
      flip readCreateProcessWithExitCode "" $
        (proc "reachc" $ ["--disable-reporting", "--sol", "-o", out, "--dir-dot-reach", dot] <> args <> [src])
          { env = Just $ env' <> filter ((`notElem` map fst env') . fst) env0
          }
    -- The program's own cache is not used in place of the shared one.
    doesPathExist (dot </> "smt-cache") `shouldReturn` False
    let base = out </> takeBaseName src <> ".main"
    v <- either fail return =<< eitherDecodeFileStrict (base <> ".verify.json")
    checkReport v
    r_sol <- doesFileExist $ base <> ".sol"
    let c = v .:. "vr_cache"
    return $
      Run
        { r_verified = from $ v .:. "vr_verified"
        , r_enabled = from $ c .:. "enabled"
        , r_hits = from $ c .:. "hits"
        , r_misses = from $ c .:. "misses"
        , r_solver = v .:. "vr_solver"
        , r_queries = v .:. "vr_queries"
        , r_by = nub $ sort $ map (from . (.:. "by")) (from $ v .:. "vr_obligations" :: [Value])
        , ..
        }
  where
    from :: FromJSON a => Value -> a
    from v = case fromJSON v of
      Success x -> x
      Error e -> error e

(.:.) :: Value -> String -> Value
v .:. k = case v of
  Object o -> fromMaybe (error $ "no field " <> k) $ KM.lookup (K.fromString k) o
  _ -> error $ "not an object, at " <> k

entries :: FilePath -> IO [(FilePath, B.ByteString)]
entries d = do
  fs <- sort <$> listDirectory d
  forM fs $ \f -> (,) f <$> B.readFile (d </> f)

spec_smtCache :: Spec
spec_smtCache = describe "the solver cache" $ do
  it "reports misses when cold, hits when warm, and the solver that ran" $
    withSlowSolver $ \bin -> withSystemTempDirectory "cache" $ \cache -> do
      cold <- run bin cache [] good
      (r_exit cold, r_verified cold, r_enabled cold) `shouldBe` (ExitSuccess, True, True)
      r_misses cold `shouldSatisfy` (> 0)
      n <- length <$> entries cache
      -- One entry for each distinct query
      n `shouldSatisfy` (\x -> x > 0 && x <= r_misses cold)
      warm <- run bin cache [] good
      r_by cold `shouldContain` ["solver"]
      -- What was asked is the same, and the report says who answered.
      warm `shouldBe` cold {r_hits = r_hits cold + r_misses cold, r_misses = 0, r_by = sort $ "cache" : delete "solver" (delete "cache" $ r_by cold)}
      ver <- readProcess "z3" ["--version"] ""
      r_solver warm `shouldBe` object ["name" .= ("z3" :: String), "version" .= (words ver !! 2)]
  it "is neither read nor written with --no-smt-cache" $
    withSlowSolver $ \bin -> withSystemTempDirectory "cache" $ \tmp -> do
      let off r = (r_exit r, r_verified r, r_enabled r, r_hits r, r_misses r)
      -- Not even the directory is made.
      fresh <- run bin (tmp </> "none") ["--no-smt-cache"] good
      off fresh `shouldBe` (ExitSuccess, True, False, 0, 0)
      doesPathExist (tmp </> "none") `shouldReturn` False
      let cache = tmp </> "warm"
      void $ run bin cache [] good
      saved <- entries cache
      again <- run bin cache ["--no-smt-cache"] good
      off again `shouldBe` (ExitSuccess, True, False, 0, 0)
      r_by again `shouldNotContain` ["cache"]
      entries cache `shouldReturn` saved
  it "is trusted by default, so --no-smt-cache is what rejects a planted answer" $
    withSlowSolver $ \bin -> withSystemTempDirectory "cache" $ \tmp -> do
      -- Every claim of the good program is proved, so its entries all say
      -- `unsat`, in the same bytes.
      void $ run bin (tmp </> "good") [] good
      proved <- nub . map snd <$> entries (tmp </> "good")
      length proved `shouldBe` 1
      let cache = tmp </> "bad"
      honest <- run bin cache [] bad
      (r_exit honest, r_verified honest, r_sol honest) `shouldBe` (ExitFailure 1, False, False)
      -- Plant `unsat` for the claims that failed.
      es <- entries cache
      let failed = [f | (f, b) <- es, [b] /= proved]
      length failed `shouldSatisfy` (> 0)
      forM_ failed $ \f -> B.writeFile (cache </> f) $ head proved
      planted <- entries cache
      fooled <- run bin cache [] bad
      (r_exit fooled, r_verified fooled, r_sol fooled) `shouldBe` (ExitSuccess, True, True)
      r_hits fooled `shouldSatisfy` (> 0)
      r_by fooled `shouldContain` ["cache"]
      safe <- run bin cache ["--no-smt-cache"] bad
      (r_exit safe, r_verified safe, r_sol safe) `shouldBe` (ExitFailure 1, False, False)
      (r_enabled safe, r_hits safe, r_misses safe) `shouldBe` (False, 0, 0)
      entries cache `shouldReturn` planted
  it "counts an entry it cannot read as a miss, and replaces it" $
    withSlowSolver $ \bin -> withSystemTempDirectory "cache" $ \cache -> do
      cold <- run bin cache [] good
      saved <- entries cache
      let (f, _) = head saved
      B.writeFile (cache </> f) "not an entry"
      r <- run bin cache [] good
      (r_exit r, r_verified r) `shouldBe` (ExitSuccess, True)
      r_misses r `shouldBe` 1
      r_hits r `shouldBe` r_hits cold + r_misses cold - 1
      entries cache `shouldReturn` saved
