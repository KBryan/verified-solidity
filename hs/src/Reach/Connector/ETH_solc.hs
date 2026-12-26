module Reach.Connector.ETH_solc
  ( compile_sol_
  , SolcError (..)
  , defaultEvmVersion
  , companionEvmVersions
  , solcAllowOversized
  , SolcFor (..)
  , solSources
  , metadataSources
  , compile_sol_extract
  , CompiledSolRec (..)
  )
where

import Control.Monad
import Control.Monad.Reader
import Data.Aeson as Aeson
import Data.Aeson.Encode.Pretty
import Data.Aeson.Types (parseEither)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Lazy.Char8 as LB
import Data.IORef
import Data.List (intercalate, minimumBy, nub, stripPrefix)
import qualified Data.Map.Strict as M
import Data.Maybe (fromMaybe, listToMaybe)
import Data.Ord (comparing)
import Data.String
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import Reach.Tools
import Reach.Util
import Reach.VerifyReport (EvmVersion)
import Reach.Warning
import System.Exit
import System.FilePath
import System.IO.Unsafe (unsafePerformIO)

-- EIP-170: the most runtime code a contract may have.
maxContractLen :: Int
maxContractLen = 24576

-- EIP-3860: the most initcode a creation may run.
maxInitcodeLen :: Int
maxInitcodeLen = 2 * maxContractLen

newtype CompiledSolRecs = CompiledSolRecs CompiledSolRecsM

type CompiledSolRecsM = M.Map T.Text CompiledSolRec

instance FromJSON CompiledSolRecs where
  parseJSON = withObject "CompiledSolRecs" $ \o -> do
    let ctcs' = kmToM o
    CompiledSolRecs <$> mapM parseJSON ctcs'

data CompiledSolRec = CompiledSolRec
  { csrAbi :: T.Text
  , -- | The creation code, which runs the constructor and returns the runtime code.
    csrCode :: T.Text
  , -- | The length of the runtime code, when solc gave it.
    csrRuntimeLen :: Maybe Int
  , -- | What solc says about the compilation, if it was asked
    csrMetadata :: Maybe Value
  , -- | The settings that solc was given, if this compiler ran it
    csrSettings :: Maybe Value
  }

instance FromJSON CompiledSolRec where
  parseJSON = withObject "CompiledSolRec" $ \ctc -> do
    (abio :: Value) <- ctc .: "abi"
    -- Why are we re-encoding? ethers takes the ABI as a string, not an object.
    let cfg = defConfig {confIndent = Spaces 0, confCompare = compare}
    let csrAbi = T.pack $ LB.unpack $ encodePretty' cfg abio
    csrMetadata <- ctc .:? "metadata"
    let csrSettings = Nothing
    ma <- ctc .:? "evm"
    case ma of
      Just a -> do
        b <- a .: "bytecode"
        csrCode <- b .: "object"
        md <- a .:? "deployedBytecode"
        csrRuntimeLen <- case md of
          Just d -> Just . hexLen <$> d .: "object"
          Nothing -> return Nothing
        return $ CompiledSolRec {..}
      Nothing -> do
        csrCode <- ctc .: "bin"
        let csrRuntimeLen = Nothing
        return $ CompiledSolRec {..}

-- | The number of bytes in hex-encoded code.
hexLen :: T.Text -> Int
hexLen t = T.length t `div` 2

newtype SolOutputErrMsg = SolOutputErrMsg T.Text

instance FromJSON SolOutputErrMsg where
  parseJSON = withObject "SolOutputErrMsg" $ \o -> do
    x <- o .: "formattedMessage"
    return $ SolOutputErrMsg x

data SolOutputCmd
  = SolOutputCmd CompiledSolRecs
  | SolOutputErr [SolOutputErrMsg]

instance FromJSON SolOutputCmd where
  parseJSON = withObject "SolOutputCmd" $ \o -> do
    xm <- o .:? "contracts"
    case xm of
      Just x -> return $ SolOutputCmd x
      Nothing -> do
        y <- o .: "errors"
        return $ SolOutputErr y

