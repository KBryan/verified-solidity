// Generated from Verum.g4 by ANTLR 4.13.2
// noinspection ES6UnusedImports,JSUnusedGlobalSymbols,JSUnusedLocalSymbols

import {
	ATN,
	ATNDeserializer, DecisionState, DFA, FailedPredicateException,
	RecognitionException, NoViableAltException, BailErrorStrategy,
	Parser, ParserATNSimulator,
	RuleContext, ParserRuleContext, PredictionMode, PredictionContextCache,
	TerminalNode, RuleNode,
	Token, TokenStream,
	Interval, IntervalSet
} from 'antlr4';
// for running tests with parameters, TODO: discuss strategy for typed parameters in CI
// eslint-disable-next-line no-unused-vars
type int = number;

export default class VerumParser extends Parser {
	public static readonly T__0 = 1;
	public static readonly T__1 = 2;
	public static readonly T__2 = 3;
	public static readonly T__3 = 4;
	public static readonly T__4 = 5;
	public static readonly T__5 = 6;
	public static readonly T__6 = 7;
	public static readonly T__7 = 8;
	public static readonly T__8 = 9;
	public static readonly T__9 = 10;
	public static readonly T__10 = 11;
	public static readonly T__11 = 12;
	public static readonly T__12 = 13;
	public static readonly T__13 = 14;
	public static readonly T__14 = 15;
	public static readonly T__15 = 16;
	public static readonly T__16 = 17;
	public static readonly T__17 = 18;
	public static readonly T__18 = 19;
	public static readonly T__19 = 20;
	public static readonly T__20 = 21;
	public static readonly T__21 = 22;
	public static readonly T__22 = 23;
	public static readonly T__23 = 24;
	public static readonly T__24 = 25;
	public static readonly T__25 = 26;
	public static readonly T__26 = 27;
	public static readonly T__27 = 28;
	public static readonly T__28 = 29;
	public static readonly T__29 = 30;
	public static readonly T__30 = 31;
	public static readonly T__31 = 32;
	public static readonly T__32 = 33;
	public static readonly T__33 = 34;
	public static readonly T__34 = 35;
	public static readonly T__35 = 36;
	public static readonly T__36 = 37;
	public static readonly T__37 = 38;
	public static readonly T__38 = 39;
	public static readonly T__39 = 40;
	public static readonly T__40 = 41;
	public static readonly T__41 = 42;
	public static readonly T__42 = 43;
	public static readonly T__43 = 44;
	public static readonly T__44 = 45;
	public static readonly T__45 = 46;
	public static readonly T__46 = 47;
	public static readonly T__47 = 48;
	public static readonly T__48 = 49;
	public static readonly T__49 = 50;
	public static readonly T__50 = 51;
	public static readonly T__51 = 52;
	public static readonly T__52 = 53;
	public static readonly T__53 = 54;
	public static readonly T__54 = 55;
	public static readonly T__55 = 56;
	public static readonly T__56 = 57;
	public static readonly T__57 = 58;
	public static readonly T__58 = 59;
	public static readonly T__59 = 60;
	public static readonly T__60 = 61;
	public static readonly T__61 = 62;
	public static readonly T__62 = 63;
	public static readonly T__63 = 64;
	public static readonly T__64 = 65;
	public static readonly T__65 = 66;
	public static readonly T__66 = 67;
	public static readonly T__67 = 68;
	public static readonly T__68 = 69;
	public static readonly SETOPTIONS = 70;
	public static readonly VERSION = 71;
	public static readonly NUMBER = 72;
	public static readonly STRING = 73;
	public static readonly IDENT = 74;
	public static readonly NL = 75;
	public static readonly COMMENT = 76;
	public static readonly WS = 77;
	public static override readonly EOF = Token.EOF;
	public static readonly RULE_module_ = 0;
	public static readonly RULE_sep = 1;
	public static readonly RULE_topItem = 2;
	public static readonly RULE_letItem = 3;
	public static readonly RULE_pattern = 4;
	public static readonly RULE_fnItem = 5;
	public static readonly RULE_params = 6;
	public static readonly RULE_param = 7;
	public static readonly RULE_block = 8;
	public static readonly RULE_fsep = 9;
	public static readonly RULE_typeItem = 10;
	public static readonly RULE_variant = 11;
	public static readonly RULE_tfield = 12;
	public static readonly RULE_type = 13;
	public static readonly RULE_targ = 14;
	public static readonly RULE_interfaceItem = 15;
	public static readonly RULE_fieldBlock = 16;
	public static readonly RULE_field = 17;
	public static readonly RULE_event = 18;
	public static readonly RULE_protocol = 19;
	public static readonly RULE_decl = 20;
	public static readonly RULE_stmt = 21;
	public static readonly RULE_ifStmt = 22;
	public static readonly RULE_clauses = 23;
	public static readonly RULE_apiFun = 24;
	public static readonly RULE_state = 25;
	public static readonly RULE_invariant = 26;
	public static readonly RULE_pubNames = 27;
	public static readonly RULE_handler = 28;
	public static readonly RULE_reduceTimeout = 29;
	public static readonly RULE_expr = 30;
	public static readonly RULE_body = 31;
	public static readonly RULE_pipe = 32;
	public static readonly RULE_orE = 33;
	public static readonly RULE_andE = 34;
	public static readonly RULE_notE = 35;
	public static readonly RULE_cmpE = 36;
	public static readonly RULE_addE = 37;
	public static readonly RULE_mulE = 38;
	public static readonly RULE_postfix = 39;
	public static readonly RULE_args = 40;
	public static readonly RULE_arg = 41;
	public static readonly RULE_atom = 42;
	public static readonly RULE_record = 43;
	public static readonly RULE_rfield = 44;
	public static readonly RULE_arm = 45;
	public static readonly RULE_mpat = 46;
	public static readonly RULE_fpat = 47;
	public static readonly RULE_ident = 48;
	public static readonly literalNames: (string | null)[] = [ null, "'verum'", 
                                                            "';'", "'import'", 
                                                            "'as'", "'('", 
                                                            "','", "')'", 
                                                            "'pub'", "'let'", 
                                                            "'='", "'_'", 
                                                            "'{'", "'}'", 
                                                            "'fn'", "'->'", 
                                                            "':'", "'type'", 
                                                            "'|'", "'.'", 
                                                            "'interface'", 
                                                            "'..'", "'protocol'", 
                                                            "'participant'", 
                                                            "'api'", "'view'", 
                                                            "'events'", 
                                                            "'transfer'", 
                                                            "'to'", "'next'", 
                                                            "'loop'", "'while'", 
                                                            "'reduce'", 
                                                            "'at'", "'each'", 
                                                            "'call'", "'fork'", 
                                                            "'within'", 
                                                            "'else'", "'delete'", 
                                                            "'publishes'", 
                                                            "'pays'", "'['", 
                                                            "']'", "'if'", 
                                                            "'checking'", 
                                                            "'paying'", 
                                                            "'invariant'", 
                                                            "'on'", "'then'", 
                                                            "'when'", "'=>'", 
                                                            "'|>'", "'or'", 
                                                            "'and'", "'not'", 
                                                            "'=='", "'!='", 
                                                            "'<='", "'>='", 
                                                            "'<'", "'>'", 
                                                            "'+'", "'-'", 
                                                            "'*'", "'/'", 
                                                            "'%'", "'true'", 
                                                            "'false'", "'match'", 
                                                            "'setOptions'" ];
	public static readonly symbolicNames: (string | null)[] = [ null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             null, null, 
                                                             "SETOPTIONS", 
                                                             "VERSION", 
                                                             "NUMBER", "STRING", 
                                                             "IDENT", "NL", 
                                                             "COMMENT", 
                                                             "WS" ];
	// tslint:disable:no-trailing-whitespace
	public static readonly ruleNames: string[] = [
		"module_", "sep", "topItem", "letItem", "pattern", "fnItem", "params", 
		"param", "block", "fsep", "typeItem", "variant", "tfield", "type", "targ", 
		"interfaceItem", "fieldBlock", "field", "event", "protocol", "decl", "stmt", 
		"ifStmt", "clauses", "apiFun", "state", "invariant", "pubNames", "handler", 
		"reduceTimeout", "expr", "body", "pipe", "orE", "andE", "notE", "cmpE", 
		"addE", "mulE", "postfix", "args", "arg", "atom", "record", "rfield", 
		"arm", "mpat", "fpat", "ident",
	];
	public get grammarFileName(): string { return "Verum.g4"; }
	public get literalNames(): (string | null)[] { return VerumParser.literalNames; }
	public get symbolicNames(): (string | null)[] { return VerumParser.symbolicNames; }
	public get ruleNames(): string[] { return VerumParser.ruleNames; }
	public get serializedATN(): number[] { return VerumParser._serializedATN; }

	protected createFailedPredicateException(predicate?: string, message?: string): FailedPredicateException {
		return new FailedPredicateException(this, predicate, message);
	}

