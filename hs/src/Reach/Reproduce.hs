-- | Verify a program again from its report, and say whether the result is the
-- same.
--
-- The report can come from anyone, so nothing in it is trusted: what it names
-- is checked before any file is opened, and what it says is only compared. The
-- program is verified by a new process of this same compiler, without the
-- cache, in the way that anyone would do it by hand.
--
-- 'Different' and 'NotCompared' are kept apart, because only the first says
-- something about the report. Whatever goes wrong here is 'NotCompared'.
module Reach.Reproduce
  ( reproduceMain
  , compareReports
  , Difference (..)
  , runGroup
  , clean
  )
where

import Control.Concurrent
import Control.Exception
import Control.Monad
import Data.Aeson hiding (Result)
import Data.Aeson.Encode.Pretty
import qualified Data.Aeson.Key as K
import qualified Data.Aeson.KeyMap as KM
import Data.Aeson.Types (Parser, parseEither)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Lazy as BL
import Data.Char
import Data.Foldable (toList)
import Data.List (intercalate, isPrefixOf, sort, sortOn, stripPrefix, (\\))
import Data.List.Extra (splitOn)
import qualified Data.Map.Strict as M
import Data.Maybe
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import qualified Data.Text.Encoding.Error as TE
import Options.Applicative (execParser, failureCode, fullDesc, header, help, helper, info, long, metavar, optional, progDesc, short, strOption, (<**>))
import Reach.BuildInfo
import Reach.Connector.ETH_SolCheck (parseCompanionCheckLevel)
import Reach.Inputs
import Reach.OutputUtil
import Reach.Version (versionStr)
import System.Directory
import System.Environment
import System.Exit
import System.FilePath
import System.IO
import System.IO.Temp
import System.Posix.Signals
import System.Process

data ReproduceArgs = ReproduceArgs
  { ra_report :: FilePath
  , ra_root :: Maybe FilePath
  , ra_output :: Maybe FilePath
  }

-- | This has a parser of its own, so that an option for compiling is refused
-- and not ignored. A mistake exits with 2, because 1 means `different`.
getReproduceArgs :: String -> IO ReproduceArgs
getReproduceArgs versionCliDisp =
  execParser $
    info
      (parser <**> helper)
      (fullDesc
         <> progDesc "Verify a program again from its verification report, and compare the results. Exits with 0 if they are the same, which does not mean that the program is verified, 1 if they differ, and 2 if they could not be compared"
         <> header versionCliDisp
         <> failureCode 2)
  where
    parser =
      ReproduceArgs
        <$> strOption (long "reproduce" <> metavar "REPORT" <> help "The verify.json that `verumc --sol` made")
        <*> optional (strOption (long "root" <> metavar "DIR" <> help "The folder that the first run was started in (default: this one)"))
        <*> optional (strOption (long "output" <> short 'o' <> metavar "DIR" <> help "Also write reproduction.json in this folder"))

-- | Why there was nothing to compare
newtype NotCompared = NotCompared [String]
  deriving (Show)

instance Exception NotCompared

notCompared :: String -> IO a
notCompared = throwIO . NotCompared . pure

data Difference = Difference
  { di_what :: String
  , -- | What a person should know about it
    di_message :: String
  , -- | Nothing (null) if there is no such thing
    di_report :: Maybe Value
  , di_now :: Maybe Value
  }
  deriving (Eq, Show)

instance ToJSON Difference where
  toJSON (Difference {..}) =
    object
      [ "what" .= di_what
      , "message" .= di_message
      , "inReport" .= di_report
      , "now" .= di_now
      ]

data Outcome
  = Reproduced
  | Different [Difference]
  | CouldNot [String]

-- What a report says --------------------------------------------------------

-- | What is needed of the report to repeat it. All of it has been checked.
data Request = Request
  { rq_app :: String
  , -- | From the root, or only its name if it was compiled from elsewhere
    rq_source :: FilePath
  , rq_elsewhere :: Bool
  , rq_inputs :: [Listed]
  , rq_args :: [String]
  , rq_version :: String
  , rq_commit :: Maybe String
  , rq_solver :: Maybe (String, String)
  , rq_solcs :: [String]
  }

