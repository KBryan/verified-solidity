module Reach.Eval
  ( evalBundle
  , CompileDLProg
  , prepareDAppCompiles
  , Evald
  , evEnv
  )
where

import Control.Monad.Extra
import Control.Monad.Reader
import qualified Data.ByteString as B
import Data.IORef
import Data.List.Extra (groupSort, nubOrdOn)
import qualified Data.Map.Strict as M
import Data.Maybe (fromMaybe)
import qualified Data.Set as S
import Language.JavaScript.Parser
import Reach.AST.Base
import Reach.AST.DL
import Reach.AST.DLBase
import Reach.AST.SL
import Reach.Connector
import Reach.Connector.ETH_SolCheck (solCheckNested)
import Reach.Counter
import Reach.Eval.Core
import Reach.Eval.Error
import Reach.Eval.Module
import Reach.Eval.Types
import Reach.JSUtil
import Reach.Pandemic
import Reach.Parser
import Reach.UnsafeUtil (unsafeNub)
import Reach.Util
import Reach.VerifyReport (DeployedApp (..))
import Reach.Warning

compileDApp :: DLStmts -> DLSExports -> CompileProg -> SLVal -> App DLProg
compileDApp shared_lifts exports compileProg (SLV_Prim (SLPrim_App_Delay at top_s (top_env, top_use_strict) _ _)) = locAt (srcloc_lab "compileDApp" at) $ do
  let (JSBlock _ top_ss _) = jsStmtToBlock top_s
  setSt $
    SLState
      { st_mode = SLM_AppInit
      , st_live = False
      , st_pdvs = mempty
      , st_after_ctor = True
      , st_after_first = False
      , st_toks = mempty
      , st_toks_c = mempty
      , st_tok_pos = mempty
      , st_api_returned = mempty
      }
  let sco =
        SLScope
          { sco_ret = Nothing
          , sco_must_ret = RS_CannotReturn
          , sco_while_vars = Nothing
          , sco_penvs = mempty
          , sco_cenv = top_env
          , sco_use_strict = top_use_strict
          , sco_use_unstrict = False
          }
  init_dlo <- readDlo id
  envr <- liftIO $ newIORef $ AppEnv mempty init_dlo mempty mempty
  resr <- liftIO $ newIORef $ AppRes mempty mempty mempty mempty mempty mempty mempty mempty
  appr <- liftIO $ newIORef $ AIS_Init envr resr
  mape <- liftIO $ makeMapEnv
  e_droppedAsserts' <- (liftIO . dupeCounter) =<< (e_droppedAsserts <$> ask)
  (these_lifts, final_dlo) <- captureLifts $
    locSco sco $
      local
        (\e ->
           e
             { e_appr = Right appr
             , e_mape = mape
             , e_droppedAsserts = e_droppedAsserts'
             , e_compileProg = compileProg
             })
        $ do
          void $ evalStmt top_ss
          flip when doExit =<< readSt st_live
          readDlo id
  fin_toks <- readSt st_toks
  didPublish <- readSt st_after_first
  unless (didPublish || null top_ss) $
    liftIO . emitWarning (Just at) $ W_NoPublish
  let final = shared_lifts <> these_lifts
  let final_dlo' =
        final_dlo
          { dlo_bals = 1 + length fin_toks
          , dlo_droppedAsserts = e_droppedAsserts'
          }
  AppRes {..} <- liftIO $ readIORef resr
  aliases <- verifyApiAliases ar_api_alias
  dli_maps <- liftIO $ readIORef $ me_ms mape
  let dli = DLInit {..}
  let sps_ies = ar_pie
  let sps_apis = ar_isAPI
  let sps = SLParts {..}
  infectsR <- asks e_infections
  final' <- liftIO $ flip pan_ final =<< readIORef infectsR
  let dlp_at = at
  let dlp_opts = final_dlo'
  let dlp_parts = sps
  let dlp_init = dli
  let dlp_exports = exports
  let dlp_views = ar_views
  let dlp_apis = ar_apis
  let dlp_aliases = aliases
  let dlp_events = ar_events
  let dlp_stmts = final'
  verifyAbiNames ar_entities ar_views ar_apis aliases
  return $ DLProg {..}
compileDApp _ _ _ _ = impossible "compileDApp called without a Reach.App"

verifyApiAliases :: M.Map SLVar (Maybe B.ByteString, [SLType]) -> App Aliases
verifyApiAliases m = do
  forM_ (groupSort $ M.elems m) $ \case
    (Just k, doms) -> do
      unless (length doms == length (unsafeNub doms)) $ do
        expect_ $ Err_Alias_Type_Clash $ bunpack k
    (Nothing, _) -> return ()
  return $ M.map fst m

