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
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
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
			this.state = 244;
			this.ident();
			this.state = 247;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===16) {
				{
				this.state = 245;
				this.match(VerumParser.T__15);
				this.state = 246;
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
			this.state = 249;
			this.match(VerumParser.T__11);
			this.state = 253;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 24, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 250;
					this.sep();
					}
					}
				}
				this.state = 255;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 24, this._ctx);
			}
			this.state = 269;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 4261433904) !== 0) || ((((_la - 32)) & ~0x1F) === 0 && ((1 << (_la - 32)) & 8909551) !== 0) || ((((_la - 67)) & ~0x1F) === 0 && ((1 << (_la - 67)) & 431) !== 0)) {
				{
				this.state = 256;
				this.stmt();
				this.state = 266;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 26, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 258;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 257;
							this.sep();
							}
							}
							this.state = 260;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===2 || _la===76);
						this.state = 262;
						this.stmt();
						}
						}
					}
					this.state = 268;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 26, this._ctx);
				}
				}
			}

			this.state = 274;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===2 || _la===76) {
				{
				{
				this.state = 271;
				this.sep();
				}
				}
				this.state = 276;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 277;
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
			this.state = 279;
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
			this.state = 281;
			this.match(VerumParser.T__16);
			this.state = 282;
			this.ident();
			this.state = 283;
			this.match(VerumParser.T__9);
			this.state = 297;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 31, this._ctx) ) {
			case 1:
				{
				this.state = 285;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===18) {
					{
					this.state = 284;
					this.match(VerumParser.T__17);
					}
				}

				this.state = 287;
				this.variant();
				this.state = 290;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				do {
					{
					{
					this.state = 288;
					this.match(VerumParser.T__17);
					this.state = 289;
					this.variant();
					}
					}
					this.state = 292;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				} while (_la===18);
				}
				break;
			case 2:
				{
				this.state = 294;
				this.match(VerumParser.T__17);
				this.state = 295;
				this.variant();
				}
				break;
			case 3:
				{
				this.state = 296;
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
			this.state = 299;
			this.ident();
			this.state = 333;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 12:
				{
				this.state = 300;
				this.match(VerumParser.T__11);
				this.state = 304;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 32, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 301;
						this.fsep();
						}
						}
					}
					this.state = 306;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 32, this._ctx);
				}
				this.state = 320;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
					{
					this.state = 307;
					this.tfield();
					this.state = 317;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 34, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 309;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 308;
								this.fsep();
								}
								}
								this.state = 311;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===6 || _la===76);
							this.state = 313;
							this.tfield();
							}
							}
						}
						this.state = 319;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 34, this._ctx);
					}
					}
				}

				this.state = 325;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===76) {
					{
					{
					this.state = 322;
					this.fsep();
					}
					}
					this.state = 327;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 328;
				this.match(VerumParser.T__12);
				}
				break;
			case 5:
				{
				this.state = 329;
				this.match(VerumParser.T__4);
				this.state = 330;
				this.type_();
				this.state = 331;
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
			this.state = 335;
			this.ident();
			this.state = 336;
			this.match(VerumParser.T__15);
			this.state = 337;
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
			this.state = 428;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 50, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 339;
				this.match(VerumParser.T__4);
				this.state = 340;
				this.match(VerumParser.T__6);
				this.state = 343;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===15) {
					{
					this.state = 341;
					this.match(VerumParser.T__14);
					this.state = 342;
					this.type_();
					}
				}

				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 345;
				this.match(VerumParser.T__4);
				this.state = 346;
				this.type_();
				this.state = 351;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 347;
					this.match(VerumParser.T__5);
					this.state = 348;
					this.type_();
					}
					}
					this.state = 353;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 354;
				this.match(VerumParser.T__6);
				this.state = 357;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===15) {
					{
					this.state = 355;
					this.match(VerumParser.T__14);
					this.state = 356;
					this.type_();
					}
				}

				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 359;
				this.match(VerumParser.T__11);
				this.state = 363;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===76) {
					{
					{
					this.state = 360;
					this.match(VerumParser.NL);
					}
					}
					this.state = 365;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 366;
				this.ident();
				this.state = 367;
				this.match(VerumParser.T__15);
				this.state = 368;
				this.type_();
				this.state = 369;
				this.match(VerumParser.T__17);
				this.state = 370;
				this.expr();
				this.state = 374;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===76) {
					{
					{
					this.state = 371;
					this.match(VerumParser.NL);
					}
					}
					this.state = 376;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 377;
				this.match(VerumParser.T__12);
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 379;
				this.match(VerumParser.T__11);
				this.state = 383;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===76) {
					{
					{
					this.state = 380;
					this.fsep();
					}
					}
					this.state = 385;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 386;
				this.tfield();
				this.state = 396;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 45, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 388;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 387;
							this.fsep();
							}
							}
							this.state = 390;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===76);
						this.state = 392;
						this.tfield();
						}
						}
					}
					this.state = 398;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 45, this._ctx);
				}
				this.state = 402;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===76) {
					{
					{
					this.state = 399;
					this.fsep();
					}
					}
					this.state = 404;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 405;
				this.match(VerumParser.T__12);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 407;
				this.ident();
				this.state = 412;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===19) {
					{
					{
					this.state = 408;
					this.match(VerumParser.T__18);
					this.state = 409;
					this.ident();
					}
					}
					this.state = 414;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 426;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===5) {
					{
					this.state = 415;
					this.match(VerumParser.T__4);
					this.state = 416;
					this.targ();
					this.state = 421;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 417;
						this.match(VerumParser.T__5);
						this.state = 418;
						this.targ();
						}
						}
						this.state = 423;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					this.state = 424;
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
			this.state = 432;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 72:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 430;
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
				this.state = 431;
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
			this.state = 434;
			this.match(VerumParser.T__19);
			this.state = 435;
			this.ident();
			this.state = 436;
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
			this.state = 438;
			this.match(VerumParser.T__11);
			this.state = 442;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 52, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 439;
					this.fsep();
					}
					}
				}
				this.state = 444;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 52, this._ctx);
			}
			this.state = 458;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518679568) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
				{
				this.state = 445;
				this.field();
				this.state = 455;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 54, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 447;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 446;
							this.fsep();
							}
							}
							this.state = 449;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===76);
						this.state = 451;
						this.field();
						}
						}
					}
					this.state = 457;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 54, this._ctx);
				}
				}
			}

			this.state = 463;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===6 || _la===76) {
				{
				{
				this.state = 460;
				this.fsep();
				}
				}
				this.state = 465;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 466;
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
			this.state = 474;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 21:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 468;
				this.match(VerumParser.T__20);
				this.state = 469;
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
				this.state = 470;
				this.ident();
				this.state = 471;
				this.match(VerumParser.T__15);
				this.state = 472;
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
			this.state = 476;
			this.ident();
			this.state = 477;
			this.match(VerumParser.T__4);
			this.state = 486;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516586544) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
				{
				this.state = 478;
				this.type_();
				this.state = 483;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 479;
					this.match(VerumParser.T__5);
					this.state = 480;
					this.type_();
					}
					}
					this.state = 485;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				}
			}

			this.state = 488;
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
			this.state = 490;
			this.match(VerumParser.T__21);
			this.state = 491;
			this.ident();
			this.state = 492;
			this.match(VerumParser.T__11);
			this.state = 496;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 60, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 493;
					this.sep();
					}
					}
				}
				this.state = 498;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 60, this._ctx);
			}
			this.state = 500;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 4286599728) !== 0) || ((((_la - 32)) & ~0x1F) === 0 && ((1 << (_la - 32)) & 8909551) !== 0) || ((((_la - 67)) & ~0x1F) === 0 && ((1 << (_la - 67)) & 431) !== 0)) {
				{
				this.state = 499;
				this.protocolBody();
				}
			}

			this.state = 505;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===2 || _la===76) {
				{
				{
				this.state = 502;
				this.sep();
				}
				}
				this.state = 507;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 508;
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
			this.state = 556;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 71, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 510;
				this.decl();
				this.state = 520;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 64, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 512;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 511;
							this.sep();
							}
							}
							this.state = 514;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===2 || _la===76);
						this.state = 516;
						this.decl();
						}
						}
					}
					this.state = 522;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 64, this._ctx);
				}
				this.state = 541;
				this._errHandler.sync(this);
				switch ( this._interp.adaptivePredict(this._input, 68, this._ctx) ) {
				case 1:
					{
					this.state = 524;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					do {
						{
						{
						this.state = 523;
						this.sep();
						}
						}
						this.state = 526;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					} while (_la===2 || _la===76);
					this.state = 528;
					this.stmt();
					this.state = 538;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 67, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 530;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 529;
								this.sep();
								}
								}
								this.state = 532;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===2 || _la===76);
							this.state = 534;
							this.stmt();
							}
							}
						}
						this.state = 540;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 67, this._ctx);
					}
					}
					break;
				}
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 543;
				this.stmt();
				this.state = 553;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 70, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 545;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 544;
							this.sep();
							}
							}
							this.state = 547;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===2 || _la===76);
						this.state = 549;
						this.stmt();
						}
						}
					}
					this.state = 555;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 70, this._ctx);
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
			this.state = 607;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 23:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 558;
				this.match(VerumParser.T__22);
				this.state = 559;
				this.ident();
				this.state = 560;
				this.fieldBlock();
				}
				break;
			case 24:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 562;
				this.match(VerumParser.T__23);
				this.state = 563;
				this.ident();
				this.state = 564;
				this.fieldBlock();
				}
				break;
			case 25:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 566;
				this.match(VerumParser.T__24);
				this.state = 567;
				this.ident();
				this.state = 568;
				this.fieldBlock();
				}
				break;
			case 26:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 570;
				this.match(VerumParser.T__25);
				this.state = 571;
				this.ident();
				this.state = 572;
				this.match(VerumParser.T__11);
				this.state = 576;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 72, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 573;
						this.fsep();
						}
						}
					}
					this.state = 578;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 72, this._ctx);
				}
				this.state = 592;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
					{
					this.state = 579;
					this.event();
					this.state = 589;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 74, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 581;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 580;
								this.fsep();
								}
								}
								this.state = 583;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===6 || _la===76);
							this.state = 585;
							this.event();
							}
							}
						}
						this.state = 591;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 74, this._ctx);
					}
					}
				}

				this.state = 597;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===76) {
					{
					{
					this.state = 594;
					this.fsep();
					}
					}
					this.state = 599;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 600;
				this.match(VerumParser.T__12);
				}
				break;
			case 70:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 602;
				this.match(VerumParser.SETOPTIONS);
				this.state = 603;
				this.match(VerumParser.T__4);
				this.state = 604;
				this.expr();
				this.state = 605;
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
			this.state = 816;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 106, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 609;
				this.letItem();
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 610;
				this.fnItem();
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 611;
				this.ifStmt();
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 612;
				this.match(VerumParser.T__26);
				this.state = 613;
				this.expr();
				this.state = 614;
				this.match(VerumParser.T__27);
				this.state = 615;
				this.expr();
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 617;
				this.match(VerumParser.T__28);
				this.state = 618;
				this.expr();
				}
				break;
			case 6:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 619;
				this.match(VerumParser.T__29);
				this.state = 620;
				this.state_();
				this.state = 622;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				do {
					{
					{
					this.state = 621;
					this.invariant();
					}
					}
					this.state = 624;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				} while (_la===47);
				this.state = 626;
				this.match(VerumParser.T__30);
				this.state = 627;
				this.expr();
				this.state = 628;
				this.block();
				}
				break;
			case 7:
				this.enterOuterAlt(localctx, 7);
				{
				this.state = 630;
				this.match(VerumParser.T__31);
				this.state = 631;
				this.state_();
				this.state = 633;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				do {
					{
					{
					this.state = 632;
					this.invariant();
					}
					}
					this.state = 635;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				} while (_la===47);
				this.state = 637;
				this.match(VerumParser.T__30);
				this.state = 638;
				this.expr();
				this.state = 639;
				this.match(VerumParser.T__11);
				this.state = 643;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 80, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 640;
						this.sep();
						}
						}
					}
					this.state = 645;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 80, this._ctx);
				}
				this.state = 659;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===48) {
					{
					this.state = 646;
					this.handler();
					this.state = 656;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 82, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 648;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 647;
								this.sep();
								}
								}
								this.state = 650;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===2 || _la===76);
							this.state = 652;
							this.handler();
							}
							}
						}
						this.state = 658;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 82, this._ctx);
					}
					}
				}

				this.state = 664;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 84, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 661;
						this.sep();
						}
						}
					}
					this.state = 666;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 84, this._ctx);
				}
				this.state = 668;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===39) {
					{
					this.state = 667;
					this.reduceTimeout();
					}
				}

				this.state = 673;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===2 || _la===76) {
					{
					{
					this.state = 670;
					this.sep();
					}
					}
					this.state = 675;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 676;
				this.match(VerumParser.T__12);
				}
				break;
			case 8:
				this.enterOuterAlt(localctx, 8);
				{
				this.state = 678;
				this.match(VerumParser.T__32);
				this.state = 679;
				this.ident();
				this.state = 683;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (((((_la - 5)) & ~0x1F) === 0 && ((1 << (_la - 5)) & 1073758209) !== 0)) {
					{
					{
					this.state = 680;
					this.postTail();
					}
					}
					this.state = 685;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 686;
				this.block();
				}
				break;
			case 9:
				this.enterOuterAlt(localctx, 9);
				{
				this.state = 688;
				this.match(VerumParser.T__33);
				this.state = 689;
				this.match(VerumParser.T__34);
				this.state = 701;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518700080) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 4454743) !== 0) || ((((_la - 67)) & ~0x1F) === 0 && ((1 << (_la - 67)) & 431) !== 0)) {
					{
					this.state = 690;
					this.arg();
					this.state = 695;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 88, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 691;
							this.match(VerumParser.T__5);
							this.state = 692;
							this.arg();
							}
							}
						}
						this.state = 697;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 88, this._ctx);
					}
					this.state = 699;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					if (_la===6) {
						{
						this.state = 698;
						this.match(VerumParser.T__5);
						}
					}

					}
				}

				this.state = 703;
				this.match(VerumParser.T__35);
				this.state = 707;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (((((_la - 5)) & ~0x1F) === 0 && ((1 << (_la - 5)) & 1073758209) !== 0)) {
					{
					{
					this.state = 704;
					this.postTail();
					}
					}
					this.state = 709;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 710;
				this.block();
				}
				break;
			case 10:
				this.enterOuterAlt(localctx, 10);
				{
				this.state = 711;
				this.match(VerumParser.T__36);
				this.state = 712;
				this.apiFun();
				this.state = 713;
				this.match(VerumParser.T__4);
				this.state = 722;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
					{
					this.state = 714;
					this.ident();
					this.state = 719;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 715;
						this.match(VerumParser.T__5);
						this.state = 716;
						this.ident();
						}
						}
						this.state = 721;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 724;
				this.match(VerumParser.T__6);
				this.state = 725;
				this.clauses();
				this.state = 726;
				this.match(VerumParser.T__3);
				this.state = 727;
				this.ident();
				this.state = 729;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 728;
					this.block();
					}
				}

				}
				break;
			case 11:
				this.enterOuterAlt(localctx, 11);
				{
				this.state = 731;
				this.match(VerumParser.T__37);
				this.state = 732;
				this.match(VerumParser.T__11);
				this.state = 736;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 95, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 733;
						this.sep();
						}
						}
					}
					this.state = 738;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 95, this._ctx);
				}
				this.state = 752;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===48) {
					{
					this.state = 739;
					this.handler();
					this.state = 749;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 97, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 741;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
							do {
								{
								{
								this.state = 740;
								this.sep();
								}
								}
								this.state = 743;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
							} while (_la===2 || _la===76);
							this.state = 745;
							this.handler();
							}
							}
						}
						this.state = 751;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 97, this._ctx);
					}
					}
				}

				this.state = 757;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 99, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 754;
						this.sep();
						}
						}
					}
					this.state = 759;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 99, this._ctx);
				}
				this.state = 767;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===39) {
					{
					this.state = 760;
					this.match(VerumParser.T__38);
					this.state = 761;
					this.expr();
					this.state = 762;
					this.match(VerumParser.T__39);
					this.state = 765;
					this._errHandler.sync(this);
					switch ( this._interp.adaptivePredict(this._input, 100, this._ctx) ) {
					case 1:
						{
						this.state = 763;
						this.block();
						}
						break;
					case 2:
						{
						this.state = 764;
						this.expr();
						}
						break;
					}
					}
				}

				this.state = 772;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===2 || _la===76) {
					{
					{
					this.state = 769;
					this.sep();
					}
					}
					this.state = 774;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 775;
				this.match(VerumParser.T__12);
				}
				break;
			case 12:
				this.enterOuterAlt(localctx, 12);
				{
				this.state = 776;
				this.match(VerumParser.T__40);
				this.state = 777;
				this.ident();
				this.state = 781;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 103, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 778;
						this.postTail();
						}
						}
					}
					this.state = 783;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 103, this._ctx);
				}
				this.state = 784;
				this.match(VerumParser.T__34);
				this.state = 785;
				this.expr();
				this.state = 786;
				this.match(VerumParser.T__35);
				}
				break;
			case 13:
				this.enterOuterAlt(localctx, 13);
				{
				this.state = 788;
				this.expr();
				this.state = 789;
				this.match(VerumParser.T__41);
				this.state = 790;
				this.pubNames();
				this.state = 791;
				this.clauses();
				this.state = 793;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 792;
					this.block();
					}
				}

				}
				break;
			case 14:
				this.enterOuterAlt(localctx, 14);
				{
				this.state = 795;
				this.expr();
				this.state = 796;
				this.match(VerumParser.T__42);
				this.state = 797;
				this.expr();
				this.state = 798;
				this.clauses();
				this.state = 800;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 799;
					this.block();
					}
				}

				}
				break;
			case 15:
				this.enterOuterAlt(localctx, 15);
				{
				this.state = 802;
				this.postfix();
				this.state = 803;
				this.match(VerumParser.T__34);
				this.state = 804;
				this.expr();
				this.state = 805;
				this.match(VerumParser.T__35);
				this.state = 806;
				this.match(VerumParser.T__9);
				this.state = 807;
				this.expr();
				}
				break;
			case 16:
				this.enterOuterAlt(localctx, 16);
				{
				this.state = 809;
				this.postfix();
				this.state = 810;
				this.match(VerumParser.T__18);
				this.state = 811;
				this.ident();
				this.state = 812;
				this.match(VerumParser.T__9);
				this.state = 813;
				this.expr();
				}
				break;
			case 17:
				this.enterOuterAlt(localctx, 17);
				{
				this.state = 815;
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
			this.state = 818;
			this.match(VerumParser.T__43);
			this.state = 819;
			this.expr();
			this.state = 820;
			this.block();
			this.state = 826;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===40) {
				{
				this.state = 821;
				this.match(VerumParser.T__39);
				this.state = 824;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 44:
					{
					this.state = 822;
					this.ifStmt();
					}
					break;
				case 12:
					{
					this.state = 823;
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
			this.state = 830;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===45) {
				{
				this.state = 828;
				this.match(VerumParser.T__44);
				this.state = 829;
				this.block();
				}
			}

			this.state = 834;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===46) {
				{
				this.state = 832;
				this.match(VerumParser.T__45);
				this.state = 833;
				this.expr();
				}
			}

			this.state = 843;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===39) {
				{
				this.state = 836;
				this.match(VerumParser.T__38);
				this.state = 837;
				this.expr();
				this.state = 838;
				this.match(VerumParser.T__39);
				this.state = 841;
				this._errHandler.sync(this);
				switch ( this._interp.adaptivePredict(this._input, 111, this._ctx) ) {
				case 1:
					{
					this.state = 839;
					this.block();
					}
					break;
				case 2:
					{
					this.state = 840;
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
			this.state = 845;
			this.ident();
			this.state = 846;
			this.match(VerumParser.T__18);
			this.state = 847;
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
			this.state = 849;
			this.match(VerumParser.T__4);
			this.state = 863;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
				{
				this.state = 850;
				this.ident();
				this.state = 851;
				this.match(VerumParser.T__9);
				this.state = 852;
				this.expr();
				this.state = 860;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 853;
					this.match(VerumParser.T__5);
					this.state = 854;
					this.ident();
					this.state = 855;
					this.match(VerumParser.T__9);
					this.state = 856;
					this.expr();
					}
					}
					this.state = 862;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				}
			}

			this.state = 865;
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
			this.state = 867;
			this.match(VerumParser.T__46);
			this.state = 868;
			this.expr();
			this.state = 873;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===6) {
				{
				{
				this.state = 869;
				this.match(VerumParser.T__5);
				this.state = 870;
				this.expr();
				}
				}
				this.state = 875;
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
			this.state = 889;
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
				this.state = 876;
				this.ident();
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 877;
				this.match(VerumParser.T__4);
				this.state = 886;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
					{
					this.state = 878;
					this.ident();
					this.state = 883;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 879;
						this.match(VerumParser.T__5);
						this.state = 880;
						this.ident();
						}
						}
						this.state = 885;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 888;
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
			this.state = 931;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 125, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 891;
				this.match(VerumParser.T__47);
				this.state = 892;
				this.match(VerumParser.T__23);
				this.state = 893;
				this.apiFun();
				this.state = 894;
				this.match(VerumParser.T__4);
				this.state = 903;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
					{
					this.state = 895;
					this.ident();
					this.state = 900;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6) {
						{
						{
						this.state = 896;
						this.match(VerumParser.T__5);
						this.state = 897;
						this.ident();
						}
						}
						this.state = 902;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					}
				}

				this.state = 905;
				this.match(VerumParser.T__6);
				this.state = 906;
				this.clauses();
				this.state = 907;
				this.match(VerumParser.T__3);
				this.state = 908;
				this.ident();
				this.state = 909;
				this.block();
				this.state = 912;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===49) {
					{
					this.state = 910;
					this.match(VerumParser.T__48);
					this.state = 911;
					this.block();
					}
				}

				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 914;
				this.match(VerumParser.T__47);
				this.state = 915;
				this.expr();
				this.state = 917;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===12) {
					{
					this.state = 916;
					this.block();
					}
				}

				this.state = 919;
				this.match(VerumParser.T__41);
				this.state = 920;
				this.pubNames();
				this.state = 923;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===50) {
					{
					this.state = 921;
					this.match(VerumParser.T__49);
					this.state = 922;
					this.expr();
					}
				}

				this.state = 925;
				this.clauses();
				this.state = 926;
				this.block();
				this.state = 929;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===49) {
					{
					this.state = 927;
					this.match(VerumParser.T__48);
					this.state = 928;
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
			this.state = 933;
			this.match(VerumParser.T__38);
			this.state = 934;
			this.expr();
			this.state = 935;
			this.match(VerumParser.T__39);
			this.state = 936;
			this.expr();
			this.state = 937;
			this.match(VerumParser.T__41);
			this.state = 938;
			this.match(VerumParser.T__4);
			this.state = 939;
			this.match(VerumParser.T__6);
			this.state = 941;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===12) {
				{
				this.state = 940;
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
			this.state = 951;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 14:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 943;
				this.match(VerumParser.T__13);
				this.state = 944;
				this.params();
				this.state = 948;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 12:
					{
					this.state = 945;
					this.block();
					}
					break;
				case 51:
					{
					this.state = 946;
					this.match(VerumParser.T__50);
					this.state = 947;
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
				this.state = 950;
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
			this.state = 955;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 129, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 953;
				this.block();
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 954;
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
			this.state = 957;
			this.orE();
			this.state = 962;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===52) {
				{
				{
				this.state = 958;
				this.match(VerumParser.T__51);
				this.state = 959;
				this.orE();
				}
				}
				this.state = 964;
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
			this.state = 965;
			this.andE();
			this.state = 970;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===53) {
				{
				{
				this.state = 966;
				this.match(VerumParser.T__52);
				this.state = 967;
				this.andE();
				}
				}
				this.state = 972;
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
			this.state = 973;
			this.notE();
			this.state = 978;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===54) {
				{
				{
				this.state = 974;
				this.match(VerumParser.T__53);
				this.state = 975;
				this.notE();
				}
				}
				this.state = 980;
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
			this.state = 984;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 55:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 981;
				this.match(VerumParser.T__54);
				this.state = 982;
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
				this.state = 983;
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
			this.state = 986;
			this.addE();
			this.state = 989;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (((((_la - 56)) & ~0x1F) === 0 && ((1 << (_la - 56)) & 63) !== 0)) {
				{
				this.state = 987;
				_la = this._input.LA(1);
				if(!(((((_la - 56)) & ~0x1F) === 0 && ((1 << (_la - 56)) & 63) !== 0))) {
				this._errHandler.recoverInline(this);
				}
				else {
					this._errHandler.reportMatch(this);
				    this.consume();
				}
				this.state = 988;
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
			this.state = 991;
			this.mulE();
			this.state = 996;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===62 || _la===63) {
				{
				{
				this.state = 992;
				_la = this._input.LA(1);
				if(!(_la===62 || _la===63)) {
				this._errHandler.recoverInline(this);
				}
				else {
					this._errHandler.reportMatch(this);
				    this.consume();
				}
				this.state = 993;
				this.mulE();
				}
				}
				this.state = 998;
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
			this.state = 999;
			this.postfix();
			this.state = 1004;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (((((_la - 64)) & ~0x1F) === 0 && ((1 << (_la - 64)) & 7) !== 0)) {
				{
				{
				this.state = 1000;
				_la = this._input.LA(1);
				if(!(((((_la - 64)) & ~0x1F) === 0 && ((1 << (_la - 64)) & 7) !== 0))) {
				this._errHandler.recoverInline(this);
				}
				else {
					this._errHandler.reportMatch(this);
				    this.consume();
				}
				this.state = 1001;
				this.postfix();
				}
				}
				this.state = 1006;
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
			this.state = 1007;
			this.atom();
			this.state = 1011;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 137, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 1008;
					this.postTail();
					}
					}
				}
				this.state = 1013;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 137, this._ctx);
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
			this.state = 1021;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 19:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1014;
				this.match(VerumParser.T__18);
				this.state = 1015;
				this.ident();
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1016;
				this.args();
				}
				break;
			case 35:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1017;
				this.match(VerumParser.T__34);
				this.state = 1018;
				this.expr();
				this.state = 1019;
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
			this.state = 1023;
			this.match(VerumParser.T__4);
			this.state = 1035;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518700080) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 4454743) !== 0) || ((((_la - 67)) & ~0x1F) === 0 && ((1 << (_la - 67)) & 431) !== 0)) {
				{
				this.state = 1024;
				this.arg();
				this.state = 1029;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 139, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 1025;
						this.match(VerumParser.T__5);
						this.state = 1026;
						this.arg();
						}
						}
					}
					this.state = 1031;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 139, this._ctx);
				}
				this.state = 1033;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===6) {
					{
					this.state = 1032;
					this.match(VerumParser.T__5);
					}
				}

				}
			}

			this.state = 1037;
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
			this.state = 1042;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 21:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1039;
				this.match(VerumParser.T__20);
				this.state = 1040;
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
				this.state = 1041;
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
			this.state = 1130;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 153, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1044;
				this.match(VerumParser.NUMBER);
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1045;
				this.match(VerumParser.STRING);
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1046;
				this.match(VerumParser.T__66);
				}
				break;
			case 4:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 1047;
				this.match(VerumParser.T__67);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 1048;
				this.match(VerumParser.T__4);
				this.state = 1049;
				this.match(VerumParser.T__6);
				}
				break;
			case 6:
				this.enterOuterAlt(localctx, 6);
				{
				this.state = 1050;
				this.match(VerumParser.T__4);
				this.state = 1051;
				this.expr();
				this.state = 1056;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 143, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 1052;
						this.match(VerumParser.T__5);
						this.state = 1053;
						this.expr();
						}
						}
					}
					this.state = 1058;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 143, this._ctx);
				}
				this.state = 1060;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if (_la===6) {
					{
					this.state = 1059;
					this.match(VerumParser.T__5);
					}
				}

				this.state = 1062;
				this.match(VerumParser.T__6);
				}
				break;
			case 7:
				this.enterOuterAlt(localctx, 7);
				{
				this.state = 1064;
				this.match(VerumParser.T__34);
				this.state = 1076;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518700080) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 4454743) !== 0) || ((((_la - 67)) & ~0x1F) === 0 && ((1 << (_la - 67)) & 431) !== 0)) {
					{
					this.state = 1065;
					this.arg();
					this.state = 1070;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 145, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 1066;
							this.match(VerumParser.T__5);
							this.state = 1067;
							this.arg();
							}
							}
						}
						this.state = 1072;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 145, this._ctx);
					}
					this.state = 1074;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					if (_la===6) {
						{
						this.state = 1073;
						this.match(VerumParser.T__5);
						}
					}

					}
				}

				this.state = 1078;
				this.match(VerumParser.T__35);
				}
				break;
			case 8:
				this.enterOuterAlt(localctx, 8);
				{
				this.state = 1079;
				this.record();
				}
				break;
			case 9:
				this.enterOuterAlt(localctx, 9);
				{
				this.state = 1080;
				this.ident();
				this.state = 1081;
				this.record();
				}
				break;
			case 10:
				this.enterOuterAlt(localctx, 10);
				{
				this.state = 1083;
				this.match(VerumParser.T__43);
				this.state = 1084;
				this.expr();
				this.state = 1085;
				this.block();
				this.state = 1086;
				this.match(VerumParser.T__39);
				this.state = 1094;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===44) {
					{
					{
					this.state = 1087;
					this.match(VerumParser.T__43);
					this.state = 1088;
					this.expr();
					this.state = 1089;
					this.block();
					this.state = 1090;
					this.match(VerumParser.T__39);
					}
					}
					this.state = 1096;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1097;
				this.block();
				}
				break;
			case 11:
				this.enterOuterAlt(localctx, 11);
				{
				this.state = 1099;
				this.match(VerumParser.T__68);
				this.state = 1100;
				this.expr();
				this.state = 1101;
				this.match(VerumParser.T__11);
				this.state = 1105;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===76) {
					{
					{
					this.state = 1102;
					this.fsep();
					}
					}
					this.state = 1107;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1108;
				this.arm();
				this.state = 1118;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 151, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 1110;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 1109;
							this.fsep();
							}
							}
							this.state = 1112;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===76);
						this.state = 1114;
						this.arm();
						}
						}
					}
					this.state = 1120;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 151, this._ctx);
				}
				this.state = 1124;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6 || _la===76) {
					{
					{
					this.state = 1121;
					this.fsep();
					}
					}
					this.state = 1126;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1127;
				this.match(VerumParser.T__12);
				}
				break;
			case 12:
				this.enterOuterAlt(localctx, 12);
				{
				this.state = 1129;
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
			this.state = 1132;
			this.match(VerumParser.T__11);
			this.state = 1136;
			this._errHandler.sync(this);
			_alt = this._interp.adaptivePredict(this._input, 154, this._ctx);
			while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
				if (_alt === 1) {
					{
					{
					this.state = 1133;
					this.fsep();
					}
					}
				}
				this.state = 1138;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 154, this._ctx);
			}
			this.state = 1152;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2518679568) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
				{
				this.state = 1139;
				this.rfield();
				this.state = 1149;
				this._errHandler.sync(this);
				_alt = this._interp.adaptivePredict(this._input, 156, this._ctx);
				while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
					if (_alt === 1) {
						{
						{
						this.state = 1141;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
						do {
							{
							{
							this.state = 1140;
							this.fsep();
							}
							}
							this.state = 1143;
							this._errHandler.sync(this);
							_la = this._input.LA(1);
						} while (_la===6 || _la===76);
						this.state = 1145;
						this.rfield();
						}
						}
					}
					this.state = 1151;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 156, this._ctx);
				}
				}
			}

			this.state = 1157;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			while (_la===6 || _la===76) {
				{
				{
				this.state = 1154;
				this.fsep();
				}
				}
				this.state = 1159;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
			}
			this.state = 1160;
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
			this.state = 1169;
			this._errHandler.sync(this);
			switch ( this._interp.adaptivePredict(this._input, 159, this._ctx) ) {
			case 1:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1162;
				this.match(VerumParser.T__20);
				this.state = 1163;
				this.expr();
				}
				break;
			case 2:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1164;
				this.ident();
				this.state = 1165;
				this.match(VerumParser.T__15);
				this.state = 1166;
				this.expr();
				}
				break;
			case 3:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1168;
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
			this.state = 1171;
			this.mpat();
			this.state = 1174;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===44) {
				{
				this.state = 1172;
				this.match(VerumParser.T__43);
				this.state = 1173;
				this.expr();
				}
			}

			this.state = 1176;
			this.match(VerumParser.T__50);
			this.state = 1177;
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
			this.state = 1230;
			this._errHandler.sync(this);
			switch (this._input.LA(1)) {
			case 11:
				this.enterOuterAlt(localctx, 1);
				{
				this.state = 1179;
				this.match(VerumParser.T__10);
				}
				break;
			case 72:
				this.enterOuterAlt(localctx, 2);
				{
				this.state = 1180;
				this.match(VerumParser.NUMBER);
				}
				break;
			case 67:
				this.enterOuterAlt(localctx, 3);
				{
				this.state = 1181;
				this.match(VerumParser.T__66);
				}
				break;
			case 68:
				this.enterOuterAlt(localctx, 4);
				{
				this.state = 1182;
				this.match(VerumParser.T__67);
				}
				break;
			case 5:
				this.enterOuterAlt(localctx, 5);
				{
				this.state = 1183;
				this.match(VerumParser.T__4);
				this.state = 1184;
				this.mpat();
				this.state = 1189;
				this._errHandler.sync(this);
				_la = this._input.LA(1);
				while (_la===6) {
					{
					{
					this.state = 1185;
					this.match(VerumParser.T__5);
					this.state = 1186;
					this.mpat();
					}
					}
					this.state = 1191;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
				}
				this.state = 1192;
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
				this.state = 1194;
				this.ident();
				this.state = 1228;
				this._errHandler.sync(this);
				switch (this._input.LA(1)) {
				case 5:
					{
					this.state = 1195;
					this.match(VerumParser.T__4);
					this.state = 1196;
					this.mpat();
					this.state = 1197;
					this.match(VerumParser.T__6);
					}
					break;
				case 12:
					{
					this.state = 1199;
					this.match(VerumParser.T__11);
					this.state = 1203;
					this._errHandler.sync(this);
					_alt = this._interp.adaptivePredict(this._input, 162, this._ctx);
					while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
						if (_alt === 1) {
							{
							{
							this.state = 1200;
							this.fsep();
							}
							}
						}
						this.state = 1205;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 162, this._ctx);
					}
					this.state = 1219;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					if ((((_la) & ~0x1F) === 0 && ((1 << _la) & 2516582416) !== 0) || ((((_la - 33)) & ~0x1F) === 0 && ((1 << (_la - 33)) & 258387) !== 0) || _la===70 || _la===75) {
						{
						this.state = 1206;
						this.fpat();
						this.state = 1216;
						this._errHandler.sync(this);
						_alt = this._interp.adaptivePredict(this._input, 164, this._ctx);
						while (_alt !== 2 && _alt !== ATN.INVALID_ALT_NUMBER) {
							if (_alt === 1) {
								{
								{
								this.state = 1208;
								this._errHandler.sync(this);
								_la = this._input.LA(1);
								do {
									{
									{
									this.state = 1207;
									this.fsep();
									}
									}
									this.state = 1210;
									this._errHandler.sync(this);
									_la = this._input.LA(1);
								} while (_la===6 || _la===76);
								this.state = 1212;
								this.fpat();
								}
								}
							}
							this.state = 1218;
							this._errHandler.sync(this);
							_alt = this._interp.adaptivePredict(this._input, 164, this._ctx);
						}
						}
					}

					this.state = 1224;
					this._errHandler.sync(this);
					_la = this._input.LA(1);
					while (_la===6 || _la===76) {
						{
						{
						this.state = 1221;
						this.fsep();
						}
						}
						this.state = 1226;
						this._errHandler.sync(this);
						_la = this._input.LA(1);
					}
					this.state = 1227;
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
			this.state = 1232;
			this.ident();
			this.state = 1235;
			this._errHandler.sync(this);
			_la = this._input.LA(1);
			if (_la===16) {
				{
				this.state = 1233;
				this.match(VerumParser.T__15);
				this.state = 1234;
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
			this.state = 1237;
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

	public static readonly _serializedATN: number[] = [4,1,78,1240,2,0,7,0,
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
	1,6,5,6,236,8,6,10,6,12,6,239,9,6,3,6,241,8,6,1,6,1,6,1,7,1,7,1,7,3,7,248,
	8,7,1,8,1,8,5,8,252,8,8,10,8,12,8,255,9,8,1,8,1,8,4,8,259,8,8,11,8,12,8,
	260,1,8,1,8,5,8,265,8,8,10,8,12,8,268,9,8,3,8,270,8,8,1,8,5,8,273,8,8,10,
	8,12,8,276,9,8,1,8,1,8,1,9,1,9,1,10,1,10,1,10,1,10,3,10,286,8,10,1,10,1,
	10,1,10,4,10,291,8,10,11,10,12,10,292,1,10,1,10,1,10,3,10,298,8,10,1,11,
	1,11,1,11,5,11,303,8,11,10,11,12,11,306,9,11,1,11,1,11,4,11,310,8,11,11,
	11,12,11,311,1,11,1,11,5,11,316,8,11,10,11,12,11,319,9,11,3,11,321,8,11,
	1,11,5,11,324,8,11,10,11,12,11,327,9,11,1,11,1,11,1,11,1,11,1,11,3,11,334,
	8,11,1,12,1,12,1,12,1,12,1,13,1,13,1,13,1,13,3,13,344,8,13,1,13,1,13,1,
	13,1,13,5,13,350,8,13,10,13,12,13,353,9,13,1,13,1,13,1,13,3,13,358,8,13,
	1,13,1,13,5,13,362,8,13,10,13,12,13,365,9,13,1,13,1,13,1,13,1,13,1,13,1,
	13,5,13,373,8,13,10,13,12,13,376,9,13,1,13,1,13,1,13,1,13,5,13,382,8,13,
	10,13,12,13,385,9,13,1,13,1,13,4,13,389,8,13,11,13,12,13,390,1,13,1,13,
	5,13,395,8,13,10,13,12,13,398,9,13,1,13,5,13,401,8,13,10,13,12,13,404,9,
	13,1,13,1,13,1,13,1,13,1,13,5,13,411,8,13,10,13,12,13,414,9,13,1,13,1,13,
	1,13,1,13,5,13,420,8,13,10,13,12,13,423,9,13,1,13,1,13,3,13,427,8,13,3,
	13,429,8,13,1,14,1,14,3,14,433,8,14,1,15,1,15,1,15,1,15,1,16,1,16,5,16,
	441,8,16,10,16,12,16,444,9,16,1,16,1,16,4,16,448,8,16,11,16,12,16,449,1,
	16,1,16,5,16,454,8,16,10,16,12,16,457,9,16,3,16,459,8,16,1,16,5,16,462,
	8,16,10,16,12,16,465,9,16,1,16,1,16,1,17,1,17,1,17,1,17,1,17,1,17,3,17,
	475,8,17,1,18,1,18,1,18,1,18,1,18,5,18,482,8,18,10,18,12,18,485,9,18,3,
	18,487,8,18,1,18,1,18,1,19,1,19,1,19,1,19,5,19,495,8,19,10,19,12,19,498,
	9,19,1,19,3,19,501,8,19,1,19,5,19,504,8,19,10,19,12,19,507,9,19,1,19,1,
	19,1,20,1,20,4,20,513,8,20,11,20,12,20,514,1,20,1,20,5,20,519,8,20,10,20,
	12,20,522,9,20,1,20,4,20,525,8,20,11,20,12,20,526,1,20,1,20,4,20,531,8,
	20,11,20,12,20,532,1,20,1,20,5,20,537,8,20,10,20,12,20,540,9,20,3,20,542,
	8,20,1,20,1,20,4,20,546,8,20,11,20,12,20,547,1,20,1,20,5,20,552,8,20,10,
	20,12,20,555,9,20,3,20,557,8,20,1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,
	1,21,1,21,1,21,1,21,1,21,1,21,1,21,1,21,5,21,575,8,21,10,21,12,21,578,9,
	21,1,21,1,21,4,21,582,8,21,11,21,12,21,583,1,21,1,21,5,21,588,8,21,10,21,
	12,21,591,9,21,3,21,593,8,21,1,21,5,21,596,8,21,10,21,12,21,599,9,21,1,
	21,1,21,1,21,1,21,1,21,1,21,1,21,3,21,608,8,21,1,22,1,22,1,22,1,22,1,22,
	1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,4,22,623,8,22,11,22,12,22,624,1,
	22,1,22,1,22,1,22,1,22,1,22,1,22,4,22,634,8,22,11,22,12,22,635,1,22,1,22,
	1,22,1,22,5,22,642,8,22,10,22,12,22,645,9,22,1,22,1,22,4,22,649,8,22,11,
	22,12,22,650,1,22,1,22,5,22,655,8,22,10,22,12,22,658,9,22,3,22,660,8,22,
	1,22,5,22,663,8,22,10,22,12,22,666,9,22,1,22,3,22,669,8,22,1,22,5,22,672,
	8,22,10,22,12,22,675,9,22,1,22,1,22,1,22,1,22,1,22,5,22,682,8,22,10,22,
	12,22,685,9,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,5,22,694,8,22,10,22,12,
	22,697,9,22,1,22,3,22,700,8,22,3,22,702,8,22,1,22,1,22,5,22,706,8,22,10,
	22,12,22,709,9,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,5,22,718,8,22,10,22,
	12,22,721,9,22,3,22,723,8,22,1,22,1,22,1,22,1,22,1,22,3,22,730,8,22,1,22,
	1,22,1,22,5,22,735,8,22,10,22,12,22,738,9,22,1,22,1,22,4,22,742,8,22,11,
	22,12,22,743,1,22,1,22,5,22,748,8,22,10,22,12,22,751,9,22,3,22,753,8,22,
	1,22,5,22,756,8,22,10,22,12,22,759,9,22,1,22,1,22,1,22,1,22,1,22,3,22,766,
	8,22,3,22,768,8,22,1,22,5,22,771,8,22,10,22,12,22,774,9,22,1,22,1,22,1,
	22,1,22,5,22,780,8,22,10,22,12,22,783,9,22,1,22,1,22,1,22,1,22,1,22,1,22,
	1,22,1,22,1,22,3,22,794,8,22,1,22,1,22,1,22,1,22,1,22,3,22,801,8,22,1,22,
	1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,1,22,3,22,817,
	8,22,1,23,1,23,1,23,1,23,1,23,1,23,3,23,825,8,23,3,23,827,8,23,1,24,1,24,
	3,24,831,8,24,1,24,1,24,3,24,835,8,24,1,24,1,24,1,24,1,24,1,24,3,24,842,
	8,24,3,24,844,8,24,1,25,1,25,1,25,1,25,1,26,1,26,1,26,1,26,1,26,1,26,1,
	26,1,26,1,26,5,26,859,8,26,10,26,12,26,862,9,26,3,26,864,8,26,1,26,1,26,
	1,27,1,27,1,27,1,27,5,27,872,8,27,10,27,12,27,875,9,27,1,28,1,28,1,28,1,
	28,1,28,5,28,882,8,28,10,28,12,28,885,9,28,3,28,887,8,28,1,28,3,28,890,
	8,28,1,29,1,29,1,29,1,29,1,29,1,29,1,29,5,29,899,8,29,10,29,12,29,902,9,
	29,3,29,904,8,29,1,29,1,29,1,29,1,29,1,29,1,29,1,29,3,29,913,8,29,1,29,
	1,29,1,29,3,29,918,8,29,1,29,1,29,1,29,1,29,3,29,924,8,29,1,29,1,29,1,29,
	1,29,3,29,930,8,29,3,29,932,8,29,1,30,1,30,1,30,1,30,1,30,1,30,1,30,1,30,
	3,30,942,8,30,1,31,1,31,1,31,1,31,1,31,3,31,949,8,31,1,31,3,31,952,8,31,
	1,32,1,32,3,32,956,8,32,1,33,1,33,1,33,5,33,961,8,33,10,33,12,33,964,9,
	33,1,34,1,34,1,34,5,34,969,8,34,10,34,12,34,972,9,34,1,35,1,35,1,35,5,35,
	977,8,35,10,35,12,35,980,9,35,1,36,1,36,1,36,3,36,985,8,36,1,37,1,37,1,
	37,3,37,990,8,37,1,38,1,38,1,38,5,38,995,8,38,10,38,12,38,998,9,38,1,39,
	1,39,1,39,5,39,1003,8,39,10,39,12,39,1006,9,39,1,40,1,40,5,40,1010,8,40,
	10,40,12,40,1013,9,40,1,41,1,41,1,41,1,41,1,41,1,41,1,41,3,41,1022,8,41,
	1,42,1,42,1,42,1,42,5,42,1028,8,42,10,42,12,42,1031,9,42,1,42,3,42,1034,
	8,42,3,42,1036,8,42,1,42,1,42,1,43,1,43,1,43,3,43,1043,8,43,1,44,1,44,1,
	44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,5,44,1055,8,44,10,44,12,44,1058,9,
	44,1,44,3,44,1061,8,44,1,44,1,44,1,44,1,44,1,44,1,44,5,44,1069,8,44,10,
	44,12,44,1072,9,44,1,44,3,44,1075,8,44,3,44,1077,8,44,1,44,1,44,1,44,1,
	44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,1,44,5,44,1093,8,44,10,
	44,12,44,1096,9,44,1,44,1,44,1,44,1,44,1,44,1,44,5,44,1104,8,44,10,44,12,
	44,1107,9,44,1,44,1,44,4,44,1111,8,44,11,44,12,44,1112,1,44,1,44,5,44,1117,
	8,44,10,44,12,44,1120,9,44,1,44,5,44,1123,8,44,10,44,12,44,1126,9,44,1,
	44,1,44,1,44,3,44,1131,8,44,1,45,1,45,5,45,1135,8,45,10,45,12,45,1138,9,
	45,1,45,1,45,4,45,1142,8,45,11,45,12,45,1143,1,45,1,45,5,45,1148,8,45,10,
	45,12,45,1151,9,45,3,45,1153,8,45,1,45,5,45,1156,8,45,10,45,12,45,1159,
	9,45,1,45,1,45,1,46,1,46,1,46,1,46,1,46,1,46,1,46,3,46,1170,8,46,1,47,1,
	47,1,47,3,47,1175,8,47,1,47,1,47,1,47,1,48,1,48,1,48,1,48,1,48,1,48,1,48,
	1,48,5,48,1188,8,48,10,48,12,48,1191,9,48,1,48,1,48,1,48,1,48,1,48,1,48,
	1,48,1,48,1,48,5,48,1202,8,48,10,48,12,48,1205,9,48,1,48,1,48,4,48,1209,
	8,48,11,48,12,48,1210,1,48,1,48,5,48,1215,8,48,10,48,12,48,1218,9,48,3,
	48,1220,8,48,1,48,5,48,1223,8,48,10,48,12,48,1226,9,48,1,48,3,48,1229,8,
	48,3,48,1231,8,48,1,49,1,49,1,49,3,49,1236,8,49,1,50,1,50,1,50,0,0,51,0,
	2,4,6,8,10,12,14,16,18,20,22,24,26,28,30,32,34,36,38,40,42,44,46,48,50,
	52,54,56,58,60,62,64,66,68,70,72,74,76,78,80,82,84,86,88,90,92,94,96,98,
	100,0,6,2,0,2,2,76,76,2,0,6,6,76,76,1,0,56,61,1,0,62,63,1,0,64,66,11,0,
	4,4,25,26,28,28,31,31,33,34,37,37,39,39,41,41,45,50,70,70,75,75,1405,0,
	105,1,0,0,0,2,130,1,0,0,0,4,167,1,0,0,0,6,169,1,0,0,0,8,217,1,0,0,0,10,
	219,1,0,0,0,12,231,1,0,0,0,14,244,1,0,0,0,16,249,1,0,0,0,18,279,1,0,0,0,
	20,281,1,0,0,0,22,299,1,0,0,0,24,335,1,0,0,0,26,428,1,0,0,0,28,432,1,0,
	0,0,30,434,1,0,0,0,32,438,1,0,0,0,34,474,1,0,0,0,36,476,1,0,0,0,38,490,
	1,0,0,0,40,556,1,0,0,0,42,607,1,0,0,0,44,816,1,0,0,0,46,818,1,0,0,0,48,
	830,1,0,0,0,50,845,1,0,0,0,52,849,1,0,0,0,54,867,1,0,0,0,56,889,1,0,0,0,
	58,931,1,0,0,0,60,933,1,0,0,0,62,951,1,0,0,0,64,955,1,0,0,0,66,957,1,0,
	0,0,68,965,1,0,0,0,70,973,1,0,0,0,72,984,1,0,0,0,74,986,1,0,0,0,76,991,
	1,0,0,0,78,999,1,0,0,0,80,1007,1,0,0,0,82,1021,1,0,0,0,84,1023,1,0,0,0,
	86,1042,1,0,0,0,88,1130,1,0,0,0,90,1132,1,0,0,0,92,1169,1,0,0,0,94,1171,
	1,0,0,0,96,1230,1,0,0,0,98,1232,1,0,0,0,100,1237,1,0,0,0,102,104,3,2,1,
	0,103,102,1,0,0,0,104,107,1,0,0,0,105,103,1,0,0,0,105,106,1,0,0,0,106,108,
	1,0,0,0,107,105,1,0,0,0,108,109,5,1,0,0,109,119,5,71,0,0,110,112,3,2,1,
	0,111,110,1,0,0,0,112,113,1,0,0,0,113,111,1,0,0,0,113,114,1,0,0,0,114,115,
	1,0,0,0,115,116,3,4,2,0,116,118,1,0,0,0,117,111,1,0,0,0,118,121,1,0,0,0,
	119,117,1,0,0,0,119,120,1,0,0,0,120,125,1,0,0,0,121,119,1,0,0,0,122,124,
	3,2,1,0,123,122,1,0,0,0,124,127,1,0,0,0,125,123,1,0,0,0,125,126,1,0,0,0,
	126,128,1,0,0,0,127,125,1,0,0,0,128,129,5,0,0,1,129,1,1,0,0,0,130,131,7,
	0,0,0,131,3,1,0,0,0,132,133,5,3,0,0,133,147,5,74,0,0,134,135,5,4,0,0,135,
	148,3,100,50,0,136,137,5,5,0,0,137,142,3,100,50,0,138,139,5,6,0,0,139,141,
	3,100,50,0,140,138,1,0,0,0,141,144,1,0,0,0,142,140,1,0,0,0,142,143,1,0,
	0,0,143,145,1,0,0,0,144,142,1,0,0,0,145,146,5,7,0,0,146,148,1,0,0,0,147,
	134,1,0,0,0,147,136,1,0,0,0,148,168,1,0,0,0,149,151,5,8,0,0,150,149,1,0,
	0,0,150,151,1,0,0,0,151,152,1,0,0,0,152,168,3,6,3,0,153,155,5,8,0,0,154,
	153,1,0,0,0,154,155,1,0,0,0,155,156,1,0,0,0,156,168,3,10,5,0,157,159,5,
	8,0,0,158,157,1,0,0,0,158,159,1,0,0,0,159,160,1,0,0,0,160,168,3,20,10,0,
	161,163,5,8,0,0,162,161,1,0,0,0,162,163,1,0,0,0,163,164,1,0,0,0,164,168,
	3,30,15,0,165,168,3,38,19,0,166,168,3,62,31,0,167,132,1,0,0,0,167,150,1,
	0,0,0,167,154,1,0,0,0,167,158,1,0,0,0,167,162,1,0,0,0,167,165,1,0,0,0,167,
	166,1,0,0,0,168,5,1,0,0,0,169,170,5,9,0,0,170,171,3,8,4,0,171,172,5,10,
	0,0,172,173,3,62,31,0,173,7,1,0,0,0,174,218,3,100,50,0,175,218,5,11,0,0,
	176,185,5,5,0,0,177,182,3,8,4,0,178,179,5,6,0,0,179,181,3,8,4,0,180,178,
	1,0,0,0,181,184,1,0,0,0,182,180,1,0,0,0,182,183,1,0,0,0,183,186,1,0,0,0,
	184,182,1,0,0,0,185,177,1,0,0,0,185,186,1,0,0,0,186,187,1,0,0,0,187,218,
	5,7,0,0,188,192,5,12,0,0,189,191,3,18,9,0,190,189,1,0,0,0,191,194,1,0,0,
	0,192,190,1,0,0,0,192,193,1,0,0,0,193,208,1,0,0,0,194,192,1,0,0,0,195,205,
	3,100,50,0,196,198,3,18,9,0,197,196,1,0,0,0,198,199,1,0,0,0,199,197,1,0,
	0,0,199,200,1,0,0,0,200,201,1,0,0,0,201,202,3,100,50,0,202,204,1,0,0,0,
	203,197,1,0,0,0,204,207,1,0,0,0,205,203,1,0,0,0,205,206,1,0,0,0,206,209,
	1,0,0,0,207,205,1,0,0,0,208,195,1,0,0,0,208,209,1,0,0,0,209,213,1,0,0,0,
	210,212,3,18,9,0,211,210,1,0,0,0,212,215,1,0,0,0,213,211,1,0,0,0,213,214,
	1,0,0,0,214,216,1,0,0,0,215,213,1,0,0,0,216,218,5,13,0,0,217,174,1,0,0,
	0,217,175,1,0,0,0,217,176,1,0,0,0,217,188,1,0,0,0,218,9,1,0,0,0,219,220,
	5,14,0,0,220,221,3,100,50,0,221,224,3,12,6,0,222,223,5,15,0,0,223,225,3,
	26,13,0,224,222,1,0,0,0,224,225,1,0,0,0,225,229,1,0,0,0,226,227,5,10,0,
	0,227,230,3,62,31,0,228,230,3,16,8,0,229,226,1,0,0,0,229,228,1,0,0,0,230,
	11,1,0,0,0,231,240,5,5,0,0,232,237,3,14,7,0,233,234,5,6,0,0,234,236,3,14,
	7,0,235,233,1,0,0,0,236,239,1,0,0,0,237,235,1,0,0,0,237,238,1,0,0,0,238,
	241,1,0,0,0,239,237,1,0,0,0,240,232,1,0,0,0,240,241,1,0,0,0,241,242,1,0,
	0,0,242,243,5,7,0,0,243,13,1,0,0,0,244,247,3,100,50,0,245,246,5,16,0,0,
	246,248,3,26,13,0,247,245,1,0,0,0,247,248,1,0,0,0,248,15,1,0,0,0,249,253,
	5,12,0,0,250,252,3,2,1,0,251,250,1,0,0,0,252,255,1,0,0,0,253,251,1,0,0,
	0,253,254,1,0,0,0,254,269,1,0,0,0,255,253,1,0,0,0,256,266,3,44,22,0,257,
	259,3,2,1,0,258,257,1,0,0,0,259,260,1,0,0,0,260,258,1,0,0,0,260,261,1,0,
	0,0,261,262,1,0,0,0,262,263,3,44,22,0,263,265,1,0,0,0,264,258,1,0,0,0,265,
	268,1,0,0,0,266,264,1,0,0,0,266,267,1,0,0,0,267,270,1,0,0,0,268,266,1,0,
	0,0,269,256,1,0,0,0,269,270,1,0,0,0,270,274,1,0,0,0,271,273,3,2,1,0,272,
	271,1,0,0,0,273,276,1,0,0,0,274,272,1,0,0,0,274,275,1,0,0,0,275,277,1,0,
	0,0,276,274,1,0,0,0,277,278,5,13,0,0,278,17,1,0,0,0,279,280,7,1,0,0,280,
	19,1,0,0,0,281,282,5,17,0,0,282,283,3,100,50,0,283,297,5,10,0,0,284,286,
	5,18,0,0,285,284,1,0,0,0,285,286,1,0,0,0,286,287,1,0,0,0,287,290,3,22,11,
	0,288,289,5,18,0,0,289,291,3,22,11,0,290,288,1,0,0,0,291,292,1,0,0,0,292,
	290,1,0,0,0,292,293,1,0,0,0,293,298,1,0,0,0,294,295,5,18,0,0,295,298,3,
	22,11,0,296,298,3,26,13,0,297,285,1,0,0,0,297,294,1,0,0,0,297,296,1,0,0,
	0,298,21,1,0,0,0,299,333,3,100,50,0,300,304,5,12,0,0,301,303,3,18,9,0,302,
	301,1,0,0,0,303,306,1,0,0,0,304,302,1,0,0,0,304,305,1,0,0,0,305,320,1,0,
	0,0,306,304,1,0,0,0,307,317,3,24,12,0,308,310,3,18,9,0,309,308,1,0,0,0,
	310,311,1,0,0,0,311,309,1,0,0,0,311,312,1,0,0,0,312,313,1,0,0,0,313,314,
	3,24,12,0,314,316,1,0,0,0,315,309,1,0,0,0,316,319,1,0,0,0,317,315,1,0,0,
	0,317,318,1,0,0,0,318,321,1,0,0,0,319,317,1,0,0,0,320,307,1,0,0,0,320,321,
	1,0,0,0,321,325,1,0,0,0,322,324,3,18,9,0,323,322,1,0,0,0,324,327,1,0,0,
	0,325,323,1,0,0,0,325,326,1,0,0,0,326,328,1,0,0,0,327,325,1,0,0,0,328,334,
	5,13,0,0,329,330,5,5,0,0,330,331,3,26,13,0,331,332,5,7,0,0,332,334,1,0,
	0,0,333,300,1,0,0,0,333,329,1,0,0,0,333,334,1,0,0,0,334,23,1,0,0,0,335,
	336,3,100,50,0,336,337,5,16,0,0,337,338,3,26,13,0,338,25,1,0,0,0,339,340,
	5,5,0,0,340,343,5,7,0,0,341,342,5,15,0,0,342,344,3,26,13,0,343,341,1,0,
	0,0,343,344,1,0,0,0,344,429,1,0,0,0,345,346,5,5,0,0,346,351,3,26,13,0,347,
	348,5,6,0,0,348,350,3,26,13,0,349,347,1,0,0,0,350,353,1,0,0,0,351,349,1,
	0,0,0,351,352,1,0,0,0,352,354,1,0,0,0,353,351,1,0,0,0,354,357,5,7,0,0,355,
	356,5,15,0,0,356,358,3,26,13,0,357,355,1,0,0,0,357,358,1,0,0,0,358,429,
	1,0,0,0,359,363,5,12,0,0,360,362,5,76,0,0,361,360,1,0,0,0,362,365,1,0,0,
	0,363,361,1,0,0,0,363,364,1,0,0,0,364,366,1,0,0,0,365,363,1,0,0,0,366,367,
	3,100,50,0,367,368,5,16,0,0,368,369,3,26,13,0,369,370,5,18,0,0,370,374,
	3,62,31,0,371,373,5,76,0,0,372,371,1,0,0,0,373,376,1,0,0,0,374,372,1,0,
	0,0,374,375,1,0,0,0,375,377,1,0,0,0,376,374,1,0,0,0,377,378,5,13,0,0,378,
	429,1,0,0,0,379,383,5,12,0,0,380,382,3,18,9,0,381,380,1,0,0,0,382,385,1,
	0,0,0,383,381,1,0,0,0,383,384,1,0,0,0,384,386,1,0,0,0,385,383,1,0,0,0,386,
	396,3,24,12,0,387,389,3,18,9,0,388,387,1,0,0,0,389,390,1,0,0,0,390,388,
	1,0,0,0,390,391,1,0,0,0,391,392,1,0,0,0,392,393,3,24,12,0,393,395,1,0,0,
	0,394,388,1,0,0,0,395,398,1,0,0,0,396,394,1,0,0,0,396,397,1,0,0,0,397,402,
	1,0,0,0,398,396,1,0,0,0,399,401,3,18,9,0,400,399,1,0,0,0,401,404,1,0,0,
	0,402,400,1,0,0,0,402,403,1,0,0,0,403,405,1,0,0,0,404,402,1,0,0,0,405,406,
	5,13,0,0,406,429,1,0,0,0,407,412,3,100,50,0,408,409,5,19,0,0,409,411,3,
	100,50,0,410,408,1,0,0,0,411,414,1,0,0,0,412,410,1,0,0,0,412,413,1,0,0,
	0,413,426,1,0,0,0,414,412,1,0,0,0,415,416,5,5,0,0,416,421,3,28,14,0,417,
	418,5,6,0,0,418,420,3,28,14,0,419,417,1,0,0,0,420,423,1,0,0,0,421,419,1,
	0,0,0,421,422,1,0,0,0,422,424,1,0,0,0,423,421,1,0,0,0,424,425,5,7,0,0,425,
	427,1,0,0,0,426,415,1,0,0,0,426,427,1,0,0,0,427,429,1,0,0,0,428,339,1,0,
	0,0,428,345,1,0,0,0,428,359,1,0,0,0,428,379,1,0,0,0,428,407,1,0,0,0,429,
	27,1,0,0,0,430,433,5,72,0,0,431,433,3,26,13,0,432,430,1,0,0,0,432,431,1,
	0,0,0,433,29,1,0,0,0,434,435,5,20,0,0,435,436,3,100,50,0,436,437,3,32,16,
	0,437,31,1,0,0,0,438,442,5,12,0,0,439,441,3,18,9,0,440,439,1,0,0,0,441,
	444,1,0,0,0,442,440,1,0,0,0,442,443,1,0,0,0,443,458,1,0,0,0,444,442,1,0,
	0,0,445,455,3,34,17,0,446,448,3,18,9,0,447,446,1,0,0,0,448,449,1,0,0,0,
	449,447,1,0,0,0,449,450,1,0,0,0,450,451,1,0,0,0,451,452,3,34,17,0,452,454,
	1,0,0,0,453,447,1,0,0,0,454,457,1,0,0,0,455,453,1,0,0,0,455,456,1,0,0,0,
	456,459,1,0,0,0,457,455,1,0,0,0,458,445,1,0,0,0,458,459,1,0,0,0,459,463,
	1,0,0,0,460,462,3,18,9,0,461,460,1,0,0,0,462,465,1,0,0,0,463,461,1,0,0,
	0,463,464,1,0,0,0,464,466,1,0,0,0,465,463,1,0,0,0,466,467,5,13,0,0,467,
	33,1,0,0,0,468,469,5,21,0,0,469,475,3,62,31,0,470,471,3,100,50,0,471,472,
	5,16,0,0,472,473,3,26,13,0,473,475,1,0,0,0,474,468,1,0,0,0,474,470,1,0,
	0,0,475,35,1,0,0,0,476,477,3,100,50,0,477,486,5,5,0,0,478,483,3,26,13,0,
	479,480,5,6,0,0,480,482,3,26,13,0,481,479,1,0,0,0,482,485,1,0,0,0,483,481,
	1,0,0,0,483,484,1,0,0,0,484,487,1,0,0,0,485,483,1,0,0,0,486,478,1,0,0,0,
	486,487,1,0,0,0,487,488,1,0,0,0,488,489,5,7,0,0,489,37,1,0,0,0,490,491,
	5,22,0,0,491,492,3,100,50,0,492,496,5,12,0,0,493,495,3,2,1,0,494,493,1,
	0,0,0,495,498,1,0,0,0,496,494,1,0,0,0,496,497,1,0,0,0,497,500,1,0,0,0,498,
	496,1,0,0,0,499,501,3,40,20,0,500,499,1,0,0,0,500,501,1,0,0,0,501,505,1,
	0,0,0,502,504,3,2,1,0,503,502,1,0,0,0,504,507,1,0,0,0,505,503,1,0,0,0,505,
	506,1,0,0,0,506,508,1,0,0,0,507,505,1,0,0,0,508,509,5,13,0,0,509,39,1,0,
	0,0,510,520,3,42,21,0,511,513,3,2,1,0,512,511,1,0,0,0,513,514,1,0,0,0,514,
	512,1,0,0,0,514,515,1,0,0,0,515,516,1,0,0,0,516,517,3,42,21,0,517,519,1,
	0,0,0,518,512,1,0,0,0,519,522,1,0,0,0,520,518,1,0,0,0,520,521,1,0,0,0,521,
	541,1,0,0,0,522,520,1,0,0,0,523,525,3,2,1,0,524,523,1,0,0,0,525,526,1,0,
	0,0,526,524,1,0,0,0,526,527,1,0,0,0,527,528,1,0,0,0,528,538,3,44,22,0,529,
	531,3,2,1,0,530,529,1,0,0,0,531,532,1,0,0,0,532,530,1,0,0,0,532,533,1,0,
	0,0,533,534,1,0,0,0,534,535,3,44,22,0,535,537,1,0,0,0,536,530,1,0,0,0,537,
	540,1,0,0,0,538,536,1,0,0,0,538,539,1,0,0,0,539,542,1,0,0,0,540,538,1,0,
	0,0,541,524,1,0,0,0,541,542,1,0,0,0,542,557,1,0,0,0,543,553,3,44,22,0,544,
	546,3,2,1,0,545,544,1,0,0,0,546,547,1,0,0,0,547,545,1,0,0,0,547,548,1,0,
	0,0,548,549,1,0,0,0,549,550,3,44,22,0,550,552,1,0,0,0,551,545,1,0,0,0,552,
	555,1,0,0,0,553,551,1,0,0,0,553,554,1,0,0,0,554,557,1,0,0,0,555,553,1,0,
	0,0,556,510,1,0,0,0,556,543,1,0,0,0,557,41,1,0,0,0,558,559,5,23,0,0,559,
	560,3,100,50,0,560,561,3,32,16,0,561,608,1,0,0,0,562,563,5,24,0,0,563,564,
	3,100,50,0,564,565,3,32,16,0,565,608,1,0,0,0,566,567,5,25,0,0,567,568,3,
	100,50,0,568,569,3,32,16,0,569,608,1,0,0,0,570,571,5,26,0,0,571,572,3,100,
	50,0,572,576,5,12,0,0,573,575,3,18,9,0,574,573,1,0,0,0,575,578,1,0,0,0,
	576,574,1,0,0,0,576,577,1,0,0,0,577,592,1,0,0,0,578,576,1,0,0,0,579,589,
	3,36,18,0,580,582,3,18,9,0,581,580,1,0,0,0,582,583,1,0,0,0,583,581,1,0,
	0,0,583,584,1,0,0,0,584,585,1,0,0,0,585,586,3,36,18,0,586,588,1,0,0,0,587,
	581,1,0,0,0,588,591,1,0,0,0,589,587,1,0,0,0,589,590,1,0,0,0,590,593,1,0,
	0,0,591,589,1,0,0,0,592,579,1,0,0,0,592,593,1,0,0,0,593,597,1,0,0,0,594,
	596,3,18,9,0,595,594,1,0,0,0,596,599,1,0,0,0,597,595,1,0,0,0,597,598,1,
	0,0,0,598,600,1,0,0,0,599,597,1,0,0,0,600,601,5,13,0,0,601,608,1,0,0,0,
	602,603,5,70,0,0,603,604,5,5,0,0,604,605,3,62,31,0,605,606,5,7,0,0,606,
	608,1,0,0,0,607,558,1,0,0,0,607,562,1,0,0,0,607,566,1,0,0,0,607,570,1,0,
	0,0,607,602,1,0,0,0,608,43,1,0,0,0,609,817,3,6,3,0,610,817,3,10,5,0,611,
	817,3,46,23,0,612,613,5,27,0,0,613,614,3,62,31,0,614,615,5,28,0,0,615,616,
	3,62,31,0,616,817,1,0,0,0,617,618,5,29,0,0,618,817,3,62,31,0,619,620,5,
	30,0,0,620,622,3,52,26,0,621,623,3,54,27,0,622,621,1,0,0,0,623,624,1,0,
	0,0,624,622,1,0,0,0,624,625,1,0,0,0,625,626,1,0,0,0,626,627,5,31,0,0,627,
	628,3,62,31,0,628,629,3,16,8,0,629,817,1,0,0,0,630,631,5,32,0,0,631,633,
	3,52,26,0,632,634,3,54,27,0,633,632,1,0,0,0,634,635,1,0,0,0,635,633,1,0,
	0,0,635,636,1,0,0,0,636,637,1,0,0,0,637,638,5,31,0,0,638,639,3,62,31,0,
	639,643,5,12,0,0,640,642,3,2,1,0,641,640,1,0,0,0,642,645,1,0,0,0,643,641,
	1,0,0,0,643,644,1,0,0,0,644,659,1,0,0,0,645,643,1,0,0,0,646,656,3,58,29,
	0,647,649,3,2,1,0,648,647,1,0,0,0,649,650,1,0,0,0,650,648,1,0,0,0,650,651,
	1,0,0,0,651,652,1,0,0,0,652,653,3,58,29,0,653,655,1,0,0,0,654,648,1,0,0,
	0,655,658,1,0,0,0,656,654,1,0,0,0,656,657,1,0,0,0,657,660,1,0,0,0,658,656,
	1,0,0,0,659,646,1,0,0,0,659,660,1,0,0,0,660,664,1,0,0,0,661,663,3,2,1,0,
	662,661,1,0,0,0,663,666,1,0,0,0,664,662,1,0,0,0,664,665,1,0,0,0,665,668,
	1,0,0,0,666,664,1,0,0,0,667,669,3,60,30,0,668,667,1,0,0,0,668,669,1,0,0,
	0,669,673,1,0,0,0,670,672,3,2,1,0,671,670,1,0,0,0,672,675,1,0,0,0,673,671,
	1,0,0,0,673,674,1,0,0,0,674,676,1,0,0,0,675,673,1,0,0,0,676,677,5,13,0,
	0,677,817,1,0,0,0,678,679,5,33,0,0,679,683,3,100,50,0,680,682,3,82,41,0,
	681,680,1,0,0,0,682,685,1,0,0,0,683,681,1,0,0,0,683,684,1,0,0,0,684,686,
	1,0,0,0,685,683,1,0,0,0,686,687,3,16,8,0,687,817,1,0,0,0,688,689,5,34,0,
	0,689,701,5,35,0,0,690,695,3,86,43,0,691,692,5,6,0,0,692,694,3,86,43,0,
	693,691,1,0,0,0,694,697,1,0,0,0,695,693,1,0,0,0,695,696,1,0,0,0,696,699,
	1,0,0,0,697,695,1,0,0,0,698,700,5,6,0,0,699,698,1,0,0,0,699,700,1,0,0,0,
	700,702,1,0,0,0,701,690,1,0,0,0,701,702,1,0,0,0,702,703,1,0,0,0,703,707,
	5,36,0,0,704,706,3,82,41,0,705,704,1,0,0,0,706,709,1,0,0,0,707,705,1,0,
	0,0,707,708,1,0,0,0,708,710,1,0,0,0,709,707,1,0,0,0,710,817,3,16,8,0,711,
	712,5,37,0,0,712,713,3,50,25,0,713,722,5,5,0,0,714,719,3,100,50,0,715,716,
	5,6,0,0,716,718,3,100,50,0,717,715,1,0,0,0,718,721,1,0,0,0,719,717,1,0,
	0,0,719,720,1,0,0,0,720,723,1,0,0,0,721,719,1,0,0,0,722,714,1,0,0,0,722,
	723,1,0,0,0,723,724,1,0,0,0,724,725,5,7,0,0,725,726,3,48,24,0,726,727,5,
	4,0,0,727,729,3,100,50,0,728,730,3,16,8,0,729,728,1,0,0,0,729,730,1,0,0,
	0,730,817,1,0,0,0,731,732,5,38,0,0,732,736,5,12,0,0,733,735,3,2,1,0,734,
	733,1,0,0,0,735,738,1,0,0,0,736,734,1,0,0,0,736,737,1,0,0,0,737,752,1,0,
	0,0,738,736,1,0,0,0,739,749,3,58,29,0,740,742,3,2,1,0,741,740,1,0,0,0,742,
	743,1,0,0,0,743,741,1,0,0,0,743,744,1,0,0,0,744,745,1,0,0,0,745,746,3,58,
	29,0,746,748,1,0,0,0,747,741,1,0,0,0,748,751,1,0,0,0,749,747,1,0,0,0,749,
	750,1,0,0,0,750,753,1,0,0,0,751,749,1,0,0,0,752,739,1,0,0,0,752,753,1,0,
	0,0,753,757,1,0,0,0,754,756,3,2,1,0,755,754,1,0,0,0,756,759,1,0,0,0,757,
	755,1,0,0,0,757,758,1,0,0,0,758,767,1,0,0,0,759,757,1,0,0,0,760,761,5,39,
	0,0,761,762,3,62,31,0,762,765,5,40,0,0,763,766,3,16,8,0,764,766,3,62,31,
	0,765,763,1,0,0,0,765,764,1,0,0,0,766,768,1,0,0,0,767,760,1,0,0,0,767,768,
	1,0,0,0,768,772,1,0,0,0,769,771,3,2,1,0,770,769,1,0,0,0,771,774,1,0,0,0,
	772,770,1,0,0,0,772,773,1,0,0,0,773,775,1,0,0,0,774,772,1,0,0,0,775,817,
	5,13,0,0,776,777,5,41,0,0,777,781,3,100,50,0,778,780,3,82,41,0,779,778,
	1,0,0,0,780,783,1,0,0,0,781,779,1,0,0,0,781,782,1,0,0,0,782,784,1,0,0,0,
	783,781,1,0,0,0,784,785,5,35,0,0,785,786,3,62,31,0,786,787,5,36,0,0,787,
	817,1,0,0,0,788,789,3,62,31,0,789,790,5,42,0,0,790,791,3,56,28,0,791,793,
	3,48,24,0,792,794,3,16,8,0,793,792,1,0,0,0,793,794,1,0,0,0,794,817,1,0,
	0,0,795,796,3,62,31,0,796,797,5,43,0,0,797,798,3,62,31,0,798,800,3,48,24,
	0,799,801,3,16,8,0,800,799,1,0,0,0,800,801,1,0,0,0,801,817,1,0,0,0,802,
	803,3,80,40,0,803,804,5,35,0,0,804,805,3,62,31,0,805,806,5,36,0,0,806,807,
	5,10,0,0,807,808,3,62,31,0,808,817,1,0,0,0,809,810,3,80,40,0,810,811,5,
	19,0,0,811,812,3,100,50,0,812,813,5,10,0,0,813,814,3,62,31,0,814,817,1,
	0,0,0,815,817,3,62,31,0,816,609,1,0,0,0,816,610,1,0,0,0,816,611,1,0,0,0,
	816,612,1,0,0,0,816,617,1,0,0,0,816,619,1,0,0,0,816,630,1,0,0,0,816,678,
	1,0,0,0,816,688,1,0,0,0,816,711,1,0,0,0,816,731,1,0,0,0,816,776,1,0,0,0,
	816,788,1,0,0,0,816,795,1,0,0,0,816,802,1,0,0,0,816,809,1,0,0,0,816,815,
	1,0,0,0,817,45,1,0,0,0,818,819,5,44,0,0,819,820,3,62,31,0,820,826,3,16,
	8,0,821,824,5,40,0,0,822,825,3,46,23,0,823,825,3,16,8,0,824,822,1,0,0,0,
	824,823,1,0,0,0,825,827,1,0,0,0,826,821,1,0,0,0,826,827,1,0,0,0,827,47,
	1,0,0,0,828,829,5,45,0,0,829,831,3,16,8,0,830,828,1,0,0,0,830,831,1,0,0,
	0,831,834,1,0,0,0,832,833,5,46,0,0,833,835,3,62,31,0,834,832,1,0,0,0,834,
	835,1,0,0,0,835,843,1,0,0,0,836,837,5,39,0,0,837,838,3,62,31,0,838,841,
	5,40,0,0,839,842,3,16,8,0,840,842,3,62,31,0,841,839,1,0,0,0,841,840,1,0,
	0,0,842,844,1,0,0,0,843,836,1,0,0,0,843,844,1,0,0,0,844,49,1,0,0,0,845,
	846,3,100,50,0,846,847,5,19,0,0,847,848,3,100,50,0,848,51,1,0,0,0,849,863,
	5,5,0,0,850,851,3,100,50,0,851,852,5,10,0,0,852,860,3,62,31,0,853,854,5,
	6,0,0,854,855,3,100,50,0,855,856,5,10,0,0,856,857,3,62,31,0,857,859,1,0,
	0,0,858,853,1,0,0,0,859,862,1,0,0,0,860,858,1,0,0,0,860,861,1,0,0,0,861,
	864,1,0,0,0,862,860,1,0,0,0,863,850,1,0,0,0,863,864,1,0,0,0,864,865,1,0,
	0,0,865,866,5,7,0,0,866,53,1,0,0,0,867,868,5,47,0,0,868,873,3,62,31,0,869,
	870,5,6,0,0,870,872,3,62,31,0,871,869,1,0,0,0,872,875,1,0,0,0,873,871,1,
	0,0,0,873,874,1,0,0,0,874,55,1,0,0,0,875,873,1,0,0,0,876,890,3,100,50,0,
	877,886,5,5,0,0,878,883,3,100,50,0,879,880,5,6,0,0,880,882,3,100,50,0,881,
	879,1,0,0,0,882,885,1,0,0,0,883,881,1,0,0,0,883,884,1,0,0,0,884,887,1,0,
	0,0,885,883,1,0,0,0,886,878,1,0,0,0,886,887,1,0,0,0,887,888,1,0,0,0,888,
	890,5,7,0,0,889,876,1,0,0,0,889,877,1,0,0,0,890,57,1,0,0,0,891,892,5,48,
	0,0,892,893,5,24,0,0,893,894,3,50,25,0,894,903,5,5,0,0,895,900,3,100,50,
	0,896,897,5,6,0,0,897,899,3,100,50,0,898,896,1,0,0,0,899,902,1,0,0,0,900,
	898,1,0,0,0,900,901,1,0,0,0,901,904,1,0,0,0,902,900,1,0,0,0,903,895,1,0,
	0,0,903,904,1,0,0,0,904,905,1,0,0,0,905,906,5,7,0,0,906,907,3,48,24,0,907,
	908,5,4,0,0,908,909,3,100,50,0,909,912,3,16,8,0,910,911,5,49,0,0,911,913,
	3,16,8,0,912,910,1,0,0,0,912,913,1,0,0,0,913,932,1,0,0,0,914,915,5,48,0,
	0,915,917,3,62,31,0,916,918,3,16,8,0,917,916,1,0,0,0,917,918,1,0,0,0,918,
	919,1,0,0,0,919,920,5,42,0,0,920,923,3,56,28,0,921,922,5,50,0,0,922,924,
	3,62,31,0,923,921,1,0,0,0,923,924,1,0,0,0,924,925,1,0,0,0,925,926,3,48,
	24,0,926,929,3,16,8,0,927,928,5,49,0,0,928,930,3,16,8,0,929,927,1,0,0,0,
	929,930,1,0,0,0,930,932,1,0,0,0,931,891,1,0,0,0,931,914,1,0,0,0,932,59,
	1,0,0,0,933,934,5,39,0,0,934,935,3,62,31,0,935,936,5,40,0,0,936,937,3,62,
	31,0,937,938,5,42,0,0,938,939,5,5,0,0,939,941,5,7,0,0,940,942,3,16,8,0,
	941,940,1,0,0,0,941,942,1,0,0,0,942,61,1,0,0,0,943,944,5,14,0,0,944,948,
	3,12,6,0,945,949,3,16,8,0,946,947,5,51,0,0,947,949,3,64,32,0,948,945,1,
	0,0,0,948,946,1,0,0,0,949,952,1,0,0,0,950,952,3,66,33,0,951,943,1,0,0,0,
	951,950,1,0,0,0,952,63,1,0,0,0,953,956,3,16,8,0,954,956,3,62,31,0,955,953,
	1,0,0,0,955,954,1,0,0,0,956,65,1,0,0,0,957,962,3,68,34,0,958,959,5,52,0,
	0,959,961,3,68,34,0,960,958,1,0,0,0,961,964,1,0,0,0,962,960,1,0,0,0,962,
	963,1,0,0,0,963,67,1,0,0,0,964,962,1,0,0,0,965,970,3,70,35,0,966,967,5,
	53,0,0,967,969,3,70,35,0,968,966,1,0,0,0,969,972,1,0,0,0,970,968,1,0,0,
	0,970,971,1,0,0,0,971,69,1,0,0,0,972,970,1,0,0,0,973,978,3,72,36,0,974,
	975,5,54,0,0,975,977,3,72,36,0,976,974,1,0,0,0,977,980,1,0,0,0,978,976,
	1,0,0,0,978,979,1,0,0,0,979,71,1,0,0,0,980,978,1,0,0,0,981,982,5,55,0,0,
	982,985,3,72,36,0,983,985,3,74,37,0,984,981,1,0,0,0,984,983,1,0,0,0,985,
	73,1,0,0,0,986,989,3,76,38,0,987,988,7,2,0,0,988,990,3,76,38,0,989,987,
	1,0,0,0,989,990,1,0,0,0,990,75,1,0,0,0,991,996,3,78,39,0,992,993,7,3,0,
	0,993,995,3,78,39,0,994,992,1,0,0,0,995,998,1,0,0,0,996,994,1,0,0,0,996,
	997,1,0,0,0,997,77,1,0,0,0,998,996,1,0,0,0,999,1004,3,80,40,0,1000,1001,
	7,4,0,0,1001,1003,3,80,40,0,1002,1000,1,0,0,0,1003,1006,1,0,0,0,1004,1002,
	1,0,0,0,1004,1005,1,0,0,0,1005,79,1,0,0,0,1006,1004,1,0,0,0,1007,1011,3,
	88,44,0,1008,1010,3,82,41,0,1009,1008,1,0,0,0,1010,1013,1,0,0,0,1011,1009,
	1,0,0,0,1011,1012,1,0,0,0,1012,81,1,0,0,0,1013,1011,1,0,0,0,1014,1015,5,
	19,0,0,1015,1022,3,100,50,0,1016,1022,3,84,42,0,1017,1018,5,35,0,0,1018,
	1019,3,62,31,0,1019,1020,5,36,0,0,1020,1022,1,0,0,0,1021,1014,1,0,0,0,1021,
	1016,1,0,0,0,1021,1017,1,0,0,0,1022,83,1,0,0,0,1023,1035,5,5,0,0,1024,1029,
	3,86,43,0,1025,1026,5,6,0,0,1026,1028,3,86,43,0,1027,1025,1,0,0,0,1028,
	1031,1,0,0,0,1029,1027,1,0,0,0,1029,1030,1,0,0,0,1030,1033,1,0,0,0,1031,
	1029,1,0,0,0,1032,1034,5,6,0,0,1033,1032,1,0,0,0,1033,1034,1,0,0,0,1034,
	1036,1,0,0,0,1035,1024,1,0,0,0,1035,1036,1,0,0,0,1036,1037,1,0,0,0,1037,
	1038,5,7,0,0,1038,85,1,0,0,0,1039,1040,5,21,0,0,1040,1043,3,62,31,0,1041,
	1043,3,62,31,0,1042,1039,1,0,0,0,1042,1041,1,0,0,0,1043,87,1,0,0,0,1044,
	1131,5,72,0,0,1045,1131,5,74,0,0,1046,1131,5,67,0,0,1047,1131,5,68,0,0,
	1048,1049,5,5,0,0,1049,1131,5,7,0,0,1050,1051,5,5,0,0,1051,1056,3,62,31,
	0,1052,1053,5,6,0,0,1053,1055,3,62,31,0,1054,1052,1,0,0,0,1055,1058,1,0,
	0,0,1056,1054,1,0,0,0,1056,1057,1,0,0,0,1057,1060,1,0,0,0,1058,1056,1,0,
	0,0,1059,1061,5,6,0,0,1060,1059,1,0,0,0,1060,1061,1,0,0,0,1061,1062,1,0,
	0,0,1062,1063,5,7,0,0,1063,1131,1,0,0,0,1064,1076,5,35,0,0,1065,1070,3,
	86,43,0,1066,1067,5,6,0,0,1067,1069,3,86,43,0,1068,1066,1,0,0,0,1069,1072,
	1,0,0,0,1070,1068,1,0,0,0,1070,1071,1,0,0,0,1071,1074,1,0,0,0,1072,1070,
	1,0,0,0,1073,1075,5,6,0,0,1074,1073,1,0,0,0,1074,1075,1,0,0,0,1075,1077,
	1,0,0,0,1076,1065,1,0,0,0,1076,1077,1,0,0,0,1077,1078,1,0,0,0,1078,1131,
	5,36,0,0,1079,1131,3,90,45,0,1080,1081,3,100,50,0,1081,1082,3,90,45,0,1082,
	1131,1,0,0,0,1083,1084,5,44,0,0,1084,1085,3,62,31,0,1085,1086,3,16,8,0,
	1086,1094,5,40,0,0,1087,1088,5,44,0,0,1088,1089,3,62,31,0,1089,1090,3,16,
	8,0,1090,1091,5,40,0,0,1091,1093,1,0,0,0,1092,1087,1,0,0,0,1093,1096,1,
	0,0,0,1094,1092,1,0,0,0,1094,1095,1,0,0,0,1095,1097,1,0,0,0,1096,1094,1,
	0,0,0,1097,1098,3,16,8,0,1098,1131,1,0,0,0,1099,1100,5,69,0,0,1100,1101,
	3,62,31,0,1101,1105,5,12,0,0,1102,1104,3,18,9,0,1103,1102,1,0,0,0,1104,
	1107,1,0,0,0,1105,1103,1,0,0,0,1105,1106,1,0,0,0,1106,1108,1,0,0,0,1107,
	1105,1,0,0,0,1108,1118,3,94,47,0,1109,1111,3,18,9,0,1110,1109,1,0,0,0,1111,
	1112,1,0,0,0,1112,1110,1,0,0,0,1112,1113,1,0,0,0,1113,1114,1,0,0,0,1114,
	1115,3,94,47,0,1115,1117,1,0,0,0,1116,1110,1,0,0,0,1117,1120,1,0,0,0,1118,
	1116,1,0,0,0,1118,1119,1,0,0,0,1119,1124,1,0,0,0,1120,1118,1,0,0,0,1121,
	1123,3,18,9,0,1122,1121,1,0,0,0,1123,1126,1,0,0,0,1124,1122,1,0,0,0,1124,
	1125,1,0,0,0,1125,1127,1,0,0,0,1126,1124,1,0,0,0,1127,1128,5,13,0,0,1128,
	1131,1,0,0,0,1129,1131,3,100,50,0,1130,1044,1,0,0,0,1130,1045,1,0,0,0,1130,
	1046,1,0,0,0,1130,1047,1,0,0,0,1130,1048,1,0,0,0,1130,1050,1,0,0,0,1130,
	1064,1,0,0,0,1130,1079,1,0,0,0,1130,1080,1,0,0,0,1130,1083,1,0,0,0,1130,
	1099,1,0,0,0,1130,1129,1,0,0,0,1131,89,1,0,0,0,1132,1136,5,12,0,0,1133,
	1135,3,18,9,0,1134,1133,1,0,0,0,1135,1138,1,0,0,0,1136,1134,1,0,0,0,1136,
	1137,1,0,0,0,1137,1152,1,0,0,0,1138,1136,1,0,0,0,1139,1149,3,92,46,0,1140,
	1142,3,18,9,0,1141,1140,1,0,0,0,1142,1143,1,0,0,0,1143,1141,1,0,0,0,1143,
	1144,1,0,0,0,1144,1145,1,0,0,0,1145,1146,3,92,46,0,1146,1148,1,0,0,0,1147,
	1141,1,0,0,0,1148,1151,1,0,0,0,1149,1147,1,0,0,0,1149,1150,1,0,0,0,1150,
	1153,1,0,0,0,1151,1149,1,0,0,0,1152,1139,1,0,0,0,1152,1153,1,0,0,0,1153,
	1157,1,0,0,0,1154,1156,3,18,9,0,1155,1154,1,0,0,0,1156,1159,1,0,0,0,1157,
	1155,1,0,0,0,1157,1158,1,0,0,0,1158,1160,1,0,0,0,1159,1157,1,0,0,0,1160,
	1161,5,13,0,0,1161,91,1,0,0,0,1162,1163,5,21,0,0,1163,1170,3,62,31,0,1164,
	1165,3,100,50,0,1165,1166,5,16,0,0,1166,1167,3,62,31,0,1167,1170,1,0,0,
	0,1168,1170,3,100,50,0,1169,1162,1,0,0,0,1169,1164,1,0,0,0,1169,1168,1,
	0,0,0,1170,93,1,0,0,0,1171,1174,3,96,48,0,1172,1173,5,44,0,0,1173,1175,
	3,62,31,0,1174,1172,1,0,0,0,1174,1175,1,0,0,0,1175,1176,1,0,0,0,1176,1177,
	5,51,0,0,1177,1178,3,64,32,0,1178,95,1,0,0,0,1179,1231,5,11,0,0,1180,1231,
	5,72,0,0,1181,1231,5,67,0,0,1182,1231,5,68,0,0,1183,1184,5,5,0,0,1184,1189,
	3,96,48,0,1185,1186,5,6,0,0,1186,1188,3,96,48,0,1187,1185,1,0,0,0,1188,
	1191,1,0,0,0,1189,1187,1,0,0,0,1189,1190,1,0,0,0,1190,1192,1,0,0,0,1191,
	1189,1,0,0,0,1192,1193,5,7,0,0,1193,1231,1,0,0,0,1194,1228,3,100,50,0,1195,
	1196,5,5,0,0,1196,1197,3,96,48,0,1197,1198,5,7,0,0,1198,1229,1,0,0,0,1199,
	1203,5,12,0,0,1200,1202,3,18,9,0,1201,1200,1,0,0,0,1202,1205,1,0,0,0,1203,
	1201,1,0,0,0,1203,1204,1,0,0,0,1204,1219,1,0,0,0,1205,1203,1,0,0,0,1206,
	1216,3,98,49,0,1207,1209,3,18,9,0,1208,1207,1,0,0,0,1209,1210,1,0,0,0,1210,
	1208,1,0,0,0,1210,1211,1,0,0,0,1211,1212,1,0,0,0,1212,1213,3,98,49,0,1213,
	1215,1,0,0,0,1214,1208,1,0,0,0,1215,1218,1,0,0,0,1216,1214,1,0,0,0,1216,
	1217,1,0,0,0,1217,1220,1,0,0,0,1218,1216,1,0,0,0,1219,1206,1,0,0,0,1219,
	1220,1,0,0,0,1220,1224,1,0,0,0,1221,1223,3,18,9,0,1222,1221,1,0,0,0,1223,
	1226,1,0,0,0,1224,1222,1,0,0,0,1224,1225,1,0,0,0,1225,1227,1,0,0,0,1226,
	1224,1,0,0,0,1227,1229,5,13,0,0,1228,1195,1,0,0,0,1228,1199,1,0,0,0,1228,
	1229,1,0,0,0,1229,1231,1,0,0,0,1230,1179,1,0,0,0,1230,1180,1,0,0,0,1230,
	1181,1,0,0,0,1230,1182,1,0,0,0,1230,1183,1,0,0,0,1230,1194,1,0,0,0,1231,
	97,1,0,0,0,1232,1235,3,100,50,0,1233,1234,5,16,0,0,1234,1236,3,96,48,0,
	1235,1233,1,0,0,0,1235,1236,1,0,0,0,1236,99,1,0,0,0,1237,1238,7,5,0,0,1238,
	101,1,0,0,0,170,105,113,119,125,142,147,150,154,158,162,167,182,185,192,
	199,205,208,213,217,224,229,237,240,247,253,260,266,269,274,285,292,297,
	304,311,317,320,325,333,343,351,357,363,374,383,390,396,402,412,421,426,
	428,432,442,449,455,458,463,474,483,486,496,500,505,514,520,526,532,538,
	541,547,553,556,576,583,589,592,597,607,624,635,643,650,656,659,664,668,
	673,683,695,699,701,707,719,722,729,736,743,749,752,757,765,767,772,781,
	793,800,816,824,826,830,834,841,843,860,863,873,883,886,889,900,903,912,
	917,923,929,931,941,948,951,955,962,970,978,984,989,996,1004,1011,1021,
	1029,1033,1035,1042,1056,1060,1070,1074,1076,1094,1105,1112,1118,1124,1130,
	1136,1143,1149,1152,1157,1169,1174,1189,1203,1210,1216,1219,1224,1228,1230,
	1235];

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
