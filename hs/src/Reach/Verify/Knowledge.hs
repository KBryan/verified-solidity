module Reach.Verify.Knowledge (verify_knowledge) where

import qualified Algorithm.Search as G
import Control.Monad
import qualified Data.ByteString.Char8 as B
import Data.List.Extra
import qualified Data.Map.Strict as M
import Data.Monoid
import qualified Data.Set as S
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import qualified Data.Text.Encoding.Error as TE
import Reach.AST.Base
import Reach.AST.DLBase
import Reach.AST.LL
import Reach.Diagnostics
import Reach.IORefRef
import Reach.Texty
import Reach.Util
import Reach.Verify.Shared
import Reach.VerifyReport
import System.Directory
import System.IO

--- Knowledge Graph & Queries
data Point
  = P_Var DLVar
  | P_Con
  | P_Interact SLPart String
  | P_Part SLPart
  | P_Map DLMVar
  deriving (Eq, Ord)

instance Pretty Point where
  pretty (P_Var v) = viaShow v
  pretty P_Con = "constant"
  pretty (P_Interact p m) = pretty p <> "." <> pretty m
  pretty (P_Part p) = pretty p
  pretty (P_Map mv) = pretty mv

data KCtxt = KCtxt
  { ctxt_mlog :: Maybe Handle
  , ctxt_loglvl :: IORefRef Int
  , ctxt_vst :: VerifySt
  , ctxt_ps :: [SLPart]
  , ctxt_back_ptrs :: S.Set Point
  , -- | `p` to the points that reveal `p`: who learns one of them may learn `p`
    ctxt_kg :: IORefRef (M.Map Point (S.Set Point))
  , -- | A variable to the points that it can be computed from: who knows all of
    -- them knows the variable. Results of the frontend are not in it.
    ctxt_defs :: IORefRef (M.Map Point (S.Set Point))
  }

class KGQ a where
  kgq :: KCtxt -> a -> IO ()

klog :: KCtxt -> String -> IO ()
klog ctxt msg =
  case ctxt_mlog ctxt of
    Nothing -> mempty
    Just h -> do
      lvl <- readIORefRef $ ctxt_loglvl ctxt
      hPutStrLn h $ (replicate lvl ' ') <> msg

ctxtNewScope :: KCtxt -> IO a -> IO a
ctxtNewScope ctxt m =
  paramIORefRef (ctxt_kg ctxt) $
    paramIORefRef (ctxt_defs ctxt) $ do
      let llr = (ctxt_loglvl ctxt)
      paramIORefRef llr $ do
        modifyIORefRef llr (1 +)
        m

ctxt_restrict :: KCtxt -> SLPart -> KCtxt
ctxt_restrict ctxt who = ctxt {ctxt_ps = [who]}

ctxt_add_back :: KCtxt -> DLArg -> KCtxt
ctxt_add_back ctxt a = ctxt {ctxt_back_ptrs = ctxt_back_ptrs ctxt <> all_points a}

know1 :: KCtxt -> Point -> Point -> IO ()
know1 ctxt from to = do
  klog ctxt $ show $ pretty to <+> "->" <+> pretty from
  let f = \case
        Nothing -> Just $ S.singleton from
        Just x -> Just $ S.insert from x
  modifyIORefRef (ctxt_kg ctxt) (M.alter f to)

-- | Records that `v` can be computed from `from`. If it is set in more than one
-- place, all of them are needed.
computes :: KCtxt -> DLVar -> S.Set Point -> IO ()
computes ctxt v from =
  modifyIORefRef (ctxt_defs ctxt) $ M.insertWith S.union (P_Var v) from