data SolOutputFull
  = SolOutputFull
      { sofContracts :: M.Map T.Text CompiledSolRecs
      }
  | SolOutputFail [SolOutputErrMsg]

instance FromJSON SolOutputFull where
  parseJSON = withObject "SolOutputFull" $ \o -> do
    -- An error in generating the code, such as "stack too deep", comes with
    -- contracts that have an ABI and no code, so look for errors first.
    severe <- filterM isSevere =<< o .:? "errors" .!= []
    case severe of
      _ : _ -> SolOutputFail <$> mapM parseJSON severe
      [] ->
        o .:? "contracts" >>= \case
          Just sofContracts -> return $ SolOutputFull {..}
          Nothing -> SolOutputFail <$> o .: "errors"
    where
      isSevere = withObject "SolOutputFull error" $ \e ->
        (== Just ("error" :: T.Text)) <$> e .:? "severity"

theKey :: T.Text
theKey = "theReachKey"

type E x = Either String x

failedWith :: String
failedWith = "It failed to compile with the message:\n"

compile_sol_parse :: Bool -> BS.ByteString -> E CompiledSolRecsM
compile_sol_parse isCmdLine stdout =
  case isCmdLine of
    True ->
      case eitherDecodeStrict stdout of
        Left m -> bad m
        Right (SolOutputErr es) -> baddies es
        Right (SolOutputCmd (CompiledSolRecs xs)) -> Right xs
    False ->
      case eitherDecodeStrict stdout of
        Left m -> bad m
        Right (SolOutputFail es) -> baddies es
        Right (SolOutputFull cs) ->
          case M.lookup theKey cs of
            Nothing -> Left $ "The compilation key was missing"
            Just (CompiledSolRecs xs) -> Right xs
  where
    bad m = Left $ "It produced invalid JSON output, which failed to decode with the message:\n" <> m
    baddies es = Left $ failedWith <> concatMap f es
      where
        f (SolOutputErrMsg t) = T.unpack t

