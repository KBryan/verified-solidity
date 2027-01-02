module Reach.Test_Verum
  ( spec_verumLowering
  )
where

import Control.Monad
import Data.List (isInfixOf, isPrefixOf, isSuffixOf, tails)
import Reach.Verum
import Reach.Verum.Lexer (Tok (..), TokK (..), lexVerum)
import Reach.Verum.Parser (parseVerum)
import Reach.Verum.Syntax
import System.Directory
import System.FilePath
import Test.Hspec

-- | Every .verum file in the golden corpus and the examples.
corpus :: IO [FilePath]
corpus = do
  ts <- forM ["t/y", "t/n"] $ \d -> map (d </>) . filter (".verum" `isSuffixOf`) <$> listDirectory d
  ds <- filter ("-verum" `isSuffixOf`) <$> listDirectory "../examples"
  let es = ["../examples" </> d </> "index.verum" | d <- ds]
  ps <- listDirectory "../examples/verum" >>= filterM (doesDirectoryExist . ("../examples/verum" </>))
  let pg = ["../examples/verum" </> d </> "index.verum" | d <- ps, d /= "foundry-test"]
  return $ concat ts <> es <> pg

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

-- | The blocks of steps after a fork case, @then { ... }@, each of which
-- ends the program.
countThenBlocks :: [Tok] -> Int
countThenBlocks ts =
  length [() | (a, b) <- zip ks (drop 1 ks), a == TIdent "then", b == TSym "{"]
  where
    ks = map tok_k ts

