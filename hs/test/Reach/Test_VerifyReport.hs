module Reach.Test_VerifyReport
  ( spec_verifyReportShape
  , spec_solCommandLine
  )
where

import Data.Aeson (Value, object, toJSON, (.=))
import Reach.BuildInfo
import Reach.CommandLine
import Reach.Inputs
import Reach.StuckFunds
import Reach.Test_VerifySchema
import Reach.Verify.Vacuity (Vacuous (..))
import Reach.VerifyReport
import Reach.Version (versionStr)
import System.Environment (withArgs)
import Test.Hspec

-- | Something of the form of a digest
digest :: Char -> String
digest = replicate 64

identity :: RunIdentity
identity =
  RunIdentity
    { ri_inputs = [InputFile {if_path = "x.rsh", if_sha256 = digest 'a', if_role = IR_Source}]
    , ri_options =
        RunOptions
          { ro_source = Just "d/x.rsh"
          , ro_sol = True
          , ro_exports = Just ["main"]
          , ro_verifyTimeout = 1000
          , ro_verifyFailOnce = False
          , ro_companionCheck = "require"
          , ro_companionNoSolver = False
          , ro_allowOversized = False
          , ro_threads = 4
          }
    , ri_solc = Just $ SolcUse "0.8.26+commit.8a97fa7a" $ object ["viaIR" .= True]
    , ri_outputs = Just $ Outputs [OutputFile "x.main.sol" (digest 'b')] (digest 'c')
    }

