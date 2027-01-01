{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE NoOverloadedStrings #-}

-- | Writes the syntax tree of the functions of a program as JSON, for the Lean
-- model: see @research/verum/formal/production-correspondence.md@.
--
-- It writes what the parser of the compiler made, constructor by constructor,
-- and gives nothing a meaning: numbers stay as they are written, names are not
-- looked up, and types are not checked. Whoever reads it has to do that. What
-- it does not know is written as @unsupported@, with its line, and never left
-- out. Like the interpreter it uses only the lexer and the parser.
module VerumSyntax
  ( syntax
  , syntaxHeader
  )
where

import qualified Data.Aeson as A
import qualified Data.Aeson.Key as K
import qualified Data.Aeson.Types as A
import Data.Maybe (isJust)
import Reach.Verum.Lexer (lexVerum)
import Reach.Verum.Parser (parseVerum)
import Reach.Verum.Syntax

-- | The functions at the top of the file and those of APIs, in the order of
-- the text.
syntax :: FilePath -> String -> Either String [A.Value]
syntax fp src = do
  m <- either (\e -> Left $ "line " <> show (ve_line e) <> ": " <> ve_msg e) return (lexVerum src >>= parseVerum fp)
  return $ concatMap top (m_items m)
  where
    top (Item p k) = case k of
      IFn _ f ps r b -> [function p f ps r b]
      IProtocol _ ds is _ ->
        let sigs = [((a, f), t) | DApi _ a _ fs _ <- ds, Field _ f _ t <- fs]
         in concatMap (inside sigs) is
      _ -> []

syntaxHeader :: FilePath -> A.Value
syntaxHeader fp = A.object ["format" .= "verum-syntax/1", "program" .= fp]

type Sigs = [((String, String), Type)]

function :: Pos -> String -> [Param] -> Maybe Type -> Body -> A.Value
function p f ps r b =
  A.object
    [ "kind" .= "fn"
    , "name" .= f
    , "line" .= p_line p
    , "params" .= map param ps
    , "result" .= fmap type_ r
    , "body" .= body b
    ]
  where
    param (Param _ x t) = A.toJSON [A.toJSON x, A.toJSON (fmap type_ t)]

-- | The functions of APIs in a step, and in the steps within it.
inside :: Sigs -> Item -> [A.Value]
inside sigs (Item p k) = case k of
  IPublish _ _ _ b -> within b
  IPays _ _ _ b -> within b
  ICall f xs cl kont b -> api sigs p f xs cl kont b : within b
  ILoop _ _ _ b -> within (Just b)
  IReduce _ _ _ hs t _ -> concatMap handler hs <> maybe [] (\(ReduceTimeout _ _ _ b) -> within b) t
  IFork hs _ _ -> concatMap handler hs
  IIf _ t e -> within (Just t) <> maybe [] (either (inside sigs) (within . Just)) e
  _ -> []
  where
    within = maybe [] (\(Block is _) -> concatMap (inside sigs) is)
    handler = \case
      Handler q f xs cl kont b t -> api sigs q f xs cl kont (Just b) : within (Just b) <> within t
      HCase _ _ _ _ _ _ _ b t -> within (Just b) <> within t

api :: Sigs -> Pos -> Expr -> [String] -> Clauses -> String -> Maybe Block -> A.Value
api sigs p f xs cl kont b =
  A.object
    [ "kind" .= "api"
    , "name" .= maybe "" (\(a, g) -> a <> "_" <> g) name
    , "line" .= p_line p
    , "names" .= xs
    , "type" .= fmap type_ (name >>= (`lookup` sigs))
    , "checking" .= fmap block (c_check cl)
    , "others" .= [c | (c, True) <- [("allowing", isJust (c_allow cl)), ("paying", isJust (c_pay cl)), ("within", isJust (c_within cl))]]
    , "continuation" .= kont
    , "body" .= fmap block b
    ]
  where
    name = case f of
      Expr _ (EDot (Expr _ (EName a)) g) -> Just (a, g)
      _ -> Nothing

(.=) :: A.ToJSON a => String -> a -> A.Pair
k .= v = K.fromString k A..= v

one :: A.ToJSON a => String -> a -> A.Value
one k v = A.object [k .= v]

unsupported :: Pos -> String -> A.Value
unsupported p what = one "unsupported" $ A.object ["line" .= p_line p, "what" .= what]

type_ :: Type -> A.Value
type_ (Type p t) = case t of
  TName n [] -> one "name" n
  TUnit -> one "unit" A.Null
  TFun as r -> one "fun" [A.toJSON (map type_ as), type_ r]
  TName n _ -> unsupported p ("the type " <> n <> "(...)")
  TRec _ -> unsupported p "a record type"
  TRefine {} -> unsupported p "a refinement type"
  TTuple _ -> unsupported p "a tuple type"

body :: Body -> A.Value
body = \case
  BodyExpr e -> one "expr" (expr e)
  BodyBlock b -> one "block" (block b)

block :: Block -> A.Value
block (Block is _) = A.toJSON (map item is)

item :: Item -> A.Value
item (Item p k) = case k of
  ILet _ (PName x) e -> one "let" [A.toJSON x, expr e]
  IExpr e -> one "expr" (expr e)
  INext e -> one "next" (expr e)
  IIf c t (Just e) -> one "if" [expr c, block t, either (A.toJSON . (: []) . item) block e]
  ILet {} -> unsupported p "a `let` with a pattern"
  IIf {} -> unsupported p "an `if` without an `else`"
  _ -> unsupported p "this step"

expr :: Expr -> A.Value
expr (Expr p k) = case k of
  EName x -> one "name" x
  ENum n -> one "number" n
  EStr s -> one "string" s
  EBool b -> one "bool" b
  EUnit -> one "unit" A.Null
  EBin o a b -> one "binary" [A.toJSON o, expr a, expr b]
  ENot a -> one "not" (expr a)
  ECall f as -> one "call" [expr f, A.toJSON (map arg as)]
  EDot a f -> one "member" [expr a, A.toJSON f]
  EIf c t e -> one "if" [expr c, block t, block e]
  ETuple _ -> unsupported p "a tuple"
  EArr _ -> unsupported p "an array"
  ERec _ -> unsupported p "a record"
  ECtorRec _ _ -> unsupported p "a constructor"
  EIndex _ _ -> unsupported p "an index"
  ELam _ _ -> unsupported p "a function without a name"
  EMatch {} -> unsupported p "a `match`"
  EPipe _ _ -> unsupported p "a pipeline"
  where
    arg = \case
      AExpr e -> expr e
      ASpread (Expr q _) -> unsupported q "a spread argument"
