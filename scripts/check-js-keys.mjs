#!/usr/bin/env node
// check-js-keys: whether js/stdlib puts a private key into an error or into
// what it prints, and whether its wallet for a browser that has none ever
// gives an account that the user did not ask for.
//
// usage: scripts/check-js-keys.mjs
//
// Needs npm: it bundles js/stdlib with the packages that
// examples/algo-shifts-js/algod-test has for that. It needs no network: the
// keys are new, and a stub takes the place of the node.
import { execFileSync } from 'child_process';
import { randomBytes } from 'crypto';
import { copyFileSync, cpSync, mkdtempSync, rmSync, writeFileSync } from 'fs';
import { tmpdir } from 'os';
import { join } from 'path';
import { fileURLToPath, pathToFileURL } from 'url';
import { inspect } from 'util';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const W = mkdtempSync(join(tmpdir(), 'check-js-keys-'));
process.on('exit', () => rmSync(W, { recursive: true, force: true }));

const KEYS = [randomBytes(32), randomBytes(32)];

// Whether a text has most of a key, as hex, as base64 or as a list of numbers
const hasKey = text => {
  const t = text.replace(/"\d+":|\s/g, '');
  return KEYS.some(k => {
    const part = k.subarray(3, 30);
    return [part.toString('hex'), part.toString('base64'), part.join()].some(x => t.includes(x));
  });
};

const check = (what, ok, got) => {
  process.stdout.write(`${ok ? 'ok  ' : 'FAIL'} ${what}${ok ? '' : `: ${inspect(got)}`}\n`);
  if (!ok) process.exitCode = 1;
};

let printed = '';
for (const f of ['log', 'warn', 'error'])
  console[f] = (...a) => { printed += `${a.map(x => typeof x === 'string' ? x : inspect(x)).join(' ')}\n`; };
const attempt = async f => {
  printed = '';
  try { return { value: await f() }; }
  catch (e) { return { error: `${e.stack}` }; }
};
// Whether it ends as it should, with no key in the error or in what it prints
const checkHides = async (what, f, reason) => {
  const { error } = await attempt(f);
  check(what, (reason ? error?.includes(reason) : !error) && !hasKey(error ?? '') && !hasKey(printed),
    hasKey(error ?? '') ? 'a key in the error' : hasKey(printed) ? 'a key in what it prints' : error);
};

// The standard library, from the source in this repository
const make = () => {
  const run = (...args) =>
    execFileSync(args[0], args.slice(1), { cwd: W, stdio: ['ignore', 'ignore', 'inherit'] });
  for (const f of ['package.json', 'package-lock.json'])
    copyFileSync(join(ROOT, 'examples/algo-shifts-js/algod-test', f), join(W, f));
  cpSync(join(ROOT, 'js/stdlib/ts'), join(W, 'ts'), { recursive: true });
  // `make expand` generates these two files of the library
  writeFileSync(join(W, 'ts/version.ts'), `export const VERSION: string = 'test';\n`);
  writeFileSync(join(W, 'ts/stdlib_sol.ts'), `
    const c = { abi: [], bin: '', evm: {} };
    const s: any = { contracts: { 'sol/stdlib.sol:ReachToken': c, 'sol/stdlib.sol:IERC20': c } };
    export default s;`);
  run('npm', 'ci', '--ignore-scripts', '--no-audit', '--no-fund');
  run(join(W, 'node_modules/.bin/esbuild'), 'ts/index.ts', '--bundle', '--platform=node',
    '--format=cjs', '--log-level=error', '--outfile=stdlib.cjs');
  return import(pathToFileURL(join(W, 'stdlib.cjs')));
};