	constructor(input: TokenStream) {
		super(input);
		this._interp = new ParserATNSimulator(this, VerumParser._ATN, VerumParser.DecisionsToDFA, new PredictionContextCache());
	}
	// @RuleVersion(0)
	public module_(): Module_Context {
		let localctx: Module_Context = new Module_Context(this, this._ctx, this.state);
		this.enterRule(localctx, 0, VerumParser.RULE_module_);
		let _la: number;
		try {
			let _alt: number;
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 101;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===2 || _la===75) {
				{
				{
				this.state = 98;
				this.sep();
				}
				}
				this.state = 103;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 104;
			this.match(VerumParser.T__0);
			this.state = 105;
			this.match(VerumParser.VERSION);
			this.state = 115;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 2, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 107;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					do {
						{
						{
						this.state = 106;
						this.sep();
						}
						}
						this.state = 109;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					} while (_la===2 || _la===75);
					this.state = 111;
					this.topItem();
					}
					}
				}
				this.state = 117;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 2, this._ctx);
			}
			this.state = 121;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===2 || _la===75) {
				{
				{
				this.state = 118;
				this.sep();
				}
				}
				this.state = 123;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 124;
			this.match(VerumParser.EOF);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public sep(): SepContext {
		let localctx: SepContext = new SepContext(this, this._ctx, this.state);
		this.enterRule(localctx, 2, VerumParser.RULE_sep);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 126;
			_la = this._input.LA(1);
			if(!(_la===2 || _la===75)) {
			this._errHandler.recoverInline(this);
			}
			else {
				this._errHandler.reportMatch(this);
			    this.consume();
			}
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public topItem(): TopItemContext {
		let localctx: TopItemContext = new TopItemContext(this, this._ctx, this.state);
		this.enterRule(localctx, 4, VerumParser.RULE_topItem);
		let _la: number;
		try {
			this.state = 163;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 10, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 128;
				this.match(VerumParser.T__2);
				this.state = 129;
				this.match(VerumParser.STRING);
				this.state = 143;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 4:
					{
					this.state = 130;
					this.match(VerumParser.T__3);
					this.state = 131;
					this.ident();
					}
					break;
				case 5:
					{
					this.state = 132;
					this.match(VerumParser.T__4);
					this.state = 133;
					this.ident();
					this.state = 138;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 134;
						this.match(VerumParser.T__5);
						this.state = 135;
						this.ident();
						}
						}
						this.state = 140;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					this.state = 141;
					this.match(VerumParser.T__6);
					}
					break;
				default:
					throw new NoViableAltException(this);
				}
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 146;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===8) {
					{
					this.state = 145;
					this.match(VerumParser.T__7);
					}
				}

				this.state = 148;
				this.letItem();
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 150;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===8) {
					{
					this.state = 149;
					this.match(VerumParser.T__7);
					}
				}

				this.state = 152;
				this.fnItem();
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 154;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===8) {
					{
					this.state = 153;
					this.match(VerumParser.T__7);
					}
				}

				this.state = 156;
				this.typeItem();
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 158;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===8) {
					{
					this.state = 157;
					this.match(VerumParser.T__7);
					}
				}

				this.state = 160;
				this.interfaceItem();
				}
				break;
			case 6:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 161;
				this.protocol();
				}
				break;
			case 7:
				this.enterOuterAlt(localctx, 7);
				{
				this.state = 162;
				this.expr();
				}
				break;
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public letItem(): LetItemContext {
		let localctx: LetItemContext = new LetItemContext(this, this._ctx, this.state);
		this.enterRule(localctx, 6, VerumParser.RULE_letItem);
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 165;
			this.match(VerumParser.T__8);
			this.state = 166;
			this.pattern();
			this.state = 167;
			this.match(VerumParser.T__9);
			this.state = 168;
			this.expr();
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public pattern(): PatternContext {
		let localctx: PatternContext = new PatternContext(this, this._ctx, this.state);
		this.enterRule(localctx, 8, VerumParser.RULE_pattern);
		let _la: number;
		try {
			let _alt: number;
			this.state = 212;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 4:
			case 25:
			case 26:
			case 28:
			case 31:
			case 33:
			case 34:
			case 35:
			case 37:
			case 39:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 70:
			case 74:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 170;
				this.ident();
				}
				break;
			case 11:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 171;
				this.match(VerumParser.T__10);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 172;
				this.match(VerumParser.T__4);
				this.state = 181;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516588592) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258135) !== 0) || _la===70 || _la===74) {
					{
					this.state = 173;
					this.pattern();
					this.state = 178;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 174;
						this.match(VerumParser.T__5);
						this.state = 175;
						this.pattern();
						}
						}
						this.state = 180;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 183;
				this.match(VerumParser.T__6);
				}
				break;
			case 12:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 184;
				this.match(VerumParser.T__11);
				this.state = 188;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===75) {
					{
					{
					this.state = 185;
					this.fsep();
					}
					}
					this.state = 190;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 191;
				this.ident();
				this.state = 201;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 15, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 193;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 192;
							this.fsep();
							}
							}
							this.state = 195;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===75);
						this.state = 197;
						this.ident();
						}
						}
					}
					this.state = 203;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 15, this._ctx);
				}
				this.state = 207;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===75) {
					{
					{
					this.state = 204;
					this.fsep();
					}
					}
					this.state = 209;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 210;
				this.match(VerumParser.T__12);
				}
				break;
			default:
				throw new NoViableAltException(this);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public fnItem(): FnItemContext {
		let localctx: FnItemContext = new FnItemContext(this, this._ctx, this.state);
		this.enterRule(localctx, 10, VerumParser.RULE_fnItem);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 214;
			this.match(VerumParser.T__13);
			this.state = 215;
			this.ident();
			this.state = 216;
			this.params();
			this.state = 219;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===15) {
				{
				this.state = 217;
				this.match(VerumParser.T__14);
				this.state = 218;
				this.type_();
				}
			}

			this.state = 224;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 10:
				{
				this.state = 221;
				this.match(VerumParser.T__9);
				this.state = 222;
				this.expr();
				}
				break;
			case 12:
				{
				this.state = 223;
				this.block();
				}
				break;
			default:
				throw new NoViableAltException(this);
			}
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public params(): ParamsContext {
		let localctx: ParamsContext = new ParamsContext(this, this._ctx, this.state);
		this.enterRule(localctx, 12, VerumParser.RULE_params);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 226;
			this.match(VerumParser.T__4);
			this.state = 235;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258135) !== 0) || _la===70 || _la===74) {
				{
				this.state = 227;
				this.param();
				this.state = 232;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 228;
					this.match(VerumParser.T__5);
					this.state = 229;
					this.param();
					}
					}
					this.state = 234;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				}
			}

			this.state = 237;
			this.match(VerumParser.T__6);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public param(): ParamContext {
		let localctx: ParamContext = new ParamContext(this, this._ctx, this.state);
		this.enterRule(localctx, 14, VerumParser.RULE_param);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 239;
			this.ident();
			this.state = 242;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===16) {
				{
				this.state = 240;
				this.match(VerumParser.T__15);
				this.state = 241;
				this.type_();
				}
			}

			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public block(): BlockContext {
		let localctx: BlockContext = new BlockContext(this, this._ctx, this.state);
		this.enterRule(localctx, 16, VerumParser.RULE_block);
		let _la: number;
		try {
			let _alt: number;
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 244;
			this.match(VerumParser.T__11);
			this.state = 248;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 23, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 245;
					this.sep();
					}
					}
				}
				this.state = 250;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 23, this._ctx);
			}
			this.state = 264;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 4261433904) !== 0) || ((((_la - 32)) & ~0x1F) === 0 && ((1 << (_la - 32)) & 8910015) !== 0) || ((((_la - 67)) & ~0x1F) === 0 && ((1 << (_la - 67)) & 239) !== 0)) {
				{
				this.state = 251;
				this.stmt();
				this.state = 261;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 25, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 253;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 252;
							this.sep();
							}
							}
							this.state = 255;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===2 || _la===75);
						this.state = 257;
						this.stmt();
						}
						}
					}
					this.state = 263;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 25, this._ctx);
				}
				}
			}

			this.state = 269;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===2 || _la===75) {
				{
				{
				this.state = 266;
				this.sep();
				}
				}
				this.state = 271;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 272;
			this.match(VerumParser.T__12);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public fsep(): FsepContext {
		let localctx: FsepContext = new FsepContext(this, this._ctx, this.state);
		this.enterRule(localctx, 18, VerumParser.RULE_fsep);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 274;
			_la = this._input.LA(1);
			if(!(_la===6 || _la===75)) {
			this._errHandler.recoverInline(this);
			}
			else {
				this._errHandler.reportMatch(this);
			    this.consume();
			}
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public typeItem(): TypeItemContext {
		let localctx: TypeItemContext = new TypeItemContext(this, this._ctx, this.state);
		this.enterRule(localctx, 20, VerumParser.RULE_typeItem);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 276;
			this.match(VerumParser.T__16);
			this.state = 277;
			this.ident();
			this.state = 278;
			this.match(VerumParser.T__9);
			this.state = 292;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 30, this._ctx) ) {
			case 1:
				{
				this.state = 280;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===18) {
					{
					this.state = 279;
					this.match(VerumParser.T__17);
					}
				}

				this.state = 282;
				this.variant();
				this.state = 285;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				do {
					{
					{
					this.state = 283;
					this.match(VerumParser.T__17);
					this.state = 284;
					this.variant();
					}
					}
					this.state = 287;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				} while (_la===18);
				}
				break;
			case 2:
				{
				this.state = 289;
				this.match(VerumParser.T__17);
				this.state = 290;
				this.variant();
				}
				break;
			case 3:
				{
				this.state = 291;
				this.type_();
				}
				break;
			}
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public variant(): VariantContext {
		let localctx: VariantContext = new VariantContext(this, this._ctx, this.state);
		this.enterRule(localctx, 22, VerumParser.RULE_variant);
		let _la: number;
		try {
			let _alt: number;
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 294;
			this.ident();
			this.state = 327;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 12:
				{
				this.state = 295;
				this.match(VerumParser.T__11);
				this.state = 299;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===75) {
					{
					{
					this.state = 296;
					this.fsep();
					}
					}
					this.state = 301;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 302;
				this.tfield();
				this.state = 312;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 33, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 304;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 303;
							this.fsep();
							}
							}
							this.state = 306;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===75);
						this.state = 308;
						this.tfield();
						}
						}
					}
					this.state = 314;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 33, this._ctx);
				}
				this.state = 318;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===75) {
					{
					{
					this.state = 315;
					this.fsep();
					}
					}
					this.state = 320;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 321;
				this.match(VerumParser.T__12);
				}
				break;
			case 5:
				{
				this.state = 323;
				this.match(VerumParser.T__4);
				this.state = 324;
				this.type_();
				this.state = 325;
				this.match(VerumParser.T__6);
				}
				break;
			case -1:
			case 2:
			case 18:
			case 75:
				break;
			default:
				break;
			}
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public tfield(): TfieldContext {
		let localctx: TfieldContext = new TfieldContext(this, this._ctx, this.state);
		this.enterRule(localctx, 24, VerumParser.RULE_tfield);
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 329;
			this.ident();
			this.state = 330;
			this.match(VerumParser.T__15);
			this.state = 331;
			this.type_();
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public type_(): TypeContext {
		let localctx: TypeContext = new TypeContext(this, this._ctx, this.state);
		this.enterRule(localctx, 26, VerumParser.RULE_type);
		let _la: number;
		try {
			let _alt: number;
			this.state = 422;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 48, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 333;
				this.match(VerumParser.T__4);
				this.state = 334;
				this.match(VerumParser.T__6);
				this.state = 337;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===15) {
					{
					this.state = 335;
					this.match(VerumParser.T__14);
					this.state = 336;
					this.type_();
					}
				}

				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 339;
				this.match(VerumParser.T__4);
				this.state = 340;
				this.type_();
				this.state = 345;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 341;
					this.match(VerumParser.T__5);
					this.state = 342;
					this.type_();
					}
					}
					this.state = 347;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 348;
				this.match(VerumParser.T__6);
				this.state = 351;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===15) {
					{
					this.state = 349;
					this.match(VerumParser.T__14);
					this.state = 350;
					this.type_();
					}
				}

				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 353;
				this.match(VerumParser.T__11);
				this.state = 357;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===75) {
					{
					{
					this.state = 354;
					this.match(VerumParser.NL);
					}
					}
					this.state = 359;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 360;
				this.ident();
				this.state = 361;
				this.match(VerumParser.T__15);
				this.state = 362;
				this.type_();
				this.state = 363;
				this.match(VerumParser.T__17);
				this.state = 364;
				this.expr();
				this.state = 368;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===75) {
					{
					{
					this.state = 365;
					this.match(VerumParser.NL);
					}
					}
					this.state = 370;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 371;
				this.match(VerumParser.T__12);
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 373;
				this.match(VerumParser.T__11);
				this.state = 377;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===75) {
					{
					{
					this.state = 374;
					this.fsep();
					}
					}
					this.state = 379;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 380;
				this.tfield();
				this.state = 390;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 43, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 382;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 381;
							this.fsep();
							}
							}
							this.state = 384;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===75);
						this.state = 386;
						this.tfield();
						}
						}
					}
					this.state = 392;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 43, this._ctx);
				}
				this.state = 396;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===75) {
					{
					{
					this.state = 393;
					this.fsep();
					}
					}
					this.state = 398;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 399;
				this.match(VerumParser.T__12);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 401;
				this.ident();
				this.state = 406;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===19) {
					{
					{
					this.state = 402;
					this.match(VerumParser.T__18);
					this.state = 403;
					this.ident();
					}
					}
					this.state = 408;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 420;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===5) {
					{
					this.state = 409;
					this.match(VerumParser.T__4);
					this.state = 410;
					this.targ();
					this.state = 415;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 411;
						this.match(VerumParser.T__5);
						this.state = 412;
						this.targ();
						}
						}
						this.state = 417;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					this.state = 418;
					this.match(VerumParser.T__6);
					}
				}

				}
				break;
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public targ(): TargContext {
		let localctx: TargContext = new TargContext(this, this._ctx, this.state);
		this.enterRule(localctx, 28, VerumParser.RULE_targ);
		try {
			this.state = 426;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 72:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 424;
				this.match(VerumParser.NUMBER);
				}
				break;
			case 4:
			case 5:
			case 12:
			case 25:
			case 26:
			case 28:
			case 31:
			case 33:
			case 34:
			case 35:
			case 37:
			case 39:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 70:
			case 74:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 425;
				this.type_();
				}
				break;
			default:
				throw new NoViableAltException(this);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public interfaceItem(): InterfaceItemContext {
		let localctx: InterfaceItemContext = new InterfaceItemContext(this, this._ctx, this.state);
		this.enterRule(localctx, 30, VerumParser.RULE_interfaceItem);
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 428;
			this.match(VerumParser.T__19);
			this.state = 429;
			this.ident();
			this.state = 430;
			this.fieldBlock();
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public fieldBlock(): FieldBlockContext {
		let localctx: FieldBlockContext = new FieldBlockContext(this, this._ctx, this.state);
		this.enterRule(localctx, 32, VerumParser.RULE_fieldBlock);
		let _la: number;
		try {
			let _alt: number;
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 432;
			this.match(VerumParser.T__11);
			this.state = 436;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 50, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 433;
					this.fsep();
					}
					}
				}
				this.state = 438;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 50, this._ctx);
			}
			this.state = 452;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518679568) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258135) !== 0) || _la===70 || _la===74) {
				{
				this.state = 439;
				this.field();
				this.state = 449;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 52, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 441;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 440;
							this.fsep();
							}
							}
							this.state = 443;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===75);
						this.state = 445;
						this.field();
						}
						}
					}
					this.state = 451;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 52, this._ctx);
				}
				}
			}

			this.state = 457;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===6 || _la===75) {
				{
				{
				this.state = 454;
				this.fsep();
				}
				}
				this.state = 459;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 460;
			this.match(VerumParser.T__12);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public field(): FieldContext {
		let localctx: FieldContext = new FieldContext(this, this._ctx, this.state);
		this.enterRule(localctx, 34, VerumParser.RULE_field);
		try {
			this.state = 468;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 21:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 462;
				this.match(VerumParser.T__20);
				this.state = 463;
				this.expr();
				}
				break;
			case 4:
			case 25:
			case 26:
			case 28:
			case 31:
			case 33:
			case 34:
			case 35:
			case 37:
			case 39:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 70:
			case 74:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 464;
				this.ident();
				this.state = 465;
				this.match(VerumParser.T__15);
				this.state = 466;
				this.type_();
				}
				break;
			default:
				throw new NoViableAltException(this);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public event(): EventContext {
		let localctx: EventContext = new EventContext(this, this._ctx, this.state);
		this.enterRule(localctx, 36, VerumParser.RULE_event);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 470;
			this.ident();
			this.state = 471;
			this.match(VerumParser.T__4);
			this.state = 480;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516586544) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258135) !== 0) || _la===70 || _la===74) {
				{
				this.state = 472;
				this.type_();
				this.state = 477;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 473;
					this.match(VerumParser.T__5);
					this.state = 474;
					this.type_();
					}
					}
					this.state = 479;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				}
			}

			this.state = 482;
			this.match(VerumParser.T__6);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public protocol(): ProtocolContext {
		let localctx: ProtocolContext = new ProtocolContext(this, this._ctx, this.state);
		this.enterRule(localctx, 38, VerumParser.RULE_protocol);
		let _la: number;
		try {
			let _alt: number;
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 484;
			this.match(VerumParser.T__21);
			this.state = 485;
			this.ident();
			this.state = 486;
			this.match(VerumParser.T__11);
			this.state = 490;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 58, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 487;
					this.sep();
					}
					}
				}
				this.state = 492;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 58, this._ctx);
			}
			this.state = 501;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 60, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 493;
					this.decl();
					this.state = 495;
					this._errHandler.sync(this);
					_alt = 1;
					do {
						switch (_alt) {
						case 1:
							{
							{
							this.state = 494;
							this.sep();
							}
							}
							break;
						default:
							throw new NoViableAltException(this);
						}
						this.state = 497;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 59, this._ctx);
					} while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER);
					}
					}
				}
				this.state = 503;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 60, this._ctx);
			}
			this.state = 517;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 4261433904) !== 0) || ((((_la - 32)) & ~0x1F) === 0 && ((1 << (_la - 32)) & 8910015) !== 0) || ((((_la - 67)) & ~0x1F) === 0 && ((1 << (_la - 67)) & 239) !== 0)) {
				{
				this.state = 504;
				this.stmt();
				this.state = 514;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 62, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 506;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 505;
							this.sep();
							}
							}
							this.state = 508;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===2 || _la===75);
						this.state = 510;
						this.stmt();
						}
						}
					}
					this.state = 516;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 62, this._ctx);
				}
				}
			}

			this.state = 522;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===2 || _la===75) {
				{
				{
				this.state = 519;
				this.sep();
				}
				}
				this.state = 524;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 525;
			this.match(VerumParser.T__12);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public decl(): DeclContext {
		let localctx: DeclContext = new DeclContext(this, this._ctx, this.state);
		this.enterRule(localctx, 40, VerumParser.RULE_decl);
		let _la: number;
		try {
			let _alt: number;
			this.state = 576;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 23:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 527;
				this.match(VerumParser.T__22);
				this.state = 528;
				this.ident();
				this.state = 529;
				this.fieldBlock();
				}
				break;
			case 24:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 531;
				this.match(VerumParser.T__23);
				this.state = 532;
				this.ident();
				this.state = 533;
				this.fieldBlock();
				}
				break;
			case 25:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 535;
				this.match(VerumParser.T__24);
				this.state = 536;
				this.ident();
				this.state = 537;
				this.fieldBlock();
				}
				break;
			case 26:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 539;
				this.match(VerumParser.T__25);
				this.state = 540;
				this.ident();
				this.state = 541;
				this.match(VerumParser.T__11);
				this.state = 545;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 65, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 542;
						this.fsep();
						}
						}
					}
					this.state = 547;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 65, this._ctx);
				}
				this.state = 561;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258135) !== 0) || _la===70 || _la===74) {
					{
					this.state = 548;
					this.event();
					this.state = 558;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 67, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 550;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 549;
								this.fsep();
								}
								}
								this.state = 552;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===6 || _la===75);
							this.state = 554;
							this.event();
							}
							}
						}
						this.state = 560;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 67, this._ctx);
					}
					}
				}

				this.state = 566;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===75) {
					{
					{
					this.state = 563;
					this.fsep();
					}
					}
					this.state = 568;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 569;
				this.match(VerumParser.T__12);
				}
				break;
			case 70:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 571;
				this.match(VerumParser.SETOPTIONS);
				this.state = 572;
				this.match(VerumParser.T__4);
				this.state = 573;
				this.expr();
				this.state = 574;
				this.match(VerumParser.T__6);
				}
				break;
			default:
				throw new NoViableAltException(this);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public stmt(): StmtContext {
		let localctx: StmtContext = new StmtContext(this, this._ctx, this.state);
		this.enterRule(localctx, 42, VerumParser.RULE_stmt);
		let _la: number;
		try {
			let _alt: number;
			this.state = 750;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 93, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 578;
				this.letItem();
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 579;
				this.fnItem();
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 580;
				this.ifStmt();
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 581;
				this.match(VerumParser.T__26);
				this.state = 582;
				this.expr();
				this.state = 583;
				this.match(VerumParser.T__27);
				this.state = 584;
				this.expr();
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 586;
				this.match(VerumParser.T__28);
				this.state = 587;
				this.expr();
				}
				break;
			case 6:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 588;
				this.match(VerumParser.T__29);
				this.state = 589;
				this.state_();
				this.state = 591;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				do {
					{
					{
					this.state = 590;
					this.invariant();
					}
					}
					this.state = 593;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				} while (_la===47);
				this.state = 595;
				this.match(VerumParser.T__30);
				this.state = 596;
				this.expr();
				this.state = 597;
				this.block();
				}
				break;
			case 7:
				this.enterOuterAlt(localctx, 7);
				{
				this.state = 599;
				this.match(VerumParser.T__31);
				this.state = 600;
				this.state_();
				this.state = 602;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				do {
					{
					{
					this.state = 601;
					this.invariant();
					}
					}
					this.state = 604;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				} while (_la===47);
				this.state = 606;
				this.match(VerumParser.T__30);
				this.state = 607;
				this.expr();
				this.state = 608;
				this.match(VerumParser.T__11);
				this.state = 612;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 73, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 609;
						this.sep();
						}
						}
					}
					this.state = 614;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 73, this._ctx);
				}
				this.state = 628;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===48) {
					{
					this.state = 615;
					this.handler();
					this.state = 625;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 75, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 617;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 616;
								this.sep();
								}
								}
								this.state = 619;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===2 || _la===75);
							this.state = 621;
							this.handler();
							}
							}
						}
						this.state = 627;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 75, this._ctx);
					}
					}
				}

				this.state = 633;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 77, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 630;
						this.sep();
						}
						}
					}
					this.state = 635;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 77, this._ctx);
				}
				this.state = 637;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===37) {
					{
					this.state = 636;
					this.reduceTimeout();
					}
				}

				this.state = 642;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===2 || _la===75) {
					{
					{
					this.state = 639;
					this.sep();
					}
					}
					this.state = 644;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 645;
				this.match(VerumParser.T__12);
				}
				break;
			case 8:
				this.enterOuterAlt(localctx, 8);
				{
				this.state = 647;
				this.match(VerumParser.T__32);
				this.state = 648;
				this.expr();
				this.state = 649;
				this.block();
				}
				break;
			case 9:
				this.enterOuterAlt(localctx, 9);
				{
				this.state = 651;
				this.match(VerumParser.T__33);
				this.state = 652;
				this.expr();
				this.state = 653;
				this.block();
				}
				break;
			case 10:
				this.enterOuterAlt(localctx, 10);
				{
				this.state = 655;
				this.match(VerumParser.T__34);
				this.state = 656;
				this.apiFun();
				this.state = 657;
				this.match(VerumParser.T__4);
				this.state = 666;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258135) !== 0) || _la===70 || _la===74) {
					{
					this.state = 658;
					this.ident();
					this.state = 663;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 659;
						this.match(VerumParser.T__5);
						this.state = 660;
						this.ident();
						}
						}
						this.state = 665;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 668;
				this.match(VerumParser.T__6);
				this.state = 669;
				this.clauses();
				this.state = 670;
				this.match(VerumParser.T__3);
				this.state = 671;
				this.ident();
				this.state = 673;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 672;
					this.block();
					}
				}

				}
				break;
			case 11:
				this.enterOuterAlt(localctx, 11);
				{
				this.state = 675;
				this.match(VerumParser.T__35);
				this.state = 676;
				this.match(VerumParser.T__11);
				this.state = 680;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 83, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 677;
						this.sep();
						}
						}
					}
					this.state = 682;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 83, this._ctx);
				}
				this.state = 696;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===48) {
					{
					this.state = 683;
					this.handler();
					this.state = 693;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 85, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 685;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 684;
								this.sep();
								}
								}
								this.state = 687;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===2 || _la===75);
							this.state = 689;
							this.handler();
							}
							}
						}
						this.state = 695;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 85, this._ctx);
					}
					}
				}

				this.state = 701;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 87, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 698;
						this.sep();
						}
						}
					}
					this.state = 703;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 87, this._ctx);
				}
				this.state = 711;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===37) {
					{
					this.state = 704;
					this.match(VerumParser.T__36);
					this.state = 705;
					this.expr();
					this.state = 706;
					this.match(VerumParser.T__37);
					this.state = 709;
					this._errHandler.sync(this);
					switch ( this._interp.adaptivePredict(this._input, 88, this._ctx) ) {
					case 1:
						{
						this.state = 707;
						this.block();
						}
						break;
					case 2:
						{
						this.state = 708;
						this.expr();
						}
						break;
					}
					}
				}

				this.state = 716;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===2 || _la===75) {
					{
					{
					this.state = 713;
					this.sep();
					}
					}
					this.state = 718;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 719;
				this.match(VerumParser.T__12);
				}
				break;
			case 12:
				this.enterOuterAlt(localctx, 12);
				{
				this.state = 720;
				this.match(VerumParser.T__38);
				this.state = 721;
				this.expr();
				}
				break;
			case 13:
				this.enterOuterAlt(localctx, 13);
				{
				this.state = 722;
				this.expr();
				this.state = 723;
				this.match(VerumParser.T__39);
				this.state = 724;
				this.pubNames();
				this.state = 725;
				this.clauses();
				this.state = 727;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 726;
					this.block();
					}
				}

				}
				break;
			case 14:
				this.enterOuterAlt(localctx, 14);
				{
				this.state = 729;
				this.expr();
				this.state = 730;
				this.match(VerumParser.T__40);
				this.state = 731;
				this.expr();
				this.state = 732;
				this.clauses();
				this.state = 734;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 733;
					this.block();
					}
				}

				}
				break;
			case 15:
				this.enterOuterAlt(localctx, 15);
				{
				this.state = 736;
				this.postfix();
				this.state = 737;
				this.match(VerumParser.T__41);
				this.state = 738;
				this.expr();
				this.state = 739;
				this.match(VerumParser.T__42);
				this.state = 740;
				this.match(VerumParser.T__9);
				this.state = 741;
				this.expr();
				}
				break;
			case 16:
				this.enterOuterAlt(localctx, 16);
				{
				this.state = 743;
				this.postfix();
				this.state = 744;
				this.match(VerumParser.T__18);
				this.state = 745;
				this.ident();
				this.state = 746;
				this.match(VerumParser.T__9);
				this.state = 747;
				this.expr();
				}
				break;
			case 17:
				this.enterOuterAlt(localctx, 17);
				{
				this.state = 749;
				this.expr();
				}
				break;
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public ifStmt(): IfStmtContext {
		let localctx: IfStmtContext = new IfStmtContext(this, this._ctx, this.state);
		this.enterRule(localctx, 44, VerumParser.RULE_ifStmt);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 752;
			this.match(VerumParser.T__43);
			this.state = 753;
			this.expr();
			this.state = 754;
			this.block();
			this.state = 760;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===38) {
				{
				this.state = 755;
				this.match(VerumParser.T__37);
				this.state = 758;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 44:
					{
					this.state = 756;
					this.ifStmt();
					}
					break;
				case 12:
					{
					this.state = 757;
					this.block();
					}
					break;
				default:
					throw new NoViableAltException(this);
				}
				}
			}

			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public clauses(): ClausesContext {
		let localctx: ClausesContext = new ClausesContext(this, this._ctx, this.state);
		this.enterRule(localctx, 46, VerumParser.RULE_clauses);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 764;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===45) {
				{
				this.state = 762;
				this.match(VerumParser.T__44);
				this.state = 763;
				this.block();
				}
			}

			this.state = 768;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===46) {
				{
				this.state = 766;
				this.match(VerumParser.T__45);
				this.state = 767;
				this.expr();
				}
			}

			this.state = 777;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===37) {
				{
				this.state = 770;
				this.match(VerumParser.T__36);
				this.state = 771;
				this.expr();
				this.state = 772;
				this.match(VerumParser.T__37);
				this.state = 775;
				this._errHandler.sync(this);
				switch ( this._interp.adaptivePredict(this._input, 98, this._ctx) ) {
				case 1:
					{
					this.state = 773;
					this.block();
					}
					break;
				case 2:
					{
					this.state = 774;
					this.expr();
					}
					break;
				}
				}
			}

			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public apiFun(): ApiFunContext {
		let localctx: ApiFunContext = new ApiFunContext(this, this._ctx, this.state);
		this.enterRule(localctx, 48, VerumParser.RULE_apiFun);
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 779;
			this.ident();
			this.state = 780;
			this.match(VerumParser.T__18);
			this.state = 781;
			this.ident();
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public state_(): StateContext {
		let localctx: StateContext = new StateContext(this, this._ctx, this.state);
		this.enterRule(localctx, 50, VerumParser.RULE_state);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 783;
			this.match(VerumParser.T__4);
			this.state = 797;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258135) !== 0) || _la===70 || _la===74) {
				{
				this.state = 784;
				this.ident();
				this.state = 785;
				this.match(VerumParser.T__9);
				this.state = 786;
				this.expr();
				this.state = 794;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 787;
					this.match(VerumParser.T__5);
					this.state = 788;
					this.ident();
					this.state = 789;
					this.match(VerumParser.T__9);
					this.state = 790;
					this.expr();
					}
					}
					this.state = 796;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				}
			}

			this.state = 799;
			this.match(VerumParser.T__6);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public invariant(): InvariantContext {
		let localctx: InvariantContext = new InvariantContext(this, this._ctx, this.state);
		this.enterRule(localctx, 52, VerumParser.RULE_invariant);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 801;
			this.match(VerumParser.T__46);
			this.state = 802;
			this.expr();
			this.state = 807;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===6) {
				{
				{
				this.state = 803;
				this.match(VerumParser.T__5);
				this.state = 804;
				this.expr();
				}
				}
				this.state = 809;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public pubNames(): PubNamesContext {
		let localctx: PubNamesContext = new PubNamesContext(this, this._ctx, this.state);
		this.enterRule(localctx, 54, VerumParser.RULE_pubNames);
		let _la: number;
		try {
			this.state = 823;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 4:
			case 25:
			case 26:
			case 28:
			case 31:
			case 33:
			case 34:
			case 35:
			case 37:
			case 39:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 70:
			case 74:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 810;
				this.ident();
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 811;
				this.match(VerumParser.T__4);
				this.state = 820;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258135) !== 0) || _la===70 || _la===74) {
					{
					this.state = 812;
					this.ident();
					this.state = 817;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 813;
						this.match(VerumParser.T__5);
						this.state = 814;
						this.ident();
						}
						}
						this.state = 819;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 822;
				this.match(VerumParser.T__6);
				}
				break;
			default:
				throw new NoViableAltException(this);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public handler(): HandlerContext {
		let localctx: HandlerContext = new HandlerContext(this, this._ctx, this.state);
		this.enterRule(localctx, 56, VerumParser.RULE_handler);
		let _la: number;
		try {
			this.state = 865;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 112, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 825;
				this.match(VerumParser.T__47);
				this.state = 826;
				this.match(VerumParser.T__23);
				this.state = 827;
				this.apiFun();
				this.state = 828;
				this.match(VerumParser.T__4);
				this.state = 837;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258135) !== 0) || _la===70 || _la===74) {
					{
					this.state = 829;
					this.ident();
					this.state = 834;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 830;
						this.match(VerumParser.T__5);
						this.state = 831;
						this.ident();
						}
						}
						this.state = 836;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 839;
				this.match(VerumParser.T__6);
				this.state = 840;
				this.clauses();
				this.state = 841;
				this.match(VerumParser.T__3);
				this.state = 842;
				this.ident();
				this.state = 843;
				this.block();
				this.state = 846;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===49) {
					{
					this.state = 844;
					this.match(VerumParser.T__48);
					this.state = 845;
					this.block();
					}
				}

				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 848;
				this.match(VerumParser.T__47);
				this.state = 849;
				this.expr();
				this.state = 851;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 850;
					this.block();
					}
				}

				this.state = 853;
				this.match(VerumParser.T__39);
				this.state = 854;
				this.pubNames();
				this.state = 857;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===50) {
					{
					this.state = 855;
					this.match(VerumParser.T__49);
					this.state = 856;
					this.expr();
					}
				}

				this.state = 859;
				this.clauses();
				this.state = 860;
				this.block();
				this.state = 863;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===49) {
					{
					this.state = 861;
					this.match(VerumParser.T__48);
					this.state = 862;
					this.block();
					}
				}

				}
				break;
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public reduceTimeout(): ReduceTimeoutContext {
		let localctx: ReduceTimeoutContext = new ReduceTimeoutContext(this, this._ctx, this.state);
		this.enterRule(localctx, 58, VerumParser.RULE_reduceTimeout);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 867;
			this.match(VerumParser.T__36);
			this.state = 868;
			this.expr();
			this.state = 869;
			this.match(VerumParser.T__37);
			this.state = 870;
			this.expr();
			this.state = 871;
			this.match(VerumParser.T__39);
			this.state = 872;
			this.match(VerumParser.T__4);
			this.state = 873;
			this.match(VerumParser.T__6);
			this.state = 875;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===12) {
				{
				this.state = 874;
				this.block();
				}
			}

			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public expr(): ExprContext {
		let localctx: ExprContext = new ExprContext(this, this._ctx, this.state);
		this.enterRule(localctx, 60, VerumParser.RULE_expr);
		try {
			this.state = 885;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 14:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 877;
				this.match(VerumParser.T__13);
				this.state = 878;
				this.params();
				this.state = 882;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 12:
					{
					this.state = 879;
					this.block();
					}
					break;
				case 51:
					{
					this.state = 880;
					this.match(VerumParser.T__50);
					this.state = 881;
					this.body();
					}
					break;
				default:
					throw new NoViableAltException(this);
				}
				}
				break;
			case 4:
			case 5:
			case 12:
			case 25:
			case 26:
			case 28:
			case 31:
			case 33:
			case 34:
			case 35:
			case 37:
			case 39:
			case 42:
			case 44:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 55:
			case 67:
			case 68:
			case 69:
			case 70:
			case 72:
			case 73:
			case 74:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 884;
				this.pipe();
				}
				break;
			default:
				throw new NoViableAltException(this);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public body(): BodyContext {
		let localctx: BodyContext = new BodyContext(this, this._ctx, this.state);
		this.enterRule(localctx, 62, VerumParser.RULE_body);
		try {
			this.state = 889;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 116, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 887;
				this.block();
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 888;
				this.expr();
				}
				break;
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public pipe(): PipeContext {
		let localctx: PipeContext = new PipeContext(this, this._ctx, this.state);
		this.enterRule(localctx, 64, VerumParser.RULE_pipe);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 891;
			this.orE();
			this.state = 896;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===52) {
				{
				{
				this.state = 892;
				this.match(VerumParser.T__51);
				this.state = 893;
				this.orE();
				}
				}
				this.state = 898;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public orE(): OrEContext {
		let localctx: OrEContext = new OrEContext(this, this._ctx, this.state);
		this.enterRule(localctx, 66, VerumParser.RULE_orE);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 899;
			this.andE();
			this.state = 904;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===53) {
				{
				{
				this.state = 900;
				this.match(VerumParser.T__52);
				this.state = 901;
				this.andE();
				}
				}
				this.state = 906;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public andE(): AndEContext {
		let localctx: AndEContext = new AndEContext(this, this._ctx, this.state);
		this.enterRule(localctx, 68, VerumParser.RULE_andE);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 907;
			this.notE();
			this.state = 912;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===54) {
				{
				{
				this.state = 908;
				this.match(VerumParser.T__53);
				this.state = 909;
				this.notE();
				}
				}
				this.state = 914;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public notE(): NotEContext {
		let localctx: NotEContext = new NotEContext(this, this._ctx, this.state);
		this.enterRule(localctx, 70, VerumParser.RULE_notE);
		try {
			this.state = 918;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 55:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 915;
				this.match(VerumParser.T__54);
				this.state = 916;
				this.notE();
				}
				break;
			case 4:
			case 5:
			case 12:
			case 25:
			case 26:
			case 28:
			case 31:
			case 33:
			case 34:
			case 35:
			case 37:
			case 39:
			case 42:
			case 44:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 67:
			case 68:
			case 69:
			case 70:
			case 72:
			case 73:
			case 74:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 917;
				this.cmpE();
				}
				break;
			default:
				throw new NoViableAltException(this);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public cmpE(): CmpEContext {
		let localctx: CmpEContext = new CmpEContext(this, this._ctx, this.state);
		this.enterRule(localctx, 72, VerumParser.RULE_cmpE);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 920;
			this.addE();
			this.state = 923;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (((((_la - 56)) & ~0x1F) === 0 && ((1 << (_la - 56)) & 63) !== 0)) {
				{
				this.state = 921;
				_la = this._input.LA(1);
				if(!(((((_la - 56)) & ~0x1F) === 0 && ((1 << (_la - 56)) & 63) !== 0))) {
				this._errHandler.recoverInline(this);
				}
				else {
					this._errHandler.reportMatch(this);
				    this.consume();
				}
				this.state = 922;
				this.addE();
				}
			}

			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public addE(): AddEContext {
		let localctx: AddEContext = new AddEContext(this, this._ctx, this.state);
		this.enterRule(localctx, 74, VerumParser.RULE_addE);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 925;
			this.mulE();
			this.state = 930;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===62 || _la===63) {
				{
				{
				this.state = 926;
				_la = this._input.LA(1);
				if(!(_la===62 || _la===63)) {
				this._errHandler.recoverInline(this);
				}
				else {
					this._errHandler.reportMatch(this);
				    this.consume();
				}
				this.state = 927;
				this.mulE();
				}
				}
				this.state = 932;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public mulE(): MulEContext {
		let localctx: MulEContext = new MulEContext(this, this._ctx, this.state);
		this.enterRule(localctx, 76, VerumParser.RULE_mulE);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 933;
			this.postfix();
			this.state = 938;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (((((_la - 64)) & ~0x1F) === 0 && ((1 << (_la - 64)) & 7) !== 0)) {
				{
				{
				this.state = 934;
				_la = this._input.LA(1);
				if(!(((((_la - 64)) & ~0x1F) === 0 && ((1 << (_la - 64)) & 7) !== 0))) {
				this._errHandler.recoverInline(this);
				}
				else {
					this._errHandler.reportMatch(this);
				    this.consume();
				}
				this.state = 935;
				this.postfix();
				}
				}
				this.state = 940;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public postfix(): PostfixContext {
		let localctx: PostfixContext = new PostfixContext(this, this._ctx, this.state);
		this.enterRule(localctx, 78, VerumParser.RULE_postfix);
		try {
			let _alt: number;
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 941;
			this.atom();
			this.state = 951;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 125, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					this.state = 949;
					this._errHandler.sync(this);
					switch (this._input.LA(1)) {
					case 19:
						{
						this.state = 942;
						this.match(VerumParser.T__18);
						this.state = 943;
						this.ident();
						}
						break;
					case 5:
						{
						this.state = 944;
						this.args();
						}
						break;
					case 42:
						{
						this.state = 945;
						this.match(VerumParser.T__41);
						this.state = 946;
						this.expr();
						this.state = 947;
						this.match(VerumParser.T__42);
						}
						break;
					default:
						throw new NoViableAltException(this);
					}
					}
				}
				this.state = 953;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 125, this._ctx);
			}
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public args(): ArgsContext {
		let localctx: ArgsContext = new ArgsContext(this, this._ctx, this.state);
		this.enterRule(localctx, 80, VerumParser.RULE_args);
		let _la: number;
		try {
			let _alt: number;
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 954;
			this.match(VerumParser.T__4);
			this.state = 966;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518700080) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 4454999) !== 0) || ((((_la - 67)) & ~0x1F) === 0 && ((1 << (_la - 67)) & 239) !== 0)) {
				{
				this.state = 955;
				this.arg();
				this.state = 960;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 126, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 956;
						this.match(VerumParser.T__5);
						this.state = 957;
						this.arg();
						}
						}
					}
					this.state = 962;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 126, this._ctx);
				}
				this.state = 964;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===6) {
					{
					this.state = 963;
					this.match(VerumParser.T__5);
					}
				}

				}
			}

			this.state = 968;
			this.match(VerumParser.T__6);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public arg(): ArgContext {
		let localctx: ArgContext = new ArgContext(this, this._ctx, this.state);
		this.enterRule(localctx, 82, VerumParser.RULE_arg);
		try {
			this.state = 973;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 21:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 970;
				this.match(VerumParser.T__20);
				this.state = 971;
				this.expr();
				}
				break;
			case 4:
			case 5:
			case 12:
			case 14:
			case 25:
			case 26:
			case 28:
			case 31:
			case 33:
			case 34:
			case 35:
			case 37:
			case 39:
			case 42:
			case 44:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 55:
			case 67:
			case 68:
			case 69:
			case 70:
			case 72:
			case 73:
			case 74:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 972;
				this.expr();
				}
				break;
			default:
				throw new NoViableAltException(this);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public atom(): AtomContext {
		let localctx: AtomContext = new AtomContext(this, this._ctx, this.state);
		this.enterRule(localctx, 84, VerumParser.RULE_atom);
		let _la: number;
		try {
			let _alt: number;
			this.state = 1061;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 140, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 975;
				this.match(VerumParser.NUMBER);
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 976;
				this.match(VerumParser.STRING);
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 977;
				this.match(VerumParser.T__66);
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 978;
				this.match(VerumParser.T__67);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 979;
				this.match(VerumParser.T__4);
				this.state = 980;
				this.match(VerumParser.T__6);
				}
				break;
			case 6:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 981;
				this.match(VerumParser.T__4);
				this.state = 982;
				this.expr();
				this.state = 987;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 130, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 983;
						this.match(VerumParser.T__5);
						this.state = 984;
						this.expr();
						}
						}
					}
					this.state = 989;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 130, this._ctx);
				}
				this.state = 991;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===6) {
					{
					this.state = 990;
					this.match(VerumParser.T__5);
					}
				}

				this.state = 993;
				this.match(VerumParser.T__6);
				}
				break;
			case 7:
				this.enterOuterAlt(localctx, 7);
				{
				this.state = 995;
				this.match(VerumParser.T__41);
				this.state = 1007;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518700080) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 4454999) !== 0) || ((((_la - 67)) & ~0x1F) === 0 && ((1 << (_la - 67)) & 239) !== 0)) {
					{
					this.state = 996;
					this.arg();
					this.state = 1001;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 132, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 997;
							this.match(VerumParser.T__5);
							this.state = 998;
							this.arg();
							}
							}
						}
						this.state = 1003;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 132, this._ctx);
					}
					this.state = 1005;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					if (_la===6) {
						{
						this.state = 1004;
						this.match(VerumParser.T__5);
						}
					}

					}
				}

				this.state = 1009;
				this.match(VerumParser.T__42);
				}
				break;
			case 8:
				this.enterOuterAlt(localctx, 8);
				{
				this.state = 1010;
				this.record();
				}
				break;
			case 9:
				this.enterOuterAlt(localctx, 9);
				{
				this.state = 1011;
				this.ident();
				this.state = 1012;
				this.record();
				}
				break;
			case 10:
				this.enterOuterAlt(localctx, 10);
				{
				this.state = 1014;
				this.match(VerumParser.T__43);
				this.state = 1015;
				this.expr();
				this.state = 1016;
				this.block();
				this.state = 1017;
				this.match(VerumParser.T__37);
				this.state = 1025;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===44) {
					{
					{
					this.state = 1018;
					this.match(VerumParser.T__43);
					this.state = 1019;
					this.expr();
					this.state = 1020;
					this.block();
					this.state = 1021;
					this.match(VerumParser.T__37);
					}
					}
					this.state = 1027;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1028;
				this.block();
				}
				break;
			case 11:
				this.enterOuterAlt(localctx, 11);
				{
				this.state = 1030;
				this.match(VerumParser.T__68);
				this.state = 1031;
				this.expr();
				this.state = 1032;
				this.match(VerumParser.T__11);
				this.state = 1036;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===75) {
					{
					{
					this.state = 1033;
					this.fsep();
					}
					}
					this.state = 1038;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1039;
				this.arm();
				this.state = 1049;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 138, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 1041;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 1040;
							this.fsep();
							}
							}
							this.state = 1043;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===75);
						this.state = 1045;
						this.arm();
						}
						}
					}
					this.state = 1051;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 138, this._ctx);
				}
				this.state = 1055;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===75) {
					{
					{
					this.state = 1052;
					this.fsep();
					}
					}
					this.state = 1057;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1058;
				this.match(VerumParser.T__12);
				}
				break;
			case 12:
				this.enterOuterAlt(localctx, 12);
				{
				this.state = 1060;
				this.ident();
				}
				break;
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public record(): RecordContext {
		let localctx: RecordContext = new RecordContext(this, this._ctx, this.state);
		this.enterRule(localctx, 86, VerumParser.RULE_record);
		let _la: number;
		try {
			let _alt: number;
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 1063;
			this.match(VerumParser.T__11);
			this.state = 1067;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 141, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 1064;
					this.fsep();
					}
					}
				}
				this.state = 1069;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 141, this._ctx);
			}
			this.state = 1083;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518679568) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258135) !== 0) || _la===70 || _la===74) {
				{
				this.state = 1070;
				this.rfield();
				this.state = 1080;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 143, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 1072;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 1071;
							this.fsep();
							}
							}
							this.state = 1074;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===75);
						this.state = 1076;
						this.rfield();
						}
						}
					}
					this.state = 1082;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 143, this._ctx);
				}
				}
			}

			this.state = 1088;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===6 || _la===75) {
				{
				{
				this.state = 1085;
				this.fsep();
				}
				}
				this.state = 1090;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 1091;
			this.match(VerumParser.T__12);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public rfield(): RfieldContext {
		let localctx: RfieldContext = new RfieldContext(this, this._ctx, this.state);
		this.enterRule(localctx, 88, VerumParser.RULE_rfield);
		try {
			this.state = 1100;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 146, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1093;
				this.match(VerumParser.T__20);
				this.state = 1094;
				this.expr();
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1095;
				this.ident();
				this.state = 1096;
				this.match(VerumParser.T__15);
				this.state = 1097;
				this.expr();
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1099;
				this.ident();
				}
				break;
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public arm(): ArmContext {
		let localctx: ArmContext = new ArmContext(this, this._ctx, this.state);
		this.enterRule(localctx, 90, VerumParser.RULE_arm);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 1102;
			this.mpat();
			this.state = 1105;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===44) {
				{
				this.state = 1103;
				this.match(VerumParser.T__43);
				this.state = 1104;
				this.expr();
				}
			}

			this.state = 1107;
			this.match(VerumParser.T__50);
			this.state = 1108;
			this.body();
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public mpat(): MpatContext {
		let localctx: MpatContext = new MpatContext(this, this._ctx, this.state);
		this.enterRule(localctx, 92, VerumParser.RULE_mpat);
		let _la: number;
		try {
			let _alt: number;
			this.state = 1160;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 11:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1110;
				this.match(VerumParser.T__10);
				}
				break;
			case 72:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1111;
				this.match(VerumParser.NUMBER);
				}
				break;
			case 67:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1112;
				this.match(VerumParser.T__66);
				}
				break;
			case 68:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 1113;
				this.match(VerumParser.T__67);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 1114;
				this.match(VerumParser.T__4);
				this.state = 1115;
				this.mpat();
				this.state = 1120;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 1116;
					this.match(VerumParser.T__5);
					this.state = 1117;
					this.mpat();
					}
					}
					this.state = 1122;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1123;
				this.match(VerumParser.T__6);
				}
				break;
			case 4:
			case 25:
			case 26:
			case 28:
			case 31:
			case 33:
			case 34:
			case 35:
			case 37:
			case 39:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 70:
			case 74:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 1125;
				this.ident();
				this.state = 1158;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 5:
					{
					this.state = 1126;
					this.match(VerumParser.T__4);
					this.state = 1127;
					this.mpat();
					this.state = 1128;
					this.match(VerumParser.T__6);
					}
					break;
				case 12:
					{
					this.state = 1130;
					this.match(VerumParser.T__11);
					this.state = 1134;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6 || _la===75) {
						{
						{
						this.state = 1131;
						this.fsep();
						}
						}
						this.state = 1136;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					this.state = 1137;
					this.fpat();
					this.state = 1147;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 151, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 1139;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 1138;
								this.fsep();
								}
								}
								this.state = 1141;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===6 || _la===75);
							this.state = 1143;
							this.fpat();
							}
							}
						}
						this.state = 1149;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 151, this._ctx);
					}
					this.state = 1153;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6 || _la===75) {
						{
						{
						this.state = 1150;
						this.fsep();
						}
						}
						this.state = 1155;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					this.state = 1156;
					this.match(VerumParser.T__12);
					}
					break;
				case 6:
				case 7:
				case 13:
				case 44:
				case 51:
				case 75:
					break;
				default:
					break;
				}
				}
				break;
			default:
				throw new NoViableAltException(this);
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public fpat(): FpatContext {
		let localctx: FpatContext = new FpatContext(this, this._ctx, this.state);
		this.enterRule(localctx, 94, VerumParser.RULE_fpat);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 1162;
			this.ident();
			this.state = 1165;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===16) {
				{
				this.state = 1163;
				this.match(VerumParser.T__15);
				this.state = 1164;
				this.mpat();
				}
			}

			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}
	// @RuleVersion(0)
	public ident(): IdentContext {
		let localctx: IdentContext = new IdentContext(this, this._ctx, this.state);
		this.enterRule(localctx, 96, VerumParser.RULE_ident);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 1167;
			_la = this._input.LA(1);
			if(!((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258135) !== 0) || _la===70 || _la===74)) {
			this._errHandler.recoverInline(this);
			}
			else {
				this._errHandler.reportMatch(this);
			    this.consume();
			}
			}
		}
		catch (re) {
			if (re instanceof RecognitionException) {
				localctx.exception = re;
				this._errHandler.reportError(this, re);
				this._errHandler.recover(this, re);
			} else {
				throw re;
			}
		}
		finally {
			this.exitRule();
		}
		return localctx;
	}

	public static readonly _serializedATN: number[] = [4,1,77,1170,2,0,7,0,
	2,1,7,1,2,2,7,2,2,3,7,3,2,4,7,4,2,5,7,5,2,6,7,6,2,7,7,7,2,8,7,8,2,9,7,9,
	2,10,7,10,2,11,7,11,2,12,7,12,2,13,7,13,2,14,7,14,2,15,7,15,2,16,7,16,2,
	17,7,17,2,18,7,18,2,19,7,19,2,20,7,20,2,21,7,21,2,22,7,22,2,23,7,23,2,24,
	7,24,2,25,7,25,2,26,7,26,2,27,7,27,2,28,7,28,2,29,7,29,2,30,7,30,2,31,7,
	31,2,32,7,32,2,33,7,33,2,34,7,34,2,35,7,35,2,36,7,36,2,37,7,37,2,38,7,38,
	2,39,7,39,2,40,7,40,2,41,7,41,2,42,7,42,2,43,7,43,2,44,7,44,2,45,7,45,2,
	46,7,46,2,47,7,47,2,48,7,48,1,0,5,0,100,8,0,10,0,12,0,103,9,0,1,0,1,0,1,
	0,4,0,108,8,0,11,0,12,0,109,1,0,1,0,5,0,114,8,0,10,0,12,0,117,9,0,1,0,5,
	0,120,8,0,10,0,12,0,123,9,0,1,0,1,0,1,1,1,1,1,2,1,2,1,2,1,2,1,2,1,2,1,2,
	1,2,5,2,137,8,2,10,2,12,2,140,9,2,1,2,1,2,3,2,144,8,2,1,2,3,2,147,8,2,1,
	2,1,2,3,2,151,8,2,1,2,1,2,3,2,155,8,2,1,2,1,2,3,2,159,8,2,1,2,1,2,1,2,3,
	2,164,8,2,1,3,1,3,1,3,1,3,1,3,1,4,1,4,1,4,1,4,1,4,1,4,5,4,177,8,4,10,4,
	12,4,180,9,4,3,4,182,8,4,1,4,1,4,1,4,5,4,187,8,4,10,4,12,4,190,9,4,1,4,
	1,4,4,4,194,8,4,11,4,12,4,195,1,4,1,4,5,4,200,8,4,10,4,12,4,203,9,4,1,4,
	5,4,206,8,4,10,4,12,4,209,9,4,1,4,1,4,3,4,213,8,4,1,5,1,5,1,5,1,5,1,5,3,
	5,220,8,5,1,5,1,5,1,5,3,5,225,8,5,1,6,1,6,1,6,1,6,5,6,231,8,6,10,6,12,6,
	234,9,6,3,6,236,8,6,1,6,1,6,1,7,1,7,1,7,3,7,243,8,7,1,8,1,8,5,8,247,8,8,
	10,8,12,8,250,9,8,1,8,1,8,4,8,254,8,8,11,8,12,8,255,1,8,1,8,5,8,260,8,8,
	10,8,12,8,263,9,8,3,8,265,8,8,1,8,5,8,268,8,8,10,8,12,8,271,9,8,1,8,1,8,
	1,9,1,9,1,10,1,10,1,10,1,10,3,10,281,8,10,1,10,1,10,1,10,4,10,286,8,10,
	11,10,12,10,287,1,10,1,10,1,10,3,10,293,8,10,1,11,1,11,1,11,5,11,298,8,
	11,10,11,12,11,301,9,11,1,11,1,11,4,11,305,8,11,11,11,12,11,306,1,11,1,
	11,5,11,311,8,11,10,11,12,11,314,9,11,1,11,5,11,317,8,11,10,11,12,11,320,
	9,11,1,11,1,11,1,11,1,11,1,11,1,11,3,11,328,8,11,1,12,1,12,1,12,1,12,1,
	13,1,13,1,13,1,13,3,13,338,8,13,1,13,1,13,1,13,1,13,5,13,344,8,13,10,13,
	12,13,347,9,13,1,13,1,13,1,13,3,13,352,8,13,1,13,1,13,5,13,356,8,13,10,
	13,12,13,359,9,13,1,13,1,13,1,13,1,13,1,13,1,13,5,13,367,8,13,10,13,12,
	13,370,9,13,1,13,1,13,1,13,1,13,5,13,376,8,13,10,13,12,13,379,9,13,1,13,
	1,13,4,13,383,8,13,11,13,12,13,384,1,13,1,13,5,13,389,8,13,10,13,12,13,
	392,9,13,1,13,5,13,395,8,13,10,13,12,13,398,9,13,1,13,1,13,1,13,1,13,1,
	13,5,13,405,8,13,10,13,12,13,408,9,13,1,13,1,13,1,13,1,13,5,13,414,8,13,
	10,13,12,13,417,9,13,1,13,1,13,3,13,421,8,13,3,13,423,8,13,1,14,1,14,3,
	14,427,8,14,1,15,1,15,1,15,1,15,1,16,1,16,5,16,435,8,16,10,16,12,16,438,
	9,16,1,16,1,16,4,16,442,8,16,11,16,12,16,443,1,16,1,16,5,16,448,8,16,10,
	16,12,16,451,9,16,3,16,453,8,16,1,16,5,16,456,8,16,10,16,12,16,459,9,16,
	1,16,1,16,1,17,1,17,1,17,1,17,1,17,1,17,3,17,469,8,17,1,18,1,18,1,18,1,
	18,1,18,5,18,476,8,18,10,18,12,18,479,9,18,3,18,481,8,18,1,18,1,18,1,19,
	1,19,1,19,1,19,5,19,489,8,19,10,19,12,19,492,9,19,1,19,1,19,4,19,496,8,
	19,11,19,12,19,497,5,19,500,8,19,10,19,12,19,503,9,19,1,19,1,19,4,19,507,
	8,19,11,19,12,19,508,1,19,1,19,5,19,513,8,19,10,19,12,19,516,9,19,3,19,
	518,8,19,1,19,5,19,521,8,19,10,19,12,19,524,9,19,1,19,1,19,1,20,1,20,1,
	20,1,20,1,20,1,20,1,20,1,20,1,20,1,20,1,20,1,20,1,20,1,20,1,20,1,20,5,20,
	544,8,20,10,20,12,20,547,9,20,1,20,1,20,4,20,551,8,20,11,20,12,20,552,1,
	20,1,20,5,20,557,8,20,10,20,12,20,560,9,20,3,20,562,8,20,1,20,5,20,565,
	8,20,10,20,12,20,568,9,20,1,20,1,20,1,20,1,20,1,20,1,20,1,20,3,20,577,8,
	20,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,4,21,
	592,8,21,11,21,12,21,593,1,21,1,21,1,21,1,21,1,21,1,21,1,21,4,21,603,8,
	21,11,21,12,21,604,1,21,1,21,1,21,1,21,5,21,611,8,21,10,21,12,21,614,9,
	21,1,21,1,21,4,21,618,8,21,11,21,12,21,619,1,21,1,21,5,21,624,8,21,10,21,
	12,21,627,9,21,3,21,629,8,21,1,21,5,21,632,8,21,10,21,12,21,635,9,21,1,
	21,3,21,638,8,21,1,21,5,21,641,8,21,10,21,12,21,644,9,21,1,21,1,21,1,21,
	1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,5,21,662,
	8,21,10,21,12,21,665,9,21,3,21,667,8,21,1,21,1,21,1,21,1,21,1,21,3,21,674,
	8,21,1,21,1,21,1,21,5,21,679,8,21,10,21,12,21,682,9,21,1,21,1,21,4,21,686,
	8,21,11,21,12,21,687,1,21,1,21,5,21,692,8,21,10,21,12,21,695,9,21,3,21,
	697,8,21,1,21,5,21,700,8,21,10,21,12,21,703,9,21,1,21,1,21,1,21,1,21,1,
	21,3,21,710,8,21,3,21,712,8,21,1,21,5,21,715,8,21,10,21,12,21,718,9,21,
	1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,3,21,728,8,21,1,21,1,21,1,21,1,
	21,1,21,3,21,735,8,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,
	1,21,1,21,1,21,1,21,3,21,751,8,21,1,22,1,22,1,22,1,22,1,22,1,22,3,22,759,
	8,22,3,22,761,8,22,1,23,1,23,3,23,765,8,23,1,23,1,23,3,23,769,8,23,1,23,
	1,23,1,23,1,23,1,23,3,23,776,8,23,3,23,778,8,23,1,24,1,24,1,24,1,24,1,25,
	1,25,1,25,1,25,1,25,1,25,1,25,1,25,1,25,5,25,793,8,25,10,25,12,25,796,9,
	25,3,25,798,8,25,1,25,1,25,1,26,1,26,1,26,1,26,5,26,806,8,26,10,26,12,26,
	809,9,26,1,27,1,27,1,27,1,27,1,27,5,27,816,8,27,10,27,12,27,819,9,27,3,
	27,821,8,27,1,27,3,27,824,8,27,1,28,1,28,1,28,1,28,1,28,1,28,1,28,5,28,
	833,8,28,10,28,12,28,836,9,28,3,28,838,8,28,1,28,1,28,1,28,1,28,1,28,1,
	28,1,28,3,28,847,8,28,1,28,1,28,1,28,3,28,852,8,28,1,28,1,28,1,28,1,28,
	3,28,858,8,28,1,28,1,28,1,28,1,28,3,28,864,8,28,3,28,866,8,28,1,29,1,29,
	1,29,1,29,1,29,1,29,1,29,1,29,3,29,876,8,29,1,30,1,30,1,30,1,30,1,30,3,
	30,883,8,30,1,30,3,30,886,8,30,1,31,1,31,3,31,890,8,31,1,32,1,32,1,32,5,
	32,895,8,32,10,32,12,32,898,9,32,1,33,1,33,1,33,5,33,903,8,33,10,33,12,
	33,906,9,33,1,34,1,34,1,34,5,34,911,8,34,10,34,12,34,914,9,34,1,35,1,35,
	1,35,3,35,919,8,35,1,36,1,36,1,36,3,36,924,8,36,1,37,1,37,1,37,5,37,929,
	8,37,10,37,12,37,932,9,37,1,38,1,38,1,38,5,38,937,8,38,10,38,12,38,940,
	9,38,1,39,1,39,1,39,1,39,1,39,1,39,1,39,1,39,5,39,950,8,39,10,39,12,39,
	953,9,39,1,40,1,40,1,40,1,40,5,40,959,8,40,10,40,12,40,962,9,40,1,40,3,
	40,965,8,40,3,40,967,8,40,1,40,1,40,1,41,1,41,1,41,3,41,974,8,41,1,42,1,
	42,1,42,1,42,1,42,1,42,1,42,1,42,1,42,1,42,5,42,986,8,42,10,42,12,42,989,
	9,42,1,42,3,42,992,8,42,1,42,1,42,1,42,1,42,1,42,1,42,5,42,1000,8,42,10,
	42,12,42,1003,9,42,1,42,3,42,1006,8,42,3,42,1008,8,42,1,42,1,42,1,42,1,
	42,1,42,1,42,1,42,1,42,1,42,1,42,1,42,1,42,1,42,1,42,5,42,1024,8,42,10,
	42,12,42,1027,9,42,1,42,1,42,1,42,1,42,1,42,1,42,5,42,1035,8,42,10,42,12,
	42,1038,9,42,1,42,1,42,4,42,1042,8,42,11,42,12,42,1043,1,42,1,42,5,42,1048,
	8,42,10,42,12,42,1051,9,42,1,42,5,42,1054,8,42,10,42,12,42,1057,9,42,1,
	42,1,42,1,42,3,42,1062,8,42,1,43,1,43,5,43,1066,8,43,10,43,12,43,1069,9,
	43,1,43,1,43,4,43,1073,8,43,11,43,12,43,1074,1,43,1,43,5,43,1079,8,43,10,
	43,12,43,1082,9,43,3,43,1084,8,43,1,43,5,43,1087,8,43,10,43,12,43,1090,
	9,43,1,43,1,43,1,44,1,44,1,44,1,44,1,44,1,44,1,44,3,44,1101,8,44,1,45,1,
	45,1,45,3,45,1106,8,45,1,45,1,45,1,45,1,46,1,46,1,46,1,46,1,46,1,46,1,46,
	1,46,5,46,1119,8,46,10,46,12,46,1122,9,46,1,46,1,46,1,46,1,46,1,46,1,46,
	1,46,1,46,1,46,5,46,1133,8,46,10,46,12,46,1136,9,46,1,46,1,46,4,46,1140,
	8,46,11,46,12,46,1141,1,46,1,46,5,46,1146,8,46,10,46,12,46,1149,9,46,1,
	46,5,46,1152,8,46,10,46,12,46,1155,9,46,1,46,1,46,3,46,1159,8,46,3,46,1161,
	8,46,1,47,1,47,1,47,3,47,1166,8,47,1,48,1,48,1,48,0,0,49,0,2,4,6,8,10,12,
	14,16,18,20,22,24,26,28,30,32,34,36,38,40,42,44,46,48,50,52,54,56,58,60,
	62,64,66,68,70,72,74,76,78,80,82,84,86,88,90,92,94,96,0,6,2,0,2,2,75,75,
	2,0,6,6,75,75,1,0,56,61,1,0,62,63,1,0,64,66,10,0,4,4,25,26,28,28,31,31,
	33,35,37,37,39,39,45,50,70,70,74,74,1323,0,101,1,0,0,0,2,126,1,0,0,0,4,
	163,1,0,0,0,6,165,1,0,0,0,8,212,1,0,0,0,10,214,1,0,0,0,12,226,1,0,0,0,14,
	239,1,0,0,0,16,244,1,0,0,0,18,274,1,0,0,0,20,276,1,0,0,0,22,294,1,0,0,0,
	24,329,1,0,0,0,26,422,1,0,0,0,28,426,1,0,0,0,30,428,1,0,0,0,32,432,1,0,
	0,0,34,468,1,0,0,0,36,470,1,0,0,0,38,484,1,0,0,0,40,576,1,0,0,0,42,750,
	1,0,0,0,44,752,1,0,0,0,46,764,1,0,0,0,48,779,1,0,0,0,50,783,1,0,0,0,52,
	801,1,0,0,0,54,823,1,0,0,0,56,865,1,0,0,0,58,867,1,0,0,0,60,885,1,0,0,0,
	62,889,1,0,0,0,64,891,1,0,0,0,66,899,1,0,0,0,68,907,1,0,0,0,70,918,1,0,
	0,0,72,920,1,0,0,0,74,925,1,0,0,0,76,933,1,0,0,0,78,941,1,0,0,0,80,954,
	1,0,0,0,82,973,1,0,0,0,84,1061,1,0,0,0,86,1063,1,0,0,0,88,1100,1,0,0,0,
	90,1102,1,0,0,0,92,1160,1,0,0,0,94,1162,1,0,0,0,96,1167,1,0,0,0,98,100,
	3,2,1,0,99,98,1,0,0,0,100,103,1,0,0,0,101,99,1,0,0,0,101,102,1,0,0,0,102,
	104,1,0,0,0,103,101,1,0,0,0,104,105,5,1,0,0,105,115,5,71,0,0,106,108,3,
	2,1,0,107,106,1,0,0,0,108,109,1,0,0,0,109,107,1,0,0,0,109,110,1,0,0,0,110,
	111,1,0,0,0,111,112,3,4,2,0,112,114,1,0,0,0,113,107,1,0,0,0,114,117,1,0,
	0,0,115,113,1,0,0,0,115,116,1,0,0,0,116,121,1,0,0,0,117,115,1,0,0,0,118,
	120,3,2,1,0,119,118,1,0,0,0,120,123,1,0,0,0,121,119,1,0,0,0,121,122,1,0,
	0,0,122,124,1,0,0,0,123,121,1,0,0,0,124,125,5,0,0,1,125,1,1,0,0,0,126,127,
	7,0,0,0,127,3,1,0,0,0,128,129,5,3,0,0,129,143,5,73,0,0,130,131,5,4,0,0,
	131,144,3,96,48,0,132,133,5,5,0,0,133,138,3,96,48,0,134,135,5,6,0,0,135,
	137,3,96,48,0,136,134,1,0,0,0,137,140,1,0,0,0,138,136,1,0,0,0,138,139,1,
	0,0,0,139,141,1,0,0,0,140,138,1,0,0,0,141,142,5,7,0,0,142,144,1,0,0,0,143,
	130,1,0,0,0,143,132,1,0,0,0,144,164,1,0,0,0,145,147,5,8,0,0,146,145,1,0,
	0,0,146,147,1,0,0,0,147,148,1,0,0,0,148,164,3,6,3,0,149,151,5,8,0,0,150,
	149,1,0,0,0,150,151,1,0,0,0,151,152,1,0,0,0,152,164,3,10,5,0,153,155,5,
	8,0,0,154,153,1,0,0,0,154,155,1,0,0,0,155,156,1,0,0,0,156,164,3,20,10,0,
	157,159,5,8,0,0,158,157,1,0,0,0,158,159,1,0,0,0,159,160,1,0,0,0,160,164,
	3,30,15,0,161,164,3,38,19,0,162,164,3,60,30,0,163,128,1,0,0,0,163,146,1,
	0,0,0,163,150,1,0,0,0,163,154,1,0,0,0,163,158,1,0,0,0,163,161,1,0,0,0,163,
	162,1,0,0,0,164,5,1,0,0,0,165,166,5,9,0,0,166,167,3,8,4,0,167,168,5,10,
	0,0,168,169,3,60,30,0,169,7,1,0,0,0,170,213,3,96,48,0,171,213,5,11,0,0,
	172,181,5,5,0,0,173,178,3,8,4,0,174,175,5,6,0,0,175,177,3,8,4,0,176,174,
	1,0,0,0,177,180,1,0,0,0,178,176,1,0,0,0,178,179,1,0,0,0,179,182,1,0,0,0,
	180,178,1,0,0,0,181,173,1,0,0,0,181,182,1,0,0,0,182,183,1,0,0,0,183,213,
	5,7,0,0,184,188,5,12,0,0,185,187,3,18,9,0,186,185,1,0,0,0,187,190,1,0,0,
	0,188,186,1,0,0,0,188,189,1,0,0,0,189,191,1,0,0,0,190,188,1,0,0,0,191,201,
	3,96,48,0,192,194,3,18,9,0,193,192,1,0,0,0,194,195,1,0,0,0,195,193,1,0,
	0,0,195,196,1,0,0,0,196,197,1,0,0,0,197,198,3,96,48,0,198,200,1,0,0,0,199,
	193,1,0,0,0,200,203,1,0,0,0,201,199,1,0,0,0,201,202,1,0,0,0,202,207,1,0,
	0,0,203,201,1,0,0,0,204,206,3,18,9,0,205,204,1,0,0,0,206,209,1,0,0,0,207,
	205,1,0,0,0,207,208,1,0,0,0,208,210,1,0,0,0,209,207,1,0,0,0,210,211,5,13,
	0,0,211,213,1,0,0,0,212,170,1,0,0,0,212,171,1,0,0,0,212,172,1,0,0,0,212,
	184,1,0,0,0,213,9,1,0,0,0,214,215,5,14,0,0,215,216,3,96,48,0,216,219,3,
	12,6,0,217,218,5,15,0,0,218,220,3,26,13,0,219,217,1,0,0,0,219,220,1,0,0,
	0,220,224,1,0,0,0,221,222,5,10,0,0,222,225,3,60,30,0,223,225,3,16,8,0,224,
	221,1,0,0,0,224,223,1,0,0,0,225,11,1,0,0,0,226,235,5,5,0,0,227,232,3,14,
	7,0,228,229,5,6,0,0,229,231,3,14,7,0,230,228,1,0,0,0,231,234,1,0,0,0,232,
	230,1,0,0,0,232,233,1,0,0,0,233,236,1,0,0,0,234,232,1,0,0,0,235,227,1,0,
	0,0,235,236,1,0,0,0,236,237,1,0,0,0,237,238,5,7,0,0,238,13,1,0,0,0,239,
	242,3,96,48,0,240,241,5,16,0,0,241,243,3,26,13,0,242,240,1,0,0,0,242,243,
	1,0,0,0,243,15,1,0,0,0,244,248,5,12,0,0,245,247,3,2,1,0,246,245,1,0,0,0,
	247,250,1,0,0,0,248,246,1,0,0,0,248,249,1,0,0,0,249,264,1,0,0,0,250,248,
	1,0,0,0,251,261,3,42,21,0,252,254,3,2,1,0,253,252,1,0,0,0,254,255,1,0,0,
	0,255,253,1,0,0,0,255,256,1,0,0,0,256,257,1,0,0,0,257,258,3,42,21,0,258,
	260,1,0,0,0,259,253,1,0,0,0,260,263,1,0,0,0,261,259,1,0,0,0,261,262,1,0,
	0,0,262,265,1,0,0,0,263,261,1,0,0,0,264,251,1,0,0,0,264,265,1,0,0,0,265,
	269,1,0,0,0,266,268,3,2,1,0,267,266,1,0,0,0,268,271,1,0,0,0,269,267,1,0,
	0,0,269,270,1,0,0,0,270,272,1,0,0,0,271,269,1,0,0,0,272,273,5,13,0,0,273,
	17,1,0,0,0,274,275,7,1,0,0,275,19,1,0,0,0,276,277,5,17,0,0,277,278,3,96,
	48,0,278,292,5,10,0,0,279,281,5,18,0,0,280,279,1,0,0,0,280,281,1,0,0,0,
	281,282,1,0,0,0,282,285,3,22,11,0,283,284,5,18,0,0,284,286,3,22,11,0,285,
	283,1,0,0,0,286,287,1,0,0,0,287,285,1,0,0,0,287,288,1,0,0,0,288,293,1,0,
	0,0,289,290,5,18,0,0,290,293,3,22,11,0,291,293,3,26,13,0,292,280,1,0,0,
	0,292,289,1,0,0,0,292,291,1,0,0,0,293,21,1,0,0,0,294,327,3,96,48,0,295,
	299,5,12,0,0,296,298,3,18,9,0,297,296,1,0,0,0,298,301,1,0,0,0,299,297,1,
	0,0,0,299,300,1,0,0,0,300,302,1,0,0,0,301,299,1,0,0,0,302,312,3,24,12,0,
	303,305,3,18,9,0,304,303,1,0,0,0,305,306,1,0,0,0,306,304,1,0,0,0,306,307,
	1,0,0,0,307,308,1,0,0,0,308,309,3,24,12,0,309,311,1,0,0,0,310,304,1,0,0,
	0,311,314,1,0,0,0,312,310,1,0,0,0,312,313,1,0,0,0,313,318,1,0,0,0,314,312,
	1,0,0,0,315,317,3,18,9,0,316,315,1,0,0,0,317,320,1,0,0,0,318,316,1,0,0,
	0,318,319,1,0,0,0,319,321,1,0,0,0,320,318,1,0,0,0,321,322,5,13,0,0,322,
	328,1,0,0,0,323,324,5,5,0,0,324,325,3,26,13,0,325,326,5,7,0,0,326,328,1,
	0,0,0,327,295,1,0,0,0,327,323,1,0,0,0,327,328,1,0,0,0,328,23,1,0,0,0,329,
	330,3,96,48,0,330,331,5,16,0,0,331,332,3,26,13,0,332,25,1,0,0,0,333,334,
	5,5,0,0,334,337,5,7,0,0,335,336,5,15,0,0,336,338,3,26,13,0,337,335,1,0,
	0,0,337,338,1,0,0,0,338,423,1,0,0,0,339,340,5,5,0,0,340,345,3,26,13,0,341,
	342,5,6,0,0,342,344,3,26,13,0,343,341,1,0,0,0,344,347,1,0,0,0,345,343,1,
	0,0,0,345,346,1,0,0,0,346,348,1,0,0,0,347,345,1,0,0,0,348,351,5,7,0,0,349,
	350,5,15,0,0,350,352,3,26,13,0,351,349,1,0,0,0,351,352,1,0,0,0,352,423,
	1,0,0,0,353,357,5,12,0,0,354,356,5,75,0,0,355,354,1,0,0,0,356,359,1,0,0,
	0,357,355,1,0,0,0,357,358,1,0,0,0,358,360,1,0,0,0,359,357,1,0,0,0,360,361,
	3,96,48,0,361,362,5,16,0,0,362,363,3,26,13,0,363,364,5,18,0,0,364,368,3,
	60,30,0,365,367,5,75,0,0,366,365,1,0,0,0,367,370,1,0,0,0,368,366,1,0,0,
	0,368,369,1,0,0,0,369,371,1,0,0,0,370,368,1,0,0,0,371,372,5,13,0,0,372,
	423,1,0,0,0,373,377,5,12,0,0,374,376,3,18,9,0,375,374,1,0,0,0,376,379,1,
	0,0,0,377,375,1,0,0,0,377,378,1,0,0,0,378,380,1,0,0,0,379,377,1,0,0,0,380,
	390,3,24,12,0,381,383,3,18,9,0,382,381,1,0,0,0,383,384,1,0,0,0,384,382,
	1,0,0,0,384,385,1,0,0,0,385,386,1,0,0,0,386,387,3,24,12,0,387,389,1,0,0,
	0,388,382,1,0,0,0,389,392,1,0,0,0,390,388,1,0,0,0,390,391,1,0,0,0,391,396,
	1,0,0,0,392,390,1,0,0,0,393,395,3,18,9,0,394,393,1,0,0,0,395,398,1,0,0,
	0,396,394,1,0,0,0,396,397,1,0,0,0,397,399,1,0,0,0,398,396,1,0,0,0,399,400,
	5,13,0,0,400,423,1,0,0,0,401,406,3,96,48,0,402,403,5,19,0,0,403,405,3,96,
	48,0,404,402,1,0,0,0,405,408,1,0,0,0,406,404,1,0,0,0,406,407,1,0,0,0,407,
	420,1,0,0,0,408,406,1,0,0,0,409,410,5,5,0,0,410,415,3,28,14,0,411,412,5,
	6,0,0,412,414,3,28,14,0,413,411,1,0,0,0,414,417,1,0,0,0,415,413,1,0,0,0,
	415,416,1,0,0,0,416,418,1,0,0,0,417,415,1,0,0,0,418,419,5,7,0,0,419,421,
	1,0,0,0,420,409,1,0,0,0,420,421,1,0,0,0,421,423,1,0,0,0,422,333,1,0,0,0,
	422,339,1,0,0,0,422,353,1,0,0,0,422,373,1,0,0,0,422,401,1,0,0,0,423,27,
	1,0,0,0,424,427,5,72,0,0,425,427,3,26,13,0,426,424,1,0,0,0,426,425,1,0,
	0,0,427,29,1,0,0,0,428,429,5,20,0,0,429,430,3,96,48,0,430,431,3,32,16,0,
	431,31,1,0,0,0,432,436,5,12,0,0,433,435,3,18,9,0,434,433,1,0,0,0,435,438,
	1,0,0,0,436,434,1,0,0,0,436,437,1,0,0,0,437,452,1,0,0,0,438,436,1,0,0,0,
	439,449,3,34,17,0,440,442,3,18,9,0,441,440,1,0,0,0,442,443,1,0,0,0,443,
	441,1,0,0,0,443,444,1,0,0,0,444,445,1,0,0,0,445,446,3,34,17,0,446,448,1,
	0,0,0,447,441,1,0,0,0,448,451,1,0,0,0,449,447,1,0,0,0,449,450,1,0,0,0,450,
	453,1,0,0,0,451,449,1,0,0,0,452,439,1,0,0,0,452,453,1,0,0,0,453,457,1,0,
	0,0,454,456,3,18,9,0,455,454,1,0,0,0,456,459,1,0,0,0,457,455,1,0,0,0,457,
	458,1,0,0,0,458,460,1,0,0,0,459,457,1,0,0,0,460,461,5,13,0,0,461,33,1,0,
	0,0,462,463,5,21,0,0,463,469,3,60,30,0,464,465,3,96,48,0,465,466,5,16,0,
	0,466,467,3,26,13,0,467,469,1,0,0,0,468,462,1,0,0,0,468,464,1,0,0,0,469,
	35,1,0,0,0,470,471,3,96,48,0,471,480,5,5,0,0,472,477,3,26,13,0,473,474,
	5,6,0,0,474,476,3,26,13,0,475,473,1,0,0,0,476,479,1,0,0,0,477,475,1,0,0,
	0,477,478,1,0,0,0,478,481,1,0,0,0,479,477,1,0,0,0,480,472,1,0,0,0,480,481,
	1,0,0,0,481,482,1,0,0,0,482,483,5,7,0,0,483,37,1,0,0,0,484,485,5,22,0,0,
	485,486,3,96,48,0,486,490,5,12,0,0,487,489,3,2,1,0,488,487,1,0,0,0,489,
	492,1,0,0,0,490,488,1,0,0,0,490,491,1,0,0,0,491,501,1,0,0,0,492,490,1,0,
	0,0,493,495,3,40,20,0,494,496,3,2,1,0,495,494,1,0,0,0,496,497,1,0,0,0,497,
	495,1,0,0,0,497,498,1,0,0,0,498,500,1,0,0,0,499,493,1,0,0,0,500,503,1,0,
	0,0,501,499,1,0,0,0,501,502,1,0,0,0,502,517,1,0,0,0,503,501,1,0,0,0,504,
	514,3,42,21,0,505,507,3,2,1,0,506,505,1,0,0,0,507,508,1,0,0,0,508,506,1,
	0,0,0,508,509,1,0,0,0,509,510,1,0,0,0,510,511,3,42,21,0,511,513,1,0,0,0,
	512,506,1,0,0,0,513,516,1,0,0,0,514,512,1,0,0,0,514,515,1,0,0,0,515,518,
	1,0,0,0,516,514,1,0,0,0,517,504,1,0,0,0,517,518,1,0,0,0,518,522,1,0,0,0,
	519,521,3,2,1,0,520,519,1,0,0,0,521,524,1,0,0,0,522,520,1,0,0,0,522,523,
	1,0,0,0,523,525,1,0,0,0,524,522,1,0,0,0,525,526,5,13,0,0,526,39,1,0,0,0,
	527,528,5,23,0,0,528,529,3,96,48,0,529,530,3,32,16,0,530,577,1,0,0,0,531,
	532,5,24,0,0,532,533,3,96,48,0,533,534,3,32,16,0,534,577,1,0,0,0,535,536,
	5,25,0,0,536,537,3,96,48,0,537,538,3,32,16,0,538,577,1,0,0,0,539,540,5,
	26,0,0,540,541,3,96,48,0,541,545,5,12,0,0,542,544,3,18,9,0,543,542,1,0,
	0,0,544,547,1,0,0,0,545,543,1,0,0,0,545,546,1,0,0,0,546,561,1,0,0,0,547,
	545,1,0,0,0,548,558,3,36,18,0,549,551,3,18,9,0,550,549,1,0,0,0,551,552,
	1,0,0,0,552,550,1,0,0,0,552,553,1,0,0,0,553,554,1,0,0,0,554,555,3,36,18,
	0,555,557,1,0,0,0,556,550,1,0,0,0,557,560,1,0,0,0,558,556,1,0,0,0,558,559,
	1,0,0,0,559,562,1,0,0,0,560,558,1,0,0,0,561,548,1,0,0,0,561,562,1,0,0,0,
	562,566,1,0,0,0,563,565,3,18,9,0,564,563,1,0,0,0,565,568,1,0,0,0,566,564,
	1,0,0,0,566,567,1,0,0,0,567,569,1,0,0,0,568,566,1,0,0,0,569,570,5,13,0,
	0,570,577,1,0,0,0,571,572,5,70,0,0,572,573,5,5,0,0,573,574,3,60,30,0,574,
	575,5,7,0,0,575,577,1,0,0,0,576,527,1,0,0,0,576,531,1,0,0,0,576,535,1,0,
	0,0,576,539,1,0,0,0,576,571,1,0,0,0,577,41,1,0,0,0,578,751,3,6,3,0,579,
	751,3,10,5,0,580,751,3,44,22,0,581,582,5,27,0,0,582,583,3,60,30,0,583,584,
	5,28,0,0,584,585,3,60,30,0,585,751,1,0,0,0,586,587,5,29,0,0,587,751,3,60,
	30,0,588,589,5,30,0,0,589,591,3,50,25,0,590,592,3,52,26,0,591,590,1,0,0,
	0,592,593,1,0,0,0,593,591,1,0,0,0,593,594,1,0,0,0,594,595,1,0,0,0,595,596,
	5,31,0,0,596,597,3,60,30,0,597,598,3,16,8,0,598,751,1,0,0,0,599,600,5,32,
	0,0,600,602,3,50,25,0,601,603,3,52,26,0,602,601,1,0,0,0,603,604,1,0,0,0,
	604,602,1,0,0,0,604,605,1,0,0,0,605,606,1,0,0,0,606,607,5,31,0,0,607,608,
	3,60,30,0,608,612,5,12,0,0,609,611,3,2,1,0,610,609,1,0,0,0,611,614,1,0,
	0,0,612,610,1,0,0,0,612,613,1,0,0,0,613,628,1,0,0,0,614,612,1,0,0,0,615,
	625,3,56,28,0,616,618,3,2,1,0,617,616,1,0,0,0,618,619,1,0,0,0,619,617,1,
	0,0,0,619,620,1,0,0,0,620,621,1,0,0,0,621,622,3,56,28,0,622,624,1,0,0,0,
	623,617,1,0,0,0,624,627,1,0,0,0,625,623,1,0,0,0,625,626,1,0,0,0,626,629,
	1,0,0,0,627,625,1,0,0,0,628,615,1,0,0,0,628,629,1,0,0,0,629,633,1,0,0,0,
	630,632,3,2,1,0,631,630,1,0,0,0,632,635,1,0,0,0,633,631,1,0,0,0,633,634,
	1,0,0,0,634,637,1,0,0,0,635,633,1,0,0,0,636,638,3,58,29,0,637,636,1,0,0,
	0,637,638,1,0,0,0,638,642,1,0,0,0,639,641,3,2,1,0,640,639,1,0,0,0,641,644,
	1,0,0,0,642,640,1,0,0,0,642,643,1,0,0,0,643,645,1,0,0,0,644,642,1,0,0,0,
	645,646,5,13,0,0,646,751,1,0,0,0,647,648,5,33,0,0,648,649,3,60,30,0,649,
	650,3,16,8,0,650,751,1,0,0,0,651,652,5,34,0,0,652,653,3,60,30,0,653,654,
	3,16,8,0,654,751,1,0,0,0,655,656,5,35,0,0,656,657,3,48,24,0,657,666,5,5,
	0,0,658,663,3,96,48,0,659,660,5,6,0,0,660,662,3,96,48,0,661,659,1,0,0,0,
	662,665,1,0,0,0,663,661,1,0,0,0,663,664,1,0,0,0,664,667,1,0,0,0,665,663,
	1,0,0,0,666,658,1,0,0,0,666,667,1,0,0,0,667,668,1,0,0,0,668,669,5,7,0,0,
	669,670,3,46,23,0,670,671,5,4,0,0,671,673,3,96,48,0,672,674,3,16,8,0,673,
	672,1,0,0,0,673,674,1,0,0,0,674,751,1,0,0,0,675,676,5,36,0,0,676,680,5,
	12,0,0,677,679,3,2,1,0,678,677,1,0,0,0,679,682,1,0,0,0,680,678,1,0,0,0,
	680,681,1,0,0,0,681,696,1,0,0,0,682,680,1,0,0,0,683,693,3,56,28,0,684,686,
	3,2,1,0,685,684,1,0,0,0,686,687,1,0,0,0,687,685,1,0,0,0,687,688,1,0,0,0,
	688,689,1,0,0,0,689,690,3,56,28,0,690,692,1,0,0,0,691,685,1,0,0,0,692,695,
	1,0,0,0,693,691,1,0,0,0,693,694,1,0,0,0,694,697,1,0,0,0,695,693,1,0,0,0,
	696,683,1,0,0,0,696,697,1,0,0,0,697,701,1,0,0,0,698,700,3,2,1,0,699,698,
	1,0,0,0,700,703,1,0,0,0,701,699,1,0,0,0,701,702,1,0,0,0,702,711,1,0,0,0,
	703,701,1,0,0,0,704,705,5,37,0,0,705,706,3,60,30,0,706,709,5,38,0,0,707,
	710,3,16,8,0,708,710,3,60,30,0,709,707,1,0,0,0,709,708,1,0,0,0,710,712,
	1,0,0,0,711,704,1,0,0,0,711,712,1,0,0,0,712,716,1,0,0,0,713,715,3,2,1,0,
	714,713,1,0,0,0,715,718,1,0,0,0,716,714,1,0,0,0,716,717,1,0,0,0,717,719,
	1,0,0,0,718,716,1,0,0,0,719,751,5,13,0,0,720,721,5,39,0,0,721,751,3,60,
	30,0,722,723,3,60,30,0,723,724,5,40,0,0,724,725,3,54,27,0,725,727,3,46,
	23,0,726,728,3,16,8,0,727,726,1,0,0,0,727,728,1,0,0,0,728,751,1,0,0,0,729,
	730,3,60,30,0,730,731,5,41,0,0,731,732,3,60,30,0,732,734,3,46,23,0,733,
	735,3,16,8,0,734,733,1,0,0,0,734,735,1,0,0,0,735,751,1,0,0,0,736,737,3,
	78,39,0,737,738,5,42,0,0,738,739,3,60,30,0,739,740,5,43,0,0,740,741,5,10,
	0,0,741,742,3,60,30,0,742,751,1,0,0,0,743,744,3,78,39,0,744,745,5,19,0,
	0,745,746,3,96,48,0,746,747,5,10,0,0,747,748,3,60,30,0,748,751,1,0,0,0,
	749,751,3,60,30,0,750,578,1,0,0,0,750,579,1,0,0,0,750,580,1,0,0,0,750,581,
	1,0,0,0,750,586,1,0,0,0,750,588,1,0,0,0,750,599,1,0,0,0,750,647,1,0,0,0,
	750,651,1,0,0,0,750,655,1,0,0,0,750,675,1,0,0,0,750,720,1,0,0,0,750,722,
	1,0,0,0,750,729,1,0,0,0,750,736,1,0,0,0,750,743,1,0,0,0,750,749,1,0,0,0,
	751,43,1,0,0,0,752,753,5,44,0,0,753,754,3,60,30,0,754,760,3,16,8,0,755,
	758,5,38,0,0,756,759,3,44,22,0,757,759,3,16,8,0,758,756,1,0,0,0,758,757,
	1,0,0,0,759,761,1,0,0,0,760,755,1,0,0,0,760,761,1,0,0,0,761,45,1,0,0,0,
	762,763,5,45,0,0,763,765,3,16,8,0,764,762,1,0,0,0,764,765,1,0,0,0,765,768,
	1,0,0,0,766,767,5,46,0,0,767,769,3,60,30,0,768,766,1,0,0,0,768,769,1,0,
	0,0,769,777,1,0,0,0,770,771,5,37,0,0,771,772,3,60,30,0,772,775,5,38,0,0,
	773,776,3,16,8,0,774,776,3,60,30,0,775,773,1,0,0,0,775,774,1,0,0,0,776,
	778,1,0,0,0,777,770,1,0,0,0,777,778,1,0,0,0,778,47,1,0,0,0,779,780,3,96,
	48,0,780,781,5,19,0,0,781,782,3,96,48,0,782,49,1,0,0,0,783,797,5,5,0,0,
	784,785,3,96,48,0,785,786,5,10,0,0,786,794,3,60,30,0,787,788,5,6,0,0,788,
	789,3,96,48,0,789,790,5,10,0,0,790,791,3,60,30,0,791,793,1,0,0,0,792,787,
	1,0,0,0,793,796,1,0,0,0,794,792,1,0,0,0,794,795,1,0,0,0,795,798,1,0,0,0,
	796,794,1,0,0,0,797,784,1,0,0,0,797,798,1,0,0,0,798,799,1,0,0,0,799,800,
	5,7,0,0,800,51,1,0,0,0,801,802,5,47,0,0,802,807,3,60,30,0,803,804,5,6,0,
	0,804,806,3,60,30,0,805,803,1,0,0,0,806,809,1,0,0,0,807,805,1,0,0,0,807,
	808,1,0,0,0,808,53,1,0,0,0,809,807,1,0,0,0,810,824,3,96,48,0,811,820,5,
	5,0,0,812,817,3,96,48,0,813,814,5,6,0,0,814,816,3,96,48,0,815,813,1,0,0,
	0,816,819,1,0,0,0,817,815,1,0,0,0,817,818,1,0,0,0,818,821,1,0,0,0,819,817,
	1,0,0,0,820,812,1,0,0,0,820,821,1,0,0,0,821,822,1,0,0,0,822,824,5,7,0,0,
	823,810,1,0,0,0,823,811,1,0,0,0,824,55,1,0,0,0,825,826,5,48,0,0,826,827,
	5,24,0,0,827,828,3,48,24,0,828,837,5,5,0,0,829,834,3,96,48,0,830,831,5,
	6,0,0,831,833,3,96,48,0,832,830,1,0,0,0,833,836,1,0,0,0,834,832,1,0,0,0,
	834,835,1,0,0,0,835,838,1,0,0,0,836,834,1,0,0,0,837,829,1,0,0,0,837,838,
	1,0,0,0,838,839,1,0,0,0,839,840,5,7,0,0,840,841,3,46,23,0,841,842,5,4,0,
	0,842,843,3,96,48,0,843,846,3,16,8,0,844,845,5,49,0,0,845,847,3,16,8,0,
	846,844,1,0,0,0,846,847,1,0,0,0,847,866,1,0,0,0,848,849,5,48,0,0,849,851,
	3,60,30,0,850,852,3,16,8,0,851,850,1,0,0,0,851,852,1,0,0,0,852,853,1,0,
	0,0,853,854,5,40,0,0,854,857,3,54,27,0,855,856,5,50,0,0,856,858,3,60,30,
	0,857,855,1,0,0,0,857,858,1,0,0,0,858,859,1,0,0,0,859,860,3,46,23,0,860,
	863,3,16,8,0,861,862,5,49,0,0,862,864,3,16,8,0,863,861,1,0,0,0,863,864,
	1,0,0,0,864,866,1,0,0,0,865,825,1,0,0,0,865,848,1,0,0,0,866,57,1,0,0,0,
	867,868,5,37,0,0,868,869,3,60,30,0,869,870,5,38,0,0,870,871,3,60,30,0,871,
	872,5,40,0,0,872,873,5,5,0,0,873,875,5,7,0,0,874,876,3,16,8,0,875,874,1,
	0,0,0,875,876,1,0,0,0,876,59,1,0,0,0,877,878,5,14,0,0,878,882,3,12,6,0,
	879,883,3,16,8,0,880,881,5,51,0,0,881,883,3,62,31,0,882,879,1,0,0,0,882,
	880,1,0,0,0,883,886,1,0,0,0,884,886,3,64,32,0,885,877,1,0,0,0,885,884,1,
	0,0,0,886,61,1,0,0,0,887,890,3,16,8,0,888,890,3,60,30,0,889,887,1,0,0,0,
	889,888,1,0,0,0,890,63,1,0,0,0,891,896,3,66,33,0,892,893,5,52,0,0,893,895,
	3,66,33,0,894,892,1,0,0,0,895,898,1,0,0,0,896,894,1,0,0,0,896,897,1,0,0,
	0,897,65,1,0,0,0,898,896,1,0,0,0,899,904,3,68,34,0,900,901,5,53,0,0,901,
	903,3,68,34,0,902,900,1,0,0,0,903,906,1,0,0,0,904,902,1,0,0,0,904,905,1,
	0,0,0,905,67,1,0,0,0,906,904,1,0,0,0,907,912,3,70,35,0,908,909,5,54,0,0,
	909,911,3,70,35,0,910,908,1,0,0,0,911,914,1,0,0,0,912,910,1,0,0,0,912,913,
	1,0,0,0,913,69,1,0,0,0,914,912,1,0,0,0,915,916,5,55,0,0,916,919,3,70,35,
	0,917,919,3,72,36,0,918,915,1,0,0,0,918,917,1,0,0,0,919,71,1,0,0,0,920,
	923,3,74,37,0,921,922,7,2,0,0,922,924,3,74,37,0,923,921,1,0,0,0,923,924,
	1,0,0,0,924,73,1,0,0,0,925,930,3,76,38,0,926,927,7,3,0,0,927,929,3,76,38,
	0,928,926,1,0,0,0,929,932,1,0,0,0,930,928,1,0,0,0,930,931,1,0,0,0,931,75,
	1,0,0,0,932,930,1,0,0,0,933,938,3,78,39,0,934,935,7,4,0,0,935,937,3,78,
	39,0,936,934,1,0,0,0,937,940,1,0,0,0,938,936,1,0,0,0,938,939,1,0,0,0,939,
	77,1,0,0,0,940,938,1,0,0,0,941,951,3,84,42,0,942,943,5,19,0,0,943,950,3,
	96,48,0,944,950,3,80,40,0,945,946,5,42,0,0,946,947,3,60,30,0,947,948,5,
	43,0,0,948,950,1,0,0,0,949,942,1,0,0,0,949,944,1,0,0,0,949,945,1,0,0,0,
	950,953,1,0,0,0,951,949,1,0,0,0,951,952,1,0,0,0,952,79,1,0,0,0,953,951,
	1,0,0,0,954,966,5,5,0,0,955,960,3,82,41,0,956,957,5,6,0,0,957,959,3,82,
	41,0,958,956,1,0,0,0,959,962,1,0,0,0,960,958,1,0,0,0,960,961,1,0,0,0,961,
	964,1,0,0,0,962,960,1,0,0,0,963,965,5,6,0,0,964,963,1,0,0,0,964,965,1,0,
	0,0,965,967,1,0,0,0,966,955,1,0,0,0,966,967,1,0,0,0,967,968,1,0,0,0,968,
	969,5,7,0,0,969,81,1,0,0,0,970,971,5,21,0,0,971,974,3,60,30,0,972,974,3,
	60,30,0,973,970,1,0,0,0,973,972,1,0,0,0,974,83,1,0,0,0,975,1062,5,72,0,
	0,976,1062,5,73,0,0,977,1062,5,67,0,0,978,1062,5,68,0,0,979,980,5,5,0,0,
	980,1062,5,7,0,0,981,982,5,5,0,0,982,987,3,60,30,0,983,984,5,6,0,0,984,
	986,3,60,30,0,985,983,1,0,0,0,986,989,1,0,0,0,987,985,1,0,0,0,987,988,1,
	0,0,0,988,991,1,0,0,0,989,987,1,0,0,0,990,992,5,6,0,0,991,990,1,0,0,0,991,
	992,1,0,0,0,992,993,1,0,0,0,993,994,5,7,0,0,994,1062,1,0,0,0,995,1007,5,
	42,0,0,996,1001,3,82,41,0,997,998,5,6,0,0,998,1000,3,82,41,0,999,997,1,
	0,0,0,1000,1003,1,0,0,0,1001,999,1,0,0,0,1001,1002,1,0,0,0,1002,1005,1,
	0,0,0,1003,1001,1,0,0,0,1004,1006,5,6,0,0,1005,1004,1,0,0,0,1005,1006,1,
	0,0,0,1006,1008,1,0,0,0,1007,996,1,0,0,0,1007,1008,1,0,0,0,1008,1009,1,
	0,0,0,1009,1062,5,43,0,0,1010,1062,3,86,43,0,1011,1012,3,96,48,0,1012,1013,
	3,86,43,0,1013,1062,1,0,0,0,1014,1015,5,44,0,0,1015,1016,3,60,30,0,1016,
	1017,3,16,8,0,1017,1025,5,38,0,0,1018,1019,5,44,0,0,1019,1020,3,60,30,0,
	1020,1021,3,16,8,0,1021,1022,5,38,0,0,1022,1024,1,0,0,0,1023,1018,1,0,0,
	0,1024,1027,1,0,0,0,1025,1023,1,0,0,0,1025,1026,1,0,0,0,1026,1028,1,0,0,
	0,1027,1025,1,0,0,0,1028,1029,3,16,8,0,1029,1062,1,0,0,0,1030,1031,5,69,
	0,0,1031,1032,3,60,30,0,1032,1036,5,12,0,0,1033,1035,3,18,9,0,1034,1033,
	1,0,0,0,1035,1038,1,0,0,0,1036,1034,1,0,0,0,1036,1037,1,0,0,0,1037,1039,
	1,0,0,0,1038,1036,1,0,0,0,1039,1049,3,90,45,0,1040,1042,3,18,9,0,1041,1040,
	1,0,0,0,1042,1043,1,0,0,0,1043,1041,1,0,0,0,1043,1044,1,0,0,0,1044,1045,
	1,0,0,0,1045,1046,3,90,45,0,1046,1048,1,0,0,0,1047,1041,1,0,0,0,1048,1051,
	1,0,0,0,1049,1047,1,0,0,0,1049,1050,1,0,0,0,1050,1055,1,0,0,0,1051,1049,
	1,0,0,0,1052,1054,3,18,9,0,1053,1052,1,0,0,0,1054,1057,1,0,0,0,1055,1053,
	1,0,0,0,1055,1056,1,0,0,0,1056,1058,1,0,0,0,1057,1055,1,0,0,0,1058,1059,
	5,13,0,0,1059,1062,1,0,0,0,1060,1062,3,96,48,0,1061,975,1,0,0,0,1061,976,
	1,0,0,0,1061,977,1,0,0,0,1061,978,1,0,0,0,1061,979,1,0,0,0,1061,981,1,0,
	0,0,1061,995,1,0,0,0,1061,1010,1,0,0,0,1061,1011,1,0,0,0,1061,1014,1,0,
	0,0,1061,1030,1,0,0,0,1061,1060,1,0,0,0,1062,85,1,0,0,0,1063,1067,5,12,
	0,0,1064,1066,3,18,9,0,1065,1064,1,0,0,0,1066,1069,1,0,0,0,1067,1065,1,
	0,0,0,1067,1068,1,0,0,0,1068,1083,1,0,0,0,1069,1067,1,0,0,0,1070,1080,3,
	88,44,0,1071,1073,3,18,9,0,1072,1071,1,0,0,0,1073,1074,1,0,0,0,1074,1072,
	1,0,0,0,1074,1075,1,0,0,0,1075,1076,1,0,0,0,1076,1077,3,88,44,0,1077,1079,
	1,0,0,0,1078,1072,1,0,0,0,1079,1082,1,0,0,0,1080,1078,1,0,0,0,1080,1081,
	1,0,0,0,1081,1084,1,0,0,0,1082,1080,1,0,0,0,1083,1070,1,0,0,0,1083,1084,
	1,0,0,0,1084,1088,1,0,0,0,1085,1087,3,18,9,0,1086,1085,1,0,0,0,1087,1090,
	1,0,0,0,1088,1086,1,0,0,0,1088,1089,1,0,0,0,1089,1091,1,0,0,0,1090,1088,
	1,0,0,0,1091,1092,5,13,0,0,1092,87,1,0,0,0,1093,1094,5,21,0,0,1094,1101,
	3,60,30,0,1095,1096,3,96,48,0,1096,1097,5,16,0,0,1097,1098,3,60,30,0,1098,
	1101,1,0,0,0,1099,1101,3,96,48,0,1100,1093,1,0,0,0,1100,1095,1,0,0,0,1100,
	1099,1,0,0,0,1101,89,1,0,0,0,1102,1105,3,92,46,0,1103,1104,5,44,0,0,1104,
	1106,3,60,30,0,1105,1103,1,0,0,0,1105,1106,1,0,0,0,1106,1107,1,0,0,0,1107,
	1108,5,51,0,0,1108,1109,3,62,31,0,1109,91,1,0,0,0,1110,1161,5,11,0,0,1111,
	1161,5,72,0,0,1112,1161,5,67,0,0,1113,1161,5,68,0,0,1114,1115,5,5,0,0,1115,
	1120,3,92,46,0,1116,1117,5,6,0,0,1117,1119,3,92,46,0,1118,1116,1,0,0,0,
	1119,1122,1,0,0,0,1120,1118,1,0,0,0,1120,1121,1,0,0,0,1121,1123,1,0,0,0,
	1122,1120,1,0,0,0,1123,1124,5,7,0,0,1124,1161,1,0,0,0,1125,1158,3,96,48,
	0,1126,1127,5,5,0,0,1127,1128,3,92,46,0,1128,1129,5,7,0,0,1129,1159,1,0,
	0,0,1130,1134,5,12,0,0,1131,1133,3,18,9,0,1132,1131,1,0,0,0,1133,1136,1,
	0,0,0,1134,1132,1,0,0,0,1134,1135,1,0,0,0,1135,1137,1,0,0,0,1136,1134,1,
	0,0,0,1137,1147,3,94,47,0,1138,1140,3,18,9,0,1139,1138,1,0,0,0,1140,1141,
	1,0,0,0,1141,1139,1,0,0,0,1141,1142,1,0,0,0,1142,1143,1,0,0,0,1143,1144,
	3,94,47,0,1144,1146,1,0,0,0,1145,1139,1,0,0,0,1146,1149,1,0,0,0,1147,1145,
	1,0,0,0,1147,1148,1,0,0,0,1148,1153,1,0,0,0,1149,1147,1,0,0,0,1150,1152,
	3,18,9,0,1151,1150,1,0,0,0,1152,1155,1,0,0,0,1153,1151,1,0,0,0,1153,1154,
	1,0,0,0,1154,1156,1,0,0,0,1155,1153,1,0,0,0,1156,1157,5,13,0,0,1157,1159,
	1,0,0,0,1158,1126,1,0,0,0,1158,1130,1,0,0,0,1158,1159,1,0,0,0,1159,1161,
	1,0,0,0,1160,1110,1,0,0,0,1160,1111,1,0,0,0,1160,1112,1,0,0,0,1160,1113,
	1,0,0,0,1160,1114,1,0,0,0,1160,1125,1,0,0,0,1161,93,1,0,0,0,1162,1165,3,
	96,48,0,1163,1164,5,16,0,0,1164,1166,3,92,46,0,1165,1163,1,0,0,0,1165,1166,
	1,0,0,0,1166,95,1,0,0,0,1167,1168,7,5,0,0,1168,97,1,0,0,0,156,101,109,115,
	121,138,143,146,150,154,158,163,178,181,188,195,201,207,212,219,224,232,
	235,242,248,255,261,264,269,280,287,292,299,306,312,318,327,337,345,351,
	357,368,377,384,390,396,406,415,420,422,426,436,443,449,452,457,468,477,
	480,490,497,501,508,514,517,522,545,552,558,561,566,576,593,604,612,619,
	625,628,633,637,642,663,666,673,680,687,693,696,701,709,711,716,727,734,
	750,758,760,764,768,775,777,794,797,807,817,820,823,834,837,846,851,857,
	863,865,875,882,885,889,896,904,912,918,923,930,938,949,951,960,964,966,
	973,987,991,1001,1005,1007,1025,1036,1043,1049,1055,1061,1067,1074,1080,
	1083,1088,1100,1105,1120,1134,1141,1147,1153,1158,1160,1165];

	private static __ATN: ATN;
	public static get _ATN(): ATN {
		if (!VerumParser.__ATN) {
			VerumParser.__ATN = new ATNDeserializer().deserialize(VerumParser._serializedATN);
		}

		return VerumParser.__ATN;
	}


	static DecisionsToDFA = VerumParser._ATN.decisionToState.map( (ds: DecisionState, index: number) => new DFA(ds, index) );

}

