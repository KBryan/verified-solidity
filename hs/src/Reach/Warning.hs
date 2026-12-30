module Reach.Warning
  ( Warning (..)
  , CodeSize (..)
  , Deprecation (..)
  , emitWarning
  )
where

import Data.Char (toLower, toUpper)
import Data.List (intercalate, nub)
import Data.List.Extra (splitOn)
import Data.Maybe (fromMaybe)
import GHC.Generics
import Reach.AST.Base (ErrorMessageForJson, ErrorSuggestions (..), HasErrorCode (..), SrcLoc, getErrorMessage, makeCompilationError, makeErrorJson, srcloc_line_col)
import Reach.Diagnostics (DiagStatus (..), Diagnostic (..), PossibleFault (..), fromCompilationError, recordDiagnostic)
import Reach.StuckFunds
import Reach.UnsafeUtil (unsafeIsErrorFormatJson, unsafeTermSupportsColor)
import Reach.Verify.Vacuity (Vacuous (..))
import qualified System.Console.Pretty as TC
import System.IO (hPutStrLn)
import System.IO.Extra (stderr)

capitalized :: String -> String
capitalized [] = []
capitalized (h : t) = toUpper h : map toLower t

snakeToCamelCase :: [Char] -> [Char]
snakeToCamelCase name = case splitOn "_" name of
  [] -> name
  h : t -> camlCase h t
    where
      camlCase _ [] = ""
      camlCase acc (h' : t') = acc <> capitalized h' <> camlCase acc t'

data Deprecation
  = D_ParticipantTuples
  | D_SnakeToCamelCase String
  | D_ReachAppArgs
  | D_UntypedTimeArg
  | D_Replaced String String
  | D_UntrustworthyMaps
  deriving (Eq)

-- | The size of a contract's code that is over a limit, in bytes
data CodeSize = CodeSize
  { cs_what :: String
  , cs_len :: Int
  , cs_limit :: Int
  }
  deriving (Eq, Generic)

instance Show CodeSize where
  show (CodeSize {..}) = "its " <> cs_what <> " is " <> show cs_len <> " bytes, and the limit is " <> show cs_limit

data Warning
  = W_Deprecated Deprecation
  | W_SolidityOptimizeFailure String
  | W_ALGOUnsupported [String]
  | W_ALGOConservative [String]
  | W_NoPublish
  | W_ExternalObject
  | W_NetworkSeconds
  | -- | Not empty
    W_StuckFunds [StuckFunds]
  | -- | The tool, the version found if it says, and the one that is needed
    W_ToolVersion String (Maybe String) String
  | W_SolidityTooLarge CodeSize
  | -- | Not empty
    W_Vacuous [Vacuous]
  deriving (Eq, Generic, ErrorMessageForJson)

instance HasErrorCode Warning where
  errPrefix = const "RW"
  errIndex = \case
    W_Deprecated {} -> 0
    W_SolidityOptimizeFailure {} -> 1
    W_ALGOUnsupported {} -> 2
    W_ALGOConservative {} -> 3
    W_NoPublish {} -> 4
    W_ExternalObject {} -> 5
    W_NetworkSeconds {} -> 6
    W_StuckFunds {} -> 7
    W_ToolVersion {} -> 8
    W_SolidityTooLarge {} -> 9
    W_Vacuous {} -> 10

instance ErrorSuggestions Warning where
  errorSuggestions w = case w of
    W_Deprecated deprecation -> case deprecation of
      D_Replaced old new -> (Just old, [new])
      D_UntypedTimeArg -> (Nothing, ["relativeTime", "absoluteTime", "relativeSecs", "absoluteSecs"])
      D_SnakeToCamelCase name -> (Just name, [snakeToCamelCase name])
      _ -> (Nothing, [])
    _ -> (Nothing, [])

instance Show Deprecation where
  show = \case
    D_ParticipantTuples ->
      "Declaring Participants with a tuple is now deprecated. "
        <> "Please use `Participant(name, interface)` or `ParticipantClass(name, interface)`."
    D_SnakeToCamelCase name ->
      let name' = snakeToCamelCase name
       in "`" <> name <> "` is now deprecated. It has been renamed from snake case to camel case. Use `" <> name' <> "`."
    D_ReachAppArgs ->
      "Declaring a `Reach.App` with 3 arguments is now deprecated. Please specify one thunk."
    D_UntypedTimeArg ->
      "Using a bare value as a time argument is now deprecated. Please use relativeTime, absoluteTime, relativeSecs, or absoluteSecs."
    D_Replaced o n ->
      "`" <> o <> "` is now deprecated. Use `" <> n <> "`."
    D_UntrustworthyMaps ->
      "The `untrustworthyMaps` option is deprecated. All maps are now trustworthy."

