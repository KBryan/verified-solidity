{-# LANGUAGE NoOverloadedStrings #-}

-- | @.verum@: a simple, functional, verified language for blockchain
-- contracts, lowered onto Reach.
--
-- A @.verum@ file is parsed ("Reach.Verum.Parser") and lowered
-- ("Reach.Verum.Lower") to @.rsh@ source text with the same number of lines,
-- which then goes through the ordinary parser, evaluator, verifier and
-- backends. The normative grammar is @hs/grammar/Verum.g4@; the language
-- guide is @docs/src/guide/verum/index.md@.
--
-- Lowering, by construct (each on the line it was written on):
--
-- * @let p = e@ is @const p = e;@; values are never reassigned.
-- * @fn f(a: T) -> R { ...; e }@ is
--   @const f = (a$arg) => { const a = is(a$arg, T); ...; return is(e, R); };@
--   so annotations are checked and refinements are proved.
-- * @type T = A | B(U) | C { f: U }@ is @const T = Data({...});@ plus
--   constructor bindings @const A = T.A(); const B = T.B; const C = T.C;@.
-- * @match e { ... }@ is Reach's exhaustive @.match@ inside an arrow.
-- * @protocol main { ... }@ is
--   @export const main = Reach.App(() => { setOptions({ verifyArithmetic: true }); ...@
--   with @init()@ after the last declaration and @exit()@ at the end.
-- * @at P { ... }@ is @P.only(() => { ... });@; @reveal@ is @declassify@.
-- * @P publishes (a, b) checking { c } paying e within t else h { ... }@ is
--   @P.publish(a, b).check(() => { c }).pay(e).timeout(t, () => h);@ then the
--   block in consensus, then @commit();@ on its closing brace.
-- * @loop (s = e) invariant I while C { ... next e2 }@ is
--   @var s = e; invariant(I); while (C) { commit(); ... s = e2; continue; }@.
--
-- Refused, so that nothing lowers to something that means something else:
-- reassignment, @var@, shadowing, recursion, @commit@/@exit@/@init@,
-- @assume@, @verifyArithmetic@ options, refinements outside value
-- annotations, unary minus, floats, bitwise operators, chained comparisons,
-- and steps inside branches or functions.
module Reach.Verum
  ( VerumError (..)
  , isVerumPath
  , lowerVerum
  , lowerVerumWarn
  )
where

import qualified Data.IntMap.Strict as IM
import Data.List (isSuffixOf)
import Reach.Verum.Lexer (lexVerum)
import Reach.Verum.Lower (lowerModule)
import Reach.Verum.Parser (parseVerum)
import Reach.Verum.Syntax (VerumError (..))

isVerumPath :: FilePath -> Bool
isVerumPath = (".verum" `isSuffixOf`)

-- | Lower a @.verum@ program to @.rsh@ source text with the same line count.
lowerVerum :: FilePath -> String -> Either VerumError String
lowerVerum fp src = fst <$> lowerVerumWarn fp src

-- | The same, with each `api` that does not say who may call it: its position
-- and its name.
lowerVerumWarn :: FilePath -> String -> Either VerumError (String, [VerumError])
lowerVerumWarn fp src = do
  toks <- lexVerum src
  m <- parseVerum fp toks
  (out, open) <- lowerModule m
  let n = max 1 (length (lines src))
      ls = [IM.findWithDefault "" i out | i <- [1 .. n]]
  case IM.lookupMax out of
    Just (k, _) | k > n -> Left $ VerumError k Nothing "internal error: the lowering moved past the end of the file"
    _ -> return ()
  return (unlines ls, open)
