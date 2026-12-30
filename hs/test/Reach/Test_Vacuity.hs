module Reach.Test_Vacuity
  ( spec_vacuity
  )
where

import Control.Monad
import Data.Maybe
import Reach.Verify.Vacuity
import SimpleSMT (SExpr (..), readSExpr)
import Test.Hspec

claim :: String -> Vacuous
claim l = Vacuous {vc_at = mempty, vc_label = Just l, vc_cause = "enforce", vc_mode = "", vc_honest = False}

type Script = [Recorder -> IO ()]

cmd :: String -> Recorder -> IO ()
cmd s r = record r $ maybe (Atom s) fst $ readSExpr s

-- | Assume a labelled claim.
that :: String -> String -> Recorder -> IO ()
that l s r = because r (claim l) $ cmd ("(assert " <> s <> ")") r

ran :: String -> Recorder -> IO ()
ran g r = becauseRan r $ cmd ("(assert " <> g <> ")") r

scope :: Script -> Script
scope m = [cmd "(push 1)"] <> m <> [cmd "(pop 1)"]

int, bool :: String -> Recorder -> IO ()
int x = cmd $ "(declare-fun " <> x <> " () Int)"
bool x = cmd $ "(declare-fun " <> x <> " () Bool)"

find :: Limits -> Script -> IO (Maybe ([String], Int))
find l m = do
  r <- newRecorder
  forM_ m ($ r)
  fmap (\(Vacuity {..}) -> (mapMaybe vc_label vac_found, vac_undecided)) <$> (findVacuous l =<< takeRecord r)

-- | A solver that is this shell script
fake :: String -> Limits
fake s = defaultLimits {lim_solver = ("sh", ["-c", s])}

spec_vacuity :: Spec
spec_vacuity = describe "The search for vacuous proofs" $ do
  let finds m ls = find defaultLimits m `shouldReturn` Just (ls, 0)
  let conflict = scope [int "x", that "a" "(> x 5)", that "b" "(< x 3)", that "c" "(< x 2)"]
  it "names the first claim that contradicts what comes before it" $
    conflict `finds` ["b"]
  it "finds nothing if all can be true" $
    scope [int "x", that "a" "(> x 5)", that "b" "(< x 9)"] `finds` []
  it "finds nothing in an empty record" $
    [] `finds` []
  it "does not report a branch, nor what is in it" $
    scope [int "x", that "a" "(> x 5)", cmd "(assert (< x 3))", that "b" "(< x 1)"] `finds` []
  it "reports a claim inside a branch, and goes on with the next one" $
    scope
      ([int "x", that "a" "(> x 5)"]
         <> scope [cmd "(assert (> x 7))", that "b" "(< x 7)"]
         <> scope [cmd "(assert (< x 7))", that "c" "(< x 9)"]
         <> scope [cmd "(assert (< x 7))", that "d" "(> x 6)"])
      `finds` ["b", "d"]
  it "reports a claim once, however many scopes are impossible because of it" $
    scope
      ([int "x", that "a" "(> x 5)", that "b" "(< x 3)"]
         <> scope (scope [that "c" "(= x 4)"] <> [that "d" "(= x 9)"])
         <> scope [that "e" "(= x 4)"]
         <> [that "f" "(= x 1)"])
      `finds` ["b"]
  it "looks at what follows a scope that is impossible" $
    (scope (scope conflict <> [int "y", that "d" "(> y 5)", that "e" "(< y 5)"]) <> scope [int "z", that "f" "false"])
      `finds` ["b", "e", "f"]
  it "finds the claim among many, wherever it is" $
    forM_ [2 .. 17 :: Int] $ \n ->
      scope (int "x" : that "0" "(> x 0)" : [that (show i) (if i == n then "(< x 0)" else "(> x (- " <> show i <> "))") | i <- [1 .. 17]])
        `finds` [show n]
  let local' m rest =
        scope
          ([bool "ran0", bool "ran1", int "x", int "y"]
             <> [that "a" "(=> ran0 (> x 5))", that "b" $ "(=> ran0 (< x " <> m <> "))", that "c" "(=> ran1 (< x 5))"]
             <> scope [ran "ran0", that "d" "(> y 0)"]
             <> scope [ran "ran1", that "e" "(> y 0)"]
             <> rest)
  it "names the claim in a participant's local code that makes the rest of it impossible" $
    local' "3" [] `finds` ["b"]
  it "does not mix up the local code of two participants" $
    local' "9" [] `finds` []
  it "goes on after an impossible participant" $
    local' "3" [that "f" "(> y 7)", that "g" "(< y 7)"] `finds` ["b", "g"]
  it "leaves out the questions about claims, which assume their negation" $ do
    let ask' r = unrecorded r $ forM_ (scope [cmd "(assert (not (> x 0)))"]) ($ r)
    scope [int "x", that "a" "(> x 5)", ask', that "b" "(< x 9)"] `finds` []
  it "never says that it found nothing if it did not finish" $ do
    find ((fake "while read l; do :; done; exit 0") {lim_total = 200000}) conflict `shouldReturn` Nothing
    find (fake "exit 1") conflict `shouldReturn` Nothing
    find (fake "read l; echo unsat; exit 0") conflict `shouldReturn` Nothing
    find (fake "read l; echo '(error \"out of memory\")'; cat > /dev/null") conflict `shouldReturn` Nothing
    find (defaultLimits {lim_solver = ("no-such-solver", [])}) conflict `shouldReturn` Nothing
    find (defaultLimits {lim_total = 0}) conflict `shouldReturn` Nothing
    find ((fake "sleep 20") {lim_total = 200000}) conflict `shouldReturn` Nothing
  it "counts the paths that the solver gives up on" $
    find (fake "while read l; do case $l in '(check'*) echo unknown;; esac; done") (conflict <> conflict) `shouldReturn` Just ([], 2)
