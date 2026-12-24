{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE NoOverloadedStrings #-}

-- | Tokens for @.verum@ source. See "Reach.Verum" for the grammar.
--
-- Newlines are significant: they separate items. A newline is dropped
-- (the line continues) inside @(...)@ and @[...]@, after a token that cannot
-- end an item (a binary operator, @,@, @=@, @=>@, @->@, @|>@, @(@, @[@,
-- @{@), and before a token that cannot start one (@|>@, @.@, @)@, @]@,
-- @{@, and the clause keywords listed in 'contStart').
module Reach.Verum.Lexer
  ( Tok (..)
  , TokK (..)
  , lexVerum
  , jsReserved
  , hardKeywords
  )
where

import Data.Char (isAlpha, isAscii, isDigit, isHexDigit, isSpace, ord, toUpper)
import Data.List (isInfixOf)
import Numeric (showHex)
import Reach.Verum.Syntax (Pos (..), VerumError (..))

data TokK
  = TIdent String
  | TKw String
  | TNum String
  | TStr String
  | TVersion String
  | TSym String
  | TNL
  | TEOF
  deriving (Eq, Show)

data Tok = Tok
  { tok_pos :: Pos
  , tok_k :: TokK
  }
  deriving (Show)

hardKeywords :: [String]
hardKeywords =
  [ "verum"
  , "import"
  , "pub"
  , "let"
  , "fn"
  , "type"
  , "interface"
  , "protocol"
  , "participant"
  , "api"
  , "publishes"
  , "pays"
  , "loop"
  , "reduce"
  , "next"
  , "transfer"
  , "if"
  , "else"
  , "match"
  , "and"
  , "or"
  , "not"
  , "true"
  , "false"
  ]

-- | JavaScript reserved words, which would lower to different syntax if
-- used as names. @this@ is not here: Reach binds it (the caller of an API).
jsReserved :: [String]
jsReserved =
  [ "break"
  , "case"
  , "catch"
  , "class"
  , "const"
  , "continue"
  , "debugger"
  , "default"
  , "delete"
  , "do"
  , "export"
  , "extends"
  , "finally"
  , "for"
  , "function"
  , "in"
  , "instanceof"
  , "new"
  , "return"
  , "super"
  , "switch"
  , "throw"
  , "try"
  , "typeof"
  , "var"
  , "void"
  , "while"
  , "with"
  , "yield"
  , "static"
  , "enum"
  , "await"
  , "implements"
  , "package"
  , "protected"
  , "private"
  , "public"
  , "null"
  , "undefined"
  , "arguments"
  , "eval"
  ]

-- | Symbols, longest first.
symbols :: [String]
symbols =
  [ ".."
  , "=>"
  , "->"
  , "|>"
  , "=="
  , "!="
  , "<="
  , ">="
  , "&&"
  , "||"
  , "<<"
  , ">>"
  , "+="
  , "-="
  , "*="
  , "/="
  , "%="
  , "("
  , ")"
  , "["
  , "]"
  , "{"
  , "}"
  , ","
  , ":"
  , ";"
  , "."
  , "="
  , "+"
  , "-"
  , "*"
  , "/"
  , "%"
  , "<"
  , ">"
  , "|"
  , "!"
  , "&"
  , "^"
  , "~"
  , "?"
  ]

-- | A symbol that is never part of the language, with the explanation.
badSymbol :: String -> Maybe String
badSymbol = \case
  "&&" -> Just "write `and` instead of `&&`"
  "||" -> Just "write `or` instead of `||`"
  "!" -> Just "write `not` instead of `!`"
  "&" -> Just bitwise
  "^" -> Just bitwise
  "~" -> Just bitwise
  "<<" -> Just bitwise
  ">>" -> Just bitwise
  "?" -> Just "write `if c { a } else { b }` instead of `c ? a : b`"
  s
    | s `elem` ["+=", "-=", "*=", "/=", "%="] ->
      Just "values are immutable: there is no compound assignment; thread state with `loop ... next`"
  _ -> Nothing
  where
    bitwise = "bitwise operators are not part of Verum"

lexVerum :: String -> Either VerumError [Tok]
lexVerum src = do
  raw <- go 1 1 src
  return $ layout $ memberNames raw
  where
    err l c m = Left $ VerumError l (Just c) m
    go :: Int -> Int -> String -> Either VerumError [Tok]
    go l c = \case
      [] -> Right [Tok (Pos l c) TEOF]
      '\r' : '\n' : r -> (Tok (Pos l c) TNL :) <$> go (l + 1) 1 r
      '\n' : r -> (Tok (Pos l c) TNL :) <$> go (l + 1) 1 r
      '/' : '/' : r -> comment l (c + 2) r
      '/' : '*' : _ -> err l c "block comments are not part of Verum; use `//`"
      -- Only spaces and tabs separate tokens, as in Verum.g4: other
      -- whitespace is invisible in an editor or a review.
      ch : r | ch == ' ' || ch == '\t' -> go l (c + 1) r
      '\r' : _ -> err l c "a carriage return must be followed by a newline"
      ch : _ | isSpace ch -> err l c $ "only spaces and tabs may separate tokens; found " <> codePoint ch
      '"' : r -> str l c (c + 1) [] r
      s@(ch : _)
        | isDigit ch -> number l c s
        | nameStart ch -> ident l c s
        | isAlpha ch -> err l c $ nonAscii ch
        | ch == '$' -> err l c "`$` may not appear in names: it is reserved for the compiler"
      s -> case [x | x <- symbols, take (length x) s == x] of
        x : _ -> case badSymbol x of
          Just m -> err l c m
          Nothing -> (Tok (Pos l c) (TSym x) :) <$> go l (c + length x) (drop (length x) s)
        [] -> err l c $ "unexpected character " <> show (take 1 s)
    -- A comment runs to the newline. Characters that an editor shows as a
    -- line break or a change of direction are refused: the rest of the line
    -- would look like code, or reorder, while being part of the comment.
    comment l c = \case
      r@('\r' : '\n' : _) -> go l c r
      r@('\n' : _) -> go l c r
      '\r' : _ -> err l c "a carriage return in a comment must be followed by a newline: an editor shows it as a line break, so the rest of the comment would look like code"
      ch : _ | hidden ch -> err l c $ hiddenWhy ch
      _ : r -> comment l (c + 1) r
      [] -> go l c []
    str l c0 c acc = \case
      [] -> err l c0 "unterminated string"
      '\n' : _ -> err l c0 "unterminated string"
      '\r' : _ -> err l c "a string may not contain a carriage return"
      ch : _ | hidden ch -> err l c $ hiddenWhy ch
      '"' : r -> (Tok (Pos l c0) (TStr (reverse acc)) :) <$> go l (c + 1) r
      -- Reach does not decode escapes: it would keep the backslash, so the
      -- contract would compare and hash a longer string than the one written.
      '\\' : _ -> err l c "a string may not contain a backslash: Reach has no escapes, and would keep the backslash as a character of the string"
      ch : r -> str l c0 (c + 1) (ch : acc) r
    number l c s = case s of
      '0' : x : r
        | x `elem` "xX" ->
          let (ds, rest) = span (\d -> isHexDigit d || d == '_') r
           in finish (2 + length ds) "0x" ds rest
      _ ->
        let (ds, rest) = span (\d -> isDigit d || d == '_') s
         in finish (length ds) "" ds rest
      where
        -- Underscores separate digit groups and are removed; the number is
        -- emitted in a form JavaScript reads with the same value.
        finish w pre ds rest
          | null digits = err l c "a hexadecimal number needs digits after `0x`"
          | head ds == '_' || last ds == '_' || "__" `isInfixOf` ds =
            err l c "`_` may only separate digits, one at a time"
          | null pre && length digits > 1 && head digits == '0' =
            err l c "a decimal number may not start with 0 (JavaScript would read it as octal)"
          | otherwise = case rest of
            '.' : d : _ | isDigit d -> err l c "float literals are not part of Verum: numbers are unsigned integers"
            ch : _ | isAlpha ch || ch == '_' -> err l c "a number may not have a suffix"
            _ -> (Tok (Pos l c) (TNum (pre <> digits)) :) <$> go l (c + w) rest
          where
            digits = filter (/= '_') ds
    ident l c s =
      let (w, rest) = span nameChar s
          c' = c + length w
       in case rest of
            '$' : _ -> err l c' "`$` may not appear in names: it is reserved for the compiler"
            _
              | w == "verum" -> version l c' rest
              | w `elem` hardKeywords -> (Tok (Pos l c) (TKw w) :) <$> go l c' rest
              | otherwise -> (Tok (Pos l c) (TIdent w) :) <$> go l c' rest
      where
        -- As Verum.g4's VERSION: digits, then one or more `.digits`.
        version vl vc r =
          let (sp, r1) = span (`elem` [' ', '\t']) r
              (v, r2) = span (\x -> isDigit x || x == '.') r1
              vc' = vc + length sp
           in case v of
                -- Not a version unless it starts with a digit: in
                -- `r.verum.x` the `.` is a member access.
                d : _ | isDigit d -> versionTok vl v vc' r2
                _ -> (Tok (Pos l c) (TKw "verum") :) <$> go vl vc r
        versionTok vl v vc' r2
          | not (validVersion v) = err vl vc' "the version must be numbers separated by dots, as in `verum 0.1`"
          | otherwise =
            ([Tok (Pos l c) (TKw "verum"), Tok (Pos vl vc') (TVersion v)] <>)
              <$> go vl (vc' + length v) r2
        validVersion v = case splitDots v of
          ds@(_ : _ : _) -> all (\d -> not (null d) && all isDigit d) ds
          _ -> False
        splitDots v = case break (== '.') v of
          (d, []) -> [d]
          (d, _ : r) -> d : splitDots r
    -- Names are ASCII, as in Verum.g4: a look-alike letter from another
    -- script would make two different names read the same.
    -- Line and paragraph separators, and the bidirectional controls of the
    -- "Trojan Source" attack (CVE-2021-42574), as in Verum.g4's COMMENT and
    -- STRING.
    hidden ch =
      ch `elem` ['\x2028', '\x2029', '\x061C']
        || (ch >= '\x202A' && ch <= '\x202E')
        || (ch >= '\x2066' && ch <= '\x2069')
    hiddenWhy ch = codePoint ch <> " may not appear in a comment or a string: an editor shows it as a line break or a change of direction, so the code would read differently from what it does"
    nameStart ch = isAscii ch && (isAlpha ch || ch == '_')
    nameChar ch = isAscii ch && (isAlpha ch || isDigit ch || ch == '_')
    nonAscii ch = "names may only use ASCII letters, digits and `_` (a look-alike letter from another script would hide a different name); found `" <> [ch] <> "` (" <> codePoint ch <> ")"
    codePoint ch = "U+" <> pad (map toUpper (showHex (ord ch) ""))
    pad h = replicate (4 - length h) '0' <> h

-- | A keyword after @.@ is a member name, as in @xs.reduce(...)@ or
-- @Array.reduce@: it lowers to a JavaScript member, where any word is a
-- name. Newlines between are skipped, as the layout drops them after @.@.
memberNames :: [Tok] -> [Tok]
memberNames = go False
  where
    go _ [] = []
    go afterDot (t : ts) = case tok_k t of
      TKw k | afterDot -> t {tok_k = TIdent k} : go False ts
      TNL -> t : go afterDot ts
      TSym "." -> t : go True ts
      _ -> t : go False ts

-- | Drop newlines that do not separate items.
layout :: [Tok] -> [Tok]
layout = go [] Nothing
  where
    -- The stack holds the open brackets; newlines inside ( ) and [ ] are
    -- dropped, newlines directly inside { } separate items.
    go :: [String] -> Maybe TokK -> [Tok] -> [Tok]
    go _ _ [] = []
    go stk prev (t : ts) = case tok_k t of
      TNL
        | inParens stk -> go stk prev ts
        | maybe True contEnd prev -> go stk prev ts
        | otherwise -> case nextReal ts of
          Just n | contStart n -> go stk prev ts
          _ -> case prev of
            Just TNL -> go stk prev ts
            _ -> t : go stk (Just TNL) ts
      TSym s
        | s `elem` ["(", "[", "{"] -> t : go (s : stk) (Just (tok_k t)) ts
        | s `elem` [")", "]", "}"] -> t : go (drop 1 stk) (Just (tok_k t)) ts
      _ -> t : go stk (Just (tok_k t)) ts
    inParens = \case
      s : _ -> s /= "{"
      [] -> False
    nextReal = \case
      [] -> Nothing
      t : r -> case tok_k t of
        TNL -> nextReal r
        k -> Just k
    contEnd = \case
      TSym s -> s `elem` ["(", "[", "{", ",", "=", "=>", "->", "|>", "+", "-", "*", "/", "%", "==", "!=", "<", "<=", ">", ">=", ":", "|", ".", ".."]
      TKw k -> k `elem` ["and", "or", "not", "else"]
      TNL -> True
      _ -> False

-- | A token that continues the previous line.
contStart :: TokK -> Bool
contStart = \case
  TSym s -> s `elem` ["|>", ".", ")", "]", "{", "|"]
  TKw k -> k `elem` ["else", "and", "or", "publishes"]
  TIdent w -> w `elem` ["allowing", "paying", "within", "checking", "invariant", "while", "as", "when", "then"]
  _ -> False
