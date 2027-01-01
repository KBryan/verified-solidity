// Verum.g4: the normative grammar of Verum (.verum), for ANTLR 4.
//
// The production parser is hs/src/Reach/Verum/Parser.hs; scripts/
// check-verum-grammar.sh checks that this grammar and that parser agree on
// the whole test corpus.
//
// LAYOUT RULE. Newlines (NL) separate items. Like Python's INDENT/DEDENT,
// the newline tokens the parser sees are the output of a layout pass over
// the lexer's tokens (Reach.Verum.Lexer.layout; the check script implements
// the same rule). The pass drops a newline when:
//   * the innermost open bracket is ( or [ (newlines directly inside { }
//     are kept: they separate items);
//   * the previous token cannot end an item: one of
//       ( [ { , = => -> |> + - * / % == != < <= > >= : | . ..
//       and or not else
//     (a keyword after `.` is a member name, which can end an item)
//     or there is no previous token;
//   * the next non-newline token continues the line: one of
//       |> . ) ] { |  else and or publishes
//       allowing checking paying within invariant while as when then
//   * the previous kept token is already a newline.
//
// Semantic rules (shadowing, recursion, where steps may appear, refinements
// outside value annotations, reserved names, setOptions keys) are checked
// after parsing and are not part of this grammar. One rule is the parser's:
// `Name { ... }` is a constructor with record fields only when `Name` is a
// declared constructor (otherwise, as in `at A { ... }`, the braces are a
// block), which this grammar cannot know; `ident record` accepts any name.

grammar Verum;

module_     : sep* 'verum' VERSION (sep+ topItem)* sep* EOF ;

sep         : NL | ';' ;

topItem     : 'import' STRING ( 'as' ident | '(' ident (',' ident)* ')' )
            | 'pub'? letItem
            | 'pub'? fnItem
            | 'pub'? typeItem
            | 'pub'? interfaceItem
            | protocol
            | expr
            ;

letItem     : 'let' pattern '=' expr ;
pattern     : ident | '_' | '(' (pattern (',' pattern)*)? ')' | '{' fsep* (ident (fsep+ ident)*)? fsep* '}' ;
fnItem      : 'fn' ident params ('->' type)? ( '=' expr | block ) ;
params      : '(' (param (',' param)*)? ')' ;
param       : (ident | '_') (':' type)? ;
block       : '{' sep* (stmt (sep+ stmt)*)? sep* '}' ;
fsep        : NL | ',' ;

typeItem    : 'type' ident '=' ( '|'? variant ('|' variant)+ | '|' variant | type ) ;
variant     : ident ( '{' fsep* (tfield (fsep+ tfield)*)? fsep* '}' | '(' type ')' )? ;
tfield      : ident ':' type ;
type        : '(' ')' ('->' type)?
            | '(' type (',' type)* ')' ('->' type)?
            | '{' NL* ident ':' type '|' expr NL* '}'
            | '{' fsep* tfield (fsep+ tfield)* fsep* '}'
            | ident ('.' member)* ('(' targ (',' targ)* ')')?
            ;
targ        : NUMBER | type ;

interfaceItem : 'interface' ident fieldBlock ;
fieldBlock  : '{' fsep* (field (fsep+ field)*)? fsep* '}' ;
// `as` gives the name in the contract's ABI; only an `api` and a `view` may
// have it (checked after parsing)
field       : '..' expr | ident ('as' STRING)? ':' type ;
event       : ident '(' (type (',' type)*)? ')' ;

protocol    : 'protocol' ident '{' sep* protocolBody? sep* '}' ;
// declarations, then steps, each separated from the next
protocolBody : decl (sep+ decl)* (sep+ stmt (sep+ stmt)*)?
            | stmt (sep+ stmt)*
            ;
decl        : 'participant' ident fieldBlock
            // `by P`, `by anyone` or `by rule`; leaving it out is refused after parsing
            | 'api' ident ('by' ident)? fieldBlock
            | 'view' ident fieldBlock
            | 'events' ident '{' fsep* (event (fsep+ event)*)? fsep* '}'
            | SETOPTIONS '(' expr ')'
            ;

stmt        : letItem
            | fnItem
            | ifStmt
            | 'transfer' expr 'to' expr
            | 'next' expr
            | 'loop' state invariant+ 'while' expr block
            | 'reduce' state invariant+ 'while' expr '{' sep* (handler (sep+ handler)*)? sep* reduceTimeout? sep* '}'
            // `at`, `call` and `delete` start a step only before a name, and
            // `each` only before `[`; otherwise the word is a name
            | 'at' ident postTail* block
            | 'each' '[' (arg (',' arg)* ','?)? ']' postTail* block
            | 'call' apiFun '(' (ident (',' ident)*)? ')' ('allowing' expr)? clauses 'as' ident block?
            | 'fork' '{' sep* (handler (sep+ handler)*)? sep* ('within' expr 'else' (block | expr))? sep* '}'
            | 'delete' ident postTail* '[' expr ']'
            | expr 'publishes' pubNames clauses block?
            | expr 'pays' expr clauses block?
            | postfix '[' expr ']' '=' expr
            | postfix '.' member '=' expr
            | expr
            ;