-- | Adds to the graph what `who` can compute from what they know, until there is
-- nothing more, and returns the points added.
learnComputed :: KCtxt -> SLPart -> IO (S.Set Point)
learnComputed ctxt who = go mempty
  where
    go added = do
      kg <- readIORefRef $ ctxt_kg ctxt
      defs <- readIORefRef $ ctxt_defs ctxt
      let reveals =
            M.fromListWith S.union $
              [(from, S.singleton to) | (to, froms) <- M.toList kg, from <- S.toList froms]
      let reach seen = \case
            [] -> seen
            p : ps
              | p `S.member` seen -> reach seen ps
              | otherwise -> reach (S.insert p seen) $ S.toList (M.findWithDefault mempty p reveals) <> ps
      let known = reach mempty [P_Part who]
      let new = M.keysSet $ M.filterWithKey (\v from -> not (v `S.member` known) && from `S.isSubsetOf` known) defs
      case S.null new of
        True -> return added
        False -> do
          mapM_ (know1 ctxt (P_Part who)) $ S.toList new
          go $ added <> new

query1 :: KCtxt -> SLPart -> Point -> IO (Maybe [Point])
query1 ctxt who what = do
  klog ctxt $ show $ "$" <+> pretty what <+> "->" <+> pretty who <+> "?"
  kg <- readIORefRef $ ctxt_kg ctxt
  -- Whoever defines a value has an edge from it. Without one, nothing is known
  -- about the value, and that is not a proof that nobody knows it.
  when (M.notMember what kg) $
    impossible $ "unknowable: no definition of " <> show (pretty what)
  let look p = case M.lookup p kg of
        Just c -> c
        Nothing -> mempty
  return $ G.dfs look (== (P_Part who)) what

displayPath :: SLPart -> S.Set Point -> (Point, Maybe [Point]) -> IO ()
displayPath who computed = \case
  (up, Just _)
    | up `S.member` computed ->
      putStrLn $ "  " <> B.unpack who <> " can compute " <> sp up <> " from what is public.\n"
  (up, Just ps)
    | length ps > 1 -> do
      let ps' = drop 1 $ reverse ps
      case ps' of
        [] -> return ()
        (h : tl) ->
          putStrLn $
            "  " <> B.unpack who <> " could learn of " <> sp up <> " via " <> sp h <> ".\n\n  "
              <> publishInfo h
              <> "\n  ^ which contains info about "
              <> intercalate "\n  ^ which contains info about " (map bindingInfo $ tl <> [up])
              <> "\n"
  (up, _) ->
    putStrLn $ "  " <> B.unpack who <> " knows of " <> sp up <> " because it is published.\n"
  where
    sp = show . pretty
    bindingInfo = \case
      P_Var v@(DLVar _ (Just (at, _)) _ _) -> showBinding at $ viaShow v
      P_Var v@(DLVar at _ _ _) -> showBinding at $ viaShow v
      ow -> sp ow
    showBinding at v = show $ v <> " (defined at " <> pretty at <> ")"
    publishInfo = \case
      P_Var v@(DLVar at _ _ _) -> show $ viaShow v <> " was published at " <> pretty at
      ow -> sp ow

query :: KCtxt -> SrcLoc -> [SLCtxtFrame] -> Maybe B.ByteString -> SLPart -> S.Set Point -> IO ()
query ctxt at f mmsg who whats = do
  let whatsl = S.toList whats
  computed <- learnComputed ctxt who
  mpaths <- mapM (query1 ctxt who) whatsl
  cwd <- getCurrentDirectory
  let settled ob_status =
        settle (ctxt_vst ctxt) $
          Obligation
            { ob_kind = "unknowable"
            , ob_message = TE.decodeUtf8With TE.lenientDecode <$> mmsg
            , ob_at = Just $ T.pack $ redactAbsStr cwd $ show at
            , ob_mode = Nothing
            , ob_by = SB_Knowledge
            , ..
            }
  let disp = do
        putStrLn $ "Verification failed:"
        putStrLn $ "  of theorem " ++ "unknowable(" ++ show who ++ ", " ++ show (hcat $ punctuate " , " $ map pretty whatsl) ++ ")"
        putStrLn $ redactAbsStr cwd $ "  at " ++ show at
        case mmsg of
          Nothing -> mempty
          Just x -> putStrLn $ "  msg: " <> show x
        mapM_ (putStrLn . ("  " ++) . show) f
        putStrLn $ ""
        mapM_ (displayPath who computed) $ zip whatsl mpaths
  let theorem = "unknowable(" <> show who <> ", " <> show (hcat $ punctuate " , " $ map pretty whatsl) <> ")"
  let leak =
        Diagnostic
          { dg_code = Just "RV0000"
          , dg_severity = "error"
          , dg_phase = "verification"
          , dg_category = "information_leak"
          , dg_status = DS_Failed
          , dg_message = "Cannot prove " <> theorem
          , dg_at = at
          , dg_stack = f
          , dg_theorem = Just "unknowable"
          , dg_label = B.unpack <$> mmsg
          , dg_mode = Nothing
          , dg_obligation = Just theorem
          , -- how the participant learns each value, from the value it sees
            dg_derivation =
              [ Binding Nothing (show $ pretty w) (intercalate " <- " $ map (show . pretty) $ reverse ps) Nothing Nothing
              | (w, Just ps) <- zip whatsl mpaths
              ]
          , dg_counterexample = Nothing
          , dg_solverReason = Nothing
          , dg_alternatives = []
          }
  case getAll $ mconcatMap (All . (maybe False (const True))) mpaths of
    True -> settled CS_Failed >> disp >> recordDiagnostic leak
    False -> settled CS_Proved

