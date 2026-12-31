-- | Which compiler this is, for the reports that it writes: someone who learns
-- that a version proved something false has to find the proofs it made.
module Reach.BuildInfo
  ( buildCommit
  , compilerName
  , compilerJson
  )
where

import Data.Aeson
import Data.Char (isDigit)
import Language.Haskell.TH.Syntax (lift, runIO)
import Reach.Version (versionStr)
import System.Environment (lookupEnv)

-- | The commit this was built from. It is read when the compiler is built, not
-- when it runs, so that a report cannot be made to name another one.
--
-- Only a release sets REACHC_BUILD_COMMIT, and builds from nothing: GHC does
-- not notice that the variable changed, so after an incremental build it could
-- name an older commit. Any other build says that it does not know.
buildCommit :: Maybe String
buildCommit =
  $( do
       let isCommit c = length c == 40 && all (\x -> isDigit x || x `elem` ['a' .. 'f']) c
       runIO (lookupEnv "REACHC_BUILD_COMMIT") >>= \case
         Nothing -> lift (Nothing :: Maybe String)
         Just "" -> lift (Nothing :: Maybe String)
         Just c | isCommit c -> lift (Just c)
         Just c -> fail $ "REACHC_BUILD_COMMIT is not a full commit hash: " <> show c
   )

compilerName :: String
compilerName = "verumc"

compilerJson :: Value
compilerJson =
  object
    [ "name" .= compilerName
    , "version" .= versionStr
    , "commit" .= buildCommit
    ]