data Listed = Listed
  { li_role :: InputRole
  , li_path :: FilePath
  , li_sha256 :: String
  }

-- | Those that this compiler makes. An option that is not here would be left
-- out of the second run without a word.
knownOptions :: [String]
knownOptions = ["allowOversized", "companionCheck", "companionNoSolver", "exports", "sol", "source", "threads", "verifyFailOnce", "verifyTimeout"]

parseRequest :: Value -> Parser Request
parseRequest = withObject "report" $ \o -> do
  mv <- o .:? "vr_schemaVersion"
  case mv of
    Nothing -> fail "the report has no vr_schemaVersion, so it is of 0.1.14 or older, which did not record enough to repeat it"
    Just v
      | Just n <- stripPrefix "1." v, not (null n), all isDigit n -> return ()
      | otherwise -> fail $ "the report has format " <> clean v <> ", and this compiler knows only 1"
  forM_ ["vr_verified", "vr_obligations", "vr_queries", "vr_failures", "vr_outputs"] $ \k ->
    unless (KM.member (K.fromString k) o) $ fail $ "the report has no " <> k
  rq_app <- o .: "vr_app"
  unless (isName rq_app) $ fail $ "vr_app is not a name: " <> clean rq_app
  opts <- o .: "vr_options"
  let has = map K.toString $ KM.keys opts
  forM_ (has \\ knownOptions) $ \k -> fail $ "vr_options has " <> clean k <> ", which this compiler does not know"
  forM_ (knownOptions \\ has) $ \k -> fail $ "vr_options does not have " <> k
  sol <- opts .: "sol"
  unless sol $ fail "the report is of a run without --sol, which cannot be repeated from it"
  msource <- opts .: "source"
  exports <- opts .: "exports"
  forM_ (fromMaybe [] exports) $ \e ->
    unless (isName e) $ fail $ "vr_options.exports has something that is not a name: " <> clean e
  timeout :: Integer <- parseField opts "verifyTimeout"
  -- Z3 has 32 bits for it
  unless (0 <= timeout && timeout < 2 ^ (32 :: Integer)) $ fail "vr_options.verifyTimeout is out of range"
  failOnce <- parseField opts "verifyFailOnce"
  level <- parseField opts "companionCheck"
  when (isNothing $ parseCompanionCheckLevel level) $ fail $ "vr_options.companionCheck is not a level: " <> clean level
  noSolver <- parseField opts "companionNoSolver"
  oversized <- parseField opts "allowOversized"
  rq_inputs <- mapM parseListed =<< o .: "vr_inputs"
  main <- case filter ((== IR_Source) . li_role) rq_inputs of
    [x] -> return $ li_path x
    _ -> fail "vr_inputs must have one file that is the source"
  unless (main == takeFileName main) $ fail $ "the path of the source must be its name: " <> clean main
  rq_source <- case msource of
    Nothing -> return main
    Just s -> do
      unless (isInside s) $ fail $ "vr_options.source is not a path below the root: " <> clean s
      unless (takeFileName s == main) $ fail $ "vr_options.source is " <> clean s <> ", but vr_inputs has " <> clean main
      return s
  let rq_elsewhere = isNothing msource
  compiler <- o .: "vr_compiler"
  rq_version <- compiler .: "version"
  rq_commit <- compiler .: "commit"
  msolver <- o .: "vr_solver"
  rq_solver <- forM msolver $ \s -> (,) <$> s .: "name" <*> s .: "version"
  msolc <- o .: "vr_solc"
  own <- forM msolc (.: "version")
  companions <- o .: "vr_solidity"
  theirs <- mapM (.: "smr_solcVersion") companions
  let rq_solcs = maybeToList own <> theirs
  let rq_args =
        ["--sol", "--no-smt-cache", "--disable-reporting"]
          <> ["--verify-timeout=" <> show timeout, "--companion-check=" <> level]
          <> ["--verify-fail-once" | failOnce]
          <> ["--companion-check-no-solver" | noSolver]
          <> ["--allow-oversized" | oversized]
          <> ["--", rq_source]
          <> fromMaybe [] exports
  return $ Request {..}
  where
    parseField :: FromJSON a => Object -> String -> Parser a
    parseField o k = either (const $ fail $ "vr_options." <> k <> " is not valid") return . parseEither parseJSON =<< o .: K.fromString k