export class Module_Context extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public VERSION(): TerminalNode {
		return this.getToken(VerumParser.VERSION, 0);
	}
	public EOF(): TerminalNode {
		return this.getToken(VerumParser.EOF, 0);
	}
	public sep_list(): SepContext[] {
		return this.getTypedRuleContexts(SepContext) as SepContext[];
	}
	public sep(i: number): SepContext {
		return this.getTypedRuleContext(SepContext, i) as SepContext;
	}
	public topItem_list(): TopItemContext[] {
		return this.getTypedRuleContexts(TopItemContext) as TopItemContext[];
	}
	public topItem(i: number): TopItemContext {
		return this.getTypedRuleContext(TopItemContext, i) as TopItemContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_module_;
	}
}


export class SepContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public NL(): TerminalNode {
		return this.getToken(VerumParser.NL, 0);
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_sep;
	}
}


export class TopItemContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public STRING(): TerminalNode {
		return this.getToken(VerumParser.STRING, 0);
	}
	public ident_list(): IdentContext[] {
		return this.getTypedRuleContexts(IdentContext) as IdentContext[];
	}
	public ident(i: number): IdentContext {
		return this.getTypedRuleContext(IdentContext, i) as IdentContext;
	}
	public letItem(): LetItemContext {
		return this.getTypedRuleContext(LetItemContext, 0) as LetItemContext;
	}
	public fnItem(): FnItemContext {
		return this.getTypedRuleContext(FnItemContext, 0) as FnItemContext;
	}
	public typeItem(): TypeItemContext {
		return this.getTypedRuleContext(TypeItemContext, 0) as TypeItemContext;
	}
	public interfaceItem(): InterfaceItemContext {
		return this.getTypedRuleContext(InterfaceItemContext, 0) as InterfaceItemContext;
	}
	public protocol(): ProtocolContext {
		return this.getTypedRuleContext(ProtocolContext, 0) as ProtocolContext;
	}
	public expr(): ExprContext {
		return this.getTypedRuleContext(ExprContext, 0) as ExprContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_topItem;
	}
}


