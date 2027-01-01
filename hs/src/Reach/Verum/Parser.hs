{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE NoOverloadedStrings #-}

-- | Parser for @.verum@, over the tokens of "Reach.Verum.Lexer". It follows
-- @hs/grammar/Verum.g4@ rule for rule, and refuses the constructs that are
-- not part of the language with an explanation.
module Reach.Verum.Parser
  ( parseVerum
  )
where

import Control.Monad
import Data.Char (isUpper)
import Data.List (intercalate)
import qualified Data.Set as S
import Reach.Verum.Lexer
import Reach.Verum.Syntax
import Text.Parsec hiding (State)
import Text.Parsec.Error (Message (..), errorMessages, showErrorMessages)
import Text.Parsec.Pos (newPos)

-- | Parser state: the constructors declared so far in this module (@C { f: e }@
-- is a constructor application only for these), and whether constructor
-- records are disallowed here. As in Rust, they are disallowed in the
-- condition of @if@, @while@ and @match@ and before a step's block, where a
-- @{@ opens a block; parentheses allow them again.
data PS = PS
  { ps_ctors :: S.Set String
  , ps_noRec :: Bool
  }

type P = Parsec [Tok] PS

noRec :: P a -> P a
noRec = withRec True

allowRec :: P a -> P a
allowRec = withRec False

withRec :: Bool -> P a -> P a
withRec b p = do
  old <- ps_noRec <$> getState
  modifyState $ \st -> st {ps_noRec = b}
  r <- p
  modifyState $ \st -> st {ps_noRec = old}
  return r

parseVerum :: FilePath -> [Tok] -> Either VerumError Module
parseVerum fp ts =
  case runParser (moduleP <* eofT) (PS S.empty False) fp ts of
    Right m -> Right m
    Left e -> Left $ fmtErr e
  where
    fmtErr e =
      let pos = errorPos e
          ms = case [m | m@(Message _) <- errorMessages e] of
            [] -> errorMessages e
            own -> own
          msg = showErrorMessages "or" "unknown parse error" "expecting" "unexpected" "end of input" ms
       in VerumError (sourceLine pos) (Just (sourceColumn pos)) $
            intercalate "; " (filter (not . null) (lines msg))

--- Token primitives

tokP :: (TokK -> Maybe a) -> P a
tokP f = tokenPrim showT nextPos (f . tok_k)
  where
    showT t = case tok_k t of
      TIdent s -> "name " <> show s
      TKw s -> "`" <> s <> "`"
      TNum s -> "number " <> s
      TStr s -> "string " <> show s
      TVersion s -> "version " <> s
      TSym s -> "`" <> s <> "`"
      TNL -> "end of line"
      TEOF -> "end of input"
    nextPos sp _ rest = case rest of
      t : _ -> setP sp (tok_pos t)
      [] -> sp

setP :: SourcePos -> Pos -> SourcePos
setP sp (Pos l c) = newPos (sourceName sp) l c

posP :: P Pos
posP = do
  sp <- getPosition
  return $ Pos (sourceLine sp) (sourceColumn sp)

sym :: String -> P ()
sym s = tokP (\case TSym x | x == s -> Just (); _ -> Nothing) <?> ("`" <> s <> "`")

kw :: String -> P ()
kw s = tokP (\case TKw x | x == s -> Just (); _ -> Nothing) <?> ("`" <> s <> "`")

-- | A contextual keyword: an identifier with a meaning in one position.
ckw :: String -> P ()
ckw s = tokP (\case TIdent x | x == s -> Just (); _ -> Nothing) <?> ("`" <> s <> "`")

nl :: P ()
nl = tokP (\case TNL -> Just (); _ -> Nothing) <?> "end of line"

eofT :: P ()
eofT = (skipMany sep *> tokP (\case TEOF -> Just (); _ -> Nothing)) <?> "end of input"

sep :: P ()
sep = nl <|> sym ";"

-- | Item separators: at least one between items, any number around them.
itemsP :: P a -> P [a]
itemsP p = skipMany sep *> (p `sepEndBy` skipMany1 sep)

-- | Fields, separated by commas or newlines.
fieldsP :: P a -> P [a]
fieldsP p = skipMany sepC *> (p `sepEndBy` skipMany1 sepC)
  where
    sepC = nl <|> sym ","

-- | The next token is a name (without consuming or checking it).
nameTok :: P ()
nameTok = tokP (\case TIdent _ -> Just (); _ -> Nothing)

-- | Any name but `_`, which is only a pattern or a parameter (as in
-- Verum.g4, where it is not an `ident`); those parsers try it first.
rawName :: P String
rawName = do
  p <- posP
  x <- tokP (\case TIdent x -> Just x; _ -> Nothing) <?> "name"
  when (x == "_") $
    refuse p "`_` is not a name: it ignores a value as a whole pattern (`let _ = e`, a `match` arm, a tuple element) or as a parameter, and cannot be read or name a field"
  return x

-- | A name that is not a JavaScript reserved word or a word the compiler
-- inserts itself.
name :: P String
name = do
  p <- posP
  x <- rawName
  checkName p x
  return x

checkName :: Pos -> String -> P ()
checkName p x =
  case reservedWhy x of
    Nothing -> return ()
    Just why -> refuse p why

reservedWhy :: String -> Maybe String
reservedWhy x
  | x `elem` ["commit", "exit", "init"] =
    Just $ "`" <> x <> "` is inserted by the compiler from the protocol's structure; do not write it"
  | x == "assume" =
    Just "`assume` is not part of Verum: write `check`, which the honest frontend enforces in `at` blocks and the contract enforces in consensus"
  | x == "unstrict" = Just "`unstrict` is not part of Verum"
  | x == "var" = Just "values are immutable: there is no `var`; thread state with `loop ... next`"
  | x == "setOptions" = Just "`setOptions` may only be written as a protocol declaration"
  | x == "fail" = Just "`fail` is not part of Verum: it is an `assume`; write `check`"
  | x `elem` ["call", "parallelReduce", "fork"] =
    Just $ "`" <> x <> "` is written with Verum's protocol syntax (`call A.f(...) as k { }`, `reduce`, `fork { on P publishes x { } }`), not called directly"
  | x == "Refine" = Just "write a refinement type as `{ x: T | condition }`"
  | x == "Fun" = Just "write a function type as `(T, U) -> R`"
  | x `elem` ["allowing", "paying", "within", "checking", "invariant", "as", "when", "then"] =
    Just $ "`" <> x <> "` is a clause keyword and may not be used as a name"
  | x `elem` jsReserved = Just $ "`" <> x <> "` is reserved and may not be used as a name"
  | otherwise = Nothing

-- | Members that would reach Reach's step builders or claims directly,
-- around the structure Verum checks.
memberWhy :: String -> Maybe String
memberWhy f
  | f `elem` ["assume", "fail", "setOptions", "unstrict"] =
    Just $ "`." <> f <> "` is not part of Verum"
  | f == "import" =
    Just "`.import` cannot be lowered: `import` is a JavaScript keyword that Reach does not accept after `.`"
  | f `elem` ["publish", "pay", "only", "timeout", "throwTimeout", "case", "api", "api_", "check"] =
    Just $ "`." <> f <> "` is a protocol step; write it with Verum's step syntax (`publishes`, `pays`, `at`, `within`, `checking`, `reduce`)"
  | otherwise = Nothing

str :: P String
str = tokP (\case TStr x -> Just x; _ -> Nothing) <?> "string"

refuse :: Pos -> String -> P a
-- The source name is kept: Parsec compares it too, and with another one a
-- refusal would lose to any parse error at the same line and column.
refuse p m = getPosition >>= \sp -> setPosition (setP sp p) >> fail m

--- Module

moduleP :: P Module
moduleP = do
  skipMany sep
  vp <- posP
  kw "verum" <|> fail "the first line must be `verum 0.1`"
  v <- tokP (\case TVersion x -> Just x; _ -> Nothing) <?> "version, as in `verum 0.1`"
  is <- option [] (skipMany1 sep *> itemsP topItem)
  return $ Module vp v is

topItem :: P Item
topItem = do
  p <- posP
  choice
    [ kw "import" *> importP p
    , kw "pub" *> pubItem p
    , Item p <$> letP False
    , Item p <$> fnP False
    , Item p <$> typeP False
    , Item p <$> interfaceP False
    , Item p <$> protocolP
    , exprItem p
    ]
  where
    pubItem p =
      Item p <$> (letP True <|> fnP True <|> typeP True <|> interfaceP True)
        <|> fail "`pub` must be followed by `let`, `fn`, `type` or `interface`"

importP :: Pos -> P Item
importP p = do
  s <- str
  Item p
    <$> ((IImportAs s <$> (ckw "as" *> name))
           <|> (IImportList s <$> between (sym "(") (sym ")") (name `sepBy1` sym ",")))

letP :: Bool -> P ItemK
letP ex = do
  kw "let"
  pt <- patP
  sym "=" <?> "`=`"
  ILet ex pt <$> expr

patP :: P Pat
patP =
  (PWild <$ wild)
    <|> (PName <$> name)
    <|> (PRec <$> between (sym "{") (sym "}") (fieldsP name))
    <|> do
      ps <- between (sym "(") (sym ")") (patP `sepBy` sym ",")
      return $ case ps of
        [x] -> x
        _ -> PTuple ps
  where
    wild = tokP (\case TIdent "_" -> Just (); _ -> Nothing)

fnP :: Bool -> P ItemK
fnP ex = do
  try (kw "fn" *> lookAhead (tokP (\case TIdent _ -> Just (); _ -> Nothing)))
  f <- name
  ps <- paramsP
  r <- optionMaybe (sym "->" *> typeP')
  b <- (sym "=" *> (BodyExpr <$> expr)) <|> (BodyBlock <$> blockP) <?> "`=` or `{`"
  return $ IFn ex f ps r b

paramsP :: P [Param]
paramsP = between (sym "(") (sym ")") (param `sepBy` sym ",")
  where
    param = do
      p <- posP
      -- `_` ignores an argument, as in `fn(_) => 0`
      x <- ("_" <$ tokP (\case TIdent "_" -> Just (); _ -> Nothing)) <|> name
      Param p x <$> optionMaybe (sym ":" *> typeP')

blockP :: P Block
blockP = do
  sym "{"
  is <- allowRec (itemsP blockItem)
  p <- posP
  sym "}" <?> "`}`"
  return $ Block is p

--- Types

typeP :: Bool -> P ItemK
typeP ex = do
  kw "type"
  t <- name
  sym "="
  d <- dataP <|> (TDAlias <$> typeP')
  return $ IType ex t d
  where
    dataP = do
      lead <- option False (True <$ sym "|")
      vs <- case lead of
        True -> variant `sepBy1` sym "|"
        False -> try $ do
          v <- variant
          sym "|"
          (v :) <$> variant `sepBy1` sym "|"
      forM_ vs $ \(_, c, _) ->
        modifyState (\st -> st {ps_ctors = S.insert c (ps_ctors st)})
      return $ TDData vs
    variant = do
      p <- posP
      c <- name
      pl <-
        (PlRec <$> between (sym "{") (sym "}") (fieldsP tfield))
          <|> (PType <$> between (sym "(") (sym ")") typeP')
          <|> return PNone
      return (p, c, pl)

-- | Built-in type constructors, the only names applied to arguments in a type,
-- so that no user code runs while a type is evaluated.
typeCtors :: [String]
typeCtors = ["Array", "Bytes", "Data", "Either", "Maybe", "Object", "Struct", "Tuple"]

tfield :: P (String, Type)
tfield = (,) <$> name <* sym ":" <*> typeP'

typeP' :: P Type
typeP' = do
  p <- posP
  Type p
    <$> choice
      [ try (sym "(" *> sym ")") *> option TUnit (TFun [] <$> (sym "->" *> typeP'))
      , do
          ts <- between (sym "(") (sym ")") (typeP' `sepBy1` sym ",")
          (TFun ts <$> (sym "->" *> typeP')) <|> return (tuple ts)
      , between (sym "{") (sym "}") recOrRefine
      , do
          q <- posP
          n <- dotted
          as <- option [] (between (sym "(") (sym ")") (targ `sepBy1` sym ","))
          unless (null as || n `elem` typeCtors) $
            refuse q $ "`" <> n <> "` is not a type constructor: only built-in types take arguments in a type (" <> intercalate ", " typeCtors <> ")"
          return $ TName n as
      ]
  where
    tuple = \case
      [Type _ t] -> t
      ts -> TTuple ts
    dotted = intercalate "." <$> (name `sepBy1` sym ".")
    targ = (TANum <$> tokP (\case TNum x -> Just x; _ -> Nothing)) <|> (TAType <$> typeP')
    recOrRefine = do
      skipMany nl
      x <- name
      sym ":"
      t <- typeP'
      (TRefine x t <$> (sym "|" *> expr <* skipMany nl))
        <|> do
          rest <- option [] (skipMany1 (nl <|> sym ",") *> fieldsP tfield)
          return $ TRec ((x, t) : rest)

interfaceP :: Bool -> P ItemK
interfaceP ex = do
  kw "interface"
  n <- name
  (fs, p) <- fieldBlock
  return $ IInterface ex n fs p

fieldBlock :: P ([Field], Pos)
fieldBlock = do
  sym "{"
  fs <- fieldsP field
  p <- posP
  sym "}"
  return (fs, p)
  where
    field = do
      p <- posP
      (FInclude p <$> (sym ".." *> expr)) <|> (Field p <$> name <*> optionMaybe (ckw "as" *> ((,) <$> posP <*> str)) <* sym ":" <*> typeP')

--- Protocols

protocolP :: P ItemK
protocolP = do
  kw "protocol"
  n <- name
  sym "{"
  skipMany sep
  -- As in Verum.g4: declarations, then steps, each separated from the next
  -- by a newline or `;`.
  ds <- option [] $ (:) <$> declP <*> many (try (skipMany1 sep *> lookAhead declStart) *> declP)
  ss <- if null ds then itemsP blockItem else (skipMany1 sep *> itemsP blockItem) <|> return []
  p <- posP
  sym "}" <?> "`}`"
  return $ IProtocol n ds ss p
  where
    declStart =
      choice
        [ kw "participant"
        , kw "api"
        , try ((ckw "view" <|> ckw "events") *> name *> sym "{")
        , try (ckw "setOptions" *> sym "(")
        ]
    declP = do
      p <- posP
      choice
        [ kw "participant" *> (named >>= \(n, fs, cp) -> return (DParticipant p n fs cp))
        , kw "api" *> do
            n <- name
            who <- optionMaybe (ckw "by" *> ((,) <$> posP <*> name))
            (fs, cp) <- fieldBlock
            return $ DApi p n who fs cp
        , try (ckw "view" *> lookAhead (name *> sym "{")) *> (named >>= \(n, fs, cp) -> return (DView p n fs cp))
        , try (ckw "events" *> lookAhead (name *> sym "{")) *> do
            n <- name
            sym "{"
            es <- fieldsP $ do
              q <- posP
              e <- name
              ts <- between (sym "(") (sym ")") (typeP' `sepBy` sym ",")
              return (q, e, ts)
            cp <- posP
            sym "}"
            return $ DEvents p n es cp
        , try (ckw "setOptions" *> lookAhead (sym "(")) *> do
            q <- posP
            as <- argsP
            return $ DOptions p (Expr p (ECall (Expr q (EName "setOptions")) as))
        ]
    named = do
      n <- name
      (fs, cp) <- fieldBlock
      return (n, fs, cp)

-- | An item of any block: a function body, an @at@ block, a consensus block,
-- a protocol's steps. Which items are allowed where is checked by the
-- lowering, which knows the mode.
blockItem :: P Item
blockItem = do
  p <- posP
  choice
    [ Item p <$> letP False
    , Item p <$> fnP False
    , ifItem p
    , kw "transfer" *> (Item p <$> (ITransfer <$> expr <* ckw "to" <*> expr))
    , kw "next" *> (Item p . INext <$> expr)
    , kw "loop" *> (Item p <$> loopP)
    , kw "reduce" *> (Item p <$> reduceP)
    , (kw "participant" <|> kw "api" <|> try ((ckw "view" <|> ckw "events") *> lookAhead (name *> sym "{")))
        *> refuse p "declarations (`participant`, `api`, `view`, `events`, `setOptions`) must come before the first step of a protocol"
    , -- As in Verum.g4: `at`, `call` and `delete` start a step only before a
      -- name (`at A`, `call A.f(...)`, `delete m[k]`), `each` only before `[`;
      -- otherwise the word is a name. Their operand is a name or a list with
      -- members, calls and indexes, not a wider expression.
      try (ckw "at" *> lookAhead nameTok) *> (Item p <$> (IAt <$> noRec postfixE <*> blockP))
    , try (ckw "each" *> lookAhead (sym "[")) *> (Item p <$> (IEach <$> noRec postfixE <*> blockP))
    , try (ckw "call" *> lookAhead nameTok) *> (Item p <$> callP)
    , try (ckw "fork" *> lookAhead (sym "{")) *> (Item p <$> forkP)
    , try (ckw "delete" *> lookAhead nameTok) *> (Item p <$> delP p)
    , exprItem p
    ]

ifItem :: Pos -> P Item
ifItem p = do
  kw "if"
  c <- noRec expr
  t <- blockP
  e <- optionMaybe $ do
    kw "else"
    q <- posP
    (Left <$> ifItem q) <|> (Right <$> blockP)
  return $ Item p $ IIf c t e

delP :: Pos -> P ItemK
delP _ = do
  e <- noRec postfixE
  -- Refused where the expression ends: an error at an earlier position would
  -- lose to the expression parser's "expecting" message.
  q <- posP
  case e of
    Expr _ (EIndex m k) -> return $ IMapDel m k
    _ -> refuse q "`delete` takes a map entry, as in `delete m[k]`"

exprItem :: Pos -> P Item
exprItem p = do
  e <- expr
  Item p
    <$> choice
      [ kw "publishes" *> publishRest e
      , kw "pays" *> (payRest e)
      , sym "=" *> assign e
      , return (IExpr e)
      ]
  where
    publishRest who = do
      as <- publishNames
      cl <- clausesP True
      IPublish who as cl <$> optionMaybe blockP
    payRest who = do
      amt <- noRec expr
      cl <- clausesP False
      IPays who amt cl <$> optionMaybe blockP
    assign = \case
      Expr _ (EIndex m k) -> IMapSet m k <$> expr
      -- a view's field; the lowering checks that it is a view
      Expr _ (EDot (Expr vp (EName v)) f) -> IViewSet vp v f <$> expr
      _ -> refuse p "values are immutable: a name cannot be reassigned; thread state with `loop ... next`"

clausesP :: Bool -> P Clauses
clausesP allowPay = do
  q <- posP
  forbidden <- optionMaybe (ckw "allowing")
  forM_ forbidden $ \_ ->
    refuse q "`allowing` says who may call an `api`, on `call A.f(...)` or `on api A.f(...)`; here only the participant can act"
  ch <- optionMaybe (ckw "checking" *> blockP)
  pay <- case allowPay of
    True -> optionMaybe (ckw "paying" *> noRec expr)
    False -> return Nothing
  w <- optionMaybe $ do
    ckw "within"
    t <- noRec expr
    kw "else"
    h <- (ElseBlock <$> blockP) <|> (ElseExpr <$> noRec expr)
    return (t, h)
  return $ Clauses Nothing ch pay w

-- | The clauses of a `call` or an `on api` case, which may say who may call.
apiClausesP :: P Clauses
apiClausesP = do
  al <- optionMaybe (ckw "allowing" *> noRec expr)
  cl <- clausesP True
  return $ cl {c_allow = al}

callP :: P ItemK
callP = do
  f <- apiFun
  ps <- between (sym "(") (sym ")") (name `sepBy` sym ",")
  cl <- apiClausesP
  ckw "as"
  k <- name
  ICall f ps cl k <$> optionMaybe blockP

-- | @A.f@: an API function, as in @call A.f(...)@ and @on api A.f(...)@.
apiFun :: P Expr
apiFun = do
  p <- posP
  a <- name
  sym "."
  q <- posP
  f <- rawName
  return $ Expr q (EDot (Expr p (EName a)) f)

stateP :: P [(String, Expr)]
stateP = between (sym "(") (sym ")") (st `sepBy` sym ",")
  where
    st = (,) <$> name <* sym "=" <*> expr

invariantsP :: P [[Expr]]
invariantsP = many1 (ckw "invariant" *> (expr `sepBy1` sym ","))

loopP :: P ItemK
loopP = do
  st <- stateP
  when (null st) $ fail "a loop needs state, as in `loop (i = 0)`"
  is <- invariantsP
  ckw "while"
  c <- noRec expr
  ILoop st is c <$> blockP

reduceP :: P ItemK
reduceP = do
  st <- stateP
  is <- invariantsP
  ckw "while"
  c <- noRec expr
  sym "{"
  hs <- itemsP handlerP
  -- A line starting with `within` continues the one before, so the time
  -- limit follows the last case without a separator.
  tmo <- optionMaybe timeoutP
  skipMany sep
  p <- posP
  sym "}"
  return $ IReduce st is c hs tmo p
  where
    timeoutP = do
      p <- posP
      ckw "within"
      t <- noRec expr
      kw "else"
      who <- noRec expr
      kw "publishes" <|> fail "a `reduce` time limit is `within t else P publishes ()`, optionally followed by `{ ...; next s }`"
      sym "(" *> sym ")" <|> fail "the participant that ends a `reduce` on time publishes nothing: `publishes ()`"
      ReduceTimeout p t who <$> optionMaybe blockP

-- | @fork { cases; within t else h }@: a race between the cases, once.
forkP :: P ItemK
forkP = do
  sym "{"
  hs <- itemsP handlerP
  tmo <- optionMaybe $ do
    p <- posP
    ckw "within"
    t <- noRec expr
    kw "else"
    h <- (ElseBlock <$> blockP) <|> (ElseExpr <$> noRec expr)
    return (p, t, h)
  skipMany sep
  cp <- posP
  sym "}"
  return $ IFork hs tmo cp

-- | A case of a @reduce@ or a @fork@.
handlerP :: P Handler
handlerP = do
  p <- posP
  ckw "on"
  apiCase p <|> partCase p
  where
    apiCase p = do
      kw "api"
      f <- apiFun
      ps <- between (sym "(") (sym ")") (name `sepBy` sym ",")
      cl <- apiClausesP
      ckw "as"
      k <- name
      Handler p f ps cl k <$> blockP <*> thenP
    partCase p = do
      who <- noRec expr
      loc <- optionMaybe blockP
      pp <- posP
      kw "publishes" <|> fail "a case is `on api A.f(args) as k { ... }` or `on P { ... } publishes x { ... }`"
      as <- publishNames
      w <- optionMaybe (ckw "when" *> noRec expr)
      cl <- clausesP True
      HCase p who loc pp as w cl <$> blockP <*> thenP
    thenP = optionMaybe (ckw "then" *> blockP)

publishNames :: P [String]
publishNames =
  between (sym "(") (sym ")") (name `sepBy` sym ",")
    <|> ((: []) <$> name)

--- Expressions

expr :: P Expr
expr = lambda <|> pipeE <?> "expression"

lambda :: P Expr
lambda = do
  p <- posP
  try (kw "fn" *> lookAhead (sym "("))
  ps <- paramsP
  b <- (BodyBlock <$> blockP) <|> (sym "=>" *> body)
  return $ Expr p (ELam ps b)

-- | After @=>@, a @{@ opens a block; a record result is written @({ ... })@.
body :: P Body
body = (BodyBlock <$> blockP) <|> (BodyExpr <$> expr)

binary :: P (Expr -> Expr -> Expr) -> P Expr -> P Expr
binary o e = e `chainl1` o

opAt :: String -> P () -> P (Expr -> Expr -> Expr)
opAt js t = do
  t
  return $ \a@(Expr p _) b -> Expr p (EBin js a b)

pipeE :: P Expr
pipeE = do
  a <- orE
  rest <- many (sym "|>" *> orE)
  return $ foldl (\x@(Expr p _) f -> Expr p (EPipe x f)) a rest

orE, andE, notE, cmpE, addE, mulE, unaryE, postfixE :: P Expr
orE = binary (opAt "||" (kw "or")) andE
andE = binary (opAt "&&" (kw "and")) notE
notE = do
  p <- posP
  (kw "not" *> (Expr p . ENot <$> notE)) <|> cmpE
cmpE = do
  a <- addE
  m <- optionMaybe ((,) <$> posP <*> cmpOp)
  case m of
    Nothing -> return a
    Just (_, o) -> do
      b <- addE
      q <- posP
      optional (cmpOp *> refuse q "comparisons do not chain: write `a < b and b < c`")
      return $ Expr (exprPos a) (EBin o a b)
  where
    cmpOp = choice [o <$ sym o | o <- ["==", "!=", "<=", ">=", "<", ">"]]
addE = binary (choice [opAt o (sym o) | o <- ["+", "-"]]) mulE
mulE = binary (choice [opAt o (sym o) | o <- ["*", "/", "%"]]) unaryE
unaryE = do
  p <- posP
  (sym "-" *> refuse p "unary minus is not part of Verum: numbers are unsigned") <|> postfixE
postfixE = do
  a <- atom
  ps <- many post
  return $ foldl (\x f -> f x) a ps
  where
    post =
      choice
        [ do
            p <- posP
            sym "."
            q <- posP
            f <- rawName
            forM_ (memberWhy f) (refuse q)
            return $ \x -> Expr p (EDot x f)
        , do
            p <- posP
            as <- argsP
            return $ \x -> Expr p (ECall x as)
        , do
            p <- posP
            i <- between (sym "[") (sym "]") (allowRec expr)
            return $ \x -> Expr p (EIndex x i)
        ]

exprPos :: Expr -> Pos
exprPos (Expr p _) = p

argsP :: P [Arg]
argsP = between (sym "(") (sym ")") (allowRec arg `sepEndBy` sym ",")

arg :: P Arg
arg = (ASpread <$> (sym ".." *> expr)) <|> (AExpr <$> expr)

atom :: P Expr
atom = do
  p <- posP
  Expr p
    <$> choice
      [ ENum <$> tokP (\case TNum x -> Just x; _ -> Nothing)
      , EStr <$> str
      , EBool True <$ kw "true"
      , EBool False <$ kw "false"
      , try (sym "(" *> sym ")") *> return EUnit
      , do
          es <- between (sym "(") (sym ")") (allowRec expr `sepEndBy1` sym ",")
          return $ case es of
            [Expr _ e] -> e
            _ -> ETuple es
      , EArr <$> between (sym "[") (sym "]") (allowRec arg `sepEndBy` sym ",")
      , ERec <$> recP
      , kw "if" *> ifE
      , kw "match" *> matchE
      , nameOrCtor
      ]
  where
    nameOrCtor = do
      q <- posP
      x <- rawName
      PS ctors nr <- getState
      case S.member x ctors of
        True | not nr -> (ECtorRec x <$> recP) <|> return (EName x)
        True -> return (EName x)
        False -> checkName q x >> return (EName x)
    ifE = do
      c <- noRec expr
      t <- blockP
      kw "else" <|> fail "an `if` expression needs an `else`"
      q <- posP
      e <-
        blockP <|> do
          kw "if"
          x <- ifE
          return $ Block [Item q (IExpr (Expr q x))] q
      return $ EIf c t e
    matchE = do
      e <- noRec expr
      sym "{"
      as <- fieldsP arm
      cp <- posP
      sym "}"
      return $ EMatch e as cp
    arm = do
      p <- posP
      pt <- mpat True
      g <- optionMaybe (kw "if" *> expr)
      sym "=>"
      Arm p pt g <$> body
    wild = MWild <$ tokP (\case TIdent "_" -> Just (); _ -> Nothing)
    -- A capitalised name is a constructor and any other name binds. At the
    -- top of an arm a lowercase name with a payload is still a constructor,
    -- for a type imported from an `.rsh` module.
    mpat top =
      wild
        <|> litP
        <|> tupleP
        <|> do
          q <- posP
          c <- name
          hasPay <- option False (True <$ lookAhead (sym "(" <|> sym "{"))
          let ctor = isUpper (head c) || (top && hasPay)
          case ctor of
            True -> MCtor c <$> payload
            False -> do
              nxt <- optionMaybe (lookAhead (sym "(" <|> sym "{"))
              forM_ nxt $ \_ ->
                refuse q ("`" <> c <> "` binds a value here, so it takes no payload: constructor names start with a capital letter")
              return $ MVar c
    litP = do
      q <- posP
      choice
        [ MLit q . LNum <$> tokP (\case TNum x -> Just x; _ -> Nothing)
        , MLit q (LBool True) <$ kw "true"
        , MLit q (LBool False) <$ kw "false"
        , str *> refuse q "string patterns are not supported: compare in a guard instead, as in `s if s == \"...\" => ...`"
        ]
    tupleP = do
      ps <- between (sym "(") (sym ")") (mpat False `sepBy1` sym ",")
      return $ case ps of
        [x] -> x
        _ -> MTuple ps
    payload =
      choice
        [ MPOne <$> between (sym "(") (sym ")") (mpat False)
        , MPRec <$> between (sym "{") (sym "}") (fieldsP fpat)
        , return MPNone
        ]
    fpat = do
      k <- name
      (sym ":" *> ((,) k <$> mpat False)) <|> return (k, MVar k)

recP :: P [RField]
recP = between (sym "{") (sym "}") (allowRec (fieldsP rfield))
  where
    rfield =
      (RSpread <$> (sym ".." *> expr))
        <|> do
          k <- name
          (RKV k <$> (sym ":" *> expr)) <|> return (RShort k)
