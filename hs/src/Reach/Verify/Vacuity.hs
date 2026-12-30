-- | Find proofs that hold only because nothing can happen: from assumptions
-- that contradict each other, anything follows.
--
-- The verifier records what it tells its solver. Once every claim is proved,
-- `findVacuous` replays that, without the claims, in a solver of its own, and
-- asks at the end of each path whether its assumptions can all be true. If they
-- cannot, it looks for the first assumption after which that is so, and reports
-- it if it is a claim that was assumed (such as a `check`). A branch that cannot
-- be reached is normal, so the condition of one is not reported.
--
-- This only observes. Nothing may read its answer back to decide what is proved
-- or emitted, and __finding nothing is not a proof__ that a step can succeed:
-- see @specs/warn-vacuous-proofs.md@ for what it misses.
module Reach.Verify.Vacuity
  ( Recorder
  , Entry (..)
  , Vacuous (..)
  , Vacuity (..)
  , Limits (..)
  , defaultLimits
  , newRecorder
  , record
  , because
  , becauseRan
  , Why
  , whyNow
  , withWhy
  , unrecorded
  , takeRecord
  , findVacuous
  )
where

import qualified Control.Exception as Exn
import Control.Monad
import Data.IORef
import Data.List (partition)
import qualified Data.Set as S
import qualified Data.Text as T
import Reach.AST.Base (SrcLoc)
import SimpleSMT (SExpr (..), showsSExpr)
import System.IO
import System.Process
import System.Timeout (timeout)

-- | A claim that was assumed, and that contradicts what was assumed before it.
data Vacuous = Vacuous
  { vc_at :: SrcLoc
  , vc_label :: Maybe String
  , -- | What kind of claim it is, such as @enforce@
    vc_cause :: String
  , -- | The connector, and who is honest, as in the rest of the report
    vc_mode :: T.Text
  , vc_honest :: Bool
  }
  deriving (Eq, Show)

data Vacuity = Vacuity
  { vac_found :: [Vacuous]
  , -- | How many paths the solver gave up on
    vac_undecided :: Int
  }
  deriving (Eq, Show)

-- | Why something was assumed
data Why
  = W_Claim Vacuous
  | -- | A participant sent, so its local code ran. What the code assumes was
    -- stated before, behind this guard.
    W_Ran
  | -- | A definition, a type's range, a branch: not a mistake if it contradicts
    W_Other

data Entry
  = Open
  | Close
  | Assert Why SExpr
  | -- | A declaration or a definition
    Say SExpr

data Recorder = Recorder
  { rec_entries :: IORef [Entry] -- newest first
  , rec_why :: IORef Why
  , rec_on :: IORef Bool
  }

newRecorder :: IO Recorder
newRecorder = Recorder <$> newIORef [] <*> newIORef W_Other <*> newIORef True

-- | Record a command that the verifier gives its solver.
record :: Recorder -> SExpr -> IO ()
record (Recorder {..}) s = do
  on <- readIORef rec_on
  let add e = when on $ modifyIORef' rec_entries (e :)
  case s of
    List [Atom "push", _] -> add Open
    List [Atom "pop", _] -> add Close
    List [Atom "assert", x] -> readIORef rec_why >>= \w -> add $ Assert w x
    List (Atom c : _) | c `elem` ["reachCheckUsing", "set-option"] || take 4 c == "get-" -> return ()
    _ -> add $ Say s

with :: IORef a -> a -> IO b -> IO b
with r x m = do
  old <- readIORef r
  Exn.bracket_ (writeIORef r x) (writeIORef r old) m

-- | What is assumed here is this claim.
because :: Recorder -> Vacuous -> IO a -> IO a
because r = with (rec_why r) . W_Claim

-- | What is assumed here is that a participant's local code ran.
becauseRan :: Recorder -> IO a -> IO a
becauseRan r = with (rec_why r) W_Ran

-- | Why what is said now is assumed, for saying the same again later.
whyNow :: Recorder -> IO Why
whyNow = readIORef . rec_why

withWhy :: Why -> Recorder -> IO a -> IO a
withWhy w r = with (rec_why r) w

