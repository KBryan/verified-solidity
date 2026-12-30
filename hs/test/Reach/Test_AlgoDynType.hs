module Reach.Test_AlgoDynType
  ( spec_algoDynType
  )
where

import Data.List (isInfixOf, isPrefixOf)
import System.Exit
import System.FilePath
import System.IO.Temp
import System.Process
import Test.Hspec

-- | The instructions of the approval program of an app with this interface and
-- these steps, and what the compiler says.
approval :: [String] -> [String] -> [String] -> IO ([String], String)
approval opts decls steps =
  withSystemTempDirectory "algo-dyn-type" $ \d -> do
    writeFile (d </> "index.rsh") $
      unlines $
        [ "'reach 0.1';"
        , "export const main = Reach.App(() => {"
        , "  setOptions({ connectors: [ALGO] });"
        , "  const D = Participant('D', { b: BytesDyn, s: StringDyn });"
        ]
          <> decls
          <> ["  init();"]
          <> steps
          <> ["  commit();", "  exit();", "});"]
    let args = ["--disable-reporting", "--no-smt-cache", "-o", "out"] <> opts <> ["index.rsh"]
    (ec, o, e) <- readCreateProcessWithExitCode ((proc "reachc" args) {cwd = Just d}) ""
    case ec of
      ExitFailure _ -> return ([], o <> e)
      ExitSuccess -> do
        t <- readFile $ d </> "out" </> "index.main.appApproval.teal"
        let code = filter (\l -> not $ null l || "//" `isPrefixOf` l || "#" `isPrefixOf` l) $ lines t
        length code `seq` return (code, o <> e)

-- | One call of an API with these types, which answers with this.
api :: String -> String -> String -> String -> ([String], [String])
api dom rng vars ans =
  ( ["  const A = API({ f: Fun([" <> dom <> "], " <> rng <> ") });"]
  , [ "  D.publish();"
    , "  commit();"
    , "  const [[" <> vars <> "], k] = call(A.f);"
    , "  k(" <> ans <> ");"
    ]
  )

view :: String -> String -> String -> String -> ([String], [String])
view dom rng vars ans =
  ( ["  const V = View({ f: Fun([" <> dom <> "], " <> rng <> ") });"]
  , ["  D.publish();", "  V.f.set((" <> vars <> ") => " <> ans <> ");", "  commit();", "  D.publish();"]
  )

publish :: String -> ([String], [String])
publish x =
  ( ["  const E = Events({ E: [UInt] });"]
  , [ "  D.only(() => { const x = declassify(interact." <> x <> "); });"
    , "  D.publish(x);"
    , "  commit();"
    , "  D.publish();"
    , "  E.E(" <> (if x == "b" then "BytesDyn.length(x)" else "x == StringDyn('a') ? 1 : 2") <> ");"
    ]
  )

spec_algoDynType :: Spec
spec_algoDynType = do
  let refuses what (decls, steps) =
        it ("emits a contract that refuses everything for " <> what) $ do
          (code, said) <- approval [] decls steps
          said `shouldSatisfy` isInfixOf "it refuses everything"
          code `shouldBe` ["err"]
  refuses "an API that takes a BytesDyn" $ api "BytesDyn" "UInt" "b" "BytesDyn.length(b)"
  refuses "an API that takes a BytesDyn and more" $ api "BytesDyn, UInt" "UInt" "b, n" "BytesDyn.length(b) % 7 + n % 7"
  refuses "an API that takes a tuple with a BytesDyn" $ api "Tuple(UInt, BytesDyn)" "UInt" "t" "BytesDyn.length(t[1])"
  refuses "an API that returns a BytesDyn" $ api "Bytes(40)" "BytesDyn" "b" "BytesDyn(b)"
  refuses "a view that takes a BytesDyn" $ view "BytesDyn" "UInt" "b" "BytesDyn.length(b)"
  refuses "a view that returns a BytesDyn" $ view "Bytes(40)" "BytesDyn" "b" "BytesDyn(b)"
  refuses "a view that takes a StringDyn" $ view "StringDyn" "Bool" "s" "s == StringDyn('a')"
  refuses "a published BytesDyn" $ publish "b"
  refuses "a published StringDyn" $ publish "s"
  it "still supports a BytesDyn whose size is not needed" $ do
    let (decls, steps) = api "Bytes(40)" "Bytes(32)" "b" "sha256(BytesDyn(b))"
    (code, said) <- approval ["--algo-strict"] decls steps
    said `shouldSatisfy` isInfixOf "No failures!"
    code `shouldSatisfy` elem "sha256"
  it "refuses to compile with --algo-strict" $ do
    let (decls, steps) = api "BytesDyn" "UInt" "b" "BytesDyn.length(b)"
    (code, said) <- approval ["--algo-strict"] decls steps
    code `shouldBe` []
    said `shouldSatisfy` isInfixOf "RA0003"
