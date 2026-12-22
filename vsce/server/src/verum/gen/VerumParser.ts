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
	public static readonly BADNUMBER = 73;
	public static readonly STRING = 74;
	public static readonly IDENT = 75;
	public static readonly NL = 76;
	public static readonly COMMENT = 77;
	public static readonly WS = 78;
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
	public static readonly RULE_ident = 50;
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
                                                            "'call'", "'fork'", 
                                                            "'within'", 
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
                                                             "SETOPTIONS", 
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
		"record", "rfield", "arm", "mpat", "fpat", "ident",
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
			this.state = 105;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===2 || _la===76) {
				{
				{
				this.state = 102;
				this.sep();
				}
				}
				this.state = 107;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 108;
			this.match(VerumParser.T__0);
			this.state = 109;
			this.match(VerumParser.VERSION);
			this.state = 119;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 2, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 111;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					do {
						{
						{
						this.state = 110;
						this.sep();
						}
						}
						this.state = 113;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					} while (_la===2 || _la===76);
					this.state = 115;
					this.topItem();
					}
					}
				}
				this.state = 121;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 2, this._ctx);
			}
			this.state = 125;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===2 || _la===76) {
				{
				{
				this.state = 122;
				this.sep();
				}
				}
				this.state = 127;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 128;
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
			this.state = 130;
			_la = this._input.LA(1);
			if(!(_la===2 || _la===76)) {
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
			this.state = 167;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 10, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 132;
				this.match(VerumParser.T__2);
				this.state = 133;
				this.match(VerumParser.STRING);
				this.state = 147;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 4:
					{
					this.state = 134;
					this.match(VerumParser.T__3);
					this.state = 135;
					this.ident();
					}
					break;
				case 5:
					{
					this.state = 136;
					this.match(VerumParser.T__4);
					this.state = 137;
					this.ident();
					this.state = 142;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 138;
						this.match(VerumParser.T__5);
						this.state = 139;
						this.ident();
						}
						}
						this.state = 144;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					this.state = 145;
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
				this.letItem();
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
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
				this.fnItem();
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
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
				this.typeItem();
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 162;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===8) {
					{
					this.state = 161;
					this.match(VerumParser.T__7);
					}
				}

				this.state = 164;
				this.interfaceItem();
				}
				break;
			case 6:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 165;
				this.protocol();
				}
				break;
			case 7:
				this.enterOuterAlt(localctx, 7);
				{
				this.state = 166;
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
			this.state = 169;
			this.match(VerumParser.T__8);
			this.state = 170;
			this.pattern();
			this.state = 171;
			this.match(VerumParser.T__9);
			this.state = 172;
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
			this.state = 217;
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
			case 39:
			case 41:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 70:
			case 75:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 174;
				this.ident();
				}
				break;
			case 11:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 175;
				this.match(VerumParser.T__10);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 176;
				this.match(VerumParser.T__4);
				this.state = 185;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516588592) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
					{
					this.state = 177;
					this.pattern();
					this.state = 182;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 178;
						this.match(VerumParser.T__5);
						this.state = 179;
						this.pattern();
						}
						}
						this.state = 184;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 187;
				this.match(VerumParser.T__6);
				}
				break;
			case 12:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 188;
				this.match(VerumParser.T__11);
				this.state = 192;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 13, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 189;
						this.fsep();
						}
						}
					}
					this.state = 194;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 13, this._ctx);
				}
				this.state = 208;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
					{
					this.state = 195;
					this.ident();
					this.state = 205;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 15, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 197;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 196;
								this.fsep();
								}
								}
								this.state = 199;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===6 || _la===76);
							this.state = 201;
							this.ident();
							}
							}
						}
						this.state = 207;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 15, this._ctx);
					}
					}
				}

				this.state = 213;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===76) {
					{
					{
					this.state = 210;
					this.fsep();
					}
					}
					this.state = 215;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 216;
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
			this.state = 219;
			this.match(VerumParser.T__13);
			this.state = 220;
			this.ident();
			this.state = 221;
			this.params();
			this.state = 224;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===15) {
				{
				this.state = 222;
				this.match(VerumParser.T__14);
				this.state = 223;
				this.type_();
				}
			}

			this.state = 229;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 10:
				{
				this.state = 226;
				this.match(VerumParser.T__9);
				this.state = 227;
				this.expr();
				}
				break;
			case 12:
				{
				this.state = 228;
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
			this.state = 231;
			this.match(VerumParser.T__4);
			this.state = 240;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516584464) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
				{
				this.state = 232;
				this.param();
				this.state = 237;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 233;
					this.match(VerumParser.T__5);
					this.state = 234;
					this.param();
					}
					}
					this.state = 239;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				}
			}

			this.state = 242;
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
			this.state = 246;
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
			case 39:
			case 41:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 70:
			case 75:
				{
				this.state = 244;
				this.ident();
				}
				break;
			case 11:
				{
				this.state = 245;
				this.match(VerumParser.T__10);
				}
				break;
			default:
				throw new NoViableAltException(this);
			}
			this.state = 250;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===16) {
				{
				this.state = 248;
				this.match(VerumParser.T__15);
				this.state = 249;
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
			this.state = 252;
			this.match(VerumParser.T__11);
			this.state = 256;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 25, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 253;
					this.sep();
					}
					}
				}
				this.state = 258;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 25, this._ctx);
			}
			this.state = 272;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 4261433904) !== 0) || ((((_la - 32)) & ~0x1F) === 0 && ((1 << (_la - 32)) & 8909551) !== 0) || ((((_la - 67)) & ~0x1F) === 0 && ((1 << (_la - 67)) & 431) !== 0)) {
				{
				this.state = 259;
				this.stmt();
				this.state = 269;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 27, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 261;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 260;
							this.sep();
							}
							}
							this.state = 263;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===2 || _la===76);
						this.state = 265;
						this.stmt();
						}
						}
					}
					this.state = 271;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 27, this._ctx);
				}
				}
			}

			this.state = 277;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===2 || _la===76) {
				{
				{
				this.state = 274;
				this.sep();
				}
				}
				this.state = 279;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 280;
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
			this.state = 282;
			_la = this._input.LA(1);
			if(!(_la===6 || _la===76)) {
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
			this.state = 284;
			this.match(VerumParser.T__16);
			this.state = 285;
			this.ident();
			this.state = 286;
			this.match(VerumParser.T__9);
			this.state = 300;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 32, this._ctx) ) {
			case 1:
				{
				this.state = 288;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===18) {
					{
					this.state = 287;
					this.match(VerumParser.T__17);
					}
				}

				this.state = 290;
				this.variant();
				this.state = 293;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				do {
					{
					{
					this.state = 291;
					this.match(VerumParser.T__17);
					this.state = 292;
					this.variant();
					}
					}
					this.state = 295;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				} while (_la===18);
				}
				break;
			case 2:
				{
				this.state = 297;
				this.match(VerumParser.T__17);
				this.state = 298;
				this.variant();
				}
				break;
			case 3:
				{
				this.state = 299;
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
			this.state = 302;
			this.ident();
			this.state = 336;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 12:
				{
				this.state = 303;
				this.match(VerumParser.T__11);
				this.state = 307;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 33, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 304;
						this.fsep();
						}
						}
					}
					this.state = 309;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 33, this._ctx);
				}
				this.state = 323;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
					{
					this.state = 310;
					this.tfield();
					this.state = 320;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 35, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 312;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 311;
								this.fsep();
								}
								}
								this.state = 314;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===6 || _la===76);
							this.state = 316;
							this.tfield();
							}
							}
						}
						this.state = 322;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 35, this._ctx);
					}
					}
				}

				this.state = 328;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===76) {
					{
					{
					this.state = 325;
					this.fsep();
					}
					}
					this.state = 330;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 331;
				this.match(VerumParser.T__12);
				}
				break;
			case 5:
				{
				this.state = 332;
				this.match(VerumParser.T__4);
				this.state = 333;
				this.type_();
				this.state = 334;
				this.match(VerumParser.T__6);
				}
				break;
			case -1:
			case 2:
			case 18:
			case 76:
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
			this.state = 338;
			this.ident();
			this.state = 339;
			this.match(VerumParser.T__15);
			this.state = 340;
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
			this.state = 431;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 51, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 342;
				this.match(VerumParser.T__4);
				this.state = 343;
				this.match(VerumParser.T__6);
				this.state = 346;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===15) {
					{
					this.state = 344;
					this.match(VerumParser.T__14);
					this.state = 345;
					this.type_();
					}
				}

				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 348;
				this.match(VerumParser.T__4);
				this.state = 349;
				this.type_();
				this.state = 354;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 350;
					this.match(VerumParser.T__5);
					this.state = 351;
					this.type_();
					}
					}
					this.state = 356;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 357;
				this.match(VerumParser.T__6);
				this.state = 360;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===15) {
					{
					this.state = 358;
					this.match(VerumParser.T__14);
					this.state = 359;
					this.type_();
					}
				}

				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 362;
				this.match(VerumParser.T__11);
				this.state = 366;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===76) {
					{
					{
					this.state = 363;
					this.match(VerumParser.NL);
					}
					}
					this.state = 368;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 369;
				this.ident();
				this.state = 370;
				this.match(VerumParser.T__15);
				this.state = 371;
				this.type_();
				this.state = 372;
				this.match(VerumParser.T__17);
				this.state = 373;
				this.expr();
				this.state = 377;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===76) {
					{
					{
					this.state = 374;
					this.match(VerumParser.NL);
					}
					}
					this.state = 379;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 380;
				this.match(VerumParser.T__12);
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 382;
				this.match(VerumParser.T__11);
				this.state = 386;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===76) {
					{
					{
					this.state = 383;
					this.fsep();
					}
					}
					this.state = 388;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 389;
				this.tfield();
				this.state = 399;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 46, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 391;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 390;
							this.fsep();
							}
							}
							this.state = 393;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===76);
						this.state = 395;
						this.tfield();
						}
						}
					}
					this.state = 401;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 46, this._ctx);
				}
				this.state = 405;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===76) {
					{
					{
					this.state = 402;
					this.fsep();
					}
					}
					this.state = 407;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 408;
				this.match(VerumParser.T__12);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 410;
				this.ident();
				this.state = 415;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===19) {
					{
					{
					this.state = 411;
					this.match(VerumParser.T__18);
					this.state = 412;
					this.ident();
					}
					}
					this.state = 417;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 429;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===5) {
					{
					this.state = 418;
					this.match(VerumParser.T__4);
					this.state = 419;
					this.targ();
					this.state = 424;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 420;
						this.match(VerumParser.T__5);
						this.state = 421;
						this.targ();
						}
						}
						this.state = 426;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					this.state = 427;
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
			this.state = 435;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 72:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 433;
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
			case 39:
			case 41:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 70:
			case 75:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 434;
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
			this.state = 437;
			this.match(VerumParser.T__19);
			this.state = 438;
			this.ident();
			this.state = 439;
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
			this.state = 441;
			this.match(VerumParser.T__11);
			this.state = 445;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 53, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 442;
					this.fsep();
					}
					}
				}
				this.state = 447;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 53, this._ctx);
			}
			this.state = 461;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518679568) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
				{
				this.state = 448;
				this.field();
				this.state = 458;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 55, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 450;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 449;
							this.fsep();
							}
							}
							this.state = 452;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===76);
						this.state = 454;
						this.field();
						}
						}
					}
					this.state = 460;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 55, this._ctx);
				}
				}
			}

			this.state = 466;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===6 || _la===76) {
				{
				{
				this.state = 463;
				this.fsep();
				}
				}
				this.state = 468;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 469;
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
			this.state = 477;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 21:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 471;
				this.match(VerumParser.T__20);
				this.state = 472;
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
			case 39:
			case 41:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 70:
			case 75:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 473;
				this.ident();
				this.state = 474;
				this.match(VerumParser.T__15);
				this.state = 475;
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
			this.state = 479;
			this.ident();
			this.state = 480;
			this.match(VerumParser.T__4);
			this.state = 489;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516586544) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
				{
				this.state = 481;
				this.type_();
				this.state = 486;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 482;
					this.match(VerumParser.T__5);
					this.state = 483;
					this.type_();
					}
					}
					this.state = 488;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				}
			}

			this.state = 491;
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
			this.state = 493;
			this.match(VerumParser.T__21);
			this.state = 494;
			this.ident();
			this.state = 495;
			this.match(VerumParser.T__11);
			this.state = 499;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 61, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 496;
					this.sep();
					}
					}
				}
				this.state = 501;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 61, this._ctx);
			}
			this.state = 503;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 4286599728) !== 0) || ((((_la - 32)) & ~0x1F) === 0 && ((1 << (_la - 32)) & 8909551) !== 0) || ((((_la - 67)) & ~0x1F) === 0 && ((1 << (_la - 67)) & 431) !== 0)) {
				{
				this.state = 502;
				this.protocolBody();
				}
			}

			this.state = 508;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===2 || _la===76) {
				{
				{
				this.state = 505;
				this.sep();
				}
				}
				this.state = 510;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 511;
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
			this.state = 559;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 72, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 513;
				this.decl();
				this.state = 523;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 65, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 515;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 514;
							this.sep();
							}
							}
							this.state = 517;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===2 || _la===76);
						this.state = 519;
						this.decl();
						}
						}
					}
					this.state = 525;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 65, this._ctx);
				}
				this.state = 544;
				this._errHandler.sync(this);
				switch ( this._interp.adaptivePredict(this._input, 69, this._ctx) ) {
				case 1:
					{
					this.state = 527;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					do {
						{
						{
						this.state = 526;
						this.sep();
						}
						}
						this.state = 529;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					} while (_la===2 || _la===76);
					this.state = 531;
					this.stmt();
					this.state = 541;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 68, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 533;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 532;
								this.sep();
								}
								}
								this.state = 535;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===2 || _la===76);
							this.state = 537;
							this.stmt();
							}
							}
						}
						this.state = 543;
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
				this.state = 546;
				this.stmt();
				this.state = 556;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 71, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 548;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 547;
							this.sep();
							}
							}
							this.state = 550;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===2 || _la===76);
						this.state = 552;
						this.stmt();
						}
						}
					}
					this.state = 558;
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
			this.state = 610;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 23:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 561;
				this.match(VerumParser.T__22);
				this.state = 562;
				this.ident();
				this.state = 563;
				this.fieldBlock();
				}
				break;
			case 24:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 565;
				this.match(VerumParser.T__23);
				this.state = 566;
				this.ident();
				this.state = 567;
				this.fieldBlock();
				}
				break;
			case 25:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 569;
				this.match(VerumParser.T__24);
				this.state = 570;
				this.ident();
				this.state = 571;
				this.fieldBlock();
				}
				break;
			case 26:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 573;
				this.match(VerumParser.T__25);
				this.state = 574;
				this.ident();
				this.state = 575;
				this.match(VerumParser.T__11);
				this.state = 579;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 73, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 576;
						this.fsep();
						}
						}
					}
					this.state = 581;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 73, this._ctx);
				}
				this.state = 595;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
					{
					this.state = 582;
					this.event();
					this.state = 592;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 75, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 584;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 583;
								this.fsep();
								}
								}
								this.state = 586;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===6 || _la===76);
							this.state = 588;
							this.event();
							}
							}
						}
						this.state = 594;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 75, this._ctx);
					}
					}
				}

				this.state = 600;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===76) {
					{
					{
					this.state = 597;
					this.fsep();
					}
					}
					this.state = 602;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 603;
				this.match(VerumParser.T__12);
				}
				break;
			case 70:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 605;
				this.match(VerumParser.SETOPTIONS);
				this.state = 606;
				this.match(VerumParser.T__4);
				this.state = 607;
				this.expr();
				this.state = 608;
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
			this.state = 819;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 107, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 612;
				this.letItem();
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 613;
				this.fnItem();
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 614;
				this.ifStmt();
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 615;
				this.match(VerumParser.T__26);
				this.state = 616;
				this.expr();
				this.state = 617;
				this.match(VerumParser.T__27);
				this.state = 618;
				this.expr();
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 620;
				this.match(VerumParser.T__28);
				this.state = 621;
				this.expr();
				}
				break;
			case 6:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 622;
				this.match(VerumParser.T__29);
				this.state = 623;
				this.state_();
				this.state = 625;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				do {
					{
					{
					this.state = 624;
					this.invariant();
					}
					}
					this.state = 627;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				} while (_la===47);
				this.state = 629;
				this.match(VerumParser.T__30);
				this.state = 630;
				this.expr();
				this.state = 631;
				this.block();
				}
				break;
			case 7:
				this.enterOuterAlt(localctx, 7);
				{
				this.state = 633;
				this.match(VerumParser.T__31);
				this.state = 634;
				this.state_();
				this.state = 636;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				do {
					{
					{
					this.state = 635;
					this.invariant();
					}
					}
					this.state = 638;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				} while (_la===47);
				this.state = 640;
				this.match(VerumParser.T__30);
				this.state = 641;
				this.expr();
				this.state = 642;
				this.match(VerumParser.T__11);
				this.state = 646;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 81, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 643;
						this.sep();
						}
						}
					}
					this.state = 648;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 81, this._ctx);
				}
				this.state = 662;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===48) {
					{
					this.state = 649;
					this.handler();
					this.state = 659;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 83, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 651;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 650;
								this.sep();
								}
								}
								this.state = 653;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===2 || _la===76);
							this.state = 655;
							this.handler();
							}
							}
						}
						this.state = 661;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 83, this._ctx);
					}
					}
				}

				this.state = 667;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 85, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 664;
						this.sep();
						}
						}
					}
					this.state = 669;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 85, this._ctx);
				}
				this.state = 671;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===39) {
					{
					this.state = 670;
					this.reduceTimeout();
					}
				}

				this.state = 676;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===2 || _la===76) {
					{
					{
					this.state = 673;
					this.sep();
					}
					}
					this.state = 678;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 679;
				this.match(VerumParser.T__12);
				}
				break;
			case 8:
				this.enterOuterAlt(localctx, 8);
				{
				this.state = 681;
				this.match(VerumParser.T__32);
				this.state = 682;
				this.ident();
				this.state = 686;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (((((_la - 5)) & ~0x1F) === 0 && ((1 << (_la - 5)) & 1073758209) !== 0)) {
					{
					{
					this.state = 683;
					this.postTail();
					}
					}
					this.state = 688;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 689;
				this.block();
				}
				break;
			case 9:
				this.enterOuterAlt(localctx, 9);
				{
				this.state = 691;
				this.match(VerumParser.T__33);
				this.state = 692;
				this.match(VerumParser.T__34);
				this.state = 704;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518700080) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 4454743) !== 0) || ((((_la - 67)) & ~0x1F) === 0 && ((1 << (_la - 67)) & 431) !== 0)) {
					{
					this.state = 693;
					this.arg();
					this.state = 698;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 89, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 694;
							this.match(VerumParser.T__5);
							this.state = 695;
							this.arg();
							}
							}
						}
						this.state = 700;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 89, this._ctx);
					}
					this.state = 702;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					if (_la===6) {
						{
						this.state = 701;
						this.match(VerumParser.T__5);
						}
					}

					}
				}

				this.state = 706;
				this.match(VerumParser.T__35);
				this.state = 710;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (((((_la - 5)) & ~0x1F) === 0 && ((1 << (_la - 5)) & 1073758209) !== 0)) {
					{
					{
					this.state = 707;
					this.postTail();
					}
					}
					this.state = 712;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 713;
				this.block();
				}
				break;
			case 10:
				this.enterOuterAlt(localctx, 10);
				{
				this.state = 714;
				this.match(VerumParser.T__36);
				this.state = 715;
				this.apiFun();
				this.state = 716;
				this.match(VerumParser.T__4);
				this.state = 725;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
					{
					this.state = 717;
					this.ident();
					this.state = 722;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 718;
						this.match(VerumParser.T__5);
						this.state = 719;
						this.ident();
						}
						}
						this.state = 724;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 727;
				this.match(VerumParser.T__6);
				this.state = 728;
				this.clauses();
				this.state = 729;
				this.match(VerumParser.T__3);
				this.state = 730;
				this.ident();
				this.state = 732;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 731;
					this.block();
					}
				}

				}
				break;
			case 11:
				this.enterOuterAlt(localctx, 11);
				{
				this.state = 734;
				this.match(VerumParser.T__37);
				this.state = 735;
				this.match(VerumParser.T__11);
				this.state = 739;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 96, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 736;
						this.sep();
						}
						}
					}
					this.state = 741;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 96, this._ctx);
				}
				this.state = 755;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===48) {
					{
					this.state = 742;
					this.handler();
					this.state = 752;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 98, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 744;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 743;
								this.sep();
								}
								}
								this.state = 746;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===2 || _la===76);
							this.state = 748;
							this.handler();
							}
							}
						}
						this.state = 754;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 98, this._ctx);
					}
					}
				}

				this.state = 760;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 100, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 757;
						this.sep();
						}
						}
					}
					this.state = 762;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 100, this._ctx);
				}
				this.state = 770;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===39) {
					{
					this.state = 763;
					this.match(VerumParser.T__38);
					this.state = 764;
					this.expr();
					this.state = 765;
					this.match(VerumParser.T__39);
					this.state = 768;
					this._errHandler.sync(this);
					switch ( this._interp.adaptivePredict(this._input, 101, this._ctx) ) {
					case 1:
						{
						this.state = 766;
						this.block();
						}
						break;
					case 2:
						{
						this.state = 767;
						this.expr();
						}
						break;
					}
					}
				}

				this.state = 775;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===2 || _la===76) {
					{
					{
					this.state = 772;
					this.sep();
					}
					}
					this.state = 777;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 778;
				this.match(VerumParser.T__12);
				}
				break;
			case 12:
				this.enterOuterAlt(localctx, 12);
				{
				this.state = 779;
				this.match(VerumParser.T__40);
				this.state = 780;
				this.ident();
				this.state = 784;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 104, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 781;
						this.postTail();
						}
						}
					}
					this.state = 786;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 104, this._ctx);
				}
				this.state = 787;
				this.match(VerumParser.T__34);
				this.state = 788;
				this.expr();
				this.state = 789;
				this.match(VerumParser.T__35);
				}
				break;
			case 13:
				this.enterOuterAlt(localctx, 13);
				{
				this.state = 791;
				this.expr();
				this.state = 792;
				this.match(VerumParser.T__41);
				this.state = 793;
				this.pubNames();
				this.state = 794;
				this.clauses();
				this.state = 796;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 795;
					this.block();
					}
				}

				}
				break;
			case 14:
				this.enterOuterAlt(localctx, 14);
				{
				this.state = 798;
				this.expr();
				this.state = 799;
				this.match(VerumParser.T__42);
				this.state = 800;
				this.expr();
				this.state = 801;
				this.clauses();
				this.state = 803;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 802;
					this.block();
					}
				}

				}
				break;
			case 15:
				this.enterOuterAlt(localctx, 15);
				{
				this.state = 805;
				this.postfix();
				this.state = 806;
				this.match(VerumParser.T__34);
				this.state = 807;
				this.expr();
				this.state = 808;
				this.match(VerumParser.T__35);
				this.state = 809;
				this.match(VerumParser.T__9);
				this.state = 810;
				this.expr();
				}
				break;
			case 16:
				this.enterOuterAlt(localctx, 16);
				{
				this.state = 812;
				this.postfix();
				this.state = 813;
				this.match(VerumParser.T__18);
				this.state = 814;
				this.ident();
				this.state = 815;
				this.match(VerumParser.T__9);
				this.state = 816;
				this.expr();
				}
				break;
			case 17:
				this.enterOuterAlt(localctx, 17);
				{
				this.state = 818;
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
			this.state = 821;
			this.match(VerumParser.T__43);
			this.state = 822;
			this.expr();
			this.state = 823;
			this.block();
			this.state = 829;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===40) {
				{
				this.state = 824;
				this.match(VerumParser.T__39);
				this.state = 827;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 44:
					{
					this.state = 825;
					this.ifStmt();
					}
					break;
				case 12:
					{
					this.state = 826;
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
			this.state = 833;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===45) {
				{
				this.state = 831;
				this.match(VerumParser.T__44);
				this.state = 832;
				this.block();
				}
			}

			this.state = 837;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===46) {
				{
				this.state = 835;
				this.match(VerumParser.T__45);
				this.state = 836;
				this.expr();
				}
			}

			this.state = 846;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===39) {
				{
				this.state = 839;
				this.match(VerumParser.T__38);
				this.state = 840;
				this.expr();
				this.state = 841;
				this.match(VerumParser.T__39);
				this.state = 844;
				this._errHandler.sync(this);
				switch ( this._interp.adaptivePredict(this._input, 112, this._ctx) ) {
				case 1:
					{
					this.state = 842;
					this.block();
					}
					break;
				case 2:
					{
					this.state = 843;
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
			this.state = 848;
			this.ident();
			this.state = 849;
			this.match(VerumParser.T__18);
			this.state = 850;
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
		this.enterRule(localctx, 52, VerumParser.RULE_state);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 852;
			this.match(VerumParser.T__4);
			this.state = 866;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
				{
				this.state = 853;
				this.ident();
				this.state = 854;
				this.match(VerumParser.T__9);
				this.state = 855;
				this.expr();
				this.state = 863;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 856;
					this.match(VerumParser.T__5);
					this.state = 857;
					this.ident();
					this.state = 858;
					this.match(VerumParser.T__9);
					this.state = 859;
					this.expr();
					}
					}
					this.state = 865;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				}
			}

			this.state = 868;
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
			this.state = 870;
			this.match(VerumParser.T__46);
			this.state = 871;
			this.expr();
			this.state = 876;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===6) {
				{
				{
				this.state = 872;
				this.match(VerumParser.T__5);
				this.state = 873;
				this.expr();
				}
				}
				this.state = 878;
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
			this.state = 892;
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
			case 39:
			case 41:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 70:
			case 75:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 879;
				this.ident();
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 880;
				this.match(VerumParser.T__4);
				this.state = 889;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
					{
					this.state = 881;
					this.ident();
					this.state = 886;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 882;
						this.match(VerumParser.T__5);
						this.state = 883;
						this.ident();
						}
						}
						this.state = 888;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 891;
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
			this.state = 934;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 126, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 894;
				this.match(VerumParser.T__47);
				this.state = 895;
				this.match(VerumParser.T__23);
				this.state = 896;
				this.apiFun();
				this.state = 897;
				this.match(VerumParser.T__4);
				this.state = 906;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
					{
					this.state = 898;
					this.ident();
					this.state = 903;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 899;
						this.match(VerumParser.T__5);
						this.state = 900;
						this.ident();
						}
						}
						this.state = 905;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 908;
				this.match(VerumParser.T__6);
				this.state = 909;
				this.clauses();
				this.state = 910;
				this.match(VerumParser.T__3);
				this.state = 911;
				this.ident();
				this.state = 912;
				this.block();
				this.state = 915;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===49) {
					{
					this.state = 913;
					this.match(VerumParser.T__48);
					this.state = 914;
					this.block();
					}
				}

				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 917;
				this.match(VerumParser.T__47);
				this.state = 918;
				this.expr();
				this.state = 920;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 919;
					this.block();
					}
				}

				this.state = 922;
				this.match(VerumParser.T__41);
				this.state = 923;
				this.pubNames();
				this.state = 926;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===50) {
					{
					this.state = 924;
					this.match(VerumParser.T__49);
					this.state = 925;
					this.expr();
					}
				}

				this.state = 928;
				this.clauses();
				this.state = 929;
				this.block();
				this.state = 932;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===49) {
					{
					this.state = 930;
					this.match(VerumParser.T__48);
					this.state = 931;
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
			this.state = 936;
			this.match(VerumParser.T__38);
			this.state = 937;
			this.expr();
			this.state = 938;
			this.match(VerumParser.T__39);
			this.state = 939;
			this.expr();
			this.state = 940;
			this.match(VerumParser.T__41);
			this.state = 941;
			this.match(VerumParser.T__4);
			this.state = 942;
			this.match(VerumParser.T__6);
			this.state = 944;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===12) {
				{
				this.state = 943;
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
			this.state = 954;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 14:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 946;
				this.match(VerumParser.T__13);
				this.state = 947;
				this.params();
				this.state = 951;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 12:
					{
					this.state = 948;
					this.block();
					}
					break;
				case 51:
					{
					this.state = 949;
					this.match(VerumParser.T__50);
					this.state = 950;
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
			case 41:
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
			case 74:
			case 75:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 953;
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
			this.state = 958;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 130, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 956;
				this.block();
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 957;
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
			this.state = 960;
			this.orE();
			this.state = 965;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===52) {
				{
				{
				this.state = 961;
				this.match(VerumParser.T__51);
				this.state = 962;
				this.orE();
				}
				}
				this.state = 967;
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
			this.state = 968;
			this.andE();
			this.state = 973;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===53) {
				{
				{
				this.state = 969;
				this.match(VerumParser.T__52);
				this.state = 970;
				this.andE();
				}
				}
				this.state = 975;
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
			this.state = 976;
			this.notE();
			this.state = 981;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===54) {
				{
				{
				this.state = 977;
				this.match(VerumParser.T__53);
				this.state = 978;
				this.notE();
				}
				}
				this.state = 983;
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
			this.state = 987;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 55:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 984;
				this.match(VerumParser.T__54);
				this.state = 985;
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
			case 41:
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
			case 74:
			case 75:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 986;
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
			this.state = 989;
			this.addE();
			this.state = 992;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (((((_la - 56)) & ~0x1F) === 0 && ((1 << (_la - 56)) & 63) !== 0)) {
				{
				this.state = 990;
				_la = this._input.LA(1);
				if(!(((((_la - 56)) & ~0x1F) === 0 && ((1 << (_la - 56)) & 63) !== 0))) {
				this._errHandler.recoverInline(this);
				}
				else {
					this._errHandler.reportMatch(this);
				    this.consume();
				}
				this.state = 991;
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
			this.state = 994;
			this.mulE();
			this.state = 999;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===62 || _la===63) {
				{
				{
				this.state = 995;
				_la = this._input.LA(1);
				if(!(_la===62 || _la===63)) {
				this._errHandler.recoverInline(this);
				}
				else {
					this._errHandler.reportMatch(this);
				    this.consume();
				}
				this.state = 996;
				this.mulE();
				}
				}
				this.state = 1001;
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
			this.state = 1002;
			this.postfix();
			this.state = 1007;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (((((_la - 64)) & ~0x1F) === 0 && ((1 << (_la - 64)) & 7) !== 0)) {
				{
				{
				this.state = 1003;
				_la = this._input.LA(1);
				if(!(((((_la - 64)) & ~0x1F) === 0 && ((1 << (_la - 64)) & 7) !== 0))) {
				this._errHandler.recoverInline(this);
				}
				else {
					this._errHandler.reportMatch(this);
				    this.consume();
				}
				this.state = 1004;
				this.postfix();
				}
				}
				this.state = 1009;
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
			this.state = 1010;
			this.atom();
			this.state = 1014;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 138, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 1011;
					this.postTail();
					}
					}
				}
				this.state = 1016;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 138, this._ctx);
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
			this.state = 1024;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 19:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1017;
				this.match(VerumParser.T__18);
				this.state = 1018;
				this.ident();
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1019;
				this.args();
				}
				break;
			case 35:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1020;
				this.match(VerumParser.T__34);
				this.state = 1021;
				this.expr();
				this.state = 1022;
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
			this.state = 1026;
			this.match(VerumParser.T__4);
			this.state = 1038;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518700080) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 4454743) !== 0) || ((((_la - 67)) & ~0x1F) === 0 && ((1 << (_la - 67)) & 431) !== 0)) {
				{
				this.state = 1027;
				this.arg();
				this.state = 1032;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 140, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 1028;
						this.match(VerumParser.T__5);
						this.state = 1029;
						this.arg();
						}
						}
					}
					this.state = 1034;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 140, this._ctx);
				}
				this.state = 1036;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===6) {
					{
					this.state = 1035;
					this.match(VerumParser.T__5);
					}
				}

				}
			}

			this.state = 1040;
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
			this.state = 1045;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 21:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1042;
				this.match(VerumParser.T__20);
				this.state = 1043;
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
			case 41:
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
			case 74:
			case 75:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1044;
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
			this.state = 1133;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 154, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1047;
				this.match(VerumParser.NUMBER);
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1048;
				this.match(VerumParser.STRING);
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1049;
				this.match(VerumParser.T__66);
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 1050;
				this.match(VerumParser.T__67);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 1051;
				this.match(VerumParser.T__4);
				this.state = 1052;
				this.match(VerumParser.T__6);
				}
				break;
			case 6:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 1053;
				this.match(VerumParser.T__4);
				this.state = 1054;
				this.expr();
				this.state = 1059;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 144, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 1055;
						this.match(VerumParser.T__5);
						this.state = 1056;
						this.expr();
						}
						}
					}
					this.state = 1061;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 144, this._ctx);
				}
				this.state = 1063;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===6) {
					{
					this.state = 1062;
					this.match(VerumParser.T__5);
					}
				}

				this.state = 1065;
				this.match(VerumParser.T__6);
				}
				break;
			case 7:
				this.enterOuterAlt(localctx, 7);
				{
				this.state = 1067;
				this.match(VerumParser.T__34);
				this.state = 1079;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518700080) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 4454743) !== 0) || ((((_la - 67)) & ~0x1F) === 0 && ((1 << (_la - 67)) & 431) !== 0)) {
					{
					this.state = 1068;
					this.arg();
					this.state = 1073;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 146, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 1069;
							this.match(VerumParser.T__5);
							this.state = 1070;
							this.arg();
							}
							}
						}
						this.state = 1075;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 146, this._ctx);
					}
					this.state = 1077;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					if (_la===6) {
						{
						this.state = 1076;
						this.match(VerumParser.T__5);
						}
					}

					}
				}

				this.state = 1081;
				this.match(VerumParser.T__35);
				}
				break;
			case 8:
				this.enterOuterAlt(localctx, 8);
				{
				this.state = 1082;
				this.record();
				}
				break;
			case 9:
				this.enterOuterAlt(localctx, 9);
				{
				this.state = 1083;
				this.ident();
				this.state = 1084;
				this.record();
				}
				break;
			case 10:
				this.enterOuterAlt(localctx, 10);
				{
				this.state = 1086;
				this.match(VerumParser.T__43);
				this.state = 1087;
				this.expr();
				this.state = 1088;
				this.block();
				this.state = 1089;
				this.match(VerumParser.T__39);
				this.state = 1097;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===44) {
					{
					{
					this.state = 1090;
					this.match(VerumParser.T__43);
					this.state = 1091;
					this.expr();
					this.state = 1092;
					this.block();
					this.state = 1093;
					this.match(VerumParser.T__39);
					}
					}
					this.state = 1099;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1100;
				this.block();
				}
				break;
			case 11:
				this.enterOuterAlt(localctx, 11);
				{
				this.state = 1102;
				this.match(VerumParser.T__68);
				this.state = 1103;
				this.expr();
				this.state = 1104;
				this.match(VerumParser.T__11);
				this.state = 1108;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===76) {
					{
					{
					this.state = 1105;
					this.fsep();
					}
					}
					this.state = 1110;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1111;
				this.arm();
				this.state = 1121;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 152, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 1113;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 1112;
							this.fsep();
							}
							}
							this.state = 1115;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===76);
						this.state = 1117;
						this.arm();
						}
						}
					}
					this.state = 1123;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 152, this._ctx);
				}
				this.state = 1127;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===76) {
					{
					{
					this.state = 1124;
					this.fsep();
					}
					}
					this.state = 1129;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1130;
				this.match(VerumParser.T__12);
				}
				break;
			case 12:
				this.enterOuterAlt(localctx, 12);
				{
				this.state = 1132;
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
			this.state = 1135;
			this.match(VerumParser.T__11);
			this.state = 1139;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 155, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 1136;
					this.fsep();
					}
					}
				}
				this.state = 1141;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 155, this._ctx);
			}
			this.state = 1155;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518679568) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
				{
				this.state = 1142;
				this.rfield();
				this.state = 1152;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 157, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 1144;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 1143;
							this.fsep();
							}
							}
							this.state = 1146;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===76);
						this.state = 1148;
						this.rfield();
						}
						}
					}
					this.state = 1154;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 157, this._ctx);
				}
				}
			}

			this.state = 1160;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===6 || _la===76) {
				{
				{
				this.state = 1157;
				this.fsep();
				}
				}
				this.state = 1162;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 1163;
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
			this.state = 1172;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 160, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1165;
				this.match(VerumParser.T__20);
				this.state = 1166;
				this.expr();
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1167;
				this.ident();
				this.state = 1168;
				this.match(VerumParser.T__15);
				this.state = 1169;
				this.expr();
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1171;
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
			this.state = 1174;
			this.mpat();
			this.state = 1177;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===44) {
				{
				this.state = 1175;
				this.match(VerumParser.T__43);
				this.state = 1176;
				this.expr();
				}
			}

			this.state = 1179;
			this.match(VerumParser.T__50);
			this.state = 1180;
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
			this.state = 1233;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 11:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1182;
				this.match(VerumParser.T__10);
				}
				break;
			case 72:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1183;
				this.match(VerumParser.NUMBER);
				}
				break;
			case 67:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1184;
				this.match(VerumParser.T__66);
				}
				break;
			case 68:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 1185;
				this.match(VerumParser.T__67);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 1186;
				this.match(VerumParser.T__4);
				this.state = 1187;
				this.mpat();
				this.state = 1192;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 1188;
					this.match(VerumParser.T__5);
					this.state = 1189;
					this.mpat();
					}
					}
					this.state = 1194;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1195;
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
			case 39:
			case 41:
			case 45:
			case 46:
			case 47:
			case 48:
			case 49:
			case 50:
			case 70:
			case 75:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 1197;
				this.ident();
				this.state = 1231;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 5:
					{
					this.state = 1198;
					this.match(VerumParser.T__4);
					this.state = 1199;
					this.mpat();
					this.state = 1200;
					this.match(VerumParser.T__6);
					}
					break;
				case 12:
					{
					this.state = 1202;
					this.match(VerumParser.T__11);
					this.state = 1206;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 163, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 1203;
							this.fsep();
							}
							}
						}
						this.state = 1208;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 163, this._ctx);
					}
					this.state = 1222;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
						{
						this.state = 1209;
						this.fpat();
						this.state = 1219;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 165, this._ctx);
						while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
							if (_alt === 1) {
								{
								{
								this.state = 1211;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
								do {
									{
									{
									this.state = 1210;
									this.fsep();
									}
									}
									this.state = 1213;
									this._errHandler.sync(this);
									_la = this._input.LA(1);
								} while (_la===6 || _la===76);
								this.state = 1215;
								this.fpat();
								}
								}
							}
							this.state = 1221;
							this._errHandler.sync(this);
							_alt = this._interp.adaptivePredict(this._input, 165, this._ctx);
						}
						}
					}

					this.state = 1227;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6 || _la===76) {
						{
						{
						this.state = 1224;
						this.fsep();
						}
						}
						this.state = 1229;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					this.state = 1230;
					this.match(VerumParser.T__12);
					}
					break;
				case 6:
				case 7:
				case 13:
				case 44:
				case 51:
				case 76:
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
			this.state = 1235;
			this.ident();
			this.state = 1238;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===16) {
				{
				this.state = 1236;
				this.match(VerumParser.T__15);
				this.state = 1237;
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
		this.enterRule(localctx, 100, VerumParser.RULE_ident);
		let _la: number;
		try {
			this.enterOuterAlt(localctx, 1);
			{
			this.state = 1240;
			_la = this._input.LA(1);
			if(!((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75)) {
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

	public static readonly _serializedATN: number[] = [4,1,78,1243,2,0,7,0,
	2,1,7,1,2,2,7,2,2,3,7,3,2,4,7,4,2,5,7,5,2,6,7,6,2,7,7,7,2,8,7,8,2,9,7,9,
	2,10,7,10,2,11,7,11,2,12,7,12,2,13,7,13,2,14,7,14,2,15,7,15,2,16,7,16,2,
	17,7,17,2,18,7,18,2,19,7,19,2,20,7,20,2,21,7,21,2,22,7,22,2,23,7,23,2,24,
	7,24,2,25,7,25,2,26,7,26,2,27,7,27,2,28,7,28,2,29,7,29,2,30,7,30,2,31,7,
	31,2,32,7,32,2,33,7,33,2,34,7,34,2,35,7,35,2,36,7,36,2,37,7,37,2,38,7,38,
	2,39,7,39,2,40,7,40,2,41,7,41,2,42,7,42,2,43,7,43,2,44,7,44,2,45,7,45,2,
	46,7,46,2,47,7,47,2,48,7,48,2,49,7,49,2,50,7,50,1,0,5,0,104,8,0,10,0,12,
	0,107,9,0,1,0,1,0,1,0,4,0,112,8,0,11,0,12,0,113,1,0,1,0,5,0,118,8,0,10,
	0,12,0,121,9,0,1,0,5,0,124,8,0,10,0,12,0,127,9,0,1,0,1,0,1,1,1,1,1,2,1,
	2,1,2,1,2,1,2,1,2,1,2,1,2,5,2,141,8,2,10,2,12,2,144,9,2,1,2,1,2,3,2,148,
	8,2,1,2,3,2,151,8,2,1,2,1,2,3,2,155,8,2,1,2,1,2,3,2,159,8,2,1,2,1,2,3,2,
	163,8,2,1,2,1,2,1,2,3,2,168,8,2,1,3,1,3,1,3,1,3,1,3,1,4,1,4,1,4,1,4,1,4,
	1,4,5,4,181,8,4,10,4,12,4,184,9,4,3,4,186,8,4,1,4,1,4,1,4,5,4,191,8,4,10,
	4,12,4,194,9,4,1,4,1,4,4,4,198,8,4,11,4,12,4,199,1,4,1,4,5,4,204,8,4,10,
	4,12,4,207,9,4,3,4,209,8,4,1,4,5,4,212,8,4,10,4,12,4,215,9,4,1,4,3,4,218,
	8,4,1,5,1,5,1,5,1,5,1,5,3,5,225,8,5,1,5,1,5,1,5,3,5,230,8,5,1,6,1,6,1,6,
	1,6,5,6,236,8,6,10,6,12,6,239,9,6,3,6,241,8,6,1,6,1,6,1,7,1,7,3,7,247,8,
	7,1,7,1,7,3,7,251,8,7,1,8,1,8,5,8,255,8,8,10,8,12,8,258,9,8,1,8,1,8,4,8,
	262,8,8,11,8,12,8,263,1,8,1,8,5,8,268,8,8,10,8,12,8,271,9,8,3,8,273,8,8,
	1,8,5,8,276,8,8,10,8,12,8,279,9,8,1,8,1,8,1,9,1,9,1,10,1,10,1,10,1,10,3,
	10,289,8,10,1,10,1,10,1,10,4,10,294,8,10,11,10,12,10,295,1,10,1,10,1,10,
	3,10,301,8,10,1,11,1,11,1,11,5,11,306,8,11,10,11,12,11,309,9,11,1,11,1,
	11,4,11,313,8,11,11,11,12,11,314,1,11,1,11,5,11,319,8,11,10,11,12,11,322,
	9,11,3,11,324,8,11,1,11,5,11,327,8,11,10,11,12,11,330,9,11,1,11,1,11,1,
	11,1,11,1,11,3,11,337,8,11,1,12,1,12,1,12,1,12,1,13,1,13,1,13,1,13,3,13,
	347,8,13,1,13,1,13,1,13,1,13,5,13,353,8,13,10,13,12,13,356,9,13,1,13,1,
	13,1,13,3,13,361,8,13,1,13,1,13,5,13,365,8,13,10,13,12,13,368,9,13,1,13,
	1,13,1,13,1,13,1,13,1,13,5,13,376,8,13,10,13,12,13,379,9,13,1,13,1,13,1,
	13,1,13,5,13,385,8,13,10,13,12,13,388,9,13,1,13,1,13,4,13,392,8,13,11,13,
	12,13,393,1,13,1,13,5,13,398,8,13,10,13,12,13,401,9,13,1,13,5,13,404,8,
	13,10,13,12,13,407,9,13,1,13,1,13,1,13,1,13,1,13,5,13,414,8,13,10,13,12,
	13,417,9,13,1,13,1,13,1,13,1,13,5,13,423,8,13,10,13,12,13,426,9,13,1,13,
	1,13,3,13,430,8,13,3,13,432,8,13,1,14,1,14,3,14,436,8,14,1,15,1,15,1,15,
	1,15,1,16,1,16,5,16,444,8,16,10,16,12,16,447,9,16,1,16,1,16,4,16,451,8,
	16,11,16,12,16,452,1,16,1,16,5,16,457,8,16,10,16,12,16,460,9,16,3,16,462,
	8,16,1,16,5,16,465,8,16,10,16,12,16,468,9,16,1,16,1,16,1,17,1,17,1,17,1,
	17,1,17,1,17,3,17,478,8,17,1,18,1,18,1,18,1,18,1,18,5,18,485,8,18,10,18,
	12,18,488,9,18,3,18,490,8,18,1,18,1,18,1,19,1,19,1,19,1,19,5,19,498,8,19,
	10,19,12,19,501,9,19,1,19,3,19,504,8,19,1,19,5,19,507,8,19,10,19,12,19,
	510,9,19,1,19,1,19,1,20,1,20,4,20,516,8,20,11,20,12,20,517,1,20,1,20,5,
	20,522,8,20,10,20,12,20,525,9,20,1,20,4,20,528,8,20,11,20,12,20,529,1,20,
	1,20,4,20,534,8,20,11,20,12,20,535,1,20,1,20,5,20,540,8,20,10,20,12,20,
	543,9,20,3,20,545,8,20,1,20,1,20,4,20,549,8,20,11,20,12,20,550,1,20,1,20,
	5,20,555,8,20,10,20,12,20,558,9,20,3,20,560,8,20,1,21,1,21,1,21,1,21,1,
	21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,5,21,578,8,21,
	10,21,12,21,581,9,21,1,21,1,21,4,21,585,8,21,11,21,12,21,586,1,21,1,21,
	5,21,591,8,21,10,21,12,21,594,9,21,3,21,596,8,21,1,21,5,21,599,8,21,10,
	21,12,21,602,9,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,3,21,611,8,21,1,22,
	1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,4,22,626,8,
	22,11,22,12,22,627,1,22,1,22,1,22,1,22,1,22,1,22,1,22,4,22,637,8,22,11,
	22,12,22,638,1,22,1,22,1,22,1,22,5,22,645,8,22,10,22,12,22,648,9,22,1,22,
	1,22,4,22,652,8,22,11,22,12,22,653,1,22,1,22,5,22,658,8,22,10,22,12,22,
	661,9,22,3,22,663,8,22,1,22,5,22,666,8,22,10,22,12,22,669,9,22,1,22,3,22,
	672,8,22,1,22,5,22,675,8,22,10,22,12,22,678,9,22,1,22,1,22,1,22,1,22,1,
	22,5,22,685,8,22,10,22,12,22,688,9,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,
	5,22,697,8,22,10,22,12,22,700,9,22,1,22,3,22,703,8,22,3,22,705,8,22,1,22,
	1,22,5,22,709,8,22,10,22,12,22,712,9,22,1,22,1,22,1,22,1,22,1,22,1,22,1,
	22,5,22,721,8,22,10,22,12,22,724,9,22,3,22,726,8,22,1,22,1,22,1,22,1,22,
	1,22,3,22,733,8,22,1,22,1,22,1,22,5,22,738,8,22,10,22,12,22,741,9,22,1,
	22,1,22,4,22,745,8,22,11,22,12,22,746,1,22,1,22,5,22,751,8,22,10,22,12,
	22,754,9,22,3,22,756,8,22,1,22,5,22,759,8,22,10,22,12,22,762,9,22,1,22,
	1,22,1,22,1,22,1,22,3,22,769,8,22,3,22,771,8,22,1,22,5,22,774,8,22,10,22,
	12,22,777,9,22,1,22,1,22,1,22,1,22,5,22,783,8,22,10,22,12,22,786,9,22,1,
	22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,3,22,797,8,22,1,22,1,22,1,22,
	1,22,1,22,3,22,804,8,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,
	22,1,22,1,22,1,22,1,22,3,22,820,8,22,1,23,1,23,1,23,1,23,1,23,1,23,3,23,
	828,8,23,3,23,830,8,23,1,24,1,24,3,24,834,8,24,1,24,1,24,3,24,838,8,24,
	1,24,1,24,1,24,1,24,1,24,3,24,845,8,24,3,24,847,8,24,1,25,1,25,1,25,1,25,
	1,26,1,26,1,26,1,26,1,26,1,26,1,26,1,26,1,26,5,26,862,8,26,10,26,12,26,
	865,9,26,3,26,867,8,26,1,26,1,26,1,27,1,27,1,27,1,27,5,27,875,8,27,10,27,
	12,27,878,9,27,1,28,1,28,1,28,1,28,1,28,5,28,885,8,28,10,28,12,28,888,9,
	28,3,28,890,8,28,1,28,3,28,893,8,28,1,29,1,29,1,29,1,29,1,29,1,29,1,29,
	5,29,902,8,29,10,29,12,29,905,9,29,3,29,907,8,29,1,29,1,29,1,29,1,29,1,
	29,1,29,1,29,3,29,916,8,29,1,29,1,29,1,29,3,29,921,8,29,1,29,1,29,1,29,
	1,29,3,29,927,8,29,1,29,1,29,1,29,1,29,3,29,933,8,29,3,29,935,8,29,1,30,
	1,30,1,30,1,30,1,30,1,30,1,30,1,30,3,30,945,8,30,1,31,1,31,1,31,1,31,1,
	31,3,31,952,8,31,1,31,3,31,955,8,31,1,32,1,32,3,32,959,8,32,1,33,1,33,1,
	33,5,33,964,8,33,10,33,12,33,967,9,33,1,34,1,34,1,34,5,34,972,8,34,10,34,
	12,34,975,9,34,1,35,1,35,1,35,5,35,980,8,35,10,35,12,35,983,9,35,1,36,1,
	36,1,36,3,36,988,8,36,1,37,1,37,1,37,3,37,993,8,37,1,38,1,38,1,38,5,38,
	998,8,38,10,38,12,38,1001,9,38,1,39,1,39,1,39,5,39,1006,8,39,10,39,12,39,
	1009,9,39,1,40,1,40,5,40,1013,8,40,10,40,12,40,1016,9,40,1,41,1,41,1,41,
	1,41,1,41,1,41,1,41,3,41,1025,8,41,1,42,1,42,1,42,1,42,5,42,1031,8,42,10,
	42,12,42,1034,9,42,1,42,3,42,1037,8,42,3,42,1039,8,42,1,42,1,42,1,43,1,
	43,1,43,3,43,1046,8,43,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,
	5,44,1058,8,44,10,44,12,44,1061,9,44,1,44,3,44,1064,8,44,1,44,1,44,1,44,
	1,44,1,44,1,44,5,44,1072,8,44,10,44,12,44,1075,9,44,1,44,3,44,1078,8,44,
	3,44,1080,8,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,
	44,1,44,1,44,5,44,1096,8,44,10,44,12,44,1099,9,44,1,44,1,44,1,44,1,44,1,
	44,1,44,5,44,1107,8,44,10,44,12,44,1110,9,44,1,44,1,44,4,44,1114,8,44,11,
	44,12,44,1115,1,44,1,44,5,44,1120,8,44,10,44,12,44,1123,9,44,1,44,5,44,
	1126,8,44,10,44,12,44,1129,9,44,1,44,1,44,1,44,3,44,1134,8,44,1,45,1,45,
	5,45,1138,8,45,10,45,12,45,1141,9,45,1,45,1,45,4,45,1145,8,45,11,45,12,
	45,1146,1,45,1,45,5,45,1151,8,45,10,45,12,45,1154,9,45,3,45,1156,8,45,1,
	45,5,45,1159,8,45,10,45,12,45,1162,9,45,1,45,1,45,1,46,1,46,1,46,1,46,1,
	46,1,46,1,46,3,46,1173,8,46,1,47,1,47,1,47,3,47,1178,8,47,1,47,1,47,1,47,
	1,48,1,48,1,48,1,48,1,48,1,48,1,48,1,48,5,48,1191,8,48,10,48,12,48,1194,
	9,48,1,48,1,48,1,48,1,48,1,48,1,48,1,48,1,48,1,48,5,48,1205,8,48,10,48,
	12,48,1208,9,48,1,48,1,48,4,48,1212,8,48,11,48,12,48,1213,1,48,1,48,5,48,
	1218,8,48,10,48,12,48,1221,9,48,3,48,1223,8,48,1,48,5,48,1226,8,48,10,48,
	12,48,1229,9,48,1,48,3,48,1232,8,48,3,48,1234,8,48,1,49,1,49,1,49,3,49,
	1239,8,49,1,50,1,50,1,50,0,0,51,0,2,4,6,8,10,12,14,16,18,20,22,24,26,28,
	30,32,34,36,38,40,42,44,46,48,50,52,54,56,58,60,62,64,66,68,70,72,74,76,
	78,80,82,84,86,88,90,92,94,96,98,100,0,6,2,0,2,2,76,76,2,0,6,6,76,76,1,
	0,56,61,1,0,62,63,1,0,64,66,11,0,4,4,25,26,28,28,31,31,33,34,37,37,39,39,
	41,41,45,50,70,70,75,75,1409,0,105,1,0,0,0,2,130,1,0,0,0,4,167,1,0,0,0,
	6,169,1,0,0,0,8,217,1,0,0,0,10,219,1,0,0,0,12,231,1,0,0,0,14,246,1,0,0,
	0,16,252,1,0,0,0,18,282,1,0,0,0,20,284,1,0,0,0,22,302,1,0,0,0,24,338,1,
	0,0,0,26,431,1,0,0,0,28,435,1,0,0,0,30,437,1,0,0,0,32,441,1,0,0,0,34,477,
	1,0,0,0,36,479,1,0,0,0,38,493,1,0,0,0,40,559,1,0,0,0,42,610,1,0,0,0,44,
	819,1,0,0,0,46,821,1,0,0,0,48,833,1,0,0,0,50,848,1,0,0,0,52,852,1,0,0,0,
	54,870,1,0,0,0,56,892,1,0,0,0,58,934,1,0,0,0,60,936,1,0,0,0,62,954,1,0,
	0,0,64,958,1,0,0,0,66,960,1,0,0,0,68,968,1,0,0,0,70,976,1,0,0,0,72,987,
	1,0,0,0,74,989,1,0,0,0,76,994,1,0,0,0,78,1002,1,0,0,0,80,1010,1,0,0,0,82,
	1024,1,0,0,0,84,1026,1,0,0,0,86,1045,1,0,0,0,88,1133,1,0,0,0,90,1135,1,
	0,0,0,92,1172,1,0,0,0,94,1174,1,0,0,0,96,1233,1,0,0,0,98,1235,1,0,0,0,100,
	1240,1,0,0,0,102,104,3,2,1,0,103,102,1,0,0,0,104,107,1,0,0,0,105,103,1,
	0,0,0,105,106,1,0,0,0,106,108,1,0,0,0,107,105,1,0,0,0,108,109,5,1,0,0,109,
	119,5,71,0,0,110,112,3,2,1,0,111,110,1,0,0,0,112,113,1,0,0,0,113,111,1,
	0,0,0,113,114,1,0,0,0,114,115,1,0,0,0,115,116,3,4,2,0,116,118,1,0,0,0,117,
	111,1,0,0,0,118,121,1,0,0,0,119,117,1,0,0,0,119,120,1,0,0,0,120,125,1,0,
	0,0,121,119,1,0,0,0,122,124,3,2,1,0,123,122,1,0,0,0,124,127,1,0,0,0,125,
	123,1,0,0,0,125,126,1,0,0,0,126,128,1,0,0,0,127,125,1,0,0,0,128,129,5,0,
	0,1,129,1,1,0,0,0,130,131,7,0,0,0,131,3,1,0,0,0,132,133,5,3,0,0,133,147,
	5,74,0,0,134,135,5,4,0,0,135,148,3,100,50,0,136,137,5,5,0,0,137,142,3,100,
	50,0,138,139,5,6,0,0,139,141,3,100,50,0,140,138,1,0,0,0,141,144,1,0,0,0,
	142,140,1,0,0,0,142,143,1,0,0,0,143,145,1,0,0,0,144,142,1,0,0,0,145,146,
	5,7,0,0,146,148,1,0,0,0,147,134,1,0,0,0,147,136,1,0,0,0,148,168,1,0,0,0,
	149,151,5,8,0,0,150,149,1,0,0,0,150,151,1,0,0,0,151,152,1,0,0,0,152,168,
	3,6,3,0,153,155,5,8,0,0,154,153,1,0,0,0,154,155,1,0,0,0,155,156,1,0,0,0,
	156,168,3,10,5,0,157,159,5,8,0,0,158,157,1,0,0,0,158,159,1,0,0,0,159,160,
	1,0,0,0,160,168,3,20,10,0,161,163,5,8,0,0,162,161,1,0,0,0,162,163,1,0,0,
	0,163,164,1,0,0,0,164,168,3,30,15,0,165,168,3,38,19,0,166,168,3,62,31,0,
	167,132,1,0,0,0,167,150,1,0,0,0,167,154,1,0,0,0,167,158,1,0,0,0,167,162,
	1,0,0,0,167,165,1,0,0,0,167,166,1,0,0,0,168,5,1,0,0,0,169,170,5,9,0,0,170,
	171,3,8,4,0,171,172,5,10,0,0,172,173,3,62,31,0,173,7,1,0,0,0,174,218,3,
	100,50,0,175,218,5,11,0,0,176,185,5,5,0,0,177,182,3,8,4,0,178,179,5,6,0,
	0,179,181,3,8,4,0,180,178,1,0,0,0,181,184,1,0,0,0,182,180,1,0,0,0,182,183,
	1,0,0,0,183,186,1,0,0,0,184,182,1,0,0,0,185,177,1,0,0,0,185,186,1,0,0,0,
	186,187,1,0,0,0,187,218,5,7,0,0,188,192,5,12,0,0,189,191,3,18,9,0,190,189,
	1,0,0,0,191,194,1,0,0,0,192,190,1,0,0,0,192,193,1,0,0,0,193,208,1,0,0,0,
	194,192,1,0,0,0,195,205,3,100,50,0,196,198,3,18,9,0,197,196,1,0,0,0,198,
	199,1,0,0,0,199,197,1,0,0,0,199,200,1,0,0,0,200,201,1,0,0,0,201,202,3,100,
	50,0,202,204,1,0,0,0,203,197,1,0,0,0,204,207,1,0,0,0,205,203,1,0,0,0,205,
	206,1,0,0,0,206,209,1,0,0,0,207,205,1,0,0,0,208,195,1,0,0,0,208,209,1,0,
	0,0,209,213,1,0,0,0,210,212,3,18,9,0,211,210,1,0,0,0,212,215,1,0,0,0,213,
	211,1,0,0,0,213,214,1,0,0,0,214,216,1,0,0,0,215,213,1,0,0,0,216,218,5,13,
	0,0,217,174,1,0,0,0,217,175,1,0,0,0,217,176,1,0,0,0,217,188,1,0,0,0,218,
	9,1,0,0,0,219,220,5,14,0,0,220,221,3,100,50,0,221,224,3,12,6,0,222,223,
	5,15,0,0,223,225,3,26,13,0,224,222,1,0,0,0,224,225,1,0,0,0,225,229,1,0,
	0,0,226,227,5,10,0,0,227,230,3,62,31,0,228,230,3,16,8,0,229,226,1,0,0,0,
	229,228,1,0,0,0,230,11,1,0,0,0,231,240,5,5,0,0,232,237,3,14,7,0,233,234,
	5,6,0,0,234,236,3,14,7,0,235,233,1,0,0,0,236,239,1,0,0,0,237,235,1,0,0,
	0,237,238,1,0,0,0,238,241,1,0,0,0,239,237,1,0,0,0,240,232,1,0,0,0,240,241,
	1,0,0,0,241,242,1,0,0,0,242,243,5,7,0,0,243,13,1,0,0,0,244,247,3,100,50,
	0,245,247,5,11,0,0,246,244,1,0,0,0,246,245,1,0,0,0,247,250,1,0,0,0,248,
	249,5,16,0,0,249,251,3,26,13,0,250,248,1,0,0,0,250,251,1,0,0,0,251,15,1,
	0,0,0,252,256,5,12,0,0,253,255,3,2,1,0,254,253,1,0,0,0,255,258,1,0,0,0,
	256,254,1,0,0,0,256,257,1,0,0,0,257,272,1,0,0,0,258,256,1,0,0,0,259,269,
	3,44,22,0,260,262,3,2,1,0,261,260,1,0,0,0,262,263,1,0,0,0,263,261,1,0,0,
	0,263,264,1,0,0,0,264,265,1,0,0,0,265,266,3,44,22,0,266,268,1,0,0,0,267,
	261,1,0,0,0,268,271,1,0,0,0,269,267,1,0,0,0,269,270,1,0,0,0,270,273,1,0,
	0,0,271,269,1,0,0,0,272,259,1,0,0,0,272,273,1,0,0,0,273,277,1,0,0,0,274,
	276,3,2,1,0,275,274,1,0,0,0,276,279,1,0,0,0,277,275,1,0,0,0,277,278,1,0,
	0,0,278,280,1,0,0,0,279,277,1,0,0,0,280,281,5,13,0,0,281,17,1,0,0,0,282,
	283,7,1,0,0,283,19,1,0,0,0,284,285,5,17,0,0,285,286,3,100,50,0,286,300,
	5,10,0,0,287,289,5,18,0,0,288,287,1,0,0,0,288,289,1,0,0,0,289,290,1,0,0,
	0,290,293,3,22,11,0,291,292,5,18,0,0,292,294,3,22,11,0,293,291,1,0,0,0,
	294,295,1,0,0,0,295,293,1,0,0,0,295,296,1,0,0,0,296,301,1,0,0,0,297,298,
	5,18,0,0,298,301,3,22,11,0,299,301,3,26,13,0,300,288,1,0,0,0,300,297,1,
	0,0,0,300,299,1,0,0,0,301,21,1,0,0,0,302,336,3,100,50,0,303,307,5,12,0,
	0,304,306,3,18,9,0,305,304,1,0,0,0,306,309,1,0,0,0,307,305,1,0,0,0,307,
	308,1,0,0,0,308,323,1,0,0,0,309,307,1,0,0,0,310,320,3,24,12,0,311,313,3,
	18,9,0,312,311,1,0,0,0,313,314,1,0,0,0,314,312,1,0,0,0,314,315,1,0,0,0,
	315,316,1,0,0,0,316,317,3,24,12,0,317,319,1,0,0,0,318,312,1,0,0,0,319,322,
	1,0,0,0,320,318,1,0,0,0,320,321,1,0,0,0,321,324,1,0,0,0,322,320,1,0,0,0,
	323,310,1,0,0,0,323,324,1,0,0,0,324,328,1,0,0,0,325,327,3,18,9,0,326,325,
	1,0,0,0,327,330,1,0,0,0,328,326,1,0,0,0,328,329,1,0,0,0,329,331,1,0,0,0,
	330,328,1,0,0,0,331,337,5,13,0,0,332,333,5,5,0,0,333,334,3,26,13,0,334,
	335,5,7,0,0,335,337,1,0,0,0,336,303,1,0,0,0,336,332,1,0,0,0,336,337,1,0,
	0,0,337,23,1,0,0,0,338,339,3,100,50,0,339,340,5,16,0,0,340,341,3,26,13,
	0,341,25,1,0,0,0,342,343,5,5,0,0,343,346,5,7,0,0,344,345,5,15,0,0,345,347,
	3,26,13,0,346,344,1,0,0,0,346,347,1,0,0,0,347,432,1,0,0,0,348,349,5,5,0,
	0,349,354,3,26,13,0,350,351,5,6,0,0,351,353,3,26,13,0,352,350,1,0,0,0,353,
	356,1,0,0,0,354,352,1,0,0,0,354,355,1,0,0,0,355,357,1,0,0,0,356,354,1,0,
	0,0,357,360,5,7,0,0,358,359,5,15,0,0,359,361,3,26,13,0,360,358,1,0,0,0,
	360,361,1,0,0,0,361,432,1,0,0,0,362,366,5,12,0,0,363,365,5,76,0,0,364,363,
	1,0,0,0,365,368,1,0,0,0,366,364,1,0,0,0,366,367,1,0,0,0,367,369,1,0,0,0,
	368,366,1,0,0,0,369,370,3,100,50,0,370,371,5,16,0,0,371,372,3,26,13,0,372,
	373,5,18,0,0,373,377,3,62,31,0,374,376,5,76,0,0,375,374,1,0,0,0,376,379,
	1,0,0,0,377,375,1,0,0,0,377,378,1,0,0,0,378,380,1,0,0,0,379,377,1,0,0,0,
	380,381,5,13,0,0,381,432,1,0,0,0,382,386,5,12,0,0,383,385,3,18,9,0,384,
	383,1,0,0,0,385,388,1,0,0,0,386,384,1,0,0,0,386,387,1,0,0,0,387,389,1,0,
	0,0,388,386,1,0,0,0,389,399,3,24,12,0,390,392,3,18,9,0,391,390,1,0,0,0,
	392,393,1,0,0,0,393,391,1,0,0,0,393,394,1,0,0,0,394,395,1,0,0,0,395,396,
	3,24,12,0,396,398,1,0,0,0,397,391,1,0,0,0,398,401,1,0,0,0,399,397,1,0,0,
	0,399,400,1,0,0,0,400,405,1,0,0,0,401,399,1,0,0,0,402,404,3,18,9,0,403,
	402,1,0,0,0,404,407,1,0,0,0,405,403,1,0,0,0,405,406,1,0,0,0,406,408,1,0,
	0,0,407,405,1,0,0,0,408,409,5,13,0,0,409,432,1,0,0,0,410,415,3,100,50,0,
	411,412,5,19,0,0,412,414,3,100,50,0,413,411,1,0,0,0,414,417,1,0,0,0,415,
	413,1,0,0,0,415,416,1,0,0,0,416,429,1,0,0,0,417,415,1,0,0,0,418,419,5,5,
	0,0,419,424,3,28,14,0,420,421,5,6,0,0,421,423,3,28,14,0,422,420,1,0,0,0,
	423,426,1,0,0,0,424,422,1,0,0,0,424,425,1,0,0,0,425,427,1,0,0,0,426,424,
	1,0,0,0,427,428,5,7,0,0,428,430,1,0,0,0,429,418,1,0,0,0,429,430,1,0,0,0,
	430,432,1,0,0,0,431,342,1,0,0,0,431,348,1,0,0,0,431,362,1,0,0,0,431,382,
	1,0,0,0,431,410,1,0,0,0,432,27,1,0,0,0,433,436,5,72,0,0,434,436,3,26,13,
	0,435,433,1,0,0,0,435,434,1,0,0,0,436,29,1,0,0,0,437,438,5,20,0,0,438,439,
	3,100,50,0,439,440,3,32,16,0,440,31,1,0,0,0,441,445,5,12,0,0,442,444,3,
	18,9,0,443,442,1,0,0,0,444,447,1,0,0,0,445,443,1,0,0,0,445,446,1,0,0,0,
	446,461,1,0,0,0,447,445,1,0,0,0,448,458,3,34,17,0,449,451,3,18,9,0,450,
	449,1,0,0,0,451,452,1,0,0,0,452,450,1,0,0,0,452,453,1,0,0,0,453,454,1,0,
	0,0,454,455,3,34,17,0,455,457,1,0,0,0,456,450,1,0,0,0,457,460,1,0,0,0,458,
	456,1,0,0,0,458,459,1,0,0,0,459,462,1,0,0,0,460,458,1,0,0,0,461,448,1,0,
	0,0,461,462,1,0,0,0,462,466,1,0,0,0,463,465,3,18,9,0,464,463,1,0,0,0,465,
	468,1,0,0,0,466,464,1,0,0,0,466,467,1,0,0,0,467,469,1,0,0,0,468,466,1,0,
	0,0,469,470,5,13,0,0,470,33,1,0,0,0,471,472,5,21,0,0,472,478,3,62,31,0,
	473,474,3,100,50,0,474,475,5,16,0,0,475,476,3,26,13,0,476,478,1,0,0,0,477,
	471,1,0,0,0,477,473,1,0,0,0,478,35,1,0,0,0,479,480,3,100,50,0,480,489,5,
	5,0,0,481,486,3,26,13,0,482,483,5,6,0,0,483,485,3,26,13,0,484,482,1,0,0,
	0,485,488,1,0,0,0,486,484,1,0,0,0,486,487,1,0,0,0,487,490,1,0,0,0,488,486,
	1,0,0,0,489,481,1,0,0,0,489,490,1,0,0,0,490,491,1,0,0,0,491,492,5,7,0,0,
	492,37,1,0,0,0,493,494,5,22,0,0,494,495,3,100,50,0,495,499,5,12,0,0,496,
	498,3,2,1,0,497,496,1,0,0,0,498,501,1,0,0,0,499,497,1,0,0,0,499,500,1,0,
	0,0,500,503,1,0,0,0,501,499,1,0,0,0,502,504,3,40,20,0,503,502,1,0,0,0,503,
	504,1,0,0,0,504,508,1,0,0,0,505,507,3,2,1,0,506,505,1,0,0,0,507,510,1,0,
	0,0,508,506,1,0,0,0,508,509,1,0,0,0,509,511,1,0,0,0,510,508,1,0,0,0,511,
	512,5,13,0,0,512,39,1,0,0,0,513,523,3,42,21,0,514,516,3,2,1,0,515,514,1,
	0,0,0,516,517,1,0,0,0,517,515,1,0,0,0,517,518,1,0,0,0,518,519,1,0,0,0,519,
	520,3,42,21,0,520,522,1,0,0,0,521,515,1,0,0,0,522,525,1,0,0,0,523,521,1,
	0,0,0,523,524,1,0,0,0,524,544,1,0,0,0,525,523,1,0,0,0,526,528,3,2,1,0,527,
	526,1,0,0,0,528,529,1,0,0,0,529,527,1,0,0,0,529,530,1,0,0,0,530,531,1,0,
	0,0,531,541,3,44,22,0,532,534,3,2,1,0,533,532,1,0,0,0,534,535,1,0,0,0,535,
	533,1,0,0,0,535,536,1,0,0,0,536,537,1,0,0,0,537,538,3,44,22,0,538,540,1,
	0,0,0,539,533,1,0,0,0,540,543,1,0,0,0,541,539,1,0,0,0,541,542,1,0,0,0,542,
	545,1,0,0,0,543,541,1,0,0,0,544,527,1,0,0,0,544,545,1,0,0,0,545,560,1,0,
	0,0,546,556,3,44,22,0,547,549,3,2,1,0,548,547,1,0,0,0,549,550,1,0,0,0,550,
	548,1,0,0,0,550,551,1,0,0,0,551,552,1,0,0,0,552,553,3,44,22,0,553,555,1,
	0,0,0,554,548,1,0,0,0,555,558,1,0,0,0,556,554,1,0,0,0,556,557,1,0,0,0,557,
	560,1,0,0,0,558,556,1,0,0,0,559,513,1,0,0,0,559,546,1,0,0,0,560,41,1,0,
	0,0,561,562,5,23,0,0,562,563,3,100,50,0,563,564,3,32,16,0,564,611,1,0,0,
	0,565,566,5,24,0,0,566,567,3,100,50,0,567,568,3,32,16,0,568,611,1,0,0,0,
	569,570,5,25,0,0,570,571,3,100,50,0,571,572,3,32,16,0,572,611,1,0,0,0,573,
	574,5,26,0,0,574,575,3,100,50,0,575,579,5,12,0,0,576,578,3,18,9,0,577,576,
	1,0,0,0,578,581,1,0,0,0,579,577,1,0,0,0,579,580,1,0,0,0,580,595,1,0,0,0,
	581,579,1,0,0,0,582,592,3,36,18,0,583,585,3,18,9,0,584,583,1,0,0,0,585,
	586,1,0,0,0,586,584,1,0,0,0,586,587,1,0,0,0,587,588,1,0,0,0,588,589,3,36,
	18,0,589,591,1,0,0,0,590,584,1,0,0,0,591,594,1,0,0,0,592,590,1,0,0,0,592,
	593,1,0,0,0,593,596,1,0,0,0,594,592,1,0,0,0,595,582,1,0,0,0,595,596,1,0,
	0,0,596,600,1,0,0,0,597,599,3,18,9,0,598,597,1,0,0,0,599,602,1,0,0,0,600,
	598,1,0,0,0,600,601,1,0,0,0,601,603,1,0,0,0,602,600,1,0,0,0,603,604,5,13,
	0,0,604,611,1,0,0,0,605,606,5,70,0,0,606,607,5,5,0,0,607,608,3,62,31,0,
	608,609,5,7,0,0,609,611,1,0,0,0,610,561,1,0,0,0,610,565,1,0,0,0,610,569,
	1,0,0,0,610,573,1,0,0,0,610,605,1,0,0,0,611,43,1,0,0,0,612,820,3,6,3,0,
	613,820,3,10,5,0,614,820,3,46,23,0,615,616,5,27,0,0,616,617,3,62,31,0,617,
	618,5,28,0,0,618,619,3,62,31,0,619,820,1,0,0,0,620,621,5,29,0,0,621,820,
	3,62,31,0,622,623,5,30,0,0,623,625,3,52,26,0,624,626,3,54,27,0,625,624,
	1,0,0,0,626,627,1,0,0,0,627,625,1,0,0,0,627,628,1,0,0,0,628,629,1,0,0,0,
	629,630,5,31,0,0,630,631,3,62,31,0,631,632,3,16,8,0,632,820,1,0,0,0,633,
	634,5,32,0,0,634,636,3,52,26,0,635,637,3,54,27,0,636,635,1,0,0,0,637,638,
	1,0,0,0,638,636,1,0,0,0,638,639,1,0,0,0,639,640,1,0,0,0,640,641,5,31,0,
	0,641,642,3,62,31,0,642,646,5,12,0,0,643,645,3,2,1,0,644,643,1,0,0,0,645,
	648,1,0,0,0,646,644,1,0,0,0,646,647,1,0,0,0,647,662,1,0,0,0,648,646,1,0,
	0,0,649,659,3,58,29,0,650,652,3,2,1,0,651,650,1,0,0,0,652,653,1,0,0,0,653,
	651,1,0,0,0,653,654,1,0,0,0,654,655,1,0,0,0,655,656,3,58,29,0,656,658,1,
	0,0,0,657,651,1,0,0,0,658,661,1,0,0,0,659,657,1,0,0,0,659,660,1,0,0,0,660,
	663,1,0,0,0,661,659,1,0,0,0,662,649,1,0,0,0,662,663,1,0,0,0,663,667,1,0,
	0,0,664,666,3,2,1,0,665,664,1,0,0,0,666,669,1,0,0,0,667,665,1,0,0,0,667,
	668,1,0,0,0,668,671,1,0,0,0,669,667,1,0,0,0,670,672,3,60,30,0,671,670,1,
	0,0,0,671,672,1,0,0,0,672,676,1,0,0,0,673,675,3,2,1,0,674,673,1,0,0,0,675,
	678,1,0,0,0,676,674,1,0,0,0,676,677,1,0,0,0,677,679,1,0,0,0,678,676,1,0,
	0,0,679,680,5,13,0,0,680,820,1,0,0,0,681,682,5,33,0,0,682,686,3,100,50,
	0,683,685,3,82,41,0,684,683,1,0,0,0,685,688,1,0,0,0,686,684,1,0,0,0,686,
	687,1,0,0,0,687,689,1,0,0,0,688,686,1,0,0,0,689,690,3,16,8,0,690,820,1,
	0,0,0,691,692,5,34,0,0,692,704,5,35,0,0,693,698,3,86,43,0,694,695,5,6,0,
	0,695,697,3,86,43,0,696,694,1,0,0,0,697,700,1,0,0,0,698,696,1,0,0,0,698,
	699,1,0,0,0,699,702,1,0,0,0,700,698,1,0,0,0,701,703,5,6,0,0,702,701,1,0,
	0,0,702,703,1,0,0,0,703,705,1,0,0,0,704,693,1,0,0,0,704,705,1,0,0,0,705,
	706,1,0,0,0,706,710,5,36,0,0,707,709,3,82,41,0,708,707,1,0,0,0,709,712,
	1,0,0,0,710,708,1,0,0,0,710,711,1,0,0,0,711,713,1,0,0,0,712,710,1,0,0,0,
	713,820,3,16,8,0,714,715,5,37,0,0,715,716,3,50,25,0,716,725,5,5,0,0,717,
	722,3,100,50,0,718,719,5,6,0,0,719,721,3,100,50,0,720,718,1,0,0,0,721,724,
	1,0,0,0,722,720,1,0,0,0,722,723,1,0,0,0,723,726,1,0,0,0,724,722,1,0,0,0,
	725,717,1,0,0,0,725,726,1,0,0,0,726,727,1,0,0,0,727,728,5,7,0,0,728,729,
	3,48,24,0,729,730,5,4,0,0,730,732,3,100,50,0,731,733,3,16,8,0,732,731,1,
	0,0,0,732,733,1,0,0,0,733,820,1,0,0,0,734,735,5,38,0,0,735,739,5,12,0,0,
	736,738,3,2,1,0,737,736,1,0,0,0,738,741,1,0,0,0,739,737,1,0,0,0,739,740,
	1,0,0,0,740,755,1,0,0,0,741,739,1,0,0,0,742,752,3,58,29,0,743,745,3,2,1,
	0,744,743,1,0,0,0,745,746,1,0,0,0,746,744,1,0,0,0,746,747,1,0,0,0,747,748,
	1,0,0,0,748,749,3,58,29,0,749,751,1,0,0,0,750,744,1,0,0,0,751,754,1,0,0,
	0,752,750,1,0,0,0,752,753,1,0,0,0,753,756,1,0,0,0,754,752,1,0,0,0,755,742,
	1,0,0,0,755,756,1,0,0,0,756,760,1,0,0,0,757,759,3,2,1,0,758,757,1,0,0,0,
	759,762,1,0,0,0,760,758,1,0,0,0,760,761,1,0,0,0,761,770,1,0,0,0,762,760,
	1,0,0,0,763,764,5,39,0,0,764,765,3,62,31,0,765,768,5,40,0,0,766,769,3,16,
	8,0,767,769,3,62,31,0,768,766,1,0,0,0,768,767,1,0,0,0,769,771,1,0,0,0,770,
	763,1,0,0,0,770,771,1,0,0,0,771,775,1,0,0,0,772,774,3,2,1,0,773,772,1,0,
	0,0,774,777,1,0,0,0,775,773,1,0,0,0,775,776,1,0,0,0,776,778,1,0,0,0,777,
	775,1,0,0,0,778,820,5,13,0,0,779,780,5,41,0,0,780,784,3,100,50,0,781,783,
	3,82,41,0,782,781,1,0,0,0,783,786,1,0,0,0,784,782,1,0,0,0,784,785,1,0,0,
	0,785,787,1,0,0,0,786,784,1,0,0,0,787,788,5,35,0,0,788,789,3,62,31,0,789,
	790,5,36,0,0,790,820,1,0,0,0,791,792,3,62,31,0,792,793,5,42,0,0,793,794,
	3,56,28,0,794,796,3,48,24,0,795,797,3,16,8,0,796,795,1,0,0,0,796,797,1,
	0,0,0,797,820,1,0,0,0,798,799,3,62,31,0,799,800,5,43,0,0,800,801,3,62,31,
	0,801,803,3,48,24,0,802,804,3,16,8,0,803,802,1,0,0,0,803,804,1,0,0,0,804,
	820,1,0,0,0,805,806,3,80,40,0,806,807,5,35,0,0,807,808,3,62,31,0,808,809,
	5,36,0,0,809,810,5,10,0,0,810,811,3,62,31,0,811,820,1,0,0,0,812,813,3,80,
	40,0,813,814,5,19,0,0,814,815,3,100,50,0,815,816,5,10,0,0,816,817,3,62,
	31,0,817,820,1,0,0,0,818,820,3,62,31,0,819,612,1,0,0,0,819,613,1,0,0,0,
	819,614,1,0,0,0,819,615,1,0,0,0,819,620,1,0,0,0,819,622,1,0,0,0,819,633,
	1,0,0,0,819,681,1,0,0,0,819,691,1,0,0,0,819,714,1,0,0,0,819,734,1,0,0,0,
	819,779,1,0,0,0,819,791,1,0,0,0,819,798,1,0,0,0,819,805,1,0,0,0,819,812,
	1,0,0,0,819,818,1,0,0,0,820,45,1,0,0,0,821,822,5,44,0,0,822,823,3,62,31,
	0,823,829,3,16,8,0,824,827,5,40,0,0,825,828,3,46,23,0,826,828,3,16,8,0,
	827,825,1,0,0,0,827,826,1,0,0,0,828,830,1,0,0,0,829,824,1,0,0,0,829,830,
	1,0,0,0,830,47,1,0,0,0,831,832,5,45,0,0,832,834,3,16,8,0,833,831,1,0,0,
	0,833,834,1,0,0,0,834,837,1,0,0,0,835,836,5,46,0,0,836,838,3,62,31,0,837,
	835,1,0,0,0,837,838,1,0,0,0,838,846,1,0,0,0,839,840,5,39,0,0,840,841,3,
	62,31,0,841,844,5,40,0,0,842,845,3,16,8,0,843,845,3,62,31,0,844,842,1,0,
	0,0,844,843,1,0,0,0,845,847,1,0,0,0,846,839,1,0,0,0,846,847,1,0,0,0,847,
	49,1,0,0,0,848,849,3,100,50,0,849,850,5,19,0,0,850,851,3,100,50,0,851,51,
	1,0,0,0,852,866,5,5,0,0,853,854,3,100,50,0,854,855,5,10,0,0,855,863,3,62,
	31,0,856,857,5,6,0,0,857,858,3,100,50,0,858,859,5,10,0,0,859,860,3,62,31,
	0,860,862,1,0,0,0,861,856,1,0,0,0,862,865,1,0,0,0,863,861,1,0,0,0,863,864,
	1,0,0,0,864,867,1,0,0,0,865,863,1,0,0,0,866,853,1,0,0,0,866,867,1,0,0,0,
	867,868,1,0,0,0,868,869,5,7,0,0,869,53,1,0,0,0,870,871,5,47,0,0,871,876,
	3,62,31,0,872,873,5,6,0,0,873,875,3,62,31,0,874,872,1,0,0,0,875,878,1,0,
	0,0,876,874,1,0,0,0,876,877,1,0,0,0,877,55,1,0,0,0,878,876,1,0,0,0,879,
	893,3,100,50,0,880,889,5,5,0,0,881,886,3,100,50,0,882,883,5,6,0,0,883,885,
	3,100,50,0,884,882,1,0,0,0,885,888,1,0,0,0,886,884,1,0,0,0,886,887,1,0,
	0,0,887,890,1,0,0,0,888,886,1,0,0,0,889,881,1,0,0,0,889,890,1,0,0,0,890,
	891,1,0,0,0,891,893,5,7,0,0,892,879,1,0,0,0,892,880,1,0,0,0,893,57,1,0,
	0,0,894,895,5,48,0,0,895,896,5,24,0,0,896,897,3,50,25,0,897,906,5,5,0,0,
	898,903,3,100,50,0,899,900,5,6,0,0,900,902,3,100,50,0,901,899,1,0,0,0,902,
	905,1,0,0,0,903,901,1,0,0,0,903,904,1,0,0,0,904,907,1,0,0,0,905,903,1,0,
	0,0,906,898,1,0,0,0,906,907,1,0,0,0,907,908,1,0,0,0,908,909,5,7,0,0,909,
	910,3,48,24,0,910,911,5,4,0,0,911,912,3,100,50,0,912,915,3,16,8,0,913,914,
	5,49,0,0,914,916,3,16,8,0,915,913,1,0,0,0,915,916,1,0,0,0,916,935,1,0,0,
	0,917,918,5,48,0,0,918,920,3,62,31,0,919,921,3,16,8,0,920,919,1,0,0,0,920,
	921,1,0,0,0,921,922,1,0,0,0,922,923,5,42,0,0,923,926,3,56,28,0,924,925,
	5,50,0,0,925,927,3,62,31,0,926,924,1,0,0,0,926,927,1,0,0,0,927,928,1,0,
	0,0,928,929,3,48,24,0,929,932,3,16,8,0,930,931,5,49,0,0,931,933,3,16,8,
	0,932,930,1,0,0,0,932,933,1,0,0,0,933,935,1,0,0,0,934,894,1,0,0,0,934,917,
	1,0,0,0,935,59,1,0,0,0,936,937,5,39,0,0,937,938,3,62,31,0,938,939,5,40,
	0,0,939,940,3,62,31,0,940,941,5,42,0,0,941,942,5,5,0,0,942,944,5,7,0,0,
	943,945,3,16,8,0,944,943,1,0,0,0,944,945,1,0,0,0,945,61,1,0,0,0,946,947,
	5,14,0,0,947,951,3,12,6,0,948,952,3,16,8,0,949,950,5,51,0,0,950,952,3,64,
	32,0,951,948,1,0,0,0,951,949,1,0,0,0,952,955,1,0,0,0,953,955,3,66,33,0,
	954,946,1,0,0,0,954,953,1,0,0,0,955,63,1,0,0,0,956,959,3,16,8,0,957,959,
	3,62,31,0,958,956,1,0,0,0,958,957,1,0,0,0,959,65,1,0,0,0,960,965,3,68,34,
	0,961,962,5,52,0,0,962,964,3,68,34,0,963,961,1,0,0,0,964,967,1,0,0,0,965,
	963,1,0,0,0,965,966,1,0,0,0,966,67,1,0,0,0,967,965,1,0,0,0,968,973,3,70,
	35,0,969,970,5,53,0,0,970,972,3,70,35,0,971,969,1,0,0,0,972,975,1,0,0,0,
	973,971,1,0,0,0,973,974,1,0,0,0,974,69,1,0,0,0,975,973,1,0,0,0,976,981,
	3,72,36,0,977,978,5,54,0,0,978,980,3,72,36,0,979,977,1,0,0,0,980,983,1,
	0,0,0,981,979,1,0,0,0,981,982,1,0,0,0,982,71,1,0,0,0,983,981,1,0,0,0,984,
	985,5,55,0,0,985,988,3,72,36,0,986,988,3,74,37,0,987,984,1,0,0,0,987,986,
	1,0,0,0,988,73,1,0,0,0,989,992,3,76,38,0,990,991,7,2,0,0,991,993,3,76,38,
	0,992,990,1,0,0,0,992,993,1,0,0,0,993,75,1,0,0,0,994,999,3,78,39,0,995,
	996,7,3,0,0,996,998,3,78,39,0,997,995,1,0,0,0,998,1001,1,0,0,0,999,997,
	1,0,0,0,999,1000,1,0,0,0,1000,77,1,0,0,0,1001,999,1,0,0,0,1002,1007,3,80,
	40,0,1003,1004,7,4,0,0,1004,1006,3,80,40,0,1005,1003,1,0,0,0,1006,1009,
	1,0,0,0,1007,1005,1,0,0,0,1007,1008,1,0,0,0,1008,79,1,0,0,0,1009,1007,1,
	0,0,0,1010,1014,3,88,44,0,1011,1013,3,82,41,0,1012,1011,1,0,0,0,1013,1016,
	1,0,0,0,1014,1012,1,0,0,0,1014,1015,1,0,0,0,1015,81,1,0,0,0,1016,1014,1,
	0,0,0,1017,1018,5,19,0,0,1018,1025,3,100,50,0,1019,1025,3,84,42,0,1020,
	1021,5,35,0,0,1021,1022,3,62,31,0,1022,1023,5,36,0,0,1023,1025,1,0,0,0,
	1024,1017,1,0,0,0,1024,1019,1,0,0,0,1024,1020,1,0,0,0,1025,83,1,0,0,0,1026,
	1038,5,5,0,0,1027,1032,3,86,43,0,1028,1029,5,6,0,0,1029,1031,3,86,43,0,
	1030,1028,1,0,0,0,1031,1034,1,0,0,0,1032,1030,1,0,0,0,1032,1033,1,0,0,0,
	1033,1036,1,0,0,0,1034,1032,1,0,0,0,1035,1037,5,6,0,0,1036,1035,1,0,0,0,
	1036,1037,1,0,0,0,1037,1039,1,0,0,0,1038,1027,1,0,0,0,1038,1039,1,0,0,0,
	1039,1040,1,0,0,0,1040,1041,5,7,0,0,1041,85,1,0,0,0,1042,1043,5,21,0,0,
	1043,1046,3,62,31,0,1044,1046,3,62,31,0,1045,1042,1,0,0,0,1045,1044,1,0,
	0,0,1046,87,1,0,0,0,1047,1134,5,72,0,0,1048,1134,5,74,0,0,1049,1134,5,67,
	0,0,1050,1134,5,68,0,0,1051,1052,5,5,0,0,1052,1134,5,7,0,0,1053,1054,5,
	5,0,0,1054,1059,3,62,31,0,1055,1056,5,6,0,0,1056,1058,3,62,31,0,1057,1055,
	1,0,0,0,1058,1061,1,0,0,0,1059,1057,1,0,0,0,1059,1060,1,0,0,0,1060,1063,
	1,0,0,0,1061,1059,1,0,0,0,1062,1064,5,6,0,0,1063,1062,1,0,0,0,1063,1064,
	1,0,0,0,1064,1065,1,0,0,0,1065,1066,5,7,0,0,1066,1134,1,0,0,0,1067,1079,
	5,35,0,0,1068,1073,3,86,43,0,1069,1070,5,6,0,0,1070,1072,3,86,43,0,1071,
	1069,1,0,0,0,1072,1075,1,0,0,0,1073,1071,1,0,0,0,1073,1074,1,0,0,0,1074,
	1077,1,0,0,0,1075,1073,1,0,0,0,1076,1078,5,6,0,0,1077,1076,1,0,0,0,1077,
	1078,1,0,0,0,1078,1080,1,0,0,0,1079,1068,1,0,0,0,1079,1080,1,0,0,0,1080,
	1081,1,0,0,0,1081,1134,5,36,0,0,1082,1134,3,90,45,0,1083,1084,3,100,50,
	0,1084,1085,3,90,45,0,1085,1134,1,0,0,0,1086,1087,5,44,0,0,1087,1088,3,
	62,31,0,1088,1089,3,16,8,0,1089,1097,5,40,0,0,1090,1091,5,44,0,0,1091,1092,
	3,62,31,0,1092,1093,3,16,8,0,1093,1094,5,40,0,0,1094,1096,1,0,0,0,1095,
	1090,1,0,0,0,1096,1099,1,0,0,0,1097,1095,1,0,0,0,1097,1098,1,0,0,0,1098,
	1100,1,0,0,0,1099,1097,1,0,0,0,1100,1101,3,16,8,0,1101,1134,1,0,0,0,1102,
	1103,5,69,0,0,1103,1104,3,62,31,0,1104,1108,5,12,0,0,1105,1107,3,18,9,0,
	1106,1105,1,0,0,0,1107,1110,1,0,0,0,1108,1106,1,0,0,0,1108,1109,1,0,0,0,
	1109,1111,1,0,0,0,1110,1108,1,0,0,0,1111,1121,3,94,47,0,1112,1114,3,18,
	9,0,1113,1112,1,0,0,0,1114,1115,1,0,0,0,1115,1113,1,0,0,0,1115,1116,1,0,
	0,0,1116,1117,1,0,0,0,1117,1118,3,94,47,0,1118,1120,1,0,0,0,1119,1113,1,
	0,0,0,1120,1123,1,0,0,0,1121,1119,1,0,0,0,1121,1122,1,0,0,0,1122,1127,1,
	0,0,0,1123,1121,1,0,0,0,1124,1126,3,18,9,0,1125,1124,1,0,0,0,1126,1129,
	1,0,0,0,1127,1125,1,0,0,0,1127,1128,1,0,0,0,1128,1130,1,0,0,0,1129,1127,
	1,0,0,0,1130,1131,5,13,0,0,1131,1134,1,0,0,0,1132,1134,3,100,50,0,1133,
	1047,1,0,0,0,1133,1048,1,0,0,0,1133,1049,1,0,0,0,1133,1050,1,0,0,0,1133,
	1051,1,0,0,0,1133,1053,1,0,0,0,1133,1067,1,0,0,0,1133,1082,1,0,0,0,1133,
	1083,1,0,0,0,1133,1086,1,0,0,0,1133,1102,1,0,0,0,1133,1132,1,0,0,0,1134,
	89,1,0,0,0,1135,1139,5,12,0,0,1136,1138,3,18,9,0,1137,1136,1,0,0,0,1138,
	1141,1,0,0,0,1139,1137,1,0,0,0,1139,1140,1,0,0,0,1140,1155,1,0,0,0,1141,
	1139,1,0,0,0,1142,1152,3,92,46,0,1143,1145,3,18,9,0,1144,1143,1,0,0,0,1145,
	1146,1,0,0,0,1146,1144,1,0,0,0,1146,1147,1,0,0,0,1147,1148,1,0,0,0,1148,
	1149,3,92,46,0,1149,1151,1,0,0,0,1150,1144,1,0,0,0,1151,1154,1,0,0,0,1152,
	1150,1,0,0,0,1152,1153,1,0,0,0,1153,1156,1,0,0,0,1154,1152,1,0,0,0,1155,
	1142,1,0,0,0,1155,1156,1,0,0,0,1156,1160,1,0,0,0,1157,1159,3,18,9,0,1158,
	1157,1,0,0,0,1159,1162,1,0,0,0,1160,1158,1,0,0,0,1160,1161,1,0,0,0,1161,
	1163,1,0,0,0,1162,1160,1,0,0,0,1163,1164,5,13,0,0,1164,91,1,0,0,0,1165,
	1166,5,21,0,0,1166,1173,3,62,31,0,1167,1168,3,100,50,0,1168,1169,5,16,0,
	0,1169,1170,3,62,31,0,1170,1173,1,0,0,0,1171,1173,3,100,50,0,1172,1165,
	1,0,0,0,1172,1167,1,0,0,0,1172,1171,1,0,0,0,1173,93,1,0,0,0,1174,1177,3,
	96,48,0,1175,1176,5,44,0,0,1176,1178,3,62,31,0,1177,1175,1,0,0,0,1177,1178,
	1,0,0,0,1178,1179,1,0,0,0,1179,1180,5,51,0,0,1180,1181,3,64,32,0,1181,95,
	1,0,0,0,1182,1234,5,11,0,0,1183,1234,5,72,0,0,1184,1234,5,67,0,0,1185,1234,
	5,68,0,0,1186,1187,5,5,0,0,1187,1192,3,96,48,0,1188,1189,5,6,0,0,1189,1191,
	3,96,48,0,1190,1188,1,0,0,0,1191,1194,1,0,0,0,1192,1190,1,0,0,0,1192,1193,
	1,0,0,0,1193,1195,1,0,0,0,1194,1192,1,0,0,0,1195,1196,5,7,0,0,1196,1234,
	1,0,0,0,1197,1231,3,100,50,0,1198,1199,5,5,0,0,1199,1200,3,96,48,0,1200,
	1201,5,7,0,0,1201,1232,1,0,0,0,1202,1206,5,12,0,0,1203,1205,3,18,9,0,1204,
	1203,1,0,0,0,1205,1208,1,0,0,0,1206,1204,1,0,0,0,1206,1207,1,0,0,0,1207,
	1222,1,0,0,0,1208,1206,1,0,0,0,1209,1219,3,98,49,0,1210,1212,3,18,9,0,1211,
	1210,1,0,0,0,1212,1213,1,0,0,0,1213,1211,1,0,0,0,1213,1214,1,0,0,0,1214,
	1215,1,0,0,0,1215,1216,3,98,49,0,1216,1218,1,0,0,0,1217,1211,1,0,0,0,1218,
	1221,1,0,0,0,1219,1217,1,0,0,0,1219,1220,1,0,0,0,1220,1223,1,0,0,0,1221,
	1219,1,0,0,0,1222,1209,1,0,0,0,1222,1223,1,0,0,0,1223,1227,1,0,0,0,1224,
	1226,3,18,9,0,1225,1224,1,0,0,0,1226,1229,1,0,0,0,1227,1225,1,0,0,0,1227,
	1228,1,0,0,0,1228,1230,1,0,0,0,1229,1227,1,0,0,0,1230,1232,5,13,0,0,1231,
	1198,1,0,0,0,1231,1202,1,0,0,0,1231,1232,1,0,0,0,1232,1234,1,0,0,0,1233,
	1182,1,0,0,0,1233,1183,1,0,0,0,1233,1184,1,0,0,0,1233,1185,1,0,0,0,1233,
	1186,1,0,0,0,1233,1197,1,0,0,0,1234,97,1,0,0,0,1235,1238,3,100,50,0,1236,
	1237,5,16,0,0,1237,1239,3,96,48,0,1238,1236,1,0,0,0,1238,1239,1,0,0,0,1239,
	99,1,0,0,0,1240,1241,7,5,0,0,1241,101,1,0,0,0,171,105,113,119,125,142,147,
	150,154,158,162,167,182,185,192,199,205,208,213,217,224,229,237,240,246,
	250,256,263,269,272,277,288,295,300,307,314,320,323,328,336,346,354,360,
	366,377,386,393,399,405,415,424,429,431,435,445,452,458,461,466,477,486,
	489,499,503,508,517,523,529,535,541,544,550,556,559,579,586,592,595,600,
	610,627,638,646,653,659,662,667,671,676,686,698,702,704,710,722,725,732,
	739,746,752,755,760,768,770,775,784,796,803,819,827,829,833,837,844,846,
	863,866,876,886,889,892,903,906,915,920,926,932,934,944,951,954,958,965,
	973,981,987,992,999,1007,1014,1024,1032,1036,1038,1045,1059,1063,1073,1077,
	1079,1097,1108,1115,1121,1127,1133,1139,1146,1152,1155,1160,1172,1177,1192,
	1206,1213,1219,1222,1227,1231,1233,1238];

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
	public ident(): IdentContext {
		return this.getTypedRuleContext(IdentContext, 0) as IdentContext;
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
