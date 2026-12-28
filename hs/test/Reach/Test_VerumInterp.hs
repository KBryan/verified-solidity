{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE NoOverloadedStrings #-}

-- | The reference interpreter of Verum, on its own. The expected values are
-- worked out by hand from the language reference.
module Reach.Test_VerumInterp
  ( spec_verumInterp
  )
where

import Control.Monad
import qualified Data.Aeson as AE
import qualified Data.Aeson.Types as A
import qualified Data.ByteString.Lazy.Char8 as BL
import Data.List (isInfixOf, isPrefixOf, nub, sort)
import qualified Data.Text as T
import System.Directory
import System.FilePath
import Test.Hspec
import VerumCalls
import VerumInterp
import VerumSyntax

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

-- | Call something: who, what is paid, with which arguments.
to :: String -> Integer -> Integer -> [Val] -> Call
to f who value_ = Call f who value_ 0 1000

deploy :: Integer -> String -> Call -> Either Stop Live
deploy mx src c = do
  p <- load mx "test.verum" src
  fst <$> call (begin p) c

run :: Integer -> String -> [Val] -> Either Stop String
run mx src as = do
  l <- deploy mx src (to "Host@7" 1 0 [])
  show . res_answer . snd <$> call l (to "A_f" 2 0 as)

-- | Make calls in order. Gives what each says: its answer and payments, or why
-- it is refused.
play :: Live -> [Call] -> [String]
play l = \case
  [] -> []
  c : cs -> case call l c of
    Right (l', r) -> (show (res_answer r) <> concat [" " <> show n <> "->" <> show a | (a, _, n) <- res_paid r]) : play l' cs
    Left e -> showStop e : play l cs

level :: FilePath -> Call -> IO Live
level fp c = do
  src <- readFile ("../examples/verum" </> fp </> "index.verum")
  either (fail . showStop) return (deploy ethereum src c)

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
    length fs `shouldBe` 4
    used <- concat <$> forM fs (fmap (filter (\l -> "import" `isPrefixOf` l && "Reach" `isInfixOf` l) . lines) . readFile)
    sort (nub used)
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
    let l = deploy ethereum (treasury "this == Host" "held - n") (to "Host@6" 1 0 [])
    fmap
      (`play`
         [ to "A_put" 2 50 [VUInt 50]
         , to "A_take" 2 0 [VUInt 1]
         , to "A_take" 1 0 [VUInt 51]
         , to "A_take" 1 1 [VUInt 1]
         , to "A_put" 2 49 [VUInt 50]
         , to "A_put" 2 0 [VUInt ethereum]
         , to "A_take" 1 0 [VUInt 20]
         ])
      l
      `shouldBe` Right
        [ "50"
        , "refused: the rule on who may call"
        , "refused: enforce: not enough"
        , "refused: the payment is 0"
        , "refused: the payment is 50"
        , "refused: check: full"
        , "30 20->1"
        ]

  it "cannot be sent more money than there is" $ do
    l <- level "09-auction" (to "Seller@11" 1 0 [VUInt 0, VUInt 2000])
    play l [to "Bidder_bid" 2 (ethereum - 9) [VUInt (ethereum - 9)], to "Bidder_bid" 3 ethereum [VUInt ethereum]]
      `shouldBe` ["() 0->1", "cannot run, line 0: a payment of more money than there is"]

  it "takes steps in order, before their time limit and only from their participant" $ do
    let commit = VDigest (Right [VUInt 7, VBool True])
        in_ t c = c {c_time = t}
        first = to "Alice@23" 1 5 [commit, VUInt 5, VUInt 1010, VUInt 1020]
        guess = to "Bob@36" 2 5 [VBool True]
        open_ salt b = to "Alice@40" 1 0 [VUInt salt, VBool b]
        early = "refused: before the time limit"
        late = "refused: after the time limit"
        ended_ = "refused: the program has ended"
    l <- level "05-coin-toss" first
    play l [open_ 7 True, in_ 1010 guess, in_ 1009 (to "closeTo@37" 3 0 []), in_ 1010 (to "closeTo@37" 3 0 []), in_ 1010 guess]
      -- Nobody is Bob yet, so anyone may close.
      `shouldBe` ["refused: the program does not wait for this", late, early, "() 5->1", ended_]
    play l [in_ 1009 guess, open_ 7 False, open_ 8 True, (open_ 7 True) {c_who = 2}, in_ 1019 (open_ 7 True)]
      `shouldBe` [ "()"
                 , "refused: the commitment is to other values"
                 , "refused: the commitment is to other values"
                 , "refused: another participant's step"
                 , "() 10->2"
                 ]
    play l [guess, in_ 1020 (open_ 7 True), in_ 1020 (to "closeTo@41" 3 0 []), in_ 1020 (to "closeTo@41" 1 0 [])]
      -- Now both are known, and only they may close. Bob is paid.
      `shouldBe` ["()", late, "refused: another participant's step", "() 10->2"]

  it "ends a `loop` or a `reduce` when its condition is false" $ do
    shop <- level "07-merchant-shop" (to "Merchant@13" 1 0 [VUInt 3, VUInt 5])
    play shop [to "Customer_buy" 2 12 [VUInt 4], to "Customer_buy" 2 6 [VUInt 2], to "Customer_buy" 2 3 [VUInt 1], to "Customer_buy" 2 0 [VUInt 0]]
      `shouldBe` ["1 12->1", "refused: check: not enough stock", "0 3->1", "refused: the program has ended"]
    auction <- level "09-auction" (to "Seller@11" 1 0 [VUInt 10, VUInt 1005])
    play auction [to "Bidder_bid" 2 11 [VUInt 11], to "Bidder_bid" 3 12 [VUInt 12], (to "Seller@25" 1 0 []) {c_time = 1005}]
      `shouldBe` ["() 0->1", "() 11->2", "() 12->1"]

  it "knows the time of a call, and counts the entries of a `Map`" $ do
    -- The deadline is an `enforce`, and not a time limit.
    auction <- level "14-pull-auction" (to "Seller@17" 1 0 [VUInt 10, VUInt 1005])
    let at t c = c {c_time = t}
        close = to "Anyone_close" 4 0 []
        bid who n = to "Bidder_bid" who n [VUInt n]
    play auction [bid 2 11, bid 3 12, at 1004 close, at 1005 (bid 2 13), at 1005 close, at 1005 (to "Anyone_collect" 2 0 []), at 1005 (to "Anyone_collect" 1 0 [])]
      `shouldBe` ["()", "()", "refused: enforce: too early to close", "refused: enforce: too late to bid", "()", "11 11->2", "12 12->1"]
    -- If a ration is not crossed out, the invariant about the count is false.
    src <- readFile "../examples/verum/11-village-granary/index.verum"
    let find s = do
          p <- load ethereum "t.verum" s
          return $ take 1 [c_fun c | t <- traces ethereum 1 50 16 p, (c, Stopped (FalseClaim _ _)) <- t_steps t]
        again = T.unpack $ T.replace (T.pack "waiting[this] = false") (T.pack "waiting[this] = true") (T.pack src)
    find src `shouldBe` Right []
    find again `shouldBe` Right ["Villager_takeRation"]

  it "takes tokens only as far as the caller allows it" $ do
    vault <- level "13-token-vault" (to "Deployer@19" 1 0 [VToken theToken])
    let deposit n k = (to "Saver_deposit" 2 0 [VUInt n]) {c_tokens = k}
    play vault [deposit 5 4, deposit 5 5, to "Saver_withdraw" 3 0 [VUInt 1], to "Saver_withdraw" 2 0 [VUInt 2]]
      `shouldBe` ["refused: the payment is 5 tokens", "5", "refused: the rule on who may call", "3 0->2 2->2"]

  it "proves that nothing is left at the end" $ do
    let left n = unlines ["verum 0.1", "protocol main {", "  participant Host { }", "  api A by anyone { f: () -> () }", "  Host publishes () paying 5", "  call A.f() as k { transfer " <> n <> " to Host; k(()) }", "}"]
        end n = refusal (deploy ethereum (left n) (to "Host@5" 1 5 []) >>= \l -> call l (to "A_f" 2 0 []))
    end "5" `shouldBe` "accepted"
    end "4" `shouldBe` "a claim that the verifier proves is false, line 7: nothing is left when the program ends: [1]"
    end "6" `shouldBe` "a claim that the verifier proves is false, line 6: a transfer of 6 out of 5"

  it "writes traces that can be read and run again" $
    forM_ ["05-coin-toss", "12-agent-coordination", "13-token-vault"] $ \fp -> do
      src <- readFile ("../examples/verum" </> fp </> "index.verum")
      p <- either (fail . showStop) return (load ethereum fp src)
      let ts = map (encode p) (traces ethereum 3 20 12 p)
      forM_ ts $ \t -> fmap (encode p . rerun p) (A.parseEither decode t) `shouldBe` Right t

  it "says that an invariant is false, and which calls lead there" $ do
    let find src = do
          p <- load ethereum "t.verum" src
          return $ take 1 [(c_fun c, showStop e) | t <- traces ethereum 1 50 16 p, (c, Stopped e) <- t_steps t]
    find (treasury "true" "held") `shouldBe` Right [("A_take", "a claim that the verifier proves is false, line 8: an invariant")]
    find (treasury "true" "held - n") `shouldBe` Right []

  it "says that a check in an invariant is a false claim, and one in a step refuses the call" $ do
    let src inv body =
          unlines
            [ "verum 0.1"
            , "fn seven(n: UInt) -> Bool { enforce(n == 7, \"n is 7\"); true }"
            , "protocol main {"
            , "  setOptions({ connectors: [ETH] })"
            , "  participant Host { }"
            , "  api A by anyone { put: (UInt) -> UInt }"
            , "  Host publishes () {"
            , "    reduce (n = 7)"
            , "      invariant balance() == 0"
            , "      invariant " <> inv
            , "      while true {"
            , "        on api A.put(m) as k {"
            , "          " <> body
            , "          k(m)"
            , "          next m"
            , "        }"
            , "      }"
            , "  }"
            , "}"
            ]
        puts inv body = do
          l <- deploy ethereum (src inv body) (to "Host@7" 1 0 [])
          return $ play l [to "A_put" 2 0 [VUInt 7], to "A_put" 2 0 [VUInt 8]]
    case puts "seven(n)" "" of
      Right [ok, bad] -> do
        ok `shouldBe` "7"
        bad `shouldBe` "a claim that the verifier proves is false, line 10: a check in an invariant: enforce: n is 7"
      r -> expectationFailure $ show r
    case puts "true" "enforce(seven(m))" of
      Right [ok, bad] -> do
        ok `shouldBe` "7"
        bad `shouldSatisfy` isInfixOf "n is 7"
        bad `shouldNotSatisfy` isInfixOf "a claim that the verifier proves is false"
      r -> expectationFailure $ show r

  it "makes the same calls from the same seed, and others from another" $ do
    src <- readFile "../examples/verum/foundry-test/operations.verum"
    let calls seed = do
          p <- either (Left . showStop) Right (load ethereum "t.verum" src)
          return $ map (encode p) (traces ethereum seed 5 10 p)
    fmap length (calls 1) `shouldBe` Right 5
    calls 1 `shouldBe` calls 1
    calls 1 `shouldNotBe` calls 2

  it "counts how often each function is accepted" $ do
    let count rule = do
          p <- either (Left . showStop) Right (load ethereum "t.verum" (treasury rule "held - n"))
          return $ map (\(f, (yes, _)) -> (f, yes > 0)) (coverage p (traces ethereum 1 20 16 p))
    count "true" `shouldBe` Right [("A_put", True), ("A_take", True)]
    count "this == Host and this != Host" `shouldBe` Right [("A_put", True), ("A_take", False)]

  it "refuses by name what it does not support" $ do
    let refuses step m =
          refusal (load ethereum "t.verum" (unlines ["verum 0.1", "protocol main {", "  participant P { }", "  P publishes ()", step, "}"]))
            `shouldBe` ("not supported by the interpreter, line 5: " <> m)
    "P pays 1" `refuses` "`pays`"
    "each [P] { }" `refuses` "`each`"
    "P publishes () within relativeTime(5) else closeTo(P, fn() => ())" `refuses` "a time limit that is not `absoluteTime(...)`"
    "P publishes () within absoluteTime(5) else { P publishes () }" `refuses` "a block of steps after a time limit"
    "fork { on P publishes () { } }" `refuses` "a case in which a participant publishes"
    let no e m = value "" e 9 `says` ("not supported by the interpreter, line 14: " <> m)
    "[n, 1].length" `no` "arrays"
    "Array.sum(array(UInt, [n]))" `no` "`Array.sum`"
    "thisConsensusSecs()" `no` "`thisConsensusSecs`"
    "m.size()" `no` "`m.size`"
    "Map.sum(m)" `no` "`Map.sum`"

  it "writes the functions as the parser read them, and gives them no meaning" $ do
    let written step = syntax "t.verum" (unlines ["verum 0.1", "fn f(a: UInt) -> Bool = " <> step])
        body e = "{\"body\":{\"expr\":" <> e <> "},\"kind\":\"fn\",\"line\":2,\"name\":\"f\",\"params\":[[\"a\",{\"name\":\"UInt\"}]],\"result\":{\"name\":\"Bool\"}}"
        is e j = fmap (map AE.toJSON) (written e) `shouldBe` Right [maybe AE.Null id (AE.decode (BL.pack (body j)))]
    -- Which operator binds first is for the parser to say. A number is as the
    -- lexer gives it: without `_`, and not yet read.
    "a + 0x1_0 * 2 < 3" `is` "{\"binary\":[\"<\",{\"binary\":[\"+\",{\"name\":\"a\"},{\"binary\":[\"*\",{\"number\":\"0x10\"},{\"number\":\"2\"}]}]},{\"number\":\"3\"}]}"
    "not a or b" `is` "{\"binary\":[\"||\",{\"not\":{\"name\":\"a\"}},{\"name\":\"b\"}]}"
    "[a]" `is` "{\"unsupported\":{\"line\":2,\"what\":\"an array\"}}"
    written "a +" `shouldSatisfy` either ("line 3: " `isPrefixOf`) (const False)

  it "writes each function of each program that the Lean model reads" $
    forM_ [("02-calculator/index", 5), ("02-calculator/rejected-average", 2), ("04-inventory/index", 4)] $ \(f, n) -> do
      src <- readFile ("../examples/verum" </> f <> ".verum")
      fmap length (syntax f src) `shouldBe` Right (n :: Int)
