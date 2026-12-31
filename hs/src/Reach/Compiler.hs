{-# OPTIONS_GHC -Wno-name-shadowing #-}

module Reach.Compiler
  ( CompilerConfig (..)
  , compile
  , printKeywordInfo
  )
where

-- We allow name shadowing because we want to use `p` for every program AST
-- to ensure that we don't accidentally use things out of order.

import Control.Exception (onException)
import Control.Monad
import qualified Data.Aeson as Aeson
import qualified Data.Aeson.Types as Aeson
import qualified Data.ByteString as BS
import qualified Data.ByteString.Base16 as B16
import Data.IORef
import Data.List (nub, stripPrefix)
import qualified Data.Map.Strict as M
import Data.Maybe
import qualified Data.Set as S
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import qualified Data.Text.Lazy.IO as LTIO
import GHC.Conc (numCapabilities)
import Reach.APICut
import Reach.AST.Base
import Reach.AST.DL
import Reach.AST.PL
import Reach.AST.SL
import Reach.Backend.JS
import Reach.BigOpt
import Reach.CLike
import Reach.Connector
import Reach.Connector.ALGO
import Reach.Connector.ETH_SolCheck
import Reach.Connector.ETH_Solidity
import Reach.Connector.ETH_solc (solcAllowOversized)
import Reach.Diagnostics
import Reach.EPP
import Reach.EditorInfo
import Reach.EraseLogic
import Reach.Eval
import Reach.FloatAPI
import Reach.Inputs
import Reach.InterferenceGraph
import Reach.Linearize
import Reach.OutputUtil
import Reach.Parser (gatherDeps_top)
import Reach.RematConsts
import Reach.StateDiagram
import Reach.StuckFunds
import Reach.Texty
import Reach.Tools
import Reach.UnsafeUtil
import Reach.Util
import Reach.Verify
import Reach.Verify.Vacuity
import Reach.VerifyReport
import Reach.Verum (isVerumPath)
import Reach.Warning
import System.Directory
import System.Exit
import System.FilePath
import System.IO

data CompilerConfig = CompilerConfig
  { ccOutput :: Outputer
  , ccDotReachDir :: FilePath
  , ccSmtCacheDir :: Maybe FilePath
  , ccSource :: FilePath
  , ccInstallPkgs :: Bool
  , ccTops :: Maybe (S.Set String)
  , ccShouldVerify :: Bool
  , ccStopAfterEval :: Bool
  , ccVerifyTimeout :: Integer
  , ccVerifyFirstFailQuit :: Bool
  , ccSolOnly :: Bool
  , ccVerifyReport :: Bool
  , ccCompanionCheck :: CompanionCheckLevel
  , ccCompanionNoSolver :: Bool
  , ccAllowOversized :: Bool
  , ccAlgoStrict :: Bool
  , ccVerumOnly :: Bool
  }

all_connectors :: Connectors
all_connectors =
  M.fromList $
    map
      (\x -> (conName x, x))
      [ connect_eth
      , connect_algo
      ]

-- The files `--sol` may leave in the output directory for source root `root`:
-- <root>.<app>.{sol,abi.json,errors.json,verify.json,sol.solc.json} plus companion copies
-- <root>.<app>.companion.<Contract>.sol. Removes those whose <app> satisfies
-- `forApp`, matching names exactly so unrelated files are never touched.
-- Without `--sol` it is only the report, so that no report of an earlier compile
-- seems to be about this one.
removeArtifacts :: Bool -> FilePath -> String -> (String -> Bool) -> IO ()
removeArtifacts sol dir root forApp = do
  e <- doesDirectoryExist dir
  when e $ do
    fs <- listDirectory dir
    forM_ (filter isArt fs) $ \f -> removeFile $ dir </> f
  where
    isArt f = fromMaybe False $ do
      rest <- stripPrefix (root <> ".") f
      let (app, x) = break (== '.') rest
      guard $ not (null app) && forApp app
      kind <- stripPrefix "." x
      return $ kind == "verify.json" || (sol && (kind `elem` ["sol", "abi.json", "errors.json", "sol.solc.json"] || isCompanion kind))
    isCompanion k = fromMaybe False $ do
      c <- stripPrefix "companion." k
      cn <- reverse <$> stripPrefix (reverse ".sol") (reverse c)
      return $ not (null cn) && '.' `notElem` cn

-- The apps with a report in the output directory that says that one of these apps
-- deploys them. Their names are not in the command, and a compile that fails early
-- does not get to them.
deployedBy :: FilePath -> String -> (String -> Bool) -> IO (S.Set String)
deployedBy dir root forApp = do
  e <- doesDirectoryExist dir
  fs <- if e then listDirectory dir else return []
  fmap (S.fromList . catMaybes) $
    forM fs $ \f ->
      case reverse <$> (stripPrefix (reverse ".verify.json") . reverse =<< stripPrefix (root <> ".") f) of
        Just app | '.' `notElem` app -> do
          r <- Aeson.decodeStrict <$> BS.readFile (dir </> f)
          return $ do
            by <- Aeson.parseMaybe (Aeson..: "vr_deployedBy") =<< r
            guard $ forApp by
            return app
        _ -> return Nothing

-- `noteWrote` gets the files that `--sol` wrote for an app.
mkCompileProg :: ([FilePath] -> IO ()) -> CompilerConfig -> CompileDLProg
mkCompileProg noteWrote (CompilerConfig {..}) mparent deploys appDescr outputFile dl = do
  unproven_r <- newIORef []
  let asDeployed = DeployedApp (T.pack outputFile) <$> readIORef unproven_r
  let ccOutput' = wrapOutput (T.pack outputFile <> ".") ccOutput
  let interOut l x = mayOutput (ccOutput' False l) $ flip LTIO.writeFile x
  -- We are now inside the main part of the compiler that actually does
  -- something for each DApp.
  putStrLn $ "Compiling " <> appDescr <> "..."
  let showp :: Pretty a => T.Text -> a -> IO a
      showp l x = do
        let x' = pretty x
        let x'' = render x'
        loud $ "showp " <> show l
        interOut l x''
        return x
  p <- showp "dl" dl
  let DLProg {dlp_opts = DLOpts {..}} = p
  when (ccSolOnly && not ccShouldVerify) $
    solDie "verumc: --sol requires verification; it cannot be combined with disabling verification, because --sol output is verified-or-absent by construction"
  dlo_connectors' <-
    case ccSolOnly of
      False -> return dlo_connectors
      True ->
        case M.lookup (conName connect_eth) dlo_connectors of
          Just c -> return $ M.singleton (conName c) c
          Nothing ->
            solDie "verumc: --sol requires the ETH connector, but this application's `connectors` option excludes ETH"
  -- `compile` already swept this source's artifacts before evaluation; sweep
  -- this app's again in case it is compiled outside the requested tops (e.g. a
  -- child app reached via `new Contract`).
  let solArtDir = takeDirectory $ snd $ ccOutput' True "sol"
  let clearArtifacts = removeArtifacts ccSolOnly solArtDir (takeBaseName ccSource) (== outputFile)
  when (ccSolOnly || not ccStopAfterEval) clearArtifacts
  case ccStopAfterEval of
    True -> (,) mempty <$> asDeployed
    False -> do
      -- A DL program can contain control flow and function calls like:
      --
      -- f = () => {
      --   if ( c ) {
      --     commit()
      --     publish(x)
      --   }
      --   commit()
      --   publish(y)
      -- }
      -- f()
      -- f()
      -- k
      --
      -- = dekont
      --
      -- This pass duplicates continuations and inlines function calls. (We
      -- ALSO inline function calls during Eval, but we can't do that for
      -- ones that do communication). So the program looks like:
      --
      -- if (c) {
      --   commit()
      --   publish(x)
      --   if (c) {
      --     commit()
      --     publish(x)
      --     k
      --   } else {
      --     commit()
      --     publish(y)
      --     k
      --   }
      -- } else {
      --   if (c) {
      --     commit()
      --     publish(x)
      --     k
      --   } else {
      --     commit()
      --     publish(y)
      --     k
      --   }
      -- }
      --
      -- This is needed because control-flow and functions are hard for
      -- multiple parts of our compiler to deal with.
      --
      -- First, it is hard for the SMT solver to deal with because we need to
      -- give each variable a unique identifier, so we can't reason about
      -- stacks there. We could linearize there instead if we wanted.
      --
      -- Second, it is hard for end-point projection, because we need to
      -- discover what program state is available at every point. We could
      -- deal with this by making EPP know about stacks.
      --
      -- = defluid
      --
      -- Because it is doing this, linearize ALSO implements fluid-variables
      -- (like `fluid-let` or `parameterize` in Racket). This is used to
      -- store things like the contract balance and the current time. In the
      -- DL program, those things look like `FluidRef(balance)` and
      -- `FluidSet(balance, 55)`, but afterwards are transformed to `v77` and
      -- `let v78 = 55` (and subsequent uses of `balance` become `v78`).
      --
      -- = liftcon
      --
      -- Finally, this pass ALSO moves things up out of "steps" into
      -- "consensus steps", because variables bound in a "step" could have
      -- been defined in consensus and are probably actually used in them.
      -- For example:
      --
      -- let x = 44
      -- commit()
      -- let y = x + 2
      -- publish(z)
      -- check(z == y + x)
      --
      -- We turn that into
      --
      -- let x = 44
      -- let y = x + 2
      -- commit()
      -- publish(z)
      -- check(z == y + x)
      --
      -- Because EPP will only allow consensus steps to use variables defined
      -- in them. It is maybe plausible that the value could be push DOWN
      -- rather than UP
      --
      -- let x = 44
      -- commit()
      -- publish(z)
      -- let y = x + 2
      -- check(z == y + x)
      --
      -- But it doesn't work that way now. It is not apparent that one is
      -- always better than the other (not all uses will use both `x` and
      -- `y`). One thing we do know is that there is only one "UP" but there
      -- could be many "DOWN"s (because of forking and timeouts).
      --
      -- = freshen
      --
      -- Finally, finally, this pass also does alpha-varying of everything
      -- (because dekont can duplicate code) and produces the LL program AST,
      -- which is where we define most of the other work
      --
      p <- showp "ll" =<< linearize showp p
      -- We repeatedly optimize the program during compilation. It is
      -- important to do this in a few different places, which I'll talk
      -- about separately.
      --
      -- Here's how optimization works...
      --
      -- = Optimize
      --
      -- This takes information from the top of the program and propagates it
      -- down. This is where we do things like constant propagation and
      -- deforestation.
      --
      -- = AddCounts
      --
      -- This takes information from the bottom of the program and brings it
      -- up. This is where we discover that variables are not used and can be
      -- removed if they do not have effects.
      --
      -- --
      --
      -- THIS optimization run is to reduce the size of the verification
      -- problem, because SMT solvers are exponential in program size (&
      -- state)
      p <- showp "ol" =<< bigopt (showp, "ol") p
      -- This runs all of the different verifications.
      --
      -- The knowledge checker is basically a graph connected-ness search on
      -- the knowledge graph.
      --
      -- The SMT engine does the standard SMT checking thing.
      -- The action that publishes verify.json (and, under --sol, the
      -- companion copies) for a successful compile. It runs only after code
      -- generation succeeds, so verify.json is the last artifact written and
      -- its presence with `vr_verified: true` implies the rest are complete.
      finishArtifacts <- case ccShouldVerify of
        False -> do
          putStrLn "!!! Verification Disabled.  !!!"
          putStrLn "!!! Assertions NOT checked. !!!"
          putStrLn "!!! This is not safe.       !!!"
          return $ const $ return ()
        True -> do
          -- Before the proofs, which can take minutes
          requireTool T_Z3
          when (ccSolOnly || any ((== "ETH") . conName) dlo_connectors') $
            requireTool T_Solc
          let vo_out = ccOutput'
          let vo_mvcs = doIf dlo_connectors' dlo_verifyPerConnector
          let vo_timeout = ccVerifyTimeout
          let vo_smt_cache = ccSmtCacheDir
          let vo_first_fail_quit = ccVerifyFirstFailQuit
          let vo_verifyArithmetic = dlo_verifyArithmetic
          acc_r <- newIORef $ emptyVerifyReportAccum {vra_cacheEnabled = isJust ccSmtCacheDir}
          let vo_report = Just acc_r
          vo_recorder <- newRecorder
          let wantReport = ccSolOnly || ccVerifyReport
          ec <- verify (VerifyOpts {..}) p
          -- Companion Solidity modules (ContractCode sources) were registered
          -- and SMTChecked while this app was evaluated; drain them here.
          companions0 <- solCheckTakeModules
          let compLabel smr = "companion." <> smr_contract smr <> ".sol"
          let compFp smr = snd $ ccOutput' True $ compLabel smr
          let isSolSrc smr = takeExtension (smr_srcAbs smr) == ".sol"
          let markArt smr =
                case ccSolOnly && isSolSrc smr of
                  True -> smr {smr_artifact = Just $ T.pack $ takeFileName $ compFp smr}
                  False -> smr
          let companions = map markArt companions0
          writeIORef unproven_r $ unprovenCompanions companions
          forM_ companions $ putStrLn . solCheckSummary
          let fatals =
                concatMap
                  (\smr -> map ((,) smr) $ solCheckFatalProps ccCompanionCheck ccSolOnly smr)
                  companions
          let collisions = solCheckCollisions companions
          let accepted = null fatals && null collisions
          let emitted =
                map (snd . ccOutput' True) ["sol", "abi.json", "errors.json"]
                  <> nub [compFp smr | smr <- companions, isJust $ smr_artifact smr]
          -- `solc` is what the connector said about compiling the contract:
          -- the settings, and the creation code in hex.
          let writeReport ok solc =
                when wantReport $ do
                  acc <- readIORef acc_r
                  ri_inputs <- takeInputs ccSource
                  ro_source <- sourceFromHere ccSource
                  let ri_options =
                        RunOptions
                          { ro_sol = ccSolOnly
                          , ro_exports = S.toAscList <$> ccTops
                          , ro_verifyTimeout = ccVerifyTimeout
                          , ro_verifyFailOnce = ccVerifyFirstFailQuit
                          , ro_companionCheck = T.pack $ showCompanionCheckLevel ccCompanionCheck
                          , ro_companionNoSolver = ccCompanionNoSolver
                          , ro_allowOversized = ccAllowOversized
                          , ro_threads = numCapabilities
                          , ..
                          }
                  ri_solc <- forM solc $ \(su_settings, _) -> do
                    su_version <- solCheckSolcVersion
                    return $ SolcUse {..}
                  ri_outputs <-
                    case (ccSolOnly, solc) of
                      (True, Just (_, code)) -> do
                        ou_files <- forM emitted $ \f ->
                          OutputFile (T.pack $ takeFileName f) . sha256Hex <$> BS.readFile f
                        ou_creationCode <-
                          case B16.decodeBase16Untyped $ TE.encodeUtf8 code of
                            Right b -> return $ sha256Hex b
                            Left m -> solDie $ "verumc: solc returned creation code that is not hexadecimal: " <> T.unpack m
                        return $ Just $ Outputs {..}
                      _ -> return Nothing
                  let (_, vrf) = ccOutput' True "verify.json"
                  writeVerifyReport vrf $
                    mkVerifyReport (RunIdentity {..}) (T.pack ccSource) (T.pack outputFile) (T.pack <$> mparent) deploys ok dlo_verifyArithmetic companions acc
                  when (isJust ri_outputs) $ noteWrote $ emitted <> [vrf]
          VerifyReportAccum {..} <- readIORef acc_r
          recordApp $
            AppResult
              { ar_app = outputFile
              , ar_verified = ec == ExitSuccess && accepted
              , ar_verifyArithmetic = dlo_verifyArithmetic
              , ar_proved = vra_succ
              , ar_failed = vra_fail
              , ar_undecided = vra_time
              , ar_omittedRepeats = vra_reps
              }
          -- On failure the report (vr_verified: false) is the only artifact.
          unless (ec == ExitSuccess && accepted) $ writeReport False Nothing
          maybeDie ec
          unless (null fatals) $ solDie $ solCheckFatalMsg fatals
          unless (null collisions) $ do
            dir <- takeDirectory <$> canonicalPath ccSource
            solDie $ solCheckCollisionMsg dir collisions
          -- This relies on the invariants, so it waits until they are proved.
          -- Nothing below reads its answer, except the reports.
          let sfs = stuckFunds p
          cwd <- getCurrentDirectory
          modifyIORef acc_r $ \a ->
            a {vra_stuckFunds = Just $ map (stuckJson $ T.pack . redactAbsStr cwd . show) sfs}
          forM_ (listToMaybe $ concatMap sf_at sfs) $ \at ->
            emitWarning (Just at) $ W_StuckFunds sfs
          -- The same holds for this: it asks a solver of its own.
          mvac <- findVacuous defaultLimits =<< takeRecord vo_recorder
          forM_ mvac $ \(Vacuity {..}) -> do
            modifyIORef acc_r $ \a ->
              a
                { vra_vacuous = Just $ map (vacuousJson $ T.pack . redactAbsStr cwd . show) vac_found
                , vra_vacuousUndecided = Just vac_undecided
                }
            forM_ (listToMaybe vac_found) $ \v ->
              emitWarning (Just $ vc_at v) $ W_Vacuous vac_found
          return $ \solc -> do
            when ccSolOnly $
              forM_ (filter (isJust . smr_artifact) companions) $ \smr -> do
                -- The proofs can have taken minutes, so make sure that this is
                -- still what they are about, and write what was checked.
                b <- BS.readFile $ smr_srcAbs smr
                recordInput IR_Companion (smr_srcAbs smr) b
                BS.writeFile (compFp smr) b
            writeReport True solc
      -- Once we know that we've passed the verification engine, we can
      -- remove variables that only occur in `assert` and `invariant`
      -- statements. The only hard part of this is noticing that some loop
      -- variables can be removed.
      p <- showp "el" =<< erase_logic p
      -- We optimize again because since we just removed logic variables,
      -- there are probably tempories that we can get rid of too.
      p <- showp "eol" =<< bigopt (showp, "eol") p
      -- This is a really simple pass that knows how the DL code generator
      -- works generating API code. That code looks like this:
      --
      -- publish(d)
      -- ... checks about payment ...
      -- switch (d) {
      --  case Buy22: {
      --    ... some more checks ...
      --    setApiDetails("Buy")
      --  }
      -- }
      --
      -- and this pass turns it into
      --
      -- publish(d)
      -- ... checks about payment ...
      -- switch (d) {
      --  case Buy22: {
      --    setApiDetails("Buy")     // <-- moved up
      --    ... some more checks ...
      --  }
      -- }
      --
      -- Maybe we should stick this in Linearize
      --
      p <- showp "flap" =<< floatAPI p
      -- Constants used in a later consensus step are recomputed there
      -- instead of being saved as contract state.
      p <- showp "rc" =<< rematConsts p
      -- This is the end-point projection pass.
      --
      -- The basic idea of end-point projection is to turn
      --
      -- A.publish(x)
      -- let y = x + 1
      -- commit()
      -- B.publish(z)
      -- let u = y + z
      -- commit()
      --
      -- into three programs
      --
      -- A:  publish0(x)    B:
      --     recv0(x')         recv0(x')
      --     let y = x' + 1    let y = x' + 1
      --                       publish1(z)
      --     recv1(z')         recv1(z')
      --     let u = y + z'    let u = y + z'
      --
      -- C:
      --  data State
      --   = S0
      --   | S1 y
      --   | S2 u
      --
      --  m0 :: S0 -> x -> S1
      --  m0 (S0) x = do
      --   let y = x + 1
      --   return $ S1 y
      --
      --  m1 :: S1 -> z -> S2
      --  m1 (S1 y) z = do
      --   let u = y + z
      --   return $ S2 u
      --
      -- Producing A & B is pretty easy, because we are just tracking whether
      -- a given user is sending or receiving, but it is complicated because
      -- there are forks, races, timeouts, loops, and all that exciting
      -- stuff.
      --
      -- Producing C is the harder part. There we need to discover what the
      -- states are and create each one of the state transitions.
      --
      p <- showp "pil" =<< epp p
      -- The C program is a state machine... we can display it as dot
      void $ showp "state.dot" $ stateDiagram p
      -- In the DL code generation, APIs are represented as participant
      -- classes, but we don't want them to have to be attached for the
      -- entire program. So this pass changes an "A"-like program from
      --
      -- recv0
      -- let x = ...
      -- recv1
      -- let y = ...
      -- recv2
      -- let dom = ...
      -- send3(Buy(dom))
      -- ... x, y, dom ...
      -- recv3
      -- recv4
      --
      -- into
      --
      -- let (x, y) = getState
      -- let dom = ...
      -- send3(Buy(dom))
      -- ... x, y, dom ...
      -- recv3
      --
      p <- showp "apc" =<< apicut p
      -- We optimize again at this point, because some values may only be of
      -- interested to some participants, so the A/B/C programs can become
      -- smaller
      p <- showp "pl" =<< bigopt (showp, "pl") p
      p <- showp "cl" =<< clike p
      p <- showp "clig" =<< plp_cpp_mod clig p
      -- Next, we generate the backend code for each one of the connectors
      -- the user asked for. This return "connector info" structures that
      -- basically have the bytecode in them, plus stuff the runtime needs.
      --
      -- This only looks at the "C" piece
      let cgOutput = ccOutput'
      let cgAbi = ccSolOnly
      let cgAlgoStrict = ccAlgoStrict
      solc_r <- newIORef Nothing
      let cgNoteSolc settings code = writeIORef solc_r $ Just (settings, code)
      let cgCfg = ConGenConfig {..}
      -- Under --sol a failure anywhere in code generation (solc errors, the
      -- bytecode size limit, ...) must not leave a partial artifact set.
      let guardSol m =
            case ccSolOnly of
              False -> m
              True -> m `onException` clearArtifacts
      crs <- guardSol $ do
        crs <- forM dlo_connectors' $ \c -> do
          let n = conName c
          loud $ "running connector " <> show n
          conGen c cgCfg $ plp_cpp p
        finishArtifacts =<< readIORef solc_r
        return crs
      -- Those connector info things will be given to the JS code to get
      -- included in the actual backend.
      case ccSolOnly of
        True -> loud $ "skipping backend js (--sol)"
        False -> do
          loud $ "running backend js"
          backend_js ccOutput' crs $ plp_epp p
      (,) crs <$> asDeployed

printKeywordInfo :: IO ()
printKeywordInfo = do
  djp <- gatherDeps_top ReachStdLib False "." False
  e <- evalBundle False all_connectors djp True
  printBaseKeywordInfo $ M.map sss_val $ evEnv e

-- This function is the actual compiler.
--
-- It reads from the environment (for things like debugging) and the actual
-- command-line options.
compile :: CompilerConfig -> IO ()
compile (CompilerConfig {..}) = do
  -- Companion analysis only runs when something consumes it: always at
  -- `require`, and at `warn` only when a report is being emitted. Plain
  -- compiles at the default level are byte-identical to before.
  solCheckSetCfg $
    SolCheckCfg
      { scc_enabled =
          case ccCompanionCheck of
            CCL_Off -> False
            CCL_Require -> True
            CCL_Warn -> ccSolOnly || ccVerifyReport
      , scc_timeout = ccVerifyTimeout
      , scc_noSolver = ccCompanionNoSolver
      }
  -- What `--sol` emits is to be deployed. Otherwise the contract can be for a
  -- local network, which can allow any size.
  solcAllowOversized $ ccAllowOversized || not ccSolOnly
  -- Verum promises that verification cannot be switched off.
  when (isVerumPath ccSource && not ccShouldVerify) $
    solDie "verumc: a Verum program is always verified; it cannot be compiled with verification disabled"
  let source = ReachSourceFile ccSource
  let ccSourceRoot = takeBaseName ccSource
  let ccOutput' = wrapOutput (T.pack $ ccSourceRoot <> ".") ccOutput
  wrote_r <- newIORef []
  let compileProg = mkCompileProg (\fs -> modifyIORef wrote_r (<> fs)) $ CompilerConfig {ccOutput = ccOutput', ..}
  -- Remove every artifact that a previous run left for the apps about to be
  -- compiled, or without --sol their reports, before anything can fail, so an
  -- early failure (parse, eval, a renamed export) never leaves stale output next
  -- to its source. That includes the apps that these deployed then.
  when (ccSolOnly || not (ccStopAfterEval || ccInstallPkgs)) $ do
    let dir = takeDirectory $ snd $ ccOutput' True "sol"
    let isTop app = maybe True (S.member app) ccTops
    children <- deployedBy dir ccSourceRoot isTop
    removeArtifacts ccSolOnly dir ccSourceRoot $ \app -> isTop app || S.member app children
  -- First, we actually read the source files. This function is the only thing
  -- that will read the disk. It produces a "JS Bundle" which is a map from
  -- locations to code. This is so that we don't read the same module code
  -- multiple times and ensure that diamond dependencies share everything. It
  -- makes a DAG of the import relationships and will expose this to the
  -- evaluator so they can be run in order. It mostly exists as a misguided
  -- attempt to risk the IO monad to one place in the compiler, but it is maybe
  -- useful today.
  djp <- gatherDeps_top source ccInstallPkgs ccDotReachDir ccVerumOnly
  when ccInstallPkgs $ exitSuccess
  -- Next, we run the "top-level" of every module. This is going to visit the
  -- modules in topo-order, but it only evaluates things that are at the
  -- top-level. It basically returns a structure that can be used to actually
  -- compile `Reach.App` structures.
  --
  -- `shared_lifts` are basically the module-level bindings that are
  -- available for every DApp. (The word "lifts" is used in reference to
  -- Racket's `syntax-local-lift`. Remember, Reach is basically a Scheme
  -- interpreter where most of the primitives are constructing a residual
  -- program in the "DL" language. Creating a statement in that language is
  -- called "lifting".)
  evald <- evalBundle ccSolOnly all_connectors djp False
  -- Companions that were named outside every app
  solCheckShareModules

  -- This does a tiny bit more environment setup and it restricts the set of
  -- DApps that get compiled to the ones passed at the command-line. This is
  -- mostly boring administrative stuff and not interesting compilation.
  (avail, compileDApp) <- prepareDAppCompiles compileProg evald
  -- This compileDApp function came out of `prepareDAppCompiles` and it
  -- embeds a call to Eval/Core, but shares the module state from
  -- `shared_lifts`. This is going to do evaluation of the source (or SL)
  -- program and produce the residual DL program. SL is Scheme with JS
  -- syntax and DL is basically ML with a bunch of DApp specific ideas.
  --
  -- `compileProg` is embedded into `compileDApp`, and will be called on
  -- the resulting DLProg.
  mapM_ compileDApp $ S.toAscList $ fromMaybe avail ccTops
  -- Only now, because a later app can be refused.
  mapM_ (putStrLn . ("Wrote " <>)) . nub =<< readIORef wrote_r

-- | The path to the program from the working directory, if it is below it.
sourceFromHere :: FilePath -> IO (Maybe FilePath)
sourceFromHere fp = do
  here <- getCurrentDirectory
  p <- pathFrom here <$> makeAbsolute fp
  return $ case splitDirectories p of
    ".." : _ -> Nothing
    _ -> Just p

-- | Refuse to go on, for a reason that is not a coded error.
solDie :: String -> IO a
solDie msg = do
  recordStop msg
  hPutStrLn stderr msg
  exitWith $ ExitFailure 1

doIf :: a -> Bool -> Maybe a
doIf b = \case
  True -> Just b
  False -> Nothing
