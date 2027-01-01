#!/usr/bin/env node
// check-rpc-server: whether somebody without the key can stop the RPC server,
// whether a secret gets into its answers or into what it prints, and whether
// its JavaScript client keeps to its own connections.
//
// usage: scripts/check-rpc-server.mjs
//
// Needs npm: it bundles js/stdlib with the packages that
// examples/algo-shifts-js/algod-test has for that. There is no node of a
// network, so each call that needs one fails.
import { execFileSync, spawn } from 'child_process';
import { randomBytes } from 'crypto';
import { once } from 'events';
import { copyFileSync, cpSync, mkdtempSync, rmSync, writeFileSync } from 'fs';
import { connect as connectHTTP2 } from 'http2';
import { request } from 'https';
import { connect, createServer } from 'net';
import { tmpdir } from 'os';
import { join } from 'path';
import { setTimeout as sleep } from 'timers/promises';
import { fileURLToPath, pathToFileURL } from 'url';
import { inspect } from 'util';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const W = mkdtempSync(join(tmpdir(), 'check-rpc-server-'));
process.on('exit', () => rmSync(W, { recursive: true, force: true }));

const KEY = randomBytes(24).toString('base64');
const PHRASE = 'not a real phrase';
const PRIVATE = 'ab'.repeat(32); // Without 0x, so that ethers names it in an error
const TOKEN = 'token-of-a-node';
const SECRETS = [KEY, PHRASE, PRIVATE, TOKEN];

const check = (what, ok, got) => {
  process.stdout.write(`${ok ? 'ok  ' : 'FAIL'} ${what}${ok ? '' : `: ${inspect(got)}`}\n`);
  if (!ok) process.exitCode = 1;
};
const secretsIn = s => SECRETS.filter(x => s.includes(x));

// The server and the client, from the source in this repository
const make = () => {
  const run = (...args) =>
    execFileSync(args[0], args.slice(1), { cwd: W, stdio: ['ignore', 'ignore', 'inherit'] });
  for (const f of ['package.json', 'package-lock.json'])
    copyFileSync(join(ROOT, 'examples/algo-shifts-js/algod-test', f), join(W, f));
  copyFileSync(join(ROOT, 'rpc-client/js/index.mjs'), join(W, 'client.mjs'));
  cpSync(join(ROOT, 'hs/app/reach/embed/rpc'), join(W, 'tls'), { recursive: true });
  cpSync(join(ROOT, 'js/stdlib/ts'), join(W, 'ts'), { recursive: true });
  // `make expand` generates these two files of the library
  writeFileSync(join(W, 'ts/version.ts'), `export const VERSION: string = 'test';\n`);
  writeFileSync(join(W, 'ts/stdlib_sol.ts'), `
    const c = { abi: [], bin: '', evm: {} };
    const s: any = { contracts: { 'sol/stdlib.sol:ReachToken': c, 'sol/stdlib.sol:IERC20': c } };
    export default s;`);
  writeFileSync(join(W, 'server.ts'), `
    import { serveRpc } from './ts/rpc_server';
    serveRpc({ getExports: () => ({}) });`);
  run('npm', 'ci', '--ignore-scripts', '--no-audit', '--no-fund');
  run(join(W, 'node_modules/.bin/esbuild'), 'server.ts', '--bundle', '--platform=node',
    '--format=cjs', '--log-level=error', '--outfile=server.cjs');
};

const freePort = async () => {
  const s = createServer().listen(0, '127.0.0.1');
  await once(s, 'listening');
  const { port } = s.address();
  s.close();
  return port;
};

const post = (port, path, { key = KEY, args = [], tls = { rejectUnauthorized: false } } = {}) =>
  new Promise((resolve, reject) =>
    request({
      host: '127.0.0.1', port, path, method: 'POST', agent: false, timeout: 10000,
      headers: { 'Content-Type': 'application/json', 'X-API-Key': key }, ...tls,
    }, res => {
      let text = '';
      res.on('data', s => { text += s; });
      res.on('error', reject);
      res.on('end', () => resolve({ status: res.statusCode, text }));
    })
      .on('timeout', function () { this.destroy(Error('no answer')); })
      .on('error', reject)
      .end(JSON.stringify(args)));
const alive = port => post(port, '/health').then(r => r.status === 200, () => false);

// Requests without the key. What becomes of them does not matter.
const closes = s => Promise.race([once(s, 'close').catch(() => 0), sleep(2000)]);
const ATTEMPTS = {
  'over HTTP/2': async port => {
    const s = connectHTTP2(`https://127.0.0.1:${port}`, { rejectUnauthorized: false });
    s.on('error', () => 0);
    s.request({ ':path': '/' }).on('error', () => 0).resume().on('end', () => s.close());
    await closes(s);
    s.destroy();
  },
  'without TLS': async port => {
    const s = connect(port, '127.0.0.1').on('error', () => 0);
    s.end('GET / HTTP/1.1\r\n\r\n');
    await closes(s);
  },
};

