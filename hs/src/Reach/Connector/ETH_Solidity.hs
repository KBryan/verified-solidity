{-# LANGUAGE QuasiQuotes #-}

module Reach.Connector.ETH_Solidity (connect_eth) where

-- https://github.com/reach-sh/reach-lang/blob/8d912e0/hs/src/Reach/Connector/ETH_EVM.hs.dead

import Control.Monad
import Control.Monad.Extra
import Control.Monad.Reader
import Control.Monad.Trans.Except
import Crypto.Hash (Digest, Keccak_256, SHA1, SHA256, hash)
import Data.Aeson as Aeson
import qualified Data.Aeson as AS
import Data.Aeson.Encode.Pretty
import Data.Bifunctor (Bifunctor (first))
import qualified Data.ByteString as BS
import qualified Data.ByteString.Char8 as B
import qualified Data.ByteString.Lazy as LB
import Data.Char (isAlpha, isDigit)
import Data.Foldable
import Data.IORef
import Data.List (intercalate, intersperse)
import Data.List.Extra (splitOn)
import qualified Data.Map.Strict as M
import Data.Maybe (catMaybes, fromMaybe, isNothing, listToMaybe, mapMaybe)
import qualified Data.Set as S
import Data.String (IsString)
import qualified Data.Text as T
import qualified Data.Text.IO as TIO
import qualified Data.Text.Lazy.IO as LTIO
import Generics.Deriving (Generic)
import Reach.AST.Base
import Reach.AST.CL
import Reach.AST.DLBase
import Reach.BuildInfo (compilerName)
import Reach.CLike
import Reach.Connector
import Reach.Connector.ETH_SolCheck
import Reach.Connector.ETH_solc
import Reach.Counter
import Reach.Diagnostics (sourceJson)
import Reach.EmbeddedFiles
import Reach.Inputs
import Reach.InterferenceGraph
import Reach.OutputUtil
import Reach.Texty
import Reach.UnsafeUtil
import Reach.Util
import Reach.VerifyReport (EvmVersion)
import Reach.Version
import Reach.Warning (CodeSize)
import Safe.Foldable (maximumMay)
import System.Directory
import System.FilePath
import Text.Printf

--- Debugging tools

--- You can turn this to True and manually change the Solidity file
dontWriteSol :: Bool
dontWriteSol = False

maxDepth :: Int
maxDepth = 12

apiMaxArgs :: Int
apiMaxArgs = 12

reachEthBackendVersion :: Int
reachEthBackendVersion = 9

contractId :: String
contractId = "ReachContract"

--- Solidity errors

data EthError
  = Err_SolTooManyArgs String String Int
  | Err_SolUnsupported String
  | Err_SolTooLarge CodeSize
  | Err_SolFunName String String
  | Err_SolSameSelector String String String
  deriving (Eq, ErrorMessageForJson, ErrorSuggestions, Generic)

instance HasErrorCode EthError where
  errPrefix = const "RETH"
  errIndex = \case
    Err_SolTooManyArgs {} -> 0
    Err_SolUnsupported {} -> 1
    Err_SolTooLarge {} -> 2
    Err_SolFunName {} -> 3
    Err_SolSameSelector {} -> 4

instance Show EthError where
  show = \case
    Err_SolTooManyArgs viewsOrApis name num ->
      "The ETH connector supports " <> viewsOrApis <> " that have up to "
        <> show apiMaxArgs
        <> " arguments, but "
        <> name
        <> " uses "
        <> show num
        <> "."
    Err_SolUnsupported m ->
      "The ETH connector does not support " <> m <> "."
    Err_SolTooLarge cs -> showTooLarge cs
    Err_SolFunName f why ->
      "A function of a contract on Ethereum cannot have the name `" <> f <> "`: " <> why <> "."
    Err_SolSameSelector x y sel ->
      "The functions `" <> x <> "` and `" <> y <> "` both have the selector 0x" <> sel <> ", so a contract on Ethereum cannot have both. Rename one of them."

showTooLarge :: CodeSize -> String
showTooLarge cs =
  "This contract is too large to deploy on Ethereum: " <> show cs <> ". Make it smaller, or pass `--allow-oversized` if your network allows larger contracts."

--- Solidity helpers

solString :: String -> Doc
solString = pretty . singleQuoted

solNum :: Show n => n -> Doc
solNum i = pretty $ "uint256(" ++ show i ++ ")"

solBraces :: Docs -> Doc
solBraces body = braces (nest $ hardline <> vsep body)

data SolFunctionLike
  = SFLCtor
  | SFLFun Bool Bool Doc (Maybe Doc)

solFunctionLike :: SolFunctionLike -> [Doc] -> Docs -> Docs
solFunctionLike sfl args body = [sflp <+> solBraces body]
  where
    sflp =
      case sfl of
        SFLCtor -> solApply "constructor" args <+> "payable"
        SFLFun ext mut name mret ->
          "function" <+> solApply name args <+> ext' <+> mut' <> ret'
          where
            ret' = case mret of
              Nothing -> ""
              Just ret -> " returns" <+> parens ret
            ext' = if ext then "external" else "internal"
            mut' = if mut then (if ext then "payable" else "") else "view"

solFunction :: Doc -> [Doc] -> Maybe Doc -> Docs -> Docs
solFunction name args mret body =
  solFunctionLike (SFLFun False True name mret) args body

solVersion :: Docs
solVersion = ["pragma solidity ^" <> pretty solcVersionStr <> ";"]

solStdLib :: Docs
solStdLib = [pretty $ B.unpack stdlib_sol]

solCommas :: [Doc] -> Doc
solCommas args = hcat $ intersperse (comma <> space) args

solApply :: Doc -> [Doc] -> Doc
solApply f args = f <> parens (solCommas args)

-- | One reason for a `ReachError`, for the table of `writeRevertTable`
data Revert = Revert
  { rv_number :: Int
  , rv_message :: Maybe String
  , rv_at :: SrcLoc
  , rv_stack :: [SLCtxtFrame]
  }

-- | The numbers that stdlib_reach.sol uses itself. `ctxt_requireMsg` starts
-- after them.
stdlibReverts :: [Revert]
stdlibReverts =
  zipWith (\i m -> Revert i (Just m) sb []) [0 ..] $
    map ("token." <>) ["allowance", "transferFrom", "transfer", "burn", "destroy", "approve", "balanceOf"]

-- | A new number for a `ReachError`, with the string for the comment next to it
solRequireMsg' :: SrcLoc -> [SLCtxtFrame] -> Maybe String -> String -> App Doc
solRequireMsg' rv_at rv_stack rv_message umsg = do
  let smsg = unsafeRedactAbsStr umsg
  idx <- (liftIO . incCounter) =<< (ctxt_requireMsg <$> ask)
  let rv_number = idx
  modifyCtxtIO ctxt_reverts (Revert {..} :)
  return $ solNum idx <+> "/*" <> squotes (pretty $ inBlockComment smsg) <> "*/"

-- | The same, for the message alone, or with where it is about
solRequireMsg :: String -> App Doc
solRequireMsg m = solRequireMsg' sb [] (Just m) m

solRequireMsgAt :: SrcLoc -> [SLCtxtFrame] -> String -> App Doc
solRequireMsgAt at fs m = solRequireMsg' at fs (Just m) $ show (at, fs, m)

solRequire :: App Doc -> Doc -> App Doc
solRequire msg a = do
  mmsg <- msg
  return $ solApply "reachRequire" $ [parens a, mmsg]

checkAt :: SrcLoc -> String -> App Doc
checkAt at m = solRequireMsg' at [] (Just m) $ m <> " at " <> show at

solRequireS :: App Doc -> Doc -> App Docs
solRequireS x y = do
  z <- solRequire x y
  return [z <> semi]

solBinOp :: String -> Doc -> Doc -> Doc
solBinOp o l r = l <+> pretty o <+> r

solEq :: Doc -> Doc -> App Doc
solEq x y = solPrimApply sb (PEQ UI_Word) [x, y]

solSet :: Doc -> Doc -> Doc
solSet x y = solBinOp "=" x y <> semi

solWhen :: Doc -> Docs -> Doc
solWhen c t = "if" <+> parens c <+> solBraces t

solIf_ :: Doc -> Docs -> Docs -> Docs
solIf_ c t f = [solWhen c t <> hardline <> "else" <+> solBraces f]

solIf :: (SolFrag a, SolStmts k) => a -> k -> k -> App Docs
solIf c t f = solIf_ <$> solF c <*> solS t <*> solS f

solIfs_ :: [(Doc, Docs)] -> Docs
solIfs_ = \case
  [] -> []
  ((c, t) : more) ->
    ["if" <+> parens c <+> "{"] <> t
      <> case solIfs_ more of
        [] -> ["}"]
        rec_hd : rec_tl -> ["} else " <> rec_hd] <> rec_tl

solDecl :: Doc -> Doc -> Doc
solDecl n ty = ty <+> n

solStruct :: Doc -> [(Doc, Doc)] -> Maybe Docs
solStruct name = \case
  [] -> Nothing
  fields -> Just $ ["struct" <+> name <+> solBraces (map (<> semi) $ map (uncurry solDecl) fields)]

solEnum :: Doc -> [Doc] -> Docs
solEnum name opts = ["enum" <+> name <+> braces (hcat $ intersperse (comma <> space) opts)]

reachPre :: Doc
reachPre = "_reach_"

solOutput_evt :: DLVar -> Doc
solOutput_evt dv = reachPre <> "oe_" <> solRawVar dv

solMsg_evt :: Pretty i => i -> Doc
solMsg_evt i = reachPre <> "e" <> pretty i

solMapVar :: DLMVar -> Doc
solMapVar (DLMVar i) = pclv $ nameMap i

solMapRefExt_ :: Doc -> Doc
solMapRefExt_ x = x <> "Ref"

solMapRefInt :: DLMVar -> Doc
solMapRefInt = solMapRefInt_ . solMapVar

solMapRefInt_ :: Doc -> Doc
solMapRefInt_ x = "_" <> solMapRefExt_ x

solBlockTime :: Doc
solBlockTime = "uint256(block.number)"

solBlockSecs :: Doc
solBlockSecs = "uint256(block.timestamp)"

solEncode :: [Doc] -> Doc
solEncode = solApply "abi.encode"

solHash :: [Doc] -> Doc
solHash a = solApply "uint256" [solApply "keccak256" [solEncode a]]

solArraySet :: Int -> Doc
solArraySet i = "array_set" <> pretty i

solArrayRef :: Doc -> Doc -> Doc
solArrayRef arr idx = arr <> brackets idx

solVariant :: Doc -> SLVar -> Doc
solVariant t vn = "_enum_" <> t <> "." <> pretty vn

solRawVar :: DLVar -> Doc
solRawVar (DLVar _ _ _ n) = pretty $ "v" ++ show n

solMemVar :: DLVar -> Doc
solMemVar dv = "_f." <> solRawVar dv

memVar :: Doc
memVar = "_Memory"

memVarF :: String -> Doc
memVarF f = memVar <> "." <> pretty f

memTy :: Doc
memTy = "Memory"

memVarDecl :: Doc
memVarDecl = solDecl ("memory" <+> memVar) memTy

solSVSVar :: DLVar -> Doc
solSVSVar dv = "_svs." <> solRawVar dv

vsToType :: [DLVar] -> DLType
vsToType vs = T_Struct $ map go_ty vs
  where
    go_ty v = (show (solRawVar v), varType v)

objPrefix :: (Semigroup a, IsString a) => a -> a
objPrefix = ("_" <>)

--- Compiler

type VarMap = M.Map DLVar Doc

type AesonRib = [(T.Text, Aeson.Value)]

-- What `receive` accepts, besides a call that carries nothing. When a program
-- has reason for more than one, it needs the greatest.
data Receive
  = -- | No ETH.
    R_Nothing
  | -- | ETH that the remote call which is running may send back.
    R_FromRemote
  | -- | ETH from anyone until the program ends, for `getUntrackedFunds`.
    R_Untracked
  deriving (Eq, Ord)

-- The states of `locked`, besides 0, which is open too: no step has run yet, or
-- the program calls nothing and does not use the lock. A step holds the lock
-- from its first check until its state is saved, so whatever it calls cannot
-- start another. `receive` takes ETH back only in `lockPayable`, and views refuse
-- only in `lockHeld`, where the program does not show that it calls anything:
-- see `solSilentCall`.
--
-- `lockEnded` is only for `R_Untracked`, whose `receive` can afford to read one
-- word, and must know both whether a step is running and whether the program has
-- ended. Others end in `lockOpen`, since `current_step` refuses everything.
--
-- A step leaves 1 and not 0, because a change from 0 costs far more gas than one
-- from any other value.
lockOpen, lockHeld, lockRemote, lockPayable, lockEnded :: Doc
lockOpen = "1"
lockHeld = "2"
lockRemote = "3"
lockPayable = "4"
lockEnded = "5"

-- What a program calls, which decides whether its steps hold the lock.
data Calls
  = -- | Nothing that can call back.
    C_Nothing
  | -- | Only remote objects, which may read its views.
    C_Remote
  | -- | Tokens, new contracts or whoever is paid ETH, whose code the program does
    -- not show it runs.
    C_Silent
  deriving (Eq, Ord)

solCalls :: Calls -> App ()
solCalls c = modifyCtxtIO ctxt_calls $ max c

-- Every call from a step to code that may not be Reach's, except for a remote
-- object's, must be recorded with this, or the lock may not be held for it.
solSilentCall :: App ()
solSilentCall = solCalls C_Silent

-- A call to one of the token functions in `stdlib_reach.sol`.
solTokenCall :: Doc -> [Doc] -> App Doc
solTokenCall f args = do
  solSilentCall
  return $ solApply f args

-- What a step does first and last, given what the whole program does.
solLock :: Receive -> Calls -> Docs
solLock r c =
  [ "function _reachEnter(uint256 errMsg) internal" <> mut " view" <+> solBraces (["reachRequire(locked < 2, errMsg);"] <> set lockHeld)
  , "function _reachLeave() internal" <> mut " pure" <+> solBraces (set lockOpen)
  , "function _reachEnd() internal" <> mut " pure" <+> solBraces (set $ if untracked then lockEnded else lockOpen)
  ]
  where
    untracked = r == R_Untracked
    holds = untracked || c /= C_Nothing
    mut m = if holds then "" else m
    set st = if holds then [solSet "locked" st] else []

-- What a view does first. During a silent call, the state is that of before the
-- step, or partly changed.
solViewCheck :: App Docs
solViewCheck =
  readCtxtIO ctxt_calls >>= \case
    C_Silent -> solRequireS (solRequireMsg "a step is running") $ "locked !=" <+> lockHeld
    _ -> return []

-- It must fit in the 2,300 gas that Solidity's `.transfer` forwards, of which
-- one cold storage read takes 2,100. `R_Untracked` has less than 100 gas to spare:
-- do not add to it. Its `locked` is never 0 here, because the first step runs in
-- the constructor, when there is no code to call.
solReceive :: Receive -> App Docs
solReceive r = do
  c <- solRequireS (solRequireMsg "this contract does not take ETH now") $
    case r of
      R_Nothing -> "msg.value == 0"
      R_FromRemote -> "msg.value == 0 || locked ==" <+> lockPayable
      R_Untracked -> "locked ==" <+> lockOpen <+> "|| locked ==" <+> lockPayable
  return ["receive () external payable" <+> solBraces c]

data SolCtxt = SolCtxt
  { ctxt_reverts :: IORef [Revert]
  , ctxt_varm :: IORef VarMap
  , ctxt_mvars :: IORef (S.Set DLVar)
  , ctxt_depths :: IORef (M.Map DLVar Int)
  , ctxt_typei :: IORef (M.Map DLType Int)
  , ctxt_typem :: IORef (M.Map DLType Doc)
  , ctxt_typed :: IORef (M.Map Int Docs)
  , ctxt_typef :: IORef (M.Map Int Docs)
  , ctxt_typeidx :: Counter
  , ctxt_canon :: IORef (M.Map (CanonFun, DLType) Docs)
  , ctxt_varidx :: Counter
  , ctxt_ints :: IORef (M.Map String Docs)
  , ctxt_outputs :: IORef (M.Map String Docs)
  , ctxt_requireMsg :: Counter
  , ctxt_which_msg :: IORef (M.Map Int [DLVar])
  , ctxt_view_json :: IORef AesonRib
  , ctxt_receive :: IORef Receive
  , ctxt_calls :: IORef Calls
  , -- | The `immutable` of each address that is read, and its definition. One
    -- declaration may be used for several types, and each has to be tried.
    ctxt_evmReads :: IORef (M.Map (DLEvmRead, DLType) (Doc, Doc))
  , -- | Where the program has what is being emitted, for an error in its type
    ctxt_at :: SrcLoc
  }

-- | Emit something that the program has at this place.
emitAt :: SrcLoc -> App a -> App a
emitAt at = local (\e -> e {ctxt_at = at})

instance HasCounter SolCtxt where
  getCounter = ctxt_varidx

readCtxtIO :: (SolCtxt -> IORef a) -> App a
readCtxtIO f = (liftIO . readIORef) =<< (f <$> ask)

modifyCtxtIO :: (SolCtxt -> IORef a) -> (a -> a) -> App ()
modifyCtxtIO f m = (liftIO . (flip modifyIORef m)) =<< (f <$> ask)

type App = ReaderT SolCtxt IO

type Docs = [Doc]

class SolStmts a where
  solS :: a -> App Docs

instance (SolStmts a) => SolStmts [a] where
  solS = concatMapM solS

class SolFrag a where
  solF :: a -> App Doc

addInterface :: Doc -> [Doc] -> Doc -> App Doc
addInterface f dom rng = do
  let body = "function" <+> solApply f dom <+> "external payable returns" <+> parens rng <> semi
  let body' = show $ hash @BS.ByteString @SHA1 $ bpack $ show body
  let ip = "I" <> body'
  let ip' = pretty ip
  let idef = ["interface" <+> ip' <+> solBraces [body]]
  modifyCtxtIO ctxt_ints $ M.insert ip idef
  return $ ip' <> "." <> f <> ".selector"

allocRawVar :: App Doc
allocRawVar = (pretty . (++) "v" . show) <$> allocVarIdx

extendVarMap :: VarMap -> App ()
extendVarMap vm1 = do
  varmr <- ctxt_varm <$> ask
  liftIO $ modifyIORef varmr $ (<>) vm1

addVar :: DLVar -> Doc -> App ()
addVar v x = extendVarMap $ M.singleton v x

addVar' :: DLVar -> App Doc
addVar' v = do
  let v' = solRawVar v
  addVar v v'
  return v'

addVars_ :: (DLVar -> Doc) -> [DLVar] -> App ()
addVars_ f l = extendVarMap $ M.fromList $ map (\v -> (v, f v)) l

addVars :: (DLVar -> Doc) -> [DLVarLet] -> App ()
addVars f = addVars_ f . map varLetVar

freshVarMap :: App a -> App a
freshVarMap m = do
  let d f = liftIO . dupeIORef . f =<< ask
  varmr' <- d ctxt_varm
  mvars' <- d ctxt_mvars
  depths' <- d ctxt_depths
  local
    (\e ->
       e
         { ctxt_varm = varmr'
         , ctxt_mvars = mvars'
         , ctxt_depths = depths'
         })
    m

readMemVars :: App (S.Set DLVar)
readMemVars = readCtxtIO ctxt_mvars

addMemVar :: DLVar -> App ()
addMemVar v = do
  addVar v $ solMemVar v
  mvars <- ctxt_mvars <$> ask
  liftIO $ modifyIORef mvars $ S.insert v

allocMemVar :: SrcLoc -> DLType -> App Doc
allocMemVar at t = do
  dv <- allocVar at t
  addMemVar dv
  return $ solMemVar dv

addMemVars :: [DLVar] -> App ()
addMemVars = mapM_ addMemVar

recordDepth :: DLVar -> Int -> App ()
recordDepth v d = modifyCtxtIO ctxt_depths $ M.insert v d

readDepth :: DLVar -> App Int
readDepth v = do
  mvars <- readCtxtIO ctxt_depths
  return $ fromMaybe 0 $ M.lookup v mvars

uint8ArrayToString :: Integer -> Doc -> App Doc
uint8ArrayToString len x = do
  let xs =
        case len > byteChunkSize of
          True ->
            solApply "bytes.concat" $
              solBytesSplit len (const $ impossible "uint8ArrayToString") $
                \i -> const $ x <> ".elem" <> pretty i
          False -> solApply "abi.encodePacked" [x]
  return $ solApply "string" [xs]

class DepthOf a where
  depthOf :: a -> App Int

instance (Traversable t, DepthOf a) => DepthOf (t a) where
  depthOf o = (fromMaybe 0 . maximumMay) <$> mapM depthOf o

instance {-# OVERLAPS #-} (DepthOf a, DepthOf b) => DepthOf (a, b) where
  depthOf (x, y) = max <$> depthOf x <*> depthOf y

instance DepthOf DLVar where
  depthOf = readDepth

instance DepthOf DLArg where
  depthOf = \case
    DLA_Var v -> depthOf v
    DLA_Constant {} -> return 0
    DLA_Literal {} -> return 0
    DLA_Interact {} -> return 0

instance DepthOf DLLargeArg where
  depthOf = \case
    DLLA_Array _ as -> depthOf as
    DLLA_Tuple as -> depthOf as
    DLLA_Obj m -> depthOf m
    DLLA_Data _ _ x -> depthOf x
    DLLA_Struct kvs -> depthOf $ map snd kvs
    DLLA_Bytes {} -> return 1
    DLLA_BytesDyn {} -> return 1
    DLLA_StringDyn {} -> return 1

instance DepthOf DLTokenNew where
  depthOf (DLTokenNew {..}) =
    depthOf [dtn_name, dtn_sym, dtn_url, dtn_metadata, dtn_supply]

instance DepthOf DLContractNew where
  depthOf (DLContractNew {}) = return 1

instance DepthOf DLRemote where
  depthOf (DLRemote _ (DLPayAmt net ks) as (DLWithBill _ nr nz) _ _) =
    add1 $
      depthOf $ net : pairList ks <> as <> nr <> nz
    where
      add1 = addN 1
      addN n m = (+) n <$> m
      pairList = concatMap (\(a, b) -> [a, b])

instance DepthOf PrimOp where
  depthOf = \case
    ADD {} -> return 1
    SUB {} -> return 1
    MUL {} -> return 1
    DIV {} -> return 1
    MOD {} -> return 1
    _ -> return 0

instance DepthOf DLExpr where
  depthOf = \case
    DLE_Arg _ a -> depthOf a
    DLE_LArg _ a -> depthOf a
    DLE_Impossible {} -> return 0
    DLE_VerifyMuldiv {} -> return 0
    DLE_PrimOp _ op as -> add1 $ max <$> depthOf as <*> depthOf op
    DLE_ArrayRef _ x y -> add1 $ depthOf [x, y]
    DLE_ArraySet _ x y z -> depthOf [x, y, z]
    DLE_ArrayConcat _ x y -> add1 $ depthOf [x, y]
    DLE_BytesDynCast _ x -> add1 $ depthOf x
    DLE_TupleRef _ x _ -> add1 $ depthOf x
    DLE_TupleSet _ t _ v -> add1 $ depthOf [t, v]
    DLE_ObjectRef _ x _ -> add1 $ depthOf x
    DLE_ObjectSet _ a _ b -> add1 $ depthOf [a, b]
    DLE_Interact _ _ _ _ _ as -> depthOf as
    DLE_Digest _ as -> add1 $ depthOf as
    DLE_Claim _ _ _ a _ -> depthOf a
    DLE_Transfer _ x y z -> max <$> depthOf [x, y] <*> depthOf z
    DLE_TokenInit _ x -> depthOf x
    DLE_TokenAccepted _ x y -> max <$> depthOf x <*> depthOf y
    DLE_CheckPay _ _ y z -> max <$> depthOf y <*> depthOf z
    DLE_Wait _ x -> depthOf x
    DLE_PartSet _ _ x -> depthOf x
    DLE_MapRef _ _ x _ -> add1 $ depthOf x
    DLE_MapSet _ _ x _ y -> max <$> depthOf x <*> depthOf y
    DLE_Remote _ _ av _ dr ->
      add1 $ max <$> depthOf av <*> depthOf dr
    DLE_TokenNew _ tns -> add1 $ depthOf tns
    DLE_TokenBurn _ t a -> add1 $ depthOf [t, a]
    DLE_TokenDestroy _ t -> add1 $ depthOf t
    DLE_TimeOrder {} -> impossible "timeorder"
    DLE_EmitLog _ _ a -> add1 $ depthOf a
    DLE_setApiDetails {} -> return 0
    DLE_GetUntrackedFunds _ mt tb -> max <$> depthOf mt <*> depthOf tb
    DLE_DataTag _ d -> add1 $ depthOf d
    DLE_FromSome _ mo da -> add1 $ depthOf [mo, da]
    DLE_ContractNew _ cns dr -> add1 $ max <$> depthOf cns <*> depthOf dr
    DLE_ContractFromAddress _ a -> add1 $ depthOf a
    DLE_EvmRead _ _ _ _ as -> add1 $ depthOf as
    where
      add1 = addN 1
      addN n m = (+) n <$> m

instance SolFrag DLVar where
  solF v@(DLVar _ _ _ i) = do
    varm <- readCtxtIO ctxt_varm
    case M.lookup v varm of
      Just x -> return $ x
      Nothing -> return $ "_unbound_v" <> pretty i

mkSolType :: (Ord a) => (a -> App ()) -> (SolCtxt -> IORef (M.Map a Doc)) -> a -> App Doc
mkSolType ensure f t = do
  ensure t
  (fromMaybe (impossible "solType") . M.lookup t) <$> readCtxtIO f

solType_ :: DLType -> App Doc
solType_ = mkSolType ensureTypeDefined ctxt_typem

solType :: DLType -> App Doc
solType t = do
  t' <- solType_ t
  case t' == "address" of
    True -> return $ t' <+> "payable"
    False -> return $ t'

solTypeI :: DLType -> App Int
solTypeI t = do
  ensureTypeDefined t
  (fromMaybe (impossible "solTypeI") . M.lookup t) <$> readCtxtIO ctxt_typei

mustBeMem :: DLType -> Bool
mustBeMem = \case
  T_Null -> False
  T_Bool -> False
  T_UInt _ -> False
  T_Bytes sz -> sz > byteChunkSize
  T_BytesDyn -> True
  T_StringDyn -> True
  T_Digest -> False
  T_Address -> False
  T_Contract -> False
  T_Token -> False
  T_Array _ sz -> sz /= 0
  T_Tuple l -> not $ null l
  T_Object m -> not $ M.null m
  T_Data {} -> True
  T_Struct l -> not $ null l

mayMemSol :: Doc -> Doc
mayMemSol x =
  case x' of
    "bool" -> no
    _ -> yes
  where
    x' = show x
    yes = x <> " memory"
    no = x

data ArgMode
  = AM_Call
  | AM_Memory
  | AM_Event

instance SolFrag ArgMode where
  solF = \case
    AM_Call -> return $ " calldata"
    AM_Memory -> return $ " memory"
    AM_Event -> return $ ""

instance SolFrag DLLiteral where
  solF = \case
    DLL_Null -> return $ "false"
    DLL_Bool True -> return $ "true"
    DLL_Bool False -> return $ "false"
    DLL_Int at _ i -> return $ solNum $ checkIntLiteralC at conName' conCons' i
    DLL_TokenZero -> return $ "payable(address(0))"

instance SolFrag DLArg where
  solF = \case
    DLA_Var v -> solF v
    DLA_Constant c -> solF $ conCons' c
    DLA_Literal c -> solF c
    DLA_Interact {} -> impossible "consensus interact"

solPrimApply :: SrcLoc -> PrimOp -> [Doc] -> App Doc
solPrimApply at = \case
  SELF_ADDRESS {} -> impossible "self address"
  ADD _ pv -> safeOp pv "unsafeAdd" "safeAdd"
  SUB _ pv -> safeOp pv "unsafeSub" "safeSub"
  MUL _ pv -> safeOp pv "unsafeMul" "safeMul"
  DIV _ pv -> safeOp pv "unsafeDiv" "safeDiv"
  MOD _ pv -> safeOp pv "unsafeMod" "safeMod"
  PLT _ -> binOp "<"
  PLE _ -> binOp "<="
  PEQ _ -> binOp "=="
  PGE _ -> binOp ">="
  PGT _ -> binOp ">"
  SQRT _ -> app "safeSqrt"
  UCAST _ _ _ _ -> \case
    [x] -> return x
    _ -> impossible "ucast"
  MUL_DIV pv -> \case
    [x, y, den] -> do
      mul <- safeOp pv "unsafeMul" "safeMul" [x, y]
      binOp "/" [mul, den]
    _ -> impossible "solPrimApply: MUL_DIV args"
  LSH -> binOp "<<"
  RSH -> binOp ">>"
  BAND _ -> binOp "&"
  BIOR _ -> binOp "|"
  BXOR _ -> binOp "^"
  DIGEST_XOR -> binOp "^"
  BYTES_XOR -> binOp "^"
  IF_THEN_ELSE -> \case
    -- XXX Copy the simplifications from ALGO.hs
    [c, t, f] -> return $ c <+> "?" <+> t <+> ":" <+> f
    _ -> impossible $ "emitSol: ITE wrong args"
  DIGEST_EQ -> binOp "=="
  -- Only for Bytes(n) with n <= 32, which are a bytesN.
  BYTES_EQ -> binOp "=="
  ADDRESS_EQ -> binOp "=="
  TOKEN_EQ -> binOp "=="
  BYTES_ZPAD {} -> impossible "bytes concat"
  BYTES_CONCAT {} -> expect_throw Nothing at $ Err_SolUnsupported "static bytes concatenation"
  BTOI_LAST8 {} -> impossible "btoiLast8"
  STRINGDYN_CONCAT -> app "string.concat"
  UINT_TO_STRINGDYN _ -> app "uintToStringDyn"
  CTC_ADDR_EQ -> binOp "=="
  GET_CONTRACT -> constr "payable(address(this))"
  GET_ADDRESS -> constr "payable(address(this))"
  GET_COMPANION -> impossible "GET_COMPANION"
  ALGO_BLOCK _ -> impossible "ALGO_BLOCK"
  GET_CHAIN_ID -> constr "block.chainid"
  BYTES_SHA256 -> impossible "BYTES_SHA256 is lowered by solExpr"
  BYTES_KECCAK256 -> impossible "BYTES_KECCAK256 is lowered by solExpr"
  -- Both UInt types are uint256 here. The low n bytes, big-endian, are the
  -- first n bytes of x shifted left by 256 - 8n bits.
  UINT_TO_BYTES _ n pv -> \case
    [x] ->
      return $
        solApply ("bytes" <> pretty n) . pure $
          case (n, pv) of
            (32, _) -> solApply "bytes32" [x]
            (_, PV_Safe) -> solApply "safeUIntToBytes" [x, pretty n]
            _ -> solApply "bytes32" [parens $ x <+> "<<" <+> pretty (256 - 8 * n)]
    _ -> impossible "solPrimApply: UINT_TO_BYTES args"
  BYTES_TO_UINT256 -> impossible "BYTES_TO_UINT256 is lowered by solExpr"
  -- abi.encode(address): left-padded to 32 bytes.
  ADDRESS_TO_BYTES -> \case
    [x] -> return $ solApply "bytes32" [solApply "uint256" [solApply "uint160" [solApply "address" [x]]]]
    _ -> impossible "solPrimApply: ADDRESS_TO_BYTES args"
  BYTESDYN_LENGTH -> \case
    [x] -> return $ x <> ".length"
    _ -> impossible "solPrimApply: BYTESDYN_LENGTH args"
  BYTESDYN_SLICE n pv -> \case
    [b, s] ->
      return $
        solApply ("bytes" <> pretty n) [solApply "bytesDynSlice" [b, s, pretty n, if pv == PV_Safe then "true" else "false"]]
    _ -> impossible "solPrimApply: BYTESDYN_SLICE args"
  VIEW_SECS -> \case
    [] -> return solBlockSecs
    _ -> impossible "solPrimApply: VIEW_SECS args"
  where
    app f args = return $ solApply f args
    constr = const . return
    safeOp pv veriFun safeFun args = do
      return $
        flip solApply args $
          case pv of
            PV_Safe -> safeFun
            _ -> veriFun
    binOp op = \case
      [l, r] -> return $ solBinOp op l r
      _ -> impossible $ "emitSol: bin op args"

-- Sol cannot copy struct array to storage
canAssignToStorage :: DLType -> Bool
canAssignToStorage = \case
  T_Array dt _ -> not $ mustBeMem dt
  T_Tuple dts -> all (canAssignToStorage) dts
  T_Object m -> all (canAssignToStorage . snd) $ M.toList m
  T_Data m -> all (canAssignToStorage . snd) $ M.toList m
  T_Struct m -> all (canAssignToStorage . snd) m
  T_Bytes _ -> True
  T_BytesDyn -> True
  T_StringDyn -> True
  T_Null {} -> True
  T_Bool {} -> True
  T_UInt {} -> True
  T_Digest -> True
  T_Address -> True
  T_Contract -> True
  T_Token -> True

-- Assigns `x = y;` using `x.f = y.f; ...` pattern, if necessary
asnArg' :: Bool -> Doc -> DLType -> Doc -> App Docs
asnArg' usesStorage dv dt av = do
  case usesStorage && not (canAssignToStorage dt) of
    True -> do
      let go (field, ty, access) = do
            let lhs = dv <> access field
            let rhs = av <> access field
            asnArg' usesStorage lhs ty rhs
      let asnMapLike field_x_types = do
            map (\(f, ty) -> (pretty f, ty, ("." <>))) field_x_types
      let fieldAssigns = case dt of
            T_Object m -> asnMapLike $ map (first objPrefix) $ M.toList m
            T_Data m -> asnMapLike $ M.toList m
            T_Struct m -> asnMapLike m
            T_Array t i -> do
              let go' i' = (pretty i', t, brackets)
              map go' [0 .. i - 1]
            T_Bytes i -> do
              let (howMany, lastLen) = solBytesInfo i
              let arrOfLengths = take (fromIntegral $ howMany - 1) (repeat byteChunkSize) <> [lastLen]
              let go' (i', sz) = (pretty i', T_Bytes sz, brackets)
              map go' $ zip [0 :: Int ..] arrOfLengths
            _ -> []
      concatMapM go fieldAssigns
    False ->
      return $ [dv <+> "=" <+> av <> semi]

asnArg :: Bool -> Doc -> DLArg -> App Docs
asnArg usesStorage dv a = do
  let dt = argTypeOf a
  av <- solF a
  asnArg' usesStorage dv dt av

concatZipWithM :: (Monad m) => (a -> b -> m [c]) -> [a] -> [b] -> m [c]
concatZipWithM f as bs = concatMapM (uncurry f) $ zip as bs

solLargeArg' :: Bool -> Doc -> DLLargeArg -> App Docs
solLargeArg' usesStorage dv la =
  case la of
    -- `Array.range(n)`: fill it with a loop rather than n assignments.
    DLLA_Array (T_UInt _) as
      | length as > 8 && and (zipWith isLit [0 ..] as) ->
        return
          [ "for (uint256 _ri = 0; _ri <" <+> pretty (length as) <> "; _ri++) {"
              <+> dv <> "[_ri] = _ri; }"
          ]
      where
        isLit :: Integer -> DLArg -> Bool
        isLit i = \case
          DLA_Literal (DLL_Int _ _ j) -> i == j
          _ -> False
    DLLA_Array _ as -> concatZipWithM go ([0 ..] :: [Int]) as
      where
        go i a = do
          let name = dv <> "[" <> pretty i <> "]"
          asnArg usesStorage name a
    DLLA_Tuple as -> concatZipWithM go ([0 ..] :: [Int]) as
      where
        go i a = do
          let name = dv <> ".elem" <> pretty i
          asnArg usesStorage name a
    DLLA_Obj m ->
      solLargeArg' usesStorage dv $ DLLA_Struct $ map (first objPrefix) $ M.toAscList m
    DLLA_Data _ vn vv -> do
      t <- solType $ largeArgTypeOf la
      asnFields <- asnArg usesStorage (dv <> "._" <> pretty vn) vv
      return $ one ".which" (solVariant t vn) <> asnFields
    DLLA_Struct kvs -> concatMapM go kvs
      where
        go (k, a) = do
          let name = dv <> "." <> pretty k
          asnArg usesStorage name a
    DLLA_Bytes s -> doBytes s
    DLLA_BytesDyn s -> doBytes s
    DLLA_StringDyn s ->
      return $ one "" $ solString $ T.unpack s
  where
    doBytes s = do
      let g3 :: Char -> String -> String
          g3 a b = (printf "%02x" a) <> b
      let g2 x = "hex" <> solString (B.foldr g3 "" x)
      let bcs = fromIntegral byteChunkSize
      case B.length s <= bcs of
        True -> do
          return $ one "" (g2 s)
        False -> do
          let chunks :: Int -> B.ByteString -> [B.ByteString]
              chunks n xs =
                case B.length xs > n of
                  False -> [xs]
                  True -> ys : chunks n zs
                    where
                      (ys, zs) = B.splitAt n xs
          let cs = chunks bcs s
          let go i x = return $ one (".elem" <> pretty i) (g2 x)
          concatZipWithM go ([0 ..] :: [Int]) cs
    one :: Doc -> Doc -> Docs
    one f v = [dv <> f <+> "=" <+> v <> semi]

solLargeArg :: Bool -> DLVar -> DLLargeArg -> App Docs
solLargeArg usesStorage dv la = flip (solLargeArg' usesStorage) la =<< solF dv

-- The digest of values, which must only depend on the values.
--
-- A `Data` is a struct with a field for each variant, and a `Null` is a `bool`.
-- What arrives in a call may have anything in the fields of variants that are
-- not in use, and in a `Null`. If a digest covered that, then equal values
-- could have different digests, and whoever makes the call would choose. So
-- these are first set to what the frontend puts there (`munge` in
-- ETH_like_compiled.ts): the digests that it makes have to be the same.
solDigest :: [(DLType, Doc)] -> App Doc
solDigest tas = solHash <$> mapM (uncurry solCanon) tas

data CanonFun
  = -- | The same value, in the one form that is digested.
    CF_Canon
  | -- | What is in a field that is not in use.
    CF_Unused
  deriving (Eq, Ord)

-- | Whether equal values can differ in what a digest covers.
hasUnused :: DLType -> Bool
hasUnused t = case t of
  T_Data _ -> True
  _ | isUnitBool t -> True
  _ -> any (hasUnused . snd) $ solFields t

-- | Types without information, which Solidity does not have, are a `bool`.
isUnitBool :: DLType -> Bool
isUnitBool = \case
  T_Null -> True
  T_Array _ 0 -> True
  T_Tuple [] -> True
  T_Object m -> M.null m
  T_Struct [] -> True
  _ -> False

-- | The accessors of the parts of a value; one for all elements of an array.
solFields :: DLType -> [(Doc, DLType)]
solFields = \case
  T_Array t _ -> [("[i]", t)]
  T_Tuple ts -> zipWith (\i t -> (".elem" <> pretty i, t)) [0 :: Int ..] ts
  T_Object m -> map (first $ ("." <>) . objPrefix . pretty) $ M.toAscList m
  T_Data m -> map (first $ ("." <>) . objPrefix . pretty) $ M.toAscList m
  T_Struct ts -> map (first $ ("." <>) . pretty) ts
  _ -> []

solCanon :: DLType -> Doc -> App Doc
solCanon t x
  | not (hasUnused t) = return x
  | isUnitBool t = return "false"
  | otherwise = do
    f <- solCanonFun CF_Canon t
    return $ solApply f [x]

-- | What the frontend puts in a field that is not in use, or `Nothing` if it is
-- zero, as all of a new struct is.
solUnused :: DLType -> App (Maybe Doc)
solUnused = \case
  T_Digest -> return $ Just "uint256(keccak256(\"\"))"
  t
    | hasDigest t -> do
      f <- solCanonFun CF_Unused t
      return $ Just $ solApply f []
    | otherwise -> return Nothing
  where
    hasDigest t = t == T_Digest || (not (isUnitBool t) && any (hasDigest . snd) (solFields t))

-- | Defines the function if it is not there yet, and gives its name.
solCanonFun :: CanonFun -> DLType -> App Doc
solCanonFun cf t = do
  tn <- solType t
  i <- solTypeI t
  let name = reachPre <> (case cf of CF_Canon -> "canonical"; CF_Unused -> "unused") <> pretty i
  let key = (cf, t)
  known <- M.member key <$> readCtxtIO ctxt_canon
  unless known $ do
    let set (f, rhs) = solSet ("y" <> f) rhs
    let canon (f, ft) = (,) f <$> solCanon ft ("x" <> f)
    let unused (f, ft) = fmap ((,) f) <$> solUnused ft
    let forEach = case t of
          T_Array _ sz -> \b -> ["for" <+> parens ("uint256 i = 0" <> semi <+> "i <" <+> pretty sz <> semi <+> "i++") <+> solBraces b]
          _ -> id
    body <- case (cf, t) of
      (CF_Canon, T_Data m) -> do
        let go (k, ft) (f, _) = do
              c <- solEq "x.which" (solVariant tn k)
              -- A new struct has `false` there already.
              used <- if isUnitBool ft then return [] else (: []) . set <$> canon (f, ft)
              other <- maybe [] ((: []) . set) <$> unused (f, ft)
              return $ case (used, other) of
                ([], []) -> []
                (_, []) -> [solWhen c used]
                _ -> solIf_ c used other
        vs <- concat <$> zipWithM go (M.toAscList m) (solFields t)
        return $ set (".which", "x.which") : vs
      (CF_Canon, _) -> forEach . map set <$> mapM canon (solFields t)
      (CF_Unused, _) -> forEach . map set . catMaybes <$> mapM unused (solFields t)
    let args = case cf of
          CF_Canon -> [solDecl "x" $ tn <> " memory"]
          CF_Unused -> []
    let ret = "internal pure returns" <+> parens (solDecl "y" $ tn <> " memory")
    modifyCtxtIO ctxt_canon $ M.insert key ["function" <+> solApply name args <+> ret <+> solBraces body]
  return name

mapRefArg :: DLArg -> App Doc
mapRefArg a = do
  let kt = argTypeOf a
  a' <- solF a
  case M.lookup kt baseTypes of
    -- A `Null` is a `bool`, which the caller chooses.
    Just _ -> solCanon kt a'
    Nothing -> solDigest [(kt, a')]

solExpr :: Doc -> DLExpr -> App Doc
solExpr sp = \case
  DLE_Arg _ a -> spa $ solF a
  DLE_LArg {} ->
    impossible "large arg"
  DLE_Impossible at _ (Err_Impossible_Case s) ->
    impossible $ "solExpr: impossible case `" <> s <> "` encountered at: " <> show at
  DLE_Impossible at _ err ->
    expect_thrown at err
  DLE_VerifyMuldiv at _ _ _ err ->
    expect_thrown at err
  DLE_PrimOp _ BYTES_SHA256 xs -> do
    xs' <- mapM solF xs
    spa $ return $ solHashBytes "sha256" $ zip (map argTypeOf xs) xs'
  -- The first n bytes of a bytes32 are the value's n bytes, big-endian.
  DLE_PrimOp _ BYTES_TO_UINT256 [x] -> do
    x' <- solF x
    spa $
      return $ case argTypeOf x of
        T_Bytes 32 -> solApply "uint256" [x']
        T_Bytes n -> parens $ solApply "uint256" [solApply "bytes32" [x']] <+> ">>" <+> pretty (256 - 8 * n)
        _ -> impossible "BYTES_TO_UINT256: not Bytes(n)"
  DLE_PrimOp _ BYTES_KECCAK256 xs -> do
    xs' <- mapM solF xs
    spa $ return $ solHashBytes "keccak256" $ zip (map argTypeOf xs) xs'
  DLE_PrimOp at p args -> do
    args' <- mapM solF args
    spa $ solPrimApply at p args'
  DLE_ArrayRef _ ae ie ->
    spa $ (solArrayRef <$> solF ae <*> solF ie)
  DLE_ArraySet _ ae ie ve -> do
    args' <- mapM solF [ae, ie, ve]
    ti <- solTypeI (argTypeOf ae)
    spa $ return $ solApply (solArraySet ti) args'
  DLE_ArrayConcat {} ->
    impossible "array concat"
  DLE_BytesDynCast _ ae -> do
    ae' <- solF ae
    return $ "bytes.concat" <> parens ae'
  DLE_TupleRef _ ae i -> do
    ae' <- solF ae
    return $ ae' <> ".elem" <> pretty i <> sp
  DLE_TupleSet _ tup_a index val_a -> do
    let tupFields = tupleTypes $ argTypeOf tup_a
    let tupLen = fromIntegral $ length tupFields
    tup_t <- solType $ argTypeOf tup_a
    tup' <- solF tup_a
    val' <- solF val_a
    let newField = "elem" <> pretty index <> ": " <> val'
    let copiedFields =
          map (\n -> "elem" <> n <> ": " <> tup' <> "." <> "elem" <> n) $
            map pretty $ filter (/= index) [0 .. tupLen -1]
    let tupLiteral = braces $ comma_sep $ newField : copiedFields
    return $ tup_t <> parens tupLiteral
  DLE_ObjectRef _ oe f -> do
    oe' <- solF oe
    let p = case argTypeOf oe of
          T_Struct {} -> id
          T_Object {} -> objPrefix
          _ -> impossible "objectref"
    return $ oe' <> "." <> p (pretty f) <> sp
  DLE_ObjectSet _ obj_a fieldName val_a -> do
    let objFields = M.fromList $ argObjstrTypes obj_a
    obj_t <- solType $ argTypeOf obj_a
    obj' <- solF obj_a
    val' <- solF val_a
    let newField = objPrefix $ pretty fieldName <> ": " <> val'
    let copiedFields =
          map (\fn -> objPrefix $ fn <> ": " <> obj' <> "." <> (objPrefix fn)) $
            map (pretty . fst) $ M.toList $ M.delete fieldName objFields
    let objLiteral = braces $ comma_sep $ newField : copiedFields
    return $ obj_t <> parens objLiteral
  DLE_Interact {} -> impossible "consensus interact"
  DLE_Digest _ args -> do
    args' <- mapM solF args
    h <- solDigest $ zip (map argTypeOf args) args'
    return $ h <> sp
  DLE_Claim at fs ct a mmsg -> spa check
    where
      check = case ct of
        CT_Assert -> impossible "assert"
        CT_Enforce -> require
        CT_Assume -> require
        CT_Require -> require
        CT_Possible -> impossible "possible"
        CT_Unknowable {} -> impossible "unknowable"
      require = solRequire (solRequireMsg' at fs (bunpack <$> mmsg) $ show (at, fs, mmsg)) =<< solF a
  DLE_Transfer at who amt mtok ->
    spa $ solTransfer at who amt mtok
  DLE_TokenInit {} -> return emptyDoc
  DLE_TokenAccepted _ _ _ -> do
    return "(true)"
  DLE_CheckPay at fs amt mtok -> do
    let require :: String -> Doc -> App Doc
        require msg e = spa $ solRequire (solRequireMsgAt at fs msg) e
    amt' <- solF amt
    case mtok of
      Nothing -> do
        cmp <- solEq "msg.value" amt'
        require "verify network token pay amount" cmp
      Just tok -> do
        tok' <- solF tok
        require "verify non-network token pay amount"
          =<< solTokenCall "checkPayAmt" ["msg.sender", tok', amt']
  DLE_Wait {} -> return emptyDoc
  DLE_PartSet _ _ a -> spa $ solF a
  DLE_MapRef _ mpv fa _ -> do
    fa' <- mapRefArg fa
    return $ solApply (solMapRefInt mpv) [fa'] <> sp
  DLE_MapSet _ mpv fa _ (Just na) -> do
    fa' <- mapRefArg fa
    vsep <$> solLargeArg' True (solArrayRef (solMapVar mpv) fa') nla
    where
      nla = mdaToMaybeLA na_t (Just na)
      na_t = argTypeOf na
  DLE_MapSet _ mpv fa _ Nothing -> do
    fa' <- mapRefArg fa
    return $ "delete" <+> solArrayRef (solMapVar mpv) fa' <> sp
  DLE_Remote {} -> impossible "remote"
  DLE_TokenNew _ (DLTokenNew {..}) -> do
    let go a = do
          a' <- solF a
          uint8ArrayToString (bytesTypeLen $ argTypeOf a) a'
    n' <- go dtn_name
    s' <- go dtn_sym
    u' <- go dtn_url
    m' <- go dtn_metadata
    p' <- solF dtn_supply
    d' <- maybe (solF $ DLL_Int sb UI_Word 18) solF dtn_decimals
    return $ solApply "payable" [solApply "address" ["new" <+> solApply "ReachToken" [n', s', u', m', p', d']]]
  DLE_TokenBurn _ ta aa -> do
    ta' <- solF ta
    aa' <- solF aa
    spa $ solTokenCall "safeReachTokenBurn" [ta', aa']
  DLE_TokenDestroy _ ta -> do
    ta' <- solF ta
    spa $ solTokenCall "safeReachTokenDestroy" [ta']
  DLE_TimeOrder {} -> impossible "timeorder"
  DLE_EmitLog {} -> impossible "emitLog"
  DLE_setApiDetails {} -> impossible "setApiDetails"
  DLE_DataTag _ d -> do
    d' <- solF d
    return $ solApply "uint256" [d' <> ".which"]
  DLE_FromSome _ mo da -> do
    mo' <- solF mo
    da' <- solF da
    t <- solType $ argTypeOf mo
    let vn = "Some"
    c <- solEq (mo' <> ".which") (solVariant t vn)
    return $ parens $ c <+> "?" <+> (mo' <> "._" <> pretty vn) <+> ":" <+> da'
  DLE_GetUntrackedFunds {} -> impossible "getUntrackedFunds"
  DLE_ContractNew {} -> impossible "contractNew"
  DLE_ContractFromAddress _at _addr -> impossible "ContractFromAddress"
  DLE_EvmRead {} -> impossible "evmRead"
  where
    spa m = (<> sp) <$> m

solTransfer :: SrcLoc -> DLArg -> DLArg -> Maybe DLArg -> App Doc
solTransfer at who amt mtok = do
  who' <- solF who
  amt' <- solF amt
  case mtok of
    Nothing -> do
      -- It forwards all the gas, so it is safe only because the lock is held.
      solSilentCall
      let why = "transfer failed"
      msg <- solRequireMsg' at [] (Just why) $ show (at, why)
      return $ solApply "safeTransfer" [who', amt', msg]
    Just tok -> do
      tok' <- solF tok
      solTokenCall "safeTokenTransfer" [tok', who', amt']

solAsnType :: [DLVar] -> App Doc
solAsnType = solType . vsToType

arraySize :: DLArg -> Integer
arraySize a =
  case argTypeOf a of
    T_Bytes sz -> sz
    T_Array _ sz -> sz
    _ -> impossible "arraySize"

solSwitch :: SolStmts k => SrcLoc -> DLVar -> SwitchCases k -> App [Doc]
solSwitch _at ov (SwitchCases csm) = do
  ovp <- solF ov
  t <- solType $ argTypeOf (DLA_Var ov)
  let cm1 (vn, SwitchCase {..}) = do
        c <- solEq (ovp <> ".which") (solVariant t vn)
        set' <-
          case sc_vl of
            DLVarLet (Just _) ov' -> do
              addMemVar ov'
              return $ [solSet (solMemVar ov') (ovp <> "._" <> pretty vn)]
            _ -> return $ []
        body' <- solS sc_k
        let set_and_body' = set' <> body'
        return (c, set_and_body')
  solIfs_ <$> (mapM cm1 $ M.toAscList csm)

withArgLoc :: DLType -> App Doc
withArgLoc t =
  solF $
    case mustBeMem t of
      True -> AM_Memory
      False -> AM_Event

solType_withArgLoc :: DLType -> App Doc
solType_withArgLoc t =
  (<>) <$> solType t <*> withArgLoc t

doConcat :: DLVar -> DLArg -> DLArg -> App Docs
doConcat dv x y = do
  addMemVar dv
  dv' <- solF dv
  let copy src (off :: Integer) = do
        let sz = arraySize src
        src' <- solF src
        add <- solPrimApply sb (ADD UI_Word PV_Veri) ["i", solNum off]
        let ref = solArrayRef src' "i"
        return $ "for" <+> parens ("uint256 i = 0" <> semi <+> "i <" <+> (pretty sz) <> semi <+> "i++") <> solBraces [solArrayRef dv' add <+> "=" <+> ref <> semi]
  x' <- copy x 0
  y' <- copy y (arraySize x)
  fresh <- freshObject dv
  return $ fresh <> [x', y']

getBalance :: Doc -> App Doc
getBalance tok = solTokenCall "tokenBalanceOf" [tok, "address(this)"]

-- The most that a raw call spends between its gas check and the gas it forwards,
-- at the prices of Amsterdam: cold target 3000 (EIP-8038), its delegated code
-- another 3000 (EIP-7702), value transfer 11300, and 2700 for a few opcodes and
-- a margin. Earlier forks charge less (2600, 2600 and 9000 from Prague). A fork
-- that makes the sum larger than this lets a caller give the callee too little
-- gas again; examples/sha256-rawcall tests it at the prices of several forks.
-- Not counted: the charge for paying an account that does not exist, which has
-- no code to run out of gas.
rawCallOverhead :: Integer
rawCallOverhead = 20000

instance SolStmts DLStmt where
  solS = \case
    DL_Nop _ -> return $ mempty
    DL_Let _ pv (DLE_Remote at fs av rng_ty dr) -> do
      let DLRemote mf (DLPayAmt net ks) as (DLWithBill netBilled nonNetTokRecv nnTokRecvZero) _ _ = dr
      -- `mf = Nothing` is `Contract.rawCall`: as = [calldata, gas].
      let f = fromMaybe "rawCall" mf
      let here m = solRequireMsg' at fs (Just m) m
      -- XXX make this not rely on pv
      av' <- solF av
      as' <- mapM solF as
      let dv =
            case pv of
              DLV_Eff -> impossible "remote result unbound"
              DLV_Let _ x -> x
      dom'mem <- case mf of
        Just _ -> mapM (solType_withArgLoc . argTypeOf) as
        Nothing -> return []
      rng_ty'_ <- solType_ rng_ty
      e_data_e <- case mf of
        Just _ -> do
          rng_ty'mem <- solType_withArgLoc rng_ty
          f' <- addInterface (pretty f) dom'mem rng_ty'mem
          return $ solApply "abi.encodeWithSelector" (f' : as')
        Nothing -> case as' of
          [cd, _] -> return cd
          _ -> impossible "rawCall args"
      v_succ <- allocRawVar
      v_return <- allocRawVar
      v_before <- allocMemVar at $ T_UInt UI_Word
      -- Note: Not checking that the address is really a contract and not doing
      -- exactly what OpenZeppelin does
      netTokPaid <- solF net
      ks' <- mapM (\(amt, ty) -> (,) <$> solF amt <*> solF ty) ks
      nonNetTokApprovals <-
        concatMapM
          (\(amt, ty) -> do
             approve <- solTokenCall "tokenApprove" [ty, av', amt]
             solRequireS (here "Approving remote ctc to transfer tokens") approve)
          ks'
      checkNonNetTokAllowances <-
        concatMapM
          (\(_, ty) -> do
             -- Ensure that the remote ctc transfered the approved funds
             allowance <- solTokenCall "tokenAllowance" [ty, "address(this)", av']
             eq <- solEq allowance "0"
             solRequireS (here "Ensure remote ctc transferred approved funds") eq)
          ks'
      -- This is for when we don't know how much non-net tokens we will receive. i.e. `withBill`
      -- The amount of non-network tokens received will be stored in this tuple: nnTokRecvVar
      (getDynamicNonNetTokBals, setDynamicNonNetTokBals) <-
        unzip
          <$> mapM
            (\(tok, i :: Int) -> do
               tv_before <- allocMemVar at $ T_UInt UI_Word
               tokArg <- solF tok
               -- Get balances of non-network tokens before call
               bal <- getBalance tokArg
               let s1 = solSet tv_before bal
               -- Get balances of non-network tokens after call
               tokRecv <- solPrimApply at (SUB UI_Word PV_Safe) [bal, tv_before]
               let s2 = solSet ((solMemVar dv <> ".elem1") <> ".elem" <> pretty i) tokRecv
               return (s1, s2))
            (zip nonNetTokRecv [0 ..])
      let nonNetToksPayAmt = foldr' (\(a, t) acc -> M.insert t a acc) M.empty ks
      -- Ensure that the non-net tokens we are NOT expecting to receive
      -- do not have a change in balance
      (getUnexpectedNonNetTokBals, checkUnexpectedNonNetTokBals) <-
        unzip
          <$> mapM
            (\tok -> do
               tv_before <- allocMemVar at $ T_UInt UI_Word
               tokArg <- solF tok
               paid <- maybe (return "0") solF $ M.lookup tok nonNetToksPayAmt
               bal <- getBalance tokArg
               sub <- solPrimApply at (SUB UI_Word PV_Veri) [bal, paid]
               let s1 = solSet tv_before sub
               tv_after <- allocMemVar at $ T_UInt UI_Word
               tokRecv <- solPrimApply at (SUB UI_Word PV_Veri) [bal, tv_before]
               let s2 = [solSet tv_after tokRecv]
               s3 <- solRequireS (here "remote did not transfer unexpected non-network tokens") =<< solEq tv_after "0"
               return (s1, s2 <> s3))
            nnTokRecvZero
      let mgas' = case (mf, as') of
            (Nothing, [_, g]) -> Just g
            _ -> Nothing
      let call' = ".call{value:" <+> netTokPaid <> maybe "" (\g -> ", gas:" <+> g) mgas' <> "}"
      let meBalance = "address(this).balance"
      -- Any other call is followed by a check that no ETH came back.
      let mayBringETH = netBilled || isNothing mf
      when mayBringETH $ modifyCtxtIO ctxt_receive $ max R_FromRemote
      solCalls C_Remote
      addMemVar dv
      fresh <- freshObject dv
      sub' <- solPrimApply at (SUB UI_Word PV_Veri) [meBalance, v_before]
      let sub'l = [solSet (solMemVar dv <> ".elem0") sub']
      -- Non-network tokens received from remote call
      let billOffset :: Int -> Doc
          billOffset i = viaShow $ if null nonNetTokRecv then i else i + 1
      let res' = solMemVar dv <> ".elem" <> billOffset 1
      let pv' =
            case (mf, rng_ty) of
              (Nothing, _) ->
                [ solSet (res' <> ".elem0") v_succ
                , solSet (res' <> ".elem1") v_return
                ]
              (_, T_Null) -> []
              _ -> [solSet res' $ solApply "abi.decode" [v_return, parens rng_ty'_]]
      e_data <- allocRawVar
      -- A raw call the contract cannot pay fails and pays nothing (see the
      -- evaluator), so what it paid is its amount only if the balance covered it.
      let paidBefore = case mf of
            Nothing -> parens $ netTokPaid <+> "<=" <+> meBalance <+> "?" <+> netTokPaid <+> ":" <+> "0"
            Just _ -> netTokPaid
      e_before <- solPrimApply at (SUB UI_Word PV_Veri) [meBalance, paidBefore]
      err_msg <- solRequireMsgAt at fs $ "remote " <> f <> " failed"
      -- A raw call forwards exactly `gas`, or reverts so that nothing it did is
      -- kept. EIP-150 forwards at most 63/64 of the gas left, so before the CALL
      -- at least gas + gas/63 + 1 must remain beyond the CALL's own charge,
      -- which is `rawCallOverhead`. The check comes after calldata is in
      -- memory, whose expansion grows with its length. Afterwards, a failure
      -- with at most gas/63 left may have been the 63/64 cap, so it reverts too.
      (rawPre, rawPost) <- case mgas' of
        Nothing -> return ([], [solApply "checkFunReturn" [v_succ, v_return, err_msg] <> semi])
        Just g -> do
          let g63 = parens $ g <+> "/ 63"
          -- Calldata chosen at run time could call `approve` on a token this
          -- contract holds, which the balance checks after the call cannot see,
          -- so a raw call may not target any token the program tracks.
          notTok <-
            concatMapM
              (\tok -> do
                 tok' <- solF tok
                 solRequireS (solRequireMsgAt at fs "rawCall: target is a token this contract holds") $
                   av' <+> "!=" <+> tok')
              nnTokRecvZero
          pre_ <-
            solRequireS (solRequireMsgAt at fs "rawCall: insufficient gas to forward") $
              "gasleft() >=" <+> g <+> "+" <+> g63 <+> "+ 1 +" <+> pretty rawCallOverhead
          post <-
            solRequireS (solRequireMsgAt at fs "rawCall: gas cap reached") $
              v_succ <+> "|| gasleft() >" <+> g63
          return (notTok <> pre_, post)
      -- XXX we could assert that the balances of all our tokens is the same as
      -- it was before
      return $
        [ solBraces $
            nonNetTokApprovals
              <> getDynamicNonNetTokBals
              <> getUnexpectedNonNetTokBals
              <> [ solSet v_before e_before
                 , solSet "locked" $ if mayBringETH then lockPayable else lockRemote
                 , solSet ("bytes memory" <+> e_data) e_data_e
                 ]
              <> rawPre
              <> [ "(bool " <> v_succ <> ", bytes memory " <> v_return <> ")" <+> "=" <+> av' <> solApply call' [e_data] <> semi
                 ]
              <> rawPost
              <> [ solSet "locked" lockHeld
                 ]
              <> concat checkUnexpectedNonNetTokBals
              -- The result's object, before any of its fields is written.
              <> fresh
              <> setDynamicNonNetTokBals
              <> checkNonNetTokAllowances
              <> sub'l
              <> pv'
        ]
    DL_Let _ pv (DLE_EmitLog _ lk lvs) -> do
      lvs' <- mapM solF lvs
      let lv_tys = map varType lvs
      lv_tys' <- mapM solType lv_tys
      -- Get event label or use variable name from internal log
      let oe = case (lk, lvs) of
            (L_Event ml l, _) -> pretty $ maybe l (\l' -> bunpack l' <> "_" <> l) ml
            (_, [h]) -> solOutput_evt h
            (_, _) -> impossible "Expecting one value to emit"
      let go sv ls = solApply oe (map (\(l, v) -> l <+> sv v) $ ls) <> semi
      let eventVars = do
            -- Name doesn't matter in event definition just needs to be unique
            let fvs = map (\(i, DLVar at ml t _) -> DLVar at ml t i) $ zip [0 ..] lvs
            zip lv_tys' fvs
      let ed = ["event" <+> go solRawVar eventVars]
      modifyCtxtIO ctxt_outputs $ M.insert (show oe) ed
      let emitVars = map (mempty,) lvs'
      let emitl = "emit" <+> go id emitVars
      asn <- case (lk, lvs') of
        (L_Api p, [v]) -> do
          return $ [solSet (memVarF $ bunpack $ nameReturn p) v]
        (_, _) -> return []
      case pv of
        DLV_Eff -> do
          return $ [emitl] <> asn
        DLV_Let _ dv -> do
          addMemVar dv
          v' <- case lvs of
            [h] -> solF h
            _ -> impossible "solCom: emitLog expected one value"
          return $ [solSet (solMemVar dv) v', emitl] <> asn
    DL_Let _ (DLV_Let _ dv) (DLE_LArg _ la) -> do
      addMemVar dv
      (<>) <$> freshObject dv <*> solLargeArg False dv la
    DL_Let _ (DLV_Let _ dv) (DLE_PrimOp _ GET_COMPANION []) -> do
      addMemVar dv
      (<>) <$> freshObject dv <*> solLargeArg False dv (mdaToMaybeLA T_Contract Nothing)
    DL_Let _ (DLV_Let _ dv) (DLE_PrimOp _ (ALGO_BLOCK bf) _) -> do
      addMemVar dv
      (<>) <$> freshObject dv <*> solLargeArg False dv (mdaToMaybeLA (abfType bf) Nothing)
    DL_Let _ (DLV_Eff) (DLE_GetUntrackedFunds {}) ->
      return $ mempty
    DL_Let _ (DLV_Let _ dv) (DLE_GetUntrackedFunds at mtok tb) -> do
      addMemVar dv
      actBalV <- allocRawVar
      tb' <- solF tb
      bal <- case mtok of
        Nothing -> do
          modifyCtxtIO ctxt_receive $ max R_Untracked
          return "address(this).balance"
        Just tok -> getBalance =<< solF tok
      sub <- solPrimApply at (SUB UI_Word PV_Veri) [actBalV, tb']
      zero <- solF $ DLA_Literal $ DLL_Int at UI_Word 0
      cnd <- solPrimApply at (PLT UI_Word) [actBalV, tb']
      ite <- solPrimApply at IF_THEN_ELSE [cnd, zero, sub]
      return $
        [ solBraces $
            [ solSet ("uint256" <+> actBalV) bal
            , solSet (solMemVar dv) ite
            ]
        ]
    DL_Let _ (DLV_Let _ dv) (DLE_ContractFromAddress _at addr) -> do
      addr' <- solF addr
      let isContract = parens $ addr' <> ".code.length > 0"
      addMemVar dv
      dv' <- solF dv
      trueCase <- solLargeArg' False dv' $ mdaToMaybeLA T_Contract $ Just addr
      falseCase <- solLargeArg' False dv' $ mdaToMaybeLA T_Contract Nothing
      fresh <- freshObject dv
      return $ fresh <> solIf_ isContract trueCase falseCase
    DL_Let _ (DLV_Eff) (DLE_ContractFromAddress _at _addr) -> do
      return $ []
    DL_Let _ DLV_Eff (DLE_EvmRead {}) -> impossible "evmRead result unbound"
    DL_Let _ (DLV_Let _ dv) (DLE_EvmRead at fs er ty as) -> do
      -- The code at the address may call this contract's views.
      solSilentCall
      as' <- mapM solF as
      target <- solEvmTarget er ty
      errFailed <- solRequireMsgAt at fs "evmRead: the call failed"
      errSize <- solRequireMsgAt at fs "evmRead: the answer has the wrong size"
      addMemVar dv
      dv' <- solF dv
      v_some <- allocRawVar
      v_out <- allocRawVar
      let (val, isMaybe) = evmReadValue ty
      val' <- solType val
      let decoded = solApply "abi.decode" [v_out, parens val']
      set <- case isMaybe of
        False -> return [solSet dv' decoded]
        True -> do
          ty' <- solType ty
          fresh <- freshObject dv
          return $
            fresh
              <> [ solSet (dv' <> ".which") $ v_some <+> "?" <+> solVariant ty' "Some" <+> ":" <+> solVariant ty' "None"
                 , solWhen v_some [solSet (dv' <> "._Some") decoded]
                 ]
      let read_ = solApply "_reachEvmRead" [target, solPackBytes $ zip (map argTypeOf as) as', pretty $ evmReadSize val, solBool isMaybe, errFailed, errSize]
      return [solBraces $ [parens ("bool" <+> v_some <> ", bytes memory" <+> v_out) <+> "=" <+> read_ <> semi] <> set]
    DL_Let _ (DLV_Eff) (DLE_ContractNew {}) ->
      return $ []
    DL_Let _ (DLV_Let _ dv) (DLE_ContractNew at cns dr) -> do
      let DLRemote _ _ as _ _ _ = dr
      let DLContractNew {..} = cns M.! conName'
      solSilentCall
      let (bc :: String) = either impossible id $ aesonParse dcn_code
      addMemVar dv
      bc' <- allocRawVar
      as'bs <- allocRawVar
      bc'' <- allocRawVar
      ctc' <- allocRawVar
      let pay' = "0"
      let p' = solApply "add" [bc'', "0x20"]
      let len' = solApply "mload" [bc'']
      let asm = [ctc' <+> ":=" <+> solApply "create" [pay', p', len']]
      --- XXX support payment and bills
      as' <- mapM solF as
      chk' <- solRequireS (let m = "new contract not zero" in solRequireMsg' at [] (Just m) m) $ ctc' <+> "!= address(0)"
      return $
        [ solBraces $
            [ solSet ("bytes memory" <+> bc') (pretty $ "hex\"" <> bc <> "\"")
            , solSet ("bytes memory" <+> as'bs) (solApply "abi.encode" as')
            , solSet ("bytes memory" <+> bc'') (solApply "bytes.concat" [bc', as'bs])
            , "address payable" <+> ctc' <> semi
            , "assembly" <+> solBraces asm
            , solSet (solMemVar dv) ctc'
            ]
              <> chk'
        ]
    DL_Let _ (DLV_Let _ dv) (DLE_PrimOp _ (BYTES_ZPAD _) [x]) -> do
      addMemVar dv
      dv' <- solF dv
      x' <- solF x
      let sz = arraySize $ DLA_Var dv
      let xHowMany = fst $ solBytesInfo $ arraySize x
      let xIsStruct = xHowMany > 1
      let goSmall _ = dv' <+> "=" <> x' <> semi
      let goBig i _ = case i of
            _
              -- When x is Bytes(<= 32), assign all of x to the first element of dv
              | i == 0 && 1 == xHowMany -> dv' <> ".elem0" <+> "=" <+> x' <> semi
              -- When x is Bytes(> 32), copy its chunks elem0 .. elem(xHowMany - 1)
              | xIsStruct && i < xHowMany -> dv' <> ei <+> "=" <+> x' <> ei <> semi
              -- Nothing left to take from x, no more assignments, rest of bytes will be null
              | otherwise -> ""
            where
              ei = ".elem" <> pretty i
      fresh <- freshObject dv
      return $ fresh <> solBytesSplit sz goSmall goBig
    -- DL_Let _ (DLV_Let _ dv) (DLE_PrimOp _ BYTES_CONCAT [x, y]) -> do
    --   addMemVar dv
    --   dv' <- solF dv
    --   x' <- solF x
    --   y' <- solF y
    --   let help w w' startB = (sz, startB, endB, ref)
    --         where
    --           endB = startB + sz
    --           sz = arraySize w
    --           (howMany, lastLen) = solBytesInfo sz
    --           isStruct = howMany > 1
    --           ref :: String -> Integer -> Integer -> Doc
    --           ref lab s e =
    --             case () of
    --               -- not a struct, whole len
    --               _ | not isStruct && len == lastLen ->
    --                 w'
    --               -- not a struct, part of len
    --               _ | not isStruct ->
    --                 parens ((parens $ w' <+> ">>" <+> pretty s') <+> "&" <+> mask)
    --                 where
    --                   mask = "0x" <> pretty (concat $ replicate (fromInteger len) ("ff"::String))
    --               _ -> impossible $ "bc ref " <> show dbg
    --             where
    --               dbg = (startB, endB, howMany, lastLen, lab, s, e, len, s', e', sC, eC)
    --               s' = s - startB
    --               e' = e - startB
    --               len = e - s
    --               sC = s' `div` byteChunkSize
    --               eC = e' `div` byteChunkSize
    --   let ( xSz, xStartB, xEndB, xRef) = help x x' 0
    --   let (_ySz, yStartB, yEndB, yRef) = help y y' xSz
    --   let combineShift lhs lhsSz rhs = parens $ parens (rhs <+> "<<" <+> pretty lhsSz) <+> "|" <+> lhs
    --   let goSmall _ = dv' <+> "=" <+> combineShift x' (arraySize x) y' <> semi
    --   let goBig i len = dv' <> ".elem" <> pretty i <+> "=" <+> rhs <> semi
    --         where
    --           startB = byteChunkSize * i
    --           endB = startB + len
    --           rhs =
    --             case () of
    --               -- Entirely in x
    --               _ | xStartB <= startB && endB <= xEndB ->
    --                 xRef "ex" startB endB
    --               -- Starts in x, ends in y
    --               _ | startB <= xEndB && endB > xEndB ->
    --                 combineShift (xRef "sx" startB xEndB) (xEndB - startB) (yRef "sy" xEndB endB)
    --               -- Entirely in y
    --               _ | yStartB <= startB && endB <= yEndB ->
    --                 yRef "ey" startB endB
    --               _ -> impossible $ "bytes concat goBig " <> show (xStartB, xEndB, yStartB, yEndB, startB, endB)
    --   let sz = arraySize $ DLA_Var dv
    --   return $ solBytesSplit sz goSmall goBig
    DL_Let _ (DLV_Let _ dv) (DLE_PrimOp _ BYTES_XOR [x, y]) -> do
      addMemVar dv
      dv' <- solF dv
      let bl = bytesTypeLen $ argTypeOf x
      x' <- solF x
      y' <- solF y
      let goSmall _ = dv' <+> "=" <+> x' <+> "^" <+> y' <> semi
      let goBig i _ = dv' <> ei <+> "=" <+> x' <> ei <+> "^" <+> y' <+> ei <> semi
            where
              ei = ".elem" <> pretty i
      fresh <- freshObject dv
      return $ fresh <> solBytesSplit bl goSmall goBig
    DL_Let _ (DLV_Let _ dv) (DLE_PrimOp _ (BTOI_LAST8 True) [x]) -> do
      addMemVar dv
      dv' <- solF dv
      x' <- solF x
      return $ [dv' <+> "=" <+> "uint64" <> parens x' <> semi]
    DL_Let _ (DLV_Let _ dv) (DLE_PrimOp _ (BTOI_LAST8 {}) [x]) -> do
      addMemVar dv
      dv' <- solF dv
      x' <- solF x
      let (howMany, lastLen) = solBytesInfo $ bytesTypeLen $ argTypeOf x
      let go :: Integer -> Integer -> Integer -> Doc
          go elemIdx from to =
            "for(uint i = " <> pretty from <> "; i < " <> pretty to <> "; i++) {" <> hardline
              <> dv' <+> "=" <+> parens (dv' <+> "* 256") <+> "+" <+> "uint8"
              <> parens ("bytes1" <> parens (x'' <> brackets "i"))
              <> semi
              <> hardline
              <> "}"
            where
              x'' = case howMany == 1 of
                True -> x'
                False -> x' <> ".elem" <> pretty elemIdx
      let (res :: Docs) = case (lastLen < 8, howMany == 1) of
            -- The last chunk is >= 8 bytes: take 8 bytes
            (False, _) -> [go lastChunk (lastLen - 8) lastLen]
            -- One byte chunk that's < 8 Bytes: take as many as you can
            (True, True) -> [go lastChunk 0 lastLen]
            -- Multiple byte chunks with last chunk < 8 Bytes: take all from last chunk and rest from previous
            (True, False) -> [go (howMany - 2) (byteChunkSize - lastLen) byteChunkSize, go lastChunk 0 lastLen]
            where
              lastChunk = howMany - 1
      return $ res
    DL_Let _ (DLV_Let _ dv) (DLE_ArrayConcat _ x y) -> do
      doConcat dv x y
    DL_Let _ (DLV_Let pu dv) de ->
      case simple de of
        True -> no_def
        False ->
          case pu of
            DVC_Once -> no_def
            DVC_Many -> def
      where
        simple = \case
          DLE_Arg {} -> True
          DLE_ArrayRef {} -> True
          DLE_TupleRef {} -> True
          DLE_ObjectRef {} -> True
          _ -> False
        no_def = do
          dp <- depthOf de
          case dp > maxDepth of
            True -> def
            False -> do
              de' <- parens <$> solExpr emptyDoc de
              addVar dv de'
              recordDepth dv dp
              return []
        def = do
          addMemVar dv
          de' <- solExpr emptyDoc de
          return $ [solSet (solMemVar dv) de']
    DL_Let _ _ (DLE_setApiDetails {}) -> return []
    DL_Let _ DLV_Eff de -> return <$> solExpr semi de
    DL_Var _ dv -> do
      addMemVar dv
      return []
    DL_Set _ dv da -> return <$> (solSet (solMemVar dv) <$> solF da)
    DL_LocalIf _ _ ca t f -> solIf ca t f
    DL_LocalSwitch at ov csm -> solSwitch at ov csm
    DL_Only {} -> impossible $ "only in CT"
    DL_ArrayMap _ ans_lv xs as i (DLBlock _ _ f r) -> do
      addMemVars $ map vl2v as
      let sz = arraysLength xs
      xs' <- mapM solF xs
      as' <- mapM solF $ map vl2v as
      i' <- addVar' $ vl2v i
      recv_ans <-
        case ans_lv of
          DLV_Let _ ans -> do
            addMemVars [ans]
            ans' <- solF ans
            fresh <- freshObject ans
            return $
              (,) fresh $ \r' ->
                [(solArrayRef ans' i') <+> "=" <+> r' <> semi]
          _ ->
            return $ ([], const [])
      let (ans_fresh, recv_ans') = recv_ans
      f' <- solS f
      r' <- solF r
      return $
        ans_fresh
          <> [ "for" <+> parens ("uint256 " <> i' <> " = 0" <> semi <+> i' <> " <" <+> (pretty sz) <> semi <+> i' <> "++")
                 <> solBraces
                   (zipWith (\a x -> a <+> "=" <+> (solArrayRef x i') <> semi) as' xs'
                      <> f'
                      <> recv_ans' r')
             ]
    DL_ArrayReduce _ ans_lv xs z b as i (DLBlock _ _ f r) -> do
      addMemVars $ [vl2v b] <> (map vl2v as)
      let sz = arraysLength xs
      xs' <- mapM solF xs
      z' <- solF z
      as' <- mapM solF $ map vl2v as
      b' <- solF $ vl2v b
      i' <- addVar' $ vl2v i
      f' <- solS f
      r' <- solF r
      let start =
            [ b' <+> "=" <+> z' <> semi
            , "for" <+> parens ("uint256 " <> i' <> " = 0" <> semi <+> i' <> " <" <+> (pretty sz) <> semi <+> i' <> "++")
                <> solBraces
                  (zipWith (\a x -> a <+> "=" <+> (solArrayRef x i') <> semi) as' xs'
                     <> f'
                     <> [b' <+> "=" <+> r' <> semi])
            ]
      case ans_lv of
        DLV_Eff -> return start
        DLV_Let _ ans -> do
          addMemVars [ans]
          ans' <- solF ans
          return $ start <> [ans' <+> "=" <+> b' <> semi]
    DL_MapReduce {} ->
      impossible $ "cannot inspect maps at runtime"
    DL_LocalDo _ _ t -> solS t

-- | Is a value of this type a pointer to a memory object (a struct or a
-- static array) whose fields are written one at a time?
isMemObject :: DLType -> Bool
isMemObject t =
  mustBeMem t
    && case t of
      T_BytesDyn -> False
      T_StringDyn -> False
      _ -> True

-- | Give a frame variable a new, zeroed memory object, before its fields are
-- written one at a time. The frame does not allocate one (see `solFrame`).
-- It also keeps two assignments of the variable (as in a loop body, where an
-- array or the loop's accumulator may still hold the object from the
-- iteration before) from sharing an object.
freshObject :: DLVar -> App Docs
freshObject dv = do
  let t = varType dv
  case isMemObject t of
    False -> return []
    True -> do
      t' <- solType t
      dv' <- solF dv
      return ["{" <+> t' <+> "memory _fresh;" <+> dv' <+> "= _fresh; }"]

solScat :: (SolStmts a, SolStmts b) => a -> b -> App Docs
solScat m k = (<>) <$> solS m <*> solS k

instance SolStmts DLTail where
  solS = \case
    DT_Return _ -> return []
    DT_Com m k -> (<>) <$> emitAt (srclocOf m) (solS m) <*> solS k

-- | The frame `_f` holds a function's memory variables, one word per field.
-- `_F memory _f;` would have Solidity allocate and zero a new object for
-- every struct and array field, recursively, in code proportional to the
-- whole tree of types. Instead the frame is one zeroed block: a struct or
-- static array field starts as a null pointer and gets its object from
-- `freshObject` where its fields are first written, or is assigned a whole
-- value (every variable is assigned before it is read); a `bytes` or
-- `string` field starts as Solidity's empty value, the pointer 0x60. The
-- block is handed to Solidity through a one-element `_F[]`, whose element
-- is read without allocating.
solFrame :: S.Set DLVar -> App (Docs, Docs)
solFrame sim = do
  let mk_field dv@(DLVar _ _ t _) = (,) (solRawVar dv) <$> emitAt (srclocOf dv) (solType t)
  i <- allocVarIdx
  let dvs = S.elems sim
  fs <- mapM mk_field dvs
  let framei = "_F" <> pretty i
  case solStruct framei fs of
    Nothing -> return $ ([], [])
    Just frame_defp -> do
      let size :: Integer = 32 * fromIntegral (length dvs)
      let isDyn = \case
            T_BytesDyn -> True
            T_StringDyn -> True
            _ -> False
      let dyns =
            [ solApply "mstore" [solApply "add" ["_reachFp", pretty (32 * k)], "0x60"]
            | (k, dv) <- zip [0 :: Integer ..] dvs
            , isDyn $ varType dv
            ]
      let asm =
            [ "let _reachFp := mload(0x40)"
            , solApply "calldatacopy" ["_reachFp", "calldatasize()", pretty size]
            ]
              <> dyns
              <> [ "let _reachFa := add(_reachFp, " <> pretty size <> ")"
                 , "mstore(_reachFa, 1)"
                 , "mstore(add(_reachFa, 32), _reachFp)"
                 , "mstore(0x40, add(_reachFa, 64))"
                 , "_reachFrame := _reachFa"
                 ]
      let frame_declp =
            [ (framei <> "[] memory _reachFrame") <> semi
            , "assembly (\"memory-safe\")" <+> solBraces asm
            , (framei <+> "memory _f = _reachFrame[0]") <> semi
            ]
      return $ (frame_defp, frame_declp)

solSF :: (SolStmts a) => a -> App (Docs, Docs)
solSF x = do
  x' <- solS x
  mvars <- readMemVars
  (frameDefn, frameDecl) <- solFrame mvars
  return (frameDefn, frameDecl <> x')

divup :: Integer -> Integer -> Integer
divup x y = ceiling $ (fromIntegral x :: Double) / (fromIntegral y)

byteChunkSize :: Integer
byteChunkSize = 32

solBytesInfo :: Integer -> (Integer, Integer)
solBytesInfo sz = (howMany, lastLen)
  where
    howMany = divup sz byteChunkSize
    szRem = sz `rem` byteChunkSize
    lastLen =
      case szRem == 0 of
        True -> byteChunkSize
        False -> szRem

-- `goSmall` handles the case where `bytes` is not a struct

-- | `sha256` or `keccak256` of the concatenated bytes of `Bytes(n)`,
-- `BytesDyn` and `Array(Bytes(32), m)` values. A `Bytes(n)` with n > 32 is a struct of chunks, the last
-- of n mod 32 bytes; packing them gives its n bytes.
solHashBytes :: Doc -> [(DLType, Doc)] -> Doc
solHashBytes f = \case
  [(T_BytesDyn, x)] -> solApply f [x]
  xs -> solApply f [solPackBytes xs]

-- | The bytes of the values, one after another.
solPackBytes :: [(DLType, Doc)] -> Doc
solPackBytes = solPack . concatMap pieces
  where
    pieces = \case
      (T_UInt _, x) -> [x]
      (T_Digest, x) -> [x]
      (T_BytesDyn, x) -> [x]
      (T_Bytes 0, _) -> []
      (T_Bytes sz, x) -> solBytesSplit sz (const x) (\i _ -> x <> ".elem" <> pretty i)
      -- encodePacked pads array elements to 32 bytes: a bytes32[m] packs
      -- to exactly its elements.
      (T_Array (T_Bytes 32) _, x) -> [x]
      _ -> impossible "solPackBytes: not bytes"

-- | The bytes of values of Solidity's elementary types.
solPack :: [Doc] -> Doc
solPack = \case
  [] -> solString ""
  ps -> solApply "abi.encodePacked" ps

solBool :: Bool -> Doc
solBool b = if b then "true" else "false"

-- | What an `evmRead` gives: the type of its value, and whether it is in a
-- `Maybe`.
evmReadValue :: DLType -> (DLType, Bool)
evmReadValue = \case
  T_Data m | Just t <- M.lookup "Some" m -> (t, True)
  t -> (t, False)

-- | How many bytes the value has.
evmReadSize :: DLType -> Integer
evmReadSize = \case
  T_UInt _ -> 32
  T_Digest -> 32
  T_Bytes n -> n
  _ -> impossible "evmReadSize"

-- | The `immutable` with the address of an `evmRead`. Its initial value is a
-- call that runs the example, so the constructor reverts if that does not work.
solEvmTarget :: DLEvmRead -> DLType -> App Doc
solEvmTarget er@(DLEvmRead {..}) ty = do
  known <- readCtxtIO ctxt_evmReads
  case M.lookup (er, ty) known of
    Just (name, _) -> return name
    Nothing -> do
      let name = "_reachEvm" <> pretty (M.size known)
      let msg m = solRequireMsgAt der_at [] $ "evmRead: the example " <> m
      target <-
        case der_target of
          ET_Address a -> return $ solApply "address" [solApply "uint160" [pretty a]]
          ET_Code c -> do
            errNew <- solRequireMsgAt der_at [] "evmRead: this chain did not create the contract for the code"
            return $ solApply "_reachEvmNew" [hex $ evmInitcode c, errNew]
      errFailed <- msg "failed on this chain"
      errSize <- msg "gave an answer of the wrong size on this chain"
      errAnswer <- msg "gave another answer on this chain"
      let (val, isMaybe) = evmReadValue ty
      let try_ =
            solApply
              "_reachEvmTry"
              [ target
              , solPack $ concatMap litPieces der_example
              , pretty $ evmReadSize val
              , solBool isMaybe
              , solPack $ concatMap litPieces $ maybe [] pure der_expected
              , errFailed
              , errSize
              , errAnswer
              ]
      modifyCtxtIO ctxt_evmReads $ M.insert (er, ty) (name, "address internal immutable" <+> name <+> "=" <+> try_ <> semi)
      return name
  where
    -- The same pieces as those of a value that is computed
    litPieces = \case
      EL_UInt i -> [solNum i]
      EL_Bytes b -> map word $ chunks b
      EL_Block b ->
        case b of
          EB_Timestamp -> [solBlockSecs]
          EB_ParentNumber -> [solBlockTime <+> "- 1"]
          EB_ParentHash -> ["blockhash(" <> solBlockTime <+> "- 1)"]
    chunks b = case B.splitAt (fromIntegral byteChunkSize) b of
      (x, "") -> [x]
      (x, y) -> x : chunks y
    word x = solApply ("bytes" <> pretty (B.length x)) [hex x]
    hex x = "hex" <> solString (concatMap (printf "%02x") $ B.unpack x)

-- | Code that creates a contract with exactly this code, of 1 to 24,576 bytes:
-- PUSH2 length, DUP1, PUSH1 12, PUSH1 0, CODECOPY, PUSH1 0, RETURN. There is no
-- PUSH0, so it runs on every chain that the contract does.
evmInitcode :: B.ByteString -> B.ByteString
evmInitcode c = BS.pack [0x61, hi, lo, 0x80, 0x60, 12, 0x60, 0, 0x39, 0x60, 0, 0xf3] <> c
  where
    (hi, lo) = (fromIntegral $ B.length c `div` 256, fromIntegral $ B.length c `mod` 256)

-- | The functions that `evmRead` needs, only for programs that use it: anything
-- in `stdlib_reach.sol` is in every contract. An answer is used only if it has
-- the exact size, and never more than that is copied. A failed call reverts: if
-- the program could see it, a caller could make it happen with too little gas.
-- That a call inside the code at the address failed cannot be seen here.
solEvmReads :: M.Map (DLEvmRead, DLType) (Doc, Doc) -> Docs
solEvmReads m
  | M.null m = []
  | otherwise =
    map snd (M.elems m)
      <> solFunctionLike
        (SFLFun False False "_reachEvmRead" $ Just "bool some, bytes memory output")
        ["address target", "bytes memory input", "uint256 size", "bool orNothing", "uint256 errFailed", "uint256 errSize"]
        [ "output = new bytes(size);"
        , "bool ok;"
        , "uint256 got;"
        , "assembly (\"memory-safe\")"
            <+> solBraces
              [ "ok := staticcall(gas(), target, add(input, 32), mload(input), add(output, 32), size)"
              , "got := returndatasize()"
              ]
        , "reachRequire(ok, errFailed);"
        , "some = got == size;"
        , "reachRequire(some || (orNothing && got == 0), errSize);"
        ]
      <> solFunctionLike
        (SFLFun False False "_reachEvmTry" $ Just "address")
        ["address target", "bytes memory input", "uint256 size", "bool orNothing", "bytes memory answer", "uint256 errFailed", "uint256 errSize", "uint256 errAnswer"]
        [ "(bool some, bytes memory output) = _reachEvmRead(target, input, size, orNothing, errFailed, errSize);"
        , "reachRequire(some && (answer.length == 0 || keccak256(output) == keccak256(answer)), errAnswer);"
        , "return target;"
        ]
      <> if null [() | (DLEvmRead {der_target = ET_Code _}, _) <- M.keys m]
        then []
        else
          solFunctionLike
            (SFLFun False True "_reachEvmNew" $ Just "address target")
            ["bytes memory initcode", "uint256 errNew"]
            [ "assembly (\"memory-safe\")" <+> solBraces ["target := create(0, add(initcode, 32), mload(initcode))"]
            , "reachRequire(target != address(0), errNew);"
            ]

solBytesSplit :: Integer -> (Integer -> a) -> (Integer -> Integer -> a) -> [a]
solBytesSplit sz goSmall goBig =
  case lastOne of
    0 -> [goSmall lastLen]
    _ -> map go [0 .. lastOne]
  where
    (howMany, lastLen) = solBytesInfo sz
    lastOne = howMany - 1
    go i = goBig i len
      where
        len = case i == lastOne of
          True -> lastLen
          False -> byteChunkSize

solDefineType :: DLType -> App ()
solDefineType t = case t of
  T_Null -> base
  T_Bool -> base
  T_UInt _ -> base
  T_Bytes 0 -> do
    at <- asks ctxt_at
    expect_thrown at errEmptyBytes
  T_Bytes sz
    | sz <= byteChunkSize -> base
    | otherwise -> do
      -- NOTE: Get rid of this stupidity when
      -- https://github.com/ethereum/solidity/issues/8772
      let atsn = solBytesSplit sz (const $ impossible "atsn") $
            \i n -> ("elem" <> pretty i, "bytes" <> pretty n)
      (name, i) <- addName
      let x = fromMaybe (impossible "bytes") $ solStruct name atsn
      addDef i x
  T_BytesDyn -> base
  T_StringDyn -> base
  T_Digest -> base
  T_Address -> base
  T_Contract -> base
  T_Token -> base
  T_Array _ 0 -> do
    addMap "bool"
  T_Array et sz -> do
    tn <- solType et
    let me = tn <> brackets (pretty sz)
    inmem <- solF AM_Memory
    let memem = me <> inmem
    let tnmem = tn <> (if mustBeMem et then inmem else "")
    let args =
          [ solDecl "arr" memem
          , solDecl "idx" "uint256"
          , solDecl "val" tnmem
          ]
    let ret = Just $ solDecl "arrp" memem
    let assign idx val = (solArrayRef "arrp" idx) <+> "=" <+> val <> semi
    let body =
          [ ("for" <+> parens ("uint256 i = 0" <> semi <+> "i <" <+> (pretty sz) <> semi <+> "i++")
               <> solBraces [assign "i" (solArrayRef "arr" "i")])
          , assign "idx" "val"
          ]
    addMap me
    i <- addId
    -- XXX This is pure, but we can't say that
    addFun i $ solFunction (solArraySet i) args ret body
  T_Tuple ats -> do
    let ats' = (flip zip) ats $ map (("elem" ++) . show) ([0 ..] :: [Int])
    addMap =<< doStruct ats'
  T_Object tm -> do
    addMap =<< (doStruct $ map (first objPrefix) $ M.toAscList tm)
  T_Data tm -> do
    tmn <- mapM solType tm
    --- XXX Try to use bytes and abi.decode; Why not right away? The
    --- length of the bytes would not be predictable, which means the
    --- gas cost would be arbitrary.
    (name, i) <- addName
    let enumn = "_enum_" <> name
    let enump = solEnum enumn $ map (pretty . fst) $ M.toAscList tmn
    let structp = fromMaybe (impossible "T_Data") $ solStruct name $ ("which", enumn) : map (\(k, kt) -> (pretty ("_" <> k), kt)) (M.toAscList tmn)
    addDef i $ enump <> structp
  T_Struct ats -> void $ doStruct ats
  where
    base = impossible "base"
    addMap d = modifyCtxtIO ctxt_typem $ M.insert t d
    addId = do
      i <- (liftIO . incCounter) =<< (ctxt_typeidx <$> ask)
      modifyCtxtIO ctxt_typei $ M.insert t i
      return $ i
    addName = do
      i <- addId
      let name = "T" <> pretty i
      addMap name
      return $ (name, i)
    addDef i d = modifyCtxtIO ctxt_typed $ M.insert i d
    addFun i f = modifyCtxtIO ctxt_typef $ M.insert i f
    doStruct ats = do
      atsn <- mapM (\(k, v) -> (,) (pretty k) <$> solType v) ats
      (name, i) <- addName
      let sp = solStruct name atsn
      case sp of
        -- XXX This really stinks
        Nothing -> do
          addMap "bool"
          return "bool"
        Just x -> do
          addDef i x
          return name

mkEnsureTypeDefined :: (Ord a) => (a -> App ()) -> (SolCtxt -> IORef (M.Map a b)) -> a -> App ()
mkEnsureTypeDefined define f t =
  (M.lookup t <$> readCtxtIO f) >>= \case
    Nothing -> define t
    Just _ -> return ()

ensureTypeDefined :: DLType -> App ()
ensureTypeDefined = mkEnsureTypeDefined solDefineType ctxt_typem

newtype ExportBlockCall = ExportBlockCall ([DLVar], DLExportBlock)

instance SolStmts ExportBlockCall where
  solS (ExportBlockCall (args, (DLinExportBlock _ mfargls (DLBlock _ _ t r)))) = do
    let fargs = map varLetVar $ fromMaybe mempty mfargls
    let go fa a = do
          a' <- solF a
          return $ (fa, a')
    extendVarMap =<< (M.fromList <$> zipWithM go fargs args)
    t' <- solS t
    r' <- solF r
    return $ t' <> ["return" <+> r' <> semi]

baseTypes :: M.Map DLType Doc
baseTypes =
  M.fromList $
    [ (T_Null, "bool")
    , (T_Bool, "bool")
    , (T_UInt UI_Word, "uint256")
    , (T_UInt UI_256, "uint256")
    , (T_BytesDyn, "bytes")
    , (T_StringDyn, "string")
    , (T_Digest, "uint256")
    , (T_Address, "address")
    , (T_Contract, "address")
    , (T_Token, "address")
    ]
      <> map (\sz -> (T_Bytes sz, "bytes" <> pretty sz)) [1 .. byteChunkSize]

errEmptyBytes :: EthError
errEmptyBytes = Err_SolUnsupported "values of the type `Bytes(0)`, which an empty string has too"

-- | Solidity has no `bytes0`. `solDefineType` refuses it wherever it is needed,
-- but it does not know where the type of a function or a map is from.
refuseEmptyBytes :: SrcLoc -> [DLType] -> App ()
refuseEmptyBytes at ts = when (any hasEmpty ts) $ expect_thrown at errEmptyBytes
  where
    hasEmpty = \case
      T_Bytes 0 -> True
      -- This is a `bool`, whatever the type of its elements.
      T_Array _ 0 -> False
      t -> any (hasEmpty . snd) $ solFields t

-- | The type that `solType` gives, as it is written in the signature of a
-- function: with the fields of a struct and not its name.
solAbiType :: DLType -> String
solAbiType t = case M.lookup t baseTypes of
  Just d -> show d
  Nothing -> case t of
    T_Bytes sz -> struct $ solBytesSplit sz (const $ impossible "solAbiType") $ \_ n -> "bytes" <> show n
    T_Array _ 0 -> "bool"
    T_Array et sz -> solAbiType et <> "[" <> show sz <> "]"
    T_Tuple ts -> struct $ map solAbiType ts
    T_Object m -> struct $ map solAbiType $ M.elems m
    T_Data m -> struct $ "uint8" : map solAbiType (M.elems m)
    T_Struct kts -> struct $ map (solAbiType . snd) kts
    _ -> impossible "solAbiType: base type"
  where
    struct = \case
      [] -> "bool"
      xs -> "(" <> intercalate "," xs <> ")"

-- | The functions of `Stdlib`, which the contract inherits, with the types of
-- their arguments
stdlibFuns :: S.Set String
stdlibFuns =
  S.fromList $ mapMaybe fun $ lines $ B.unpack $ snd $ B.breakSubstring "\ncontract Stdlib {" stdlib_sol
  where
    fun l = case words l of
      "function" : _ ->
        let (n, as) = break (== '(') $ drop (length ("function " :: String)) $ dropWhile (== ' ') l
         in Just $ sig n $ mapMaybe (listToMaybe . words) $ splitOn "," $ takeWhile (/= ')') $ drop 1 as
      _ -> Nothing
    sig n ts = n <> "(" <> intercalate "," ts <> ")"

-- | Refuse names that Solidity would not accept for an external function, and
-- two functions with the same selector. `solc` refuses them too, but it does
-- not know where they are in the program.
solCheckFuns :: [String] -> CLProg -> App ()
solCheckFuns events (CLProg {..}) = void $ foldM one known funs
  where
    known =
      M.fromList $
        map (\s -> (selector s, s)) $
          ["_reachCreationTime()", "_reachCurrentTime()", "_reachCurrentState()"]
            <> mapMaybe getter (M.toAscList clp_defs)
    getter = \case
      (v, CLD_Map {..}) ->
        Just $ show (solMapRefExt_ (pclv v)) <> "(" <> maybe "uint256" show (M.lookup cldm_kt baseTypes) <> ")"
      _ -> Nothing
    funs = [(bunpack f, dom, clf_at $ cef_fun d) | (CLSym f dom _, d) <- M.toAscList clp_api, cef_kind d /= CE_Publish 0]
    one seen (f, dom, at) = do
      let s = f <> "(" <> intercalate "," (map solAbiType dom) <> ")"
      let sel = selector s
      let bad = expect_thrown at . Err_SolFunName f
      when (isSolKeyword f) $ bad "it is a word of Solidity"
      when (isSolContractName f || f `elem` events || s `S.member` stdlibFuns) $
        bad "the contract uses it for something else"
      forM_ (M.lookup sel seen) $ \s' ->
        expect_thrown at $ Err_SolSameSelector s' s sel
      return $ M.insert sel s seen
    selector s = take 8 $ show (hash (B.pack s) :: Digest Keccak_256)

-- | What else is declared in the contract, apart from names that start with
-- `_reach`, which a program cannot give. The numbered ones are the structs of
-- `solFrame` and the functions of `solArraySet`. They are all refused, because
-- a name must not depend on how the compiler counts.
isSolContractName :: String -> Bool
isSolContractName f = f `S.member` names || numbered
  where
    names =
      S.fromList [contractId, show memTy, "ReachError", "current_step", "current_time", "current_svbs", "creation_time", "locked"]
    numbered = case span (not . isDigit) f of
      (p, n) -> p `elem` ["_F", "array_set"] && not (null n) && all isDigit n

-- | Words that cannot name a function in Solidity, and four that can, but
-- that mean something else there.
isSolKeyword :: String -> Bool
isSolKeyword f = f `S.member` ws || sized
  where
    sized = case span isAlpha f of
      ("bytes", n) -> n `elem` map show [1 .. 32 :: Int]
      (p, n) | p `elem` ["int", "uint"] -> n `elem` bits
      (p, n) | p `elem` ["fixed", "ufixed"] -> case splitOn "x" n of
        [m, d] -> m `elem` bits && d `elem` map show [0 .. 80 :: Int]
        _ -> False
      _ -> False
    bits = map show [8, 16 .. 256 :: Int]
    ws =
      S.fromList $
        ["fallback", "receive", "super", "this"]
          <> words "abstract address after alias anonymous apply as assembly auto bool break byte bytes calldata case catch constant constructor continue contract copyof days default define delete do else emit enum ether event external false final fixed for function gwei hex hours if immutable implements import in indexed inline int interface internal is let library macro mapping match memory minutes modifier mutable new null of override partial payable pragma private promise public pure reference relocatable return returns sealed seconds sizeof static storage string struct supports switch throw true try type typedef typeof ufixed uint unchecked unicode using var view virtual weeks wei while years"

data SMapY = SMapY Doc DLType DLType

newtype SMapX = SMapX (DLMVar, DLMapInfo)

instance SolStmts SMapX where
  solS (SMapX (mpv, (DLMapInfo {..}))) =
    solS $ SMapY (solMapVar mpv) dlmi_kt dlmi_ty

instance SolStmts SMapY where
  solS (SMapY name mk ty) = do
    let mt = maybeT ty
    let kt = maybe (T_UInt UI_Word) (const mk) $ M.lookup mk baseTypes
    keyTy <- solType_ kt
    valTy <- solType mt
    let args = [solDecl "addr" keyTy]
    let ret = Just $ valTy <> " memory res"
    let ref = (solArrayRef name "addr")
    do_none <- solLargeArg' False "res" $ mdaToMaybeLA ty Nothing
    let do_some = [solSet "res" ref]
    eq <- solEq (ref <> ".which") (solVariant valTy "Some")
    let int_defn =
          solFunctionLike (SFLFun False False (solMapRefInt_ name) ret) args $
            solIf_ eq do_some do_none
    return $
      ["mapping (" <> keyTy <> " => " <> valTy <> ") " <> name <> semi]
        <> int_defn

-- The getter of a map, which anyone can call, so it refuses when a view does.
-- `solViewCheck` needs every step to have been emitted.
newtype MapGetX = MapGetX (CLVar, CLDef)

instance SolStmts MapGetX where
  solS (MapGetX (v, d)) =
    case d of
      CLD_Map {..} -> do
        let name = pclv v
        keyTy <- solType_ $ maybe (T_UInt UI_Word) (const cldm_kt) $ M.lookup cldm_kt baseTypes
        valTy <- solType $ maybeT cldm_ty
        check <- solViewCheck
        return $
          solFunctionLike (SFLFun True False (solMapRefExt_ name) (Just $ valTy <> " memory res")) [solDecl "addr" keyTy] $
            check <> [solSet "res" (solApply (solMapRefInt_ name) ["addr"])]
      _ -> return []

data SolMap t k v = SolMap ((k, v) -> t) (M.Map k v)

instance (SolStmts t) => SolStmts (SolMap t k v) where
  solS (SolMap f m) = solS $ map f $ M.toAscList m

solSM :: (SolStmts t) => ((k, v) -> t) -> M.Map k v -> App Docs
solSM f = solS . SolMap f

newtype DefX = DefX (CLVar, CLDef)

instance SolStmts DefX where
  solS (DefX (name, d)) =
    case d of
      CLD_Mem {} -> return []
      CLD_Map {..} -> solS (SMapY (pclv name) cldm_kt cldm_ty)
      CLD_Evt _ ->
        -- XXX Ignored, because they are part of ctxt_outputs
        return []

createMem :: CLDefs -> App Docs
createMem defs = do
  fs <- forM (M.toAscList $ M.mapMaybe viewCLD_Mem defs) $ \(k, t) -> do
    let n = pclv k
    t' <- solType t
    return (n, t')
  let fs' = ("nil", "bool") : fs
  return $ fromMaybe (impossible "cm") $ solStruct memTy fs'

instance SolStmts CLStmt where
  solS = \case
    CLDL m -> emitAt (srclocOf m) $ solS m
    CLBindSpecial _ lv sp ->
      case lv of
        DLV_Eff -> return []
        DLV_Let _ v -> do
          let rhs =
                case sp of
                  CLS_TxnFrom -> "payable(msg.sender)"
                  CLS_TxnTime -> solBlockTime
                  CLS_TxnSecs -> solBlockSecs
                  CLS_StorageState -> "current_step"
          extendVarMap $ M.singleton v rhs
          return []
    CLEmitPublish at which vars -> do
      let msg_ty = T_Tuple $ map varType vars
      -- XXX This should be in CLike, but how can we force the inclusion of
      -- _who?
      msg_ty' <- solType msg_ty
      let e = solMsg_evt which
      let ed = ["event" <+> solApply e ["address _who", msg_ty' <+> "_a"] <> semi]
      modifyCtxtIO ctxt_outputs $ M.insert (show e) ed
      -- We are relying on knowing that this is always used for effectful funs
      msg <- solRequireMsg' at [] (Just "locked") "locked"
      return $ [solApply "_reachEnter" [msg] <> semi, "emit" <+> solApply e ["msg.sender", "_a"] <> semi]
    CLTimeCheck at given -> do
      let actual' = "current_time"
      given' <- solF given
      zeq <- solEq given' $ solNum (0 :: Int)
      teq <- solEq actual' given'
      solRequireS (checkAt at "time check") $
        solBinOp "||" (parens zeq) (parens teq)
    CLStateBind at isSafe svs_vl prev -> do
      s' <-
        case isSafe of
          True -> return []
          False -> do
            s <- solEq "current_step" (solNum prev)
            solRequireS (checkAt at "state check") s
      let svs = map varLetVar svs_vl
      svs_ty' <- solAsnType svs
      addVars_ solSVSVar svs
      let svs' = [solSet (parens $ solDecl "_svs" (mayMemSol svs_ty')) $ solApply "abi.decode" ["current_svbs", parens svs_ty']]
      return $ s' <> svs'
    CLIntervalCheck at timev secsv (CBetween ifrom ito) -> do
      let checkTime1 op ta = do
            let (v, a) = case ta of
                  Left x -> (timev, x)
                  Right x -> (secsv, x)
            v' <- solF v
            a' <- solF a
            t <- solPrimApply at op [v', a']
            solRequireS (checkAt at "timeout check") t
      let checkTime op = \case
            Nothing -> return []
            Just x -> checkTime1 op x
      ((<>) <$> checkTime (PGE UI_Word) ifrom <*> checkTime (PLT UI_Word) ito)
    CLStateSet _at which svs -> do
      let asnv = "nsvs"
      let vs = svs
      let go (SvsPut v a) = solSet (asnv <> "." <> solRawVar v) <$> solF a
      vs' <- mapM go vs
      vs_ty' <- solAsnType $ map svsp_svs vs
      return $
        [solDecl asnv (mayMemSol vs_ty') <> semi]
          <> vs'
          <> [ solSet "current_step" (solNum which)
             , solSet "current_time" solBlockTime
             , solSet "current_svbs" (solEncode ["nsvs"])
             ]
    CLTokenUntrack _at _tok -> do
      -- We could "selfdestruct" our token holdings but this is not a norm on
      -- ETH, so we won't spend the gas to do so
      return []
    CLMemorySet _at v a -> do
      let v' = memVarF $ bunpack v
      a' <- solF a
      return $ [solSet v' a']

vsToInternalArg :: [DLArg] -> DLType
vsToInternalArg = T_Tuple . map typeOf

makeInternalArg :: Doc -> [DLArg] -> App Docs
makeInternalArg ia args = solLargeArg' False ia $ DLLA_Tuple args

bindInternalArg :: [DLVar] -> Doc -> App ()
bindInternalArg vs ia = extendVarMap $ M.fromList $ zipWith go vs ([0 ..] :: [Int])
  where
    go v i = (v, ia <> ".elem" <> pretty i)

instance SolStmts CLTail where
  solS = \case
    CL_Com m k -> solScat m k
    CL_If _ ca t f -> solIf ca t f
    CL_Switch at ov csm -> solSwitch at ov csm
    CL_Jump _at f args_ _isApi mmret -> do
      let f' = pclv f
      call <- case args_ of
        [arg] -> do
          arg' <- solF arg
          return $ [solApply f' [arg', memVar] <> semi]
        args -> do
          -- Turn the arguments into a single object and call w/ memory
          let args_ty = vsToInternalArg args
          args_ty' <- solType args_ty
          am' <- withArgLoc args_ty
          let defn = [solDecl (am' <+> "_ja") args_ty' <> semi]
          asn <- makeInternalArg "_ja" args
          return $ defn <> asn <> [solApply f' ["_ja", memVar] <> semi]
      case mmret of
        Nothing -> do
          -- internal to internal call
          return $ call
        Just mret -> do
          -- external to internal call, we must allocate
          let alloc = [memVarDecl <> semi]
          let ret =
                case mret of
                  Nothing ->
                    -- No return
                    []
                  Just retv ->
                    ["return" <+> memVarF (bunpack retv) <> semi]
          return $ alloc <> call <> ret
    CL_Halt _ hm ->
      case hm of
        HM_Pure -> return []
        HM_Impure -> return ["_reachLeave();"]
        HM_Forever -> do
          return $
            [ solSet "current_step" "0x0"
            , solSet "current_time" "0x0"
            , "delete current_svbs;"
            , "_reachEnd();"
            --
            -- , solApply "selfdestruct" ["payable(msg.sender)"] <> semi
            --
            -- We don't do this, because selfdestruct-ing is dangerous, because
            -- although the contract is gone, that means the messages sent to it
            -- are like no-ops, so they can take funds from clients that think they
            -- are calling real contracts. Ideally, we'd be able to get back our
            -- funds (e.g. on Conflux where there are storage costs), we would
            -- rather not get those, than have users lose funds to dead contracts.
            ]

data FunX = FunX
  { fx_sfl :: SolFunctionLike
  , fx_args :: [Doc]
  , fx_extra :: Docs
  , fx_tail :: CLTail
  }

newtype IntX = IntX (CLVar, CLIntFun)

newtype ExtX = ExtX (CLSym, CLExtFun)

instance SolStmts FunX where
  solS (FunX {..}) = freshVarMap $ do
    (frameDefn, body) <- solSF fx_tail
    return $ frameDefn <> solFunctionLike fx_sfl fx_args (fx_extra <> body)

instance SolStmts IntX where
  solS (IntX (name, CLIntFun {..})) = emitAt (clf_at cif_fun) $ do
    let CLFun {..} = cif_fun
    let fx_tail = clf_tail
    let name' = pclv name
    let mut = not clf_view
    let fx_sfl = SFLFun False mut name' Nothing
    let fx_extra = mempty
    let vs_ = map varLetVar clf_dom
    argTy <- case vs_ of
      [v] -> do
        addVar v "_a"
        return $ varType v
      vs -> do
        bindInternalArg vs "_a"
        return $ vsToInternalArg $ map DLA_Var vs
    argTyl <- solType_withArgLoc argTy
    let fx_args = [solDecl "_a" argTyl, memVarDecl]
    solS $ FunX {..}

instance SolStmts ExtX where
  solS (ExtX ((CLSym name _ _), CLExtFun {..})) = emitAt (clf_at cef_fun) $ do
    let CLFun {..} = cef_fun
    let fx_tail = clf_tail
    let name' = pclv name
    let mut = not clf_view
    mret <- Just <$> solType_withArgLoc cef_rng
    (am, fx_sfl, fx_extra) <-
      case cef_kind of
        CE_Publish 0 -> do
          let extra =
                [ "current_step = 0x0;"
                , "creation_time = uint256(block.number);"
                ]
          return (AM_Memory, SFLCtor, extra)
        _ -> do
          -- By now every step has been emitted, so its calls are known.
          check <- if clf_view then solViewCheck else return []
          return (AM_Call, SFLFun True mut name' mret, check)
    am' <- solF am
    let howMany = length clf_dom
    when (howMany > apiMaxArgs) $
      expect_throw Nothing clf_at $ Err_SolTooManyArgs "externally visible functions" (bunpack name) howMany
    addVars solRawVar clf_dom
    fx_args <- forM clf_dom $ \vl -> do
      let v = varLetVar vl
      let ty = varType v
      ty' <- solType ty
      let v' = solRawVar v
      let am'' = if mustBeMem ty then am' else ""
      return $ solDecl v' $ ty' <> am''
    solS $ FunX {..}

instance SolStmts CLProg where
  solS p@(CLProg {..}) = do
    forM_ clp_defs $ \case
      CLD_Map {..} -> refuseEmptyBytes cldm_at [cldm_kt, cldm_ty]
      _ -> return ()
    forM_ (M.toAscList clp_api) $ \(CLSym _ dom rng, d) ->
      refuseEmptyBytes (clf_at $ cef_fun d) $ rng : dom
    defs <- solSM DefX clp_defs
    mem <- createMem clp_defs
    funs <- solSM IntX clp_funs
    apis <- solSM ExtX clp_api
    getters <- solSM MapGetX clp_defs
    -- By now every event has been emitted.
    events <- M.keys <$> readCtxtIO ctxt_outputs
    solCheckFuns events p
    return $ defs <> mem <> funs <> apis <> getters

instance (SolStmts a) => SolStmts (IGd a) where
  solS (IGd x _) = solS x

solProg :: (HasCounter a, SolStmts a) => a -> IO (ConnectorObject, [Revert], Doc)
solProg p = do
  ctxt_varm <- newIORef mempty
  ctxt_mvars <- newIORef mempty
  ctxt_depths <- newIORef mempty
  ctxt_typei <- newIORef mempty
  ctxt_typem <- newIORef baseTypes
  ctxt_typef <- newIORef mempty
  ctxt_typed <- newIORef mempty
  ctxt_canon <- newIORef mempty
  ctxt_view_json <- newIORef mempty
  ctxt_receive <- newIORef R_Nothing
  ctxt_calls <- newIORef C_Nothing
  ctxt_evmReads <- newIORef mempty
  ctxt_typeidx <- newCounter 0
  ctxt_requireMsg <- newCounter $ length stdlibReverts
  ctxt_reverts <- newIORef mempty
  ctxt_ints <- newIORef mempty
  ctxt_outputs <- newIORef mempty
  ctxt_which_msg <- newIORef mempty
  let ctxt_varidx = getCounter p
  let ctxt_at = srcloc_builtin
  -- There is no `fallback`, so a call to an unknown function reverts.
  (p', viewCheck, lock) <- flip runReaderT (SolCtxt {..}) $ do
    d <- solS p
    receives <- liftIO $ readIORef ctxt_receive
    r <- solReceive receives
    v <- solViewCheck
    l <- solLock receives <$> liftIO (readIORef ctxt_calls)
    return (d, v, r <> l)
  -- XXX current_time should be part of CLike (AVM uses it too)
  let state_defn :: Docs =
        [ "uint256 current_step;"
        , "uint256 current_time;"
        , "  bytes current_svbs;"
        , "uint256 creation_time;"
        , "   uint8 locked; /* 0, 1: open, 2: held by a step, 3: during a remote call, 4: during one that may send ETH back, 5: ended */"
        , "function _reachCreationTime() external view returns (uint256) { return creation_time; }"
        , "function _reachCurrentTime() external view returns (uint256)" <+> solBraces (viewCheck <> ["return current_time;"])
        , "function _reachCurrentState() external view returns (uint256, bytes memory)" <+> solBraces (viewCheck <> ["return (current_step, current_svbs);"])
        ]
  let getm ctxt_f = (concat . map snd . M.toAscList) <$> (readIORef ctxt_f)
  typedsp <- getm ctxt_typed
  typefsp <- getm ctxt_typef
  canonsp <- getm ctxt_canon
  intsp <- getm ctxt_ints
  outputsp <- getm ctxt_outputs
  evmReads <- readIORef ctxt_evmReads
  let ctcbody = state_defn <> solEvmReads evmReads <> typefsp <> canonsp <> outputsp <> lock <> p'
  let ctcp = ["contract" <+> pretty contractId <+> "is Stdlib" <+> solBraces ctcbody]
  view_json <- readIORef ctxt_view_json
  let cinfo =
        M.fromList $
          [ ("views", aesonObject view_json)
          ]
  let preamble =
        [ "// Automatically generated with Reach" <+> (pretty versionHashStr)
        , "pragma abicoder v2" <> semi
        ]
  let fin = preamble <> solVersion <> solStdLib <> typedsp <> intsp <> ctcp
  reverts <- (stdlibReverts <>) . reverse <$> readIORef ctxt_reverts
  return $ (cinfo, reverts, vsep fin)

-- | What each number of a `ReachError` means. The numbers change with the
-- program, so the table names the Solidity that it belongs to.
writeRevertTable :: FilePath -> FilePath -> [Revert] -> IO ()
writeRevertTable solf fp rvs = do
  cwd <- getCurrentDirectory
  sol <- BS.readFile solf
  errors <- forM rvs $ \(Revert {..}) -> do
    (src, stack) <- sourceJson cwd False rv_at rv_stack
    return $
      object
        [ "number" .= rv_number
        , "message" .= rv_message
        , "source" .= src
        , "callStack" .= stack
        ]
  atomicWriteFile LB.writeFile fp $
    (<> "\n") . encodePretty' (defConfig {confCompare = compare}) $
      object
        [ "schemaVersion" .= ("1.0" :: String)
        , "compiler" .= object ["name" .= compilerName, "version" .= versionStr]
        , "sol" .= object ["file" .= takeFileName solf, "sha256" .= show (hash sol :: Digest SHA256)]
        , "error" .= ("ReachError(uint256)" :: String)
        , "errors" .= errors
        ]

compile_sol :: SrcLoc -> (AS.Value -> T.Text -> IO ()) -> Maybe FilePath -> ConnectorObject -> FilePath -> IO ConnectorInfo
compile_sol at note mabif cinfo solf =
  compile_sol_ SF_Program solf contractId >>= \case
    Left (SE_Failed x) -> impossible x
    Left (SE_TooLarge cs) -> expect_thrown at $ Err_SolTooLarge cs
    Right (CompiledSolRec {..}) -> do
      forM_ csrSettings $ \s -> note s csrCode
      forM_ mabif $ \abif -> atomicWriteFile TIO.writeFile abif csrAbi
      return $
        Aeson.Object $
          mToKM $
            M.union cinfo $
              M.fromList $
                [ ("ABI", Aeson.String csrAbi)
                , ("Bytecode", Aeson.String $ "0x" <> csrCode)
                , ("BytecodeLen", Aeson.Number $ (fromIntegral $ T.length csrCode) / 2)
                , ("version", Aeson.Number $ fromIntegral reachEthBackendVersion)
                ]

-- Connector

ccBin :: BS.ByteString -> String
ccBin = B.unpack

ccJson :: String -> String -> BS.ByteString -> CCApp String
ccJson x y z = do
  CompiledSolRec {..} <- except (compile_sol_extract True x y z)
  return $ t2s $ csrCode

ccSol :: EvmVersion -> String -> FilePath -> CCApp String
ccSol evm cn solf = do
  r@(CompiledSolRec {..}) <- ExceptT (either (Left . showSolcError) Right <$> compile_sol_ (SF_Companion evm) solf cn)
  srcs <- except $ solSources solf r
  forM_ srcs $ \(f, h) -> do
    -- solc read the files itself, so make sure that these are the same.
    b <- ccRead f
    unless (h == "0x" <> show (hash b :: Digest Keccak_256)) $
      throwE $ f <> " changed while it was being compiled"
    liftIO $ recordInput IR_Companion f b
  -- Companion analysis (solc SMTChecker) for verify.json; a no-op unless the
  -- compile consumes a verification report.
  liftIO $ solCheckRegisterSol solf cn evm srcs
  return $ T.unpack csrCode
  where
    showSolcError = \case
      SE_Failed x -> x
      SE_TooLarge cs -> showTooLarge cs

ccPath :: String -> CCApp String
ccPath fp = do
  case splitOn ":" fp of
    [x]
      | takeExtension x == ".bin" -> do
        b <- ccRead x
        let r = ccBin b
        liftIO $ recordInput IR_Companion x b
        liftIO $ solCheckRegisterOpaque x Nothing
        return r
    [x, y, cn]
      | takeExtension x == ".json" -> do
        b <- ccRead x
        r <- ccJson y cn b
        liftIO $ recordInput IR_Companion x b
        liftIO $ solCheckRegisterOpaque x $ Just cn
        return r
    [x, cn]
      | takeExtension x == ".sol" ->
        ccSol defaultEvmVersion cn x
    _ -> throwE $ "Invalid code path: " <> show fp

-- | What `ContractCode` gives for ETH: a path, or Solidity that is to be
-- compiled for the EVM that it names.
data CompanionCode
  = CC_Path String
  | CC_Sol String EvmVersion

instance AS.FromJSON CompanionCode where
  parseJSON = \case
    AS.String t -> return $ CC_Path $ T.unpack t
    v -> flip (AS.withObject "path or object") v $ \o -> do
      let extra = M.keys $ M.withoutKeys (kmToM o) $ S.fromList ["sol", "evmVersion"]
      unless (null extra) $
        fail $ "Unknown field: " <> intercalate ", " (map show extra)
      evm <- o .:? "evmVersion" .!= defaultEvmVersion
      unless (evm `elem` companionEvmVersions) $
        fail $ "`evmVersion` is " <> show evm <> ", but it must be one of: " <> intercalate ", " (map T.unpack companionEvmVersions)
      flip CC_Sol evm <$> o .: "sol"

ccCode :: CompanionCode -> CCApp String
ccCode = \case
  CC_Path fp -> ccPath fp
  CC_Sol fp evm ->
    case splitOn ":" fp of
      [x, cn] | takeExtension x == ".sol" -> ccSol evm cn x
      _ -> throwE $ "`sol` must be of the form \"FILE.sol:CONTRACT\", but it is " <> show fp

data ETHConnectorInfo = ETHConnectorInfo
  { eci_bytecode :: String
  }
  deriving (Show)

instance AS.ToJSON ETHConnectorInfo where
  toJSON (ETHConnectorInfo {..}) = AS.String $ T.pack $ drop0x $ eci_bytecode
    where
      drop0x = \case
        '0' : 'x' : s -> s
        ow -> ow

instance AS.FromJSON ETHConnectorInfo where
  parseJSON = AS.withObject "ETHConnectorInfo" $ \obj -> do
    eci_bytecode <- obj .: "Bytecode"
    return $ ETHConnectorInfo {..}

solReservedNames :: S.Set SLVar
solReservedNames =
  S.fromList $
    [ "address"
    , "after"
    , "alias"
    , "anonymous"
    , "apply"
    , "auto"
    , "callStatic"
    , "case"
    , "constant"
    , "copyof"
    , "default"
    , "define"
    , "delete"
    , "estimateGas"
    , "external"
    , "filters"
    , "final"
    , "functions"
    , "immutable"
    , "implements"
    , "in"
    , "indexed"
    , "inline"
    , "interface"
    , "internal"
    , "let"
    , "macro"
    , "match"
    , "mutable"
    , "null"
    , "of"
    , "override"
    , "partial"
    , "payable"
    , "populateTransaction"
    , "private"
    , "promise"
    , "provider"
    , "public"
    , "pure"
    , "reference"
    , "relocatable"
    , "resolvedAddress"
    , "sealed"
    , "sizeof"
    , "signer"
    , "static"
    , "super"
    , "supports"
    , "switch"
    , "this"
    , "typedef"
    , "typeof"
    , "unchecked"
    , "view"
    , "virtual"
    ]

conName' :: T.Text
conName' = "ETH"

conCons' :: DLConstant -> DLLiteral
conCons' = \case
  DLC_UInt_max -> DLL_Int sb UI_Word $ 2 ^ (256 :: Integer) - 1
  DLC_Token_zero -> DLL_TokenZero

connect_eth :: Connector
connect_eth = Connector {..}
  where
    conName = conName'
    conCons = conCons'
    conReserved = flip S.member solReservedNames
    conGen (ConGenConfig {..}) cl@(IGd (CLProg {..}) _) = do
      (cinfo, reverts, sol) <- solProg cl
      let o@(_, solf) = cgOutput (not dontWriteSol) "sol"
      mayOutput o $ flip LTIO.writeFile (render sol)
      let (abiw, abif) = cgOutput cgAbi "abi.json"
      res <- compile_sol clp_at cgNoteSolc (if abiw then Just abif else Nothing) cinfo solf
      let (errw, errf) = cgOutput cgAbi "errors.json"
      when errw $ writeRevertTable solf errf reverts
      -- In --sol product mode the solc standard-json debug dump is not one of
      -- the advertised artifacts, so drop it.
      when cgAbi $ do
        let solcJson = solf <> ".solc.json"
        e <- doesFileExist solcJson
        when e $ removeFile solcJson
      return res
    conCompileCode v = runExceptT $ do
      (c :: String) <- ccCode =<< aesonParse' v
      return $ toJSON c
    conContractNewOpts :: Maybe AS.Value -> Either String AS.Value
    conContractNewOpts mv = do
      (x :: ()) <- aesonParse $ fromMaybe AS.Null mv
      return $ AS.toJSON x
    conCompileConnectorInfo :: Maybe AS.Value -> Either String AS.Value
    conCompileConnectorInfo v = do
      ETHConnectorInfo {..} <- aesonParse $ fromMaybe (AS.object mempty) v
      return $ AS.toJSON $ ETHConnectorInfo {..}