knows :: KCtxt -> Point -> S.Set Point -> IO ()
knows ctxt from tos = do
  let tons = S.union tos (ctxt_back_ptrs ctxt)
  mapM_ (know1 ctxt from) $ S.toList tons

class AllPoints a where
  all_points :: a -> S.Set Point

instance (Foldable f, AllPoints a) => AllPoints (f a) where
  all_points = foldMap all_points

instance AllPoints DLArg where
  all_points = \case
    DLA_Var v -> S.singleton $ P_Var v
    DLA_Constant _ -> S.singleton $ P_Con
    DLA_Literal _ -> S.singleton $ P_Con
    DLA_Interact who what _ -> S.singleton $ P_Interact who what

instance AllPoints DLTokenNew where
  all_points (DLTokenNew {..}) =
    all_points dtn_name
      <> all_points dtn_sym
      <> all_points dtn_url
      <> all_points dtn_metadata
      <> all_points dtn_supply

instance AllPoints DLContractNew where
  all_points = const mempty

instance AllPoints DLPayAmt where
  all_points (DLPayAmt {..}) =
    all_points pa_net
      <> foldMap (all_points . fst) pa_ks

instance AllPoints DLRemote where
  all_points (DLRemote _ pamt as _ _ _) =
    all_points pamt <> all_points as

kgq_a_all :: AllPoints a => KCtxt -> a -> IO ()
kgq_a_all ctxt a =
  mapM_ (flip (knows ctxt) (all_points a)) $ map P_Part (ctxt_ps ctxt)

kgq_a_only :: KCtxt -> DLVar -> DLArg -> IO ()
kgq_a_only ctxt v a =
  knows ctxt (P_Var v) (all_points a)

kgq_a_onlym :: KCtxt -> Maybe DLVar -> DLArg -> IO ()
kgq_a_onlym ctxt mv a =
  case mv of
    Nothing -> mempty
    Just v -> kgq_a_only ctxt v a

kgq_v_onlym :: KCtxt -> Maybe DLVar -> S.Set Point -> IO ()
kgq_v_onlym ctxt mv ps =
  case mv of
    Nothing -> mempty
    Just v -> knows ctxt (P_Var v) ps