const checkServer = async connector => {
  const port = await freePort();
  const server = spawn(process.execPath, ['server.cjs'], {
    cwd: W,
    stdio: ['ignore', 'pipe', 'pipe'],
    env: {
      PATH: process.env.PATH,
      REACH_CONNECTOR_MODE: `${connector}-live`,
      REACH_DEBUG: '1',
      REACH_DO_WAIT_PORT: 'no',
      REACH_RPC_KEY: KEY,
      REACH_RPC_PORT: `${port}`,
      REACH_RPC_TLS_CRT: 'tls-default.crt',
      REACH_RPC_TLS_KEY: 'tls-default.key',
      REACH_RPC_TLS_PASSPHRASE: 'rpc-demo',
      ALGO_SERVER: 'http://127.0.0.1',
      ALGO_PORT: '1',
      ALGO_TOKEN: TOKEN,
      ETH_NODE_URI: 'http://127.0.0.1:1',
    },
  });
  let printed = '';
  for (const s of [server.stdout, server.stderr]) s.on('data', d => { printed += d; });
  process.on('exit', () => server.kill());
  for (let i = 0; i < 100 && !(await alive(port)); i++) await sleep(100);
  const name = `${connector}: `;
  check(`${name}the server answers with the key`, await alive(port), printed);

  const no = await post(port, '/health', { key: 'another' }).catch(e => e);
  check(`${name}not with another key`, no.status === 403, no);
  for (const a in ATTEMPTS) {
    await ATTEMPTS[a](port);
    check(`${name}a request ${a} does not stop it`, await alive(port), printed.slice(-500));
  }

  if (connector === 'ALGO') {
    // Takes the settings of the node from the environment, and then waits for it
    const reads = () => printed.includes('makeProviderByEnv');
    post(port, '/stdlib/getNetworkTime').catch(() => 0);
    for (let i = 0; i < 50 && !reads(); i++) await sleep(100);
    check(`${name}it reads the environment`, reads(), printed.slice(-500));
  }

  for (const [m, arg] of [
    ['newAccountFromMnemonic', PHRASE],
    ['newAccountFromSecret', PRIVATE],
    ['NEWACCOUNTFROMSECRET', PRIVATE],
    ['setProviderByEnv', { ALGO_TOKEN: TOKEN, ALGO_SERVER: 'http://127.0.0.1', ALGO_PORT: '1' }],
  ]) {
    const r = await post(port, `/stdlib/${m}`, { args: [arg] }).catch(e => e);
    check(`${name}the answer to ${m} has no secret`, r.text && !secretsIn(r.text).length, r);
  }
  check(`${name}it prints no secret`, printed.includes('<secret>') && !secretsIn(printed).length, secretsIn(printed));
  return port;
};

const checkClient = async port => {
  const { mkRPC } = await import(pathToFileURL(join(W, 'client.mjs')));
  process.env.REACH_DEBUG = '1';
  let printed = '';
  for (const f of ['log', 'warn']) console[f] = (...a) => { printed += `${a.join(' ')}\n`; };
  const failure = p => p.then(r => r, e => e);

  const opts = { host: '127.0.0.1', port: `${port}`, key: KEY };
  const connect = async verify => {
    const { rpc } = await mkRPC({ ...opts, verify });
    process.stdout.write('\n'); // After what wait-port prints
    return rpc;
  };
  const trusting = await connect('0');
  check('JS client: a call', await failure(trusting('/health')) === true, printed);
  const e = await failure(trusting('/stdlib/newAccountFromSecret', PRIVATE));
  check('JS client: a call that fails is an error without the secret',
    e instanceof Error && !secretsIn(inspect(e)).length, e);
  check('JS client: it prints no secret', printed.includes('<secret>') && !secretsIn(printed).length, printed);
  check('JS client: it warns that it does not check the certificate', printed.includes('TLS verification disabled'), printed);

  const isRefused = r => /CERT/.test(r.code);
  const other = await failure(post(port, '/health', { tls: {} }));
  check('JS client: other connections of the program still check theirs', isRefused(other), other);
  const strict = await connect('1');
  const refused = await failure(strict('/health'));
  check('JS client: it checks the certificate if told so', isRefused(refused), refused);
};

make();
const [port] = await Promise.all([checkServer('ETH'), checkServer('ALGO')]);
await checkClient(port);
process.exit();