compile_sol_extract :: Bool -> String -> String -> BS.ByteString -> E CompiledSolRec
compile_sol_extract isCmdLine solf cn stdout = do
  xs <- compile_sol_parse isCmdLine stdout
  let k = s2t $ solf <> ":" <> cn
  let ks = M.keys xs
  let xs' = M.filterWithKey (\k' _ -> T.isSuffixOf k' k) xs
  case M.toAscList xs' of
    [(_, x)] -> Right x
    _ -> Left $ "Expected contracts object to have unique key " <> show k <> " but had " <> show (M.keys xs') <> " from " <> show ks

array :: ToJSON a => [a] -> Value
array = toJSONList

tj :: ToJSON a => a -> Value
tj = toJSON

data OptimizationPolicy = OP
  { opEnabled :: Bool
  , opRuns :: Int
  , opInliner :: Bool
  , opIR :: Bool
  , opSpecialSeq :: Bool
  }

policies :: [OptimizationPolicy]
policies =
  [ OP {opRuns = 1, ..}
  , --, OP { opInliner = False, opRuns = 1, opSpecialSeq = True, .. }
    --, OP { .. }
    --, OP { opInliner = False, .. }
    --, OP { opInliner = False, opRuns = 1, .. }
    OP {opIR = False, ..}
  , OP {opEnabled = False, ..}
  ]
  where
    opIR = True
    opEnabled = True
    opRuns = 1
    opInliner = True
    opSpecialSeq = False

-- | What is compiled: the program's own contract, or a companion, which may
-- import files that only solc knows of, so solc is asked for its sources.
data SolcFor
  = SF_Program
  | SF_Companion EvmVersion
  deriving (Eq)

-- | The EVM that the program's own contract is compiled for, and a companion
-- unless it names another. solc >=0.8.20 defaults to a later one, whose PUSH0
-- opcode is rejected by pre-shanghai chains (and some alt-EVMs).
defaultEvmVersion :: EvmVersion
defaultEvmVersion = "paris"

-- | Those that a companion can name: the default and what the pinned solc has
-- after it. Extend this when solc is upgraded.
companionEvmVersions :: [EvmVersion]
companionEvmVersions = [defaultEvmVersion, "shanghai", "cancun"]

-- | The files that a companion was compiled from, with the Keccak-256 of each.
solSources :: FilePath -> CompiledSolRec -> E [(FilePath, String)]
solSources solf (CompiledSolRec {..}) = metadataSources solf csrMetadata

metadataSources :: FilePath -> Maybe Value -> E [(FilePath, String)]
metadataSources solf = \case
  Just (String t) -> eitherDecodeStrict (TE.encodeUtf8 t) >>= parseEither p
  _ -> Left "solc did not say which files it read"
  where
    p = withObject "metadata" $ \o -> do
      ss <- o .: "sources"
      forM (M.toAscList ss) $ \(k, s) -> do
        h <- s .: "keccak256"
        return (if k == theKey then solf else T.unpack k, h)

try_compile_sol :: SolcFor -> FilePath -> String -> OptimizationPolicy -> IO (E CompiledSolRec)
try_compile_sol for solf cn (OP {..}) = do
  let theKey' = fromString $ T.unpack theKey
  let evm = case for of
        SF_Program -> defaultEvmVersion
        SF_Companion v -> v
  let msteps =
        case opSpecialSeq of
          False -> []
          True ->
            [ ( "optimizerSteps"
              , tj $
                  concat
                    -- Copied from https://github.com/ethereum/solidity/blob/ea78c8fd31b99451e663f06bbb9925da7bc22b03/libsolidity/interface/OptimiserSettings.h#L44
                    -- The names come from https://github.com/ethereum/solidity/blob/ea78c8fd31b99451e663f06bbb9925da7bc22b03/libyul/optimiser/Suite.cpp#L248
                    [ "dhfoDgvulfnTUtnIf" -- None of these can make stack problems worse
                    , "["
                    , "xa[r]EscLM" -- Turn into SSA and simplify
                    , "cCTUtTOntnfDIul" -- Perform structural simplification
                    , "Lcul" -- Simplify again
                    , "Vcul [j]" -- Reverse SSA
                    -- should have good "compilability" property here.
                    , "Tpeul" -- Run functional expression inliner
                    , "xa[rul]" -- Prune a bit more in SSA
                    , "xa[r]cL" -- Turn into SSA again and simplify
                    --, "gvif" -- Run full inliner
                    , "CTUca[r]LSsTFOtfDnca[r]Iulc" -- SSA plus simplify
                    , "]"
                    , "jmul[jul] VcTOcul jmul" -- Make source short and pretty
                    ]
              )
            ]
  -- Also in the verification report
  let settings :: [(Key, Value)]
      settings =
        [ ( "optimizer"
          , object $
              [ ("enabled", tj opEnabled)
              , ("runs", tj opRuns)
              , ( "details"
                , object $
                    [ ("peephole", tj True)
                    , ("inliner", tj opInliner)
                    , ("jumpdestRemover", tj True)
                    , ("orderLiterals", tj True)
                    , ("deduplicate", tj True)
                    , ("cse", tj True)
                    , ("constantOptimizer", tj True)
                    , ("yul", tj True)
                    , ( "yulDetails"
                      , object $
                          [ ("stackAllocation", tj True)
                          ]
                            <> msteps
                      )
                    ]
                )
              ]
          )
        , ("viaIR", tj opIR)
        , ("evmVersion", tj evm)
        , ( "debug"
          , object $
              [ ("revertStrings", "strip")
              , ("debugInfo", array ([] :: [String]))
              ]
          )
        , ( "metadata"
          , object $
              [ ("bytecodeHash", "none")
              ]
          )
        ]
  let spec =
        object $
          [ ("language", "Solidity")
          , ( "sources"
            , object $
                [ ( theKey'
                  , object $
                      [ ("urls", array [solf])
                      ]
                  )
                ]
            )
          , ( "settings"
            , object $
                settings
                  <> [ ( "outputSelection"
                       , object $
                           [ ( "*"
                             , object $
                                 [ ( "*"
                                   , array $
                                       ([ "abi"
                                        , "evm.bytecode.object"
                                        , "evm.deployedBytecode.object"
                                        ]
                                          <> ["metadata" | for /= SF_Program]
                                        :: [String])
                                   )
                                 ]
                             )
                           ]
                       )
                     ]
            )
          ]
  let bp = takeDirectory solf
  (ec, stdout, stderr) <-
    liftIO $
      runSolc ["--allow-paths", bp, "--standard-json"] $
        LB.toStrict $ encode spec
  -- A companion is among the program's sources, where nothing is written.
  when (for == SF_Program) $
    BS.writeFile (solf <> ".solc.json") stdout
  let show_output =
        case stdout == "" of
          True -> stderr
          False -> "STDOUT:\n" <> stdout <> "\nSTDERR:\n" <> stderr
  case ec of
    ExitFailure _ -> return $ Left $ bunpack show_output
    ExitSuccess -> return $ (\r -> r {csrSettings = Just $ object settings}) <$> compile_sol_extract False solf cn stdout

-- | Why there is no compiled contract
data SolcError
  = SE_Failed String
  | -- | It compiles, but no network with Ethereum's limits would deploy it
    SE_TooLarge CodeSize

-- | Whether to accept a contract that is over the limits, with a warning
allowOversizedR :: IORef Bool
allowOversizedR = unsafePerformIO $ newIORef True
{-# NOINLINE allowOversizedR #-}

solcAllowOversized :: Bool -> IO ()
solcAllowOversized = writeIORef allowOversizedR

-- | What is over a limit, if anything. EIP-170 limits the runtime code, and
-- EIP-3860 the creation code, which also holds the constructor. Without the
-- runtime code's length, the creation code is held to the runtime limit, which
-- is stricter.
oversize :: CompiledSolRec -> Maybe CodeSize
oversize (CompiledSolRec {..}) =
  case csrRuntimeLen of
    Just rlen
      | rlen > maxContractLen -> Just $ CodeSize "runtime code" rlen maxContractLen
      | clen > maxInitcodeLen -> Just $ CodeSize "creation code" clen maxInitcodeLen
      | otherwise -> Nothing
    Nothing
      | clen > maxContractLen -> Just $ CodeSize "bytecode" clen maxContractLen
      | otherwise -> Nothing
  where
    clen = hexLen csrCode

-- | Tries each policy until one gives a contract that can be deployed. Only
-- then is it true that the others failed where this one did not, so only then
-- is there a warning about them.
compile_sol_ :: SolcFor -> FilePath -> String -> IO (Either SolcError CompiledSolRec)
compile_sol_ for solf cn = try [] [] policies
  where
    -- `large` has those that compile but are too large.
    try fails large = \case
      opt : more ->
        try_compile_sol for solf cn opt >>= \case
          Right x ->
            case oversize x of
              Nothing -> do
                forM_ (reverse fails) $ emitWarning Nothing . W_SolidityOptimizeFailure . snd
                return $ Right x
              Just cs -> try ((opt, show cs) : fails) ((x, cs) : large) more
          Left bado -> try ((opt, bado) : fails) large more
      [] ->
        case large of
          [] -> return $ Left $ SE_Failed $ "The Solidity compiler failed with the message:\n" <> showFails (reverse fails)
          _ -> do
            let (x, best) = minimumBy (comparing $ hexLen . csrCode . fst) large
            readIORef allowOversizedR >>= \case
              False -> return $ Left $ SE_TooLarge best
              True -> do
                emitWarning Nothing $ W_SolidityTooLarge best
                return $ Right x
    -- Usually every policy fails for the same reason. If not, the last reason
    -- can hide the one that matters. Each then gets one short line, because
    -- `getErrorMessage` cuts what follows 512 characters.
    showFails fails =
      case nub $ map snd fails of
        [e] -> e
        _ -> intercalate "\n" $ map (\(opt, e) -> " * " <> showPolicy opt <> ": " <> summary e) fails
    summary e =
      let l = fromMaybe e $ listToMaybe $ lines $ fromMaybe e $ stripPrefix failedWith e
       in if length l > 90 then take 90 l <> "..." else l
    showPolicy (OP {..}) =
      (if opEnabled then "With optimization" else "Without optimization")
        <> (if opIR then ", through the IR" else "")