instance Show Warning where
  show = \case
    W_Deprecated d -> show d
    W_SolidityOptimizeFailure msg ->
      "The Solidity compiler, run with optimization, fails on this program, but succeeds without optimization. This indicates a problem with Solidity that Reach is not working around; typically, because it is not possible to do so. You could report this error to Solidity (or Reach). If you do so, this is the message from Solidity:\n" <> msg
    W_ALGOUnsupported rs ->
      "Compiler instructed to emit for Algorand, but we can statically determine that this program will not work on Algorand, because:\n" <> (intercalate "\n" $ map (" * " <>) rs)
    W_ALGOConservative rs ->
      "Compiler instructed to emit for Algorand, but the conservative analysis found these potential problems:\n" <> (intercalate "\n" $ map (" * " <>) rs)
    W_NoPublish -> "There are no publications in the application."
    W_ExternalObject -> "The `Object` type's format is controlled by Reach; you may want to use `Struct` instead for external interfaces, so you can mandate and document the format."
    W_NetworkSeconds -> "This program uses network seconds, which are unreliable on most consensus networks. You should read the article about this warning to ensure that you understand the risks of building on them."
    W_StuckFunds sfs -> "Money can get stuck in this program:\n" <> showStuckFunds sfs <> "This is a warning, not a proof, and a program without it can have the same problem."
    W_ToolVersion t found pinned ->
      "This compiler is tested with " <> t <> " " <> pinned <> ", but the `" <> t <> "` on your PATH " <> maybe "does not say which version it is" ("is version " <>) found <> ". What it proves or emits can differ."
    W_SolidityTooLarge cs ->
      "This contract is too large to deploy on Ethereum: " <> show cs <> ". Only a network that allows larger contracts will accept it."
    W_Vacuous vs -> "Some proofs hold only because a step can never succeed:\n" <> showVacuous vs <> "What follows was proved about something that cannot happen. The lack of this warning is not a proof that a step can succeed."

-- | `getErrorMessage` cuts long messages short, so this leaves out the lines
-- that would not fit; the reports have them all.
showSome :: Int -> [String] -> String
showSome room ls = concat shown <> rest
  where
    shown = map snd $ takeWhile ((<= room) . fst) $ zip (scanl1 (+) $ map length ls) ls
    rest = case length ls - length shown of
      0 -> ""
      n -> " * " <> (if null shown then "" else "and ") <> show n <> (if null shown then "" else " more") <> ", listed by --diagnostics and in verify.json\n"

-- | One line for each claim that contradicts what comes before it
showVacuous :: [Vacuous] -> String
showVacuous = showSome 220 . map line
  where
    line (Vacuous {..}) =
      let place = case srcloc_line_col vc_at of
            l : _ -> "line " <> show l
            _ -> "some step"
          name = maybe "" (\m -> ", " <> show m) vc_label
          who = if vc_honest then " This is when all participants are honest." else ""
       in " * After " <> place <> name <> ": the conditions up to there cannot all be true." <> who <> "\n"

-- | One line for each account
showStuckFunds :: [StuckFunds] -> String
showStuckFunds = showSome 310 . map line
  where
    line (StuckFunds {..}) =
      let money = maybe "its network tokens" (\t -> if ' ' `elem` t then t else "its " <> named t) sf_currency
          who = case sf_needs of
            Nothing -> "no step pays out " <> money
            Just w -> "it needs " <> named w <> " to pay out " <> money
          payer = if sf_onlyPayer then " (nobody else pays in)" else ""
       in " * Waiting at " <> places sf_at <> ", " <> who <> payer <> ".\n"
    -- Without a name in the source, it is described: "the token set at line 9".
    named w = if ' ' `elem` w then w else "`" <> w <> "`"
    places ats =
      case nub [l | at <- ats, l : _ <- [srcloc_line_col at]] of
        [] -> "some step"
        [l] -> "line " <> show l
        ls'
          | length ls' > 4 -> "lines " <> intercalate ", " (map show $ take 3 ls') <> " and " <> show (length ls' - 3) <> " more"
          | otherwise -> "lines " <> intercalate ", " (map show $ init ls') <> " and " <> show (last ls')

emitWarning :: Maybe SrcLoc -> Warning -> IO ()
emitWarning at d = do
  let at_ = fromMaybe mempty at
  let diag = fromCompilationError "warning" at_ [] $ makeCompilationError at_ d []
  recordDiagnostic $ case d of
    -- Nothing was refuted, so this must not say "failed".
    W_StuckFunds sfs ->
      diag
        { dg_phase = "analysis"
        , dg_category = "stuck_funds"
        , dg_status = DS_Possible $ PF_StuckFunds sfs
        }
    W_Vacuous vs ->
      diag
        { dg_phase = "verification"
        , dg_category = "vacuous_proof"
        , dg_status = DS_Possible $ PF_Vacuous vs
        }
    -- It is about the installation, and the program may be right.
    W_ToolVersion {} ->
      diag
        { dg_phase = "driver"
        , dg_category = "environment"
        , dg_status = DS_Error
        }
    _ -> diag
  case unsafeIsErrorFormatJson of
    True ->
      hPutStrLn stderr $ "warning: " ++ makeErrorJson (fromMaybe mempty at) d [""]
    False -> do
      let msg =
            case at of
              Just at' -> getErrorMessage [] at' True d
              Nothing -> do
                let hasColor = unsafeTermSupportsColor
                let style s = if hasColor then TC.style s else id
                let color s = if hasColor then TC.color s else id
                style TC.Bold (color TC.Yellow "WARNING") <> ": " <> show d
      hPutStrLn stderr msg