parseListed :: Value -> Parser Listed
parseListed = withObject "input" $ \o -> do
  role :: String <- o .: "role"
  li_path <- o .: "path"
  li_sha256 <- o .: "sha256"
  li_role <- case role of
    "source" -> return IR_Source
    "import" -> return IR_Import
    "package" -> return IR_Package
    "companion" -> return IR_Companion
    _ -> fail $ "vr_inputs has a role that this compiler does not know: " <> clean role
  unless (length li_sha256 == 64 && all (`elem` ("0123456789abcdef" :: String)) li_sha256) $
    fail $ "vr_inputs has a sha256 that is not one, for " <> clean li_path
  let ok = case li_role of
        -- Those can be elsewhere below the root, which `locate` looks at
        IR_Companion -> isInside $ joinPath $ dropWhile (== "..") $ splitDirectories li_path
        IR_Package -> isJust $ packagePath li_path
        _ -> isInside li_path
  unless ok $ fail $ "vr_inputs has a path that the compiler would not write: " <> clean li_path
  return $ Listed {..}

-- | A relative path to a file that cannot go up.
isInside :: FilePath -> Bool
isInside p =
  not (null p) && isRelative p && not (hasTrailingPathSeparator p) && '\0' `notElem` p
    && all (`notElem` ["..", "."]) (splitDirectories p)

-- | An identifier, so not an option, a path or a command
isName :: String -> Bool
isName = \case
  c : cs -> (isAlpha c || c `elem` ("_$" :: String)) && all (\x -> isAlphaNum x || x `elem` ("_$" :: String)) cs
  [] -> False

-- | Where a file of a package is below @.reach@: the other way around from
-- 'packageName', which has to agree.
packagePath :: String -> Maybe FilePath
packagePath name = do
  rest <- stripPrefix "@" name
  let (host, r1) = break (== ':') rest
  let (user, r2) = break (== '/') $ drop 1 r1
  let (repo, r3) = break (== '#') $ drop 1 r2
  let (rev, r4) = break (== ':') $ drop 1 r3
  let p = "rev" </> ("@" <> intercalate ":" [host, user, repo, rev]) </> drop 1 r4
  guard $ all (not . null) [host, user, repo, rev] && isInside p
  guard $ packageName "/" ("/" </> p) == Just name
  return p

-- | Without what could make a terminal, or a reader, see something else
clean :: String -> String
clean s = if length s > most then take most s' <> "..." else s'
  where
    most = 300
    s' = map (\c -> if isPrint c then c else '?') s

-- Before the second run -------------------------------------------------------

-- | Whether a path is that folder or below it, both canonical
within :: FilePath -> FilePath -> Bool
within dir p = splitDirectories dir `isPrefixOf` splitDirectories p

-- | What is wrong with a file, if anything. No file is opened that is not below
-- the root, also if a link leads there.
checkInput :: FilePath -> FilePath -> Listed -> IO (Maybe String)
checkInput root dir (Listed {..}) = do
  let p = case (li_role, packagePath li_path) of
        (IR_Package, Just x) -> dir </> ".reach" </> x
        _ -> up (reverse $ splitDirectories dir) $ splitDirectories li_path
  real <- if within root p then canonicalizePath p else return "/"
  case within root real of
    False -> return $ Just $ clean li_path <> " is not below " <> clean root <> ", so it was not read; to be repeatable, a program must be compiled from a folder that has all its files"
    True ->
      doesFileExist real >>= \case
        False -> return $
          Just $ case li_role of
            IR_Package -> clean li_path <> " is not installed; `verumc --install-pkgs` does that"
            _ -> clean li_path <> " is missing"
        True -> do
          sha <- sha256Hex <$> BS.readFile real
          return $ case sha == li_sha256 of
            True -> Nothing
            False -> Just $ clean li_path <> " is not the file that the report is about"
  where
    up (_ : ds) (".." : ps) = up ds ps
    up ds ps = joinPath $ reverse ds <> ps