-- | Forks whose cases all end the program: each is the last step of its
-- sequence and takes the place of that sequence's own exit.
countEndingForks :: [Item] -> Int
countEndingForks = sum . map item
  where
    item (Item _ k) = case k of
      IProtocol _ _ ss _ -> items ss
      IPublish _ _ c mb -> clause c + maybe 0 block mb
      IPays _ _ c mb -> clause c + maybe 0 block mb
      ICall _ _ c _ mb -> clause c + maybe 0 block mb
      ILoop _ _ _ b -> block b
      IReduce _ _ _ hs _ _ -> sum (map handler hs)
      IIf _ t e -> block t + maybe 0 (either item block) e
      IFork hs tmo _ ->
        (if all (not . null . thenOf) hs then 1 else 0)
          + sum (map handler hs)
          + sum [block b | Just (_, _, ElseBlock b) <- [tmo]]
      _ -> 0
    items = sum . map item
    block (Block is _) = items is
    clause c = case c_within c of
      Just (_, ElseBlock b) -> block b
      _ -> 0
    handler h = case h of
      Handler _ _ _ _ _ b t -> block b + maybe 0 block t
      HCase _ _ _ _ _ _ _ b t -> block b + maybe 0 block t
    thenOf = \case
      Handler _ _ _ _ _ _ t -> t
      HCase _ _ _ _ _ _ _ _ t -> t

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
          -- one exit per protocol, and one per timeout block and per fork
          -- case's `then` block, each of which ends the program, except
          -- that a fork whose cases all end takes the place of the exit of
          -- the steps it ends
          let toks = either (const []) id (lexVerum src)
              endingForks = either (const 0) (countEndingForks . m_items) (parseVerum f toks)
          (f, count " exit(); " out)
            `shouldBe` (f, protocols + countTimeoutBlocks toks + countThenBlocks toks - endingForks)
          (f, count "verifyArithmetic: false" out) `shouldBe` (f, 0)
  it "parenthesises every operation" $ do
    (lines <$> lowerVerum "x.verum" "verum 0.1\nlet a = not 1 == 2 or 3 + 4 * 5 < 6 and true\n")
      `shouldBe` Right ["'reach 0.1';", "const a = ((!(((p$, q$) => p$ == is(q$, typeOf(p$)))(1, 2))) || (((3 + (4 * 5)) < 6) && true));"]
  it "reads `{` after a condition as the block, not a constructor record" $ do
    (drop 2 . lines <$> lowerVerum "x.verum" "verum 0.1\ntype S = | Idle | Busy { n: UInt }\nlet a = if Idle == Idle { 1 } else { 2 }\nlet b = (Busy { n: 3 })\n")
      `shouldBe` Right ["const a = ((((p$, q$) => p$ == is(q$, typeOf(p$)))(Idle, Idle)) ? 1 : 2);", "const b = Busy({ n: 3 });"]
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
  it "lowers nested and guarded patterns to arm functions and a dispatch on the closing line" $ do
    lowerVerum "x.verum" "verum 0.1\nlet f = fn(p: (Maybe(UInt), UInt)) => match p {\n  (Some(x), y) if x > y => x\n  (_, y) => y\n}\n"
      `shouldBe` Right
        (unlines
           [ "'reach 0.1';"
           , "const f = ((p$arg) => { const p = is(p$arg, Tuple(Maybe(UInt), UInt)); return ((() => { const m$0 = p;"
           , " const g$0_0 = (x, y) => ((x > y)); const a$0_0 = (x, y) => { return (x); };"
           , " const a$0_1 = (y) => { return (y); };"
           , " return ((([t$1, t$2]) => t$1.match({ Some: (b$3) => (g$0_0(b$3, t$2) ? a$0_0(b$3, t$2) : a$0_1(t$2)), default: (_) => a$0_1(t$2) }))(m$0)); })()); });"
           ])
  it "lowers literal patterns to type-checked comparisons" $ do
    (drop 2 . lines <$> lowerVerum "x.verum" "verum 0.1\nlet f = fn(p: (Bool, UInt)) => match p {\n  (true, 0) => 1\n  (b, n) => n\n}\n")
      `shouldBe` Right
        [ " const a$0_0 = () => { return (1); };"
        , " const a$0_1 = (b, n) => { return (n); };"
        , " return ((([t$1, t$2]) => (is(t$1, Bool) ? (is(t$2, UInt) == 0 ? a$0_0() : a$0_1(t$1, t$2)) : a$0_1(t$1, t$2)))(m$0)); })()); });"
        ]
  it "takes an if whose else branch ends in another if as a value" $ do
    (drop 1 . lines <$> lowerVerum "x.verum" "verum 0.1\nlet f = fn(x: UInt) => if x == 1 { 5 } else { if x == 2 { 8 } else { if x < 9 { 9 } else { 0 } } }\n")
      `shouldBe` Right ["const f = ((x$arg) => { const x = is(x$arg, UInt); return (((((p$, q$) => p$ == is(q$, typeOf(p$)))(x, 1)) ? 5 : (() => { return (((((p$, q$) => p$ == is(q$, typeOf(p$)))(x, 2)) ? 8 : (() => { return (((x < 9) ? 9 : 0)); })())); })())); });"]
  it "lowers fork to Reach's fork, committing where the cases rejoin" $ do
    (drop 4 . lines <$> lowerVerum "x.verum" "verum 0.1\nprotocol main {\n  participant A { x: UInt }\n  participant B { y: UInt }\n  A publishes ()\n  B publishes ()\n  fork {\n    on A { let x = reveal(interact.x) } publishes x when x > 0 {\n      transfer 0 to A\n    }\n    on B publishes () paying 1 { }\n    within absoluteTime(9) else closeTo(A, fn() => ())\n  }\n}\n")
      `shouldBe` Right
        [ "A.publish(); commit();"
        , "B.publish(); commit();"
        , "fork()"
        , ".case(A, (() => {const x = declassify(interact.x); return { msg: x, when: (x > 0) }; }), ((x) => {"
        , "transfer(0).to(A);"
        , " }))"
        , ".case(B, (() => { return { }; }), ((_) => 1), ((_) => { }))"
        , ".timeout(absoluteTime(9), () => closeTo(A, (() => { return (null); })))"
        , "; commit();"
        , " exit(); });"
        ]
  it "ends the program after a fork case's then steps, and after a fork whose cases all end" $ do
    (drop 4 . lines <$> lowerVerum "x.verum" "verum 0.1\nprotocol main {\n  participant A { x: UInt }\n  participant B { y: UInt }\n  A publishes ()\n  fork {\n    on A publishes () { }\n    then {\n      A publishes ()\n    }\n    on B publishes () { } then { }\n  }\n}\n")
      `shouldBe` Right
        [ "A.publish(); commit();"
        , "fork()"
        , ".case(A, (() => { return { }; }), ((_) => { commit();"
        , ""
        , "A.publish(); commit();"
        , " exit(); }))"
        , ".case(B, (() => { return { }; }), ((_) => { commit(); exit(); }))"
        , ";"
        , " });"
        ]
  it "declares views and events, sets views and emits events in consensus" $ do
    (drop 1 . lines <$> lowerVerum "x.verum" "verum 0.1\nlet view = 1\nlet events = view\nprotocol main {\n  participant A { x: UInt }\n  view V { n: UInt }\n  events E { e(UInt), f() }\n  A publishes () {\n    V.n = 1\n    E.e(2)\n  }\n}\n")
      `shouldBe` Right
        [ "const view = 1;"
        , "const events = view;"
        , "export const main = Reach.App(() => { setOptions({ verifyArithmetic: true });"
        , " const A = Participant(\"A\", { x: UInt });"
        , " const V = View(\"V\", { n: UInt });"
        , " const E = Events(\"E\", { e: [UInt], f: [] }); init();"
        , "A.publish();"
        , "V.n.set(1);"
        , "E.e(2);"
        , " commit();"
        , " exit(); });"
        ]
  it "keeps Reach's own .match for one arm per constructor without guards" $ do
    (drop 2 . lines <$> lowerVerum "x.verum" "verum 0.1\ntype B = Full(UInt) | Hollow\nlet f = fn(b: B) => match b { Full(n) => n, Hollow => 0 }\n")
      `shouldBe` Right ["const f = ((b$arg) => { const b = is(b$arg, B); return ((() => { const m$0 = b; return m$0.match({ Full: (n) => { return (n); }, Hollow: (_) => { return (0); } }); })()); });"]
  it "turns who may call an `api` into a check and an assert, on every kind of step" $ do
    let body by r c = "protocol main {\n  participant P {}\n  api A" <> by <> " { f: (UInt) -> UInt, g: (UInt) -> UInt }\n  P publishes ()\n  call A.f(x)" <> r <> c <> " as k { k(x) }\n  fork {\n    on api A.g(y)" <> r <> c <> " as j { j(y) }\n    on P publishes () { }\n  }\n  P publishes () {\n    reduce (s = 0) invariant balance() == 0 while s < 9 {\n      on api A.f(z)" <> r <> c <> " as l { l(z)\n next s + 1 }\n    }\n  }\n}"
        out by r c = lowerVerum "x.verum" ("verum 0.1\n" <> body by r c <> "\n")
        n needle = either (const (-1)) (count needle)
        rules = [(" by P", "", "only P may call A.", 0), (" by rule", " allowing this == P", "the `allowing` rule of A.", 3)]
    forM_ ["", " checking { check(true) }"] $ \c -> do
      forM_ rules $ \(by, r, msg, probes) -> do
        -- a `check`, an `assert` and, for `allowing`, a claim that it refuses someone
        n msg (out by r c) `shouldBe` 6 + probes
        n "(when its block starts" (out by r c) `shouldBe` 3
        n "lets every account call" (out by r c) `shouldBe` probes
      -- an open function adds nothing
      n "(when its block starts" (out " by anyone" "" c) `shouldBe` 0
      out " by rule" " allowing true" c `shouldBe` out " by anyone" "" c
    -- the caller's rule comes before the author's own checks, on its line
    forM_ rules $ \(by, r, msg, _) -> case lines <$> out by r " checking { check(x > 1) }" of
      Right o -> do
        let at needle = length $ takeWhile (not . (needle `isPrefixOf`)) $ tails $ o !! 5
        ("check((x > 1))" `isInfixOf` (o !! 5), at msg < at "check((x > 1))") `shouldBe` (True, True)
      Left e -> expectationFailure (show e)
  it "refuses a rule that decides on the caller with an argument, and asks the verifier for an account that a rule refuses" $ do
    let out r = lowerVerum "x.verum" $ "verum 0.1\nprotocol main {\n  participant P {}\n  api A by rule { f: (UInt, Address) -> () }\n  P publishes () { let m = Map.new(UInt); fn held(w: Address) -> UInt = fromSome(m[w], 0) }\n  call A.f(n, a) allowing " <> r <> " as k { k(()) }\n}\n"
        claim r = either (const Nothing) (Just . ("possible(" `isInfixOf`)) (out r)
    -- the caller chooses `a`
    map claim ["this == a", "this == P or this == a", "a == this", "not (this != a)", "held(this) == n", "match n { 0 => true\n _ => this == P }"] `shouldBe` replicate 6 Nothing
    -- for these, the verifier must find an account that the rule refuses
    map claim ["this == P", "held(this) > 0", "this == P and n <= 10", "this == P or a == P", "not (this == P) or n > 5"] `shouldBe` replicate 5 (Just True)
    -- a limit on an amount: no claim
    map claim ["n <= held(this)", "n <= held(this) and a == P"] `shouldBe` replicate 2 (Just False)
    -- parts that read an argument pass, and `this` is another account
    case lines <$> out "this == P and n <= 10 or not (n > held(this))" of
      Right o -> ("possible((!(((((p$, q$) => p$ == is(q$, typeOf(p$)))(who$, P)) && true) || (!false))), " `isInfixOf` (o !! 5)) `shouldBe` True
      Left e -> expectationFailure (show e)
  it "knows the address of a participant that has published, paid or been `set`" $ do
    let prog by r step = "verum 0.1\nprotocol main {\n  participant P {}\n  participant Q {}\n  api A by " <> by <> " { f: () -> () }\n  P publishes () { " <> step <> " }\n  call A.f()" <> r <> " as k { k(()) }\n}\n"
        ok by r = either (const False) (const True) . lowerVerum "x.verum" . prog by r
    forM_ [("Q", ""), ("rule", " allowing this == Q")] $ \(by, r) ->
      map (ok by r) ["", "Q.set(this)", "commit1()", "P.set(this)"] `shouldBe` [False, True, False, False]
  it "refuses an `api` as a value, where its rule could be lost" $ do
    let ok step = either (const False) (const True) $ lowerVerum "x.verum" $ "verum 0.1\nimport \"h.rsh\" (serve)\nprotocol main {\n  participant P {}\n  api A by P { f: () -> () }\n  P publishes ()\n  " <> step <> "\n}\n"
    map ok ["call A.f() as k { k(()) }", "serve(P)"] `shouldBe` [True, True]
    map ok ["serve(A)", "serve(A.f)", "P |> serve(A)", "P publishes () { let r = { a: A } }", "P publishes () { let B = A }", "P publishes () { let g = fn() => A.f }"] `shouldBe` replicate 6 False
  it "refuses a check on the caller where anyone may call, but not a limit on an amount" $ do
    let ok c = either (const False) (const True) $ lowerVerum "x.verum" $ "verum 0.1\nprotocol main {\n  participant P {}\n  api A by anyone { f: (UInt) -> () }\n  P publishes () { let m = Map.new(UInt); fn held(w: Address) -> UInt = fromSome(m[w], 0) }\n  call A.f(x)" <> c <> "\n}\n"
        inCheck e = ok $ " checking { check(" <> e <> ", \"m\") } as k { k(()) }"
    map inCheck ["x < 5", "x <= held(this)", "x < 5 and x <= held(this)", "not (x > held(this))", "x < 5 or x < held(this)"] `shouldBe` replicate 5 True
    map inCheck ["this == P", "x < 5 and P == this", "x < 5 or this == P", "not (this != P)", "isNone(m[this])", "held(this) == 0", "if x < 5 { true } else { this == P }"] `shouldBe` replicate 7 False
    map ok [" as k { enforce(this == P); k(()) }", " as k { if x < 5 { check(this == P) }; k(()) }", " as k { let y = this == P |> check; k(()) }", " as k { let f = fn() => check(this == P); f(); k(()) }"] `shouldBe` replicate 4 False
    -- the verifier rejects an `assert` that no check supports
    ok " as k { assert(this == P); k(()) }" `shouldBe` True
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
      , -- patterns
        "type B = Full(UInt) | Hollow\nlet f = fn(b: B) => match b { Full(n) if n > 1 => n, Hollow => 0 }"
      , "let f = fn(p: (Maybe(UInt), Maybe(UInt))) => match p { (Some(x), Some(x)) => x, _ => 0 }"
      , "type B = full(UInt) | Hollow"
      , "let f = fn(b: Maybe(Maybe(UInt))) => match b { Some(some(x)) => x, _ => 0 }"
      , "let f = fn(p: (UInt, UInt)) => match p { (x, y) => x, (x, y, z) => z }"
      , -- literal patterns
        "let f = fn(x: UInt) => match x { 0 => 1, 1 => 2 }"
      , "let f = fn(b: Bool) => match b { true => 1 }"
      , "let f = fn(x: UInt) => match x { 0 => 1, 0x00 => 2, _ => 3 }"
      , "let f = fn(m: Maybe(UInt)) => match m { Some(_) => 1, 0 => 2, _ => 3 }"
      , "let f = fn(p: (Bool, UInt)) => match p { (true, _) => 1, (0, _) => 2, _ => 3 }"
      , "let f = fn(s: Bytes(4)) => match s { \"ab\" => 1, _ => 2 }"
      , -- fork
        "protocol main {\n  participant A { x: UInt }\n  fork {\n  }\n}"
      , "protocol main {\n  participant A { x: UInt }\n  participant B { x: UInt }\n  fork {\n    on A publishes () { next (1) }\n    on B publishes () { }\n  }\n}"
      , "protocol main {\n  participant A { x: UInt }\n  participant B { x: UInt }\n  A publishes () {\n    fork {\n      on A publishes () { }\n      on B publishes () { }\n    }\n  }\n}"
      , "protocol main {\n  participant A { x: UInt }\n  participant B { x: UInt }\n  fork {\n    on A publishes () within absoluteTime(1) else closeTo(A, fn() => ()) { }\n    on B publishes () { }\n  }\n}"
      , -- found by independent review: a one-case fork leaks its names (Reach); cases of one participant apart
        "protocol main {\n  participant A { x: UInt }\n  fork {\n    on A publishes () { }\n  }\n}"
      , "protocol main {\n  participant A { x: UInt }\n  participant B { x: UInt }\n  fork {\n    on A publishes () { }\n    on B publishes () { }\n    on A publishes () { }\n  }\n}"
      , -- then
        "protocol main {\n  participant A { x: UInt }\n  participant B { x: UInt }\n  fork {\n    on A publishes () { } then { }\n    on B publishes () { } then { }\n  }\n  A publishes ()\n}"
      , "protocol main {\n  participant A { x: UInt }\n  A publishes () {\n    reduce (n = 0) invariant balance() == 0 while n < 1 {\n      on A publishes () { next (1) } then { }\n    }\n  }\n}"
      , "let then = 1"
      , -- views and events
        "protocol main {\n  participant A { x: UInt }\n  view V { n: UInt }\n  at A { V.n = 1 }\n}"
      , "protocol main {\n  participant A { x: UInt }\n  A publishes () {\n    let r = { a: 1 }\n    r.a = 2\n  }\n}"
      , "protocol main {\n  participant A { x: UInt }\n  A publishes ()\n  view V { n: UInt }\n}"
      , "protocol main {\n  participant A { x: UInt }\n  view V { n: { m: UInt | m > 0 } }\n}"
      , "protocol main {\n  participant A { x: UInt }\n  events E { e({ m: UInt | m > 0 }) }\n}"
      , "let f = fn() => fork()"
      , -- a lowercase top-level binder could be an imported constructor (found by independent review)
        "let f = fn(t: Maybe(UInt), g: Bool) => match t { Some(x) => 1, b if g => 2, _ => 3 }"
      , "let f = fn(t: Maybe(UInt)) => match t { b => 2, Some(x) => 1 }"
      , -- an arm that can never match (found by independent review)
        "let f = fn(m: Maybe(UInt)) => match m { Some(x) => x, _ => 1, _ => 2 }"
      , "type S = Circle(UInt) | Empty\nlet f = fn(s: Maybe(S)) => match s { Some(empty) => 0, Some(Circle(r)) => r, None => 1 }"
      , -- a reduce case's published names may not rebind the state
        "protocol main {\n  participant A {}\n  A publishes () {\n    reduce (n = 0)\n      invariant balance() == 0\n      while n < 3 {\n        on A publishes n {\n          next n + 1\n        }\n      }\n  }\n}"
      , -- found by the lowering review: each of these lost something silently
        "type T = Two { a: UInt, z: UInt } | One\nlet f = fn(t: T) => match t { Two { a: 1, a: 2 } => 1, _ => 0 }"
      , "type T = Two { a: UInt, z: UInt } | One\nlet f = fn(t: Maybe(T)) => match t { Some(Two { a: 1, a: b }) => b, _ => 0 }"
      , "let r = { a: 1, a: 2 }"
      , "let a = 1\nlet r = { a, a: 2 }"
      , "type T = { a: UInt, a: Bool }"
      , "type T = Two { a: UInt, a: UInt } | One"
      , "interface I { a: UInt, a: Bool }"
      , "protocol main {\n  participant A {}\n  api B by anyone { f: (UInt) -> UInt, f: (Bool) -> UInt }\n  A publishes ()\n}"
      , "protocol main {\n  participant A {}\n  view V { n: UInt, n: Bool }\n  A publishes ()\n}"
      , "protocol main {\n  participant A {}\n  events E { e(UInt), e(Bool) }\n  A publishes ()\n}"
      , "let s = \"a\\\"b\""
      , "let s = \"a\\\\b\""
      , "let s = \"a\\nb\""
      , "type P = { v: UInt | v > 0 }\nlet a = array(P, [0])"
      , "type P = { v: UInt | v > 0 }\nlet a = P |> array([0])"
      , "type P = { v: UInt | v > 0 }\nlet a = array(Maybe(P), [Maybe(UInt).Some(0)])"
      , "type P = { v: UInt | v > 0 }\ntype Q = Array(P, 1)\nlet a = array(Q, [array(UInt, [0])])"
      , "type P = { v: UInt | v > 0 }\nlet Q = P"
      , "type P = { v: UInt | v > 0 }\nlet Q = Maybe(P)"
      , "import \"x.rsh\" (P)\nlet a = array(P, [0])"
      , -- who may call
        "let allowing = 1"
      , "protocol main {\n  participant P {}\n  P publishes () allowing this == P\n}"
      , "protocol main {\n  participant P {}\n  P pays 1 allowing this == P\n}"
      , "protocol main {\n  participant P {}\n  api A { f: () -> () }\n  P publishes ()\n  call A.f() as k { k(()) }\n}"
      , "protocol main {\n  participant P {}\n  api A by Q { f: () -> () }\n  P publishes ()\n  call A.f() as k { k(()) }\n}"
      , "protocol main {\n  participant P {}\n  api A by rule { f: () -> () }\n  P publishes ()\n  call A.f() as k { k(()) }\n}"
      , "protocol main {\n  participant P {}\n  api A by rule { f: () -> () }\n  P publishes ()\n  call A.f() allowing 1 > 0 as k { k(()) }\n}"
      , "protocol main {\n  participant P {}\n  api A by rule { f: () -> () }\n  P publishes ()\n  call A.f() allowing false as k { k(()) }\n}"
      , "protocol main {\n  participant P {}\n  api A by P { f: () -> () }\n  P publishes ()\n  call A.f() allowing this == P as k { k(()) }\n}"
      , "protocol main {\n  participant P {}\n  api A by anyone { f: () -> () }\n  P publishes ()\n  call A.f() allowing true as k { k(()) }\n}"
      , "protocol main {\n  participant P {}\n  api A { f: () -> () }\n  P publishes ()\n}"
      , "type P = { v: UInt | v > 0 }\nprotocol main {\n  participant A {}\n  A publishes () {\n    let m = Map.new(P)\n  }\n}"
      , "type P = { v: UInt | v > 0 }\nprotocol main {\n  participant A {}\n  A publishes () {\n    let m = Map.new(P, UInt)\n  }\n}"
      , -- found by the review of the refusals above: ways around them
        "import \"x.verum\" (P)\nlet arr = array"
      , "type P = { v: UInt | v > 0 }\nlet ts = { P }"
      , "let ts = { array }"
      , "let ts = { Map }"
      , "let f = if true { array } else { array }"
      , "type P = { v: UInt | v > 0 }\nlet a = is(1, (UInt, { array }.array(P, [0]))[0])"
      , "import \"x.verum\" (P)\nlet a = array(..(P, [0]))"
      , "import \"x.verum\" (P)\nlet a = array(Array(P, 1), [])"
      , "import \"x.verum\" (P)\nlet a = array(Object({ a: P }), [])"
      , "import \"x.verum\" (P)\nlet a = array(Array(P, 1 + 1), [])"
      , "let mk = Map.new"
      , "let M = Map"
      , "import \"x.verum\" (P)\nprotocol main {\n  participant A {}\n  A publishes () {\n    let m = P |> Map.new\n  }\n}"
      , "import \"x.verum\" (P)\nprotocol main {\n  participant A {}\n  A publishes () {\n    let m = P |> Map.new()\n  }\n}"
      , "import \"x.verum\" (P)\nprotocol main {\n  participant A {}\n  A publishes () {\n    let m = Map.new(..(P, UInt))\n  }\n}"
      , "import \"x.verum\" (P)\nprotocol main {\n  participant A {}\n  A publishes () {\n    let m = Map.new(Array(P, 2))\n  }\n}"
      , -- a spread that replaces a field written before it, or could
        "let r = { a: 1 }\nlet s = { a: 7, ..r }"
      , "type R = { a: UInt }\nlet f = fn(r: R) => ({ a: 7, ..r })"
      , "let r = { a: 1 }\nlet b = 2\nlet s = { b, ..r }"
      , "let r = { a: 1 }\nlet s = { ..r, a: 2, ..r }"
      , "type T = Two { a: UInt, z: UInt } | One\nlet r = { a: 1, z: 2 }\nlet t = Two { a: 7, ..r }"
      , "interface I { w: UInt }\ninterface J { w: Bool, ..I }"
      , "interface I { w: UInt }\ninterface J { ..I }\nprotocol main {\n  participant A { w: Bool, ..J }\n  A publishes ()\n}"
      , "interface I { random: UInt, ..hasRandom }"
      , "import \"x.verum\" (I)\ninterface J { w: Bool, ..I }"
      , "import \"x.verum\" (I)\ninterface J { ..I }\ninterface K { w: Bool, ..J }"
      , "import \"x.verum\" as U\ninterface J { w: Bool, ..U.I }"
      , "interface I { w: UInt }\nprotocol main {\n  participant A {}\n  view V { w: Bool, ..I }\n  A publishes ()\n}"
      ]