export class LetItemContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public pattern(): PatternContext {
		return this.getTypedRuleContext(PatternContext, 0) as PatternContext;
	}
	public expr(): ExprContext {
		return this.getTypedRuleContext(ExprContext, 0) as ExprContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_letItem;
	}
}


export class PatternContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident_list(): IdentContext[] {
		return this.getTypedRuleContexts(IdentContext) as IdentContext[];
	}
	public ident(i: number): IdentContext {
		return this.getTypedRuleContext(IdentContext, i) as IdentContext;
	}
	public pattern_list(): PatternContext[] {
		return this.getTypedRuleContexts(PatternContext) as PatternContext[];
	}
	public pattern(i: number): PatternContext {
		return this.getTypedRuleContext(PatternContext, i) as PatternContext;
	}
	public fsep_list(): FsepContext[] {
		return this.getTypedRuleContexts(FsepContext) as FsepContext[];
	}
	public fsep(i: number): FsepContext {
		return this.getTypedRuleContext(FsepContext, i) as FsepContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_pattern;
	}
}


export class FnItemContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
	public params(): ParamsContext {
		return this.getTypedRuleContext(ParamsContext, 0) as ParamsContext;
	}
	public expr(): ExprContext {
		return this.getTypedRuleContext(ExprContext, 0) as ExprContext;
	}
	public block(): BlockContext {
		return this.getTypedRuleContext(BlockContext, 0) as BlockContext;
	}
	public type_(): TypeContext {
		return this.getTypedRuleContext(TypeContext, 0) as TypeContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_fnItem;
	}
}


