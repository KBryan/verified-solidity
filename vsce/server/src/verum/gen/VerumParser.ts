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
	public static readonly T__69 = 70;
	public static readonly SETOPTIONS = 71;
	public static readonly VERSION = 72;
	public static readonly NUMBER = 73;
	public static readonly BADNUMBER = 74;
	public static readonly STRING = 75;
	public static readonly IDENT = 76;
	public static readonly NL = 77;
	public static readonly COMMENT = 78;
	public static readonly WS = 79;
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
	public static readonly RULE_protocolBody = 20;
	public static readonly RULE_decl = 21;
	public static readonly RULE_stmt = 22;
	public static readonly RULE_ifStmt = 23;
	public static readonly RULE_clauses = 24;
	public static readonly RULE_apiFun = 25;
	public static readonly RULE_state = 26;
	public static readonly RULE_invariant = 27;
	public static readonly RULE_pubNames = 28;
	public static readonly RULE_handler = 29;
	public static readonly RULE_reduceTimeout = 30;
	public static readonly RULE_expr = 31;
	public static readonly RULE_body = 32;
	public static readonly RULE_pipe = 33;
	public static readonly RULE_orE = 34;
	public static readonly RULE_andE = 35;
	public static readonly RULE_notE = 36;
	public static readonly RULE_cmpE = 37;
	public static readonly RULE_addE = 38;
	public static readonly RULE_mulE = 39;
	public static readonly RULE_postfix = 40;
	public static readonly RULE_postTail = 41;
	public static readonly RULE_args = 42;
	public static readonly RULE_arg = 43;
	public static readonly RULE_atom = 44;
	public static readonly RULE_record = 45;
	public static readonly RULE_rfield = 46;
	public static readonly RULE_arm = 47;
	public static readonly RULE_mpat = 48;
	public static readonly RULE_fpat = 49;
	public static readonly RULE_member = 50;
	public static readonly RULE_ident = 51;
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
                                                            "'['", "']'", 
                                                            "'call'", "'allowing'", 
                                                            "'fork'", "'within'", 
                                                            "'else'", "'delete'", 
                                                            "'publishes'", 
                                                            "'pays'", "'if'", 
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
                                                             null, "SETOPTIONS", 
                                                             "VERSION", 
                                                             "NUMBER", "BADNUMBER", 
                                                             "STRING", "IDENT", 
                                                             "NL", "COMMENT", 
                                                             "WS" ];
	// tslint:disable:no-trailing-whitespace
	public static readonly ruleNames: string[] = [
		"module_", "sep", "topItem", "letItem", "pattern", "fnItem", "params", 
		"param", "block", "fsep", "typeItem", "variant", "tfield", "type", "targ", 
		"interfaceItem", "fieldBlock", "field", "event", "protocol", "protocolBody", 
		"decl", "stmt", "ifStmt", "clauses", "apiFun", "state", "invariant", "pubNames", 
		"handler", "reduceTimeout", "expr", "body", "pipe", "orE", "andE", "notE", 
		"cmpE", "addE", "mulE", "postfix", "postTail", "args", "arg", "atom", 
		"record", "rfield", "arm", "mpat", "fpat", "member", "ident",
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
			this.state = 107;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===2 || _la===77) {
				{
				{
				this.state = 104;
				this.sep();
				}
				}
				this.state = 109;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 110;
			this.match(VerumParser.T__0);
			this.state = 111;
			this.match(VerumParser.VERSION);
			this.state = 121;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 2, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 113;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					do {
						{
						{
						this.state = 112;
						this.sep();
						}
						}
						this.state = 115;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					} while (_la===2 || _la===77);
					this.state = 117;
					this.topItem();
					}
					}
				}
				this.state = 123;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 2, this._ctx);
			}
			this.state = 127;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===2 || _la===77) {
				{
				{
				this.state = 124;
				this.sep();
				}
				}
				this.state = 129;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 130;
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
			this.state = 132;
			_la = this._input.LA(1);
			if(!(_la===2 || _la===77)) {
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
			this.state = 169;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 10, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 134;
				this.match(VerumParser.T__2);
				this.state = 135;
				this.match(VerumParser.STRING);
				this.state = 149;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 4:
					{
					this.state = 136;
					this.match(VerumParser.T__3);
					this.state = 137;
					this.ident();
					}
					break;
				case 5:
					{
					this.state = 138;
					this.match(VerumParser.T__4);
					this.state = 139;
					this.ident();
					this.state = 144;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 140;
						this.match(VerumParser.T__5);
						this.state = 141;
						this.ident();
						}
						}
						this.state = 146;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					this.state = 147;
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
				this.state = 152;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===8) {
					{
					this.state = 151;
					this.match(VerumParser.T__7);
					}
				}

				this.state = 154;
				this.letItem();
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 156;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===8) {
					{
					this.state = 155;
					this.match(VerumParser.T__7);
					}
				}

				this.state = 158;
				this.fnItem();
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 160;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===8) {
					{
					this.state = 159;
					this.match(VerumParser.T__7);
					}
				}

				this.state = 162;
				this.typeItem();
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 164;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===8) {
					{
					this.state = 163;
					this.match(VerumParser.T__7);
					}
				}

				this.state = 166;
				this.interfaceItem();
				}
				break;
			case 6:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 167;
				this.protocol();
				}
				break;
			case 7:
				this.enterOuterAlt(localctx, 7);
				{
				this.state = 168;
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
			this.state = 171;
			this.match(VerumParser.T__8);
			this.state = 172;
			this.pattern();
			this.state = 173;
			this.match(VerumParser.T__9);
			this.state = 174;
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
			this.state = 219;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 4:
			case 25:
			case 26:
			case 28:
			case 31:
			case 33:
			case 34:
			case 37:
			case 38:
			case 40:
			case 42:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 51:
			case 71:
			case 76:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 176;
				this.ident();
				}
				break;
			case 11:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 177;
				this.match(VerumParser.T__10);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 178;
				this.match(VerumParser.T__4);
				this.state = 187;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516588592) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 516787) !== 0) || _la===71 || _la===76) {
					{
					this.state = 179;
					this.pattern();
					this.state = 184;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 180;
						this.match(VerumParser.T__5);
						this.state = 181;
						this.pattern();
						}
						}
						this.state = 186;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 189;
				this.match(VerumParser.T__6);
				}
				break;
			case 12:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 190;
				this.match(VerumParser.T__11);
				this.state = 194;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 13, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 191;
						this.fsep();
						}
						}
					}
					this.state = 196;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 13, this._ctx);
				}
				this.state = 210;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 516787) !== 0) || _la===71 || _la===76) {
					{
					this.state = 197;
					this.ident();
					this.state = 207;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 15, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 199;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 198;
								this.fsep();
								}
								}
								this.state = 201;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===6 || _la===77);
							this.state = 203;
							this.ident();
							}
							}
						}
						this.state = 209;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 15, this._ctx);
					}
					}
				}

				this.state = 215;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===77) {
					{
					{
					this.state = 212;
					this.fsep();
					}
					}
					this.state = 217;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 218;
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
			this.state = 221;
			this.match(VerumParser.T__13);
			this.state = 222;
			this.ident();
			this.state = 223;
			this.params();
			this.state = 226;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===15) {
				{
				this.state = 224;
				this.match(VerumParser.T__14);
				this.state = 225;
				this.type_();
				}
			}

			this.state = 231;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 10:
				{
				this.state = 228;
				this.match(VerumParser.T__9);
				this.state = 229;
				this.expr();
				}
				break;
			case 12:
				{
				this.state = 230;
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
			this.state = 233;
			this.match(VerumParser.T__4);
			this.state = 242;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516584464) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 516787) !== 0) || _la===71 || _la===76) {
				{
				this.state = 234;
				this.param();
				this.state = 239;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 235;
					this.match(VerumParser.T__5);
					this.state = 236;
					this.param();
					}
					}
					this.state = 241;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				}
			}

			this.state = 244;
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
			this.state = 248;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 4:
			case 25:
			case 26:
			case 28:
			case 31:
			case 33:
			case 34:
			case 37:
			case 38:
			case 40:
			case 42:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 51:
			case 71:
			case 76:
				{
				this.state = 246;
				this.ident();
				}
				break;
			case 11:
				{
				this.state = 247;
				this.match(VerumParser.T__10);
				}
				break;
			default:
				throw new NoViableAltException(this);
			}
			this.state = 252;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===16) {
				{
				this.state = 250;
				this.match(VerumParser.T__15);
				this.state = 251;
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
			this.state = 254;
			this.match(VerumParser.T__11);
			this.state = 258;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 25, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 255;
					this.sep();
					}
					}
				}
				this.state = 260;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 25, this._ctx);
			}
			this.state = 274;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 4261433904) !== 0) || ((((_la - 32)) & ~0x1F) === 0 && ((1 << (_la - 32)) & 17819119) !== 0) || ((((_la - 68)) & ~0x1F) === 0 && ((1 << (_la - 68)) & 431) !== 0)) {
				{
				this.state = 261;
				this.stmt();
				this.state = 271;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 27, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 263;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 262;
							this.sep();
							}
							}
							this.state = 265;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===2 || _la===77);
						this.state = 267;
						this.stmt();
						}
						}
					}
					this.state = 273;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 27, this._ctx);
				}
				}
			}

			this.state = 279;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===2 || _la===77) {
				{
				{
				this.state = 276;
				this.sep();
				}
				}
				this.state = 281;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 282;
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
			this.state = 284;
			_la = this._input.LA(1);
			if(!(_la===6 || _la===77)) {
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
			this.state = 286;
			this.match(VerumParser.T__16);
			this.state = 287;
			this.ident();
			this.state = 288;
			this.match(VerumParser.T__9);
			this.state = 302;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 32, this._ctx) ) {
			case 1:
				{
				this.state = 290;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===18) {
					{
					this.state = 289;
					this.match(VerumParser.T__17);
					}
				}

				this.state = 292;
				this.variant();
				this.state = 295;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				do {
					{
					{
					this.state = 293;
					this.match(VerumParser.T__17);
					this.state = 294;
					this.variant();
					}
					}
					this.state = 297;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				} while (_la===18);
				}
				break;
			case 2:
				{
				this.state = 299;
				this.match(VerumParser.T__17);
				this.state = 300;
				this.variant();
				}
				break;
			case 3:
				{
				this.state = 301;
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
			this.state = 304;
			this.ident();
			this.state = 338;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 12:
				{
				this.state = 305;
				this.match(VerumParser.T__11);
				this.state = 309;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 33, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 306;
						this.fsep();
						}
						}
					}
					this.state = 311;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 33, this._ctx);
				}
				this.state = 325;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 516787) !== 0) || _la===71 || _la===76) {
					{
					this.state = 312;
					this.tfield();
					this.state = 322;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 35, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 314;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 313;
								this.fsep();
								}
								}
								this.state = 316;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===6 || _la===77);
							this.state = 318;
							this.tfield();
							}
							}
						}
						this.state = 324;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 35, this._ctx);
					}
					}
				}

				this.state = 330;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===77) {
					{
					{
					this.state = 327;
					this.fsep();
					}
					}
					this.state = 332;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 333;
				this.match(VerumParser.T__12);
				}
				break;
			case 5:
				{
				this.state = 334;
				this.match(VerumParser.T__4);
				this.state = 335;
				this.type_();
				this.state = 336;
				this.match(VerumParser.T__6);
				}
				break;
			case -1:
			case 2:
			case 18:
			case 77:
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
			this.state = 340;
			this.ident();
			this.state = 341;
			this.match(VerumParser.T__15);
			this.state = 342;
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
			this.state = 433;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 51, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 344;
				this.match(VerumParser.T__4);
				this.state = 345;
				this.match(VerumParser.T__6);
				this.state = 348;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===15) {
					{
					this.state = 346;
					this.match(VerumParser.T__14);
					this.state = 347;
					this.type_();
					}
				}

				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 350;
				this.match(VerumParser.T__4);
				this.state = 351;
				this.type_();
				this.state = 356;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 352;
					this.match(VerumParser.T__5);
					this.state = 353;
					this.type_();
					}
					}
					this.state = 358;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 359;
				this.match(VerumParser.T__6);
				this.state = 362;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===15) {
					{
					this.state = 360;
					this.match(VerumParser.T__14);
					this.state = 361;
					this.type_();
					}
				}

				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 364;
				this.match(VerumParser.T__11);
				this.state = 368;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===77) {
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
				this.ident();
				this.state = 372;
				this.match(VerumParser.T__15);
				this.state = 373;
				this.type_();
				this.state = 374;
				this.match(VerumParser.T__17);
				this.state = 375;
				this.expr();
				this.state = 379;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===77) {
					{
					{
					this.state = 376;
					this.match(VerumParser.NL);
					}
					}
					this.state = 381;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 382;
				this.match(VerumParser.T__12);
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 384;
				this.match(VerumParser.T__11);
				this.state = 388;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===77) {
					{
					{
					this.state = 385;
					this.fsep();
					}
					}
					this.state = 390;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 391;
				this.tfield();
				this.state = 401;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 46, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 393;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 392;
							this.fsep();
							}
							}
							this.state = 395;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===77);
						this.state = 397;
						this.tfield();
						}
						}
					}
					this.state = 403;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 46, this._ctx);
				}
				this.state = 407;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===77) {
					{
					{
					this.state = 404;
					this.fsep();
					}
					}
					this.state = 409;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 410;
				this.match(VerumParser.T__12);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 412;
				this.ident();
				this.state = 417;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===19) {
					{
					{
					this.state = 413;
					this.match(VerumParser.T__18);
					this.state = 414;
					this.member();
					}
					}
					this.state = 419;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 431;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===5) {
					{
					this.state = 420;
					this.match(VerumParser.T__4);
					this.state = 421;
					this.targ();
					this.state = 426;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 422;
						this.match(VerumParser.T__5);
						this.state = 423;
						this.targ();
						}
						}
						this.state = 428;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					this.state = 429;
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
			this.state = 437;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 73:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 435;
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
			case 37:
			case 38:
			case 40:
			case 42:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 51:
			case 71:
			case 76:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 436;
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
			this.state = 439;
			this.match(VerumParser.T__19);
			this.state = 440;
			this.ident();
			this.state = 441;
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
			this.state = 443;
			this.match(VerumParser.T__11);
			this.state = 447;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 53, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 444;
					this.fsep();
					}
					}
				}
				this.state = 449;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 53, this._ctx);
			}
			this.state = 463;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518679568) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 516787) !== 0) || _la===71 || _la===76) {
				{
				this.state = 450;
				this.field();
				this.state = 460;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 55, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 452;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 451;
							this.fsep();
							}
							}
							this.state = 454;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===77);
						this.state = 456;
						this.field();
						}
						}
					}
					this.state = 462;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 55, this._ctx);
				}
				}
			}

			this.state = 468;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===6 || _la===77) {
				{
				{
				this.state = 465;
				this.fsep();
				}
				}
				this.state = 470;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 471;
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
			this.state = 479;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 21:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 473;
				this.match(VerumParser.T__20);
				this.state = 474;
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
			case 37:
			case 38:
			case 40:
			case 42:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 51:
			case 71:
			case 76:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 475;
				this.ident();
				this.state = 476;
				this.match(VerumParser.T__15);
				this.state = 477;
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
			this.state = 481;
			this.ident();
			this.state = 482;
			this.match(VerumParser.T__4);
			this.state = 491;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516586544) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 516787) !== 0) || _la===71 || _la===76) {
				{
				this.state = 483;
				this.type_();
				this.state = 488;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 484;
					this.match(VerumParser.T__5);
					this.state = 485;
					this.type_();
					}
					}
					this.state = 490;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				}
			}

			this.state = 493;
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
			this.state = 495;
			this.match(VerumParser.T__21);
			this.state = 496;
			this.ident();
			this.state = 497;
			this.match(VerumParser.T__11);
			this.state = 501;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 61, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 498;
					this.sep();
					}
					}
				}
				this.state = 503;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 61, this._ctx);
			}
			this.state = 505;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 4286599728) !== 0) || ((((_la - 32)) & ~0x1F) === 0 && ((1 << (_la - 32)) & 17819119) !== 0) || ((((_la - 68)) & ~0x1F) === 0 && ((1 << (_la - 68)) & 431) !== 0)) {
				{
				this.state = 504;
				this.protocolBody();
				}
			}

			this.state = 510;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===2 || _la===77) {
				{
				{
				this.state = 507;
				this.sep();
				}
				}
				this.state = 512;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 513;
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
	public protocolBody(): ProtocolBodyContext {
		let localctx: ProtocolBodyContext = new ProtocolBodyContext(this, this._ctx, this.state);
		this.enterRule(localctx, 40, VerumParser.RULE_protocolBody);
		let _la: number;
		try {
			let _alt: number;
			this.state = 561;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 72, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 515;
				this.decl();
				this.state = 525;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 65, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 517;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 516;
							this.sep();
							}
							}
							this.state = 519;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===2 || _la===77);
						this.state = 521;
						this.decl();
						}
						}
					}
					this.state = 527;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 65, this._ctx);
				}
				this.state = 546;
				this._errHandler.sync(this);
				switch ( this._interp.adaptivePredict(this._input, 69, this._ctx) ) {
				case 1:
					{
					this.state = 529;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					do {
						{
						{
						this.state = 528;
						this.sep();
						}
						}
						this.state = 531;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					} while (_la===2 || _la===77);
					this.state = 533;
					this.stmt();
					this.state = 543;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 68, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 535;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 534;
								this.sep();
								}
								}
								this.state = 537;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===2 || _la===77);
							this.state = 539;
							this.stmt();
							}
							}
						}
						this.state = 545;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 68, this._ctx);
					}
					}
					break;
				}
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 548;
				this.stmt();
				this.state = 558;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 71, this._ctx);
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
							this.sep();
							}
							}
							this.state = 552;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===2 || _la===77);
						this.state = 554;
						this.stmt();
						}
						}
					}
					this.state = 560;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 71, this._ctx);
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
	public decl(): DeclContext {
		let localctx: DeclContext = new DeclContext(this, this._ctx, this.state);
		this.enterRule(localctx, 42, VerumParser.RULE_decl);
		let _la: number;
		try {
			let _alt: number;
			this.state = 612;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 23:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 563;
				this.match(VerumParser.T__22);
				this.state = 564;
				this.ident();
				this.state = 565;
				this.fieldBlock();
				}
				break;
			case 24:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 567;
				this.match(VerumParser.T__23);
				this.state = 568;
				this.ident();
				this.state = 569;
				this.fieldBlock();
				}
				break;
			case 25:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 571;
				this.match(VerumParser.T__24);
				this.state = 572;
				this.ident();
				this.state = 573;
				this.fieldBlock();
				}
				break;
			case 26:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 575;
				this.match(VerumParser.T__25);
				this.state = 576;
				this.ident();
				this.state = 577;
				this.match(VerumParser.T__11);
				this.state = 581;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 73, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 578;
						this.fsep();
						}
						}
					}
					this.state = 583;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 73, this._ctx);
				}
				this.state = 597;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 516787) !== 0) || _la===71 || _la===76) {
					{
					this.state = 584;
					this.event();
					this.state = 594;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 75, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 586;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 585;
								this.fsep();
								}
								}
								this.state = 588;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===6 || _la===77);
							this.state = 590;
							this.event();
							}
							}
						}
						this.state = 596;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 75, this._ctx);
					}
					}
				}

				this.state = 602;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===77) {
					{
					{
					this.state = 599;
					this.fsep();
					}
					}
					this.state = 604;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 605;
				this.match(VerumParser.T__12);
				}
				break;
			case 71:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 607;
				this.match(VerumParser.SETOPTIONS);
				this.state = 608;
				this.match(VerumParser.T__4);
				this.state = 609;
				this.expr();
				this.state = 610;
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
		this.enterRule(localctx, 44, VerumParser.RULE_stmt);
		let _la: number;
		try {
			let _alt: number;
			this.state = 825;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 108, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 614;
				this.letItem();
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 615;
				this.fnItem();
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 616;
				this.ifStmt();
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 617;
				this.match(VerumParser.T__26);
				this.state = 618;
				this.expr();
				this.state = 619;
				this.match(VerumParser.T__27);
				this.state = 620;
				this.expr();
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 622;
				this.match(VerumParser.T__28);
				this.state = 623;
				this.expr();
				}
				break;
			case 6:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 624;
				this.match(VerumParser.T__29);
				this.state = 625;
				this.state_();
				this.state = 627;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				do {
					{
					{
					this.state = 626;
					this.invariant();
					}
					}
					this.state = 629;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				} while (_la===48);
				this.state = 631;
				this.match(VerumParser.T__30);
				this.state = 632;
				this.expr();
				this.state = 633;
				this.block();
				}
				break;
			case 7:
				this.enterOuterAlt(localctx, 7);
				{
				this.state = 635;
				this.match(VerumParser.T__31);
				this.state = 636;
				this.state_();
				this.state = 638;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				do {
					{
					{
					this.state = 637;
					this.invariant();
					}
					}
					this.state = 640;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				} while (_la===48);
				this.state = 642;
				this.match(VerumParser.T__30);
				this.state = 643;
				this.expr();
				this.state = 644;
				this.match(VerumParser.T__11);
				this.state = 648;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 81, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 645;
						this.sep();
						}
						}
					}
					this.state = 650;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 81, this._ctx);
				}
				this.state = 664;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===49) {
					{
					this.state = 651;
					this.handler();
					this.state = 661;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 83, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 653;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 652;
								this.sep();
								}
								}
								this.state = 655;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===2 || _la===77);
							this.state = 657;
							this.handler();
							}
							}
						}
						this.state = 663;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 83, this._ctx);
					}
					}
				}

				this.state = 669;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 85, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 666;
						this.sep();
						}
						}
					}
					this.state = 671;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 85, this._ctx);
				}
				this.state = 673;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===40) {
					{
					this.state = 672;
					this.reduceTimeout();
					}
				}

				this.state = 678;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===2 || _la===77) {
					{
					{
					this.state = 675;
					this.sep();
					}
					}
					this.state = 680;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 681;
				this.match(VerumParser.T__12);
				}
				break;
			case 8:
				this.enterOuterAlt(localctx, 8);
				{
				this.state = 683;
				this.match(VerumParser.T__32);
				this.state = 684;
				this.ident();
				this.state = 688;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (((((_la - 5)) & ~0x1F) === 0 && ((1 << (_la - 5)) & 1073758209) !== 0)) {
					{
					{
					this.state = 685;
					this.postTail();
					}
					}
					this.state = 690;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 691;
				this.block();
				}
				break;
			case 9:
				this.enterOuterAlt(localctx, 9);
				{
				this.state = 693;
				this.match(VerumParser.T__33);
				this.state = 694;
				this.match(VerumParser.T__34);
				this.state = 706;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518700080) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 8909495) !== 0) || ((((_la - 68)) & ~0x1F) === 0 && ((1 << (_la - 68)) & 431) !== 0)) {
					{
					this.state = 695;
					this.arg();
					this.state = 700;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 89, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 696;
							this.match(VerumParser.T__5);
							this.state = 697;
							this.arg();
							}
							}
						}
						this.state = 702;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 89, this._ctx);
					}
					this.state = 704;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					if (_la===6) {
						{
						this.state = 703;
						this.match(VerumParser.T__5);
						}
					}

					}
				}

				this.state = 708;
				this.match(VerumParser.T__35);
				this.state = 712;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (((((_la - 5)) & ~0x1F) === 0 && ((1 << (_la - 5)) & 1073758209) !== 0)) {
					{
					{
					this.state = 709;
					this.postTail();
					}
					}
					this.state = 714;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 715;
				this.block();
				}
				break;
			case 10:
				this.enterOuterAlt(localctx, 10);
				{
				this.state = 716;
				this.match(VerumParser.T__36);
				this.state = 717;
				this.apiFun();
				this.state = 718;
				this.match(VerumParser.T__4);
				this.state = 727;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 516787) !== 0) || _la===71 || _la===76) {
					{
					this.state = 719;
					this.ident();
					this.state = 724;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 720;
						this.match(VerumParser.T__5);
						this.state = 721;
						this.ident();
						}
						}
						this.state = 726;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 729;
				this.match(VerumParser.T__6);
				this.state = 732;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===38) {
					{
					this.state = 730;
					this.match(VerumParser.T__37);
					this.state = 731;
					this.expr();
					}
				}

				this.state = 734;
				this.clauses();
				this.state = 735;
				this.match(VerumParser.T__3);
				this.state = 736;
				this.ident();
				this.state = 738;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 737;
					this.block();
					}
				}

				}
				break;
			case 11:
				this.enterOuterAlt(localctx, 11);
				{
				this.state = 740;
				this.match(VerumParser.T__38);
				this.state = 741;
				this.match(VerumParser.T__11);
				this.state = 745;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 97, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 742;
						this.sep();
						}
						}
					}
					this.state = 747;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 97, this._ctx);
				}
				this.state = 761;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===49) {
					{
					this.state = 748;
					this.handler();
					this.state = 758;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 99, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 750;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 749;
								this.sep();
								}
								}
								this.state = 752;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===2 || _la===77);
							this.state = 754;
							this.handler();
							}
							}
						}
						this.state = 760;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 99, this._ctx);
					}
					}
				}

				this.state = 766;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 101, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 763;
						this.sep();
						}
						}
					}
					this.state = 768;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 101, this._ctx);
				}
				this.state = 776;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===40) {
					{
					this.state = 769;
					this.match(VerumParser.T__39);
					this.state = 770;
					this.expr();
					this.state = 771;
					this.match(VerumParser.T__40);
					this.state = 774;
					this._errHandler.sync(this);
					switch ( this._interp.adaptivePredict(this._input, 102, this._ctx) ) {
					case 1:
						{
						this.state = 772;
						this.block();
						}
						break;
					case 2:
						{
						this.state = 773;
						this.expr();
						}
						break;
					}
					}
				}

				this.state = 781;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===2 || _la===77) {
					{
					{
					this.state = 778;
					this.sep();
					}
					}
					this.state = 783;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 784;
				this.match(VerumParser.T__12);
				}
				break;
			case 12:
				this.enterOuterAlt(localctx, 12);
				{
				this.state = 785;
				this.match(VerumParser.T__41);
				this.state = 786;
				this.ident();
				this.state = 790;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 105, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 787;
						this.postTail();
						}
						}
					}
					this.state = 792;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 105, this._ctx);
				}
				this.state = 793;
				this.match(VerumParser.T__34);
				this.state = 794;
				this.expr();
				this.state = 795;
				this.match(VerumParser.T__35);
				}
				break;
			case 13:
				this.enterOuterAlt(localctx, 13);
				{
				this.state = 797;
				this.expr();
				this.state = 798;
				this.match(VerumParser.T__42);
				this.state = 799;
				this.pubNames();
				this.state = 800;
				this.clauses();
				this.state = 802;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 801;
					this.block();
					}
				}

				}
				break;
			case 14:
				this.enterOuterAlt(localctx, 14);
				{
				this.state = 804;
				this.expr();
				this.state = 805;
				this.match(VerumParser.T__43);
				this.state = 806;
				this.expr();
				this.state = 807;
				this.clauses();
				this.state = 809;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 808;
					this.block();
					}
				}

				}
				break;
			case 15:
				this.enterOuterAlt(localctx, 15);
				{
				this.state = 811;
				this.postfix();
				this.state = 812;
				this.match(VerumParser.T__34);
				this.state = 813;
				this.expr();
				this.state = 814;
				this.match(VerumParser.T__35);
				this.state = 815;
				this.match(VerumParser.T__9);
				this.state = 816;
				this.expr();
				}
				break;
			case 16:
				this.enterOuterAlt(localctx, 16);
				{
				this.state = 818;
				this.postfix();
				this.state = 819;
				this.match(VerumParser.T__18);
				this.state = 820;
				this.member();
				this.state = 821;
				this.match(VerumParser.T__9);
				this.state = 822;
				this.expr();
				}
				break;
			case 17:
				this.enterOuterAlt(localctx, 17);
				{
				this.state = 824;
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
		this.enterRule(localctx, 46, VerumParser.RULE_ifStmt);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 827;
			this.match(VerumParser.T__44);
			this.state = 828;
			this.expr();
			this.state = 829;
			this.block();
			this.state = 835;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===41) {
				{
				this.state = 830;
				this.match(VerumParser.T__40);
				this.state = 833;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 45:
					{
					this.state = 831;
					this.ifStmt();
					}
					break;
				case 12:
					{
					this.state = 832;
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
		this.enterRule(localctx, 48, VerumParser.RULE_clauses);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 839;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===46) {
				{
				this.state = 837;
				this.match(VerumParser.T__45);
				this.state = 838;
				this.block();
				}
			}

			this.state = 843;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===47) {
				{
				this.state = 841;
				this.match(VerumParser.T__46);
				this.state = 842;
				this.expr();
				}
			}

			this.state = 852;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===40) {
				{
				this.state = 845;
				this.match(VerumParser.T__39);
				this.state = 846;
				this.expr();
				this.state = 847;
				this.match(VerumParser.T__40);
				this.state = 850;
				this._errHandler.sync(this);
				switch ( this._interp.adaptivePredict(this._input, 113, this._ctx) ) {
				case 1:
					{
					this.state = 848;
					this.block();
					}
					break;
				case 2:
					{
					this.state = 849;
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
		this.enterRule(localctx, 50, VerumParser.RULE_apiFun);
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 854;
			this.ident();
			this.state = 855;
			this.match(VerumParser.T__18);
			this.state = 856;
			this.member();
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
		this.enterRule(localctx, 52, VerumParser.RULE_state);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 858;
			this.match(VerumParser.T__4);
			this.state = 872;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 516787) !== 0) || _la===71 || _la===76) {
				{
				this.state = 859;
				this.ident();
				this.state = 860;
				this.match(VerumParser.T__9);
				this.state = 861;
				this.expr();
				this.state = 869;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 862;
					this.match(VerumParser.T__5);
					this.state = 863;
					this.ident();
					this.state = 864;
					this.match(VerumParser.T__9);
					this.state = 865;
					this.expr();
					}
					}
					this.state = 871;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				}
			}

			this.state = 874;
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
		this.enterRule(localctx, 54, VerumParser.RULE_invariant);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 876;
			this.match(VerumParser.T__47);
			this.state = 877;
			this.expr();
			this.state = 882;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===6) {
				{
				{
				this.state = 878;
				this.match(VerumParser.T__5);
				this.state = 879;
				this.expr();
				}
				}
				this.state = 884;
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
		this.enterRule(localctx, 56, VerumParser.RULE_pubNames);
		let _la: number;
		try {
			this.state = 898;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 4:
			case 25:
			case 26:
			case 28:
			case 31:
			case 33:
			case 34:
			case 37:
			case 38:
			case 40:
			case 42:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 51:
			case 71:
			case 76:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 885;
				this.ident();
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 886;
				this.match(VerumParser.T__4);
				this.state = 895;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 516787) !== 0) || _la===71 || _la===76) {
					{
					this.state = 887;
					this.ident();
					this.state = 892;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 888;
						this.match(VerumParser.T__5);
						this.state = 889;
						this.ident();
						}
						}
						this.state = 894;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 897;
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
		this.enterRule(localctx, 58, VerumParser.RULE_handler);
		let _la: number;
		try {
			this.state = 944;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 128, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 900;
				this.match(VerumParser.T__48);
				this.state = 901;
				this.match(VerumParser.T__23);
				this.state = 902;
				this.apiFun();
				this.state = 903;
				this.match(VerumParser.T__4);
				this.state = 912;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 516787) !== 0) || _la===71 || _la===76) {
					{
					this.state = 904;
					this.ident();
					this.state = 909;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 905;
						this.match(VerumParser.T__5);
						this.state = 906;
						this.ident();
						}
						}
						this.state = 911;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 914;
				this.match(VerumParser.T__6);
				this.state = 917;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===38) {
					{
					this.state = 915;
					this.match(VerumParser.T__37);
					this.state = 916;
					this.expr();
					}
				}

				this.state = 919;
				this.clauses();
				this.state = 920;
				this.match(VerumParser.T__3);
				this.state = 921;
				this.ident();
				this.state = 922;
				this.block();
				this.state = 925;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===50) {
					{
					this.state = 923;
					this.match(VerumParser.T__49);
					this.state = 924;
					this.block();
					}
				}

				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 927;
				this.match(VerumParser.T__48);
				this.state = 928;
				this.expr();
				this.state = 930;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 929;
					this.block();
					}
				}

				this.state = 932;
				this.match(VerumParser.T__42);
				this.state = 933;
				this.pubNames();
				this.state = 936;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===51) {
					{
					this.state = 934;
					this.match(VerumParser.T__50);
					this.state = 935;
					this.expr();
					}
				}

				this.state = 938;
				this.clauses();
				this.state = 939;
				this.block();
				this.state = 942;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===50) {
					{
					this.state = 940;
					this.match(VerumParser.T__49);
					this.state = 941;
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
		this.enterRule(localctx, 60, VerumParser.RULE_reduceTimeout);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 946;
			this.match(VerumParser.T__39);
			this.state = 947;
			this.expr();
			this.state = 948;
			this.match(VerumParser.T__40);
			this.state = 949;
			this.expr();
			this.state = 950;
			this.match(VerumParser.T__42);
			this.state = 951;
			this.match(VerumParser.T__4);
			this.state = 952;
			this.match(VerumParser.T__6);
			this.state = 954;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===12) {
				{
				this.state = 953;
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
		this.enterRule(localctx, 62, VerumParser.RULE_expr);
		try {
			this.state = 964;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 14:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 956;
				this.match(VerumParser.T__13);
				this.state = 957;
				this.params();
				this.state = 961;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 12:
					{
					this.state = 958;
					this.block();
					}
					break;
				case 52:
					{
					this.state = 959;
					this.match(VerumParser.T__51);
					this.state = 960;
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
			case 38:
			case 40:
			case 42:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 51:
			case 56:
			case 68:
			case 69:
			case 70:
			case 71:
			case 73:
			case 75:
			case 76:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 963;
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
		this.enterRule(localctx, 64, VerumParser.RULE_body);
		try {
			this.state = 968;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 132, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 966;
				this.block();
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 967;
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
		this.enterRule(localctx, 66, VerumParser.RULE_pipe);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 970;
			this.orE();
			this.state = 975;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===53) {
				{
				{
				this.state = 971;
				this.match(VerumParser.T__52);
				this.state = 972;
				this.orE();
				}
				}
				this.state = 977;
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
		this.enterRule(localctx, 68, VerumParser.RULE_orE);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 978;
			this.andE();
			this.state = 983;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===54) {
				{
				{
				this.state = 979;
				this.match(VerumParser.T__53);
				this.state = 980;
				this.andE();
				}
				}
				this.state = 985;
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
		this.enterRule(localctx, 70, VerumParser.RULE_andE);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 986;
			this.notE();
			this.state = 991;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===55) {
				{
				{
				this.state = 987;
				this.match(VerumParser.T__54);
				this.state = 988;
				this.notE();
				}
				}
				this.state = 993;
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
		this.enterRule(localctx, 72, VerumParser.RULE_notE);
		try {
			this.state = 997;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 56:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 994;
				this.match(VerumParser.T__55);
				this.state = 995;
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
			case 38:
			case 40:
			case 42:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 51:
			case 68:
			case 69:
			case 70:
			case 71:
			case 73:
			case 75:
			case 76:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 996;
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
		this.enterRule(localctx, 74, VerumParser.RULE_cmpE);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 999;
			this.addE();
			this.state = 1002;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (((((_la - 57)) & ~0x1F) === 0 && ((1 << (_la - 57)) & 63) !== 0)) {
				{
				this.state = 1000;
				_la = this._input.LA(1);
				if(!(((((_la - 57)) & ~0x1F) === 0 && ((1 << (_la - 57)) & 63) !== 0))) {
				this._errHandler.recoverInline(this);
				}
				else {
					this._errHandler.reportMatch(this);
				    this.consume();
				}
				this.state = 1001;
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
		this.enterRule(localctx, 76, VerumParser.RULE_addE);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 1004;
			this.mulE();
			this.state = 1009;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===63 || _la===64) {
				{
				{
				this.state = 1005;
				_la = this._input.LA(1);
				if(!(_la===63 || _la===64)) {
				this._errHandler.recoverInline(this);
				}
				else {
					this._errHandler.reportMatch(this);
				    this.consume();
				}
				this.state = 1006;
				this.mulE();
				}
				}
				this.state = 1011;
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
		this.enterRule(localctx, 78, VerumParser.RULE_mulE);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 1012;
			this.postfix();
			this.state = 1017;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (((((_la - 65)) & ~0x1F) === 0 && ((1 << (_la - 65)) & 7) !== 0)) {
				{
				{
				this.state = 1013;
				_la = this._input.LA(1);
				if(!(((((_la - 65)) & ~0x1F) === 0 && ((1 << (_la - 65)) & 7) !== 0))) {
				this._errHandler.recoverInline(this);
				}
				else {
					this._errHandler.reportMatch(this);
				    this.consume();
				}
				this.state = 1014;
				this.postfix();
				}
				}
				this.state = 1019;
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
		this.enterRule(localctx, 80, VerumParser.RULE_postfix);
		try {
			let _alt: number;
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 1020;
			this.atom();
			this.state = 1024;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 140, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 1021;
					this.postTail();
					}
					}
				}
				this.state = 1026;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 140, this._ctx);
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
	public postTail(): PostTailContext {
		let localctx: PostTailContext = new PostTailContext(this, this._ctx, this.state);
		this.enterRule(localctx, 82, VerumParser.RULE_postTail);
		try {
			this.state = 1034;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 19:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1027;
				this.match(VerumParser.T__18);
				this.state = 1028;
				this.member();
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1029;
				this.args();
				}
				break;
			case 35:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1030;
				this.match(VerumParser.T__34);
				this.state = 1031;
				this.expr();
				this.state = 1032;
				this.match(VerumParser.T__35);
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
	public args(): ArgsContext {
		let localctx: ArgsContext = new ArgsContext(this, this._ctx, this.state);
		this.enterRule(localctx, 84, VerumParser.RULE_args);
		let _la: number;
		try {
			let _alt: number;
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 1036;
			this.match(VerumParser.T__4);
			this.state = 1048;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518700080) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 8909495) !== 0) || ((((_la - 68)) & ~0x1F) === 0 && ((1 << (_la - 68)) & 431) !== 0)) {
				{
				this.state = 1037;
				this.arg();
				this.state = 1042;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 142, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 1038;
						this.match(VerumParser.T__5);
						this.state = 1039;
						this.arg();
						}
						}
					}
					this.state = 1044;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 142, this._ctx);
				}
				this.state = 1046;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===6) {
					{
					this.state = 1045;
					this.match(VerumParser.T__5);
					}
				}

				}
			}

			this.state = 1050;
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
		this.enterRule(localctx, 86, VerumParser.RULE_arg);
		try {
			this.state = 1055;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 21:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1052;
				this.match(VerumParser.T__20);
				this.state = 1053;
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
			case 38:
			case 40:
			case 42:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 51:
			case 56:
			case 68:
			case 69:
			case 70:
			case 71:
			case 73:
			case 75:
			case 76:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1054;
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
		this.enterRule(localctx, 88, VerumParser.RULE_atom);
		let _la: number;
		try {
			let _alt: number;
			this.state = 1143;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 156, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1057;
				this.match(VerumParser.NUMBER);
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1058;
				this.match(VerumParser.STRING);
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1059;
				this.match(VerumParser.T__67);
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 1060;
				this.match(VerumParser.T__68);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 1061;
				this.match(VerumParser.T__4);
				this.state = 1062;
				this.match(VerumParser.T__6);
				}
				break;
			case 6:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 1063;
				this.match(VerumParser.T__4);
				this.state = 1064;
				this.expr();
				this.state = 1069;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 146, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 1065;
						this.match(VerumParser.T__5);
						this.state = 1066;
						this.expr();
						}
						}
					}
					this.state = 1071;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 146, this._ctx);
				}
				this.state = 1073;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===6) {
					{
					this.state = 1072;
					this.match(VerumParser.T__5);
					}
				}

				this.state = 1075;
				this.match(VerumParser.T__6);
				}
				break;
			case 7:
				this.enterOuterAlt(localctx, 7);
				{
				this.state = 1077;
				this.match(VerumParser.T__34);
				this.state = 1089;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518700080) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 8909495) !== 0) || ((((_la - 68)) & ~0x1F) === 0 && ((1 << (_la - 68)) & 431) !== 0)) {
					{
					this.state = 1078;
					this.arg();
					this.state = 1083;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 148, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 1079;
							this.match(VerumParser.T__5);
							this.state = 1080;
							this.arg();
							}
							}
						}
						this.state = 1085;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 148, this._ctx);
					}
					this.state = 1087;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					if (_la===6) {
						{
						this.state = 1086;
						this.match(VerumParser.T__5);
						}
					}

					}
				}

				this.state = 1091;
				this.match(VerumParser.T__35);
				}
				break;
			case 8:
				this.enterOuterAlt(localctx, 8);
				{
				this.state = 1092;
				this.record();
				}
				break;
			case 9:
				this.enterOuterAlt(localctx, 9);
				{
				this.state = 1093;
				this.ident();
				this.state = 1094;
				this.record();
				}
				break;
			case 10:
				this.enterOuterAlt(localctx, 10);
				{
				this.state = 1096;
				this.match(VerumParser.T__44);
				this.state = 1097;
				this.expr();
				this.state = 1098;
				this.block();
				this.state = 1099;
				this.match(VerumParser.T__40);
				this.state = 1107;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===45) {
					{
					{
					this.state = 1100;
					this.match(VerumParser.T__44);
					this.state = 1101;
					this.expr();
					this.state = 1102;
					this.block();
					this.state = 1103;
					this.match(VerumParser.T__40);
					}
					}
					this.state = 1109;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1110;
				this.block();
				}
				break;
			case 11:
				this.enterOuterAlt(localctx, 11);
				{
				this.state = 1112;
				this.match(VerumParser.T__69);
				this.state = 1113;
				this.expr();
				this.state = 1114;
				this.match(VerumParser.T__11);
				this.state = 1118;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===77) {
					{
					{
					this.state = 1115;
					this.fsep();
					}
					}
					this.state = 1120;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1121;
				this.arm();
				this.state = 1131;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 154, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 1123;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 1122;
							this.fsep();
							}
							}
							this.state = 1125;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===77);
						this.state = 1127;
						this.arm();
						}
						}
					}
					this.state = 1133;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 154, this._ctx);
				}
				this.state = 1137;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===77) {
					{
					{
					this.state = 1134;
					this.fsep();
					}
					}
					this.state = 1139;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1140;
				this.match(VerumParser.T__12);
				}
				break;
			case 12:
				this.enterOuterAlt(localctx, 12);
				{
				this.state = 1142;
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
		this.enterRule(localctx, 90, VerumParser.RULE_record);
		let _la: number;
		try {
			let _alt: number;
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 1145;
			this.match(VerumParser.T__11);
			this.state = 1149;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 157, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 1146;
					this.fsep();
					}
					}
				}
				this.state = 1151;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 157, this._ctx);
			}
			this.state = 1165;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518679568) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 516787) !== 0) || _la===71 || _la===76) {
				{
				this.state = 1152;
				this.rfield();
				this.state = 1162;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 159, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 1154;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 1153;
							this.fsep();
							}
							}
							this.state = 1156;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===77);
						this.state = 1158;
						this.rfield();
						}
						}
					}
					this.state = 1164;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 159, this._ctx);
				}
				}
			}

			this.state = 1170;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===6 || _la===77) {
				{
				{
				this.state = 1167;
				this.fsep();
				}
				}
				this.state = 1172;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 1173;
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
		this.enterRule(localctx, 92, VerumParser.RULE_rfield);
		try {
			this.state = 1182;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 162, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1175;
				this.match(VerumParser.T__20);
				this.state = 1176;
				this.expr();
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1177;
				this.ident();
				this.state = 1178;
				this.match(VerumParser.T__15);
				this.state = 1179;
				this.expr();
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1181;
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
		this.enterRule(localctx, 94, VerumParser.RULE_arm);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 1184;
			this.mpat();
			this.state = 1187;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===45) {
				{
				this.state = 1185;
				this.match(VerumParser.T__44);
				this.state = 1186;
				this.expr();
				}
			}

			this.state = 1189;
			this.match(VerumParser.T__51);
			this.state = 1190;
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
		this.enterRule(localctx, 96, VerumParser.RULE_mpat);
		let _la: number;
		try {
			let _alt: number;
			this.state = 1243;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 11:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1192;
				this.match(VerumParser.T__10);
				}
				break;
			case 73:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1193;
				this.match(VerumParser.NUMBER);
				}
				break;
			case 68:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1194;
				this.match(VerumParser.T__67);
				}
				break;
			case 69:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 1195;
				this.match(VerumParser.T__68);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 1196;
				this.match(VerumParser.T__4);
				this.state = 1197;
				this.mpat();
				this.state = 1202;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 1198;
					this.match(VerumParser.T__5);
					this.state = 1199;
					this.mpat();
					}
					}
					this.state = 1204;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1205;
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
			case 37:
			case 38:
			case 40:
			case 42:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 51:
			case 71:
			case 76:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 1207;
				this.ident();
				this.state = 1241;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 5:
					{
					this.state = 1208;
					this.match(VerumParser.T__4);
					this.state = 1209;
					this.mpat();
					this.state = 1210;
					this.match(VerumParser.T__6);
					}
					break;
				case 12:
					{
					this.state = 1212;
					this.match(VerumParser.T__11);
					this.state = 1216;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 165, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 1213;
							this.fsep();
							}
							}
						}
						this.state = 1218;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 165, this._ctx);
					}
					this.state = 1232;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 516787) !== 0) || _la===71 || _la===76) {
						{
						this.state = 1219;
						this.fpat();
						this.state = 1229;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 167, this._ctx);
						while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
							if (_alt === 1) {
								{
								{
								this.state = 1221;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
								do {
									{
									{
									this.state = 1220;
									this.fsep();
									}
									}
									this.state = 1223;
									this._errHandler.sync(this);
									_la = this._input.LA(1);
								} while (_la===6 || _la===77);
								this.state = 1225;
								this.fpat();
								}
								}
							}
							this.state = 1231;
							this._errHandler.sync(this);
							_alt = this._interp.adaptivePredict(this._input, 167, this._ctx);
						}
						}
					}

					this.state = 1237;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6 || _la===77) {
						{
						{
						this.state = 1234;
						this.fsep();
						}
						}
						this.state = 1239;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					this.state = 1240;
					this.match(VerumParser.T__12);
					}
					break;
				case 6:
				case 7:
				case 13:
				case 45:
				case 52:
				case 77:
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
		this.enterRule(localctx, 98, VerumParser.RULE_fpat);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 1245;
			this.ident();
			this.state = 1248;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===16) {
				{
				this.state = 1246;
				this.match(VerumParser.T__15);
				this.state = 1247;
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
	public member(): MemberContext {
		let localctx: MemberContext = new MemberContext(this, this._ctx, this.state);
		this.enterRule(localctx, 100, VerumParser.RULE_member);
		try {
			this.state = 1276;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 4:
			case 25:
			case 26:
			case 28:
			case 31:
			case 33:
			case 34:
			case 37:
			case 38:
			case 40:
			case 42:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 51:
			case 71:
			case 76:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1250;
				this.ident();
				}
				break;
			case 1:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1251;
				this.match(VerumParser.T__0);
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1252;
				this.match(VerumParser.T__2);
				}
				break;
			case 8:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 1253;
				this.match(VerumParser.T__7);
				}
				break;
			case 9:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 1254;
				this.match(VerumParser.T__8);
				}
				break;
			case 14:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 1255;
				this.match(VerumParser.T__13);
				}
				break;
			case 17:
				this.enterOuterAlt(localctx, 7);
				{
				this.state = 1256;
				this.match(VerumParser.T__16);
				}
				break;
			case 20:
				this.enterOuterAlt(localctx, 8);
				{
				this.state = 1257;
				this.match(VerumParser.T__19);
				}
				break;
			case 22:
				this.enterOuterAlt(localctx, 9);
				{
				this.state = 1258;
				this.match(VerumParser.T__21);
				}
				break;
			case 23:
				this.enterOuterAlt(localctx, 10);
				{
				this.state = 1259;
				this.match(VerumParser.T__22);
				}
				break;
			case 24:
				this.enterOuterAlt(localctx, 11);
				{
				this.state = 1260;
				this.match(VerumParser.T__23);
				}
				break;
			case 43:
				this.enterOuterAlt(localctx, 12);
				{
				this.state = 1261;
				this.match(VerumParser.T__42);
				}
				break;
			case 44:
				this.enterOuterAlt(localctx, 13);
				{
				this.state = 1262;
				this.match(VerumParser.T__43);
				}
				break;
			case 30:
				this.enterOuterAlt(localctx, 14);
				{
				this.state = 1263;
				this.match(VerumParser.T__29);
				}
				break;
			case 32:
				this.enterOuterAlt(localctx, 15);
				{
				this.state = 1264;
				this.match(VerumParser.T__31);
				}
				break;
			case 29:
				this.enterOuterAlt(localctx, 16);
				{
				this.state = 1265;
				this.match(VerumParser.T__28);
				}
				break;
			case 27:
				this.enterOuterAlt(localctx, 17);
				{
				this.state = 1266;
				this.match(VerumParser.T__26);
				}
				break;
			case 45:
				this.enterOuterAlt(localctx, 18);
				{
				this.state = 1267;
				this.match(VerumParser.T__44);
				}
				break;
			case 41:
				this.enterOuterAlt(localctx, 19);
				{
				this.state = 1268;
				this.match(VerumParser.T__40);
				}
				break;
			case 70:
				this.enterOuterAlt(localctx, 20);
				{
				this.state = 1269;
				this.match(VerumParser.T__69);
				}
				break;
			case 55:
				this.enterOuterAlt(localctx, 21);
				{
				this.state = 1270;
				this.match(VerumParser.T__54);
				}
				break;
			case 54:
				this.enterOuterAlt(localctx, 22);
				{
				this.state = 1271;
				this.match(VerumParser.T__53);
				}
				break;
			case 56:
				this.enterOuterAlt(localctx, 23);
				{
				this.state = 1272;
				this.match(VerumParser.T__55);
				}
				break;
			case 68:
				this.enterOuterAlt(localctx, 24);
				{
				this.state = 1273;
				this.match(VerumParser.T__67);
				}
				break;
			case 69:
				this.enterOuterAlt(localctx, 25);
				{
				this.state = 1274;
				this.match(VerumParser.T__68);
				}
				break;
			case 39:
				this.enterOuterAlt(localctx, 26);
				{
				this.state = 1275;
				this.match(VerumParser.T__38);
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
	public ident(): IdentContext {
		let localctx: IdentContext = new IdentContext(this, this._ctx, this.state);
		this.enterRule(localctx, 102, VerumParser.RULE_ident);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 1278;
			_la = this._input.LA(1);
			if(!((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 516787) !== 0) || _la===71 || _la===76)) {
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

	public static readonly _serializedATN: number[] = [4,1,79,1281,2,0,7,0,
	2,1,7,1,2,2,7,2,2,3,7,3,2,4,7,4,2,5,7,5,2,6,7,6,2,7,7,7,2,8,7,8,2,9,7,9,
	2,10,7,10,2,11,7,11,2,12,7,12,2,13,7,13,2,14,7,14,2,15,7,15,2,16,7,16,2,
	17,7,17,2,18,7,18,2,19,7,19,2,20,7,20,2,21,7,21,2,22,7,22,2,23,7,23,2,24,
	7,24,2,25,7,25,2,26,7,26,2,27,7,27,2,28,7,28,2,29,7,29,2,30,7,30,2,31,7,
	31,2,32,7,32,2,33,7,33,2,34,7,34,2,35,7,35,2,36,7,36,2,37,7,37,2,38,7,38,
	2,39,7,39,2,40,7,40,2,41,7,41,2,42,7,42,2,43,7,43,2,44,7,44,2,45,7,45,2,
	46,7,46,2,47,7,47,2,48,7,48,2,49,7,49,2,50,7,50,2,51,7,51,1,0,5,0,106,8,
	0,10,0,12,0,109,9,0,1,0,1,0,1,0,4,0,114,8,0,11,0,12,0,115,1,0,1,0,5,0,120,
	8,0,10,0,12,0,123,9,0,1,0,5,0,126,8,0,10,0,12,0,129,9,0,1,0,1,0,1,1,1,1,
	1,2,1,2,1,2,1,2,1,2,1,2,1,2,1,2,5,2,143,8,2,10,2,12,2,146,9,2,1,2,1,2,3,
	2,150,8,2,1,2,3,2,153,8,2,1,2,1,2,3,2,157,8,2,1,2,1,2,3,2,161,8,2,1,2,1,
	2,3,2,165,8,2,1,2,1,2,1,2,3,2,170,8,2,1,3,1,3,1,3,1,3,1,3,1,4,1,4,1,4,1,
	4,1,4,1,4,5,4,183,8,4,10,4,12,4,186,9,4,3,4,188,8,4,1,4,1,4,1,4,5,4,193,
	8,4,10,4,12,4,196,9,4,1,4,1,4,4,4,200,8,4,11,4,12,4,201,1,4,1,4,5,4,206,
	8,4,10,4,12,4,209,9,4,3,4,211,8,4,1,4,5,4,214,8,4,10,4,12,4,217,9,4,1,4,
	3,4,220,8,4,1,5,1,5,1,5,1,5,1,5,3,5,227,8,5,1,5,1,5,1,5,3,5,232,8,5,1,6,
	1,6,1,6,1,6,5,6,238,8,6,10,6,12,6,241,9,6,3,6,243,8,6,1,6,1,6,1,7,1,7,3,
	7,249,8,7,1,7,1,7,3,7,253,8,7,1,8,1,8,5,8,257,8,8,10,8,12,8,260,9,8,1,8,
	1,8,4,8,264,8,8,11,8,12,8,265,1,8,1,8,5,8,270,8,8,10,8,12,8,273,9,8,3,8,
	275,8,8,1,8,5,8,278,8,8,10,8,12,8,281,9,8,1,8,1,8,1,9,1,9,1,10,1,10,1,10,
	1,10,3,10,291,8,10,1,10,1,10,1,10,4,10,296,8,10,11,10,12,10,297,1,10,1,
	10,1,10,3,10,303,8,10,1,11,1,11,1,11,5,11,308,8,11,10,11,12,11,311,9,11,
	1,11,1,11,4,11,315,8,11,11,11,12,11,316,1,11,1,11,5,11,321,8,11,10,11,12,
	11,324,9,11,3,11,326,8,11,1,11,5,11,329,8,11,10,11,12,11,332,9,11,1,11,
	1,11,1,11,1,11,1,11,3,11,339,8,11,1,12,1,12,1,12,1,12,1,13,1,13,1,13,1,
	13,3,13,349,8,13,1,13,1,13,1,13,1,13,5,13,355,8,13,10,13,12,13,358,9,13,
	1,13,1,13,1,13,3,13,363,8,13,1,13,1,13,5,13,367,8,13,10,13,12,13,370,9,
	13,1,13,1,13,1,13,1,13,1,13,1,13,5,13,378,8,13,10,13,12,13,381,9,13,1,13,
	1,13,1,13,1,13,5,13,387,8,13,10,13,12,13,390,9,13,1,13,1,13,4,13,394,8,
	13,11,13,12,13,395,1,13,1,13,5,13,400,8,13,10,13,12,13,403,9,13,1,13,5,
	13,406,8,13,10,13,12,13,409,9,13,1,13,1,13,1,13,1,13,1,13,5,13,416,8,13,
	10,13,12,13,419,9,13,1,13,1,13,1,13,1,13,5,13,425,8,13,10,13,12,13,428,
	9,13,1,13,1,13,3,13,432,8,13,3,13,434,8,13,1,14,1,14,3,14,438,8,14,1,15,
	1,15,1,15,1,15,1,16,1,16,5,16,446,8,16,10,16,12,16,449,9,16,1,16,1,16,4,
	16,453,8,16,11,16,12,16,454,1,16,1,16,5,16,459,8,16,10,16,12,16,462,9,16,
	3,16,464,8,16,1,16,5,16,467,8,16,10,16,12,16,470,9,16,1,16,1,16,1,17,1,
	17,1,17,1,17,1,17,1,17,3,17,480,8,17,1,18,1,18,1,18,1,18,1,18,5,18,487,
	8,18,10,18,12,18,490,9,18,3,18,492,8,18,1,18,1,18,1,19,1,19,1,19,1,19,5,
	19,500,8,19,10,19,12,19,503,9,19,1,19,3,19,506,8,19,1,19,5,19,509,8,19,
	10,19,12,19,512,9,19,1,19,1,19,1,20,1,20,4,20,518,8,20,11,20,12,20,519,
	1,20,1,20,5,20,524,8,20,10,20,12,20,527,9,20,1,20,4,20,530,8,20,11,20,12,
	20,531,1,20,1,20,4,20,536,8,20,11,20,12,20,537,1,20,1,20,5,20,542,8,20,
	10,20,12,20,545,9,20,3,20,547,8,20,1,20,1,20,4,20,551,8,20,11,20,12,20,
	552,1,20,1,20,5,20,557,8,20,10,20,12,20,560,9,20,3,20,562,8,20,1,21,1,21,
	1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,5,
	21,580,8,21,10,21,12,21,583,9,21,1,21,1,21,4,21,587,8,21,11,21,12,21,588,
	1,21,1,21,5,21,593,8,21,10,21,12,21,596,9,21,3,21,598,8,21,1,21,5,21,601,
	8,21,10,21,12,21,604,9,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,3,21,613,8,
	21,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,4,22,
	628,8,22,11,22,12,22,629,1,22,1,22,1,22,1,22,1,22,1,22,1,22,4,22,639,8,
	22,11,22,12,22,640,1,22,1,22,1,22,1,22,5,22,647,8,22,10,22,12,22,650,9,
	22,1,22,1,22,4,22,654,8,22,11,22,12,22,655,1,22,1,22,5,22,660,8,22,10,22,
	12,22,663,9,22,3,22,665,8,22,1,22,5,22,668,8,22,10,22,12,22,671,9,22,1,
	22,3,22,674,8,22,1,22,5,22,677,8,22,10,22,12,22,680,9,22,1,22,1,22,1,22,
	1,22,1,22,5,22,687,8,22,10,22,12,22,690,9,22,1,22,1,22,1,22,1,22,1,22,1,
	22,1,22,5,22,699,8,22,10,22,12,22,702,9,22,1,22,3,22,705,8,22,3,22,707,
	8,22,1,22,1,22,5,22,711,8,22,10,22,12,22,714,9,22,1,22,1,22,1,22,1,22,1,
	22,1,22,1,22,5,22,723,8,22,10,22,12,22,726,9,22,3,22,728,8,22,1,22,1,22,
	1,22,3,22,733,8,22,1,22,1,22,1,22,1,22,3,22,739,8,22,1,22,1,22,1,22,5,22,
	744,8,22,10,22,12,22,747,9,22,1,22,1,22,4,22,751,8,22,11,22,12,22,752,1,
	22,1,22,5,22,757,8,22,10,22,12,22,760,9,22,3,22,762,8,22,1,22,5,22,765,
	8,22,10,22,12,22,768,9,22,1,22,1,22,1,22,1,22,1,22,3,22,775,8,22,3,22,777,
	8,22,1,22,5,22,780,8,22,10,22,12,22,783,9,22,1,22,1,22,1,22,1,22,5,22,789,
	8,22,10,22,12,22,792,9,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,
	3,22,803,8,22,1,22,1,22,1,22,1,22,1,22,3,22,810,8,22,1,22,1,22,1,22,1,22,
	1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,3,22,826,8,22,1,23,1,
	23,1,23,1,23,1,23,1,23,3,23,834,8,23,3,23,836,8,23,1,24,1,24,3,24,840,8,
	24,1,24,1,24,3,24,844,8,24,1,24,1,24,1,24,1,24,1,24,3,24,851,8,24,3,24,
	853,8,24,1,25,1,25,1,25,1,25,1,26,1,26,1,26,1,26,1,26,1,26,1,26,1,26,1,
	26,5,26,868,8,26,10,26,12,26,871,9,26,3,26,873,8,26,1,26,1,26,1,27,1,27,
	1,27,1,27,5,27,881,8,27,10,27,12,27,884,9,27,1,28,1,28,1,28,1,28,1,28,5,
	28,891,8,28,10,28,12,28,894,9,28,3,28,896,8,28,1,28,3,28,899,8,28,1,29,
	1,29,1,29,1,29,1,29,1,29,1,29,5,29,908,8,29,10,29,12,29,911,9,29,3,29,913,
	8,29,1,29,1,29,1,29,3,29,918,8,29,1,29,1,29,1,29,1,29,1,29,1,29,3,29,926,
	8,29,1,29,1,29,1,29,3,29,931,8,29,1,29,1,29,1,29,1,29,3,29,937,8,29,1,29,
	1,29,1,29,1,29,3,29,943,8,29,3,29,945,8,29,1,30,1,30,1,30,1,30,1,30,1,30,
	1,30,1,30,3,30,955,8,30,1,31,1,31,1,31,1,31,1,31,3,31,962,8,31,1,31,3,31,
	965,8,31,1,32,1,32,3,32,969,8,32,1,33,1,33,1,33,5,33,974,8,33,10,33,12,
	33,977,9,33,1,34,1,34,1,34,5,34,982,8,34,10,34,12,34,985,9,34,1,35,1,35,
	1,35,5,35,990,8,35,10,35,12,35,993,9,35,1,36,1,36,1,36,3,36,998,8,36,1,
	37,1,37,1,37,3,37,1003,8,37,1,38,1,38,1,38,5,38,1008,8,38,10,38,12,38,1011,
	9,38,1,39,1,39,1,39,5,39,1016,8,39,10,39,12,39,1019,9,39,1,40,1,40,5,40,
	1023,8,40,10,40,12,40,1026,9,40,1,41,1,41,1,41,1,41,1,41,1,41,1,41,3,41,
	1035,8,41,1,42,1,42,1,42,1,42,5,42,1041,8,42,10,42,12,42,1044,9,42,1,42,
	3,42,1047,8,42,3,42,1049,8,42,1,42,1,42,1,43,1,43,1,43,3,43,1056,8,43,1,
	44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,5,44,1068,8,44,10,44,12,
	44,1071,9,44,1,44,3,44,1074,8,44,1,44,1,44,1,44,1,44,1,44,1,44,5,44,1082,
	8,44,10,44,12,44,1085,9,44,1,44,3,44,1088,8,44,3,44,1090,8,44,1,44,1,44,
	1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,5,44,1106,8,
	44,10,44,12,44,1109,9,44,1,44,1,44,1,44,1,44,1,44,1,44,5,44,1117,8,44,10,
	44,12,44,1120,9,44,1,44,1,44,4,44,1124,8,44,11,44,12,44,1125,1,44,1,44,
	5,44,1130,8,44,10,44,12,44,1133,9,44,1,44,5,44,1136,8,44,10,44,12,44,1139,
	9,44,1,44,1,44,1,44,3,44,1144,8,44,1,45,1,45,5,45,1148,8,45,10,45,12,45,
	1151,9,45,1,45,1,45,4,45,1155,8,45,11,45,12,45,1156,1,45,1,45,5,45,1161,
	8,45,10,45,12,45,1164,9,45,3,45,1166,8,45,1,45,5,45,1169,8,45,10,45,12,
	45,1172,9,45,1,45,1,45,1,46,1,46,1,46,1,46,1,46,1,46,1,46,3,46,1183,8,46,
	1,47,1,47,1,47,3,47,1188,8,47,1,47,1,47,1,47,1,48,1,48,1,48,1,48,1,48,1,
	48,1,48,1,48,5,48,1201,8,48,10,48,12,48,1204,9,48,1,48,1,48,1,48,1,48,1,
	48,1,48,1,48,1,48,1,48,5,48,1215,8,48,10,48,12,48,1218,9,48,1,48,1,48,4,
	48,1222,8,48,11,48,12,48,1223,1,48,1,48,5,48,1228,8,48,10,48,12,48,1231,
	9,48,3,48,1233,8,48,1,48,5,48,1236,8,48,10,48,12,48,1239,9,48,1,48,3,48,
	1242,8,48,3,48,1244,8,48,1,49,1,49,1,49,3,49,1249,8,49,1,50,1,50,1,50,1,
	50,1,50,1,50,1,50,1,50,1,50,1,50,1,50,1,50,1,50,1,50,1,50,1,50,1,50,1,50,
	1,50,1,50,1,50,1,50,1,50,1,50,1,50,1,50,3,50,1277,8,50,1,51,1,51,1,51,0,
	0,52,0,2,4,6,8,10,12,14,16,18,20,22,24,26,28,30,32,34,36,38,40,42,44,46,
	48,50,52,54,56,58,60,62,64,66,68,70,72,74,76,78,80,82,84,86,88,90,92,94,
	96,98,100,102,0,6,2,0,2,2,77,77,2,0,6,6,77,77,1,0,57,62,1,0,63,64,1,0,65,
	67,11,0,4,4,25,26,28,28,31,31,33,34,37,38,40,40,42,42,46,51,71,71,76,76,
	1473,0,107,1,0,0,0,2,132,1,0,0,0,4,169,1,0,0,0,6,171,1,0,0,0,8,219,1,0,
	0,0,10,221,1,0,0,0,12,233,1,0,0,0,14,248,1,0,0,0,16,254,1,0,0,0,18,284,
	1,0,0,0,20,286,1,0,0,0,22,304,1,0,0,0,24,340,1,0,0,0,26,433,1,0,0,0,28,
	437,1,0,0,0,30,439,1,0,0,0,32,443,1,0,0,0,34,479,1,0,0,0,36,481,1,0,0,0,
	38,495,1,0,0,0,40,561,1,0,0,0,42,612,1,0,0,0,44,825,1,0,0,0,46,827,1,0,
	0,0,48,839,1,0,0,0,50,854,1,0,0,0,52,858,1,0,0,0,54,876,1,0,0,0,56,898,
	1,0,0,0,58,944,1,0,0,0,60,946,1,0,0,0,62,964,1,0,0,0,64,968,1,0,0,0,66,
	970,1,0,0,0,68,978,1,0,0,0,70,986,1,0,0,0,72,997,1,0,0,0,74,999,1,0,0,0,
	76,1004,1,0,0,0,78,1012,1,0,0,0,80,1020,1,0,0,0,82,1034,1,0,0,0,84,1036,
	1,0,0,0,86,1055,1,0,0,0,88,1143,1,0,0,0,90,1145,1,0,0,0,92,1182,1,0,0,0,
	94,1184,1,0,0,0,96,1243,1,0,0,0,98,1245,1,0,0,0,100,1276,1,0,0,0,102,1278,
	1,0,0,0,104,106,3,2,1,0,105,104,1,0,0,0,106,109,1,0,0,0,107,105,1,0,0,0,
	107,108,1,0,0,0,108,110,1,0,0,0,109,107,1,0,0,0,110,111,5,1,0,0,111,121,
	5,72,0,0,112,114,3,2,1,0,113,112,1,0,0,0,114,115,1,0,0,0,115,113,1,0,0,
	0,115,116,1,0,0,0,116,117,1,0,0,0,117,118,3,4,2,0,118,120,1,0,0,0,119,113,
	1,0,0,0,120,123,1,0,0,0,121,119,1,0,0,0,121,122,1,0,0,0,122,127,1,0,0,0,
	123,121,1,0,0,0,124,126,3,2,1,0,125,124,1,0,0,0,126,129,1,0,0,0,127,125,
	1,0,0,0,127,128,1,0,0,0,128,130,1,0,0,0,129,127,1,0,0,0,130,131,5,0,0,1,
	131,1,1,0,0,0,132,133,7,0,0,0,133,3,1,0,0,0,134,135,5,3,0,0,135,149,5,75,
	0,0,136,137,5,4,0,0,137,150,3,102,51,0,138,139,5,5,0,0,139,144,3,102,51,
	0,140,141,5,6,0,0,141,143,3,102,51,0,142,140,1,0,0,0,143,146,1,0,0,0,144,
	142,1,0,0,0,144,145,1,0,0,0,145,147,1,0,0,0,146,144,1,0,0,0,147,148,5,7,
	0,0,148,150,1,0,0,0,149,136,1,0,0,0,149,138,1,0,0,0,150,170,1,0,0,0,151,
	153,5,8,0,0,152,151,1,0,0,0,152,153,1,0,0,0,153,154,1,0,0,0,154,170,3,6,
	3,0,155,157,5,8,0,0,156,155,1,0,0,0,156,157,1,0,0,0,157,158,1,0,0,0,158,
	170,3,10,5,0,159,161,5,8,0,0,160,159,1,0,0,0,160,161,1,0,0,0,161,162,1,
	0,0,0,162,170,3,20,10,0,163,165,5,8,0,0,164,163,1,0,0,0,164,165,1,0,0,0,
	165,166,1,0,0,0,166,170,3,30,15,0,167,170,3,38,19,0,168,170,3,62,31,0,169,
	134,1,0,0,0,169,152,1,0,0,0,169,156,1,0,0,0,169,160,1,0,0,0,169,164,1,0,
	0,0,169,167,1,0,0,0,169,168,1,0,0,0,170,5,1,0,0,0,171,172,5,9,0,0,172,173,
	3,8,4,0,173,174,5,10,0,0,174,175,3,62,31,0,175,7,1,0,0,0,176,220,3,102,
	51,0,177,220,5,11,0,0,178,187,5,5,0,0,179,184,3,8,4,0,180,181,5,6,0,0,181,
	183,3,8,4,0,182,180,1,0,0,0,183,186,1,0,0,0,184,182,1,0,0,0,184,185,1,0,
	0,0,185,188,1,0,0,0,186,184,1,0,0,0,187,179,1,0,0,0,187,188,1,0,0,0,188,
	189,1,0,0,0,189,220,5,7,0,0,190,194,5,12,0,0,191,193,3,18,9,0,192,191,1,
	0,0,0,193,196,1,0,0,0,194,192,1,0,0,0,194,195,1,0,0,0,195,210,1,0,0,0,196,
	194,1,0,0,0,197,207,3,102,51,0,198,200,3,18,9,0,199,198,1,0,0,0,200,201,
	1,0,0,0,201,199,1,0,0,0,201,202,1,0,0,0,202,203,1,0,0,0,203,204,3,102,51,
	0,204,206,1,0,0,0,205,199,1,0,0,0,206,209,1,0,0,0,207,205,1,0,0,0,207,208,
	1,0,0,0,208,211,1,0,0,0,209,207,1,0,0,0,210,197,1,0,0,0,210,211,1,0,0,0,
	211,215,1,0,0,0,212,214,3,18,9,0,213,212,1,0,0,0,214,217,1,0,0,0,215,213,
	1,0,0,0,215,216,1,0,0,0,216,218,1,0,0,0,217,215,1,0,0,0,218,220,5,13,0,
	0,219,176,1,0,0,0,219,177,1,0,0,0,219,178,1,0,0,0,219,190,1,0,0,0,220,9,
	1,0,0,0,221,222,5,14,0,0,222,223,3,102,51,0,223,226,3,12,6,0,224,225,5,
	15,0,0,225,227,3,26,13,0,226,224,1,0,0,0,226,227,1,0,0,0,227,231,1,0,0,
	0,228,229,5,10,0,0,229,232,3,62,31,0,230,232,3,16,8,0,231,228,1,0,0,0,231,
	230,1,0,0,0,232,11,1,0,0,0,233,242,5,5,0,0,234,239,3,14,7,0,235,236,5,6,
	0,0,236,238,3,14,7,0,237,235,1,0,0,0,238,241,1,0,0,0,239,237,1,0,0,0,239,
	240,1,0,0,0,240,243,1,0,0,0,241,239,1,0,0,0,242,234,1,0,0,0,242,243,1,0,
	0,0,243,244,1,0,0,0,244,245,5,7,0,0,245,13,1,0,0,0,246,249,3,102,51,0,247,
	249,5,11,0,0,248,246,1,0,0,0,248,247,1,0,0,0,249,252,1,0,0,0,250,251,5,
	16,0,0,251,253,3,26,13,0,252,250,1,0,0,0,252,253,1,0,0,0,253,15,1,0,0,0,
	254,258,5,12,0,0,255,257,3,2,1,0,256,255,1,0,0,0,257,260,1,0,0,0,258,256,
	1,0,0,0,258,259,1,0,0,0,259,274,1,0,0,0,260,258,1,0,0,0,261,271,3,44,22,
	0,262,264,3,2,1,0,263,262,1,0,0,0,264,265,1,0,0,0,265,263,1,0,0,0,265,266,
	1,0,0,0,266,267,1,0,0,0,267,268,3,44,22,0,268,270,1,0,0,0,269,263,1,0,0,
	0,270,273,1,0,0,0,271,269,1,0,0,0,271,272,1,0,0,0,272,275,1,0,0,0,273,271,
	1,0,0,0,274,261,1,0,0,0,274,275,1,0,0,0,275,279,1,0,0,0,276,278,3,2,1,0,
	277,276,1,0,0,0,278,281,1,0,0,0,279,277,1,0,0,0,279,280,1,0,0,0,280,282,
	1,0,0,0,281,279,1,0,0,0,282,283,5,13,0,0,283,17,1,0,0,0,284,285,7,1,0,0,
	285,19,1,0,0,0,286,287,5,17,0,0,287,288,3,102,51,0,288,302,5,10,0,0,289,
	291,5,18,0,0,290,289,1,0,0,0,290,291,1,0,0,0,291,292,1,0,0,0,292,295,3,
	22,11,0,293,294,5,18,0,0,294,296,3,22,11,0,295,293,1,0,0,0,296,297,1,0,
	0,0,297,295,1,0,0,0,297,298,1,0,0,0,298,303,1,0,0,0,299,300,5,18,0,0,300,
	303,3,22,11,0,301,303,3,26,13,0,302,290,1,0,0,0,302,299,1,0,0,0,302,301,
	1,0,0,0,303,21,1,0,0,0,304,338,3,102,51,0,305,309,5,12,0,0,306,308,3,18,
	9,0,307,306,1,0,0,0,308,311,1,0,0,0,309,307,1,0,0,0,309,310,1,0,0,0,310,
	325,1,0,0,0,311,309,1,0,0,0,312,322,3,24,12,0,313,315,3,18,9,0,314,313,
	1,0,0,0,315,316,1,0,0,0,316,314,1,0,0,0,316,317,1,0,0,0,317,318,1,0,0,0,
	318,319,3,24,12,0,319,321,1,0,0,0,320,314,1,0,0,0,321,324,1,0,0,0,322,320,
	1,0,0,0,322,323,1,0,0,0,323,326,1,0,0,0,324,322,1,0,0,0,325,312,1,0,0,0,
	325,326,1,0,0,0,326,330,1,0,0,0,327,329,3,18,9,0,328,327,1,0,0,0,329,332,
	1,0,0,0,330,328,1,0,0,0,330,331,1,0,0,0,331,333,1,0,0,0,332,330,1,0,0,0,
	333,339,5,13,0,0,334,335,5,5,0,0,335,336,3,26,13,0,336,337,5,7,0,0,337,
	339,1,0,0,0,338,305,1,0,0,0,338,334,1,0,0,0,338,339,1,0,0,0,339,23,1,0,
	0,0,340,341,3,102,51,0,341,342,5,16,0,0,342,343,3,26,13,0,343,25,1,0,0,
	0,344,345,5,5,0,0,345,348,5,7,0,0,346,347,5,15,0,0,347,349,3,26,13,0,348,
	346,1,0,0,0,348,349,1,0,0,0,349,434,1,0,0,0,350,351,5,5,0,0,351,356,3,26,
	13,0,352,353,5,6,0,0,353,355,3,26,13,0,354,352,1,0,0,0,355,358,1,0,0,0,
	356,354,1,0,0,0,356,357,1,0,0,0,357,359,1,0,0,0,358,356,1,0,0,0,359,362,
	5,7,0,0,360,361,5,15,0,0,361,363,3,26,13,0,362,360,1,0,0,0,362,363,1,0,
	0,0,363,434,1,0,0,0,364,368,5,12,0,0,365,367,5,77,0,0,366,365,1,0,0,0,367,
	370,1,0,0,0,368,366,1,0,0,0,368,369,1,0,0,0,369,371,1,0,0,0,370,368,1,0,
	0,0,371,372,3,102,51,0,372,373,5,16,0,0,373,374,3,26,13,0,374,375,5,18,
	0,0,375,379,3,62,31,0,376,378,5,77,0,0,377,376,1,0,0,0,378,381,1,0,0,0,
	379,377,1,0,0,0,379,380,1,0,0,0,380,382,1,0,0,0,381,379,1,0,0,0,382,383,
	5,13,0,0,383,434,1,0,0,0,384,388,5,12,0,0,385,387,3,18,9,0,386,385,1,0,
	0,0,387,390,1,0,0,0,388,386,1,0,0,0,388,389,1,0,0,0,389,391,1,0,0,0,390,
	388,1,0,0,0,391,401,3,24,12,0,392,394,3,18,9,0,393,392,1,0,0,0,394,395,
	1,0,0,0,395,393,1,0,0,0,395,396,1,0,0,0,396,397,1,0,0,0,397,398,3,24,12,
	0,398,400,1,0,0,0,399,393,1,0,0,0,400,403,1,0,0,0,401,399,1,0,0,0,401,402,
	1,0,0,0,402,407,1,0,0,0,403,401,1,0,0,0,404,406,3,18,9,0,405,404,1,0,0,
	0,406,409,1,0,0,0,407,405,1,0,0,0,407,408,1,0,0,0,408,410,1,0,0,0,409,407,
	1,0,0,0,410,411,5,13,0,0,411,434,1,0,0,0,412,417,3,102,51,0,413,414,5,19,
	0,0,414,416,3,100,50,0,415,413,1,0,0,0,416,419,1,0,0,0,417,415,1,0,0,0,
	417,418,1,0,0,0,418,431,1,0,0,0,419,417,1,0,0,0,420,421,5,5,0,0,421,426,
	3,28,14,0,422,423,5,6,0,0,423,425,3,28,14,0,424,422,1,0,0,0,425,428,1,0,
	0,0,426,424,1,0,0,0,426,427,1,0,0,0,427,429,1,0,0,0,428,426,1,0,0,0,429,
	430,5,7,0,0,430,432,1,0,0,0,431,420,1,0,0,0,431,432,1,0,0,0,432,434,1,0,
	0,0,433,344,1,0,0,0,433,350,1,0,0,0,433,364,1,0,0,0,433,384,1,0,0,0,433,
	412,1,0,0,0,434,27,1,0,0,0,435,438,5,73,0,0,436,438,3,26,13,0,437,435,1,
	0,0,0,437,436,1,0,0,0,438,29,1,0,0,0,439,440,5,20,0,0,440,441,3,102,51,
	0,441,442,3,32,16,0,442,31,1,0,0,0,443,447,5,12,0,0,444,446,3,18,9,0,445,
	444,1,0,0,0,446,449,1,0,0,0,447,445,1,0,0,0,447,448,1,0,0,0,448,463,1,0,
	0,0,449,447,1,0,0,0,450,460,3,34,17,0,451,453,3,18,9,0,452,451,1,0,0,0,
	453,454,1,0,0,0,454,452,1,0,0,0,454,455,1,0,0,0,455,456,1,0,0,0,456,457,
	3,34,17,0,457,459,1,0,0,0,458,452,1,0,0,0,459,462,1,0,0,0,460,458,1,0,0,
	0,460,461,1,0,0,0,461,464,1,0,0,0,462,460,1,0,0,0,463,450,1,0,0,0,463,464,
	1,0,0,0,464,468,1,0,0,0,465,467,3,18,9,0,466,465,1,0,0,0,467,470,1,0,0,
	0,468,466,1,0,0,0,468,469,1,0,0,0,469,471,1,0,0,0,470,468,1,0,0,0,471,472,
	5,13,0,0,472,33,1,0,0,0,473,474,5,21,0,0,474,480,3,62,31,0,475,476,3,102,
	51,0,476,477,5,16,0,0,477,478,3,26,13,0,478,480,1,0,0,0,479,473,1,0,0,0,
	479,475,1,0,0,0,480,35,1,0,0,0,481,482,3,102,51,0,482,491,5,5,0,0,483,488,
	3,26,13,0,484,485,5,6,0,0,485,487,3,26,13,0,486,484,1,0,0,0,487,490,1,0,
	0,0,488,486,1,0,0,0,488,489,1,0,0,0,489,492,1,0,0,0,490,488,1,0,0,0,491,
	483,1,0,0,0,491,492,1,0,0,0,492,493,1,0,0,0,493,494,5,7,0,0,494,37,1,0,
	0,0,495,496,5,22,0,0,496,497,3,102,51,0,497,501,5,12,0,0,498,500,3,2,1,
	0,499,498,1,0,0,0,500,503,1,0,0,0,501,499,1,0,0,0,501,502,1,0,0,0,502,505,
	1,0,0,0,503,501,1,0,0,0,504,506,3,40,20,0,505,504,1,0,0,0,505,506,1,0,0,
	0,506,510,1,0,0,0,507,509,3,2,1,0,508,507,1,0,0,0,509,512,1,0,0,0,510,508,
	1,0,0,0,510,511,1,0,0,0,511,513,1,0,0,0,512,510,1,0,0,0,513,514,5,13,0,
	0,514,39,1,0,0,0,515,525,3,42,21,0,516,518,3,2,1,0,517,516,1,0,0,0,518,
	519,1,0,0,0,519,517,1,0,0,0,519,520,1,0,0,0,520,521,1,0,0,0,521,522,3,42,
	21,0,522,524,1,0,0,0,523,517,1,0,0,0,524,527,1,0,0,0,525,523,1,0,0,0,525,
	526,1,0,0,0,526,546,1,0,0,0,527,525,1,0,0,0,528,530,3,2,1,0,529,528,1,0,
	0,0,530,531,1,0,0,0,531,529,1,0,0,0,531,532,1,0,0,0,532,533,1,0,0,0,533,
	543,3,44,22,0,534,536,3,2,1,0,535,534,1,0,0,0,536,537,1,0,0,0,537,535,1,
	0,0,0,537,538,1,0,0,0,538,539,1,0,0,0,539,540,3,44,22,0,540,542,1,0,0,0,
	541,535,1,0,0,0,542,545,1,0,0,0,543,541,1,0,0,0,543,544,1,0,0,0,544,547,
	1,0,0,0,545,543,1,0,0,0,546,529,1,0,0,0,546,547,1,0,0,0,547,562,1,0,0,0,
	548,558,3,44,22,0,549,551,3,2,1,0,550,549,1,0,0,0,551,552,1,0,0,0,552,550,
	1,0,0,0,552,553,1,0,0,0,553,554,1,0,0,0,554,555,3,44,22,0,555,557,1,0,0,
	0,556,550,1,0,0,0,557,560,1,0,0,0,558,556,1,0,0,0,558,559,1,0,0,0,559,562,
	1,0,0,0,560,558,1,0,0,0,561,515,1,0,0,0,561,548,1,0,0,0,562,41,1,0,0,0,
	563,564,5,23,0,0,564,565,3,102,51,0,565,566,3,32,16,0,566,613,1,0,0,0,567,
	568,5,24,0,0,568,569,3,102,51,0,569,570,3,32,16,0,570,613,1,0,0,0,571,572,
	5,25,0,0,572,573,3,102,51,0,573,574,3,32,16,0,574,613,1,0,0,0,575,576,5,
	26,0,0,576,577,3,102,51,0,577,581,5,12,0,0,578,580,3,18,9,0,579,578,1,0,
	0,0,580,583,1,0,0,0,581,579,1,0,0,0,581,582,1,0,0,0,582,597,1,0,0,0,583,
	581,1,0,0,0,584,594,3,36,18,0,585,587,3,18,9,0,586,585,1,0,0,0,587,588,
	1,0,0,0,588,586,1,0,0,0,588,589,1,0,0,0,589,590,1,0,0,0,590,591,3,36,18,
	0,591,593,1,0,0,0,592,586,1,0,0,0,593,596,1,0,0,0,594,592,1,0,0,0,594,595,
	1,0,0,0,595,598,1,0,0,0,596,594,1,0,0,0,597,584,1,0,0,0,597,598,1,0,0,0,
	598,602,1,0,0,0,599,601,3,18,9,0,600,599,1,0,0,0,601,604,1,0,0,0,602,600,
	1,0,0,0,602,603,1,0,0,0,603,605,1,0,0,0,604,602,1,0,0,0,605,606,5,13,0,
	0,606,613,1,0,0,0,607,608,5,71,0,0,608,609,5,5,0,0,609,610,3,62,31,0,610,
	611,5,7,0,0,611,613,1,0,0,0,612,563,1,0,0,0,612,567,1,0,0,0,612,571,1,0,
	0,0,612,575,1,0,0,0,612,607,1,0,0,0,613,43,1,0,0,0,614,826,3,6,3,0,615,
	826,3,10,5,0,616,826,3,46,23,0,617,618,5,27,0,0,618,619,3,62,31,0,619,620,
	5,28,0,0,620,621,3,62,31,0,621,826,1,0,0,0,622,623,5,29,0,0,623,826,3,62,
	31,0,624,625,5,30,0,0,625,627,3,52,26,0,626,628,3,54,27,0,627,626,1,0,0,
	0,628,629,1,0,0,0,629,627,1,0,0,0,629,630,1,0,0,0,630,631,1,0,0,0,631,632,
	5,31,0,0,632,633,3,62,31,0,633,634,3,16,8,0,634,826,1,0,0,0,635,636,5,32,
	0,0,636,638,3,52,26,0,637,639,3,54,27,0,638,637,1,0,0,0,639,640,1,0,0,0,
	640,638,1,0,0,0,640,641,1,0,0,0,641,642,1,0,0,0,642,643,5,31,0,0,643,644,
	3,62,31,0,644,648,5,12,0,0,645,647,3,2,1,0,646,645,1,0,0,0,647,650,1,0,
	0,0,648,646,1,0,0,0,648,649,1,0,0,0,649,664,1,0,0,0,650,648,1,0,0,0,651,
	661,3,58,29,0,652,654,3,2,1,0,653,652,1,0,0,0,654,655,1,0,0,0,655,653,1,
	0,0,0,655,656,1,0,0,0,656,657,1,0,0,0,657,658,3,58,29,0,658,660,1,0,0,0,
	659,653,1,0,0,0,660,663,1,0,0,0,661,659,1,0,0,0,661,662,1,0,0,0,662,665,
	1,0,0,0,663,661,1,0,0,0,664,651,1,0,0,0,664,665,1,0,0,0,665,669,1,0,0,0,
	666,668,3,2,1,0,667,666,1,0,0,0,668,671,1,0,0,0,669,667,1,0,0,0,669,670,
	1,0,0,0,670,673,1,0,0,0,671,669,1,0,0,0,672,674,3,60,30,0,673,672,1,0,0,
	0,673,674,1,0,0,0,674,678,1,0,0,0,675,677,3,2,1,0,676,675,1,0,0,0,677,680,
	1,0,0,0,678,676,1,0,0,0,678,679,1,0,0,0,679,681,1,0,0,0,680,678,1,0,0,0,
	681,682,5,13,0,0,682,826,1,0,0,0,683,684,5,33,0,0,684,688,3,102,51,0,685,
	687,3,82,41,0,686,685,1,0,0,0,687,690,1,0,0,0,688,686,1,0,0,0,688,689,1,
	0,0,0,689,691,1,0,0,0,690,688,1,0,0,0,691,692,3,16,8,0,692,826,1,0,0,0,
	693,694,5,34,0,0,694,706,5,35,0,0,695,700,3,86,43,0,696,697,5,6,0,0,697,
	699,3,86,43,0,698,696,1,0,0,0,699,702,1,0,0,0,700,698,1,0,0,0,700,701,1,
	0,0,0,701,704,1,0,0,0,702,700,1,0,0,0,703,705,5,6,0,0,704,703,1,0,0,0,704,
	705,1,0,0,0,705,707,1,0,0,0,706,695,1,0,0,0,706,707,1,0,0,0,707,708,1,0,
	0,0,708,712,5,36,0,0,709,711,3,82,41,0,710,709,1,0,0,0,711,714,1,0,0,0,
	712,710,1,0,0,0,712,713,1,0,0,0,713,715,1,0,0,0,714,712,1,0,0,0,715,826,
	3,16,8,0,716,717,5,37,0,0,717,718,3,50,25,0,718,727,5,5,0,0,719,724,3,102,
	51,0,720,721,5,6,0,0,721,723,3,102,51,0,722,720,1,0,0,0,723,726,1,0,0,0,
	724,722,1,0,0,0,724,725,1,0,0,0,725,728,1,0,0,0,726,724,1,0,0,0,727,719,
	1,0,0,0,727,728,1,0,0,0,728,729,1,0,0,0,729,732,5,7,0,0,730,731,5,38,0,
	0,731,733,3,62,31,0,732,730,1,0,0,0,732,733,1,0,0,0,733,734,1,0,0,0,734,
	735,3,48,24,0,735,736,5,4,0,0,736,738,3,102,51,0,737,739,3,16,8,0,738,737,
	1,0,0,0,738,739,1,0,0,0,739,826,1,0,0,0,740,741,5,39,0,0,741,745,5,12,0,
	0,742,744,3,2,1,0,743,742,1,0,0,0,744,747,1,0,0,0,745,743,1,0,0,0,745,746,
	1,0,0,0,746,761,1,0,0,0,747,745,1,0,0,0,748,758,3,58,29,0,749,751,3,2,1,
	0,750,749,1,0,0,0,751,752,1,0,0,0,752,750,1,0,0,0,752,753,1,0,0,0,753,754,
	1,0,0,0,754,755,3,58,29,0,755,757,1,0,0,0,756,750,1,0,0,0,757,760,1,0,0,
	0,758,756,1,0,0,0,758,759,1,0,0,0,759,762,1,0,0,0,760,758,1,0,0,0,761,748,
	1,0,0,0,761,762,1,0,0,0,762,766,1,0,0,0,763,765,3,2,1,0,764,763,1,0,0,0,
	765,768,1,0,0,0,766,764,1,0,0,0,766,767,1,0,0,0,767,776,1,0,0,0,768,766,
	1,0,0,0,769,770,5,40,0,0,770,771,3,62,31,0,771,774,5,41,0,0,772,775,3,16,
	8,0,773,775,3,62,31,0,774,772,1,0,0,0,774,773,1,0,0,0,775,777,1,0,0,0,776,
	769,1,0,0,0,776,777,1,0,0,0,777,781,1,0,0,0,778,780,3,2,1,0,779,778,1,0,
	0,0,780,783,1,0,0,0,781,779,1,0,0,0,781,782,1,0,0,0,782,784,1,0,0,0,783,
	781,1,0,0,0,784,826,5,13,0,0,785,786,5,42,0,0,786,790,3,102,51,0,787,789,
	3,82,41,0,788,787,1,0,0,0,789,792,1,0,0,0,790,788,1,0,0,0,790,791,1,0,0,
	0,791,793,1,0,0,0,792,790,1,0,0,0,793,794,5,35,0,0,794,795,3,62,31,0,795,
	796,5,36,0,0,796,826,1,0,0,0,797,798,3,62,31,0,798,799,5,43,0,0,799,800,
	3,56,28,0,800,802,3,48,24,0,801,803,3,16,8,0,802,801,1,0,0,0,802,803,1,
	0,0,0,803,826,1,0,0,0,804,805,3,62,31,0,805,806,5,44,0,0,806,807,3,62,31,
	0,807,809,3,48,24,0,808,810,3,16,8,0,809,808,1,0,0,0,809,810,1,0,0,0,810,
	826,1,0,0,0,811,812,3,80,40,0,812,813,5,35,0,0,813,814,3,62,31,0,814,815,
	5,36,0,0,815,816,5,10,0,0,816,817,3,62,31,0,817,826,1,0,0,0,818,819,3,80,
	40,0,819,820,5,19,0,0,820,821,3,100,50,0,821,822,5,10,0,0,822,823,3,62,
	31,0,823,826,1,0,0,0,824,826,3,62,31,0,825,614,1,0,0,0,825,615,1,0,0,0,
	825,616,1,0,0,0,825,617,1,0,0,0,825,622,1,0,0,0,825,624,1,0,0,0,825,635,
	1,0,0,0,825,683,1,0,0,0,825,693,1,0,0,0,825,716,1,0,0,0,825,740,1,0,0,0,
	825,785,1,0,0,0,825,797,1,0,0,0,825,804,1,0,0,0,825,811,1,0,0,0,825,818,
	1,0,0,0,825,824,1,0,0,0,826,45,1,0,0,0,827,828,5,45,0,0,828,829,3,62,31,
	0,829,835,3,16,8,0,830,833,5,41,0,0,831,834,3,46,23,0,832,834,3,16,8,0,
	833,831,1,0,0,0,833,832,1,0,0,0,834,836,1,0,0,0,835,830,1,0,0,0,835,836,
	1,0,0,0,836,47,1,0,0,0,837,838,5,46,0,0,838,840,3,16,8,0,839,837,1,0,0,
	0,839,840,1,0,0,0,840,843,1,0,0,0,841,842,5,47,0,0,842,844,3,62,31,0,843,
	841,1,0,0,0,843,844,1,0,0,0,844,852,1,0,0,0,845,846,5,40,0,0,846,847,3,
	62,31,0,847,850,5,41,0,0,848,851,3,16,8,0,849,851,3,62,31,0,850,848,1,0,
	0,0,850,849,1,0,0,0,851,853,1,0,0,0,852,845,1,0,0,0,852,853,1,0,0,0,853,
	49,1,0,0,0,854,855,3,102,51,0,855,856,5,19,0,0,856,857,3,100,50,0,857,51,
	1,0,0,0,858,872,5,5,0,0,859,860,3,102,51,0,860,861,5,10,0,0,861,869,3,62,
	31,0,862,863,5,6,0,0,863,864,3,102,51,0,864,865,5,10,0,0,865,866,3,62,31,
	0,866,868,1,0,0,0,867,862,1,0,0,0,868,871,1,0,0,0,869,867,1,0,0,0,869,870,
	1,0,0,0,870,873,1,0,0,0,871,869,1,0,0,0,872,859,1,0,0,0,872,873,1,0,0,0,
	873,874,1,0,0,0,874,875,5,7,0,0,875,53,1,0,0,0,876,877,5,48,0,0,877,882,
	3,62,31,0,878,879,5,6,0,0,879,881,3,62,31,0,880,878,1,0,0,0,881,884,1,0,
	0,0,882,880,1,0,0,0,882,883,1,0,0,0,883,55,1,0,0,0,884,882,1,0,0,0,885,
	899,3,102,51,0,886,895,5,5,0,0,887,892,3,102,51,0,888,889,5,6,0,0,889,891,
	3,102,51,0,890,888,1,0,0,0,891,894,1,0,0,0,892,890,1,0,0,0,892,893,1,0,
	0,0,893,896,1,0,0,0,894,892,1,0,0,0,895,887,1,0,0,0,895,896,1,0,0,0,896,
	897,1,0,0,0,897,899,5,7,0,0,898,885,1,0,0,0,898,886,1,0,0,0,899,57,1,0,
	0,0,900,901,5,49,0,0,901,902,5,24,0,0,902,903,3,50,25,0,903,912,5,5,0,0,
	904,909,3,102,51,0,905,906,5,6,0,0,906,908,3,102,51,0,907,905,1,0,0,0,908,
	911,1,0,0,0,909,907,1,0,0,0,909,910,1,0,0,0,910,913,1,0,0,0,911,909,1,0,
	0,0,912,904,1,0,0,0,912,913,1,0,0,0,913,914,1,0,0,0,914,917,5,7,0,0,915,
	916,5,38,0,0,916,918,3,62,31,0,917,915,1,0,0,0,917,918,1,0,0,0,918,919,
	1,0,0,0,919,920,3,48,24,0,920,921,5,4,0,0,921,922,3,102,51,0,922,925,3,
	16,8,0,923,924,5,50,0,0,924,926,3,16,8,0,925,923,1,0,0,0,925,926,1,0,0,
	0,926,945,1,0,0,0,927,928,5,49,0,0,928,930,3,62,31,0,929,931,3,16,8,0,930,
	929,1,0,0,0,930,931,1,0,0,0,931,932,1,0,0,0,932,933,5,43,0,0,933,936,3,
	56,28,0,934,935,5,51,0,0,935,937,3,62,31,0,936,934,1,0,0,0,936,937,1,0,
	0,0,937,938,1,0,0,0,938,939,3,48,24,0,939,942,3,16,8,0,940,941,5,50,0,0,
	941,943,3,16,8,0,942,940,1,0,0,0,942,943,1,0,0,0,943,945,1,0,0,0,944,900,
	1,0,0,0,944,927,1,0,0,0,945,59,1,0,0,0,946,947,5,40,0,0,947,948,3,62,31,
	0,948,949,5,41,0,0,949,950,3,62,31,0,950,951,5,43,0,0,951,952,5,5,0,0,952,
	954,5,7,0,0,953,955,3,16,8,0,954,953,1,0,0,0,954,955,1,0,0,0,955,61,1,0,
	0,0,956,957,5,14,0,0,957,961,3,12,6,0,958,962,3,16,8,0,959,960,5,52,0,0,
	960,962,3,64,32,0,961,958,1,0,0,0,961,959,1,0,0,0,962,965,1,0,0,0,963,965,
	3,66,33,0,964,956,1,0,0,0,964,963,1,0,0,0,965,63,1,0,0,0,966,969,3,16,8,
	0,967,969,3,62,31,0,968,966,1,0,0,0,968,967,1,0,0,0,969,65,1,0,0,0,970,
	975,3,68,34,0,971,972,5,53,0,0,972,974,3,68,34,0,973,971,1,0,0,0,974,977,
	1,0,0,0,975,973,1,0,0,0,975,976,1,0,0,0,976,67,1,0,0,0,977,975,1,0,0,0,
	978,983,3,70,35,0,979,980,5,54,0,0,980,982,3,70,35,0,981,979,1,0,0,0,982,
	985,1,0,0,0,983,981,1,0,0,0,983,984,1,0,0,0,984,69,1,0,0,0,985,983,1,0,
	0,0,986,991,3,72,36,0,987,988,5,55,0,0,988,990,3,72,36,0,989,987,1,0,0,
	0,990,993,1,0,0,0,991,989,1,0,0,0,991,992,1,0,0,0,992,71,1,0,0,0,993,991,
	1,0,0,0,994,995,5,56,0,0,995,998,3,72,36,0,996,998,3,74,37,0,997,994,1,
	0,0,0,997,996,1,0,0,0,998,73,1,0,0,0,999,1002,3,76,38,0,1000,1001,7,2,0,
	0,1001,1003,3,76,38,0,1002,1000,1,0,0,0,1002,1003,1,0,0,0,1003,75,1,0,0,
	0,1004,1009,3,78,39,0,1005,1006,7,3,0,0,1006,1008,3,78,39,0,1007,1005,1,
	0,0,0,1008,1011,1,0,0,0,1009,1007,1,0,0,0,1009,1010,1,0,0,0,1010,77,1,0,
	0,0,1011,1009,1,0,0,0,1012,1017,3,80,40,0,1013,1014,7,4,0,0,1014,1016,3,
	80,40,0,1015,1013,1,0,0,0,1016,1019,1,0,0,0,1017,1015,1,0,0,0,1017,1018,
	1,0,0,0,1018,79,1,0,0,0,1019,1017,1,0,0,0,1020,1024,3,88,44,0,1021,1023,
	3,82,41,0,1022,1021,1,0,0,0,1023,1026,1,0,0,0,1024,1022,1,0,0,0,1024,1025,
	1,0,0,0,1025,81,1,0,0,0,1026,1024,1,0,0,0,1027,1028,5,19,0,0,1028,1035,
	3,100,50,0,1029,1035,3,84,42,0,1030,1031,5,35,0,0,1031,1032,3,62,31,0,1032,
	1033,5,36,0,0,1033,1035,1,0,0,0,1034,1027,1,0,0,0,1034,1029,1,0,0,0,1034,
	1030,1,0,0,0,1035,83,1,0,0,0,1036,1048,5,5,0,0,1037,1042,3,86,43,0,1038,
	1039,5,6,0,0,1039,1041,3,86,43,0,1040,1038,1,0,0,0,1041,1044,1,0,0,0,1042,
	1040,1,0,0,0,1042,1043,1,0,0,0,1043,1046,1,0,0,0,1044,1042,1,0,0,0,1045,
	1047,5,6,0,0,1046,1045,1,0,0,0,1046,1047,1,0,0,0,1047,1049,1,0,0,0,1048,
	1037,1,0,0,0,1048,1049,1,0,0,0,1049,1050,1,0,0,0,1050,1051,5,7,0,0,1051,
	85,1,0,0,0,1052,1053,5,21,0,0,1053,1056,3,62,31,0,1054,1056,3,62,31,0,1055,
	1052,1,0,0,0,1055,1054,1,0,0,0,1056,87,1,0,0,0,1057,1144,5,73,0,0,1058,
	1144,5,75,0,0,1059,1144,5,68,0,0,1060,1144,5,69,0,0,1061,1062,5,5,0,0,1062,
	1144,5,7,0,0,1063,1064,5,5,0,0,1064,1069,3,62,31,0,1065,1066,5,6,0,0,1066,
	1068,3,62,31,0,1067,1065,1,0,0,0,1068,1071,1,0,0,0,1069,1067,1,0,0,0,1069,
	1070,1,0,0,0,1070,1073,1,0,0,0,1071,1069,1,0,0,0,1072,1074,5,6,0,0,1073,
	1072,1,0,0,0,1073,1074,1,0,0,0,1074,1075,1,0,0,0,1075,1076,5,7,0,0,1076,
	1144,1,0,0,0,1077,1089,5,35,0,0,1078,1083,3,86,43,0,1079,1080,5,6,0,0,1080,
	1082,3,86,43,0,1081,1079,1,0,0,0,1082,1085,1,0,0,0,1083,1081,1,0,0,0,1083,
	1084,1,0,0,0,1084,1087,1,0,0,0,1085,1083,1,0,0,0,1086,1088,5,6,0,0,1087,
	1086,1,0,0,0,1087,1088,1,0,0,0,1088,1090,1,0,0,0,1089,1078,1,0,0,0,1089,
	1090,1,0,0,0,1090,1091,1,0,0,0,1091,1144,5,36,0,0,1092,1144,3,90,45,0,1093,
	1094,3,102,51,0,1094,1095,3,90,45,0,1095,1144,1,0,0,0,1096,1097,5,45,0,
	0,1097,1098,3,62,31,0,1098,1099,3,16,8,0,1099,1107,5,41,0,0,1100,1101,5,
	45,0,0,1101,1102,3,62,31,0,1102,1103,3,16,8,0,1103,1104,5,41,0,0,1104,1106,
	1,0,0,0,1105,1100,1,0,0,0,1106,1109,1,0,0,0,1107,1105,1,0,0,0,1107,1108,
	1,0,0,0,1108,1110,1,0,0,0,1109,1107,1,0,0,0,1110,1111,3,16,8,0,1111,1144,
	1,0,0,0,1112,1113,5,70,0,0,1113,1114,3,62,31,0,1114,1118,5,12,0,0,1115,
	1117,3,18,9,0,1116,1115,1,0,0,0,1117,1120,1,0,0,0,1118,1116,1,0,0,0,1118,
	1119,1,0,0,0,1119,1121,1,0,0,0,1120,1118,1,0,0,0,1121,1131,3,94,47,0,1122,
	1124,3,18,9,0,1123,1122,1,0,0,0,1124,1125,1,0,0,0,1125,1123,1,0,0,0,1125,
	1126,1,0,0,0,1126,1127,1,0,0,0,1127,1128,3,94,47,0,1128,1130,1,0,0,0,1129,
	1123,1,0,0,0,1130,1133,1,0,0,0,1131,1129,1,0,0,0,1131,1132,1,0,0,0,1132,
	1137,1,0,0,0,1133,1131,1,0,0,0,1134,1136,3,18,9,0,1135,1134,1,0,0,0,1136,
	1139,1,0,0,0,1137,1135,1,0,0,0,1137,1138,1,0,0,0,1138,1140,1,0,0,0,1139,
	1137,1,0,0,0,1140,1141,5,13,0,0,1141,1144,1,0,0,0,1142,1144,3,102,51,0,
	1143,1057,1,0,0,0,1143,1058,1,0,0,0,1143,1059,1,0,0,0,1143,1060,1,0,0,0,
	1143,1061,1,0,0,0,1143,1063,1,0,0,0,1143,1077,1,0,0,0,1143,1092,1,0,0,0,
	1143,1093,1,0,0,0,1143,1096,1,0,0,0,1143,1112,1,0,0,0,1143,1142,1,0,0,0,
	1144,89,1,0,0,0,1145,1149,5,12,0,0,1146,1148,3,18,9,0,1147,1146,1,0,0,0,
	1148,1151,1,0,0,0,1149,1147,1,0,0,0,1149,1150,1,0,0,0,1150,1165,1,0,0,0,
	1151,1149,1,0,0,0,1152,1162,3,92,46,0,1153,1155,3,18,9,0,1154,1153,1,0,
	0,0,1155,1156,1,0,0,0,1156,1154,1,0,0,0,1156,1157,1,0,0,0,1157,1158,1,0,
	0,0,1158,1159,3,92,46,0,1159,1161,1,0,0,0,1160,1154,1,0,0,0,1161,1164,1,
	0,0,0,1162,1160,1,0,0,0,1162,1163,1,0,0,0,1163,1166,1,0,0,0,1164,1162,1,
	0,0,0,1165,1152,1,0,0,0,1165,1166,1,0,0,0,1166,1170,1,0,0,0,1167,1169,3,
	18,9,0,1168,1167,1,0,0,0,1169,1172,1,0,0,0,1170,1168,1,0,0,0,1170,1171,
	1,0,0,0,1171,1173,1,0,0,0,1172,1170,1,0,0,0,1173,1174,5,13,0,0,1174,91,
	1,0,0,0,1175,1176,5,21,0,0,1176,1183,3,62,31,0,1177,1178,3,102,51,0,1178,
	1179,5,16,0,0,1179,1180,3,62,31,0,1180,1183,1,0,0,0,1181,1183,3,102,51,
	0,1182,1175,1,0,0,0,1182,1177,1,0,0,0,1182,1181,1,0,0,0,1183,93,1,0,0,0,
	1184,1187,3,96,48,0,1185,1186,5,45,0,0,1186,1188,3,62,31,0,1187,1185,1,
	0,0,0,1187,1188,1,0,0,0,1188,1189,1,0,0,0,1189,1190,5,52,0,0,1190,1191,
	3,64,32,0,1191,95,1,0,0,0,1192,1244,5,11,0,0,1193,1244,5,73,0,0,1194,1244,
	5,68,0,0,1195,1244,5,69,0,0,1196,1197,5,5,0,0,1197,1202,3,96,48,0,1198,
	1199,5,6,0,0,1199,1201,3,96,48,0,1200,1198,1,0,0,0,1201,1204,1,0,0,0,1202,
	1200,1,0,0,0,1202,1203,1,0,0,0,1203,1205,1,0,0,0,1204,1202,1,0,0,0,1205,
	1206,5,7,0,0,1206,1244,1,0,0,0,1207,1241,3,102,51,0,1208,1209,5,5,0,0,1209,
	1210,3,96,48,0,1210,1211,5,7,0,0,1211,1242,1,0,0,0,1212,1216,5,12,0,0,1213,
	1215,3,18,9,0,1214,1213,1,0,0,0,1215,1218,1,0,0,0,1216,1214,1,0,0,0,1216,
	1217,1,0,0,0,1217,1232,1,0,0,0,1218,1216,1,0,0,0,1219,1229,3,98,49,0,1220,
	1222,3,18,9,0,1221,1220,1,0,0,0,1222,1223,1,0,0,0,1223,1221,1,0,0,0,1223,
	1224,1,0,0,0,1224,1225,1,0,0,0,1225,1226,3,98,49,0,1226,1228,1,0,0,0,1227,
	1221,1,0,0,0,1228,1231,1,0,0,0,1229,1227,1,0,0,0,1229,1230,1,0,0,0,1230,
	1233,1,0,0,0,1231,1229,1,0,0,0,1232,1219,1,0,0,0,1232,1233,1,0,0,0,1233,
	1237,1,0,0,0,1234,1236,3,18,9,0,1235,1234,1,0,0,0,1236,1239,1,0,0,0,1237,
	1235,1,0,0,0,1237,1238,1,0,0,0,1238,1240,1,0,0,0,1239,1237,1,0,0,0,1240,
	1242,5,13,0,0,1241,1208,1,0,0,0,1241,1212,1,0,0,0,1241,1242,1,0,0,0,1242,
	1244,1,0,0,0,1243,1192,1,0,0,0,1243,1193,1,0,0,0,1243,1194,1,0,0,0,1243,
	1195,1,0,0,0,1243,1196,1,0,0,0,1243,1207,1,0,0,0,1244,97,1,0,0,0,1245,1248,
	3,102,51,0,1246,1247,5,16,0,0,1247,1249,3,96,48,0,1248,1246,1,0,0,0,1248,
	1249,1,0,0,0,1249,99,1,0,0,0,1250,1277,3,102,51,0,1251,1277,5,1,0,0,1252,
	1277,5,3,0,0,1253,1277,5,8,0,0,1254,1277,5,9,0,0,1255,1277,5,14,0,0,1256,
	1277,5,17,0,0,1257,1277,5,20,0,0,1258,1277,5,22,0,0,1259,1277,5,23,0,0,
	1260,1277,5,24,0,0,1261,1277,5,43,0,0,1262,1277,5,44,0,0,1263,1277,5,30,
	0,0,1264,1277,5,32,0,0,1265,1277,5,29,0,0,1266,1277,5,27,0,0,1267,1277,
	5,45,0,0,1268,1277,5,41,0,0,1269,1277,5,70,0,0,1270,1277,5,55,0,0,1271,
	1277,5,54,0,0,1272,1277,5,56,0,0,1273,1277,5,68,0,0,1274,1277,5,69,0,0,
	1275,1277,5,39,0,0,1276,1250,1,0,0,0,1276,1251,1,0,0,0,1276,1252,1,0,0,
	0,1276,1253,1,0,0,0,1276,1254,1,0,0,0,1276,1255,1,0,0,0,1276,1256,1,0,0,
	0,1276,1257,1,0,0,0,1276,1258,1,0,0,0,1276,1259,1,0,0,0,1276,1260,1,0,0,
	0,1276,1261,1,0,0,0,1276,1262,1,0,0,0,1276,1263,1,0,0,0,1276,1264,1,0,0,
	0,1276,1265,1,0,0,0,1276,1266,1,0,0,0,1276,1267,1,0,0,0,1276,1268,1,0,0,
	0,1276,1269,1,0,0,0,1276,1270,1,0,0,0,1276,1271,1,0,0,0,1276,1272,1,0,0,
	0,1276,1273,1,0,0,0,1276,1274,1,0,0,0,1276,1275,1,0,0,0,1277,101,1,0,0,
	0,1278,1279,7,5,0,0,1279,103,1,0,0,0,174,107,115,121,127,144,149,152,156,
	160,164,169,184,187,194,201,207,210,215,219,226,231,239,242,248,252,258,
	265,271,274,279,290,297,302,309,316,322,325,330,338,348,356,362,368,379,
	388,395,401,407,417,426,431,433,437,447,454,460,463,468,479,488,491,501,
	505,510,519,525,531,537,543,546,552,558,561,581,588,594,597,602,612,629,
	640,648,655,661,664,669,673,678,688,700,704,706,712,724,727,732,738,745,
	752,758,761,766,774,776,781,790,802,809,825,833,835,839,843,850,852,869,
	872,882,892,895,898,909,912,917,925,930,936,942,944,954,961,964,968,975,
	983,991,997,1002,1009,1017,1024,1034,1042,1046,1048,1055,1069,1073,1083,
	1087,1089,1107,1118,1125,1131,1137,1143,1149,1156,1162,1165,1170,1182,1187,
	1202,1216,1223,1229,1232,1237,1241,1243,1248,1276];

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
	public type_(): TypeContext {
		return this.getTypedRuleContext(TypeContext, 0) as TypeContext;
	}
	public fsep_list(): FsepContext[] {
		return this.getTypedRuleContexts(FsepContext) as FsepContext[];
	}
	public fsep(i: number): FsepContext {
		return this.getTypedRuleContext(FsepContext, i) as FsepContext;
	}
	public tfield_list(): TfieldContext[] {
		return this.getTypedRuleContexts(TfieldContext) as TfieldContext[];
	}
	public tfield(i: number): TfieldContext {
		return this.getTypedRuleContext(TfieldContext, i) as TfieldContext;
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
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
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
	public member_list(): MemberContext[] {
		return this.getTypedRuleContexts(MemberContext) as MemberContext[];
	}
	public member(i: number): MemberContext {
		return this.getTypedRuleContext(MemberContext, i) as MemberContext;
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
	public protocolBody(): ProtocolBodyContext {
		return this.getTypedRuleContext(ProtocolBodyContext, 0) as ProtocolBodyContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_protocol;
	}
}


export class ProtocolBodyContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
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
	public sep_list(): SepContext[] {
		return this.getTypedRuleContexts(SepContext) as SepContext[];
	}
	public sep(i: number): SepContext {
		return this.getTypedRuleContext(SepContext, i) as SepContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_protocolBody;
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
	public ident_list(): IdentContext[] {
		return this.getTypedRuleContexts(IdentContext) as IdentContext[];
	}
	public ident(i: number): IdentContext {
		return this.getTypedRuleContext(IdentContext, i) as IdentContext;
	}
	public postTail_list(): PostTailContext[] {
		return this.getTypedRuleContexts(PostTailContext) as PostTailContext[];
	}
	public postTail(i: number): PostTailContext {
		return this.getTypedRuleContext(PostTailContext, i) as PostTailContext;
	}
	public arg_list(): ArgContext[] {
		return this.getTypedRuleContexts(ArgContext) as ArgContext[];
	}
	public arg(i: number): ArgContext {
		return this.getTypedRuleContext(ArgContext, i) as ArgContext;
	}
	public apiFun(): ApiFunContext {
		return this.getTypedRuleContext(ApiFunContext, 0) as ApiFunContext;
	}
	public clauses(): ClausesContext {
		return this.getTypedRuleContext(ClausesContext, 0) as ClausesContext;
	}
	public pubNames(): PubNamesContext {
		return this.getTypedRuleContext(PubNamesContext, 0) as PubNamesContext;
	}
	public postfix(): PostfixContext {
		return this.getTypedRuleContext(PostfixContext, 0) as PostfixContext;
	}
	public member(): MemberContext {
		return this.getTypedRuleContext(MemberContext, 0) as MemberContext;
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
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
	public member(): MemberContext {
		return this.getTypedRuleContext(MemberContext, 0) as MemberContext;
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
	public postTail_list(): PostTailContext[] {
		return this.getTypedRuleContexts(PostTailContext) as PostTailContext[];
	}
	public postTail(i: number): PostTailContext {
		return this.getTypedRuleContext(PostTailContext, i) as PostTailContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_postfix;
	}
}


export class PostTailContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public member(): MemberContext {
		return this.getTypedRuleContext(MemberContext, 0) as MemberContext;
	}
	public args(): ArgsContext {
		return this.getTypedRuleContext(ArgsContext, 0) as ArgsContext;
	}
	public expr(): ExprContext {
		return this.getTypedRuleContext(ExprContext, 0) as ExprContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_postTail;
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
	public fsep_list(): FsepContext[] {
		return this.getTypedRuleContexts(FsepContext) as FsepContext[];
	}
	public fsep(i: number): FsepContext {
		return this.getTypedRuleContext(FsepContext, i) as FsepContext;
	}
	public fpat_list(): FpatContext[] {
		return this.getTypedRuleContexts(FpatContext) as FpatContext[];
	}
	public fpat(i: number): FpatContext {
		return this.getTypedRuleContext(FpatContext, i) as FpatContext;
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


export class MemberContext extends ParserRuleContext {
	constructor(parser?: VerumParser, parent?: ParserRuleContext, invokingState?: number) {
		super(parent, invokingState);
    	this.parser = parser;
	}
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
	}
    public get ruleIndex(): number {
    	return VerumParser.RULE_member;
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
