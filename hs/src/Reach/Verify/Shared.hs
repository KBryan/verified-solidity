module Reach.Verify.Shared
  ( VerifySt (..)
  , VerifyOpts (..)
  , settle
  )
where

import Control.Monad
import Data.IORef
import Reach.Connector
import Reach.Counter
import Reach.OutputUtil
import Reach.Verify.Vacuity (Recorder)
import Reach.VerifyReport

data VerifyOpts = VerifyOpts
  { vo_out :: Outputer
  , vo_mvcs :: Maybe Connectors
  , vo_timeout :: Integer
  , -- Nothing: neither read nor write cached answers
    vo_smt_cache :: Maybe FilePath
  , vo_first_fail_quit :: Bool
  , vo_verifyArithmetic :: Bool
  , vo_report :: Maybe (IORef VerifyReportAccum)
  , -- | Keeps what the solver is told; see "Reach.Verify.Vacuity"
    vo_recorder :: Recorder
  }

data VerifySt = VerifySt
  { vst_vo :: VerifyOpts
  , vst_res_succ :: Counter
  , vst_res_fail :: Counter
  , vst_res_time :: Counter
  , vst_res_reps :: Counter
  }

-- | Count a claim, and list it in the report. Nothing else may count one, so
-- that none can be counted and not listed. The verdict comes from the
-- counters: nothing here reads the list.
settle :: VerifySt -> Obligation -> IO ()
settle (VerifySt {..}) o = do
  void $
    incCounter $ case ob_status o of
      CS_Proved -> vst_res_succ
      CS_Failed -> vst_res_fail
      CS_Undecided -> vst_res_time
  forM_ (vo_report vst_vo) $ \r -> modifyIORef' r $ vraAddObligation 1 o