-- | What the value of an expression can be computed from, or `Nothing` if it
-- comes from elsewhere, such as the frontend.
computedFrom :: DLExpr -> Maybe (S.Set Point)
computedFrom = \case
  DLE_Arg _ a -> args [a]
  DLE_LArg _ la -> case la of
    DLLA_Array _ as -> args as
    DLLA_Tuple as -> args as
    DLLA_Obj m -> args $ M.elems m
    DLLA_Data _ _ a -> args [a]
    DLLA_Struct kvs -> args $ map snd kvs
    DLLA_Bytes _ -> args []
    DLLA_BytesDyn _ -> args []
    DLLA_StringDyn _ -> args []
  DLE_PrimOp _ _ as -> args as
  DLE_ArrayRef _ a e -> args [a, e]
  DLE_ArraySet _ a e n -> args [a, e, n]
  DLE_ArrayConcat _ x y -> args [x, y]
  DLE_BytesDynCast _ a -> args [a]
  DLE_TupleRef _ a _ -> args [a]
  DLE_TupleSet _ t _ v -> args [t, v]
  DLE_ObjectRef _ a _ -> args [a]
  DLE_ObjectSet _ o _ v -> args [o, v]
  -- A hash does not reveal what was hashed, but who knows that knows the hash
  DLE_Digest _ as -> args as
  DLE_DataTag _ d -> args [d]
  DLE_FromSome _ mo da -> args [mo, da]
  DLE_ContractFromAddress _ a -> args [a]
  DLE_Impossible {} -> Nothing
  DLE_VerifyMuldiv {} -> Nothing
  DLE_Interact {} -> Nothing
  DLE_Claim {} -> Nothing
  DLE_Transfer {} -> Nothing
  DLE_TokenInit {} -> Nothing
  DLE_TokenAccepted {} -> Nothing
  DLE_CheckPay {} -> Nothing
  DLE_Wait {} -> Nothing
  DLE_PartSet {} -> Nothing
  DLE_MapRef {} -> Nothing
  DLE_MapSet {} -> Nothing
  DLE_Remote {} -> Nothing
  DLE_TokenNew {} -> Nothing
  DLE_TokenBurn {} -> Nothing
  DLE_TokenDestroy {} -> Nothing
  DLE_TimeOrder {} -> Nothing
  DLE_EmitLog {} -> Nothing
  DLE_setApiDetails {} -> Nothing
  DLE_GetUntrackedFunds {} -> Nothing
  DLE_ContractNew {} -> Nothing
  DLE_EvmRead {} -> Nothing
  where
    args = Just . all_points

-- | Whoever runs the code that defines a variable knows it: one participant in
-- local code, and everyone elsewhere, where the values are on chain.
kgq_def :: KCtxt -> Maybe DLVar -> IO ()
kgq_def ctxt = maybe mempty (kgq_a_all ctxt . DLA_Var)

kgq_la :: KCtxt -> Maybe DLVar -> DLLargeArg -> IO ()
kgq_la ctxt mv = \case
  DLLA_Array _ as -> moreas as
  DLLA_Tuple as -> moreas as
  DLLA_Obj m -> moreas $ M.elems m
  DLLA_Data _ _ a -> onea a
  DLLA_Struct kvs -> moreas $ map snd kvs
  DLLA_Bytes _ -> mempty
  DLLA_BytesDyn _ -> mempty
  DLLA_StringDyn _ -> mempty
  where
    moreas = mconcatMap onea
    onea = kgq_a_onlym ctxt mv