export class ParamsContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public param_list(): ParamContext[] {
		return this.getTypedRuleContexts(ParamContext) as ParamContext[];
	}
	public param(i: number): ParamContext {
		return this.getTypedRuleContext(ParamContext, i) as ParamContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_params;
	}
}


export class ParamContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
	public type_(): TypeContext {
		return this.getTypedRuleContext(TypeContext, 0) as TypeContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_param;
	}
}


export class BlockContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public sep_list(): SepContext[] {
		return this.getTypedRuleContexts(SepContext) as SepContext[];
	}
	public sep(i: number): SepContext {
		return this.getTypedRuleContext(SepContext, i) as SepContext;
	}
	public stmt_list(): StmtContext[] {
		return this.getTypedRuleContexts(StmtContext) as StmtContext[];
	}
	public stmt(i: number): StmtContext {
		return this.getTypedRuleContext(StmtContext, i) as StmtContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_block;
	}
}


export class FsepContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public NL(): TerminalNode {
		return this.getToken(VerumParser.NL, 0);
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_fsep;
	}
}


export class TypeItemContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
	public variant_list(): VariantContext[] {
		return this.getTypedRuleContexts(VariantContext) as VariantContext[];
	}
	public variant(i: number): VariantContext {
		return this.getTypedRuleContext(VariantContext, i) as VariantContext;
	}
	public type_(): TypeContext {
		return this.getTypedRuleContext(TypeContext, 0) as TypeContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_typeItem;
	}
}


