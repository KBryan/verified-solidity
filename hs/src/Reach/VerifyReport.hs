module Reach.VerifyReport
  ( VerifyReport (..)
  , VerifyModeResult (..)
  , VerifyFailure (..)
  , SolPropertyResult (..)
  , EvmVersion
  , SolModuleReport (..)
  , DeployedApp (..)
  , unprovenCompanions
  , BoundaryAssumption (..)
  , ClaimStatus (..)
  , SettledBy (..)
  , Obligation (..)
  , SolverInfo (..)
  , CacheUse (..)
  , RunOptions (..)
  , SolcUse (..)
  , OutputFile (..)
  , Outputs (..)
  , RunIdentity (..)
  , VerifyReportAccum (..)
  , emptyVerifyReportAccum
  , vraAddMode
  , vraAddFailure
  , vraAddAssumption
  , vraAddNetworkAssumption
  , vraAddObligation
  , stuckJson
  , vacuousJson
  , reportSchemaVersion
  , mkVerifyReport
  , writeVerifyReport
  )
where

import Data.Aeson
import Data.Aeson.Encode.Pretty
import qualified Data.ByteString.Lazy as BL
import Data.List (sortOn)
import qualified Data.Map.Strict as M
import qualified Data.Text as T
import Reach.AST.Base (SrcLoc)
import Reach.BuildInfo
import Reach.Inputs
import Reach.OutputUtil
import Reach.StuckFunds
import Reach.Verify.Vacuity (Vacuous (..))

-- The shape of these records is a public interface: CI pipelines consume the
-- emitted verify.json, so field names must stay stable. Adding a field keeps
-- the version; renaming, removing or changing the meaning of one does not.
--
-- docs/src/guide/verified-solidity/verify.schema.json describes each field, and
-- the tests refuse a report with one that it lacks. A field that is added after
-- the first release with version 1.0 must not be `required` there, because older
-- reports of the same version do not have it.
reportSchemaVersion :: T.Text
reportSchemaVersion = "1.0"

-- The name that solc has for a version of the EVM, such as `paris`
type EvmVersion = T.Text

data VerifyFailure = VerifyFailure
  { vf_mode :: T.Text
  , vf_theorem :: T.Text
  , vf_msg :: Maybe T.Text
  , vf_at :: T.Text
  , vf_timeout :: Bool
  , vf_witness :: T.Text
  }
  deriving (Eq, Show)

instance ToJSON VerifyFailure where
  toJSON (VerifyFailure {..}) =
    object
      [ "vf_mode" .= vf_mode
      , "vf_theorem" .= vf_theorem
      , "vf_msg" .= vf_msg
      , "vf_at" .= vf_at
      , "vf_timeout" .= vf_timeout
      , "vf_witness" .= vf_witness
      ]

data VerifyModeResult = VerifyModeResult
  { vmr_mode :: T.Text
  , vmr_failures :: Int
  }
  deriving (Eq, Show)

instance ToJSON VerifyModeResult where
  toJSON (VerifyModeResult {..}) =
    object
      [ "vmr_mode" .= vmr_mode
      , "vmr_failures" .= vmr_failures
      ]

-- One SMTChecker target result for a companion Solidity module.
-- spr_status is one of: proven, violated, unknown, skipped, opaque-bytecode.
data SolPropertyResult = SolPropertyResult
  { spr_target :: T.Text
  , spr_status :: T.Text
  , spr_at :: T.Text
  , spr_counterexample :: Maybe T.Text
  }
  deriving (Eq, Ord, Show)

instance ToJSON SolPropertyResult where
  toJSON (SolPropertyResult {..}) =
    object
      [ "spr_target" .= spr_target
      , "spr_status" .= spr_status
      , "spr_at" .= spr_at
      , "spr_counterexample" .= spr_counterexample
      ]

-- One companion Solidity module (a `ContractCode` ETH source) and the
-- SMTChecker results for it. smr_srcAbs and smr_sources are bookkeeping for
-- artifact copying and are deliberately not serialized.
data SolModuleReport = SolModuleReport
  { smr_path :: T.Text
  , smr_contract :: T.Text
  , smr_solcVersion :: T.Text
  , -- Nothing (null) if it is bytecode, which can be for any
    smr_evmVersion :: Maybe EvmVersion
  , smr_artifact :: Maybe T.Text
  , smr_properties :: [SolPropertyResult]
  , smr_srcAbs :: FilePath
  , -- Each file that it was compiled from, as solc names it, with its digest. The
    -- companion's own file has no name here. It is empty for bytecode.
    smr_sources :: [(FilePath, String)]
  }
  deriving (Eq, Show)