checkInputs :: FilePath -> Request -> IO [String]
checkInputs root (Request {..}) = do
  dir <- takeDirectory <$> canonicalPath (root </> rq_source)
  there <- doesFileExist $ root </> rq_source
  case (within root dir, there) of
    (True, False) -> return [clean rq_source <> " is not in " <> clean root <> "; run this from the folder that the program was compiled from, or name it with --root"]
    _ -> catMaybes <$> mapM (checkInput root dir) rq_inputs

checkTools :: Request -> IO [String]
checkTools (Request {..}) = do
  z3 <- toolSays "z3" $ \l -> takeWhile (not . isSpace) <$> stripPrefix "Z3 version " l
  solc <- toolSays "solc" $ stripPrefix "Version: "
  return $
    [ "the report was made by verumc " <> clean rq_version <> ", and this is " <> versionStr
    | rq_version /= versionStr
    ]
      <> [ "the report was made by a verumc of commit " <> clean theirs <> ", and this is " <> ours
         | (Just theirs, Just ours) <- [(rq_commit, buildCommit)]
         , theirs /= ours
         ]
      <> missing "z3" z3
      <> missing "solc" solc
      <> [ "the report was made with " <> clean n <> " " <> clean v <> ", and this has z3 " <> clean ours
         | (Just (n, v), Just ours) <- [(rq_solver, z3)]
         , (n, v) /= ("z3", ours)
         ]
      <> take
        1
        [ "the report was made with solc " <> clean v <> ", and this has " <> clean ours
        | Just ours <- [solc]
        , v <- rq_solcs
        , withoutPlatform v /= withoutPlatform ours
        ]
  where
    missing t = \case
      Nothing -> [t <> " is not on the PATH, or does not say its version"]
      Just _ -> []

-- | The version in what a tool prints for @--version@
toolSays :: String -> (String -> Maybe String) -> IO (Maybe String)
toolSays t f =
  findExecutable t >>= \case
    Nothing -> return Nothing
    Just p ->
      try (readProcessWithExitCode p ["--version"] "") >>= \case
        Right (ExitSuccess, out, _) -> return $ listToMaybe $ mapMaybe f $ lines out
        Right _ -> return Nothing
        Left (_ :: IOException) -> return Nothing

-- | solc ends its version with the platform it runs on, after the commit.
withoutPlatform :: String -> String
withoutPlatform v = case splitOn "+commit." v of
  [n, c] ->
    let (commit, rest) = break (== '.') c
     in n <> "+commit." <> commit <> (if ".mod" `isPrefixOf` rest then ".mod" else "")
  _ -> v

-- The second run --------------------------------------------------------------

-- | Verify the program again, and give the new report.
runAgain :: FilePath -> Request -> IO Value
runAgain root (Request {..}) =
  withSystemTempDirectory "reach-reproduce" $ \tmp0 -> do
    -- The new process has another working directory.
    tmp <- makeAbsolute tmp0
    let out = tmp </> "out"
    let logf = tmp </> "log"
    createDirectory $ tmp </> "tmp"
    self <- getExecutablePath
    env0 <- getEnvironment
    -- What could change how it verifies, or leave files elsewhere
    let ours = [("TMPDIR", tmp </> "tmp")]
    let drops = ["REACH_SMT_CACHE", "REACH_DEBUG", "REACH_ACCURSED_UNUTTERABLE_DISABLE_VERIFICATION_AND_LOSE_ALL_YOUR_MONEY_AND_YOUR_USERS_MONEY"]
    ec <- withFile "/dev/null" ReadMode $ \nothing -> withFile logf WriteMode $ \logh ->
      runGroup $
        (proc self $ ["--output=" <> out] <> rq_args)
          { cwd = Just root
          , env = Just $ ours <> filter ((`notElem` (map fst ours <> drops)) . fst) env0
          , std_in = UseHandle nothing
          , std_out = UseHandle logh
          , std_err = UseHandle logh
          }
    said <- T.unpack . TE.decodeUtf8With TE.lenientDecode <$> BS.readFile logf
    let failed why =
          throwIO $
            NotCompared $
              ("the program could not be verified again: " <> why) :
              map (("  " <>) . clean) (lastOf 20 $ filter (not . all isSpace) $ lines said)
    let f = out </> takeBaseName rq_source <> "." <> rq_app <> ".verify.json"
    there <- doesFileExist f
    -- With several applications, another one can be what failed.
    case (ec, there) of
      (_, False) -> failed $ "verumc made no report, and exited with " <> showExit ec
      (ExitSuccess, _) -> return ()
      (ExitFailure 1, _) -> return ()
      _ -> failed $ "verumc exited with " <> showExit ec
    r <- either (failed . ("its report is not JSON: " <>)) return =<< eitherDecodeFileStrict f
    when (ec == ExitSuccess && field "vr_verified" r /= Just (Bool True)) $
      failed "verumc succeeded, but its report does not say so"
    return r
  where
    lastOf n xs = drop (length xs - n) xs
    showExit = \case
      ExitSuccess -> "0"
      ExitFailure n -> show n

