module Reach.MapUses (MapUses, mapReads, mapWrites) where

import qualified Data.Set as S
import Reach.AST.DLBase
import Reach.AST.EP
import Reach.AST.LL

-- | The maps that a part of a program reads, anywhere in it.
mapReads :: MapUses a => a -> S.Set DLMVar
mapReads = mapUses $ \case
  DLE_MapRef _ mv _ _ -> S.singleton mv
  _ -> mempty

-- | The maps that a part of a program writes, anywhere in it, also in the steps
-- and loops that it contains.
mapWrites :: MapUses a => a -> S.Set DLMVar
mapWrites = mapUses $ \case
  DLE_MapSet _ mv _ _ _ -> S.singleton mv
  _ -> mempty

class MapUses a where
  mapUses :: (DLExpr -> S.Set DLMVar) -> a -> S.Set DLMVar

instance MapUses a => MapUses [a] where
  mapUses = foldMap . mapUses

instance MapUses a => MapUses (SwitchCases a) where
  mapUses f (SwitchCases csm) = foldMap (mapUses f . sc_k) csm

instance MapUses DLBlock where
  mapUses f (DLBlock _ _ t _) = mapUses f t

instance MapUses a => MapUses (DLinExportBlock a) where
  mapUses f (DLinExportBlock _ _ b) = mapUses f b

instance MapUses DLStmt where
  mapUses f = \case
    DL_Nop {} -> mempty
    DL_Let _ _ e -> f e
    DL_Var {} -> mempty
    DL_Set {} -> mempty
    DL_LocalDo _ _ t -> mapUses f t
    DL_LocalIf _ _ _ x y -> mapUses f [x, y]
    DL_LocalSwitch _ _ csm -> mapUses f csm
    DL_Only _ _ t -> mapUses f t
    DL_ArrayMap _ _ _ _ _ b -> mapUses f b
    DL_ArrayReduce _ _ _ _ _ _ _ b -> mapUses f b
    DL_MapReduce _ _ _ _ _ _ _ _ b -> mapUses f b

instance MapUses DLTail where
  mapUses f = \case
    DT_Return _ -> mempty
    DT_Com m k -> mapUses f m <> mapUses f k

instance MapUses LLConsensus where
  mapUses f = \case
    LLC_Com m k -> mapUses f m <> mapUses f k
    LLC_If _ _ x y -> mapUses f [x, y]
    LLC_Switch _ _ csm -> mapUses f csm
    LLC_FromConsensus _ _ _ s -> mapUses f s
    LLC_While _ _ _ cond body k -> mapUses f cond <> mapUses f [body, k]
    LLC_Continue {} -> mempty
    LLC_ViewIs _ _ _ _ k -> mapUses f k

instance MapUses LLStep where
  mapUses f = \case
    LLS_Com m k -> mapUses f m <> mapUses f k
    LLS_Stop _ -> mempty
    LLS_ToConsensus _ _ _ recv mtime ->
      mapUses f (dr_k recv) <> foldMap (mapUses f . snd) mtime

instance MapUses ETail where
  mapUses f = \case
    ET_Com m k -> mapUses f m <> mapUses f k
    ET_Stop _ -> mempty
    ET_If _ _ x y -> mapUses f [x, y]
    ET_Switch _ _ csm -> mapUses f csm
    ET_FromConsensus _ _ _ k -> mapUses f k
    ET_ToConsensus {..} ->
      mapUses f et_tc_cons <> foldMap (mapUses f . snd) et_tc_from_mtime
    ET_While _ _ cond body k -> mapUses f cond <> mapUses f [body, k]
    ET_Continue {} -> mempty
