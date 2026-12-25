-- | Warn when money can get stuck: when a program waits while it may hold
-- money, and no step can pay it out, or none can without one named account.
--
-- This is a heuristic, and __not a proof__ in either direction. It must run
-- only on a program that was verified, because it relies on the invariants, and
-- nothing may read its answer back to decide what is proved or emitted.
--
-- What it does not understand counts as "someone can move it", so that it
-- misses a problem instead of inventing one. The exception is an amount that it
-- cannot compare, which counts as still held. The known mistakes in both
-- directions are listed in @docs/src/guide/verum-guarantees/index.md@ and
-- @specs/warn-stuck-funds.md@; the tests are @hs/t/y/stuck_funds_*@.
module Reach.StuckFunds
  ( StuckFunds (..)
  , stuckFunds
  )
where

import Data.Char (isAlphaNum, isDigit)
import Data.List (nub, sort, sortOn, (\\))
import qualified Data.Map.Strict as M
import Data.Maybe
import qualified Data.Set as S
import Reach.AST.Base
import Reach.AST.DLBase
import Reach.AST.LL

data StuckFunds = StuckFunds
  { -- | The token's name, or Nothing for the network token
    sf_currency :: Maybe String
  , -- | The account without which nothing is paid out, or Nothing if no step
    -- pays out at all
    sf_needs :: Maybe String
  , -- | Whether that account is the only one that pays in
    sf_onlyPayer :: Bool
  , -- | Where the program waits
    sf_at :: [SrcLoc]
  }
  deriving (Eq, Show)

-- | Nothing is the network token.
type Currency = Maybe DLArg

data Amount
  = A_Num Integer
  | A_Arg DLArg
  | -- | More than nothing, but unknown
    A_Some
  deriving (Eq, Ord)

type Amounts = M.Map Currency [Amount]

-- | What is known of a variable on one path only.
data Fact
  = F_Arg DLArg
  | F_Data SLVar DLArg
  deriving (Eq)

-- | A path through one step, so far.
data Path = Path
  { p_defs :: M.Map DLVar DLExpr
  , p_facts :: M.Map DLVar Fact
  , -- | Variables in scope, and those of them that this step binds
    p_scope :: S.Set DLVar
  , p_binds :: S.Set DLVar
  , -- | Who can take this path. Nothing: anyone, or a rule that we do not read
    p_who :: Maybe (S.Set DLArg)
  , p_payIn :: Amounts
  , p_payOut :: Amounts
  , -- | Arrives in another way: minted, or from a remote call
    p_arrives :: Amounts
  , -- | Known to have been paid out, although `p_payOut` no longer says so
    p_paid :: S.Set Currency
  , -- | A proved invariant says that the balance was 0 on this path, and the
    -- amounts of the network token count from there
    p_wasEmpty :: Bool
  , -- | The loops that this path has entered
    p_loops :: S.Set [DLVar]
  }

data Loop = Loop
  { l_vars :: [DLVar]
  , -- | What is in scope where the loop is written
    l_defs :: M.Map DLVar DLExpr
  , l_scope :: S.Set DLVar
  , l_empty :: Bool
  , l_cond :: DLBlock
  , l_body :: LLConsensus
  , l_k :: LLConsensus
  , l_outer :: Maybe Loop
  }

-- | A place where the program waits for a transaction.
data Node = Node
  { n_key :: DLVar
  , n_at :: SrcLoc
  , n_step :: LLStep
  , n_loop :: Maybe Loop
  , n_defs :: M.Map DLVar DLExpr
  , n_scope :: S.Set DLVar
  }

data Edge = Edge
  { e_sender :: Maybe DLVar
  , -- | Nothing: the program ends
    e_dest :: Maybe Node
  , e_path :: Path
  }

-- | The most paths through one step that are followed separately.
maxPaths :: Int
maxPaths = 8

stuckFunds :: LLProg -> [StuckFunds]
stuckFunds (LLProg {..}) =
  case nodeOf Nothing path0 llp_step of
    Nothing -> []
    Just n0 -> findings $ explore [n0] mempty
  where
    path0 = Path mempty mempty mempty mempty Nothing mempty mempty mempty mempty False mempty

