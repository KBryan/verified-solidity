{-# LANGUAGE NoOverloadedStrings #-}

module Reach.Test_VerumTest
  ( spec_verumTest
  )
where

import Control.Monad
import Data.List (isInfixOf, isPrefixOf, sort)
import qualified Data.Map.Strict as M
import Reach.Verum.Syntax (VerumError (..))
import Reach.VerumTest.Translate
import Test.Hspec

-- | Something like the contract of this program, as the compiler describes it
jar :: Program
jar = Program m $ M.singleton "main" $ App abi reasons
  where
    m =
      either (error . show) id $
        parseFile "jar.verum" $
          unlines
            [ "verum 0.1"
            , "protocol main {"
            , "  participant Owner { cap: UInt, key: Digest }"
            , "  api User by anyone { tip: (UInt) -> UInt, gift: (UInt, Token) -> (), ask: (Maybe(UInt)) -> () }"
            , "  view Jar { total: UInt }"
            , "  at Owner { let (cap, key) = reveal((interact.cap, interact.key)) }"
            , "  Owner publishes (cap, key)"
            , "}"
            ]
    u = AbiType "uint256" []
    abi =
      Abi
        [AbiType "tuple" [u, u, u]]
        [("User_tip", [u], [u]), ("User_gift", [u, AbiType "address" []], [AbiType "bool" []]), ("Jar_total", [], [u])]
    reasons =
      [ Reason 7 (Just "too much") (Just ("jar.verum", 7, "check(a)"))
      , Reason 9 (Just "too much") (Just ("jar.verum", 8, "check(b)"))
      , Reason 11 Nothing (Just ("jar.verum", 9, "check(c)"))
      ]

whole :: [String] -> Either VerumError Translated
whole ls = parseFile "x.test.verum" (unlines ls) >>= \m -> imports m >> translate (M.singleton "Jar" jar) m

-- | The body of a test, whose first line is line 6
body :: [String] -> Either VerumError Translated
body ls =
  whole $
    [ "verum 0.1"
    , "import \"jar.verum\" as Jar"
    , "let owner = account(\"owner\")"
    , "fn start() -> App = deploy(Jar.main, owner, { cap: 1, key: digest(2) })"
    , "fn test_it() { expect(true, \"so that it tests something\"); start()"
    ]
      <> ls
      <> ["}"]

refusedAt :: Int -> String -> Either VerumError Translated -> Expectation
refusedAt l why = \case
  Right _ -> expectationFailure $ "accepted, and not refused with: " <> why
  Left (VerumError l' _ m) -> do
    m `shouldSatisfy` (why `isInfixOf`)
    l' `shouldBe` l

spec_verumTest :: Spec
spec_verumTest = describe "Tests in Verum" $ do
  it "use the compiler's lexer, parser and syntax tree, and nothing else of it" $ do
    ls <- lines <$> readFile "src/Reach/VerumTest/Translate.hs"
    sort (filter (\l -> "import" `isPrefixOf` l && "Reach" `isInfixOf` l) ls)
      `shouldBe` [ "import Reach.Verum.Lexer (lexVerum)"
                 , "import Reach.Verum.Parser (parseVerum)"
                 , "import Reach.Verum.Syntax"
                 ]

  it "are translated, with the place of everything that can fail" $ do
    case body ["let j = start()", "expect(send(j.User.tip(3), { from: owner, pay: 2 }) == 4, \"four\")"] of
      Left e -> expectationFailure $ show e
      Right (Translated {..}) -> do
        map te_name tr_tests `shouldBe` ["test_it"]
        tr_apps `shouldBe` [("Jar", "main")]
        [s | s@(Site 7 _) <- tr_sites] `shouldBe` [Site 7 (WAccept 0 "User.tip"), Site 7 (WExpect "four" (Just TyUInt))]
        -- `cast sig "User_tip(uint256)"`, and the time that comes before what is published
        tr_solidity `shouldSatisfy` ("abi.encodeWithSelector(bytes4(0x" `isInfixOf`)
        tr_solidity `shouldSatisfy` ("abi.encode(uint256(0), uint256(1), uint256(keccak256(abi.encode(uint256(2)))))" `isInfixOf`)

  it "take every number that has the reason" $
    case body ["refused(start().User.tip(3), { from: owner }, \"too much\")", "refused(start().User.tip(3), { from: owner }, \"check(c)\")"] of
      Left e -> expectationFailure $ show e
      Right (Translated {..}) ->
        forM_ ["[0] = 7;", "[1] = 9;", "[0] = 11;"] $ \s -> tr_solidity `shouldSatisfy` (s `isInfixOf`)

  it "put no text of the test into the Solidity" $
    case body ["expect(true, \"*/ } evil\")", "expect(owner != account(\"*/ } evil\"), \"x\")"] of
      Left e -> expectationFailure $ show e
      Right t -> tr_solidity t `shouldSatisfy` (not . ("evil" `isInfixOf`))

  it "say which random values they are for" $
    case whole ["verum 0.1", "import \"jar.verum\" as Jar", "fn test_a(n: { m: UInt | m > 3 }, p: (Bool, Address)) { expect(true, \"x\") }"] of
      Left e -> expectationFailure $ show e
      Right (Translated {..}) -> do
        map te_params tr_tests `shouldBe` [[("n", TyUInt), ("p", TyTuple [TyBool, TyAddress])]]
        tr_solidity `shouldSatisfy` ("function test_0(uint256 v0, bool v1, address v2) public" `isInfixOf`)
        tr_solidity `shouldSatisfy` ("vm.assume((v0 > uint256(3)));" `isInfixOf`)
        tr_solidity `shouldSatisfy` ("_given(v2);" `isInfixOf`)

  it "refuse what they do not support, with its line" $
    forM_
      [ ("start() |> balance", "`|>`")
      , ("let x = match 1 { 1 => 2, _ => 3 }", "`match`")
      , ("let x = [1, 2]", "arrays")
      , ("let x = { a: 1 }", "records")
      , ("let x = fn(a: UInt) => a", "functions as values")
      , ("transfer 1 to owner", "this step")
      , ("send(start().User.gift(1, owner), { from: owner })", "`Token`")
      , ("send(start().User.ask(1), { from: owner })", "`Maybe`")
      , ("publish(start(), {})", "not supported yet")
      ]
      $ \(l, why) -> refusedAt 6 why $ body [l]

  it "refuse what cannot be right" $
    forM_
      [ ("1 == 1", "nothing is done with this value")
      , ("expect(1 == 1)", "say what this means")
      , ("expect(1, \"x\")", "must be Bool")
      , ("expect(1 == owner, \"x\")", "must be UInt")
      , ("let owner = 1", "already bound")
      , ("let x = y", "`y` is not bound")
      , ("let x = 0x1" <> replicate 64 '0', "larger than UInt.max")
      , ("send(start().User.tip(1))", "say who calls")
      , ("send(start().User.tip(1), { pay: 1 })", "say who calls")
      , ("send(start().User.tip(1), { from: owner, value: 1 })", "no option `value`")
      , ("send(start().User.tip(), { from: owner })", "takes 1 arguments")
      , ("send(start().User.tip(true), { from: owner })", "must be UInt")
      , ("send(start().User.tap(1), { from: owner })", "has no `User.tap`")
      , ("send(start().Jar.total(), { from: owner })", "is a view")
      , ("start().User.tip(1)", "use `send(")
      , ("refused(start().User.tip(1), { from: owner })", "say why")
      , ("refused(start().User.tip(1), { from: owner }, \"too many\")", "never refuses with \"too many\"")
      , ("deploy(Jar.main, owner, { cap: 1 })", "`key` is missing")
      , ("deploy(Jar.main, owner, { cap: 1, key: digest(1), more: 1 })", "not `more`")
      , ("deploy(Jar.main, owner, { cap: true, key: digest(1) })", "`cap` is uint256")
      , ("deploy(Jar.other, owner, {})", "one of the contracts")
      ]
      $ \(l, why) -> refusedAt 6 why $ body [l]

  it "refuse a file that would test less than it says" $ do
    let file ls = whole $ ["verum 0.1", "import \"jar.verum\" as Jar"] <> ls
    let ok = "fn test_ok() { expect(true, \"x\") }"
    refusedAt 1 "there are no tests" $ file []
    refusedAt 3 "tests nothing" $ file ["fn test_a() { let x = 1 }"]
    refusedAt 3 "is never called" $ file ["fn tset_a() { expect(true, \"x\") }", ok]
    refusedAt 3 "calls itself" $ file ["fn f() { f() }", "fn test_a() { f(); expect(true, \"x\") }"]
    refusedAt 3 "is a test, so no function can call it" $ file [ok, "fn test_b() { test_ok(); expect(true, \"x\") }"]
    refusedAt 3 "needs a type" $ file ["fn test_a(n) { expect(n == n, \"x\") }"]
    refusedAt 3 "no random values" $ file ["fn test_a(a: App) { expect(true, \"x\") }"]
    refusedAt 3 "no random values" $ file ["fn test_a(a: (), n: UInt) { expect(true, \"x\") }"]
    -- A condition that was ignored would look as if it held.
    refusedAt 3 "a refinement is not supported here" $ file ["fn test_a(p: ({ n: UInt | n > 1 }, UInt)) { expect(true, \"x\") }"]
    refusedAt 3 "a refinement is not supported here" $ file ["fn test_a(p: { q: { n: UInt | n > 1 } | q > 2 }) { expect(true, \"x\") }"]
    refusedAt 3 "only be used in the body" $ file ["fn test_a(n: { n: UInt | n > now() }) { expect(true, \"x\") }"]
    refusedAt 3 "must be Bool" $ file ["fn test_a(n: { n: UInt | n + 1 }) { expect(true, \"x\") }"]
    refusedAt 3 "is not bound" $ file ["fn test_a(a: { n: UInt | n > b }, b: UInt) { expect(true, \"x\") }"]
    refusedAt 4 "already the name" $ file [ok, "fn test_ok() { expect(true, \"x\") }"]
    refusedAt 3 "only imports, `let` and functions" $ file ["type T = UInt", ok]
    refusedAt 3 "can only be used in the body of a function" $ file ["let t = now()", ok]
    refusedAt 3 "is not bound" $ file ["let unused = missing", ok]
    refusedAt 3 "a refinement is not supported here" $ file ["fn f(n: { n: UInt | n > 1 }) { () }", "fn test_a() { f(0); expect(true, \"x\") }"]
    refusedAt 1 "nothing to test" $ whole ["verum 0.1", ok]
    refusedAt 2 "import the whole program" $ whole ["verum 0.1", "import \"jar.verum\" (f)", ok]
    refusedAt 2 "only `.verum` programs" $ whole ["verum 0.1", "import \"jar.rsh\" as Jar", ok]