-- The verify.json field names are a public interface consumed by CI
-- pipelines; this spec locks them.
spec_verifyReportShape :: Spec
spec_verifyReportShape = describe "VerifyReport JSON shape" $ do
  it "serializes with stable field names" $ do
    let acc0 = emptyVerifyReportAccum {vra_succ = 5, vra_fail = 1, vra_time = 0, vra_reps = 2}
    let acc1 = vraAddMode "generic connector: ALL participants are honest" acc0
    let f =
          VerifyFailure
            { vf_mode = "ALL participants are honest"
            , vf_theorem = "assert"
            , vf_msg = Just "x is small"
            , vf_at = "./x.rsh:14:9:application"
            , vf_timeout = False
            , vf_witness = "Verification failed: ..."
            }
    let acc2 = vraAddFailure f acc1
    let ba =
          BoundaryAssumption
            { ba_at = "./x.rsh:20:11:application"
            , ba_kind = "remote"
            , ba_callee = "f"
            , ba_assumed = "havoc: UInt"
            }
    -- adding the same assumption twice must deduplicate
    let acc = vraAddAssumption ba $ vraAddAssumption ba acc2
    let smr =
          SolModuleReport
            { smr_path = "vault.sol"
            , smr_contract = "Vault"
            , smr_solcVersion = "0.8.26"
            , smr_evmVersion = Just "paris"
            , smr_artifact = Just "x.main.companion.Vault.sol"
            , smr_properties =
                [ SolPropertyResult
                    { spr_target = "Assertion violation"
                    , spr_status = "proven"
                    , spr_at = "vault.sol:9:5"
                    , spr_counterexample = Nothing
                    }
                ]
            , smr_srcAbs = "/abs/vault.sol"
            , smr_sources = []
            }
    let ob st by =
          Obligation
            { ob_kind = "assert"
            , ob_message = Just "x is small"
            , ob_at = Just "./x.rsh:14:9:application"
            , ob_mode = Just "generic connector: ALL participants are honest"
            , ob_status = st
            , ob_by = by
            }
    let dropped = Obligation "assert" Nothing Nothing Nothing CS_Proved SB_Simplification
    let na = BoundaryAssumption "./x.rsh:16:5:application" "networkPayment" "network" "no overflow"
    -- Applied from the last to the first
    let accObs =
          foldr
            ($)
            acc
            [ vraAddObligation 2 dropped
            , vraAddObligation 1 $ ob CS_Proved SB_WeakerMode
            , vraAddObligation 1 $ ob CS_Failed SB_Solver
            , vraAddObligation 1 $ ob CS_Proved SB_WeakerMode
            , vraAddObligation 1 $ ob CS_Proved SB_Cache
            , vraAddNetworkAssumption na
            , vraAddNetworkAssumption na
            ]
    let acc' =
          accObs
            { vra_solver = Just $ SolverInfo {si_name = "z3", si_version = "4.12.5"}
            , vra_queries = Just $ digest 'd'
            , vra_cacheEnabled = True
            , vra_cacheHits = 3
            , vra_cacheMisses = 1
            , vra_stuckFunds =
                Just
                  [ stuckJson (const "x.rsh:9:3") $ StuckFunds Nothing (Just "Seller") True [mempty]
                  , stuckJson (const "x.rsh:9:3") $ StuckFunds (Just "gold") Nothing False [mempty]
                  ]
            , vra_vacuous =
                Just
                  [ vacuousJson (const "x.rsh:7:3") $ Vacuous mempty (Just "b") "enforce" "generic connector: NO participants are honest" False
                  , vacuousJson (const "x.rsh:8:3") $ Vacuous mempty Nothing "assume" "generic connector: ALL participants are honest" True
                  ]
            , vra_vacuousUndecided = Just 2
            }
    let vr = mkVerifyReport identity "x.rsh" "main" (Just "market") [DeployedApp "kid" [("w.bin", "")], DeployedApp "baby" []] False True [smr] acc'
    let claim :: String -> String -> Int -> Value
        claim st by n =
          object
            [ "kind" .= ("assert" :: String)
            , "message" .= ("x is small" :: String)
            , "at" .= ("./x.rsh:14:9:application" :: String)
            , "mode" .= ("generic connector: ALL participants are honest" :: String)
            , "status" .= st
            , "by" .= by
            , "count" .= n
            ]
    let expected :: Value
        expected =
          object
            [ "vr_schemaVersion" .= ("1.0" :: String)
            , "vr_source" .= ("x.rsh" :: String)
            , "vr_app" .= ("main" :: String)
            , "vr_deployedBy" .= ("market" :: String)
            , "vr_deploys"
                .= [ object ["app" .= ("kid" :: String), "unproven" .= [object ["path" .= ("w.bin" :: String), "contract" .= ("" :: String)]]]
                   , object ["app" .= ("baby" :: String), "unproven" .= ([] :: [Value])]
                   ]
            , "vr_verified" .= False
            , "vr_verifyArithmetic" .= True
            , "vr_theoremCount" .= (6 :: Int)
            , "vr_succeeded" .= (5 :: Int)
            , "vr_failed" .= (1 :: Int)
            , "vr_timedOut" .= (0 :: Int)
            , "vr_omittedRepeats" .= (2 :: Int)
            , "vr_modes"
                .= [ object
                       [ "vmr_mode" .= ("generic connector: ALL participants are honest" :: String)
                       , "vmr_failures" .= (1 :: Int)
                       ]
                   ]
            , "vr_failures"
                .= [ object
                       [ "vf_mode" .= ("ALL participants are honest" :: String)
                       , "vf_theorem" .= ("assert" :: String)
                       , "vf_msg" .= ("x is small" :: String)
                       , "vf_at" .= ("./x.rsh:14:9:application" :: String)
                       , "vf_timeout" .= False
                       , "vf_witness" .= ("Verification failed: ..." :: String)
                       ]
                   ]
            , "vr_solidity"
                .= [ object
                       [ "smr_path" .= ("vault.sol" :: String)
                       , "smr_contract" .= ("Vault" :: String)
                       , "smr_solcVersion" .= ("0.8.26" :: String)
                       , "smr_evmVersion" .= ("paris" :: String)
                       , "smr_artifact" .= ("x.main.companion.Vault.sol" :: String)
                       , "smr_properties"
                           .= [ object
                                  [ "spr_target" .= ("Assertion violation" :: String)
                                  , "spr_status" .= ("proven" :: String)
                                  , "spr_at" .= ("vault.sol:9:5" :: String)
                                  , "spr_counterexample" .= (Nothing :: Maybe String)
                                  ]
                              ]
                       ]
                   ]
            , "vr_assumptions"
                .= [ object
                       [ "ba_at" .= ("./x.rsh:20:11:application" :: String)
                       , "ba_kind" .= ("remote" :: String)
                       , "ba_callee" .= ("f" :: String)
                       , "ba_assumed" .= ("havoc: UInt" :: String)
                       ]
                   ]
            , "vr_networkAssumptions"
                .= [ object
                       [ "ba_at" .= ("./x.rsh:16:5:application" :: String)
                       , "ba_kind" .= ("networkPayment" :: String)
                       , "ba_callee" .= ("network" :: String)
                       , "ba_assumed" .= ("no overflow" :: String)
                       ]
                   ]
            , "vr_obligations"
                .= [ claim "proved" "cache" 1
                   , -- the first of these came before the failure
                     claim "proved" "weaker-mode" 2
                   , claim "failed" "solver" 1
                   , object
                       [ "kind" .= ("assert" :: String)
                       , "message" .= (Nothing :: Maybe String)
                       , "at" .= (Nothing :: Maybe String)
                       , "mode" .= (Nothing :: Maybe String)
                       , "status" .= ("proved" :: String)
                       , "by" .= ("simplification" :: String)
                       , "count" .= (2 :: Int)
                       ]
                   ]
            , "vr_queries" .= object ["sha256" .= digest 'd']
            , "vr_compiler"
                .= object
                  [ "name" .= ("reachc" :: String)
                  , "version" .= versionStr
                  , "commit" .= buildCommit
                  ]
            , "vr_solver"
                .= object
                  [ "name" .= ("z3" :: String)
                  , "version" .= ("4.12.5" :: String)
                  ]
            , "vr_cache"
                .= object
                  [ "enabled" .= True
                  , "hits" .= (3 :: Int)
                  , "misses" .= (1 :: Int)
                  ]
            , "vr_stuckFunds"
                .= [ object
                       [ "sf_currency" .= ("network" :: String)
                       , "sf_needs" .= ("Seller" :: String)
                       , "sf_onlyPayer" .= True
                       , "sf_at" .= ["x.rsh:9:3" :: String]
                       ]
                   , object
                       [ "sf_currency" .= ("gold" :: String)
                       , "sf_needs" .= (Nothing :: Maybe String)
                       , "sf_onlyPayer" .= False
                       , "sf_at" .= ["x.rsh:9:3" :: String]
                       ]
                   ]
            , "vr_vacuous"
                .= [ object
                       [ "at" .= ("x.rsh:7:3" :: String)
                       , "label" .= ("b" :: String)
                       , "cause" .= ("enforce" :: String)
                       , "mode" .= ("generic connector: NO participants are honest" :: String)
                       ]
                   , object
                       [ "at" .= ("x.rsh:8:3" :: String)
                       , "label" .= (Nothing :: Maybe String)
                       , "cause" .= ("assume" :: String)
                       , "mode" .= ("generic connector: ALL participants are honest" :: String)
                       ]
                   ]
            , "vr_vacuousUndecided" .= (2 :: Int)
            , "vr_inputs"
                .= [ object
                       [ "path" .= ("x.rsh" :: String)
                       , "sha256" .= digest 'a'
                       , "role" .= ("source" :: String)
                       ]
                   ]
            , "vr_options"
                .= object
                  [ "source" .= ("d/x.rsh" :: String)
                  , "sol" .= True
                  , "exports" .= ["main" :: String]
                  , "verifyTimeout" .= (1000 :: Int)
                  , "verifyFailOnce" .= False
                  , "companionCheck" .= ("require" :: String)
                  , "companionNoSolver" .= False
                  , "allowOversized" .= False
                  , "threads" .= (4 :: Int)
                  ]
            , "vr_solc"
                .= object
                  [ "version" .= ("0.8.26+commit.8a97fa7a" :: String)
                  , "settings" .= object ["viaIR" .= True]
                  ]
            , "vr_outputs"
                .= object
                  [ "files" .= [object ["file" .= ("x.main.sol" :: String), "sha256" .= digest 'b']]
                  , "creationCode" .= object ["sha256" .= digest 'c']
                  ]
            ]
    toJSON vr `shouldBe` expected
    checkReport $ toJSON vr
  it "says so when no solver ran and the cache was off" $ do
    let vr = mkVerifyReport identity "x.rsh" "main" (Just "market") [DeployedApp "kid" [("w.bin", "")], DeployedApp "baby" []] False True [] emptyVerifyReportAccum
    vr_solver vr `shouldBe` Nothing
    -- Not analyzed, which is not the same as nothing found
    vr_stuckFunds vr `shouldBe` Nothing
    vr_vacuous vr `shouldBe` Nothing
    vr_vacuousUndecided vr `shouldBe` Nothing
    checkReport $ toJSON vr
    toJSON (vr_cache vr) `shouldBe` object ["enabled" .= False, "hits" .= (0 :: Int), "misses" .= (0 :: Int)]