kgq_e :: KCtxt -> Maybe DLVar -> DLExpr -> IO ()
kgq_e ctxt mv = \case
  DLE_Arg _ a -> kgq_a_onlym ctxt mv a
  DLE_LArg _ la -> kgq_la ctxt mv la
  DLE_Impossible {} -> mempty
  DLE_VerifyMuldiv {} -> mempty
  DLE_PrimOp _ _ as -> kgq_la ctxt mv (DLLA_Tuple as)
  DLE_ArrayRef _ a e -> kgq_la ctxt mv (DLLA_Tuple [a, e])
  DLE_ArraySet _ a e n -> kgq_la ctxt mv (DLLA_Tuple [a, e, n])
  DLE_ArrayConcat _ x_da y_da ->
    kgq_a_onlym ctxt mv x_da >> kgq_a_onlym ctxt mv y_da
  DLE_BytesDynCast _ a -> kgq_a_onlym ctxt mv a
  DLE_TupleRef _ a _ -> kgq_a_onlym ctxt mv a
  DLE_ObjectRef _ a _ -> kgq_a_onlym ctxt mv a
  DLE_Interact _ _ who what t as ->
    kgq_la ctxt mv (DLLA_Tuple $ (DLA_Interact who what t) : as)
  DLE_Digest _ _ ->
    --- This line right here is where all the magic happens
    mempty
  DLE_Claim at f ct _ mmsg -> this
    where
      this =
        case ct of
          CT_Assert -> mempty
          CT_Enforce -> mempty
          CT_Assume -> mempty
          CT_Require -> mempty
          CT_Possible -> mempty
          CT_Unknowable who whats ->
            mapM_ query_one whats
            where
              query_one what =
                query ctxt at f mmsg who $ all_points what
  DLE_Transfer _ _ amt _ ->
    kgq_a_all ctxt amt
  DLE_TokenInit _ tok ->
    kgq_a_all ctxt tok
  DLE_TokenAccepted _ addr tok ->
    kgq_a_all ctxt addr >> kgq_a_all ctxt tok
  DLE_CheckPay _ _ amt _ ->
    kgq_a_all ctxt amt
  DLE_Wait _ amt ->
    kgq_a_all ctxt amt
  DLE_PartSet _ _ arg ->
    kgq_a_all ctxt arg
  DLE_MapRef _ mpv _ _ ->
    kgq_v_onlym ctxt mv $ S.singleton $ P_Map mpv
  DLE_MapSet _ mpv _ _ mva ->
    knows ctxt (P_Map mpv) $ maybe mempty all_points mva
  DLE_Remote _ _ av _ dr -> do
    kgq_a_all ctxt av
    kgq_a_all ctxt dr
  DLE_TokenNew _ tns -> kgq_a_all ctxt tns
  DLE_TokenBurn _ t a ->
    kgq_a_all ctxt [t, a]
  DLE_TokenDestroy _ t ->
    kgq_a_all ctxt t
  DLE_TimeOrder {} -> mempty
  DLE_EmitLog _ _ lv ->
    mapM_ (kgq_a_onlym ctxt mv . DLA_Var) lv
  DLE_setApiDetails {} -> mempty
  DLE_GetUntrackedFunds _ mt _ -> kgq_a_all ctxt mt
  DLE_DataTag _ d -> do
    kgq_a_onlym ctxt mv d
    kgq_a_all ctxt d
  DLE_FromSome _ mo da -> do
    kgq_la ctxt mv (DLLA_Tuple [mo, da])
    kgq_a_all ctxt mo
    kgq_a_all ctxt da
  DLE_ContractNew _ cns dr -> do
    kgq_a_all ctxt cns
    kgq_a_all ctxt dr
  DLE_ObjectSet _ o _ v -> kgq_la ctxt mv (DLLA_Tuple [o, v])
  DLE_TupleSet _ t _ v -> kgq_la ctxt mv (DLLA_Tuple [t, v])
  DLE_ContractFromAddress _ a -> kgq_a_onlym ctxt mv a >> kgq_a_all ctxt a
  DLE_EvmRead _ _ _ _ as -> kgq_a_all ctxt as