instance ToJSON SolModuleReport where
  toJSON (SolModuleReport {..}) =
    object
      [ "smr_path" .= smr_path
      , "smr_contract" .= smr_contract
      , "smr_solcVersion" .= smr_solcVersion
      , "smr_evmVersion" .= smr_evmVersion
      , "smr_artifact" .= smr_artifact
      , "smr_properties" .= smr_properties
      ]

-- An app that the program deploys, itself or through another one, and the
-- companions of that app that are not proven: the path and the contract of each.
data DeployedApp = DeployedApp
  { da_app :: T.Text
  , da_unproven :: [(T.Text, T.Text)]
  }
  deriving (Eq, Show)

instance ToJSON DeployedApp where
  toJSON (DeployedApp {..}) =
    object
      [ "app" .= da_app
      , "unproven" .= [object ["path" .= p, "contract" .= c] | (p, c) <- da_unproven]
      ]

-- Only `proven` is a proof, and a companion without results has none.
unprovenCompanions :: [SolModuleReport] -> [(T.Text, T.Text)]
unprovenCompanions smrs =
  [ (smr_path, smr_contract)
  | SolModuleReport {..} <- smrs
  , null smr_properties || any ((/= "proven") . spr_status) smr_properties
  ]

-- A place where the proofs rely on another contract. For the kinds remote,
-- contractNew, contractFromAddress and evmRead, the verifier treats its
-- behavior as unconstrained (havoc). For tokenPayment, it assumes that a payment of a
-- non-network token does not overflow this contract's balance of it.
data BoundaryAssumption = BoundaryAssumption
  { ba_at :: T.Text
  , ba_kind :: T.Text
  , ba_callee :: T.Text
  , ba_assumed :: T.Text
  }
  deriving (Eq, Ord, Show)

instance ToJSON BoundaryAssumption where
  toJSON (BoundaryAssumption {..}) =
    object
      [ "ba_at" .= ba_at
      , "ba_kind" .= ba_kind
      , "ba_callee" .= ba_callee
      , "ba_assumed" .= ba_assumed
      ]

-- How a claim ended. A solver that gives up leaves it undecided, which is
-- never the same as proved.
data ClaimStatus = CS_Proved | CS_Failed | CS_Undecided
  deriving (Eq, Ord, Show)

instance ToJSON ClaimStatus where
  toJSON = \case
    CS_Proved -> "proved"
    CS_Failed -> "failed"
    CS_Undecided -> "undecided"

-- What settled a claim, or gave up on it.
data SettledBy
  = -- | The SMT solver, in this run
    SB_Solver
  | -- | An answer that the solver gave in an earlier run
    SB_Cache
  | -- | It was proved with nobody honest, so it also holds with everybody honest
    SB_WeakerMode
  | -- | The verifier's own search of who can learn what, for `unknowable`
    SB_Knowledge
  | -- | The compiler found it to be true, so nothing had to prove it
    SB_Simplification
  deriving (Eq, Ord, Show)

instance ToJSON SettledBy where
  toJSON = \case
    SB_Solver -> "solver"
    SB_Cache -> "cache"
    SB_WeakerMode -> "weaker-mode"
    SB_Knowledge -> "knowledge"
    SB_Simplification -> "simplification"

-- A claim that was counted. Claims that agree in all of this are one entry.
data Obligation = Obligation
  { ob_kind :: T.Text
  , ob_message :: Maybe T.Text
  , -- Nothing (null) if the compiler did not keep the place
    ob_at :: Maybe T.Text
  , -- Nothing (null) if who is honest does not matter to it
    ob_mode :: Maybe T.Text
  , ob_status :: ClaimStatus
  , ob_by :: SettledBy
  }
  deriving (Eq, Ord, Show)

