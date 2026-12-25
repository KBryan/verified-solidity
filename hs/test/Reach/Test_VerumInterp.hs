{-# LANGUAGE NoOverloadedStrings #-}

-- | The reference interpreter of Verum, on its own. The expected values are
-- worked out by hand from the language reference.
module Reach.Test_VerumInterp
  ( spec_verumInterp
  )
where

import Control.Monad
import Data.List (isInfixOf, isPrefixOf)
import System.Directory
import System.FilePath
import Test.Hspec
import VerumCalls
import VerumInterp

ethereum, algorand :: Integer
ethereum = 2 ^ (256 :: Integer) - 1
algorand = 2 ^ (64 :: Integer) - 1

-- | A program with one function, which answers the given expression. `m` is a
-- map, and `n` and `b` are arguments.
answers :: String -> String -> String
answers top e =
  unlines
    [ "verum 0.1"
    , top
    , "protocol main {"
    , "  setOptions({ connectors: [ETH] })"
    , "  participant Host { }"
    , "  api A by anyone { f: (UInt, Bool) -> UInt }"
    , "  Host publishes () {"
    , "    let m = Map.new(UInt)"
    , "    reduce ()"
    , "      invariant balance() == 0"
    , "      while true {"
    , "        on api A.f(n, b) as k {"
    , "          m[this] = 3"
    , "          k(" <> e <> ")"
    , "          next ()"
    , "        }"
    , "      }"
    , "  }"
    , "}"
    ]

run :: Integer -> String -> [Val] -> Either Stop String
run mx src as = do
  p <- load mx "test.verum" src
  l <- start p 1 0 []
  show . res_answer . snd <$> call l (Call "A_f" 2 0 as)

value :: String -> String -> Integer -> Either Stop String
value top e n = run ethereum (answers top e) [VUInt n, VBool True]

refusal :: Either Stop a -> String
refusal = either showStop (const "accepted")

says :: Either Stop a -> String -> Expectation
says r m = refusal r `shouldSatisfy` (m `isInfixOf`)

-- | A treasury whose withdrawals have the given rule, and forget to change the
-- state if the second argument says so.
treasury :: String -> String -> String
treasury rule left =
  unlines
    [ "verum 0.1"
    , "protocol main {"
    , "  setOptions({ connectors: [ETH] })"
    , "  participant Host { }"
    , "  api A by rule { put: (UInt) -> UInt, take: (UInt) -> UInt }"
    , "  Host publishes () {"
    , "    reduce (held = 0)"
    , "      invariant balance() == held, \"held\""
    , "      while true {"
    , "        on api A.put(n) allowing true checking { check(n <= UInt.max - held, \"full\") } paying n as k {"
    , "          k(held + n)"
    , "          next held + n"
    , "        }"
    , "        on api A.take(n) allowing " <> rule <> " as k {"
    , "          enforce(n <= held, \"not enough\")"
    , "          transfer n to this"
    , "          k(" <> left <> ")"
    , "          next " <> left
    , "        }"
    , "      }"
    , "  }"
    , "}"
    ]

spec_verumInterp :: Spec
spec_verumInterp = describe "Verum's reference interpreter" $ do
  it "uses the compiler's lexer, parser and syntax tree, and nothing else of it" $ do
    let dirs = ["app/verum-interp", "app/verum-interp/lib"]
    fs <- concat <$> forM dirs (\d -> map (d </>) . filter ((== ".hs") . takeExtension) <$> listDirectory d)
    length fs `shouldBe` 3
    used <- concat <$> forM fs (fmap (filter (\l -> "import" `isPrefixOf` l && "Reach" `isInfixOf` l) . lines) . readFile)
    used
      `shouldBe` [ "import Reach.Verum.Lexer (lexVerum)"
                 , "import Reach.Verum.Parser (parseVerum)"
                 , "import Reach.Verum.Syntax"
                 ]

  it "computes" $ do
    value "" "n - 2 - 1" 9 `shouldBe` Right "6"
    value "" "1 + n * 2" 9 `shouldBe` Right "19"
    value "" "(n / 2) * 10 + n % 5" 9 `shouldBe` Right "44"
    value "" "if n >= 9 and not (n > 9) or false { 1 } else { 0 }" 9 `shouldBe` Right "1"
    value "" "if b == true and (n, b) == (9, true) { 0x10 } else { 1_0 }" 9 `shouldBe` Right "16"
    value "fn g(x: UInt) -> UInt { let r = { a: x, c: 1 }; let s = { ..r, a: 5 }; s.a + s.c + r.a }" "g(n)" 9 `shouldBe` Right "15"
    value "" "fromSome(m[this], 0) + fromSome(m[Host], 7)" 9 `shouldBe` Right "10"
    value "" "Map.reduce(m, n, fn(a, x) => a + x)" 9 `shouldBe` Right "12"
    -- the piped value is the first argument
    value "fn sub(x: UInt, y: UInt) -> UInt = if x >= y { x - y } else { 0 }" "n |> sub(2)" 9 `shouldBe` Right "7"

  it "takes the first arm that matches and whose guard holds" $ do
    let shape = "type S = | P((UInt, UInt)) | Q { v: UInt } | R; fn g(s: S) -> UInt = match s { P((1, y)) => y, P((x, y)) if x > y => x - y, Q { v: 4 } => 1, Q { v } => v, P(_) => 2, R => 3 }"
    let is e r = value shape ("g(" <> e <> ")") 9 `shouldBe` Right r
    "P((1, 0))" `is` "0"
    "P((n, 2))" `is` "7"
    "P((2, n))" `is` "2"
    "Q { v: 4 }" `is` "1"
    "Q { v: 5 }" `is` "5"
    "R" `is` "3"

  it "has numbers as large as the network's, and proves that they fit" $ do
    run ethereum (answers "" "UInt.max") [VUInt 0, VBool True] `shouldBe` Right (show ethereum)
    run algorand (answers "" "UInt.max") [VUInt 0, VBool True] `shouldBe` Right (show algorand)
    run algorand (answers "" "n + 1") [VUInt algorand, VBool True] `says` "a claim that the verifier proves is false, line 14: an addition overflows"
    run ethereum (answers "" "n + 1") [VUInt algorand, VBool True] `shouldBe` Right (show (algorand + 1))
    value "" "n - 10" 9 `says` "a subtraction underflows"
    value "" "n / (n - 9)" 9 `says` "a division by zero"
    value "" "n % (n - 9)" 9 `says` "a remainder of a division by zero"
    -- the right side counts only when the left side does not decide
    value "" "if n < 9 and n - 10 == 0 { 1 } else { 0 }" 9 `shouldBe` Right "0"

  it "checks refinements and assertions" $ do
    value "type Small = { x: UInt | x < 10 }; fn g(x: Small) -> UInt = x" "g(n)" 9 `shouldBe` Right "9"
    value "type Small = { x: UInt | x < 10 }; fn g(x: Small) -> UInt = x" "g(n + 1)" 9 `says` "false, line 2: a refinement, of 10"
    value "fn g(x: UInt) -> UInt { assert(x < 9, \"small\"); x }" "g(n)" 9 `says` "false, line 2: assert: small"

  it "refuses a call without changing anything" $ do
    let go = do
          p <- load ethereum "t.verum" (treasury "this == Host" "held - n")
          l0 <- start p 1 0 []
          (l1, r1) <- call l0 (Call "A_put" 2 50 [VUInt 50])
          let no c = refusal (call l1 c)
              refused =
                [ no (Call "A_take" 2 0 [VUInt 1])
                , no (Call "A_take" 1 0 [VUInt 51])
                , no (Call "A_take" 1 1 [VUInt 1])
                , no (Call "A_put" 2 49 [VUInt 50])
                , no (Call "A_put" 2 ethereum [VUInt ethereum])
                ]
          (_, r2) <- call l1 (Call "A_take" 1 0 [VUInt 20])
          return (show (res_answer r1), refused, show (res_answer r2), show (res_paid r2), res_balance r2)
    go
      `shouldBe` Right
        ( "50"
        , [ "refused: the rule on who may call"
          , "refused: enforce: not enough"
          , "refused: the payment is 0"
          , "refused: the payment is 50"
          , "refused: check: full"
          ]
        , "30"
        , "fromList [(1,20)]"
        , 30
        )

  it "says that an invariant is false, and which calls lead there" $ do
    let find src = do
          p <- either (Left . showStop) Right (load ethereum "t.verum" src)
          sequences ethereum 1 50 16 p
    either id (const "agrees") (find (treasury "true" "held")) `shouldSatisfy` \e ->
      all (`isInfixOf` e) ["a claim that the verifier proves is false, line 8: an invariant", "\n  A_take("]
    either id (const "agrees") (find (treasury "true" "held - n")) `shouldBe` "agrees"

  it "makes the same calls from the same seed, and others from another" $ do
    src <- readFile "../examples/verum/foundry-test/operations.verum"
    let calls seed = do
          p <- either (Left . showStop) Right (load ethereum "t.verum" src)
          map (encode p) <$> sequences ethereum seed 5 10 p
    fmap length (calls 1) `shouldBe` Right 5
    calls 1 `shouldBe` calls 1
    calls 1 `shouldNotBe` calls 2

  it "counts how often each function is accepted" $ do
    let count rule = do
          p <- either (Left . showStop) Right (load ethereum "t.verum" (treasury rule "held - n"))
          map (\(f, (yes, _)) -> (f, yes > 0)) . coverage p <$> sequences ethereum 1 20 16 p
    count "true" `shouldBe` Right [("A_put", True), ("A_take", True)]
    count "this == Host and this != Host" `shouldBe` Right [("A_put", True), ("A_take", False)]

  it "refuses by name what it does not support" $ do
    let refuses fp m = do
          src <- readFile ("../examples/verum" </> fp <> ".verum")
          (fp, refusal (load ethereum fp src)) `shouldSatisfy` ((("not supported by the interpreter, " <> m) ==) . snd)
    refuses "01-hello/index" "line 8: the type `Bytes`"
    refuses "05-coin-toss/index" "line 9: an included interface"
    refuses "07-merchant-shop/index" "line 10: `events`"
    refuses "09-auction/index" "line 14: a time limit"
    refuses "13-token-vault/index" "line 10: `Token`"
    refuses "foundry-test/caller-rules" "line 22: `call`"
    let no e m = value "" e 9 `says` ("not supported by the interpreter, line 14: " <> m)
    "[n, 1].length" `no` "arrays"
    "Array.sum(array(UInt, [n]))" `no` "`Array.sum`"
    "thisConsensusTime()" `no` "`thisConsensusTime`"
    "m.size()" `no` "`m.size`"
    "Map.sum(m)" `no` "`Map.sum`"
