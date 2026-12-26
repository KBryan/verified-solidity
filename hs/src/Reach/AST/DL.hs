{-# OPTIONS_GHC -Wno-missing-export-lists #-}

module Reach.AST.DL where

import qualified Data.Map.Strict as M
import qualified Data.Sequence as Seq
import qualified Data.Set as S
import GHC.Generics
import Reach.AST.Base
import Reach.AST.DLBase
import Reach.Connector
import Reach.Counter
import Reach.Pretty
import Reach.Texty

data Purity
  = ImpureUnless (S.Set Int)
  | Impure
  | Pure
  deriving (Eq, Generic, Show)

impureUnless :: S.Set Int -> Purity
impureUnless x =
  case S.null x of
    True -> Pure
    False -> ImpureUnless x

instance Semigroup Purity where
  ImpureUnless x <> ImpureUnless y = ImpureUnless (x <> y)
  Impure <> _ = Impure
  _ <> Impure = Impure
  Pure <> y = y
  x <> Pure = x

instance Monoid Purity where
  mempty = Pure

instance Pretty Purity where
  pretty = \case
    Impure -> "impure"
    ImpureUnless rets -> "impure(" <> pretty rets <> ")"
    Pure -> "pure"

class HasPurity a where
  hasPurity :: a -> Purity

hasIsPure :: HasPurity a => a -> Bool
hasIsPure x =
  case hasPurity x of
    Pure -> True
    Impure -> False
    ImpureUnless r -> S.null r

instance HasPurity a => HasPurity (Seq.Seq a) where
  hasPurity = foldMap hasPurity

data StmtAnnot = StmtAnnot
  { sa_purity :: Purity
  , sa_local :: Bool
  }
  deriving (Eq, Generic, Show)

instance Pretty StmtAnnot where
  pretty (StmtAnnot {..}) = pretty sa_purity <> h sa_local "local"
    where
      h x s = if x then " " <> s else ""

instance Semigroup StmtAnnot where
  (StmtAnnot xp xl) <> (StmtAnnot yp yl) = (StmtAnnot (xp <> yp) (xl && yl))

instance Monoid StmtAnnot where
  mempty = StmtAnnot mempty True

instance HasPurity StmtAnnot where
  hasPurity = sa_purity

instance IsLocal StmtAnnot where
  isLocal = sa_local

mkAnnot :: HasPurity a => IsLocal a => a -> StmtAnnot
mkAnnot a = StmtAnnot {..}
  where
    sa_purity = hasPurity a
    sa_local = isLocal a

data DLSStmt
  = DLS_Let SrcLoc DLLetVar DLExpr
  | DLS_ArrayMap SrcLoc DLLetVar [DLArg] [DLVarLet] DLVarLet DLSBlock
  | DLS_ArrayReduce SrcLoc DLLetVar [DLArg] DLArg DLVarLet [DLVarLet] DLVarLet DLSBlock
  | DLS_If SrcLoc (Maybe DLVar) DLArg StmtAnnot DLStmts DLStmts
  | DLS_Switch SrcLoc DLVar StmtAnnot (SwitchCases DLStmts)
  | DLS_Return SrcLoc Int DLArg
  | DLS_Prompt SrcLoc DLVar StmtAnnot DLStmts
  | DLS_Stop SrcLoc
  | DLS_Unreachable SrcLoc [SLCtxtFrame] String
  | DLS_Only SrcLoc SLPart DLStmts
  | DLS_ToConsensus
      { dls_tc_at :: SrcLoc
      , dls_tc_send :: M.Map SLPart DLSend
      , dls_tc_recv :: DLRecv DLStmts
      , dls_tc_mtime :: Maybe (DLTimeArg, DLStmts)
      }
  | DLS_FromConsensus SrcLoc [SLCtxtFrame] DLStmts
  | DLS_While
      { dls_w_at :: SrcLoc
      , dls_w_asn :: DLAssignment
      , dls_w_inv :: [DLInvariant DLSBlock]
      , dls_w_cond :: DLSBlock
      , dls_w_body :: DLStmts
      }
  | DLS_Continue SrcLoc DLAssignment
  | DLS_FluidSet SrcLoc FluidVar DLArg
  | DLS_FluidRef SrcLoc DLVar FluidVar
  | DLS_MapReduce SrcLoc Int DLLetVar DLMVar DLArg DLVarLet DLVarLet DLVarLet DLSBlock
  | DLS_Throw SrcLoc DLArg Bool
  | DLS_Try SrcLoc DLStmts DLVar DLStmts
  | DLS_ViewIs SrcLoc (Maybe SLPart) SLVar (Maybe DLSExportBlock)
  | DLS_TokenMetaGet TokenMeta SrcLoc DLVar DLArg (Maybe Int)
  | DLS_TokenMetaSet TokenMeta SrcLoc DLArg DLArg (Maybe Int) Bool
  deriving (Eq, Generic)

data TokenMeta
  = TM_Balance
  | TM_Supply
  | TM_Destroyed
  deriving (Eq, Enum, Ord, Show)

tmTypeOf :: TokenMeta -> DLType
tmTypeOf = \case
  TM_Balance -> T_UInt UI_Word
  TM_Supply -> T_UInt UI_Word
  TM_Destroyed -> T_Bool

instance Pretty DLSStmt where
  pretty d =
    case d of
      DLS_Let _ DLV_Eff e -> pretty e <> semi
      DLS_Let _ (DLV_Let _ v) e ->
        "const" <+> pretty v <+> "=" <+> pretty e <> semi
      DLS_ArrayMap _ ans x a i f -> prettyMap ans x a i f
      DLS_ArrayReduce _ ans x z b a i f -> prettyReduce ans x z b a i f
      DLS_If _ _ ca sa ts fs ->
        prettyIf (pretty ca <+> braces (pretty sa)) (render_dls ts) (render_dls fs)
      DLS_Switch _ ov _ csm -> pretty $ SwitchCasesUse ov csm
      DLS_Return _ ret rv ->
        "throw" <> parens (pretty rv) <> ".to" <> parens (viaShow ret) <> semi
      DLS_Prompt _ ret sa bodys ->
        "prompt" <> parens (pretty ret <+> braces (pretty sa)) <+> ns bodys <> semi
      DLS_Stop _ ->
        prettyStop
      DLS_Unreachable {} ->
        "unreachable;"
      DLS_Only _ who onlys ->
        prettyOnly who (ns onlys)
      DLS_ToConsensus {..} ->
        prettyToConsensus__ ("?" :: String) dls_tc_send dls_tc_recv dls_tc_mtime
      DLS_FromConsensus _ _ more ->
        prettyCommit <> hardline <> render_dls more
      DLS_While _ asn inv cond body ->
        prettyWhile asn inv cond $ render_dls body
      DLS_Continue _ cont_da ->
        prettyContinue cont_da
      DLS_FluidSet _ fv da ->
        "fluid" <+> pretty fv <+> ":=" <+> pretty da
      DLS_FluidRef _ dv fv ->
        pretty dv <+> "<-" <+> "fluid" <+> pretty fv
      DLS_MapReduce _ _mri ans x z b k a f -> prettyReduce ans x z b a k f
      DLS_Throw _ dv local -> if local then "local" else "nonlocal" <+> "throw" <+> pretty dv
      DLS_Try _ e hv hs -> "try" <+> ns e <+> "catch" <+> parens (pretty hv) <+> ns hs
      DLS_ViewIs _ v k a -> prettyViewIs v k a
      DLS_TokenMetaGet ty _ dv tok mp -> "tokenMetaGet" <> parens (comma_sep [viaShow ty, pretty dv, pretty tok, pretty mp])
      DLS_TokenMetaSet ty _ tok val mp i -> "tokenMetaSet" <> parens (comma_sep [viaShow ty, pretty tok, pretty val, pretty mp, pretty i])
    where
      ns x = render_nest $ render_dls x

render_dls :: DLStmts -> Doc
render_dls ss = concatWith (surround hardline) $ fmap pretty ss

instance SrcLocOf DLSStmt where
  srclocOf = \case
    DLS_Let a _ _ -> a
    DLS_ArrayMap a _ _ _ _ _ -> a
    DLS_ArrayReduce a _ _ _ _ _ _ _ -> a
    DLS_If a _ _ _ _ _ -> a
    DLS_Switch a _ _ _ -> a
    DLS_Return a _ _ -> a
    DLS_Prompt a _ _ _ -> a
    DLS_Stop a -> a
    DLS_Unreachable a _ _ -> a
    DLS_Only a _ _ -> a
    DLS_ToConsensus {..} -> dls_tc_at
    DLS_FromConsensus a _ _ -> a
    DLS_While {..} -> dls_w_at
    DLS_Continue a _ -> a
    DLS_FluidSet a _ _ -> a
    DLS_FluidRef a _ _ -> a
    DLS_MapReduce a _ _ _ _ _ _ _ _ -> a
    DLS_Throw a _ _ -> a
    DLS_Try a _ _ _ -> a
    DLS_ViewIs a _ _ _ -> a
    DLS_TokenMetaGet _ a _ _ _ -> a
    DLS_TokenMetaSet _ a _ _ _ _ -> a

instance HasPurity DLSStmt where
  hasPurity = \case
    DLS_Let _ _ e -> fb $ isPure e
    DLS_ArrayMap _ _ _ _ _ (DLSBlock _ _ ss _) -> hasPurity ss
    DLS_ArrayReduce _ _ _ _ _ _ _ (DLSBlock _ _ ss _) -> hasPurity ss
    DLS_If _ _ _ a _ _ -> hasPurity a
    DLS_Switch _ _ a _ -> hasPurity a
    DLS_Return _ ret _ -> ImpureUnless $ S.singleton ret
    DLS_Prompt _ (DLVar _ _ _ ret) a _ -> rm ret $ hasPurity a
    DLS_Stop {} -> fb False
    DLS_Unreachable {} -> fb True
    DLS_Only _ _ ss -> hasPurity ss
    DLS_ToConsensus {} -> fb False
    DLS_FromConsensus {} -> fb False
    DLS_While {} -> fb False
    DLS_Continue {} -> fb False
    DLS_FluidSet {} -> fb False
    DLS_FluidRef {} -> fb True
    DLS_MapReduce {} -> fb True
    DLS_Throw {} -> fb False
    DLS_Try _ b _ h -> hasPurity b <> hasPurity h
    DLS_ViewIs {} -> fb False
    DLS_TokenMetaGet {} -> fb True
    DLS_TokenMetaSet {} -> fb False
    where
      rm r = \case
        ImpureUnless rs -> impureUnless $ S.delete r rs
        x -> x
      fb = \case
        True -> Pure
        False -> Impure

instance IsLocal DLSStmt where
  isLocal = \case
    DLS_Let _ _ e -> isLocal e
    DLS_ArrayMap _ _ _ _ _ (DLSBlock _ _ ss _) -> isLocal ss
    DLS_ArrayReduce _ _ _ _ _ _ _ (DLSBlock _ _ ss _) -> isLocal ss
    DLS_If _ _ _ a _ _ -> isLocal a
    DLS_Switch _ _ a _ -> isLocal a
    DLS_Return {} -> True
    DLS_Prompt _ _ a _ -> isLocal a
    DLS_Stop {} -> False
    DLS_Unreachable {} -> True
    DLS_Only {} -> True
    DLS_ToConsensus {} -> False
    DLS_FromConsensus {} -> False
    DLS_While {} -> False
    DLS_Continue {} -> False
    DLS_FluidSet {} -> True
    DLS_FluidRef {} -> True
    DLS_MapReduce {} -> True
    DLS_Throw _ _ local -> local
    DLS_Try _ b _ h -> isLocal b && isLocal h
    DLS_ViewIs {} -> False
    DLS_TokenMetaGet {} -> True
    DLS_TokenMetaSet {} -> False

type DLStmts = Seq.Seq DLSStmt

instance Pretty (Seq.Seq DLSStmt) where
  pretty = render_dls

data DLSBlock
  = DLSBlock SrcLoc [SLCtxtFrame] DLStmts DLArg
  deriving (Eq, Generic)

-- | Can this `if` or `switch` stay a local branch, with the code after it
-- emitted once, rather than having that code copied into every branch?
-- It can when its branches hold only `effectsInPlace` code, transfers,
-- remote calls, or token burns and destroys.
-- Copying is exponential in the number of such branches in a row.
--
-- A transfer updates the balance, a fluid variable (for a non-network token,
-- with `tokenMetaSet`), which `defluid` merges out of a local branch; a loop would have to carry it between iterations,
-- so transfers are allowed in branches but not in `effectsInPlace` loops.
branchStaysLocal :: DLSStmt -> Bool
branchStaysLocal = branchStaysLocal_ True

branchStaysLocal_ :: Bool -> DLSStmt -> Bool
branchStaysLocal_ transfers = \case
  DLS_If _ _ _ _ t f -> all ok t && all ok f
  DLS_Switch _ _ _ (SwitchCases csm) -> all (all ok . sc_k) $ M.elems csm
  _ -> False
  where
    ok = effectsInPlace_ transfers

-- | Is this statement local code, or code whose only effects are map writes
-- and user events, which never leaves its block by `return` or `throw`?
-- Such code can sit inside a local branch or the body of an `Array.range`
-- loop: the connectors emit map writes and events in place, verification
-- unrolls loops and guards a map write with its path condition, and the
-- optimizer forgets the map reads that a branch or loop may have changed.
effectsInPlace :: DLSStmt -> Bool
effectsInPlace = effectsInPlace_ False

-- | `effectsInPlace`, also allowing transfers, remote calls, and token burns
-- and destroys when the flag is set.
effectsInPlace_ :: Bool -> DLSStmt -> Bool
effectsInPlace_ transfers = \case
  DLS_Let _ _ e -> isLocal e || inPlace e
  s@(DLS_If {}) -> branchStaysLocal_ transfers s
  s@(DLS_Switch {}) -> branchStaysLocal_ transfers s
  DLS_ArrayMap _ _ _ _ _ (DLSBlock _ _ ss _) -> all effectsInPlace ss
  DLS_ArrayReduce _ _ _ _ _ _ _ (DLSBlock _ _ ss _) -> all effectsInPlace ss
  -- A local prompt returns to itself.
  DLS_Prompt _ _ a _ | isLocal a -> True
  -- An effectful function call. In a branch it may return from inside its
  -- own branches (see `promptStaysLocal`); in a loop its `return` may come
  -- only last.
  DLS_Prompt _ (DLVar _ _ _ ret) _ ss
    | transfers -> all (returnsIn ret) ss
    | otherwise ->
      case Seq.viewr ss of
        body Seq.:> DLS_Return _ ret' _ | ret' == ret -> all rec body
        _ -> all rec ss
  -- A transfer of a non-network token records its new balance.
  DLS_TokenMetaSet _ _ _ _ _ False -> transfers
  DLS_Return {} -> False
  DLS_Throw {} -> False
  DLS_Try {} -> False
  s -> isLocal s
  where
    rec = effectsInPlace_ transfers
    inPlace = \case
      DLE_MapSet {} -> True
      DLE_EmitLog _ (L_Event {}) _ -> True
      DLE_Transfer {} -> transfers
      -- A remote call, and the internal log that records its result for the
      -- frontend. Like a transfer, it moves the balance, through a fluid; its
      -- result is havocked, so verification needs nothing else from it.
      DLE_Remote {} -> transfers
      -- The same, but the balance stays.
      DLE_EvmRead {} -> transfers
      DLE_EmitLog _ L_Internal _ -> transfers
      -- An API's result, recorded for its caller. `APICut` checks that every
      -- path through the API's code records one.
      DLE_EmitLog _ (L_Api _) _ -> transfers
      -- Burning and destroying a token. Like a transfer, they change the
      -- token's balance, supply or destroyed flag, which are fluids.
      DLE_TokenBurn {} -> transfers
      DLE_TokenDestroy {} -> transfers
      _ -> False

-- | Can this effectful function call be emitted in place, as a local block
-- that sets its result where it returns, with the code after the call
-- emitted once, rather than having that code copied to every `return`?
-- It can when its code is `effectsInPlace` (with transfers) apart from
-- returns to the call itself, which may sit in its branches: a branch with
-- a `return` must have one on both sides, so each `return` ends the call.
-- Copying is exponential in the number of such calls in a row.
promptStaysLocal :: DLSStmt -> Bool
promptStaysLocal = \case
  DLS_Prompt _ (DLVar _ _ _ ret) _ ss -> all (returnsIn ret) ss
  _ -> False

-- | `effectsInPlace` (with transfers), also allowing returns to `ret`.
returnsIn :: Int -> DLSStmt -> Bool
returnsIn ret = \case
  DLS_Return _ ret' _ -> ret' == ret
  DLS_If _ _ _ _ t f -> all rec t && all rec f
  DLS_Switch _ _ _ (SwitchCases csm) -> all (all rec . sc_k) $ M.elems csm
  s -> effectsInPlace_ True s
  where
    rec = returnsIn ret

instance Pretty DLSBlock where
  pretty (DLSBlock _at _ ss da) = prettyBlock (render_dls ss) da

data DLOpts = DLOpts
  { dlo_verifyArithmetic :: Bool
  , dlo_verifyPerConnector :: Bool
  , dlo_autoTrackPublishedTokens :: Bool
  , dlo_connectors :: Connectors
  , dlo_counter :: Counter
  , dlo_bals :: Int
  , dlo_droppedAsserts :: Counter
  , dlo_aem :: ALGOExitMode
  }
  deriving (Eq, Generic)

instance HasALGOExitMode DLOpts where
  getALGOExitMode = dlo_aem

instance Pretty DLOpts where
  pretty = \case
    DLOpts {..} ->
      braces $
        vsep
          [ "verifyArithmetic: " <> viaShow dlo_verifyArithmetic
          , "verifyPerConnector: " <> viaShow dlo_verifyPerConnector
          , "connectors: " <> viaShow dlo_connectors
          , "autoTrackPublishedTokens: " <> viaShow dlo_autoTrackPublishedTokens
          ]

instance HasCounter DLOpts where
  getCounter (DLOpts {..}) = dlo_counter

type DLSExportBlock = DLinExportBlock DLSBlock

type DLSExports = M.Map SLVar DLSExportBlock

data DLProg = DLProg
  { dlp_at :: SrcLoc
  , dlp_opts :: DLOpts
  , dlp_parts :: SLParts
  , dlp_init :: DLInit
  , dlp_exports :: DLSExports
  , dlp_views :: DLViews
  , dlp_apis :: DLAPIs
  , dlp_aliases :: Aliases
  , dlp_events :: DLEvents
  , dlp_stmts :: DLStmts
  }
  deriving (Generic)

instance HasCounter DLProg where
  getCounter (DLProg {dlp_opts}) = getCounter dlp_opts

instance Pretty DLProg where
  pretty (DLProg _dlp_at _dlp_opts dlp_parts dlp_init dlp_exports dlp_views dlp_apis dlp_aliases dlp_events dlp_stmts) =
    "#lang dl" <> hardline
      <> pretty dlp_parts
      <> hardline
      <> hardline
      <> pretty dlp_init
      <> hardline
      <> pretty dlp_exports
      <> hardline
      <> pretty dlp_views
      <> hardline
      <> pretty dlp_apis
      <> hardline
      <> pretty dlp_aliases
      <> hardline
      <> pretty dlp_events
      <> hardline
      <> render_dls dlp_stmts