explore :: [Node] -> M.Map DLVar (Node, [Edge]) -> M.Map DLVar (Node, [Edge])
explore [] m = m
explore (n : ns) m
  | n_key n `M.member` m = explore ns m
  | otherwise = explore (mapMaybe e_dest es <> ns) $ M.insert (n_key n) (n, es) m
  where
    es = filter (possible . e_path) $ edges n

--- The steps that can follow

nodeOf :: Maybe Loop -> Path -> LLStep -> Maybe Node
nodeOf n_loop p n_step = go n_step
  where
    n_defs = p_defs p
    n_scope = p_scope p
    go = \case
      LLS_Com _ k -> go k
      LLS_Stop _ -> Nothing
      LLS_ToConsensus {..} -> Just $ Node {n_key = dr_from lls_tc_recv, n_at = lls_tc_at, ..}

edges :: Node -> [Edge]
edges (Node {..}) = go p0 n_step
  where
    -- What was true of the values on the way here may not be when the next
    -- transaction comes, so only definitions are kept.
    p0 = Path n_defs mempty n_scope mempty Nothing mempty mempty mempty mempty False mempty
    go p = \case
      LLS_Com s k -> go (localDef s p) k
      LLS_Stop _ -> [Edge Nothing Nothing p]
      LLS_ToConsensus {..} ->
        let DLRecv {..} = lls_tc_recv
            p' = bind (dr_from : dr_time : dr_secs : dr_didSend : dr_msg) p
         in consensus dr_from n_loop dr_k p' <> maybe [] (go p . snd) lls_tc_mtime
    localDef s p = case s of
      DL_Let _ (DLV_Let _ v) e -> define v e p
      _ -> p

