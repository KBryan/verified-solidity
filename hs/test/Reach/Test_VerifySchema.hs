{-# LANGUAGE OverloadedStrings #-}

-- | Checks reports against the published schema of @verify.json@.
--
-- This is not a general JSON Schema validator. It knows the few keywords that
-- the schema uses, and 'schemaProblems' refuses any other, so the schema cannot
-- say something that nobody checks.
module Reach.Test_VerifySchema
  ( checkReport
  , checkReportFile
  , spec_verifySchema
  )
where

import Control.Monad
import Data.Aeson
import qualified Data.Aeson.Key as K
import qualified Data.Aeson.KeyMap as KM
import Data.Char (isDigit)
import Data.List (isInfixOf, stripPrefix)
import qualified Data.Text as T
import System.FilePath
import System.IO.Temp
import System.IO.Unsafe (unsafePerformIO)
import System.Process
import Test.Hspec
import Text.Read (readMaybe)

schemaFile :: FilePath
schemaFile = "../docs/src/guide/verified-solidity/verify.schema.json"

-- | Read once.
{-# NOINLINE theSchema #-}
theSchema :: Value
theSchema = unsafePerformIO $ either fail return =<< eitherDecodeFileStrict schemaFile

-- | Fails, with each reason, unless this is a report as the schema has it.
checkReport :: Value -> IO ()
checkReport r = case violations theSchema r <> wrongCounts r of
  [] -> return ()
  ps -> fail $ unlines $ "verify.json does not match " <> schemaFile <> ":" : ps

-- | Every claim that is counted must be listed, with how it ended.
wrongCounts :: Value -> [String]
wrongCounts r =
  [ "/vr_obligations: " <> show n <> " are " <> st <> ", but " <> k <> " is " <> show (lookup k $ fields r)
  | (st, k) <- [("proved", "vr_succeeded"), ("failed", "vr_failed"), ("undecided", "vr_timedOut")]
  , let n = sum [c | o <- maybe [] (map fields . items) $ lookup "vr_obligations" r', lookup "status" o == Just (toJSON st), Just (Success c) <- [fromJSON <$> lookup "count" o]] :: Integer
  , lookup k r' /= Just (toJSON n)
  ]
  where
    r' = fields r

checkReportFile :: FilePath -> IO ()
checkReportFile f = checkReport =<< either fail return =<< eitherDecodeFileStrict f

fields :: Value -> [(String, Value)]
fields = \case
  Object o -> [(K.toString k, v) | (k, v) <- KM.toList o]
  _ -> []

items :: Value -> [Value]
items = \case
  Array a -> foldr (:) [] a
  _ -> []

strings :: Value -> [String]
strings v = [T.unpack s | String s <- items v]

types :: Value -> [String]
types = \case
  String s -> [T.unpack s]
  v -> strings v

hasType :: Value -> String -> Bool
hasType v t = case (t, v) of
  ("null", Null) -> True
  ("boolean", Bool _) -> True
  ("string", String _) -> True
  ("array", Array _) -> True
  ("object", Object _) -> True
  ("integer", Number _) -> case fromJSON v of
    Success (_ :: Integer) -> True
    Error _ -> False
  _ -> False

-- | The only form of `pattern` that is understood: a number of hexadecimal
-- digits, and nothing else.
hexPattern :: String -> Maybe Int
hexPattern p = do
  r <- stripPrefix "^[0-9a-f]{" p
  let (n, end) = span isDigit r
  guard $ end == "}$"
  readMaybe n

definition :: Value -> String -> Maybe Value
definition root r = do
  n <- stripPrefix "#/$defs/" r
  lookup n . fields =<< lookup "$defs" (fields root)

-- | What the schema has that is not checked here. This looks at all of it, also
-- at parts that no report uses.
schemaProblems :: Value -> [String]
schemaProblems root = go "" root
  where
    go at s = case s of
      Object _ -> concatMap (one at $ fields s) (fields s) <> undescribed at (fields s)
      _ -> [at <> ": not a schema"]
    undescribed at fs = [at <> ": no description" | Nothing <- [lookup "description" fs]]
    one at fs (k, v) =
      let bad = [at <> "/" <> k <> ": not supported: " <> show v]
          must c = if c then [] else bad
          every = concat [go (at <> "/" <> k <> "/" <> n) x | (n, x) <- fields v]
       in case (k, v) of
            ("$schema", _) -> must $ null at && v == "https://json-schema.org/draft/2020-12/schema"
            ("$id", String _) -> must $ null at
            ("title", String _) -> []
            ("description", String d) -> must $ not $ T.null d
            ("$defs", Object _) -> must (null at) <> every
            ("properties", Object _) -> every
            ("items", _) -> go (at <> "/items") v
            ("$ref", String r) -> must $ definition root (T.unpack r) /= Nothing
            ("const", _) -> []
            ("enum", Array _) -> must $ not $ null $ items v
            ("minimum", Number _) -> []
            ("pattern", String p) -> must $ hexPattern (T.unpack p) /= Nothing
            ("type", _) ->
              must $ not (null $ types v) && all (`elem` ["null", "boolean", "string", "array", "object", "integer"]) (types v)
            ("required", Array _) ->
              must $ length (strings v) == length (items v) && all (`elem` maybe [] (map fst . fields) (lookup "properties" fs)) (strings v)
            _ -> bad

-- | Where the value is not what the schema says. This is stricter than JSON
-- Schema in one way: a field that the schema does not list is an error. The
-- published schema allows it, because a later compiler can add one, but the
-- compiler that is tested here must not write a field without describing it.
violations :: Value -> Value -> [String]
violations root = go "" root
  where
    go at s v = concatMap (one at v) (fields s)
    one at v (k, x) =
      let bad why = [(if null at then "/" else at) <> ": " <> why <> ": " <> take 200 (show v)]
          must c why = if c then [] else bad why
       in case (k, x, v) of
            ("$ref", String r, _) -> maybe (bad "no such definition") (\d -> go at d v) $ definition root $ T.unpack r
            ("type", _, _) -> must (any (hasType v) $ types x) $ "is not of type " <> show (types x)
            ("const", _, _) -> must (v == x) $ "is not " <> show x
            ("enum", _, _) -> must (v `elem` items x) $ "is not one of " <> show (strings x)
            ("minimum", Number m, Number n) -> must (n >= m) $ "is less than " <> show m
            ("pattern", String p, String t) ->
              must (Just (T.length t) == hexPattern (T.unpack p) && T.all (`elem` ("0123456789abcdef" :: String)) t) $ "does not match " <> show p
            ("required", _, Object _) -> concat [bad $ "does not have " <> r | r <- strings x, r `notElem` map fst (fields v)]
            ("properties", _, Object _) ->
              concat
                [ maybe [at <> "/" <> n <> ": is not in the schema"] (\s -> go (at <> "/" <> n) s y) $ lookup n $ fields x
                | (n, y) <- fields v
                ]
            ("items", _, Array _) -> concat [go (at <> "/" <> show i) x y | (i, y) <- zip [0 :: Int ..] $ items v]
            -- Those for another type, those that only describe, and those that
            -- `schemaProblems` refuses
            _ -> []

-- | Change what is at a path of fields and indices.
inside :: [String] -> (Value -> Value) -> Value -> Value
inside [] f v = f v
inside (p : ps) f v = case v of
  Object o | Just x <- KM.lookup (K.fromString p) o -> Object $ KM.insert (K.fromString p) (inside ps f x) o
  Array _ | Just i <- readMaybe p, i < length (items v) -> toJSON [if i == j then inside ps f x else x | (j, x) <- zip [0 ..] $ items v]
  _ -> error $ "nothing at " <> p

set :: String -> Value -> Value -> Value
set k x = \case
  Object o -> Object $ KM.insert (K.fromString k) x o
  _ -> error "not an object"

unset :: String -> Value -> Value
unset k = \case
  Object o | KM.member (K.fromString k) o -> Object $ KM.delete (K.fromString k) o
  _ -> error $ "no field " <> k

-- | The report of a program that calls a companion contract.
companionReport :: [String] -> [String] -> IO Value
companionReport args body =
  withSystemTempDirectory "schema" $ \d -> do
    writeFile (d </> "C.sol") "pragma solidity ^0.8.0;\ncontract C { function f(uint256 x) external pure returns (uint256 y) { y = x; assert(y == x); } }\n"
    writeFile (d </> "index.rsh") $
      unlines $
        [ "'reach 0.1';"
        , "export const main = Reach.App(() => {"
        , "  setOptions({ connectors: [ETH] });"
        , "  const A = Participant('A', { x: UInt });"
        , "  init();"
        , "  A.only(() => { const x = declassify(interact.x); });"
        , "  A.publish(x);"
        , "  const c = new Contract(ContractCode({ ETH: 'C.sol:C' }), {})();"
        , "  const y = remote(c, { f: Fun([UInt], UInt) }).f(x);"
        ]
          <> body
          <> ["  commit();", "  exit();", "});"]
    void $ readCreateProcessWithExitCode ((proc "reachc" $ ["--disable-reporting", "--no-smt-cache", "-o", "out"] <> args <> ["index.rsh"]) {cwd = Just d}) ""
    either fail return =<< eitherDecodeFileStrict (d </> "out" </> "index.main.verify.json")

spec_verifySchema :: Spec
spec_verifySchema = describe "the schema of verify.json" $ do
  it "says nothing that is not checked, and describes every field" $
    schemaProblems theSchema `shouldBe` []
  it "refuses a schema that says something it cannot check" $ do
    let refuses f why = schemaProblems (f theSchema) `shouldSatisfy` any (why `isInfixOf`)
    let field = inside ["properties", "vr_inputs", "items"]
    refuses (field $ set "minProperties" (toJSON (3 :: Int))) "/minProperties: not supported"
    refuses (field $ set "type" "number") "/type: not supported"
    refuses (field $ set "required" $ toJSON ["pth" :: String]) "/required: not supported"
    refuses (field $ inside ["properties", "sha256"] $ set "$ref" "#/$defs/md5") "/$ref: not supported"
    refuses (inside ["$defs", "sha256"] $ set "pattern" "^.*$") "/pattern: not supported"
    refuses (field $ inside ["properties", "path"] $ unset "description") "/path: no description"
  it "matches a report that has everything, and refuses it with a mistake" $ do
    r <- companionReport ["--sol"] ["  assert(y >= 0);"]
    checkReport r
    let refuses f why = violations theSchema (f r) `shouldSatisfy` any (why `isInfixOf`)
    refuses (unset "vr_verified") "does not have vr_verified"
    refuses (set "vr_new" Null) "/vr_new: is not in the schema"
    refuses (inside ["vr_options"] $ set "new" Null) "/vr_options/new: is not in the schema"
    refuses (inside ["vr_inputs", "1"] $ unset "role") "/vr_inputs/1: does not have role"
    refuses (inside ["vr_inputs", "0", "role"] $ const "main") "/vr_inputs/0/role: is not one of"
    refuses (inside ["vr_inputs", "0", "sha256"] $ const "aa") "/vr_inputs/0/sha256: does not match"
    refuses (inside ["vr_outputs", "creationCode", "sha256"] $ const $ String $ T.replicate 64 "A") "/vr_outputs/creationCode/sha256: does not match"
    refuses (set "vr_schemaVersion" "2.0") "/vr_schemaVersion: is not"
    refuses (set "vr_verified" "true") "/vr_verified: is not of type"
    refuses (set "vr_failed" $ toJSON (-1 :: Int)) "/vr_failed: is less than"
    refuses (set "vr_failed" $ toJSON (0.5 :: Double)) "/vr_failed: is not of type"
    refuses (set "vr_inputs" Null) "/vr_inputs: is not of type"
    refuses (inside ["vr_solidity", "0", "smr_properties", "0", "spr_status"] $ const "ok") "/spr_status: is not one of"
    refuses (const $ toJSON [r]) "/: is not of type"
  it "notices a claim that is counted and not listed" $ do
    r <- companionReport ["--sol"] ["  assert(y >= 0);"]
    checkReport (set "vr_succeeded" (toJSON (1000 :: Int)) r) `shouldThrow` anyIOException
    checkReport (set "vr_obligations" (toJSON ([] :: [Value])) r) `shouldThrow` anyIOException
  it "matches the report of a program that fails, and of one without --sol" $ do
    bad <- companionReport ["--sol"] ["  assert(y == x);"]
    lookup "vr_verified" (fields bad) `shouldBe` Just (Bool False)
    checkReport bad
    plain <- companionReport ["--verify-report"] []
    lookup "vr_outputs" (fields plain) `shouldBe` Just Null
    checkReport plain