obligationJson :: (Obligation, Int) -> Value
obligationJson (Obligation {..}, count) =
  object
    [ "kind" .= ob_kind
    , "message" .= ob_message
    , "at" .= ob_at
    , "mode" .= ob_mode
    , "status" .= ob_status
    , "by" .= ob_by
    , "count" .= count
    ]

-- The SMT solver that ran, as it described itself.
data SolverInfo = SolverInfo
  { si_name :: T.Text
  , si_version :: T.Text
  }
  deriving (Eq, Show)

instance ToJSON SolverInfo where
  toJSON (SolverInfo {..}) =
    object
      [ "name" .= si_name
      , "version" .= si_version
      ]

-- How far the result rests on cached solver answers. The cache is consulted
-- only for a query that a quick attempt leaves undecided. A hit is such a
-- query answered from the cache (a cached "unknown" included); a miss is one
-- that had no usable entry, so the solver was asked again. Queries decided
-- quickly count as neither, and both are 0 when the cache is off.
data CacheUse = CacheUse
  { cu_enabled :: Bool
  , cu_hits :: Int
  , cu_misses :: Int
  }
  deriving (Eq, Show)

instance ToJSON CacheUse where
  toJSON (CacheUse {..}) =
    object
      [ "enabled" .= cu_enabled
      , "hits" .= cu_hits
      , "misses" .= cu_misses
      ]

-- What the compiler was asked to do, as far as it can change the result.
data RunOptions = RunOptions
  { -- Relative to the working directory, because comments in the Solidity have
    -- this path; Nothing (null) if the program is outside it
    ro_source :: Maybe FilePath
  , ro_sol :: Bool
  , -- Nothing (null) if none was named, which means all
    ro_exports :: Maybe [String]
  , ro_verifyTimeout :: Integer
  , ro_verifyFailOnce :: Bool
  , ro_companionCheck :: T.Text
  , ro_companionNoSolver :: Bool
  , ro_allowOversized :: Bool
  , ro_threads :: Int
  }
  deriving (Eq, Show)

instance ToJSON RunOptions where
  toJSON (RunOptions {..}) =
    object
      [ "source" .= ro_source
      , "sol" .= ro_sol
      , "exports" .= ro_exports
      , "verifyTimeout" .= ro_verifyTimeout
      , "verifyFailOnce" .= ro_verifyFailOnce
      , "companionCheck" .= ro_companionCheck
      , "companionNoSolver" .= ro_companionNoSolver
      , "allowOversized" .= ro_allowOversized
      , "threads" .= ro_threads
      ]

-- How the program's own contract was compiled. The settings are those that
-- worked, because the compiler tries others if solc refuses the first.
data SolcUse = SolcUse
  { su_version :: T.Text
  , su_settings :: Value
  }
  deriving (Eq, Show)

instance ToJSON SolcUse where
  toJSON (SolcUse {..}) =
    object
      [ "version" .= su_version
      , "settings" .= su_settings
      ]

data OutputFile = OutputFile
  { of_file :: T.Text
  , of_sha256 :: String
  }
  deriving (Eq, Show)

instance ToJSON OutputFile where
  toJSON (OutputFile {..}) =
    object
      [ "file" .= of_file
      , "sha256" .= of_sha256
      ]

data Outputs = Outputs
  { ou_files :: [OutputFile]
  , -- Of the bytes, not of their hexadecimal form
    ou_creationCode :: String
  }
  deriving (Eq, Show)

instance ToJSON Outputs where
  toJSON (Outputs {..}) =
    object
      [ "files" .= ou_files
      , "creationCode" .= object ["sha256" .= ou_creationCode]
      ]

-- Which files, with which options, gave which result.
data RunIdentity = RunIdentity
  { ri_inputs :: [InputFile]
  , ri_options :: RunOptions
  , -- Nothing (null) if the program did not verify, so nothing was compiled
    ri_solc :: Maybe SolcUse
  , -- Nothing (null) if nothing was emitted, or without --sol
    ri_outputs :: Maybe Outputs
  }
  deriving (Eq, Show)

-- Places where money can get stuck, found by a heuristic: neither an entry nor
-- the lack of one is a proof, and vr_verified does not depend on it.
stuckJson :: (SrcLoc -> T.Text) -> StuckFunds -> Value
stuckJson showAt (StuckFunds {..}) =
  object
    [ "sf_currency" .= maybe "network" T.pack sf_currency
    , "sf_needs" .= sf_needs
    , "sf_onlyPayer" .= sf_onlyPayer
    , "sf_at" .= map showAt sf_at
    ]