spec_solCommandLine :: Spec
spec_solCommandLine = describe "reachc --sol flag" $ do
  it "sets co_solOnly and composes with --intermediate-files" $ do
    cta <- withArgs ["--sol", "--intermediate-files", "x.rsh"] $ getCompilerArgs "test"
    let co = cta_co cta
    co_solOnly co `shouldBe` True
    co_intermediateFiles co `shouldBe` True
    co_source co `shouldBe` "x.rsh"
  it "defaults to off" $ do
    cta <- withArgs ["x.rsh"] $ getCompilerArgs "test"
    co_solOnly (cta_co cta) `shouldBe` False
    co_verifyReport (cta_co cta) `shouldBe` False
    co_companionCheck (cta_co cta) `shouldBe` Nothing
    co_companionNoSolver (cta_co cta) `shouldBe` False
    co_noSmtCache (cta_co cta) `shouldBe` False
  it "parses --allow-oversized" $ do
    off <- withArgs ["--sol", "x.rsh"] $ getCompilerArgs "test"
    co_allowOversized (cta_co off) `shouldBe` False
    on <- withArgs ["--sol", "--allow-oversized", "x.rsh"] $ getCompilerArgs "test"
    co_allowOversized (cta_co on) `shouldBe` True
  it "parses --algo-strict" $ do
    off <- withArgs ["x.rsh"] $ getCompilerArgs "test"
    co_algoStrict (cta_co off) `shouldBe` False
    on <- withArgs ["--algo-strict", "x.rsh"] $ getCompilerArgs "test"
    co_algoStrict (cta_co on) `shouldBe` True
  it "parses --verum-only" $ do
    off <- withArgs ["--sol", "x.verum"] $ getCompilerArgs "test"
    co_verumOnly (cta_co off) `shouldBe` False
    on <- withArgs ["--sol", "--verum-only", "x.verum"] $ getCompilerArgs "test"
    co_verumOnly (cta_co on) `shouldBe` True
  it "parses --no-smt-cache" $ do
    cta <- withArgs ["--sol", "--no-smt-cache", "x.rsh"] $ getCompilerArgs "test"
    co_noSmtCache (cta_co cta) `shouldBe` True
  it "parses --companion-check" $ do
    cta <- withArgs ["--sol", "--companion-check", "warn", "x.rsh"] $ getCompilerArgs "test"
    co_companionCheck (cta_co cta) `shouldBe` Just "warn"