-- | For the question whether a claim holds, which assumes its negation.
unrecorded :: Recorder -> IO a -> IO a
unrecorded r = with (rec_on r) False

-- | What was recorded, oldest first. The recorder is empty after this.
takeRecord :: Recorder -> IO [Entry]
takeRecord (Recorder {..}) = reverse <$> atomicModifyIORef' rec_entries ([],)

data Limits = Limits
  { -- | The solver, and its arguments
    lim_solver :: (FilePath, [String])
  , -- | For each question, in milliseconds
    lim_question :: Int
  , -- | For everything, in microseconds
    lim_total :: Int
  }

defaultLimits :: Limits
defaultLimits = Limits ("z3", ["-smt2", "-in"]) 1000 30000000

data Answer = Sat | Unsat | Unknown

data Session = Session
  { say :: String -> IO ()
  , ask :: IO Answer
  }

-- | An entry with its place in the record
type Placed = (Int, Entry)

data Search = Search
  { -- | The open scopes, innermost first, each with its entries, newest first
    s_scopes :: [[Placed]]
  , -- | What is open and has at most this number can all be true
    s_sat :: Int
  , s_found :: [Vacuous] -- newest first
  , s_undecided :: Int
  }

-- | Nothing if it did not finish, which is not the same as finding nothing.
findVacuous :: Limits -> [Entry] -> IO (Maybe Vacuity)
findVacuous (Limits {..}) es =
  Exn.try (timeout lim_total run) >>= \case
    Right r -> return r
    Left (e :: Exn.SomeException)
      | Just (_ :: Exn.SomeAsyncException) <- Exn.fromException e -> Exn.throwIO e
      | otherwise -> return Nothing
  where
    run = withCreateProcess process $ \mi mo _ _ ->
      case (mi, mo) of
        (Just i, Just o) -> do
          hSetEncoding i utf8
          hSetBuffering i $ BlockBuffering Nothing
          Search {..} <- search (session i o) $ zip [1 ..] es
          return $ Vacuity (once $ reverse s_found) s_undecided
        _ -> fail "no pipes"
    process = (uncurry proc lim_solver) {std_in = CreatePipe, std_out = CreatePipe, std_err = NoStream}
    -- The solver says nothing unless it is asked, or something is wrong.
    session i o =
      Session
        { say = hPutStrLn i
        , ask = do
            hPutStrLn i $ "(check-sat-using (try-for default " <> show lim_question <> "))"
            hFlush i
            hGetLine o >>= \case
              "sat" -> return Sat
              "unsat" -> return Unsat
              "unknown" -> return Unknown
              l -> fail $ "unexpected answer: " <> l
        }
    -- The same place is read for each connector, and for each of who is honest.
    once = \case
      [] -> []
      v : vs -> v : once (filter ((/= key v) . key) vs)
    key v = (vc_at v, vc_label v)

isAssert :: Placed -> Bool
isAssert = \case
  (_, Assert _ _) -> True
  _ -> False