-- mapM_ cm1 csm
--   where
--     oa = DLA_Var ov
--     ctxt' = ctxt_add_back ctxt oa
--     cm1 (ov', _, l) =
--       kgq_a_only ctxt ov' oa
--         >> kgq_l ctxt' l

instance KGQ a => KGQ (SwitchCasesUse a) where
  kgq ctxt (SwitchCasesUse v m) = kgq ctxt' $ switchUses v m
    where
      oa = DLA_Var v
      ctxt' = ctxt_add_back ctxt oa

instance KGQ a => KGQ [a] where
  kgq ctxt = mapM_ (kgq ctxt)

instance KGQ a => KGQ (SwitchCaseUse a) where
  kgq ctxt (SwitchCaseUse ov _ (SwitchCase {..})) =
    ctxtNewScope ctxt $
      kgq_a_only ctxt (varLetVar sc_vl) (DLA_Var ov)
        >> computes ctxt (varLetVar sc_vl) (S.singleton $ P_Var ov)
        >> kgq ctxt sc_k

instance KGQ DLStmt where
  kgq = kgq_m

instance KGQ DLTail where
  kgq = kgq_l

instance KGQ LLConsensus where
  kgq = kgq_n

kgq_m :: KCtxt -> DLStmt -> IO ()
kgq_m ctxt = \case
  DL_Nop _ -> mempty
  DL_Let _ lv de -> do
    let mv = lv2mdv lv
    kgq_e ctxt mv de
    forM_ mv $ \v -> mapM_ (computes ctxt v) $ computedFrom de
    kgq_def ctxt mv
  DL_ArrayMap _ ans xs as i (DLBlock _ _ f r) ->
    zipWithM (kgq_a_only ctxt) (map vl2v as) xs
      >> kgq_a_all ctxt (DLA_Var $ vl2v i)
      >> zipWithM (computes ctxt) (map vl2v as) (map all_points xs)
      >> forM_ (lv2mdv ans) (flip (computes ctxt) (all_points r))
      >> kgq_a_onlym ctxt (lv2mdv ans) r
      >> kgq_def ctxt (lv2mdv ans)
      >> kgq_l ctxt f
  DL_ArrayReduce _ ans xs z b as i (DLBlock _ _ f r) ->
    kgq_a_onlym ctxt (vl2mdv b) z
      >> zipWithM (kgq_a_only ctxt) (map vl2v as) xs
      >> kgq_a_all ctxt (DLA_Var $ vl2v i)
      >> zipWithM (computes ctxt) (map vl2v as) (map all_points xs)
      -- By induction: the accumulator is the initial value at first, and then
      -- the step's result, which the last line requires to be known. If `b`
      -- needed `r` too, neither would ever be learned, as `r` is computed
      -- from `b`.
      >> forM_ (vl2mdv b) (flip (computes ctxt) (all_points z))
      >> forM_ (lv2mdv ans) (flip (computes ctxt) (all_points z <> all_points r))
      >> kgq_a_onlym ctxt (lv2mdv ans) r
      >> kgq_def ctxt (lv2mdv ans)
      >> kgq_l ctxt f
  DL_Var _ dv -> kgq_def ctxt $ Just dv
  DL_Set _ dv da -> do
    kgq_a_only ctxt dv da
    computes ctxt dv $ all_points da <> ctxt_back_ptrs ctxt
  DL_LocalIf _ _ ca t f -> kgq_l ctxt' t >> kgq_l ctxt' f
    where
      ctxt' = ctxt_add_back ctxt ca
  DL_LocalSwitch _ ov csm -> kgq ctxt $ SwitchCasesUse ov csm
  DL_Only _at (Left who) loc ->
    kgq_l (ctxt_restrict ctxt who) loc
  DL_Only {} -> impossible $ "right only before EPP"
  DL_MapReduce _ _ ans x z b (DLVarLet _ k) (DLVarLet _ a) (DLBlock _ _ f r) ->
    kgq_a_onlym ctxt (vl2mdv b) z
      >> knows ctxt (P_Var k) (S.singleton (P_Map x))
      >> knows ctxt (P_Var a) (S.singleton (P_Map x))
      >> kgq_a_onlym ctxt (lv2mdv ans) r
      >> kgq_def ctxt (lv2mdv ans)
      >> kgq_l ctxt f
  DL_LocalDo _ _ t -> kgq_l ctxt t

kgq_l :: KCtxt -> DLTail -> IO ()
kgq_l ctxt = \case
  DT_Return _ -> mempty
  DT_Com m k -> kgq_m ctxt m >> kgq_l ctxt k

kgq_asn :: KCtxt -> DLAssignment -> IO ()
kgq_asn ctxt (DLAssignment m) = mapM_ (uncurry (kgq_a_only ctxt)) $ M.toList m

kgq_asn_def :: KCtxt -> DLAssignment -> IO ()
kgq_asn_def ctxt (DLAssignment m) = mapM_ (kgq_a_all ctxt . DLA_Var) $ M.keys m

kgq_n :: KCtxt -> LLConsensus -> IO ()
kgq_n ctxt = \case
  LLC_Com m k -> kgq_m ctxt m >> kgq_n ctxt k
  LLC_If _ ca t f ->
    ctxtNewScope ctxt' (kgq_n ctxt' t)
      >> ctxtNewScope ctxt' (kgq_n ctxt' f)
    where
      ctxt' = ctxt_add_back ctxt ca
  LLC_Switch _ ov csm -> kgq ctxt $ SwitchCasesUse ov csm
  LLC_FromConsensus _ _ _ k ->
    kgq_s ctxt k
  LLC_While _ asn _ (DLBlock _ _ cond_l ca) body k ->
    kgq_asn_def ctxt asn
      >> kgq_asn ctxt asn
      >> kgq_l ctxt cond_l
      >> kgq_n ctxt' body
      >> kgq_n ctxt' k
    where
      ctxt' = ctxt_add_back ctxt ca
  LLC_Continue _ asn ->
    kgq_asn ctxt asn
  LLC_ViewIs _ _ _ _ k ->
    kgq_n ctxt k

