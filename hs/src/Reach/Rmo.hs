{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE NoOverloadedStrings #-}

-- | @.rmo@: a Python/Mojo-flavoured surface syntax for Reach.
--
-- An @.rmo@ file is lowered to @.rsh@ (JavaScript) source text, which then
-- goes through the ordinary parser, evaluator, verifier and backends. Nothing
-- after this module knows the program was written in @.rmo@.
--
-- Lowering is line-preserving: the JavaScript for a statement that starts on
-- line N of the @.rmo@ file is emitted on line N of the output, so every
-- compiler error and verification failure reports the right line in the
-- @.rmo@ source (columns may differ).
--
-- Grammar (EBNF; NEWLINE/INDENT/DEDENT come from the layout pass):
--
-- > file        = header NEWLINE { stmt }
-- > header      = "reach" VERSION                       -- 'reach 0.1';
-- > stmt        = simple NEWLINE | compound
-- > simple      = "from" STRING "import" NAME {"," NAME}  -- import { a, b } from "...";
-- >             | "import" STRING "as" NAME              -- import * as X from "...";
-- >             | ["export"] "let" pattern "=" exprlist  -- const p = e;
-- >             | "var" pattern "=" exprlist             -- var p = e;
-- >             | NAME {"," NAME} "=" exprlist           -- x = e;  [a, b] = [e1, e2];
-- >             | postfix "[" expr "]" "=" expr          -- m[k] = v;
-- >             | "del" postfix "[" expr "]"             -- delete m[k];
-- >             | "return" [exprlist] | "continue" | "pass"
-- >             | expr                                   -- e;
-- > compound    = ["export"] "fn" NAME "(" [NAME {"," NAME}] ")" ":" block
-- >                                                      -- const f = (a, b) => { ... };
-- >             | "app" NAME ":" block                   -- export const main = Reach.App(() => { ... });
-- >             | "participant" NAME ":" fields          -- const A = Participant("A", { ... });
-- >             | ["export"] "interface" NAME ":" fields -- const I = { ... };
-- >             | "only" expr ":" block                  -- A.only(() => { ... });
-- >             | "each" expr ":" block                  -- each([A, B], () => { ... });
-- >             | "if" expr ":" block {"elif" expr ":" block} ["else" ":" block]
-- >             | "while" expr ":" block
-- > block       = NEWLINE INDENT stmt {stmt} DEDENT
-- > fields      = NEWLINE INDENT field {field} DEDENT
-- > field       = NAME ":" expr NEWLINE                  -- name: Type,
-- >             | "include" expr NEWLINE                 -- ...Base,
-- >             | "pass" NEWLINE
-- > pattern     = pat1 {"," pat1}                       -- more than one: an array pattern
-- > pat1        = NAME | "[" [pat1 {"," pat1}] "]" | "{" NAME {"," NAME} "}"
-- > exprlist    = expr {"," expr}                        -- more than one: a tuple
-- >
-- > expr        = "lambda" [NAME {"," NAME}] ":" expr     -- (a, b) => e
-- >             | ternary
-- > ternary     = or ["if" or "else" expr]               -- c ? t : f
-- > or          = and {"or" and}                         -- ||
-- > and         = not {"and" not}                        -- &&
-- > not         = "not" not | comparison                 -- !
-- > comparison  = bitor [cmpop bitor]                    -- chains are rejected
-- > cmpop       = "==" | "!=" | "<" | "<=" | ">" | ">="
-- > bitor       = bitxor {"|" bitxor}
-- > bitxor      = bitand {"^" bitand}
-- > bitand      = shift {"&" shift}
-- > shift       = arith {("<<" | ">>") arith}
-- > arith       = term {("+" | "-") term}
-- > term        = unary {("*" | "//" | "%") unary}       -- "//" lowers to "/"
-- > unary       = "-" unary | postfix
-- > postfix     = atom {"." NAME | "(" [items] ")" | "[" expr "]"}
-- > atom        = NUMBER | STRING | "True" | "False" | "None" | NAME
-- >             | "new" NAME {"." NAME} "(" [items] ")"   -- new Map(UInt)
-- >             | "fn" "(" [NAME {"," NAME}] ")" ":" LAMBDA-BODY
-- >                                                      -- (a, b) => { ... }
-- >             | "(" ")" | "(" expr ")" | "(" item "," [items] ")"   -- tuples lower to arrays
-- >             | "[" [items] "]" | "{" [fields] "}"
-- > items       = item {"," item} [","]
-- > item        = "..." expr | expr
-- > objfields   = objfield {"," objfield} [","]
-- > objfield    = "..." expr | (NAME | STRING) ":" expr | NAME
--
-- Block lambdas: @fn(args):@ may only end a physical line. Its body is the
-- following lines indented deeper than that line; the enclosing expression
-- resumes on the first line that is not (closing brackets, @, fn(...):@,
-- @.method(...)@). Bodies nest, and work inside brackets:
--
-- > .api_(A.iWillGo, fn():
-- >     check(not RSVPs.member(this), "not yet")
-- >     return [price, fn(k):
-- >         k(True)
-- >         return [keepGoing, howMany + 1]
-- >     ]
-- > )
--
-- Lexical rules: indentation is spaces only; @#@ starts a comment; a line
-- continues while a bracket is open, when it ends in @\\@, or when the next
-- line starts with @.name@ (method chains); numbers are
-- integers (decimal or hex, @_@ separators allowed); strings use @'@ or @"@
-- with the escapes @\\\\ \\' \\" \\n \\t@.
--
-- Rejected on purpose, so that nothing lowers to something that means
-- something else: @/@ (use @//@, UInt division truncates), @**@, float
-- literals, chained comparisons, augmented assignment, type annotations on
-- parameters, keyword arguments, and inline block bodies (@if c: x@).
module Reach.Rmo
  ( RmoError (..)
  , isRmoPath
  , lowerRmo
  )
where

import Control.Monad
import Control.Monad.State.Strict
import Data.Char (isAlpha, isAlphaNum, isSpace)
import qualified Data.IntMap.Strict as IM
import Data.List (intercalate, intersperse, isSuffixOf, stripPrefix)
import Data.Maybe (isJust)
import Text.Parsec hiding (State)
import Text.Parsec.Error (Message (..), errorMessages, showErrorMessages)
import Text.Parsec.Pos (newPos)
import Text.Parsec.String (Parser)

-- | A syntax error, at a line and (when known) column of the @.rmo@ file.
data RmoError = RmoError
  { re_line :: Int
  , re_col :: Maybe Int
  , re_msg :: String
  }

type Err = RmoError

isRmoPath :: FilePath -> Bool
isRmoPath = (".rmo" `isSuffixOf`)

-- | Lower an @.rmo@ program to @.rsh@ source text with the same line count.
lowerRmo :: FilePath -> String -> Either Err String
lowerRmo fp src = do
  ls <- logicalLines fp (zip [1 ..] (lines src))
  ns <- forest fp 0 ls
  case ns of
    [] -> Left $ loc fp 1 "empty file: the first statement must be `reach 0.1`"
    Node l _ : _ -> do
      s <- parseStmt fp l
      case s of
        SHeader _ -> return ()
        _ -> Left $ loc fp (ll_line l) "the first statement must be `reach 0.1`"
  out <- os_lines <$> execStateT (lowerStmts True ns) (OS fp IM.empty 1 [])
  let n = max 1 (length (lines src))
  return $ unlines [IM.findWithDefault "" i out | i <- [1 .. n]]

loc :: FilePath -> Int -> String -> Err
loc _ n msg = RmoError n Nothing msg

--- Layout: physical lines -> logical lines -> indentation tree

type Phys = (Int, String)

data LLine = LLine
  { ll_line :: Int -- first physical line
  , ll_end :: Int -- last physical line, including continuations and lambda bodies
  , ll_indent :: Int
  , ll_text :: String -- comments stripped, continuations joined, lambda bodies replaced by markers
  , ll_lams :: [Lam] -- the bodies the markers refer to, by index
  }

-- | The body of a block lambda, @fn(args):@ at the end of a physical line.
data Lam = Lam
  { lam_body :: [Node]
  , lam_resume :: Maybe (Int, Int) -- line and indent where the enclosing expression continues
  }

data Scan = Scan
  { sc_text :: String
  , sc_depth :: Int
  , sc_backslash :: Bool
  }

-- | Strip the comment from one physical line and track bracket depth.
scanPhys :: FilePath -> Int -> Int -> String -> Either Err Scan
scanPhys fp ln depth0 = go depth0 []
  where
    bad msg = Left $ loc fp ln msg
    done d acc bs = Right $ Scan (reverse acc) d bs
    go d acc = \case
      [] -> done d acc False
      '#' : _ -> done d acc False
      '\\' : rest | all (== ' ') rest -> done d acc True
      c : rest
        | c == '"' || c == '\'' -> str c d (c : acc) rest
        | c `elem` "([{" -> go (d + 1) (c : acc) rest
        | c `elem` ")]}" ->
          if d == 0
            then bad $ "unmatched '" <> [c] <> "'"
            else go (d - 1) (c : acc) rest
        | c == '\t' -> bad "tabs are not allowed; use spaces"
        | otherwise -> go d (c : acc) rest
    str q d acc = \case
      [] -> bad "unterminated string literal"
      '\\' : c : rest -> str q d (c : '\\' : acc) rest
      c : rest
        | c == q -> go d (c : acc) rest
        | otherwise -> str q d (c : acc) rest

indentOf :: String -> Int
indentOf = length . takeWhile (== ' ')

-- | Blank or comment-only.
isBlank :: String -> Bool
isBlank s = case dropWhile isSpace s of
  [] -> True
  '#' : _ -> True
  _ -> False

-- | A line starting with @.name@ continues the previous line (method chains).
isDotCont :: String -> Bool
isDotCont s = case dropWhile (== ' ') s of
  '.' : c : _ -> isAlpha c || c == '_'
  _ -> False

-- | If a line ends in a block-lambda header @fn(a, b):@, the line without its
-- final colon.
lamHeader :: String -> Maybe String
lamHeader t = do
  r1 <- stripPrefix ":" (reverse t)
  let r2 = dropWhile (== ' ') r1
  guard (take 1 r2 == ")")
  let (params, r3) = break (== '(') (drop 1 r2)
  guard (all (\c -> isAlphaNum c || c `elem` "_, ") params)
  r4 <- stripPrefix "(" r3
  r5 <- stripPrefix "nf" (dropWhile (== ' ') r4)
  guard $ case r5 of
    [] -> True
    c : _ -> not (isAlphaNum c || c == '_')
  return $ reverse r2

-- | Stands for the body of the lambda with that index in 'll_lams'.
lamMarker :: Int -> String
lamMarker k = "\x01" <> show k <> "\x02"

logicalLines :: FilePath -> [Phys] -> Either Err [LLine]
logicalLines fp = \case
  [] -> Right []
  (_, s) : rest | isBlank s -> logicalLines fp rest
  ps -> do
    (l, rest) <- logicalLine fp ps
    (l :) <$> logicalLines fp rest

logicalLine :: FilePath -> [Phys] -> Either Err (LLine, [Phys])
logicalLine fp = \case
  [] -> Left $ loc fp 0 "logicalLine: no input"
  first@(n0, _) : rest0 -> go 0 "" [] first rest0
    where
      mk end acc lams = LLine n0 end (indentOf (snd first)) (trim acc) lams
      go d acc lams (n, s) rest = do
        when (take 1 (dropWhile (== ' ') s) == "\t") $
          Left $ loc fp n "tabs are not allowed; indent with spaces"
        sc <- scanPhys fp n d (dropWhile (== ' ') s)
        let t = trim (sc_text sc)
            d' = sc_depth sc
        case lamHeader t of
          Just pre | not (sc_backslash sc) -> do
            let pind = indentOf s
                (bodyPs, after) = span (\(_, x) -> isBlank x || indentOf x > pind) rest
                k = length lams
                acc' = acc <> " " <> pre <> lamMarker k
            when (all (isBlank . snd) bodyPs) $
              Left $ loc fp n "expected an indented block after `fn(...):`"
            bodyLs <- logicalLines fp bodyPs
            body <- forest fp (ll_indent (head bodyLs)) bodyLs
            case after of
              next : rest'
                | d' > 0 || isDotCont (snd next) ->
                  go d' acc' (lams <> [Lam body (Just (fst next, indentOf (snd next)))]) next rest'
              _
                | d' > 0 ->
                  Left $ loc fp n "brackets left open after the `fn(...):` body; close them on the line after it"
                | otherwise ->
                  Right (mk (ll_end (last bodyLs)) acc' (lams <> [Lam body Nothing]), after)
          _ -> do
            let acc' = acc <> " " <> t
            case rest of
              next : rest'
                | d' > 0 || sc_backslash sc || isDotCont (snd next) ->
                  go d' acc' lams next rest'
              []
                | d' > 0 || sc_backslash sc ->
                  Left $ loc fp n "end of file inside brackets or after '\\'"
              _ -> Right (mk n acc' lams, rest)
  where
    trim = dropWhile isSpace . reverse . dropWhile isSpace . reverse

data Node = Node LLine [Node]

-- | Group logical lines into an indentation tree whose top level is at @base@.
forest :: FilePath -> Int -> [LLine] -> Either Err [Node]
forest fp base ls0 = do
  (ns, rest) <- block base ls0
  case rest of
    [] -> Right ns
    l : _ -> Left $ dedentErr l
  where
    dedentErr l = loc fp (ll_line l) "unindent does not match any outer indentation level"
    block ind = \case
      [] -> Right ([], [])
      ls@(l : more)
        | ll_indent l < ind -> Right ([], ls)
        | ll_indent l > ind -> Left $ loc fp (ll_line l) "unexpected indent"
        | otherwise -> do
          let (kids, rest) = span ((> ind) . ll_indent) more
          kidNodes <- case kids of
            [] -> Right []
            k : _ -> do
              (ns, left) <- block (ll_indent k) kids
              case left of
                [] -> Right ns
                x : _ -> Left $ dedentErr x
          (sibs, rest') <- block ind rest
          Right (Node l kidNodes : sibs, rest')

--- Syntax

data Expr
  = EName String
  | ENum String
  | EStr String
  | EBool Bool
  | ENull
  | EArr [Item]
  | EObj [OField]
  | EBin String Expr Expr
  | ENot Expr
  | ENeg Expr
  | ETern Expr Expr Expr
  | ELam [String] Expr
  | ENew Expr [Item] -- new Map(UInt)
  | ELamBlock [String] Int -- fn(args): with an indented body, by index into 'll_lams'
  | EDot Expr String
  | ECall Expr [Item]
  | EIndex Expr Expr

data Item = ISpread Expr | IExpr Expr

data OField = OSpread Expr | OKV String Expr | OShort String

data Pat = PName String | PArr [Pat] | PObj [String]

data Stmt
  = SHeader String
  | SImportFrom String [String]
  | SImportAs String String
  | SLet Bool Pat Expr
  | SVar Pat Expr
  | SAssign [Expr] [Expr] -- names, or one map entry m[k]
  | SDel Expr -- del m[k]
  | SExpr Expr
  | SReturn (Maybe Expr)
  | SContinue
  | SPass
  | BFn Bool String [String]
  | BApp String
  | BParticipant String
  | BInterface Bool String
  | BOnly Expr
  | BEach Expr
  | BIf Expr
  | BElif Expr
  | BElse
  | BWhile Expr

data Field = FField String Expr | FInclude Expr | FPass

--- Lexer helpers

sp :: Parser ()
sp = skipMany (char ' ') <?> ""

lexeme :: Parser a -> Parser a
lexeme p = p <* sp

sym :: String -> Parser String
sym s = lexeme (try (string s)) <?> show s

identChar :: Parser Char
identChar = alphaNum <|> char '_'

rawIdent :: Parser String
rawIdent = (:) <$> (letter <|> char '_') <*> many identChar

kw :: String -> Parser ()
kw s = lexeme (try (string s *> notFollowedBy identChar)) <?> show s

-- | Words that cannot be variable names. @only@, @each@ and @include@ are
-- contextual, because @each@ is also a Reach function.
reserved :: [String]
reserved =
  [ "and", "or", "not", "if", "elif", "else", "lambda", "True", "False", "None"
  , "in", "is", "let", "var", "fn", "app", "participant", "interface"
  , "while", "from", "import", "as", "export", "return", "continue", "pass"
  , "reach", "new", "del"
  ]

name :: Parser String
name = lexeme (try p) <?> "name"
  where
    p = do
      x <- rawIdent
      when (x `elem` reserved) $ unexpected ("keyword `" <> x <> "`")
      return x

-- | After @.@ or as an object key, any identifier is fine (@x.while@, @{ only: e }@).
memberName :: Parser String
memberName = lexeme rawIdent <?> "name"

-- | Maximal-munch operator token, so @<@ never matches the start of @<=@.
opTok :: Parser String
opTok = lexeme $ choice $ map (try . string) ops
  where
    ops =
      [ "//=", "==", "!=", "<=", ">=", "<<", ">>", "//", "**"
      , "+=", "-=", "*=", "%="
      , "<", ">", "=", "/", "*", "+", "-", "%", "&", "|", "^"
      ]

op :: String -> Parser ()
op s = try p <?> show s
  where
    -- Look first, so a mismatch is reported where the operator starts.
    p = do
      t <- lookAhead opTok
      guard (t == s)
      void opTok

dot :: Parser ()
dot = lexeme (try (char '.' *> notFollowedBy (char '.'))) <?> "\".\""

number :: Parser String
number = lexeme (hex <|> dec) <?> "number"
  where
    hex = try $ do
      _ <- char '0'
      x <- oneOf "xX"
      h <- many1 (hexDigit <|> char '_')
      return $ '0' : x : filter (/= '_') h
    dec = do
      d <- (:) <$> digit <*> many (digit <|> char '_')
      isFloat <- option False (True <$ try (lookAhead (char '.' *> digit)))
      when isFloat $ fail "float literals are not supported (Reach numbers are integers)"
      notFollowedBy (letter <|> char '_')
      return $ filter (/= '_') d

stringLit :: Parser String
stringLit = lexeme p <?> "string"
  where
    p = do
      q <- oneOf "\"'"
      s <- many (esc <|> noneOf [q, '\\'])
      _ <- char q
      return s
    esc =
      char '\\'
        *> ( choice
               [ '\\' <$ char '\\'
               , '\'' <$ char '\''
               , '"' <$ char '"'
               , '\n' <$ char 'n'
               , '\t' <$ char 't'
               ]
               <?> "escape (\\\\ \\' \\\" \\n \\t)"
           )

--- Expressions

expr :: Parser Expr
expr = lambdaE <|> ternary
  where
    lambdaE = do
      kw "lambda"
      ps <- name `sepBy` sym ","
      _ <- sym ":"
      ELam ps <$> expr
    ternary = do
      t <- orE
      mc <- optionMaybe (try (kw "if" *> orE <* kw "else"))
      case mc of
        Nothing -> return t
        Just c -> ETern c t <$> expr

orE, andE, notE, cmpE, bitOr, bitXor, bitAnd, shiftE, arith, term, unary, postfixE, atom :: Parser Expr
orE = chainl1 andE (EBin "||" <$ kw "or")
andE = chainl1 notE (EBin "&&" <$ kw "and")
notE = (kw "not" *> (ENot <$> notE)) <|> cmpE
cmpE = do
  a <- bitOr
  mo <- optionMaybe cmpOp
  case mo of
    Nothing -> return a
    Just o -> do
      b <- bitOr
      more <- optionMaybe cmpOp
      when (isJust more) $
        fail "chained comparisons are not supported; write (a < b) and (b < c)"
      return $ EBin o a b
  where
    cmpOp = choice [o <$ op o | o <- ["==", "!=", "<=", ">=", "<", ">"]]
bitOr = chainl1 bitXor (binOp ["|"])
bitXor = chainl1 bitAnd (binOp ["^"])
bitAnd = chainl1 shiftE (binOp ["&"])
shiftE = chainl1 arith (binOp ["<<", ">>"])
arith = chainl1 term (binOp ["+", "-"])
term = chainl1 unary termOp
  where
    termOp =
      (EBin "*" <$ op "*")
        <|> (EBin "/" <$ op "//")
        <|> (EBin "%" <$ op "%")
        <|> (op "/" *> fail "'/' is not supported; UInt division truncates, so write '//'")
        <|> (op "**" *> fail "'**' is not supported; use pow(base, exponent, bits)")
unary = (op "-" *> (ENeg <$> unary)) <|> postfixE
postfixE = atom >>= rest
  where
    rest a = (suffix a >>= rest) <|> return a
    suffix a =
      (EDot a <$> (dot *> memberName))
        <|> (ECall a <$> between (sym "(") (sym ")") items)
        <|> (EIndex a <$> between (sym "[") (sym "]") expr)
atom =
  choice
    [ ENum <$> number
    , EStr <$> stringLit
    , EBool True <$ kw "True"
    , EBool False <$ kw "False"
    , ENull <$ kw "None"
    , lamBlock
    , newE
    , EName <$> name
    , parenOrTuple
    , EArr <$> between (sym "[") (sym "]") items
    , EObj <$> between (sym "{") (sym "}") (objField `sepEndBy` sym ",")
    ]
    <?> "expression"
  where
    newE = do
      kw "new"
      c <- foldl EDot <$> (EName <$> name) <*> many (dot *> memberName)
      ENew c <$> between (sym "(") (sym ")") items
    lamBlock = do
      kw "fn"
      ps <- between (sym "(") (sym ")") (name `sepBy` sym ",")
      k <-
        between (char '\x01') (char '\x02') (many1 digit)
          <?> "a line break after `fn(...):` (the body goes on the following lines, indented)"
      sp
      return $ ELamBlock ps (read k)
    parenOrTuple = do
      _ <- sym "("
      first <- optionMaybe item
      case first of
        Nothing -> EArr [] <$ sym ")"
        Just i -> do
          comma <- optionMaybe (sym ",")
          case (i, comma) of
            (IExpr e, Nothing) -> e <$ sym ")"
            (_, Nothing) -> EArr [i] <$ sym ")"
            (_, Just _) -> do
              more <- items
              _ <- sym ")"
              return $ EArr (i : more)
    objField =
      (OSpread <$> (sym "..." *> expr))
        <|> (stringLit >>= \k -> OKV (jsStr k) <$> (sym ":" *> expr))
        <|> do
          k <- memberName
          (OKV k <$> (sym ":" *> expr)) <|> return (OShort k)

binOp :: [String] -> Parser (Expr -> Expr -> Expr)
binOp os = choice [EBin o <$ op o | o <- os]

item :: Parser Item
item = (ISpread <$> (sym "..." *> expr)) <|> (IExpr <$> expr)

items :: Parser [Item]
items = item `sepEndBy` sym ","

exprList :: Parser Expr
exprList = do
  es <- expr `sepBy1` sym ","
  return $ case es of
    [e] -> e
    _ -> EArr (map IExpr es)

--- Statements

parseStmt :: FilePath -> LLine -> Either Err Stmt
parseStmt fp = runLine fp stmtP

parseField :: FilePath -> LLine -> Either Err Field
parseField fp = runLine fp fieldP

runLine :: FilePath -> Parser a -> LLine -> Either Err a
runLine fp p l =
  case parse (setPosition start *> p <* eof) fp (ll_text l) of
    Right x -> Right x
    Left e -> Left $ fmtErr e
  where
    start = newPos fp (ll_line l) (ll_indent l + 1)
    fmtErr e =
      let pos = errorPos e
          -- Our own explanations (`fail`) replace parsec's token lists.
          ms = case [m | m@(Message _) <- errorMessages e] of
            [] -> errorMessages e
            own -> own
          msg =
            showErrorMessages
              "or"
              "unknown parse error"
              "expecting"
              "unexpected"
              "end of line"
              ms
       in RmoError (sourceLine pos) (Just (sourceColumn pos)) $
            intercalate "; " (filter (not . null) (lines msg))

stmtP :: Parser Stmt
stmtP =
  choice
    [ kw "reach" *> (SHeader <$> lexeme (many1 (digit <|> char '.')))
    , kw "from" *> (SImportFrom <$> stringLit <* kw "import" <*> (name `sepBy1` sym ","))
    , kw "import" *> (SImportAs <$> stringLit <* kw "as" <*> name)
    , kw "export" *> (letS True <|> fnS True <|> interfaceS True)
    , letS False
    , kw "var" *> (SVar <$> pat <* op "=" <*> exprList)
    , fnS False
    , kw "app" *> (BApp <$> name <* colon)
    , kw "participant" *> (BParticipant <$> name <* colon)
    , interfaceS False
    , try (kw "only" *> (BOnly <$> expr) <* sym ":" <* eof)
    , try (kw "each" *> (BEach <$> expr) <* sym ":" <* eof)
    , kw "if" *> (BIf <$> expr) <* colon
    , kw "elif" *> (BElif <$> expr) <* colon
    , kw "else" *> (BElse <$ colon)
    , kw "while" *> (BWhile <$> expr) <* colon
    , kw "return" *> (SReturn <$> optionMaybe exprList)
    , kw "del" *> (SDel <$> (expr >>= mapEntry))
    , SContinue <$ kw "continue"
    , SPass <$ kw "pass"
    , assignOrExpr
    ]
  where
    -- A block header ends the line; its body goes on the following lines.
    colon = sym ":" *> (eof <|> fail "put the body of a block on the next line, indented")
    letS ex = kw "let" *> (SLet ex <$> pat <* op "=" <*> exprList)
    fnS ex = try (kw "fn" *> name) >>= \f -> (BFn ex f <$> between (sym "(") (sym ")") (param `sepBy` sym ",")) <* colon
    interfaceS ex = kw "interface" *> (BInterface ex <$> name) <* colon
    param = do
      p <- name
      optional (sym ":" *> fail "parameter type annotations are not supported")
      return p
    pat = do
      ps <- pat1 `sepBy1` sym ","
      return $ case ps of
        [p] -> p
        _ -> PArr ps
    pat1 =
      (PArr <$> between (sym "[") (sym "]") (pat1 `sepBy` sym ","))
        <|> (PObj <$> between (sym "{") (sym "}") (name `sepBy1` sym ","))
        <|> (PName <$> name)
    assignOrExpr = do
      lhs <- expr `sepBy1` sym ","
      choice
        [ op "=" *> do
            ts <- case lhs of
              [EName x] -> return [EName x]
              [e@EIndex {}] -> return [e]
              _ -> mapM target lhs
            SAssign ts <$> (expr `sepBy1` sym ",")
        , choice (map op ["+=", "-=", "*=", "//=", "%="])
            *> fail "augmented assignment is not supported; write x = x + 1"
        , case lhs of
            [e] -> return $ SExpr e
            _ -> fail "a bare tuple is not a statement"
        ]
    target = \case
      EName n -> return $ EName n
      _ -> fail "can only assign to variable names, or to one map entry m[k]"
    mapEntry = \case
      e@EIndex {} -> return e
      _ -> fail "`del` takes a map entry, as in del m[k]"

fieldP :: Parser Field
fieldP =
  (FPass <$ kw "pass")
    <|> (FInclude <$> (try (lexeme (string "include" *> notFollowedBy identChar)) *> expr))
    <|> (FField <$> memberName <* sym ":" <*> expr)

--- Lowering

-- | Output is built line by line: text is appended to the cursor line, and
-- the cursor follows the source, so each piece lands on its source line.
data OS = OS
  { os_fp :: FilePath
  , os_lines :: IM.IntMap String
  , os_cur :: Int
  , os_lams :: [Lam] -- lambda bodies of the logical line being printed
  }

type Out = StateT OS (Either Err)

txt :: String -> Out ()
txt s = modify $ \o -> o {os_lines = IM.insertWith (\new old -> old <> new) (os_cur o) s (os_lines o)}

goto :: Int -> Out ()
goto n = modify $ \o -> o {os_cur = n}

-- | Start printing a logical line: move to it, indent as in the source.
startLine :: LLine -> Out ()
startLine l = do
  goto (ll_line l)
  txt (replicate (ll_indent l) ' ')
  modify $ \o -> o {os_lams = ll_lams l}

failAt :: Int -> String -> Out a
failAt n msg = do
  fp <- gets os_fp
  lift $ Left $ loc fp n msg

parseWith :: (FilePath -> LLine -> Either Err a) -> LLine -> Out a
parseWith p l = do
  fp <- gets os_fp
  lift $ p fp l

endLine :: Node -> Int
endLine (Node l []) = ll_end l
endLine (Node _ ks) = endLine (last ks)

lowerStmts :: Bool -> [Node] -> Out ()
lowerStmts allowHeader = go allowHeader False
  where
    go _ _ [] = return ()
    go hdr prevIf (n@(Node l kids) : rest) = do
      s <- parseWith parseStmt l
      let at = ll_line l
          stmt act = noKids >> startLine l >> act
          noKids = case kids of
            [] -> return ()
            Node k _ : _ -> failAt (ll_line k) "unexpected indent"
          close c = goto (endLine n) >> txt (" " <> c)
          block open c = do
            when (null kids) $ failAt (ll_end l) "expected an indented block"
            startLine l
            () <- open
            lowerStmts False kids
            close c
          fieldsBlock open c = do
            when (null kids) $ failAt (ll_end l) "expected an indented block (write `pass` if empty)"
            startLine l
            txt open
            forM_ kids $ \(Node kl kks) -> do
              unless (null kks) $ failAt (ll_line kl) "unexpected indent"
              f <- parseWith parseField kl
              startLine kl
              case f of
                FField k e -> txt (k <> ": ") >> pTop e >> txt ","
                FInclude e -> txt "..." >> pTop e >> txt ","
                FPass -> return ()
            close c
          expBit ex = if ex then "export " else ""
      case s of
        SHeader v
          | hdr -> stmt $ txt $ "'reach " <> v <> "';"
          | otherwise -> failAt at "`reach` may only appear as the first statement"
        SImportFrom p xs -> stmt $ txt $ "import { " <> intercalate ", " xs <> " } from " <> jsStr p <> ";"
        SImportAs p x -> stmt $ txt $ "import * as " <> x <> " from " <> jsStr p <> ";"
        SLet ex p e -> stmt $ txt (expBit ex <> "const " <> pPat p <> " = ") >> pTop e >> txt ";"
        SVar p e -> stmt $ txt ("var " <> pPat p <> " = ") >> pTop e >> txt ";"
        SAssign [x] [e] -> stmt $ pAtom x >> txt " = " >> pTop e >> txt ";"
        SAssign xs es -> stmt $ txt "[" >> commaSep pAtom xs >> txt "] = " >> pTop (tupleOf es) >> txt ";"
        SDel e -> stmt $ txt "delete " >> pAtom e >> txt ";"
        SExpr e -> stmt $ pStmtExpr e >> txt ";"
        SReturn Nothing -> stmt $ txt "return;"
        SReturn (Just e) -> stmt $ txt "return " >> pTop e >> txt ";"
        SContinue -> stmt $ txt "continue;"
        SPass -> stmt $ return ()
        BFn ex f ps -> block (txt $ expBit ex <> "const " <> f <> " = " <> pParams ps <> " => {") "};"
        BApp x -> block (txt $ "export const " <> x <> " = Reach.App(() => {") "});"
        BParticipant x -> fieldsBlock ("const " <> x <> " = Participant(" <> jsStr x <> ", {") "});"
        BInterface ex x -> fieldsBlock (expBit ex <> "const " <> x <> " = {") "};"
        BOnly e -> block (pPostTarget e >> txt ".only(() => {") "});"
        BEach e -> block (txt "each(" >> pTop e >> txt ", () => {") "});"
        BIf c -> block (txt "if (" >> pTop c >> txt ") {") "}"
        BElif c
          | prevIf -> block (txt "else if (" >> pTop c >> txt ") {") "}"
          | otherwise -> failAt at "`elif` without a matching `if`"
        BElse
          | prevIf -> block (txt "else {") "}"
          | otherwise -> failAt at "`else` without a matching `if`"
        BWhile c -> block (txt "while (" >> pTop c >> txt ") {") "}"
      let prevIf' = case s of
            BIf _ -> True
            BElif _ -> True
            _ -> False
      go False prevIf' rest
    tupleOf = \case
      [e] -> e
      es -> EArr (map IExpr es)

--- Printing JavaScript

jsStr :: String -> String
jsStr s = "\"" <> concatMap esc s <> "\""
  where
    esc = \case
      '"' -> "\\\""
      '\\' -> "\\\\"
      '\n' -> "\\n"
      '\t' -> "\\t"
      c -> [c]

pPat :: Pat -> String
pPat = \case
  PName x -> x
  PArr ps -> "[" <> intercalate ", " (map pPat ps) <> "]"
  PObj xs -> "{ " <> intercalate ", " xs <> " }"

pParams :: [String] -> String
pParams ps = "(" <> intercalate ", " ps <> ")"

paren :: Out () -> Out ()
paren act = txt "(" >> act >> txt ")"

commaSep :: (a -> Out ()) -> [a] -> Out ()
commaSep f = sequence_ . intersperse (txt ", ") . map f

-- | An expression in a position that needs no parentheses (argument, rhs).
-- Compound operands are fully parenthesised, so JavaScript's precedence
-- rules never come into play: @not a == b@ is @!(a == b)@, as in Python.
pTop :: Expr -> Out ()
pTop = \case
  EBin o a b -> pOp a >> txt (" " <> o <> " ") >> pOp b
  ENot e -> txt "!" >> pOp e
  ENeg e -> txt "-" >> pOp e
  ETern c t f -> pOp c >> txt " ? " >> pOp t >> txt " : " >> pOp f
  ELam ps b -> do
    txt $ pParams ps <> " => "
    case b of
      EObj _ -> paren (pTop b)
      _ -> pTop b
  ELamBlock ps k -> do
    cur <- gets os_cur
    lams <- gets os_lams
    lam <- case drop k lams of
      x : _ -> return x
      [] -> failAt cur "internal error: unknown lambda body"
    txt $ pParams ps <> " => {"
    lowerStmts False (lam_body lam)
    modify $ \o -> o {os_lams = lams}
    goto (endLine (last (lam_body lam)))
    txt " }"
    forM_ (lam_resume lam) $ \(r, ind) -> goto r >> txt (replicate ind ' ')
  e -> pAtom e

pOp :: Expr -> Out ()
pOp e = if compound e then paren (pTop e) else pAtom e

compound :: Expr -> Bool
compound = \case
  EBin {} -> True
  ENot {} -> True
  ENeg {} -> True
  ETern {} -> True
  ELam {} -> True
  ELamBlock {} -> True
  _ -> False

-- | The target of @.x@, @(...)@ or @[...]@.
pPostTarget :: Expr -> Out ()
pPostTarget e = case e of
  EObj _ -> paren (pTop e)
  ENum _ -> paren (pTop e)
  _ -> pOp e

-- | A statement must not start with @{@, or JavaScript reads a block.
pStmtExpr :: Expr -> Out ()
pStmtExpr e = case e of
  EObj _ -> paren (pTop e)
  _ -> pTop e

pAtom :: Expr -> Out ()
pAtom = \case
  EName x -> txt x
  ENum n -> txt n
  EStr s -> txt $ jsStr s
  EBool b -> txt $ if b then "true" else "false"
  ENull -> txt "null"
  EArr is -> txt "[" >> commaSep pItem is >> txt "]"
  EObj [] -> txt "{}"
  EObj fs -> txt "{ " >> commaSep pField fs >> txt " }"
  EDot a x -> pPostTarget a >> txt ("." <> x)
  ECall f is -> pPostTarget f >> txt "(" >> commaSep pItem is >> txt ")"
  EIndex a i -> pPostTarget a >> txt "[" >> pTop i >> txt "]"
  ENew c is -> txt "new " >> pAtom c >> txt "(" >> commaSep pItem is >> txt ")"
  e -> paren (pTop e)
  where
    pItem = \case
      ISpread e -> txt "..." >> pTop e
      IExpr e -> pTop e
    pField = \case
      OSpread e -> txt "..." >> pTop e
      OKV k e -> txt (k <> ": ") >> pTop e
      OShort k -> txt k