export class VariantContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
	public tfield_list(): TfieldContext[] {
		return this.getTypedRuleContexts(TfieldContext) as TfieldContext[];
	}
	public tfield(i: number): TfieldContext {
		return this.getTypedRuleContext(TfieldContext, i) as TfieldContext;
	}
	public type_(): TypeContext {
		return this.getTypedRuleContext(TypeContext, 0) as TypeContext;
	}
	public fsep_list(): FsepContext[] {
		return this.getTypedRuleContexts(FsepContext) as FsepContext[];
	}
	public fsep(i: number): FsepContext {
		return this.getTypedRuleContext(FsepContext, i) as FsepContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_variant;
	}
}


export class TfieldContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
	public type_(): TypeContext {
		return this.getTypedRuleContext(TypeContext, 0) as TypeContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_tfield;
	}
}


export class TypeContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public type__list(): TypeContext[] {
		return this.getTypedRuleContexts(TypeContext) as TypeContext[];
	}
	public type_(i: number): TypeContext {
		return this.getTypedRuleContext(TypeContext, i) as TypeContext;
	}
	public ident_list(): IdentContext[] {
		return this.getTypedRuleContexts(IdentContext) as IdentContext[];
	}
	public ident(i: number): IdentContext {
		return this.getTypedRuleContext(IdentContext, i) as IdentContext;
	}
	public expr(): ExprContext {
		return this.getTypedRuleContext(ExprContext, 0) as ExprContext;
	}
	public NL_list(): TerminalNode[] {
	    	return this.getTokens(VerumParser.NL);
	}
	public NL(i: number): TerminalNode {
		return this.getToken(VerumParser.NL, i);
	}
	public tfield_list(): TfieldContext[] {
		return this.getTypedRuleContexts(TfieldContext) as TfieldContext[];
	}
	public tfield(i: number): TfieldContext {
		return this.getTypedRuleContext(TfieldContext, i) as TfieldContext;
	}
	public fsep_list(): FsepContext[] {
		return this.getTypedRuleContexts(FsepContext) as FsepContext[];
	}
	public fsep(i: number): FsepContext {
		return this.getTypedRuleContext(FsepContext, i) as FsepContext;
	}
	public targ_list(): TargContext[] {
		return this.getTypedRuleContexts(TargContext) as TargContext[];
	}
	public targ(i: number): TargContext {
		return this.getTypedRuleContext(TargContext, i) as TargContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_type;
	}
}