kgq_s :: KCtxt -> LLStep -> IO ()
kgq_s ctxt = \case
  LLS_Com m k -> kgq_m ctxt m >> kgq_s ctxt k
  LLS_Stop {} -> mempty
  LLS_ToConsensus _ _ send recv mtime ->
    ctxtNewScope ctxt (maybe mempty (kgq_s ctxt . snd) mtime)
      >> mapM_ (ctxtNewScope ctxt . go) sends
    where
      DLRecv whov msgvs timev secsv didSendv next_n = recv
      sends = M.toList send
      common =
        kgq_a_all ctxt (DLA_Var whov)
          >> kgq_a_all ctxt (DLA_Var timev)
          >> kgq_a_all ctxt (DLA_Var secsv)
          >> kgq_a_all ctxt (DLA_Var didSendv)
          >> mapM (kgq_a_all ctxt) (map DLA_Var msgvs)
          >> kgq_n ctxt next_n
      go (_, DLSend _ msgas amta whena) = do
        mapM_ (uncurry (kgq_a_only ctxt)) (zip msgvs msgas)
          >> kgq_a_all ctxt amta
          -- This is a bit suspicious: we can't necessarily know what the value
          -- of this is just because of things being published, because they
          -- might be dishonest
          >> kgq_a_all ctxt whena
          >> common

kgq_pie1 :: KCtxt -> SLPart -> SLVar -> IO ()
kgq_pie1 ctxt who what = knows ctxt (P_Part who) $ S.singleton $ P_Interact who what

kgq_pie :: KCtxt -> SLPart -> InteractEnv -> IO ()
kgq_pie ctxt who (InteractEnv m) =
  (knows ctxt (P_Part who) $ S.singleton $ P_Con)
    >> (mapM_ (kgq_pie1 ctxt who) $ M.keys m)

kgq_lp :: Maybe Handle -> VerifySt -> LLProg -> IO ()
kgq_lp mh vst (LLProg {llp_parts = (SLParts {..}), llp_step}) = do
  putStrLn $ "Verifying knowledge assertions"
  let ps = M.keys sps_ies
  llr <- newIORefRef 0
  kgr <- newIORefRef mempty
  defsr <- newIORefRef mempty
  let ctxt =
        KCtxt
          { ctxt_mlog = mh
          , ctxt_loglvl = llr
          , ctxt_vst = vst
          , ctxt_ps = ps
          , ctxt_back_ptrs = mempty
          , ctxt_kg = kgr
          , ctxt_defs = defsr
          }
  mapM_ (uncurry (kgq_pie ctxt)) $ M.toList sps_ies
  kgq_s ctxt llp_step

verify_knowledge :: VerifySt -> LLProg -> IO ()
verify_knowledge vst lp = do
  let go mh = kgq_lp mh vst lp
  let (should, p) = vo_out (vst_vo vst) False "know"
  case should of
    False -> go Nothing
    True -> withFile p WriteMode (go . Just)
