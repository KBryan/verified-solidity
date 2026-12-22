module Reach.Test_Verum
  ( spec_verumLowering
  )
where

import Control.Monad
import Data.List (isInfixOf, isPrefixOf, isSuffixOf, tails)
import Reach.Verum
import Reach.Verum.Lexer (Tok (..), TokK (..), lexVerum)
import System.Directory
import System.FilePath
import Test.Hspec

-- | Every .verum file in the golden corpus and the examples.
corpus :: IO [FilePath]
corpus = do
  ts <- forM ["t/y", "t/n"] $ \d -> map (d </>) . filter (".verum" `isSuffixOf`) <$> listDirectory d
  ds <- filter ("-verum" `isSuffixOf`) <$> listDirectory "../examples"
  let es = ["../examples" </> d </> "index.verum" | d <- ds]
  return $ concat ts <> es

count :: String -> String -> Int
count needle hay = length [() | t <- tails hay, needle `isPrefixOf` t]

-- | Does any @Fun(...)@ in the output contain a @Refine(@? Reach would
-- assume such a refinement instead of proving it.
-- | Timeout blocks, `within t else {`, counted in the token stream (after
-- layout, without comments): an `else` followed by `{` and not preceded by
-- `}` (which would make it the `else` of an `if`).
countTimeoutBlocks :: [Tok] -> Int
countTimeoutBlocks ts =
  length
    [ ()
    | (a, b, c) <- zip3 ks (drop 1 ks) (drop 2 ks)
    , b == TKw "else"
    , c == TSym "{"
    , a /= TSym "}"
    ]
  where
    ks = map tok_k ts

refineInFun :: String -> Bool
refineInFun s = any bad [drop 4 t | t <- tails s, "Fun(" `isPrefixOf` t]
  where
    bad = isInfixOf "Refine(" . balanced (1 :: Int)
    balanced _ [] = []
    balanced n (c : r)
      | c == '(' = c : balanced (n + 1) r
      | c == ')' = if n == 1 then [] else c : balanced (n - 1) r
      | otherwise = c : balanced n r

spec_verumLowering :: Spec
spec_verumLowering = describe "Verum lowering" $ do
  it "lowers every positive corpus file" $ do
    fs <- filter (\f -> not ("t/n" `isPrefixOf` f)) <$> corpus
    length fs `shouldSatisfy` (>= 10)
    forM_ fs $ \f -> do
      src <- readFile f
      either (\e -> Left (f, e)) (const (Right ())) (lowerVerum f src) `shouldBe` Right ()
  it "keeps lines, never emits assume or a refined function type, and fixes the protocol frame" $ do
    fs <- corpus
    forM_ fs $ \f -> do
      src <- readFile f
      case lowerVerum f src of
        Left _ -> return ()
        Right out -> do
          (f, length (lines out)) `shouldBe` (f, max 1 (length (lines src)))
          (f, "assume" `isInfixOf` out) `shouldBe` (f, False)
          (f, refineInFun out) `shouldBe` (f, False)
          let protocols = count "Reach.App(" out
          (f, count "setOptions({ verifyArithmetic: true });" out) `shouldBe` (f, protocols)
          (f, count " init();" out) `shouldBe` (f, protocols)
          -- one exit per protocol, and one per timeout block, which ends
          -- the program
          let timeoutBlocks = either (const 0) countTimeoutBlocks (lexVerum src)
          (f, count " exit(); " out) `shouldBe` (f, protocols + timeoutBlocks)
          (f, count "verifyArithmetic: false" out) `shouldBe` (f, 0)
  it "parenthesises every operation" $ do
    (lines <$> lowerVerum "x.verum" "verum 0.1\nlet a = not 1 == 2 or 3 + 4 * 5 < 6 and true\n")
      `shouldBe` Right ["'reach 0.1';", "const a = ((!(1 == 2)) || (((3 + (4 * 5)) < 6) && true));"]
  it "reads `{` after a condition as the block, not a constructor record" $ do
    (drop 2 . lines <$> lowerVerum "x.verum" "verum 0.1\ntype S = | Idle | Busy { n: UInt }\nlet a = if Idle == Idle { 1 } else { 2 }\nlet b = (Busy { n: 3 })\n")
      `shouldBe` Right ["const a = ((Idle == Idle) ? 1 : 2);", "const b = Busy({ n: 3 });"]
  it "keeps a returned expression attached to `return` across lines" $ do
    (lines <$> lowerVerum "x.verum" "verum 0.1\nfn g(x: UInt) {\n  x\n    |> h\n}\n")
      `shouldBe` Right ["'reach 0.1';", "const g = (x$arg) => { const x = is(x$arg, UInt);", " return (", "h(x));", " };"]
  it "lowers a reduce case to .case and a time limit to .timeout, line for line" $ do
    let src =
          unlines
            [ "verum 0.1"
            , "protocol main {"
            , "  participant A { x: UInt }"
            , "  A publishes () {"
            , "    reduce (n = 0, t = 0)"
            , "      invariant balance() == t"
            , "      while n < 3 {"
            , "        on A { let x = reveal(interact.x); let y = x } publishes (x, y) when x > 0 paying x {"
            , "          next (n + 1, t + x)"
            , "        }"
            , "        within absoluteTime(10) else A publishes ()"
            , "      }"
            , "    transfer t to A"
            , "  }"
            , "}"
            ]
    (take 6 . drop 7 . lines <$> lowerVerum "x.verum" src)
      `shouldBe` Right
        [ ".case(A, (() => {const x = declassify(interact.x);const y = x; return { msg: [x, y], when: (x > 0) }; }), (([x, y]) => x), (([x, y]) => {"
        , " return ([(n + 1), (t + x)]);"
        , " }))"
        , ".timeout(absoluteTime(10), () => { A.publish(); return [n, t]; })"
        , ";"
        , "transfer(t).to(A);"
        ]
  it "lowers a timeout block to steps that end the program, line for line" $ do
    (drop 4 . lines <$> lowerVerum "x.verum" "verum 0.1\nprotocol main {\n  participant A {}\n  participant B {}\n  A publishes ()\n  B publishes () within absoluteTime(10) else {\n    A publishes ()\n  }\n}\n")
      `shouldBe` Right
        [ "A.publish(); commit();"
        , "B.publish().timeout(absoluteTime(10), () => {"
        , "A.publish(); commit();"
        , " exit(); }); commit();"
        , " exit(); });"
        ]
  it "refuses a program whose meaning would differ, before evaluation" $ do
    let refused s = either (const True) (const False) (lowerVerum "x.verum" ("verum 0.1\n" <> s <> "\n"))
    mapM_
      (\s -> (s, refused s) `shouldBe` (s, True))
      [ "let x = 1\nx = 2"
      , "let a = 1 < 2 < 3"
      , "let a = -1"
      , "let a = 1.5"
      , "let a = 6 & 3"
      , "let a$b = 1"
      , "let function = 1"
      , "let x = 1\nlet x = 2"
      , "fn f(n: UInt) -> UInt = f(n)"
      , "fn f(n) = n"
      , "interface I { give: () -> { v: UInt | v > 0 } }"
      , "protocol main {\n  setOptions({ verifyArithmetic: false })\n  participant A {}\n  A publishes ()\n}"
      , "protocol main {\n  participant A {}\n  A publishes ()\n  commit()\n}"
      , -- found by independent review: each of these verified a different program
        "fn s(n: UInt) {\n  setOptions({ verifyArithmetic: false })\n  UInt\n}"
      , "fn T(n: UInt) { UInt }\ninterface I { x: T(1) }"
      , "let g = fn(v: Maybe(assume(true))) => v"
      , "let Big = UInt\ninterface I { get: () -> Big }"
      , "let Big = Refine(UInt, fn(v) => v > 5)"
      , "let a = fail()"
      , "fn reveal(n: UInt) -> UInt = n"
      , "let a = 010"
      , "let a = 1__0"
      , "let a = 0x"
      , "fn paying(n: UInt) -> UInt = n"
      , "let p = A.publish"
      , "let k = interact.assume"
      , "let when = 1"
      , -- a reduce case's published names may not rebind the state
        "protocol main {\n  participant A {}\n  A publishes () {\n    reduce (n = 0)\n      invariant balance() == 0\n      while n < 3 {\n        on A publishes n {\n          next n + 1\n        }\n      }\n  }\n}"
      ]