export class TargContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public NUMBER(): TerminalNode {
		return this.getToken(VerumParser.NUMBER, 0);
	}
	public type_(): TypeContext {
		return this.getTypedRuleContext(TypeContext, 0) as TypeContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_targ;
	}
}


export class InterfaceItemContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
	public fieldBlock(): FieldBlockContext {
		return this.getTypedRuleContext(FieldBlockContext, 0) as FieldBlockContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_interfaceItem;
	}
}


export class FieldBlockContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public fsep_list(): FsepContext[] {
		return this.getTypedRuleContexts(FsepContext) as FsepContext[];
	}
	public fsep(i: number): FsepContext {
		return this.getTypedRuleContext(FsepContext, i) as FsepContext;
	}
	public field_list(): FieldContext[] {
		return this.getTypedRuleContexts(FieldContext) as FieldContext[];
	}
	public field(i: number): FieldContext {
		return this.getTypedRuleContext(FieldContext, i) as FieldContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_fieldBlock;
	}
}


export class FieldContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public expr(): ExprContext {
		return this.getTypedRuleContext(ExprContext, 0) as ExprContext;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
	public type_(): TypeContext {
		return this.getTypedRuleContext(TypeContext, 0) as TypeContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_field;
	}
}


export class EventContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
	public type__list(): TypeContext[] {
		return this.getTypedRuleContexts(TypeContext) as TypeContext[];
	}
	public type_(i: number): TypeContext {
		return this.getTypedRuleContext(TypeContext, i) as TypeContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_event;
	}
}