-- | Run a process and wait for it. When this ends, for whatever reason, so has
-- every process that it started, such as a solver in the middle of a proof.
runGroup :: CreateProcess -> IO ExitCode
runGroup p =
  mask $ \restore -> do
    (_, _, _, ph) <- createProcess $ p {create_group = True}
    pid <- getPid ph
    let end = forM_ pid $ \g -> void $ try @IOException $ signalProcessGroup sigKILL g
    ec <- restore (waitForProcess ph) `onException` (end >> waitForProcess ph)
    end
    return ec

-- The comparison --------------------------------------------------------------

field :: String -> Value -> Maybe Value
field k = \case
  Object o -> KM.lookup (K.fromString k) o
  _ -> Nothing

adjust :: String -> (Value -> Value) -> Value -> Value
adjust k f = \case
  Object o | Just x <- KM.lookup (K.fromString k) o -> Object $ KM.insert (K.fromString k) (f x) o
  v -> v

without :: [String] -> Value -> Value
without ks = \case
  Object o -> Object $ foldr (KM.delete . K.fromString) o ks
  v -> v

each :: (Value -> Value) -> Value -> Value
each f = \case
  Array a -> Array $ fmap f a
  v -> v

overText :: (T.Text -> T.Text) -> Value -> Value
overText f = \case
  String t -> String $ f t
  Array a -> Array $ fmap (overText f) a
  Object o -> Object $ fmap (overText f) o
  v -> v

-- | The differences between the report and a new one, and what else to say.
-- Every field is compared unless this says otherwise, so a field that is added
-- to the report later cannot be forgotten here.
compareReports :: Value -> Value -> ([Difference], [String])
compareReports old new = (concatMap one ks, notes)
  where
    ks = filter (`notElem` ignored) $ sort $ fields old <> (fields new \\ fields old)
    fields = \case
      Object o -> map K.toString $ KM.keys o
      _ -> []
    -- `vr_source` is how the path was typed; `vr_options.source` says which it
    -- is. The compiler was compared before.
    ignored = ["vr_cache", "vr_source", "vr_compiler"]
    one k =
      let a = norm k <$> field k old
          b = norm k <$> field k new
       in case a == b of
            True -> []
            False -> case (k, a, b) of
              ("vr_obligations", Just x, Just y) | Just ds <- claimDiffs x y -> ds
              ("vr_outputs", Just x, Just y) | Just ds <- outputDiffs x y -> ds
              _ -> [Difference k (k <> ": " <> says a <> " in the report, and " <> says b <> " now") a b]
    norm = \case
      "vr_options" -> without ["threads"]
      "vr_solc" -> adjust "version" platform
      "vr_failures" -> each $ without ["vf_witness"]
      "vr_solidity" ->
        each $ adjust "smr_solcVersion" platform . adjust "smr_properties" (each $ without ["spr_counterexample"])
      _ -> id
    platform = overText $ T.pack . withoutPlatform . T.unpack
    -- There can be many, and which one a solver finds proves nothing.
    notes =
      [ "a counterexample is not the one in the report, which can happen for the same failure: " <> k
      | (k, f) <- [("vr_failures", id), ("vr_solidity", each $ adjust "smr_solcVersion" platform)]
      , let a = field k old
      , let b = field k new
      , (norm k <$> a) == (norm k <$> b)
      , (f <$> a) /= (f <$> b)
      ]

says :: Maybe Value -> String
says = maybe "nothing" $ clean . T.unpack . TE.decodeUtf8 . BL.toStrict . encode