consensus :: DLVar -> Maybe Loop -> LLConsensus -> Path -> [Edge]
consensus me = go
  where
    go loop t p = case t of
      LLC_Com s k -> concatMap (go loop k) $ stmt me s p
      LLC_If _ c x y -> concatMap (\(p', k) -> go loop k p') $ ifs me p c x y
      LLC_Switch _ v csm -> concatMap (\(p', k) -> go loop k p') $ switches p v csm
      LLC_FromConsensus _ _ _ k -> [Edge (Just me) (nodeOf loop p k) p]
      LLC_ViewIs _ _ _ _ k -> go loop k p
      LLC_While {..} ->
        let DLAssignment asn = llc_w_asn
            l =
              Loop
                { l_vars = M.keys asn
                , l_defs = p_defs p
                , l_scope = p_scope p
                , l_empty = any (saysEmpty (p_defs p) (M.keys asn) . dl_inv) llc_w_invs
                , l_cond = llc_w_cond
                , l_body = llc_w_body
                , l_k = llc_w_k
                , l_outer = loop
                }
         in enter l llc_w_asn p
      LLC_Continue _ asn -> maybe [] (\l -> enter l asn p) loop
    -- An iteration includes a wait, so a path enters a loop only once. The check
    -- is so that this cannot run forever if that is ever untrue.
    enter l@(Loop {..}) (DLAssignment asn) p0
      | l_vars `S.member` p_loops p0 = []
      | otherwise = next $ assign p0
      where
        assign p =
          (if l_empty then emptied else id) $
            (bind l_vars $ p {p_defs = l_defs, p_scope = l_scope})
              { p_facts = M.mapMaybe (constant p) asn `M.union` foldr M.delete (p_facts p) l_vars
              , p_loops = S.insert l_vars $ p_loops p
              }
        next p = flip concatMap (block me l_cond p) $ \(p', c) ->
          case truth p' c of
            Just True -> go (Just l) l_body p'
            Just False -> go l_outer l_k p'
            Nothing -> go (Just l) l_body p' <> go l_outer l_k p'
    constant p a =
      case (resolve p a, dataOf p a) of
        (_, Just (t, x)) -> Just $ F_Data t $ resolve p x
        (a'@(DLA_Literal _), _) -> Just $ F_Arg a'
        _ -> Nothing
    emptied p =
      p
        { p_paid = paysOut p
        , p_wasEmpty = True
        , p_payIn = M.delete Nothing $ p_payIn p
        , p_payOut = M.delete Nothing $ p_payOut p
        , p_arrives = M.delete Nothing $ p_arrives p
        }

-- | Does the invariant say, in so many words, that the balance is 0?
saysEmpty :: M.Map DLVar DLExpr -> [DLVar] -> DLBlock -> Bool
saysEmpty defs0 vars (DLBlock _ _ t0 a0) =
  case filter isBalance vars of
    -- With a second one, the program has a variable of that name.
    [b] -> says b a0
    _ -> False
  where
    defs = tailDefs t0
    tailDefs = \case
      DT_Com (DL_Let _ (DLV_Let _ v) e) k -> M.insert v e $ tailDefs k
      DT_Com _ k -> tailDefs k
      DT_Return _ -> defs0
    says b = \case
      DLA_Var v -> case M.lookup v defs of
        Just (DLE_Arg _ a) -> says b a
        Just (DLE_PrimOp _ IF_THEN_ELSE [x, y, z]) | isFalse z -> says b x || says b y
        Just (DLE_PrimOp _ (PEQ _) [x, y]) -> (isZero x && y == DLA_Var b) || (isZero y && x == DLA_Var b)
        _ -> False
      _ -> False
    isFalse = (== DLA_Literal (DLL_Bool False))
    isZero = \case
      DLA_Literal (DLL_Int _ _ 0) -> True
      _ -> False

-- | The variable that the compiler adds to each loop for the balance.
isBalance :: DLVar -> Bool
isBalance (DLVar _ mn _ _) = (snd <$> mn) == Just "netBalance"

--- One statement

bind :: [DLVar] -> Path -> Path
bind vs p = p {p_scope = S.union s $ p_scope p, p_binds = S.union s $ p_binds p}
  where
    s = S.fromList vs

define :: DLVar -> DLExpr -> Path -> Path
define v e p = (bind [v] p) {p_defs = M.insert v e $ p_defs p}

stmt :: DLVar -> DLStmt -> Path -> [Path]
stmt me s p = case s of
  DL_Nop _ -> [p]
  DL_Let _ lv e ->
    let mv = lv2mdv lv
     in [maybe id (\v -> define v e) mv $ expr me mv e p]
  -- A loop over an array that moves money is unrolled before this.
  DL_ArrayMap _ lv _ _ _ _ -> [bindLet lv]
  DL_ArrayReduce _ lv _ _ _ _ _ _ -> [bindLet lv]
  DL_MapReduce _ _ lv _ _ _ _ _ _ -> [bindLet lv]
  DL_Var _ v -> [(bind [v] p) {p_facts = M.delete v $ p_facts p}]
  DL_Set _ v a ->
    let f = case dataOf p a of
          Just (t, x) -> F_Data t $ resolve p x
          Nothing -> F_Arg $ resolve p a
     in [p {p_facts = M.insert v f $ p_facts p}]
  DL_LocalDo _ _ t -> tail_ t p
  DL_LocalIf _ _ c x y -> compact $ concatMap (\(p', t) -> tail_ t p') $ ifs me p c x y
  DL_LocalSwitch _ v csm -> compact $ concatMap (\(p', t) -> tail_ t p') $ switches p v csm
  DL_Only {} -> [p]
  where
    tail_ = localTail me
    bindLet lv = bind (maybeToList $ lv2mdv lv) p

localTail :: DLVar -> DLTail -> Path -> [Path]
localTail me t p = case t of
  DT_Return _ -> [p]
  DT_Com s k -> compact $ concatMap (localTail me k) $ stmt me s p

block :: DLVar -> DLBlock -> Path -> [(Path, DLArg)]
block me (DLBlock _ _ t a) = map (,a) . localTail me t

ifs :: DLVar -> Path -> DLArg -> k -> k -> [(Path, k)]
ifs me p c x y =
  case truth p c of
    Just True -> [yes]
    Just False -> [no]
    Nothing -> [yes, no]
  where
    yes = (only (senders me p c) p, x)
    no = (p, y)

switches :: Path -> DLVar -> SwitchCases k -> [(Path, k)]
switches p ov (SwitchCases csm) =
  case dataOf p $ DLA_Var ov of
    Just (t, a) | Just (SwitchCase vl k) <- M.lookup t csm -> [(fact vl a, k)]
    _ -> flip map (M.elems csm) $ \(SwitchCase vl k) -> (bind [varLetVar vl] p, k)
  where
    fact vl a =
      let v = varLetVar vl
          p' = bind [v] p
       in p' {p_facts = M.insert v (F_Arg a) $ p_facts p'}

expr :: DLVar -> Maybe DLVar -> DLExpr -> Path -> Path
expr me mv e p = case e of
  DLE_Claim _ _ ct a _
    | ct `elem` [CT_Require, CT_Enforce] -> only (senders me p a) p
  DLE_CheckPay _ _ a mt -> payIn (currency mt) a p
  DLE_Transfer _ _ a mt -> payOut (currency mt) a p
  DLE_TokenBurn _ t a -> payOut (currency $ Just t) a p
  DLE_Remote _ _ _ _ r -> remote r p
  DLE_ContractNew _ _ r -> remote r p
  DLE_TokenNew _ (DLTokenNew {..}) -> arrives (DLA_Var <$> mv) (amount dtn_supply) p
  DLE_GetUntrackedFunds _ mt _ -> arrives (currency mt) [A_Some] p
  _ -> p
  where
    currency = fmap $ resolve p
    amount a = case resolve p a of
      DLA_Literal (DLL_Int _ _ 0) -> []
      DLA_Literal (DLL_Int _ _ n) -> [A_Num n]
      a' -> [A_Arg a']
    add t as = M.insertWith (<>) t as
    payIn t a q = q {p_payIn = add t (amount a) $ p_payIn q}
    payOut t a q = q {p_payOut = add t (amount a) $ p_payOut q}
    arrives t as q = q {p_arrives = add t as $ p_arrives q}
    remote (DLRemote {dr_pay = DLPayAmt {..}, dr_bills = DLWithBill {..}}) q0 =
      let q1 = foldr (\(a, t) -> payOut (currency $ Just t) a) (payOut Nothing pa_net q0) pa_ks
          billed = [Nothing | dwb_net_billed] <> map (currency . Just) dwb_tok_billed
       in foldr (`arrives` [A_Some]) q1 billed

-- | Follow at most `maxPaths` paths; join those that differ only in what they
-- know.
compact :: [Path] -> [Path]
compact ps
  | length ps < 2 = ps
  | length ps' <= maxPaths = ps'
  | otherwise = [merge ps']
  where
    ps' = map (foldr1 same) groups
    groups = M.elems $ M.fromListWith (flip (<>)) $ map (\p -> (summary p, [p])) $ filter possible ps
    summary (Path {..}) = (p_who, norm p_payIn, norm p_payOut, norm p_arrives, p_paid, p_wasEmpty)
    norm = M.filter (not . null) . M.map sort
    same a b =
      a
        { p_facts = M.mapMaybe id $ M.intersectionWith (\x y -> if x == y then Just x else Nothing) (p_facts a) (p_facts b)
        , p_defs = M.union (p_defs a) (p_defs b)
        , p_scope = S.union (p_scope a) (p_scope b)
        , p_binds = S.union (p_binds a) (p_binds b)
        }
    -- May take in what any of them does, and surely pays out only what all do.
    merge qs =
      (foldr1 same qs)
        { p_who = foldr1 orWho $ map p_who qs
        , p_payIn = M.unionsWith most $ map p_payIn qs
        , p_arrives = M.unionsWith most $ map p_arrives qs
        , p_payOut = foldr1 (M.intersectionWith common) $ map p_payOut qs
        , p_paid = S.unions $ map paysOut qs
        , p_wasEmpty = all p_wasEmpty qs
        }
    most a b = a <> (b \\ a)
    common a b = a \\ (a \\ b)

--- Values

resolve :: Path -> DLArg -> DLArg
resolve p a = case a of
  DLA_Var v
    | Just (F_Arg a') <- M.lookup v $ p_facts p -> if a' == a then a else resolve p a'
    | Just e <- M.lookup v $ p_defs p -> case e of
      DLE_Arg _ a' -> resolve p a'
      -- A log returns what it logs.
      DLE_EmitLog _ _ [v'] -> resolve p $ DLA_Var v'
      _ -> a
  _ -> a

dataOf :: Path -> DLArg -> Maybe (SLVar, DLArg)
dataOf p a = case resolve p a of
  DLA_Var v
    | Just (F_Data t x) <- M.lookup v $ p_facts p -> Just (t, x)
    | Just (DLE_LArg _ (DLLA_Data _ t x)) <- M.lookup v $ p_defs p -> Just (t, x)
  _ -> Nothing

ite :: Path -> DLArg -> Maybe (DLArg, DLArg, DLArg)
ite p = \case
  DLA_Var v | Just (DLE_PrimOp _ IF_THEN_ELSE [c, x, y]) <- M.lookup v $ p_defs p -> Just (c, x, y)
  _ -> Nothing

truth :: Path -> DLArg -> Maybe Bool
truth p a0 = case resolve p a0 of
  DLA_Literal (DLL_Bool b) -> Just b
  a | Just (c, x, y) <- ite p a -> case truth p c of
    Just True -> truth p x
    Just False -> truth p y
    Nothing -> let x' = truth p x in if x' == truth p y then x' else Nothing
  _ -> Nothing

-- | The accounts that can make this true. Nothing: anyone, or it is not known.
senders :: DLVar -> Path -> DLArg -> Maybe (S.Set DLArg)
senders me p a0 =
  case (truth p a0, resolve p a0) of
    (Just True, _) -> Nothing
    (Just False, _) -> Just mempty
    (_, a)
      | Just (c, x, y) <- ite p a ->
        (senders me p c `andWho` senders me p x) `orWho` senders me p y
    (_, DLA_Var v)
      | Just (DLE_PrimOp _ ADDRESS_EQ [x, y]) <- M.lookup v $ p_defs p ->
        case (isMe x, isMe y) of
          (True, False) -> Just $ S.singleton $ resolve p y
          (False, True) -> Just $ S.singleton $ resolve p x
          _ -> Nothing
    _ -> Nothing
  where
    isMe = (== DLA_Var me) . resolve p

-- | Whether someone can take this path. Nobody can if a check is `false`.
possible :: Path -> Bool
possible = (/= Just mempty) . p_who

only :: Maybe (S.Set DLArg) -> Path -> Path
only w p = p {p_who = p_who p `andWho` w}

andWho, orWho :: Maybe (S.Set DLArg) -> Maybe (S.Set DLArg) -> Maybe (S.Set DLArg)
andWho Nothing b = b
andWho a Nothing = a
andWho (Just a) (Just b) = Just $ S.intersection a b
orWho a b = S.union <$> a <*> b

--- What a step does to the balance

-- | What is left of the amounts that go in and out, without those in both.
net :: [Amount] -> [Amount] -> ([Amount], [Amount])
net i0 o0 =
  case (mapM num i, mapM num o) of
    (Just is, Just os) ->
      case compare (sum is) (sum os) of
        GT -> ([A_Num $ sum is - sum os], [])
        LT -> ([], [A_Num $ sum os - sum is])
        EQ -> ([], [])
    _ -> (i, o)
  where
    i = i0 \\ o0
    o = o0 \\ i0
    num = \case
      A_Num n -> Just n
      _ -> Nothing

amounts :: Currency -> Amounts -> [Amount]
amounts = M.findWithDefault []

-- | The currencies that this path pays out, and does not also take in.
paysOut :: Path -> S.Set Currency
paysOut (Path {..}) = S.union p_paid $ S.filter pays $ M.keysSet p_payOut
  where
    pays t = case net (amounts t p_payIn) (amounts t p_payOut) of
      ([], _ : _) -> True
      _ -> False

-- | What may be held after this path, given what may be held before it.
heldAfter :: Path -> S.Set Currency -> S.Set Currency
heldAfter (Path {..}) h0 = foldr go h1 $ S.unions $ map M.keysSet [p_payIn, p_payOut, p_arrives]
  where
    h1 = if p_wasEmpty then S.delete Nothing h0 else h0
    go t h = case net (amounts t p_payIn <> amounts t p_arrives) (amounts t p_payOut) of
      ([], [A_Arg (DLA_Var v)]) | isNothing t && isBalance v -> S.delete t h
      ([], _) -> h
      _ -> S.insert t h

--- The answer

findings :: M.Map DLVar (Node, [Edge]) -> [StuckFunds]
findings g =
  -- Several tokens can be made on one line, and have no name.
  nub $ map finding $ sortOn (\((t, mw), _) -> (isJust mw, t, mw)) $ M.toList stuck
  where
    allEdges = concatMap snd $ M.elems g
    loopVars = S.fromList $ concat $ mapMaybe (fmap allVars . n_loop . fst) $ M.elems g
    allVars l = l_vars l <> maybe [] allVars (l_outer l)
    accounts = S.unions $ mapMaybe (p_who . e_path) allEdges
    held = fixHeld $ M.map (const mempty) g
    fixHeld h =
      let new = M.fromListWith S.union $ do
            (k, (_, es)) <- M.toList g
            Edge {..} <- es
            n <- maybeToList e_dest
            return (n_key n, heldAfter e_path $ h M.! k)
          h' = M.unionWith S.union h new
       in if h' == h then h else fixHeld h'
    -- Could the money leave if `mw` never did anything again? An account that
    -- goes out of scope will be another one the next time.
    leaves t = go mempty
      where
        go _ [] = False
        go seen ((k, mw) : todo)
          | (k, mw) `S.member` seen = go seen todo
          | any out es = True
          | otherwise = go (S.insert (k, mw) seen) $ mapMaybe next es <> todo
          where
            es = filter (not . needs mw) $ snd $ g M.! k
            out (Edge {..}) = isNothing e_dest || t `S.member` paysOut e_path
            next (Edge {..}) = flip fmap e_dest $ \n ->
              (n_key n, if maybe False (still e_path n) mw then mw else Nothing)
    needs mw (Edge {..}) = isJust mw && p_who e_path == (S.singleton <$> mw)
    still p n = \case
      DLA_Var v -> v `S.member` n_scope n && not (v `S.member` p_binds p)
      _ -> True
    fixed n = \case
      DLA_Var v -> v `S.member` n_scope n && not (v `S.member` loopVars)
      _ -> True
    stuck = M.fromListWith (<>) $ do
      (k, (n, _)) <- M.toList g
      t <- S.toList $ held M.! k
      mw <- case leaves t [(k, Nothing)] of
        False -> [Nothing]
        True -> [Just w | w <- S.toList accounts, fixed n w, not $ leaves t [(k, Just w)]]
      return ((t, mw), [n_at n])
    finding ((t, mw), ats) =
      StuckFunds
        { sf_currency = nameOf "token" <$> t
        , sf_needs = nameOf "account" <$> mw
        , sf_onlyPayer = maybe False (onlyPayer t) mw
        , sf_at = S.toAscList $ S.fromList ats
        }
    onlyPayer t w = all (byW w) $ filter (not . null . amounts t . p_payIn . e_path) allEdges
    byW w (Edge {..}) = (DLA_Var <$> e_sender) == Just w || p_who e_path == Just (S.singleton w)
    -- The name in the source of this variable, or of another for the same value
    names = M.fromListWith (flip const) $ do
      (Node {..}, _) <- M.elems g
      (v, e) <- M.toList n_defs
      nm <- maybeToList $ written v
      v' <- case e of
        DLE_Arg _ (DLA_Var x) -> [x]
        DLE_EmitLog _ _ [x] -> [x]
        _ -> []
      return (v', nm)
    nameOf what = \case
      DLA_Var v
        | Just nm <- written v -> nm
        | Just nm <- M.lookup v names -> nm
        | [l, _] <- srcloc_line_col $ srclocOf v -> "the " <> what <> " set at line " <> show l
      DLA_Var _ -> "one " <> what
      _ -> "a fixed " <> what
    written (DLVar _ mn _ _) = case snd <$> mn of
      Just nm@(c : _) | nm /= "this" && not (isDigit c) && all (\x -> isAlphaNum x || x == '_') nm -> Just nm
      _ -> Nothing
