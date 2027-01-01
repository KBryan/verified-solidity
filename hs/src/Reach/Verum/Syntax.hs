{-# LANGUAGE NoOverloadedStrings #-}

-- | The abstract syntax of @.verum@. Every node carries the source position
-- where it starts, so the lowering can print it on the same line.
--
-- Some invalid programs cannot be represented: a protocol holds its
-- declarations and its steps in separate lists, so no declaration can follow
-- a step; an `if`/`match` expression has no place for a protocol step.
module Reach.Verum.Syntax
  ( Pos (..)
  , VerumError (..)
  , Module (..)
  , Item (..)
  , ItemK (..)
  , Decl (..)
  , Field (..)
  , Clauses (..)
  , Else (..)
  , Block (..)
  , Handler (..)
  , ReduceTimeout (..)
  , Expr (..)
  , ExprK (..)
  , Arg (..)
  , RField (..)
  , Body (..)
  , Arm (..)
  , MPat (..)
  , MPay (..)
  , Lit (..)
  , Param (..)
  , Type (..)
  , TypeK (..)
  , TArg (..)
  , TypeDef (..)
  , Payload (..)
  , Pat (..)
  , noClauses
  )
where

data Pos = Pos
  { p_line :: Int
  , p_col :: Int
  }
  deriving (Eq, Show)

-- | A syntax error or a refusal, at a line and (when known) column.
data VerumError = VerumError
  { ve_line :: Int
  , ve_col :: Maybe Int
  , ve_msg :: String
  }
  deriving (Eq, Show)

data Module = Module
  { m_versionPos :: Pos
  , m_version :: String
  , m_items :: [Item]
  }

data Item = Item Pos ItemK

data ItemK
  = IImportList String [String]
  | IImportAs String String
  | ILet Bool Pat Expr
  | IFn Bool String [Param] (Maybe Type) Body
  | IType Bool String TypeDef
  | IInterface Bool String [Field] Pos
  | -- | name, declarations, steps, position of the closing brace
    IProtocol String [Decl] [Item] Pos
  | IExpr Expr
  | IAt Expr Block
  | IEach Expr Block
  | -- | who, published names, clauses, consensus block
    IPublish Expr [String] Clauses (Maybe Block)
  | IPays Expr Expr Clauses (Maybe Block)
  | -- | api function, parameters, clauses, continuation name, consensus block
    ICall Expr [String] Clauses String (Maybe Block)
  | ITransfer Expr Expr
  | -- | state, invariants (each a list of arguments), condition, body
    ILoop [(String, Expr)] [[Expr]] Expr Block
  | IReduce [(String, Expr)] [[Expr]] Expr [Handler] (Maybe ReduceTimeout) Pos
  | -- | cases, @within t else h@, position of the closing brace
    IFork [Handler] (Maybe (Pos, Expr, Else)) Pos
  | INext Expr
  | IMapSet Expr Expr Expr
  | IMapDel Expr Expr
  | -- | @V.f = e@: set a field of view @V@
    IViewSet Pos String String Expr
  | IIf Expr Block (Maybe (Either Item Block))

data Decl
  = DParticipant Pos String [Field] Pos
  | -- | @api A by W { ... }@: who may call it, if the program says
    DApi Pos String (Maybe (Pos, String)) [Field] Pos
  | DView Pos String [Field] Pos
  | -- | @events E { f(T, U), g() }@
    DEvents Pos String [(Pos, String, [Type])] Pos
  | DOptions Pos Expr

data Field
  = -- | @f as "n": T@: a function or value, and its exact name in the
    -- contract's ABI, if the program gives one (only in an @api@ or a @view@)
    Field Pos String (Maybe (Pos, String)) Type
  | FInclude Pos Expr

data Clauses = Clauses
  { c_allow :: Maybe Expr -- who may call: only on `call` and `on api`
  , c_check :: Maybe Block
  , c_pay :: Maybe Expr
  , c_within :: Maybe (Expr, Else)
  }

noClauses :: Clauses
noClauses = Clauses Nothing Nothing Nothing Nothing

data Else
  = ElseExpr Expr
  | ElseBlock Block

-- | Items and the position of the closing brace.
data Block = Block [Item] Pos

-- | A case of a @reduce@ or a @fork@.
data Handler
  = -- | @on api A.f(params) clauses as k { ... } then { steps }@
    Handler Pos Expr [String] Clauses String Block (Maybe Block)
  | -- | @on P { local } publishes names when e clauses { ... } then { steps }@
    -- (@then@ only in a @fork@: steps after the case, ending the program)
    HCase Pos Expr (Maybe Block) Pos [String] (Maybe Expr) Clauses Block (Maybe Block)

-- | @within t else P publishes () { ... }@, after the cases of a @reduce@.
data ReduceTimeout = ReduceTimeout Pos Expr Expr (Maybe Block)

data Expr = Expr Pos ExprK

data ExprK
  = EName String
  | ENum String
  | EStr String
  | EBool Bool
  | EUnit
  | ETuple [Expr]
  | EArr [Arg]
  | ERec [RField]
  | ECtorRec String [RField]
  | EBin String Expr Expr
  | ENot Expr
  | ECall Expr [Arg]
  | EDot Expr String
  | EIndex Expr Expr
  | ELam [Param] Body
  | EIf Expr Block Block
  | EMatch Expr [Arm] Pos -- the closing brace
  | EPipe Expr Expr

data Arg = ASpread Expr | AExpr Expr

data RField = RSpread Expr | RKV String Expr | RShort String

data Body = BodyExpr Expr | BodyBlock Block

-- | @pattern [if guard] => body@
data Arm = Arm Pos MPat (Maybe Expr) Body

data MPat
  = MWild
  | MVar String -- a binding (only inside a pattern)
  | MCtor String MPay
  | MTuple [MPat]
  | MLit Pos Lit

-- | A literal pattern: an unsigned number (as written, JavaScript-safe) or a
-- Bool.
data Lit = LNum String | LBool Bool
  deriving (Eq)

-- | A constructor's payload: none, @C(p)@, or @C { f: p, g }@.
data MPay = MPNone | MPOne MPat | MPRec [(String, MPat)]

data Param = Param Pos String (Maybe Type)

data Type = Type Pos TypeK

data TypeK
  = TName String [TArg]
  | TUnit
  | TFun [Type] Type
  | TRec [(String, Type)]
  | TRefine String Type Expr
  | TTuple [Type]

data TArg = TAType Type | TANum String

data TypeDef
  = TDAlias Type
  | TDData [(Pos, String, Payload)]

data Payload = PNone | PType Type | PlRec [(String, Type)]

data Pat
  = PName String
  | PWild
  | PTuple [Pat]
  | PRec [String]