data Claim = Claim
  { cl_kind :: T.Text
  , cl_message :: Maybe T.Text
  , cl_at :: Maybe T.Text
  , cl_mode :: Maybe T.Text
  }
  deriving (Eq, Ord)

-- | How each claim ended, and how often. An answer from the cache is one of the
-- solver.
readClaims :: Value -> Maybe (M.Map Claim (M.Map (T.Text, T.Text) Integer))
readClaims v = case parseEither (mapM p <=< parseJSON) v of
  Left _ -> Nothing
  Right xs -> Just $ M.fromListWith (M.unionWith (+)) xs
  where
    p = withObject "claim" $ \o -> do
      -- Anything else has to be compared as it is.
      guard $ sort (map K.toString $ KM.keys o) == ["at", "by", "count", "kind", "message", "mode", "status"]
      c <- Claim <$> o .: "kind" <*> o .: "message" <*> o .: "at" <*> o .: "mode"
      status <- o .: "status"
      by <- o .: "by"
      n <- o .: "count"
      return (c, M.singleton (status, if by == "cache" then "solver" else by) n)

-- | Nothing if the claims cannot be read
claimDiffs :: Value -> Value -> Maybe [Difference]
claimDiffs old new = do
  a <- readClaims old
  b <- readClaims new
  return $ mapMaybe (\c -> one c (M.lookup c a) (M.lookup c b)) $ M.keys $ M.union a b
  where
    one c a b
      | a == b = Nothing
      | otherwise = Just $ Difference "vr_obligations" (name c <> ": " <> how a b) (ends <$> a) (ends <$> b)
    ends m = toJSON [object ["status" .= s, "by" .= by, "count" .= n] | ((s, by), n) <- M.toAscList m]
    name (Claim {..}) =
      clean $
        T.unpack $
          "the claim " <> cl_kind <> maybe "" (\m -> " \"" <> m <> "\"") cl_message
            <> maybe "" (" at " <>) cl_at
            <> maybe "" (\m -> " (" <> m <> ")") cl_mode
    statuses = map (T.unpack . fst) . M.keys
    how a b = case (a, b) of
      (Nothing, _) -> "is not in the report"
      (_, Nothing) -> "is in the report, and nothing claims it now"
      (Just x, Just y)
        | statuses x == statuses y -> "was settled as " <> settled x <> ", and now as " <> settled y
        | otherwise ->
          "was " <> clean (intercalate " and " $ statuses x) <> ", and now " <> intercalate " and " (statuses y)
            <> if "undecided" `elem` statuses y then "; the solver gave up, which does not say that it is false" else ""
    settled m = clean $ T.unpack $ T.intercalate " and " [s <> " by " <> by <> " " <> T.pack (show n) <> "x" | ((s, by), n) <- M.toAscList m]

-- | One for each file, if both runs emitted something
outputDiffs :: Value -> Value -> Maybe [Difference]
outputDiffs old new = do
  a <- readOutputs old
  b <- readOutputs new
  return
    [ Difference "vr_outputs" (clean k <> how x y) (toJSON <$> x) (toJSON <$> y)
    | k <- M.keys $ M.union a b
    , let x = M.lookup k a
    , let y = M.lookup k b
    , x /= y
    ]
  where
    how x y = case (x, y) of
      (Nothing, _) -> " is not in the report"
      (_, Nothing) -> " is in the report, and was not made now"
      _ -> " is not the same as in the report"

readOutputs :: Value -> Maybe (M.Map String T.Text)
readOutputs v = either (const Nothing) Just $
  flip parseEither v $
    withObject "outputs" $ \o -> do
      guard $ sort (map K.toString $ KM.keys o) == ["creationCode", "files"]
      code <- (.: "sha256") =<< o .: "creationCode"
      fs <- o .: "files"
      xs <- forM fs $ \f -> (,) <$> f .: "file" <*> f .: "sha256"
      -- A name that is there twice could hide one of them.
      guard $ M.size (M.fromList xs) == length xs
      return $ M.insert "the creation code" code $ M.fromList xs

