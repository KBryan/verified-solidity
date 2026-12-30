-- | Machine-readable diagnostics: one JSON document per run of the compiler,
-- written by @reachc --diagnostics FILE@ for tools and AI agents.
--
-- Everything here only observes. Nothing in the compiler reads a recorded
-- diagnostic back, so this module cannot change what is proved or emitted.
-- A field that the compiler has no evidence for is @null@: there is a
-- counterexample only when the solver returned a model, and a column only
-- when it refers to the source the user wrote.
--
-- The shape of the document is a public interface, described in
-- @docs/src/guide/compiler-diagnostics/index.md@. Adding a field keeps
-- 'schemaVersion'; renaming, removing or changing the meaning of one does
-- not.
module Reach.Diagnostics
  ( Diagnostic (..)
  , DiagStatus (..)
  , PossibleFault (..)
  , Binding (..)
  , AppResult (..)
  , fromCompilationError
  , theoremCategory
  , unknownStatus
  , recordDiagnostic
  , recordApp
  , recordStop
  , recordEnvironment
  , writeDiagnostics
  , sourceJson
  )
where

import Control.Exception
import Data.Aeson
import Data.Aeson.Encode.Pretty
import qualified Data.ByteString.Char8 as B
import qualified Data.ByteString.Lazy as BL
import Data.Char (isSpace, toLower)
import Data.IORef
import Data.List (dropWhileEnd, isInfixOf, isPrefixOf, isSuffixOf)
import Data.Maybe
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import qualified Data.Text.Encoding.Error as TE
import Language.JavaScript.Parser (TokenPosn (..))
import Reach.AST.Base
import Reach.BuildInfo
import Reach.OutputUtil
import Reach.StuckFunds
import Reach.Util
import Reach.Verify.Vacuity (Vacuous (..))
import Safe (atMay)
import System.Directory
import System.FilePath
import System.IO.Unsafe (unsafePerformIO)

schemaVersion :: String
schemaVersion = "1.0"

-- | What a warning about a program that verified has found
data PossibleFault
  = PF_StuckFunds [StuckFunds]
  | PF_Vacuous [Vacuous]
  deriving (Eq, Show)

-- | What is known about the claim a diagnostic is about.
data DiagStatus
  = -- | The claim is false (the solver has a counterexample), or the program
    -- is not valid
    DS_Failed
  | -- | The solver ran out of time: the claim may be true or false
    DS_Timeout
  | -- | The solver gave up for another reason: the claim may be true or false
    DS_Unknown
  | -- | A warning about a program that verified: no claim was refuted
    DS_Possible PossibleFault
  | -- | The compiler, not the program, went wrong
    DS_Error
  deriving (Eq, Show)

instance ToJSON DiagStatus where
  toJSON = \case
    DS_Failed -> "failed"
    DS_Timeout -> "timeout"
    DS_Unknown -> "unknown"
    DS_Possible _ -> "possible"
    DS_Error -> "error"

-- | A value in a counterexample, or a step of an obligation's derivation.
data Binding = Binding
  { bi_name :: Maybe String -- the name in the source, when there is one
  , bi_variable :: String -- unique within the diagnostic
  , bi_expression :: String
  , bi_value :: Maybe String
  , bi_at :: Maybe SrcLoc
  }

data Diagnostic = Diagnostic
  { dg_code :: Maybe String
  , dg_severity :: String
  , dg_phase :: String
  , dg_category :: String
  , dg_status :: DiagStatus
  , dg_message :: String
  , dg_at :: SrcLoc
  , dg_stack :: [SLCtxtFrame]
  , dg_theorem :: Maybe String
  , dg_label :: Maybe String -- the message the claim was written with
  , dg_mode :: Maybe String
  , dg_obligation :: Maybe String
  , dg_derivation :: [Binding]
  , dg_counterexample :: Maybe [Binding]
  , dg_solverReason :: Maybe String
  , dg_alternatives :: [String]
  }

data AppResult = AppResult
  { ar_app :: String
  , ar_verified :: Bool
  , ar_verifyArithmetic :: Bool
  , ar_proved :: Int
  , ar_failed :: Int
  , ar_undecided :: Int
  , ar_omittedRepeats :: Int
  }

instance ToJSON AppResult where
  toJSON (AppResult {..}) =
    object
      [ "app" .= ar_app
      , "verified" .= ar_verified
      , "verifyArithmetic" .= ar_verifyArithmetic
      , "theorems"
          .= object
            [ "total" .= (ar_proved + ar_failed + ar_undecided)
            , "proved" .= ar_proved
            , "failed" .= ar_failed
            , "undecided" .= ar_undecided
            , "omittedRepeats" .= ar_omittedRepeats
            ]
      ]