const checkAccounts = async (name, stdlib) => {
  const [a] = KEYS;
  const hex = a.toString('hex');
  const fromHex = await stdlib.newAccountFromSecret(`0x${hex}`);
  const fromBytes = await stdlib.newAccountFromSecret(new Uint8Array(a));
  check(`${name}: a key as hex and as bytes gives the same account`, stdlib.addressEq(fromHex, fromBytes));
  for (const [what, key] of [
    ['a key without 0x', hex],
    ['a key with a letter that is not hex', `0x${hex.slice(0, -1)}g`],
    ['a key without its last digit', `0x${hex.slice(0, -1)}`],
    ['a key without its last byte', `0x${hex.slice(0, -2)}`],
  ]) await checkHides(`${name}: ${what}`, () => stdlib.newAccountFromSecret(key), 'Malformed secret key');

  for (const [what, x] of [
    ['an account', fromHex],
    ['a list with an account', [fromHex]],
    ['the network part of an account', fromHex.networkAccount],
  ]) await checkHides(`${name}: ${what} where a number goes`, () => stdlib.protect(stdlib.T_UInt, x), 'Protect failed');
  await checkHides(`${name}: an account where bytes go`,
    () => stdlib.protect(stdlib.T_Bytes(8), fromHex), 'Protect failed');
  // These are no mistakes: an account can take the place of its address
  await checkHides(`${name}: an account where an address goes`, () => stdlib.protect(stdlib.T_Address, fromHex));
  await checkHides(`${name}: two accounts compared`, () => stdlib.addressEq(fromHex.networkAccount, fromBytes));
  check(`${name}: with REACH_DEBUG, the library prints`, printed.includes('DEBUG'), printed);
};

const checkALGO = async stdlib => {
  let accepts = true;
  const replies = x => () => ({ do: async () => x });
  const zeros = Buffer.alloc(32);
  stdlib.setProvider(Promise.resolve({
    algodClient: {
      setIntEncoding: () => 0,
      getTransactionParams: replies({
        fee: 0n, firstRound: 1n, lastRound: 1000n, genesisID: 'stub', genesisHash: zeros.toString('base64'),
      }),
      pendingTransactionInformation: replies({
        'confirmed-round': 1, 'asset-index': 7, txn: { txn: { type: 'pay', snd: zeros, rcv: zeros, gh: zeros, fv: 1, lv: 2 } },
      }),
    },
    indexer: { setIntEncoding: () => 0 },
    isIsolatedNetwork: true,
    nodeWriteOnly: false,
    signAndPostTxns: async () => { if (!accepts) throw Error('the stub refuses'); return {}; },
  }));
  const [a, b] = await Promise.all(KEYS.map(k => stdlib.newAccountFromSecret(new Uint8Array(k))));
  // Else the checks here could pass because they see no key anywhere
  check('ALGO: the check finds the key in an account as JSON', hasKey(JSON.stringify(a.networkAccount)));
  check('ALGO: the check finds the key in an account as Node prints it', hasKey(inspect(a)));

  const { value: token, error } = await attempt(() => stdlib.launchToken(a, 'name', 'SYM'));
  check('ALGO: launchToken works', token, error);
  accepts = false;
  for (const [what, f] of [
    ['transfer', () => stdlib.transfer(a, b, 1)],
    ['fundFromFaucet', () => stdlib.fundFromFaucet(b, 1)],
    ['launchToken', () => stdlib.launchToken(a, 'name', 'SYM')],
    ['mint', () => token.mint(b, 1)],
    ['optOut', () => token.optOut(b, a)],
  ]) await checkHides(`ALGO: ${what} that the node refuses`, f, 'the stub refuses');
};

// What the user answers when the page asks for a phrase; null is "Cancel"
let answer = null;
const checkFallback = async stdlib => {
  // The first account of anvil and of Hardhat, which everybody knows
  const phrase = 'test test test test test test test test test test test junk';
  const address = '0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266';
  stdlib.setWalletFallback(stdlib.walletFallback({}));
  for (const [what, x] of [['Cancel', null], ['no phrase', '']]) {
    answer = x;
    const { value, error = '' } = await attempt(() => stdlib.getDefaultAccount());
    check(`ETH: the wallet for a browser without one: ${what} gives no account`,
      error.includes('no mnemonic'), error || value?.getAddress());
  }
  answer = phrase;
  const { value, error } = await attempt(() => stdlib.getDefaultAccount());
  check('ETH: the wallet for a browser without one: a phrase gives its account', value?.getAddress() === address, error || value?.getAddress());
};

globalThis.window = { prompt: () => answer };
const { loadStdlib, unsafeAllowMultipleStdlibs } = await make();
unsafeAllowMultipleStdlibs();
const load = connector =>
  loadStdlib({ REACH_CONNECTOR_MODE: connector, REACH_DEBUG: '1', REACH_NO_WARN: '1' });
const ALGO = load('ALGO-devnet');
await checkALGO(ALGO);
await checkAccounts('ALGO', ALGO);
const ETH = load('ETH-devnet');
await checkFallback(ETH);
await checkAccounts('ETH', ETH);
process.exit();