-- An assumed claim that contradicts what was assumed before it, so that what
-- follows was proved about something that cannot happen. The lack of an entry is
-- not a proof, and vr_verified does not depend on it.
vacuousJson :: (SrcLoc -> T.Text) -> Vacuous -> Value
vacuousJson showAt (Vacuous {..}) =
  object
    [ "at" .= showAt vc_at
    , "label" .= vc_label
    , "cause" .= vc_cause
    , "mode" .= vc_mode
    ]

data VerifyReportAccum = VerifyReportAccum
  { vra_modes :: [VerifyModeResult] -- newest first
  , vra_failures :: [VerifyFailure] -- newest first
  , vra_assumptions :: [BoundaryAssumption] -- newest first, deduplicated
  , vra_networkAssumptions :: [BoundaryAssumption] -- newest first, deduplicated
  , -- each with its place among those first seen, and how often it was
    vra_obligations :: M.Map Obligation (Int, Int)
  , -- the SHA-256 of all that the solver was asked
    vra_queries :: Maybe String
  , vra_succ :: Int
  , vra_fail :: Int
  , vra_time :: Int
  , vra_reps :: Int
  , vra_solver :: Maybe SolverInfo
  , vra_cacheEnabled :: Bool
  , vra_cacheHits :: Int
  , vra_cacheMisses :: Int
  , vra_stuckFunds :: Maybe [Value]
  , vra_vacuous :: Maybe [Value]
  , vra_vacuousUndecided :: Maybe Int
  }
  deriving (Eq, Show)

emptyVerifyReportAccum :: VerifyReportAccum
emptyVerifyReportAccum = VerifyReportAccum mempty mempty mempty mempty mempty Nothing 0 0 0 0 Nothing False 0 0 Nothing Nothing Nothing

vraAddMode :: T.Text -> VerifyReportAccum -> VerifyReportAccum
vraAddMode m a = a {vra_modes = VerifyModeResult m 0 : vra_modes a}

vraAddFailure :: VerifyFailure -> VerifyReportAccum -> VerifyReportAccum
vraAddFailure f a =
  a
    { vra_failures = f : vra_failures a
    , vra_modes =
        case vra_modes a of
          [] -> []
          m : ms -> m {vmr_failures = vmr_failures m + 1} : ms
    }

-- The verifier visits the same program once per honesty mode (and possibly
-- per connector), so the same boundary is reported repeatedly; it is one
-- structural fact, so deduplicate.
vraAddAssumption :: BoundaryAssumption -> VerifyReportAccum -> VerifyReportAccum
vraAddAssumption b a =
  case elem b $ vra_assumptions a of
    True -> a
    False -> a {vra_assumptions = b : vra_assumptions a}

vraAddNetworkAssumption :: BoundaryAssumption -> VerifyReportAccum -> VerifyReportAccum
vraAddNetworkAssumption b a =
  case elem b $ vra_networkAssumptions a of
    True -> a
    False -> a {vra_networkAssumptions = b : vra_networkAssumptions a}

vraAddObligation :: Int -> Obligation -> VerifyReportAccum -> VerifyReportAccum
vraAddObligation n o a =
  a {vra_obligations = M.insertWith more o (M.size $ vra_obligations a, n) $ vra_obligations a}
  where
    more _ (place, count) = (place, count + n)