-- | A program that was compiled from outside its folder has absolute paths in
-- its report, and in some of the files. Give them as they are in this run,
-- which starts in the folder, and leave out what cannot be the same.
fromElsewhere :: Request -> Value -> Value
fromElsewhere (Request {..}) =
  adjust "vr_options" (without ["source"]) . adjust "vr_outputs" (adjust "files" files) . paths
  where
    files = \case
      Array a -> toJSON $ filter (\f -> (field "file" f) `notElem` map (Just . toJSON) (pathDependent rq_source rq_app)) $ toList a
      v -> v
    paths v = case [d | d <- typed v, any ((d <> "/") `T.isPrefixOf`) $ places v] <> sortOn T.length (mapMaybe prefix $ places v) of
      d : _ -> overText (T.replace d ".") v
      [] -> v
    -- The compiler puts a dot for the folder it was started in, also where that
    -- is only the start of the name of another folder, so look at the places if
    -- this is not there.
    typed v = [T.pack $ if isAbsolute d then d else "./" <> d | Just (String s) <- [field "vr_source" v], let d = takeDirectory $ normalise $ T.unpack s]
    prefix t = case T.breakOnEnd here t of
      (d, _) | d /= "" -> mfilter (`notElem` ["", "."]) $ T.stripSuffix here d
      _ -> Nothing
    here = "/" <> T.pack rq_source <> ":"
    places = \case
      Object o -> concat [[t | String t <- [x], k `elem` ["at", "vf_at", "ba_at"]] <> places x | (k, x) <- KM.toList o]
      Array a -> concatMap places $ toList a
      _ -> []

-- | The emitted files that have the path of the program in them, or the digest
-- of one that has
pathDependent :: FilePath -> String -> [String]
pathDependent source app = map ((takeBaseName source <> "." <> app) <>) [".sol", ".errors.json"]

-- Together --------------------------------------------------------------------

data Result = Result
  { rs_outcome :: Outcome
  , rs_notes :: [String]
  , rs_now :: Maybe Value
  }

reproduce :: BS.ByteString -> FilePath -> IO Result
reproduce content root0 = do
  old <- either (notCompared . ("the report is not JSON: " <>) . clean) return $ eitherDecodeStrict content
  -- aeson starts with the place, such as "Error in $: "
  rq@(Request {..}) <- either (notCompared . why) return $ parseEither parseRequest old
  rootThere <- doesDirectoryExist root0
  unless rootThere $ notCompared $ clean root0 <> " is not a folder"
  root <- canonicalizePath root0
  tools <- checkTools rq
  files <- checkInputs root rq
  unless (null $ tools <> files) $ throwIO $ NotCompared $ tools <> files
  hPutStrLn stderr $ "Verifying " <> clean rq_source <> " again, without the cache. This can take as long as the first time."
  new <- runAgain root rq
  forM_ (changed rq new) $ \p -> notCompared $ clean p <> " changed after it was compared"
  let same = if rq_elsewhere then fromElsewhere rq else id
  let (ds, notes) = compareReports (same old) (same new)
  let rs_notes =
        notes
          <> [ "only the versions of the compiler were compared, because "
               <> (if isNothing buildCommit then "this build" else "the build that made the report")
               <> " does not know its commit"
             | isNothing rq_commit || isNothing buildCommit
             ]
          <> [ "the program was compiled from outside its folder, which shows in the files, so these were not compared: "
               <> intercalate ", " (pathDependent rq_source rq_app)
             | rq_elsewhere
             ]
  return $ Result {rs_outcome = if null ds then Reproduced else Different ds, rs_now = Just new, ..}
  where
    why m = case stripPrefix "Error in $" m of
      Just rest | (_, ':' : ' ' : x) <- break (== ':') rest -> clean x
      _ -> clean m

-- | The files that the new run did not find as they were checked
changed :: Request -> Value -> [FilePath]
changed (Request {..}) new =
  [ li_path
  | Right now <- [parseEither (mapM parseListed) =<< maybe (Left "") (parseEither parseJSON) (field "vr_inputs" new)]
  , Listed {..} <- rq_inputs
  , n <- now
  , (li_role, li_path) == (\(Listed r p _) -> (r, p)) n
  , li_sha256 /= (\(Listed _ _ s) -> s) n
  ]