-- Diagnostics come from the evaluator's warnings, the verifier and the
-- exception that ends a compile, which share no environment, so they meet in
-- one global, as the companion checker's modules do.
diagRef :: IORef ([Diagnostic], [AppResult])
diagRef = unsafePerformIO $ newIORef ([], [])
{-# NOINLINE diagRef #-}

recordDiagnostic :: Diagnostic -> IO ()
recordDiagnostic d = modifyIORef diagRef $ \(ds, as) -> (d : ds, as)

recordApp :: AppResult -> IO ()
recordApp a = modifyIORef diagRef $ \(ds, as) -> (ds, a : as)

-- | Record why the compiler is about to exit, for a refusal that is not a
-- coded error.
recordStop :: String -> IO ()
recordStop = recordDiagnostic . plain "driver" "refused" DS_Failed

-- | The same, when the fault is in the installation and not in the program.
recordEnvironment :: String -> IO ()
recordEnvironment = recordDiagnostic . plain "driver" "environment" DS_Error

plain :: String -> String -> DiagStatus -> String -> Diagnostic
plain dg_phase dg_category dg_status dg_message =
  Diagnostic
    { dg_code = Nothing
    , dg_severity = "error"
    , dg_at = mempty
    , dg_stack = []
    , dg_theorem = Nothing
    , dg_label = Nothing
    , dg_mode = Nothing
    , dg_obligation = Nothing
    , dg_derivation = []
    , dg_counterexample = Nothing
    , dg_solverReason = Nothing
    , dg_alternatives = []
    , ..
    }

-- | A coded error or warning.
fromCompilationError :: String -> SrcLoc -> [SLCtxtFrame] -> CompilationError -> Diagnostic
fromCompilationError sev at stack (CompilationError {..}) =
  (plain phase category status ce_errorMessage)
    { dg_code = Just ce_errorCode
    , dg_severity = sev
    , dg_at = at
    , dg_stack = stack
    , dg_alternatives = ce_suggestions
    }
  where
    status = if phase == "internal" then DS_Error else DS_Failed
    pre = takeWhile (`notElem` ['0' .. '9']) ce_errorCode
    (phase, category) = case pre of
      "RP"
        | ce_errorCode == "RP0014" -> ("parse", "verum_syntax_or_refusal")
        | ce_errorCode `elem` ["RP0015", "RP0016"] -> ("parse", "import")
        | otherwise -> ("parse", "syntax")
      "RI" -> ("parse", "import")
      "RE" -> ("evaluation", "invalid_program")
      "RV" -> ("verification", "assertion")
      "RL" -> ("linearization", "invalid_program")
      "REP" -> ("projection", "invalid_program")
      "RAPI" -> ("projection", "invalid_program")
      "RETH" -> ("codegen", "backend")
      "RA" -> ("codegen", "backend")
      "RC" -> ("codegen", "backend")
      "RW" -> ("evaluation", "warning")
      "RX" -> ("internal", "internal_compiler_error")
      _ -> ("compile", "other")

-- | The kind of a claim, from the message the compiler gave it. Only the
-- compiler's own messages are listed; a claim the user wrote is an
-- "assertion".
theoremCategory :: Maybe B.ByteString -> String
theoremCategory = \case
  Nothing -> "assertion"
  Just m
    | m `elem` ["add overflow", "mul overflow", "cast overflow", "Bytes.fromUInt overflow"] -> "arithmetic_overflow"
    | m == "sub wraparound" -> "arithmetic_underflow"
    | m == "div by zero" -> "division_by_zero"
    | "balance sufficient for " `B.isPrefixOf` m -> "insufficient_balance"
    | "balance zero at " `B.isPrefixOf` m -> "funds_left_in_contract"
    | "refinement on `" `B.isPrefixOf` m -> "refinement_violation"
    | otherwise -> "assertion"

-- | Z3 reports a tactic stopped by its time limit as "timeout" or
-- "canceled"; anything else (such as "incomplete") is not about time.
unknownStatus :: Maybe String -> DiagStatus
unknownStatus = \case
  Just r | any (`isInfixOf` map toLower r) ["timeout", "canceled", "resource"] -> DS_Timeout
  _ -> DS_Unknown

-- | Advice that follows from the kind of claim alone. It never proposes
-- assuming the claim.
suggestion :: Diagnostic -> Maybe String
suggestion (Diagnostic {..}) =
  case dg_status of
    DS_Failed -> lookup dg_category failed
    DS_Timeout -> Just "The solver ran out of time, so this claim is neither proved nor refuted. Simplify the claim or the values it depends on, or raise --verify-timeout. Nothing is emitted under --sol until it is proved."
    DS_Unknown -> Just "The solver gave up, so this claim is neither proved nor refuted. Restate it with simpler arithmetic (nonlinear multiplication and division are the usual cause), or add an intermediate `assert`."
    DS_Possible _ -> lookup dg_category heuristic
    DS_Error -> Nothing
  where
    heuristic =
      [ ("stuck_funds", "Give the money another way out: let anyone take the step that pays it, or add a deadline after which someone else can. If the program never holds money there, say so with `balance() == 0` in the loop's invariant.")
      , ("vacuous_proof", "Compare the condition at this line with those before it: they cannot all be true, so this step always fails. Correct whichever is wrong. If the step is meant to be impossible, ignore this.")
      ]
    failed =
      [ ("insufficient_balance", "Require the obligation before the transfer: `check` it when the amount is received, or transfer only inside an `if` that implies it. If the program already implies it, state how the balance relates to your state in the loop's invariant.")
      , ("arithmetic_overflow", "Bound the operands before this operation: `check` the obligation when the values are received, or compute inside an `if` that implies it.")
      , ("arithmetic_underflow", "Require the obligation (the subtrahend is at most the minuend) before subtracting, with `check` when the value is received or an `if` around the subtraction.")
      , ("division_by_zero", "Require the divisor to be nonzero before dividing.")
      , ("refinement_violation", "Make the value satisfy the refinement where it is passed or returned; `callStack` gives the call. Require it with `check` when it is received, or pass it only inside an `if` that implies it.")
      , ("funds_left_in_contract", "Some path ends the program while the contract still holds funds. Transfer the remaining balance on every path, including timeouts.")
      , ("invariant_not_established", "The invariant is false for the loop's initial state. Correct the initial state or the invariant.")
      , ("invariant_not_preserved", "One round can make the invariant false. Correct the next state, require what the round relies on with `check`, or correct the invariant.")
      , ("honest_requirement", "An honest participant can reach this `check` with values that fail it. Establish the same condition in that participant's local step or `when`, before it publishes.")
      , ("information_leak", "The participant can learn the value. Publish only a commitment to it until it may be known.")
      ]

--- The document

-- | Write the document for a finished run. The exception is the one the
-- compile ended with, if any.
writeDiagnostics :: FilePath -> FilePath -> Maybe SomeException -> IO ()
writeDiagnostics fp src mexn = do
  (rds, ras) <- readIORef diagRef
  let ds0 = reverse rds
  let as = reverse ras
  let ds = ds0 <> maybe [] (fromExn ds0) mexn
  cwd <- getCurrentDirectory
  djs <- mapM (diagJson cwd) ds
  let errs = filter ((== "error") . dg_severity) ds
  let undecided d = dg_status d `elem` [DS_Timeout, DS_Unknown]
  let outcome :: String
      outcome
        | isNothing mexn = "success"
        | any ((== "environment") . dg_category) errs = "environment_error"
        | any ((== DS_Error) . dg_status) errs || null errs = "internal_error"
        | all undecided errs = "undecided"
        | otherwise = "rejected"
  atomicWriteFile BL.writeFile fp $
    (<> "\n") . encodePretty' (defConfig {confCompare = compare}) $
      object
        [ "schemaVersion" .= schemaVersion
        , "compiler" .= compilerJson
        , "source" .= redactAbsStr cwd src
        , "outcome" .= outcome
        , "verified" .= (isNothing mexn && not (null as) && all ar_verified as)
        , "apps" .= as
        , "diagnostics" .= djs
        ]

fromExn :: [Diagnostic] -> SomeException -> [Diagnostic]
fromExn ds0 e
  | Just (CompileErrorException {..}) <- fromException e =
    [fromCompilationError "error" cee_at cee_stack cee_error]
  -- The verifier and `recordStop` have already said why.
  | any ((== "error") . dg_severity) ds0 = []
  | Just (ErrorCall m) <- fromException e =
    [plain "internal" "internal_compiler_error" DS_Error $ trim m]
  | Just (ioe :: IOException) <- fromException e =
    [plain "driver" "environment" DS_Error $ show ioe]
  | otherwise =
    [plain "driver" "stopped" DS_Error $ "The compiler stopped without a coded error: " <> trim (show e) <> ". See its standard error."]
  where
    trim = dropWhileEnd isSpace . dropWhile isSpace

diagJson :: FilePath -> Diagnostic -> IO Value
diagJson cwd d@(Diagnostic {..}) = do
  (src, stack) <- sourceJson cwd exactColumn dg_at dg_stack
  cex <- mapM (mapM binding) dg_counterexample
  der <- mapM binding dg_derivation
  stuck <- case dg_status of
    DS_Possible (PF_StuckFunds sfs) -> Just <$> mapM stuckJson sfs
    _ -> return Nothing
  vacuous <- case dg_status of
    DS_Possible (PF_Vacuous vs) -> Just <$> mapM vacuousJson vs
    _ -> return Nothing
  return $
    object
      [ "code" .= dg_code
      , "severity" .= dg_severity
      , "phase" .= dg_phase
      , "category" .= dg_category
      , "status" .= dg_status
      , "message" .= redactAbsStr cwd dg_message
      , "source" .= src
      , "callStack" .= stack
      , "theorem" .= dg_theorem
      , "label" .= dg_label
      , "participantModel" .= dg_mode
      , "obligation" .= dg_obligation
      , "derivation" .= der
      , "counterexample" .= cex
      , "solverReason" .= dg_solverReason
      , "alternatives" .= dg_alternatives
      , "stuckFunds" .= stuck
      , "vacuous" .= vacuous
      , "suggestion" .= suggestion d
      ]
  where
    -- Verum's own errors carry Verum columns. Later phases see the lowered
    -- text, which keeps lines but not columns.
    exactColumn = dg_code == Just "RP0014"
    stuckJson (StuckFunds {..}) = do
      ats <- filter (/= Null) <$> mapM (locJson cwd False) sf_at
      return $
        object
          [ "currency" .= fromMaybe "network" sf_currency
          , "needs" .= sf_needs
          , "onlyPayer" .= sf_onlyPayer
          , "waitsAt" .= ats
          ]
    vacuousJson (Vacuous {..}) = do
      at <- locJson cwd False vc_at
      return $
        object
          [ "source" .= at
          , "label" .= vc_label
          , "cause" .= vc_cause
          , "participantModel" .= vc_mode
          ]
    binding (Binding {..}) = do
      at <- maybe (return Null) (locJson cwd False) bi_at
      return $
        object
          [ "name" .= bi_name
          , "variable" .= bi_variable
          , "expression" .= redactAbsStr cwd bi_expression
          , "value" .= bi_value
          , "source" .= at
          ]

-- | Where in the program something is, and the calls that lead there. What is
-- inside the standard library is given where the program calls it.
sourceJson :: FilePath -> Bool -> SrcLoc -> [SLCtxtFrame] -> IO (Value, [Value])
sourceJson cwd exactColumn at fs = do
  src <- locJson cwd exactColumn at
  stack <- filter (/= Null) <$> mapM frame (filter written fs)
  callers <- filter (/= Null) <$> mapM (locJson cwd False . srclocOf) fs
  return (if src == Null then fromMaybe Null (listToMaybe callers) else src, stack)
  where
    -- The compiler wraps blocks in functions that it calls on the spot; those
    -- calls are not in the source.
    written (SLC_CloApp call_at clo_at mname) =
      isJust mname || srcloc_line_col call_at /= srcloc_line_col clo_at
    frame (SLC_CloApp call_at clo_at mname) = do
      c <- locJson cwd False call_at
      f <- locJson cwd False clo_at
      return $ case c of
        Null -> Null
        _ -> object ["function" .= mname, "calledAt" .= c, "definedAt" .= f]

-- | A location in a file, with the text of the line. Null for a location that
-- is not in a file.
locJson :: FilePath -> Bool -> SrcLoc -> IO Value
locJson cwd exactColumn (SrcLoc _ mpos msrc) =
  case (msrc, mpos) of
    (Just (ReachSourceFile fp), Just (TokenPn _ l c)) -> do
      e <- doesFileExist fp
      ls <- case e of
        False -> return []
        True -> lines . T.unpack . TE.decodeUtf8With TE.lenientDecode <$> B.readFile fp
      let col = if isVerum fp && not exactColumn then Nothing else Just c
      -- When line 1 of a Verum file has only the version, any code there was
      -- added by the compiler.
      let added = isVerum fp && l == 1 && not exactColumn && maybe False (notElem ';') (atMay ls 0)
      return $ case added of
        True -> Null
        False ->
          object
            [ "file" .= rel fp
            , "line" .= l
            , "column" .= col
            , "excerpt" .= fmap (dropWhile isSpace) (atMay ls (l - 1))
            ]
    _ -> return Null
  where
    isVerum = (".verum" `isSuffixOf`)
    rel fp =
      let fp' = normalise fp
       in if (cwd <> "/") `isPrefixOf` fp' then drop (length cwd + 1) fp' else fp'