-- | Refuse two functions with the same name and the same arguments in the
-- contract's ABI: nobody could say which one a call is for.
verifyAbiNames :: M.Map String SrcLoc -> DLViews -> DLAPIs -> Aliases -> App ()
verifyAbiNames entities views apis aliases =
  forM_ (groupSort funs) $ \((name, _), ats) ->
    case ats of
      _ : at : _ -> locAt at $ expect_ $ Err_Alias_Type_Clash $ bunpack name
      _ -> return ()
  where
    funs = concatMap viewFuns (M.toAscList views) <> concatMap apiFuns (M.toAscList apis)
    viewFuns (mv, m) =
      [ ((n, dom dvw_it), dvw_at)
      | (k, DLView {..}) <- M.toAscList m
      , n <- map (prefix mv <>) (bpack k : dvw_as) <> dvw_exact
      ]
    apiFuns (_, m) =
      [ ((n, dom it), fromMaybe srcloc_builtin $ M.lookup (bunpack who) entities)
      | (who, it) <- M.elems m
      , n <- who : maybe [] pure (join $ M.lookup (bunpack who) aliases)
      ]
    prefix = maybe "" (<> "_")
    dom = fst . itype2arr

mmapMaybeM :: Monad m => (a -> m (Maybe b)) -> M.Map k a -> m (M.Map k b)
mmapMaybeM f m = M.mapMaybe id <$> mapM f m

getExports :: SLEnv -> App DLSExports
getExports = mmapMaybeM (slToDLExportVal . sss_val)

makeMapEnv :: IO MapEnv
makeMapEnv = do
  me_id <- newCounter 0
  me_ms <- newIORef mempty
  return $ MapEnv {..}