-- | What a report says in a few words
summary :: Value -> String
summary r =
  (if field "vr_verified" r == Just (Bool True) then "verified" else "not verified") <> ", " <> n "vr_theoremCount" <> " claims"
    <> concat [" (" <> n k <> " " <> s <> ")" | (k, s) <- [("vr_failed", "failed"), ("vr_timedOut", "undecided")], field k r /= Just (Number 0)]
  where
    n k = says $ field k r

-- | A line for each thing, of which the first has the outcome
describe :: Result -> [String]
describe (Result {..}) = case rs_outcome of
  Reproduced -> ("reproduced: " <> now) : notes
  Different ds -> ("different: now " <> now) : map (("- " <>) . di_message) ds <> notes
  CouldNot ws -> ("not-compared: " <> concat (take 1 ws)) : map ("- " <>) (drop 1 ws)
  where
    now = maybe "" summary rs_now
    notes = map ("note: " <>) rs_notes

resultJson :: Maybe BS.ByteString -> Result -> Value
resultJson content (Result {..}) =
  object
    [ "schemaVersion" .= ("1.0" :: String)
    , "outcome" .= outcome
    , "report" .= fmap (\b -> object ["sha256" .= sha256Hex b]) content
    , "compiler" .= compilerJson
    , "reasons" .= reasons
    , "differences" .= differences
    , "notes" .= rs_notes
    , "now" .= fmap now rs_now
    ]
  where
    (outcome, reasons, differences) = case rs_outcome of
      Reproduced -> ("reproduced" :: String, [], [])
      Different ds -> ("different", [], ds)
      CouldNot ws -> ("not-compared", ws, [])
    now r = object [K.fromString k .= field ("vr_" <> v) r | (k, v) <- [("verified", "verified"), ("claims", "theoremCount"), ("proved", "succeeded"), ("failed", "failed"), ("undecided", "timedOut")]]

-- | The whole command. It never returns.
reproduceMain :: String -> IO a
reproduceMain versionCliDisp = do
  ReproduceArgs {..} <- getReproduceArgs versionCliDisp
  -- Paths can have any letter, whatever the terminal is set to.
  forM_ [stdout, stderr] $ flip hSetEncoding utf8
  -- To be stopped is to end, so that the folder and the processes go too.
  me <- myThreadId
  forM_ [sigTERM, sigHUP] $ \s -> installHandler s (CatchOnce $ throwTo me $ NotCompared ["it was stopped"]) Nothing
  let dest = (</> "reproduction.json") <$> ra_output
  let run = do
        content <-
          try (BS.readFile ra_report) >>= \case
            Right b -> return b
            Left (e :: IOException) -> notCompared $ clean $ show e
        forM_ dest $ \f -> do
          same <- (==) <$> canonicalizePath f <*> canonicalizePath ra_report
          when same $ notCompared "the outcome would replace the report"
          -- One from an earlier run must not outlive a crash of this one.
          stale <- doesFileExist f
          when stale $ removeFile f
        (,) (Just content) <$> (reproduce content (fromMaybe "." ra_root) `catch` (return . couldNot))
  (content, result) <- run `catch` (\e -> return (Nothing, couldNot e))
  code <-
    try
      (do
         -- Not if it was the report itself that is there
         forM_ (dest <* content) $ \f -> do
           createDirectoryIfMissing True $ takeDirectory f
           atomicWriteFile BL.writeFile f $ encodePretty' (defConfig {confCompare = compare}) $ resultJson content result
         mapM_ putStrLn $ describe result
         hFlush stdout)
      >>= \case
        Right () -> return $ case rs_outcome result of
          Reproduced -> ExitSuccess
          Different _ -> ExitFailure 1
          CouldNot _ -> ExitFailure 2
        Left (e :: SomeException) -> do
          hPutStrLn stderr $ "not-compared: the outcome could not be written: " <> clean (show e)
          return $ ExitFailure 2
  exitWith code
  where
    couldNot :: SomeException -> Result
    couldNot e = Result (CouldNot ws) [] Nothing
      where
        ws = case (fromException e, fromException e) of
          (Just (NotCompared xs), _) -> xs
          (_, Just UserInterrupt) -> ["it was stopped"]
          _ -> [clean $ show e]