search :: Session -> [Placed] -> IO Search
search s@(Session {..}) = go $ Search [[]] 0 [] 0
  where
    go st = \case
      [] -> return st
      (_, Open) : es -> do
        say "(push 1)"
        go (st {s_scopes = [] : s_scopes st}) es
      (i, Close) : es -> close st i es
      e : es -> do
        tell s e
        go (st {s_scopes = onTop (e :) $ s_scopes st}) es
    onTop f = \case
      x : xs -> f x : xs
      [] -> []
    pop n = when (n > 0) $ say $ "(pop " <> show (n :: Int) <> ")"
    -- The scopes, innermost first, are opened again.
    restore = mapM_ (\es -> say "(push 1)" >> mapM_ (tell s) (reverse es)) . reverse
    close st i es = do
      let scopes = s_scopes st
      let new = any (\e -> isAssert e && fst e > s_sat st)
      let leave st' = pop 1 >> go (st' {s_scopes = drop 1 scopes}) es
      case any new scopes of
        -- It is the start of a path that is known to be possible.
        False -> leave st
        True ->
          ask >>= \case
            Sat -> leave $ st {s_sat = i}
            Unknown -> leave $ st {s_undecided = s_undecided st + 1}
            Unsat -> do
              -- Only the scopes with something new need to be read again. The
              -- outermost one is never closed.
              let n = min (length scopes - 1) $ length scopes - length (takeWhile (not . new) $ reverse scopes)
              let (inner, outer) = splitAt n scopes
              pop n
              let (old, fresh) = span ((<= s_sat st) . fst) $ reverse $ concat inner
              first s old fresh >>= \case
                Nothing -> do
                  restore $ drop 1 inner
                  go (st {s_scopes = drop 1 scopes, s_undecided = s_undecided st + 1}) es
                Just (o, why) -> do
                  -- Whatever is in the same scope after `o` is dead too, so go
                  -- on where that scope ends.
                  let (dead, alive) = break (any ((== o) . fst)) inner
                  let alive' = drop 1 alive
                  (found, gaveUp) <- case why of
                    W_Claim v -> return ([v], 0)
                    W_Other -> return ([], 0)
                    W_Ran -> do
                      pop $ length outer - 1
                      r <- insideLocal s $ takeWhile ((<= o) . fst) $ reverse $ concat $ init scopes
                      restore $ init outer
                      return r
                  restore alive'
                  go
                    st
                      { s_scopes = alive' <> outer
                      , s_sat = max (s_sat st) (o - 1)
                      , s_found = found <> s_found st
                      , s_undecided = s_undecided st + gaveUp
                      }
                    $ skip (length dead) es

-- | Skip to after the end of this many more scopes.
skip :: Int -> [Placed] -> [Placed]
skip 0 es = es
skip n es = case es of
  [] -> []
  (_, Open) : r -> skip (n + 1) r
  (_, Close) : r -> skip (n - 1) r
  _ : r -> skip n r

tell :: Session -> Placed -> IO ()
tell (Session {..}) (_, e) = case e of
  Assert _ x -> put $ List [Atom "assert", x]
  Say x -> put x
  Open -> return ()
  Close -> return ()
  where
    put x = say $ showsSExpr x ""

-- | `old` can be true and `old` with `fresh` cannot: which assumption is the
-- first after which that is so? Nothing if the solver gives up.
first :: Session -> [Placed] -> [Placed] -> IO (Maybe (Int, Why))
first s@(Session {..}) old fresh = scoped $ mapM_ (tell s) old >> half fresh
  where
    scoped m = do
      say "(push 1)"
      r <- m
      say "(pop 1)"
      return r
    half es = case filter isAssert es of
      [] -> return Nothing
      [(i, Assert why _)] -> return $ Just (i, why)
      as -> do
        let (_, end) = splitAt (length as `div` 2 - 1) as
        let (l, r) = span ((<= maybe 0 fst (safeHead end)) . fst) es
        (a, right) <- scoped $ do
          mapM_ (tell s) l
          a <- ask
          (a,) <$> case a of
            Sat -> half r
            _ -> return Nothing
        case a of
          Sat -> return right
          Unsat -> half l
          Unknown -> return Nothing
    safeHead = \case
      x : _ -> Just x
      [] -> Nothing

-- | The first assumption that makes a participant's local code impossible. What
-- the code assumes is behind guards, so read it as if they were known at once.
insideLocal :: Session -> [Placed] -> IO ([Vacuous], Int)
insideLocal s es = do
  let isRan = \case
        (_, Assert W_Ran _) -> True
        _ -> False
  let (ran, others) = partition isRan es
  let names = S.fromList [g | (_, Assert _ (Atom g)) <- ran]
  let open e = case e of
        (_, Say (List (Atom "declare-fun" : Atom g : _)))
          | g `S.member` names -> [e, (0, Assert W_Other $ Atom g)]
        _ -> [e]
  -- They are numbered again, because `first` relies on the order.
  first s [] (zip [1 ..] $ map snd $ concatMap open others) >>= \case
    Just (_, W_Claim v) -> return ([v], 0)
    Just _ -> return ([], 0)
    Nothing -> return ([], 1)
