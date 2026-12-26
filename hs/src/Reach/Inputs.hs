-- | The files a program was compiled from, with a digest of each, for the
-- verification report.
--
-- A digest is of the bytes that the compiler used, and not of a second read of
-- the file. Everything here only observes: nothing in the compiler reads it
-- back, except to refuse a file that changed between two uses.
--
-- The registry is global to the process, like that of the companion checks:
-- the files are read in many places, some of them deep inside evaluation, and
-- `reachc` compiles one program per process.
module Reach.Inputs
  ( InputRole (..)
  , InputFile (..)
  , recordInput
  , recordPackageInput
  , takeInputs
  , packageName
  , pathFrom
  , canonicalPath
  , sha256Hex
  )
where

import Control.Monad
import Crypto.Hash (Digest, SHA256, hash)
import Data.Aeson
import qualified Data.ByteString as BS
import Data.IORef
import Data.List (intercalate, isPrefixOf, sortOn)
import Data.List.Extra (splitOn)
import qualified Data.Map.Strict as M
import Data.Maybe
import System.Directory
import System.FilePath
import System.IO.Unsafe (unsafePerformIO)

data InputRole
  = -- | The program itself
    IR_Source
  | -- | A module that it imports
    IR_Import
  | -- | A module from a package
    IR_Package
  | -- | Solidity or bytecode that `ContractCode` names, or Solidity that such
    -- a file imports
    IR_Companion
  deriving (Eq, Ord, Show)

instance ToJSON InputRole where
  toJSON = \case
    IR_Source -> "source"
    IR_Import -> "import"
    IR_Package -> "package"
    IR_Companion -> "companion"

data InputFile = InputFile
  { if_path :: FilePath
  , if_sha256 :: String
  , if_role :: InputRole
  }
  deriving (Eq, Show)

instance ToJSON InputFile where
  toJSON (InputFile {..}) =
    object
      [ "path" .= if_path
      , "sha256" .= if_sha256
      , "role" .= if_role
      ]

-- | Without symbolic links on the way to the file, which keeps its own name.
canonicalPath :: FilePath -> IO FilePath
canonicalPath fp = (</> takeFileName fp) <$> canonicalizePath (takeDirectory fp)

sha256Hex :: BS.ByteString -> String
sha256Hex b = show (hash b :: Digest SHA256)

-- | By absolute path. A package's file also has the name it is reported by.
{-# NOINLINE inputsR #-}
inputsR :: IORef (M.Map FilePath (InputRole, Maybe String, String))
inputsR = unsafePerformIO $ newIORef mempty

record :: InputRole -> Maybe String -> FilePath -> BS.ByteString -> IO ()
record role name fp content = do
  fpa <- canonicalPath fp
  let sha = sha256Hex content
  m <- readIORef inputsR
  case M.lookup fpa m of
    Nothing -> writeIORef inputsR $ M.insert fpa (role, name, sha) m
    Just (_, _, sha') ->
      -- One digest could not describe what was compiled.
      unless (sha == sha') $
        ioError $ userError $ fp <> " changed while it was being compiled"

-- | Note that the compiler uses this content of the file.
recordInput :: InputRole -> FilePath -> BS.ByteString -> IO ()
recordInput role = record role Nothing

-- | The same for a file of a package, under the name that identifies it.
recordPackageInput :: String -> FilePath -> BS.ByteString -> IO ()
recordPackageInput name = record IR_Package (Just name)

-- | What has been read so far. Paths are relative to the program's folder, so
-- that they mean the same on another computer.
takeInputs :: FilePath -> IO [InputFile]
takeInputs source = do
  dir <- takeDirectory <$> canonicalPath source
  let f (fpa, (if_role, name, if_sha256)) = InputFile {if_path = fromMaybe (pathFrom dir fpa) name, ..}
  sortOn (\i -> (if_role i, if_path i)) . map f . M.toAscList <$> readIORef inputsR

-- | The path from a directory to a file, both absolute. It uses @..@ where the
-- file is elsewhere, which only companion contracts can be.
pathFrom :: FilePath -> FilePath -> FilePath
pathFrom dir fp = joinPath $ map (const "..") ds <> fs
  where
    (ds, fs) = strip (splitDirectories dir) (splitDirectories fp)
    strip (x : xs) (y : ys) | x == y = strip xs ys
    strip xs ys = (xs, ys)

-- | How an import names a file of an installed package: its directory below
-- the one for revisions is @\@host:user:repo:commit@. Both paths are canonical.
packageName :: FilePath -> FilePath -> Maybe String
packageName dotReach fp =
  case splitDirectories rel of
    d : rest | not (null rest) && "@" `isPrefixOf` d ->
      case splitOn ":" d of
        [host, user, repo, rev] ->
          Just $ host <> ":" <> user <> "/" <> repo <> "#" <> rev <> ":" <> intercalate "/" rest
        _ -> Nothing
    _ -> Nothing
  where
    rel = makeRelative (dotReach </> "rev") fp
