module Reach.Test_AlgoSourceMap
  ( spec_algoSourceMap
  )
where

import Data.Aeson (eitherDecode)
import qualified Data.ByteString.Lazy.Char8 as LB
import Data.List (isInfixOf)
import qualified Data.Map.Strict as M
import Reach.Connector.ALGO_SourceMap
import Test.Hspec

-- The shape of `goal clerk compile -m` output, with the given mapping fields.
goalMap :: String -> LB.ByteString
goalMap fields =
  LB.pack $ "{\"version\":3,\"sources\":[\"a.teal\"],\"names\":[]" <> fields <> "}"

spec_algoSourceMap :: Spec
spec_algoSourceMap = do
  let decodes fields =
        case eitherDecode $ goalMap fields of
          Left e -> expectationFailure e
          Right sm ->
            interpSourceMap sm
              `shouldReturn` M.fromList [(0, 2), (1, 4), (2, 4), (3, 5)]
  it "reads the standard key, as goal 5.1.2 writes it" $
    decodes ",\"mappings\":\"A;E;;C\""
  it "reads the key of the first goal versions with source maps" $
    decodes ",\"mapping\":\"A;E;;C\""
  it "reads a map with both keys" $
    decodes ",\"mapping\":\"A;E;;C\",\"mappings\":\"A;E;;C\""
  it "names the standard key when there is neither" $
    case eitherDecode $ goalMap "" of
      Left e -> e `shouldSatisfy` isInfixOf "\"mappings\" not found"
      Right (SourceMapV3 _) -> expectationFailure "decoded a map without mappings"