makeEnv :: Bool -> Connectors -> Counter -> Counter -> IO Env
makeEnv e_forceVerifyArithmetic cns idC uniC = do
  let e_id = idC
  let e_who = Nothing
  let e_stack = []
  let e_stv =
        SLState
          { st_mode = SLM_Module
          , st_live = False
          , st_pdvs = mempty
          , st_after_first = False
          , st_after_ctor = False
          , st_toks = mempty
          , st_toks_c = mempty
          , st_tok_pos = mempty
          , st_api_returned = mempty
          }
  let e_sco =
        SLScope
          { sco_ret = Nothing
          , sco_must_ret = RS_CannotReturn
          , sco_while_vars = Nothing
          , -- FIXME change this type to (Either SLEnv (M.Map SLPart SLEnv) and use the left case here so we can remove base_penvs
            sco_penvs = mempty
          , sco_cenv = mempty
          , sco_use_strict = False
          , sco_use_unstrict = False
          }
  let e_depth = recursionDepthLimit
  let e_while_invariant = False
  e_st <- newIORef e_stv
  let e_at = srcloc_top
  e_lifts <- newIORef mempty
  e_vars_tracked <- newIORef mempty
  e_vars_used <- newIORef mempty
  e_infections <- newIORef mempty
  -- XXX revise
  e_exn <- newIORef $ ExnEnv False Nothing Nothing SLM_Module
  e_mape <- makeMapEnv
  e_droppedAsserts <- newCounter 0
  let e_appr = Left $ app_default_opts e_forceVerifyArithmetic e_id e_droppedAsserts cns
  let e_compileProg = const $ impossible "compileProg"
  e_universe <- readCounter uniC
  let e_inView = False
  let e_varBounds = mempty
  e_rangeArrays <- newIORef mempty
  e_varRanges <- newIORef mempty
  return (Env {..})

checkUnusedVars :: App a -> App a
checkUnusedVars m = do
  vt <- liftIO $ newIORef mempty
  vu <- liftIO $ newIORef mempty
  a <- local (\e -> e {e_vars_tracked = vt, e_vars_used = vu}) m
  tracked <- liftIO $ readIORef vt
  used <- liftIO $ readIORef vu
  let unused = S.difference tracked used
  let l = S.toList unused
  case l of
    [] -> return ()
    (at, _) : _ ->
      expect_throw Nothing at $ Err_Unused_Variables l
  return a

data Evald m a = Evald
  { evRun :: ReaderT Env m a -> m a
  , evUniC :: Counter
  , evIdC :: Counter
  , evLifts :: DLStmts
  , evEnv :: SLEnv
  }

-- `forceVerifyArith` turns on arithmetic verification for every app,
-- overriding setOptions({verifyArithmetic: false}); `verumc --sol` sets it.
evalBundle :: Bool -> Connectors -> JSBundle -> Bool -> IO (Evald m a)
evalBundle forceVerifyArith cns (JSBundle mods) addToEnvForEditorInfo = do
  evUniC <- newCounter 0
  evIdC <- newCounter 0
  evalEnv <- makeEnv forceVerifyArith cns evIdC evUniC
  let evRun = flip runReaderT evalEnv
  let exe = fst $ hdDie mods
  let evalPlus = do
        (shared_lifts, libm) <- captureLifts $ evalLibs cns mods
        let exe_ex = libm M.! exe
        (,,) shared_lifts libm
          <$> case addToEnvForEditorInfo of
            False -> return exe_ex
            True -> do
              let stdlibEnv = libm M.! ReachStdLib
              local (\e -> e {e_sco = ((e_sco e) {sco_cenv = stdlibEnv})}) $ do
                let envWithBase = M.union exe_ex base_env
                let innerEnv n v =
                      evalAsEnvM v >>= \case
                        Nothing -> mempty
                        Just e -> M.mapKeys (\k -> n <> "." <> k) <$> evalObjEnv e
                innerEnvs <- mapWithKeyM innerEnv $ M.map sss_sls envWithBase
                return $ M.union envWithBase $ M.unions innerEnvs
  (evLifts, _, evEnv) <- evRun $ evalPlus
  return $ Evald {..}

-- | Takes the top-level app that this one is compiled for, if it is another, the
-- apps that this one deploys, how to show it, and the name for its files. Also
-- gives what the report of an app that deploys this one says about it.
type CompileDLProg = Maybe SLVar -> [DeployedApp] -> SLVar -> SLVar -> DLProg -> IO (ConnectorObject, DeployedApp)

getCompileName :: String -> Maybe String -> App (String, String)
getCompileName topName appName = case appName of
  Just name
    -- Compiling a top level app
    -- Log: Compiling `main`
    -- Gen: index.main.mjs
    | name == topName -> return (backticks topName, topName)
    -- Compiling a named app
    -- Log: Compiling `child` for `main`
    -- Gen: index.child.mjs
    | otherwise -> return $ (backticks name <> " for " <> backticks topName, name)
  Nothing
    -- Compiling a default app
    -- Log: Compiling `default`
    -- Gen: index.default.mjs
    | topName == "default" -> return (backticks topName, topName)
    -- Compiling an anonymous app
    -- Log: Compiling `internal ctc #2 for `main`
    -- Gen: index.main2.mjs
    | otherwise -> do
      ctr <- show <$> ctxt_alloc
      return $ ("internal contract #" <> ctr <> " for " <> backticks topName, topName <> ctr)
  where
    backticks s = '`' : s <> "`"

prepareDAppCompiles :: MonadIO m => CompileDLProg -> Evald IO ConnectorObject -> m (S.Set SLVar, SLVar -> IO ConnectorObject)
prepareDAppCompiles compileDL (Evald {..}) = do
  -- What the app that is being evaluated deploys, so far
  deploysR <- liftIO $ newIORef []
  -- Each app that was compiled, by its result, with those that it deploys
  compiledR <- liftIO $ newIORef []
  let tops =
        M.keysSet $
          flip M.filter evEnv $
            \v ->
              case sss_val v of
                SLV_Prim SLPrim_App_Delay {} -> True
                _ -> False
  let compileApp which getdapp = evRun $ do
        exports <- getExports evEnv
        let mCompileApp toplevel = \case
              sv@(SLV_Prim (SLPrim_App_Delay _ _ _ conR mname)) -> do
                con <- liftIO $ readIORef conR
                -- The app that needed this one deploys all of these.
                let noteDeployed = liftIO $ do
                      ds <- fromMaybe [] . lookup conR <$> readIORef compiledR
                      modifyIORef deploysR $ \was -> nubOrdOn da_app $ was <> ds
                case (con == mempty, toplevel) of
                  (False, False) -> noteDeployed >> return con
                  -- This `App` may have been already compiled under a different variable name.
                  -- However, we always compile apps at the toplevel because
                  -- we want the output files to be written with a certain name.
                  -- XXX We could store the PLProg in a box and skip straight to writing files,
                  -- but I didn't want to put PL stuff inside of SL for now.
                  (_, _) -> do
                    let mNewEnv m = do
                          case toplevel of
                            False -> do
                              cns <- readDlo dlo_connectors
                              forceVA <- e_forceVerifyArithmetic <$> ask
                              void $ liftIO $ incCounter evUniC
                              newEnv <- liftIO $ makeEnv forceVA cns evIdC evUniC
                              local (const newEnv) m
                            True -> m
                    let scoped = if toplevel then id else solCheckNested
                    outer <- liftIO $ readIORef deploysR
                    liftIO $ writeIORef deploysR []
                    (co, ds) <- scoped $ do
                      dl <-
                        mNewEnv $
                          checkUnusedVars $
                            compileDApp evLifts exports (mCompileApp False) sv
                      -- Run the rest of the compiler on the DLProg
                      (displayMsg, fileOutput) <- getCompileName which mname
                      liftIO $ do
                        ds <- readIORef deploysR
                        (co, me) <- compileDL (if toplevel then Nothing else Just which) ds displayMsg fileOutput dl
                        return (co, me : ds)
                    -- Remember the result so we don't compile the same program twice
                    liftIO $ do
                      writeIORef conR co
                      modifyIORef compiledR ((conR, ds) :)
                      writeIORef deploysR outer
                    unless toplevel noteDeployed
                    return co
              _ -> impossible "Expected Reach.App"
        getdapp >>= mCompileApp True
  -- These `go` functions will be used by the CLI to compile a program by name
  case S.null tops of
    True -> do
      let go = const $ compileApp "default" $ liftIO mkDefaultApp
      return (S.singleton "default", go)
    False -> do
      let go which =
            compileApp which $
              ensure_public =<< sss_sls
                <$> env_lookup LC_CompilerRequired which evEnv
      return (tops, go)