export class ProtocolContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
	public sep_list(): SepContext[] {
		return this.getTypedRuleContexts(SepContext) as SepContext[];
	}
	public sep(i: number): SepContext {
		return this.getTypedRuleContext(SepContext, i) as SepContext;
	}
	public decl_list(): DeclContext[] {
		return this.getTypedRuleContexts(DeclContext) as DeclContext[];
	}
	public decl(i: number): DeclContext {
		return this.getTypedRuleContext(DeclContext, i) as DeclContext;
	}
	public stmt_list(): StmtContext[] {
		return this.getTypedRuleContexts(StmtContext) as StmtContext[];
	}
	public stmt(i: number): StmtContext {
		return this.getTypedRuleContext(StmtContext, i) as StmtContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_protocol;
	}
}


export class DeclContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
	public fieldBlock(): FieldBlockContext {
		return this.getTypedRuleContext(FieldBlockContext, 0) as FieldBlockContext;
	}
	public fsep_list(): FsepContext[] {
		return this.getTypedRuleContexts(FsepContext) as FsepContext[];
	}
	public fsep(i: number): FsepContext {
		return this.getTypedRuleContext(FsepContext, i) as FsepContext;
	}
	public event_list(): EventContext[] {
		return this.getTypedRuleContexts(EventContext) as EventContext[];
	}
	public event(i: number): EventContext {
		return this.getTypedRuleContext(EventContext, i) as EventContext;
	}
	public SETOPTIONS(): TerminalNode {
		return this.getToken(VerumParser.SETOPTIONS, 0);
	}
	public expr(): ExprContext {
		return this.getTypedRuleContext(ExprContext, 0) as ExprContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_decl;
	}
}


export class StmtContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public letItem(): LetItemContext {
		return this.getTypedRuleContext(LetItemContext, 0) as LetItemContext;
	}
	public fnItem(): FnItemContext {
		return this.getTypedRuleContext(FnItemContext, 0) as FnItemContext;
	}
	public ifStmt(): IfStmtContext {
		return this.getTypedRuleContext(IfStmtContext, 0) as IfStmtContext;
	}
	public expr_list(): ExprContext[] {
		return this.getTypedRuleContexts(ExprContext) as ExprContext[];
	}
	public expr(i: number): ExprContext {
		return this.getTypedRuleContext(ExprContext, i) as ExprContext;
	}
	public state_(): StateContext {
		return this.getTypedRuleContext(StateContext, 0) as StateContext;
	}
	public block(): BlockContext {
		return this.getTypedRuleContext(BlockContext, 0) as BlockContext;
	}
	public invariant_list(): InvariantContext[] {
		return this.getTypedRuleContexts(InvariantContext) as InvariantContext[];
	}
	public invariant(i: number): InvariantContext {
		return this.getTypedRuleContext(InvariantContext, i) as InvariantContext;
	}
	public sep_list(): SepContext[] {
		return this.getTypedRuleContexts(SepContext) as SepContext[];
	}
	public sep(i: number): SepContext {
		return this.getTypedRuleContext(SepContext, i) as SepContext;
	}
	public handler_list(): HandlerContext[] {
		return this.getTypedRuleContexts(HandlerContext) as HandlerContext[];
	}
	public handler(i: number): HandlerContext {
		return this.getTypedRuleContext(HandlerContext, i) as HandlerContext;
	}
	public reduceTimeout(): ReduceTimeoutContext {
		return this.getTypedRuleContext(ReduceTimeoutContext, 0) as ReduceTimeoutContext;
	}
	public apiFun(): ApiFunContext {
		return this.getTypedRuleContext(ApiFunContext, 0) as ApiFunContext;
	}
	public clauses(): ClausesContext {
		return this.getTypedRuleContext(ClausesContext, 0) as ClausesContext;
	}
	public ident_list(): IdentContext[] {
		return this.getTypedRuleContexts(IdentContext) as IdentContext[];
	}
	public ident(i: number): IdentContext {
		return this.getTypedRuleContext(IdentContext, i) as IdentContext;
	}
	public pubNames(): PubNamesContext {
		return this.getTypedRuleContext(PubNamesContext, 0) as PubNamesContext;
	}
	public postfix(): PostfixContext {
		return this.getTypedRuleContext(PostfixContext, 0) as PostfixContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_stmt;
	}
}


export class IfStmtContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public expr(): ExprContext {
		return this.getTypedRuleContext(ExprContext, 0) as ExprContext;
	}
	public block_list(): BlockContext[] {
		return this.getTypedRuleContexts(BlockContext) as BlockContext[];
	}
	public block(i: number): BlockContext {
		return this.getTypedRuleContext(BlockContext, i) as BlockContext;
	}
	public ifStmt(): IfStmtContext {
		return this.getTypedRuleContext(IfStmtContext, 0) as IfStmtContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_ifStmt;
	}
}


export class ClausesContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public block_list(): BlockContext[] {
		return this.getTypedRuleContexts(BlockContext) as BlockContext[];
	}
	public block(i: number): BlockContext {
		return this.getTypedRuleContext(BlockContext, i) as BlockContext;
	}
	public expr_list(): ExprContext[] {
		return this.getTypedRuleContexts(ExprContext) as ExprContext[];
	}
	public expr(i: number): ExprContext {
		return this.getTypedRuleContext(ExprContext, i) as ExprContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_clauses;
	}
}


export class ApiFunContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident_list(): IdentContext[] {
		return this.getTypedRuleContexts(IdentContext) as IdentContext[];
	}
	public ident(i: number): IdentContext {
		return this.getTypedRuleContext(IdentContext, i) as IdentContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_apiFun;
	}
}


export class StateContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident_list(): IdentContext[] {
		return this.getTypedRuleContexts(IdentContext) as IdentContext[];
	}
	public ident(i: number): IdentContext {
		return this.getTypedRuleContext(IdentContext, i) as IdentContext;
	}
	public expr_list(): ExprContext[] {
		return this.getTypedRuleContexts(ExprContext) as ExprContext[];
	}
	public expr(i: number): ExprContext {
		return this.getTypedRuleContext(ExprContext, i) as ExprContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_state;
	}
}


export class InvariantContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public expr_list(): ExprContext[] {
		return this.getTypedRuleContexts(ExprContext) as ExprContext[];
	}
	public expr(i: number): ExprContext {
		return this.getTypedRuleContext(ExprContext, i) as ExprContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_invariant;
	}
}


export class PubNamesContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident_list(): IdentContext[] {
		return this.getTypedRuleContexts(IdentContext) as IdentContext[];
	}
	public ident(i: number): IdentContext {
		return this.getTypedRuleContext(IdentContext, i) as IdentContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_pubNames;
	}
}


export class HandlerContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public apiFun(): ApiFunContext {
		return this.getTypedRuleContext(ApiFunContext, 0) as ApiFunContext;
	}
	public clauses(): ClausesContext {
		return this.getTypedRuleContext(ClausesContext, 0) as ClausesContext;
	}
	public ident_list(): IdentContext[] {
		return this.getTypedRuleContexts(IdentContext) as IdentContext[];
	}
	public ident(i: number): IdentContext {
		return this.getTypedRuleContext(IdentContext, i) as IdentContext;
	}
	public block_list(): BlockContext[] {
		return this.getTypedRuleContexts(BlockContext) as BlockContext[];
	}
	public block(i: number): BlockContext {
		return this.getTypedRuleContext(BlockContext, i) as BlockContext;
	}
	public expr_list(): ExprContext[] {
		return this.getTypedRuleContexts(ExprContext) as ExprContext[];
	}
	public expr(i: number): ExprContext {
		return this.getTypedRuleContext(ExprContext, i) as ExprContext;
	}
	public pubNames(): PubNamesContext {
		return this.getTypedRuleContext(PubNamesContext, 0) as PubNamesContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_handler;
	}
}


export class ReduceTimeoutContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public expr_list(): ExprContext[] {
		return this.getTypedRuleContexts(ExprContext) as ExprContext[];
	}
	public expr(i: number): ExprContext {
		return this.getTypedRuleContext(ExprContext, i) as ExprContext;
	}
	public block(): BlockContext {
		return this.getTypedRuleContext(BlockContext, 0) as BlockContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_reduceTimeout;
	}
}


export class ExprContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public params(): ParamsContext {
		return this.getTypedRuleContext(ParamsContext, 0) as ParamsContext;
	}
	public block(): BlockContext {
		return this.getTypedRuleContext(BlockContext, 0) as BlockContext;
	}
	public body(): BodyContext {
		return this.getTypedRuleContext(BodyContext, 0) as BodyContext;
	}
	public pipe(): PipeContext {
		return this.getTypedRuleContext(PipeContext, 0) as PipeContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_expr;
	}
}


export class BodyContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public block(): BlockContext {
		return this.getTypedRuleContext(BlockContext, 0) as BlockContext;
	}
	public expr(): ExprContext {
		return this.getTypedRuleContext(ExprContext, 0) as ExprContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_body;
	}
}


export class PipeContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public orE_list(): OrEContext[] {
		return this.getTypedRuleContexts(OrEContext) as OrEContext[];
	}
	public orE(i: number): OrEContext {
		return this.getTypedRuleContext(OrEContext, i) as OrEContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_pipe;
	}
}


export class OrEContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public andE_list(): AndEContext[] {
		return this.getTypedRuleContexts(AndEContext) as AndEContext[];
	}
	public andE(i: number): AndEContext {
		return this.getTypedRuleContext(AndEContext, i) as AndEContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_orE;
	}
}


export class AndEContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public notE_list(): NotEContext[] {
		return this.getTypedRuleContexts(NotEContext) as NotEContext[];
	}
	public notE(i: number): NotEContext {
		return this.getTypedRuleContext(NotEContext, i) as NotEContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_andE;
	}
}


export class NotEContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public notE(): NotEContext {
		return this.getTypedRuleContext(NotEContext, 0) as NotEContext;
	}
	public cmpE(): CmpEContext {
		return this.getTypedRuleContext(CmpEContext, 0) as CmpEContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_notE;
	}
}


export class CmpEContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public addE_list(): AddEContext[] {
		return this.getTypedRuleContexts(AddEContext) as AddEContext[];
	}
	public addE(i: number): AddEContext {
		return this.getTypedRuleContext(AddEContext, i) as AddEContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_cmpE;
	}
}


export class AddEContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public mulE_list(): MulEContext[] {
		return this.getTypedRuleContexts(MulEContext) as MulEContext[];
	}
	public mulE(i: number): MulEContext {
		return this.getTypedRuleContext(MulEContext, i) as MulEContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_addE;
	}
}


export class MulEContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public postfix_list(): PostfixContext[] {
		return this.getTypedRuleContexts(PostfixContext) as PostfixContext[];
	}
	public postfix(i: number): PostfixContext {
		return this.getTypedRuleContext(PostfixContext, i) as PostfixContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_mulE;
	}
}


export class PostfixContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public atom(): AtomContext {
		return this.getTypedRuleContext(AtomContext, 0) as AtomContext;
	}
	public ident_list(): IdentContext[] {
		return this.getTypedRuleContexts(IdentContext) as IdentContext[];
	}
	public ident(i: number): IdentContext {
		return this.getTypedRuleContext(IdentContext, i) as IdentContext;
	}
	public args_list(): ArgsContext[] {
		return this.getTypedRuleContexts(ArgsContext) as ArgsContext[];
	}
	public args(i: number): ArgsContext {
		return this.getTypedRuleContext(ArgsContext, i) as ArgsContext;
	}
	public expr_list(): ExprContext[] {
		return this.getTypedRuleContexts(ExprContext) as ExprContext[];
	}
	public expr(i: number): ExprContext {
		return this.getTypedRuleContext(ExprContext, i) as ExprContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_postfix;
	}
}


export class ArgsContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public arg_list(): ArgContext[] {
		return this.getTypedRuleContexts(ArgContext) as ArgContext[];
	}
	public arg(i: number): ArgContext {
		return this.getTypedRuleContext(ArgContext, i) as ArgContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_args;
	}
}


export class ArgContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public expr(): ExprContext {
		return this.getTypedRuleContext(ExprContext, 0) as ExprContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_arg;
	}
}


export class AtomContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public NUMBER(): TerminalNode {
		return this.getToken(VerumParser.NUMBER, 0);
	}
	public STRING(): TerminalNode {
		return this.getToken(VerumParser.STRING, 0);
	}
	public expr_list(): ExprContext[] {
		return this.getTypedRuleContexts(ExprContext) as ExprContext[];
	}
	public expr(i: number): ExprContext {
		return this.getTypedRuleContext(ExprContext, i) as ExprContext;
	}
	public arg_list(): ArgContext[] {
		return this.getTypedRuleContexts(ArgContext) as ArgContext[];
	}
	public arg(i: number): ArgContext {
		return this.getTypedRuleContext(ArgContext, i) as ArgContext;
	}
	public record(): RecordContext {
		return this.getTypedRuleContext(RecordContext, 0) as RecordContext;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
	public block_list(): BlockContext[] {
		return this.getTypedRuleContexts(BlockContext) as BlockContext[];
	}
	public block(i: number): BlockContext {
		return this.getTypedRuleContext(BlockContext, i) as BlockContext;
	}
	public arm_list(): ArmContext[] {
		return this.getTypedRuleContexts(ArmContext) as ArmContext[];
	}
	public arm(i: number): ArmContext {
		return this.getTypedRuleContext(ArmContext, i) as ArmContext;
	}
	public fsep_list(): FsepContext[] {
		return this.getTypedRuleContexts(FsepContext) as FsepContext[];
	}
	public fsep(i: number): FsepContext {
		return this.getTypedRuleContext(FsepContext, i) as FsepContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_atom;
	}
}


export class RecordContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public fsep_list(): FsepContext[] {
		return this.getTypedRuleContexts(FsepContext) as FsepContext[];
	}
	public fsep(i: number): FsepContext {
		return this.getTypedRuleContext(FsepContext, i) as FsepContext;
	}
	public rfield_list(): RfieldContext[] {
		return this.getTypedRuleContexts(RfieldContext) as RfieldContext[];
	}
	public rfield(i: number): RfieldContext {
		return this.getTypedRuleContext(RfieldContext, i) as RfieldContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_record;
	}
}


export class RfieldContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public expr(): ExprContext {
		return this.getTypedRuleContext(ExprContext, 0) as ExprContext;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_rfield;
	}
}


export class ArmContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public mpat(): MpatContext {
		return this.getTypedRuleContext(MpatContext, 0) as MpatContext;
	}
	public body(): BodyContext {
		return this.getTypedRuleContext(BodyContext, 0) as BodyContext;
	}
	public expr(): ExprContext {
		return this.getTypedRuleContext(ExprContext, 0) as ExprContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_arm;
	}
}


export class MpatContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public NUMBER(): TerminalNode {
		return this.getToken(VerumParser.NUMBER, 0);
	}
	public mpat_list(): MpatContext[] {
		return this.getTypedRuleContexts(MpatContext) as MpatContext[];
	}
	public mpat(i: number): MpatContext {
		return this.getTypedRuleContext(MpatContext, i) as MpatContext;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
	public fpat_list(): FpatContext[] {
		return this.getTypedRuleContexts(FpatContext) as FpatContext[];
	}
	public fpat(i: number): FpatContext {
		return this.getTypedRuleContext(FpatContext, i) as FpatContext;
	}
	public fsep_list(): FsepContext[] {
		return this.getTypedRuleContexts(FsepContext) as FsepContext[];
	}
	public fsep(i: number): FsepContext {
		return this.getTypedRuleContext(FsepContext, i) as FsepContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_mpat;
	}
}


export class FpatContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
	public mpat(): MpatContext {
		return this.getTypedRuleContext(MpatContext, 0) as MpatContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_fpat;
	}
}


export class IdentContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public IDENT(): TerminalNode {
		return this.getToken(VerumParser.IDENT, 0);
	}
	public SETOPTIONS(): TerminalNode {
		return this.getToken(VerumParser.SETOPTIONS, 0);
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_ident;
	}
}
