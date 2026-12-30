module Reach.Test_JsStdlib
  ( spec_jsStdlib
  )
where

import Data.Char (isAlphaNum)
import Data.List (isInfixOf, isPrefixOf, nub, tails, (\\))
import System.Directory
import System.Exit
import System.FilePath
import System.IO.Temp
import System.Process
import Test.Hspec

-- | The names after `stdlib.` in some code.
stdlibNames :: String -> [String]
stdlibNames s =
  nub $ filter (not . null) [takeWhile isName $ drop (length pre) t | t <- tails s, pre `isPrefixOf` t]
  where
    pre = "stdlib."

isName :: Char -> Bool
isName c = isAlphaNum c || c == '_'

names :: String -> [String]
names s = case dropWhile (not . isName) s of
  [] -> []
  s' -> let (n, r) = span isName s' in n : names r

-- | The JavaScript of a program that exports this function.
compileExport :: String -> String -> IO String
compileExport ty body =
  withSystemTempDirectory "js-stdlib" $ \d -> do
    writeFile (d </> "index.rsh") $
      unlines
        [ "'reach 0.1';"
        , "export const f = is((x, n) => " <> body <> ", Fun([" <> ty <> ", " <> ty <> "], " <> ty <> "));"
        , "export const main = Reach.App(() => {"
        , "  setOptions({ connectors: [ETH] });"
        , "  const D = Participant('D', {});"
        , "  init();"
        , "  D.publish();"
        , "  commit();"
        , "});"
        ]
    let args = ["--disable-reporting", "--no-smt-cache", "-o", "out", "index.rsh"]
    (ec, o, e) <- readCreateProcessWithExitCode ((proc "reachc" args) {cwd = Just d}) ""
    case ec of
      ExitFailure _ -> fail $ o <> e
      ExitSuccess -> do
        js <- readFile $ d </> "out" </> "index.main.mjs"
        length js `seq` return js

spec_jsStdlib :: Spec
spec_jsStdlib = do
  it "uses only names that the JavaScript standard library has" $ do
    used <- stdlibNames <$> readFile "src/Reach/Backend/JS.hs"
    let dir = "../js/stdlib/ts"
    files <- filter ((== ".ts") . takeExtension) <$> listDirectory dir
    has <- concat <$> mapM (fmap names . readFile . (dir </>)) files
    length used `shouldSatisfy` (> 20)
    -- `Token_zero` only fills an array of tokens, before they are tracked.
    (used \\ has) \\ ["Token_zero"] `shouldBe` []
  let emits ty body call =
        it ("emits " <> call <> " for " <> body <> " on " <> ty) $ do
          js <- compileExport ty body
          js `shouldSatisfy` isInfixOf ("stdlib." <> call <> "(")
  emits "UInt" "x << n" "lsh"
  emits "UInt" "x >> n" "rsh"
  emits "UInt256" "x << n" "lsh256"
  emits "UInt256" "x >> n" "rsh256"
