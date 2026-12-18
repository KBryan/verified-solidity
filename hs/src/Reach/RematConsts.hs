-- | Recompute constants in each consensus step instead of saving them.
--
-- A variable defined in one consensus step and used in a later one becomes
-- contract state: every step that keeps it writes it out, and every step that
-- uses it reads it back. When the variable only depends on literals, such as
-- `Bytes(32).pad('')` or `digest` of one, recomputing it is cheaper than
-- storing it.
--
-- This pass records each such constant, then defines a fresh copy of every
-- constant at each point where `EPP` starts a new handler, and renames uses
-- after that point to the copy. Nothing after the point refers to the original
-- variable, so `EPP` does not save it. Copies that are not used are removed
-- by `add_counts`.
--
-- The points are the start of the consensus block after each `publish` (the
-- start of its handler; an API's code starts there too), the start of a
-- `while` loop's condition, body and continuation (the loop is its own handler,
-- and the JS backend gives the condition its own scope), and the start of a
-- view's block.
--
-- It runs after verification, so it does not change what is proved.
module Reach.RematConsts (rematConsts) where

import Control.Monad (foldM, forM)
import Control.Monad.Reader
import Data.Foldable (toList)
import qualified Data.Map.Strict as M
import qualified Data.Sequence as Seq
import Reach.AST.Base
import Reach.AST.DLBase
import Reach.AST.LL
import Reach.CollectCounts
import Reach.Counter
import Reach.Subst

type App = ReaderT Env IO

data Env = Env
  { eCounter :: Counter
  , -- | Constants in definition order, in terms of the original variables
    eConsts :: Seq.Seq (DLVar, DLExpr)
  , -- | The copy of each constant in the current scope
    eRho :: M.Map DLVar DLVar
  }

-- | Expressions that compute the same value wherever they run, given the same
-- arguments.
constForm :: DLExpr -> Bool
constForm = \case
  DLE_Arg {} -> True
  DLE_LArg {} -> True
  DLE_PrimOp _ op _ -> case op of
    -- These read the contract or the chain, not only their arguments.
    SELF_ADDRESS {} -> False
    GET_CONTRACT -> False
    GET_ADDRESS -> False
    GET_COMPANION -> False
    ALGO_BLOCK {} -> False
    _ -> True
  DLE_Digest {} -> True
  DLE_ArrayRef {} -> True
  DLE_ArraySet {} -> True
  DLE_ArrayConcat {} -> True
  DLE_TupleRef {} -> True
  DLE_TupleSet {} -> True
  DLE_ObjectRef {} -> True
  DLE_ObjectSet {} -> True
  DLE_BytesDynCast {} -> True
  DLE_DataTag {} -> True
  DLE_FromSome {} -> True
  _ -> False

isConst :: DLExpr -> App Bool
isConst e = do
  cs <- asks eConsts
  let known = M.fromList $ toList cs
  return $ constForm e && isPure e && all (`M.member` known) (countsl e)

sub :: Subst a => a -> App a
sub x = do
  rho <- asks eRho
  return $ subst_ rho x

-- | Run `m` with a fresh copy of every constant in scope; returns the
-- definitions of the copies.
remat :: SrcLoc -> App a -> App ([DLStmt], a)
remat at m = do
  cs <- asks eConsts
  ctr <- asks eCounter
  let copy (rho, ss) (v@(DLVar vat mloc t _), e) = do
        v' <- DLVar vat mloc t <$> liftIO (incCounter ctr)
        let s = DL_Let at (DLV_Let DVC_Many v') (subst_ rho e)
        return (M.insert v v' rho, ss Seq.|> s)
  (rho', ss) <- foldM copy (mempty, mempty) $ toList cs
  x <- local (\env -> env {eRho = rho'}) m
  return (toList ss, x)

-- | Record `m` if it defines a constant, then run `k`.
afterStmt :: DLStmt -> App a -> App a
afterStmt m k = do
  add <-
    case m of
      DL_Let _ (DLV_Let _ v) e ->
        isConst e >>= \case
          True -> return $ \env -> env {eConsts = eConsts env Seq.|> (v, e)}
          False -> return id
      _ -> return id
  local add k

rematBlock :: DLBlock -> App DLBlock
rematBlock (DLBlock at fs t a) = do
  (ss, (t', a')) <- remat at $ (,) <$> sub t <*> sub a
  return $ DLBlock at fs (foldr DT_Com t' ss) a'

rematC :: SrcLoc -> LLConsensus -> App LLConsensus
rematC at k = do
  (ss, k') <- remat at $ rcC k
  return $ foldr LLC_Com k' ss

rcC :: LLConsensus -> App LLConsensus
rcC = \case
  LLC_Com m k -> do
    m' <- sub m
    LLC_Com m' <$> afterStmt m (rcC k)
  LLC_If at c t f -> LLC_If at <$> sub c <*> rcC t <*> rcC f
  LLC_Switch at v (SwitchCases csm) -> do
    let go (SwitchCase vl k) = SwitchCase vl <$> rcC k
    LLC_Switch at <$> sub v <*> (SwitchCases <$> mapM go csm)
  LLC_FromConsensus at1 at2 fs s ->
    LLC_FromConsensus at1 at2 fs <$> rcS s
  LLC_While at asn invs cond body k -> do
    asn' <- sub asn
    let rinv (DLInvariant b lab) = flip DLInvariant lab <$> rematBlock b
    LLC_While at asn' <$> mapM rinv invs <*> rematBlock cond <*> rematC at body <*> rematC at k
  LLC_Continue at asn -> LLC_Continue at <$> sub asn
  LLC_ViewIs at who v meb k -> do
    let reb (DLinExportBlock eat vs b) = DLinExportBlock eat vs <$> rematBlock b
    LLC_ViewIs at who v <$> mapM reb meb <*> rcC k

rcS :: LLStep -> App LLStep
rcS = \case
  LLS_Com m k -> do
    m' <- sub m
    LLS_Com m' <$> afterStmt m (rcS k)
  s@(LLS_Stop {}) -> return s
  LLS_ToConsensus at lct send (DLRecv from msg time secs didSend k) mtime -> do
    lct' <- sub lct
    send' <- mapM subSend send
    k' <- rematC at k
    mtime' <- forM mtime $ \(ta, s) -> (,) <$> subTime ta <*> rcS s
    return $ LLS_ToConsensus at lct' send' (DLRecv from msg time secs didSend k') mtime'
  where
    subSend (DLSend isClass m p w) = DLSend isClass <$> sub m <*> sub p <*> sub w
    subTime = \case
      Left a -> Left <$> sub a
      Right a -> Right <$> sub a

rematConsts :: LLProg -> IO LLProg
rematConsts p = do
  let env = Env (getCounter $ llp_opts p) mempty mempty
  s' <- flip runReaderT env $ rcS $ llp_step p
  return $ p {llp_step = s'}