data VerifyReport = VerifyReport
  { vr_source :: T.Text
  , vr_app :: T.Text
  , -- The app that was being compiled when it needed this one, to deploy it.
    -- Nothing (null) if this one was compiled for itself.
    vr_deployedBy :: Maybe T.Text
  , -- Each has a report of its own, and this one is not about them.
    vr_deploys :: [DeployedApp]
  , vr_verified :: Bool
  , -- Whether arithmetic overflow/underflow/division were proven safe
    -- (always true under --sol; otherwise setOptions({verifyArithmetic})).
    vr_verifyArithmetic :: Bool
  , vr_theoremCount :: Int
  , vr_succeeded :: Int
  , vr_failed :: Int
  , vr_timedOut :: Int
  , vr_omittedRepeats :: Int
  , vr_modes :: [VerifyModeResult]
  , vr_failures :: [VerifyFailure]
  , vr_solidity :: [SolModuleReport]
  , vr_assumptions :: [BoundaryAssumption]
  , vr_networkAssumptions :: [BoundaryAssumption]
  , -- In the order in which they were first settled
    vr_obligations :: [(Obligation, Int)]
  , -- Nothing (null) if no solver was started
    vr_queries :: Maybe String
  , -- Nothing (null) if no solver was started
    vr_solver :: Maybe SolverInfo
  , vr_cache :: CacheUse
  , -- Nothing (null) if the program was not verified, so not analyzed
    vr_stuckFunds :: Maybe [Value]
  , -- Nothing (null) if the program was not verified, or the check for vacuous
    -- proofs did not finish
    vr_vacuous :: Maybe [Value]
  , -- On how many paths that check gave up
    vr_vacuousUndecided :: Maybe Int
  , vr_identity :: RunIdentity
  }
  deriving (Eq, Show)

instance ToJSON VerifyReport where
  toJSON (VerifyReport {..}) =
    object
      [ "vr_schemaVersion" .= reportSchemaVersion
      , "vr_source" .= vr_source
      , "vr_app" .= vr_app
      , "vr_deployedBy" .= vr_deployedBy
      , "vr_deploys" .= vr_deploys
      , "vr_verified" .= vr_verified
      , "vr_verifyArithmetic" .= vr_verifyArithmetic
      , "vr_theoremCount" .= vr_theoremCount
      , "vr_succeeded" .= vr_succeeded
      , "vr_failed" .= vr_failed
      , "vr_timedOut" .= vr_timedOut
      , "vr_omittedRepeats" .= vr_omittedRepeats
      , "vr_modes" .= vr_modes
      , "vr_failures" .= vr_failures
      , "vr_solidity" .= vr_solidity
      , "vr_assumptions" .= vr_assumptions
      , "vr_networkAssumptions" .= vr_networkAssumptions
      , "vr_obligations" .= map obligationJson vr_obligations
      , "vr_queries" .= fmap (\h -> object ["sha256" .= h]) vr_queries
      , "vr_compiler" .= compilerJson
      , "vr_solver" .= vr_solver
      , "vr_cache" .= vr_cache
      , "vr_stuckFunds" .= vr_stuckFunds
      , "vr_vacuous" .= vr_vacuous
      , "vr_vacuousUndecided" .= vr_vacuousUndecided
      , "vr_inputs" .= ri_inputs
      , "vr_options" .= ri_options
      , "vr_solc" .= ri_solc
      , "vr_outputs" .= ri_outputs
      ]
    where
      RunIdentity {..} = vr_identity

mkVerifyReport :: RunIdentity -> T.Text -> T.Text -> Maybe T.Text -> [DeployedApp] -> Bool -> Bool -> [SolModuleReport] -> VerifyReportAccum -> VerifyReport
mkVerifyReport vr_identity vr_source vr_app vr_deployedBy vr_deploys vr_verified vr_verifyArithmetic vr_solidity (VerifyReportAccum {..}) =
  VerifyReport
    { vr_theoremCount = vra_succ + vra_fail + vra_time
    , vr_succeeded = vra_succ
    , vr_failed = vra_fail
    , vr_timedOut = vra_time
    , vr_omittedRepeats = vra_reps
    , vr_modes = reverse vra_modes
    , vr_failures = reverse vra_failures
    , vr_assumptions = reverse vra_assumptions
    , vr_networkAssumptions = reverse vra_networkAssumptions
    , vr_obligations = [(o, n) | (o, (_, n)) <- sortOn (fst . snd) $ M.toList vra_obligations]
    , vr_queries = vra_queries
    , vr_solver = vra_solver
    , vr_stuckFunds = vra_stuckFunds
    , vr_vacuous = vra_vacuous
    , vr_vacuousUndecided = vra_vacuousUndecided
    , vr_cache = CacheUse vra_cacheEnabled vra_cacheHits vra_cacheMisses
    , ..
    }

writeVerifyReport :: FilePath -> VerifyReport -> IO ()
writeVerifyReport fp =
  atomicWriteFile BL.writeFile fp
    . encodePretty' (defConfig {confCompare = compare})
