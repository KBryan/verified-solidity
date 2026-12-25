module Reach.Version
  ( version
  , versionStr
  , versionHashStr
  , compatibleVersion
  , compatibleVersionStr
  , versionHeader
  , major
  , minor
  , patch
  , imagesVersionStr
  , imagesPatch
  , solcVersionStr
  , z3VersionStr
  ) where

import Data.Version (Version (..), makeVersion, showVersion)
import Reach.UnsafeUtil

solcVersionStr :: String
solcVersionStr = "{{SOLC_VERSION}}"

z3VersionStr :: String
z3VersionStr = "{{Z3_VERSION}}"

major :: Int
major = {{MAJOR}}

minor :: Int
minor = {{MINOR}}

patch :: Int
patch = {{PATCH}}

version :: Version
version = makeVersion [major, minor, patch]

versionStr :: String
versionStr = showVersion version

-- | The version of the Docker images that `reach` uses: those of the original
-- Reach, because this continuation publishes none.
imagesVersionStr :: String
imagesVersionStr = "{{STABLE}}"

imagesPatch :: Int
imagesPatch = read $ reverse $ takeWhile (/= '.') $ reverse imagesVersionStr

versionHashStr :: String
versionHashStr = versionStr <> unsafeHashStr

compatibleVersion :: Version
compatibleVersion = Version (take 2 br) []
  where
    Version br _ = version

compatibleVersionStr :: String
compatibleVersionStr = showVersion compatibleVersion

versionHeader :: String
versionHeader = "reach " ++ compatibleVersionStr