ifStmt      : 'if' expr block ('else' (ifStmt | block))? ;
clauses     : ('checking' block)? ('paying' expr)? ('within' expr 'else' (block | expr))? ;
apiFun      : ident '.' member ;
state       : '(' (ident '=' expr (',' ident '=' expr)*)? ')' ;
invariant   : 'invariant' expr (',' expr)* ;
pubNames    : ident | '(' (ident (',' ident)*)? ')' ;
// `then { steps }` only in a fork (checked after parsing)
handler     : 'on' 'api' apiFun '(' (ident (',' ident)*)? ')' ('allowing' expr)? clauses 'as' ident block ('then' block)?
            | 'on' expr block? 'publishes' pubNames ('when' expr)? clauses block ('then' block)?
            ;
// After the last case; a line starting with `within` continues the one
// before, so no separator comes between.
reduceTimeout : 'within' expr 'else' expr 'publishes' '(' ')' block? ;

expr        : 'fn' params ( block | '=>' body ) | pipe ;
body        : block | expr ;
pipe        : orE ('|>' orE)* ;
orE         : andE ('or' andE)* ;
andE        : notE ('and' notE)* ;
notE        : 'not' notE | cmpE ;
cmpE        : addE (('==' | '!=' | '<=' | '>=' | '<' | '>') addE)? ;   // comparisons do not chain
addE        : mulE (('+' | '-') mulE)* ;
mulE        : postfix (('*' | '/' | '%') postfix)* ;                // no unary minus
postfix     : atom postTail* ;
postTail    : '.' member | args | '[' expr ']' ;
args        : '(' (arg (',' arg)* ','?)? ')' ;
arg         : '..' expr | expr ;
atom        : NUMBER
            | STRING
            | 'true' | 'false'
            | '(' ')'
            | '(' expr (',' expr)* ','? ')'
            | '[' (arg (',' arg)* ','?)? ']'
            | record
            | ident record                  // a constructor with record fields
            | 'if' expr block 'else' ('if' expr block 'else')* block
            | 'match' expr '{' fsep* arm (fsep+ arm)* fsep* '}'
            | ident
            ;
record      : '{' fsep* (rfield (fsep+ rfield)*)? fsep* '}' ;
rfield      : '..' expr | ident ':' expr | ident ;
arm         : mpat ('if' expr)? '=>' body ;
// A name starting with a capital letter is a constructor and any other name
// binds; at the top of an arm a lowercase name with a payload is a
// constructor (a semantic rule, not expressed here).
mpat        : '_'
            | NUMBER | 'true' | 'false'
            | '(' mpat (',' mpat)* ')'
            | ident ( '(' mpat ')' | '{' fsep* (fpat (fsep+ fpat)*)? fsep* '}' )?
            ;
fpat        : ident (':' mpat)? ;

// After `.`, any word names a member, keywords included (`xs.reduce`,
// `Array.reduce`): it lowers to a JavaScript member, where any word is a name.
member      : ident | 'verum' | 'import' | 'pub' | 'let' | 'fn' | 'type' | 'interface'
            | 'protocol' | 'participant' | 'api' | 'publishes' | 'pays' | 'loop' | 'reduce'
            | 'next' | 'transfer' | 'if' | 'else' | 'match' | 'and' | 'or' | 'not' | 'true'
            | 'false' | 'fork' ;

// Contextual keywords are names everywhere else.
ident       : IDENT | 'as' | 'at' | 'each' | 'call' | 'on' | 'to' | 'by' | 'allowing' | 'checking' | 'paying'
            | 'within' | 'invariant' | 'while' | 'delete' | 'when' | 'then' | 'view' | 'events'
            | SETOPTIONS ;

SETOPTIONS  : 'setOptions' ;
VERSION     : [0-9]+ ('.' [0-9]+)+ ;      // only after `verum`; elsewhere a float, which no rule accepts
// `_` separates digits, one at a time; a decimal number does not start with
// 0 (JavaScript would read it as octal).
NUMBER      : '0' [xX] [0-9a-fA-F]+ ('_' [0-9a-fA-F]+)*
            | '0'
            | [1-9] [0-9]* ('_' [0-9]+)*
            ;
// Any other run of letters, digits and `_` starting with a digit (`01`,
// `1_`, `0x`, `12ab`): longer than the NUMBER inside it, so it wins and no
// rule accepts it.
BADNUMBER   : [0-9] [0-9a-zA-Z_]* ;
// Comments and strings exclude what an editor shows as a line break or a
// change of direction: U+2028, U+2029 and the bidirectional controls.
// The compiler refuses a backslash in a string: Reach does not decode escapes.
STRING      : '"' ( '\\' [\\"nt] | ~["\\\r\n\u2028\u2029\u202A-\u202E\u2066-\u2069\u061C] )* '"' ;
IDENT       : [A-Za-z_] [A-Za-z0-9_]* ;
NL          : '\r'? '\n' ;
COMMENT     : '//' ~[\r\n\u2028\u2029\u202A-\u202E\u2066-\u2069\u061C]* -> skip ;   // a lone \r after it is no token
WS          : [ \t]+ -> skip ;
