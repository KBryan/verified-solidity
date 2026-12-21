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
-- Grammar (EBNF; items are separated by newlines or @;@):
--
-- > module     = "verum" VERSION { item }
-- > item       = "import" STRING ( "(" NAME {"," NAME} ")" | "as" NAME )
-- >            | ["pub"] "let" pat "=" expr
-- >            | ["pub"] "fn" NAME "(" [param {"," param}] ")" ["->" type] ( "=" expr | block )
-- >            | ["pub"] "type" NAME "=" ( type | ["|"] variant {"|" variant} )
-- >            | ["pub"] "interface" NAME "{" fields "}"
-- >            | "protocol" NAME "{" { decl } { stmt } "}"
-- >            | expr
-- > decl       = ("participant" | "api") NAME "{" fields "}" | "setOptions" "(" record ")"
-- > stmt       = "let" pat "=" expr | "fn" ... | expr
-- >            | "at" expr block | "each" "[" exprs "]" block
-- >            | expr "publishes" ( NAME | "(" [NAME {"," NAME}] ")" ) clauses [block]
-- >            | expr "pays" expr clauses [block]
-- >            | "call" NAME "." NAME "(" [NAME {"," NAME}] ")" clauses "as" NAME [block]
-- >            | "transfer" expr "to" expr
-- >            | "loop" state invariant {invariant} "while" expr block
-- >            | "reduce" state invariant {invariant} "while" expr "{" { handler } "}"
-- >            | "next" expr
-- >            | "if" expr block ["else" ( "if" ... | block )]
-- >            | expr "[" expr "]" "=" expr | "delete" expr "[" expr "]"
-- > clauses    = ["checking" block] ["paying" expr] ["within" expr "else" expr]
-- > handler    = "on" "api" NAME "." NAME "(" names ")" clauses "as" NAME block
-- > state      = "(" [NAME "=" expr {"," NAME "=" expr}] ")"
-- > invariant  = "invariant" expr {"," expr}
-- > param      = NAME [":" type]
-- > variant    = NAME [ "(" type ")" | "{" NAME ":" type {"," NAME ":" type} "}" ]
-- > type       = "(" ")" ["->" type] | "(" type {"," type} ")" ["->" type]
-- >            | "{" NAME ":" type "|" expr "}"      -- refinement
-- >            | "{" NAME ":" type {"," NAME ":" type} "}" | NAME {"." NAME} ["(" targ {"," targ} ")"]
-- > expr       = "fn" "(" params ")" ( "=>" expr | block ) | pipe
-- > pipe       = or { "|>" or }                      -- x |> f(a)  is  f(x, a)
-- > or         = and { "or" and }
-- > and        = not { "and" not }
-- > not        = "not" not | cmp
-- > cmp        = add [ ("==" | "!=" | "<" | "<=" | ">" | ">=") add ]   -- no chains
-- > add        = mul { ("+" | "-") mul }
-- > mul        = postfix { ("*" | "/" | "%") postfix }
-- > postfix    = atom { "." NAME | "(" args ")" | "[" expr "]" }
-- > atom       = NUMBER | STRING | "true" | "false" | "(" ")" | "(" expr ")" | "(" expr "," ... ")"
-- >            | "[" args "]" | "{" rfields "}" | CTOR "{" rfields "}" | NAME
-- >            | "if" expr block "else" (block | "if" ...) | "match" expr "{" arm {sep arm} "}"
-- > arm        = ( "_" | NAME [ "(" NAME ")" | "{" NAME {"," NAME} "}" ] ) "=>" ( expr | block )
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
-- nested or guarded patterns, and steps inside branches or functions.
module Reach.Verum
  ( VerumError (..)
  , isVerumPath
  , lowerVerum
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
lowerVerum fp src = do
  toks <- lexVerum src
  m <- parseVerum fp toks
  out <- lowerModule m
  let n = max 1 (length (lines src))
      ls = [IM.findWithDefault "" i out | i <- [1 .. n]]
  case IM.lookupMax out of
    Just (k, _) | k > n -> Left $ VerumError k Nothing "internal error: the lowering moved past the end of the file"
    _ -> return ()
  return $ unlines ls
