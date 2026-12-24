// Scenarios for ../index.verum on a devnet. Started by run.sh, inside the
// Reach runner image. They run at once, each with its own accounts and app.
import fs from 'fs';
import { createRequire } from 'module';
import { loadStdlib } from '@reach-sh/stdlib';
import * as backend from './build/index.main.mjs';

const algosdk = createRequire('/stdlib/index.mjs')('algosdk');
const std = loadStdlib({ ...process.env, REACH_CONNECTOR_MODE: 'ALGO-devnet' });
const provider = await std.getProvider();
const algod = provider.algodClient;

const PRICE = 10_000_000n; // microALGO
const MAX_FEES = 100_000n;
const EXTRA = 7n;

const assert = (cond, msg) => {
  if (!cond) throw new Error(`assertion failed: ${msg}`);
};
const within = (promise, what) => {
  let timer;
  const late = new Promise((_, reject) => {
    timer = setTimeout(() => reject(new Error(`timed out: ${what}`)), 60_000);
  });
  return Promise.race([promise, late]).finally(() => clearTimeout(timer));
};

// --- Clients changed to send what the generated one would not

const source = fs.readFileSync('build/index.main.mjs', 'utf8');
const changed = async (name, func, pattern, replacement, count) => {
  const start = source.indexOf(`export async function ${func}(`);
  const end = source.indexOf('export async function', start + 1);
  assert(start >= 0 && end > start, `${func} is in the backend`);
  const body = source.slice(start, end);
  // If the generated code changes shape, fail rather than test nothing
  const found = [...body.matchAll(pattern)].length;
  assert(found === count, `${name}: expected ${count} matches in ${func}, got ${found}`);
  const file = `/tmp/${name}.mjs`;
  fs.writeFileSync(file, source.slice(0, start) + body.replace(pattern, replacement) + source.slice(end));
  return import(file);
};
// The runtime pays what the simulation says, not the `pay` field.
const deposit = (name, change) =>
  changed(name, '_Buyer_deposit1', /amt: (v\d+),/g, `amt: $1.${change}(1),`, 1);
const underpays = await deposit('underpays', 'sub');
const overpays = await deposit('overpays', 'add');
const skipsCheck = await changed('skipsCheck', '_Buyer_settle2',
  /= stdlib\.addressEq\([^)]*\)/g, '= true', 2);
const paysExtra = await changed('paysExtra', '_Buyer_settle2',
  /const sim_r = [^\n]*\n/g,
  `$&sim_r.txns.push({ kind: 'to', amt: stdlib.checkedBigNumberify('test', stdlib.UInt_max, '${EXTRA}'), tok: undefined });\n`, 1);

// --- What was really submitted: payments by receiver, accepted or not

const payments = {};
const post = provider.signAndPostTxns;
provider.signAndPostTxns = async (txns, opts) => {
  for (const { stxn } of txns) {
    const { txn } = algosdk.decodeSignedTransaction(Buffer.from(stxn, 'base64'));
    if (txn.type !== 'pay') continue;
    const to = algosdk.encodeAddress(txn.to.publicKey);
    (payments[to] ??= []).push(BigInt(txn.amount ?? 0));
  }
  return post(txns, opts);
};

// --- Helpers

// Without pending rewards, which the devnet pays at any time
const balance = async (address) => {
  const info = await algod.accountInformation(address).do();
  return BigInt(info['amount-without-pending-rewards']);
};
const addressOf = (acc) => std.formatAddress(acc);
const buyerOf = (acc, app, client = backend) => acc.contract(client, app.id).a.Buyer;

const deploy = async (seller) => {
  const ctc = seller.contract(backend);
  let published;
  const ready = new Promise((resolve) => { published = resolve; });
  const done = ctc.p.Seller({ price: PRICE, ready: () => published() });
  done.catch(() => {}); // reported by `finished`
  const id = await within(ctc.getInfo(), 'deploy');
  await within(Promise.race([ready, done]), 'publish');
  return { id, done, address: std.formatAddress(await ctc.getContractAddress()) };
};

const finished = async (app) => {
  await within(app.done, 'the Seller finishing');
  assert(await balance(app.address) === 0n, 'nothing is left in the escrow');
  const exists = await algod.getApplicationByID(Number(app.id)).do()
    .then((a) => !a.deleted, (e) => {
      if (e.status === 404 || e.response?.status === 404) return false;
      throw e;
    });
  assert(!exists, 'the application is deleted');
};

const failure = async (promise, what) => {
  let error;
  try { await within(promise, what); } catch (e) { error = e; }
  assert(error, `${what} must be refused`);
  assert(!/timed out/.test(error.message), error.message);
  return error.message;
};
const refusedByClient = async (promise, what, reason) => {
  const message = await failure(promise, what);
  assert(message.includes(reason), `${what}: unexpected error: ${message}`);
};
const refusedByContract = async (app, call, what) => {
  const before = await balance(app.address);
  const message = await failure(call(), what);
  assert(/logic eval error: assert failed/.test(message), `${what}: unexpected error: ${message}`);
  assert(await balance(app.address) === before, `${what}: the escrow is unchanged`);
};

// Runs `act` and checks what each account gained, less fees.
const gains = async (accounts, act, expected) => {
  const before = await Promise.all(accounts.map((a) => balance(addressOf(a))));
  await act();
  const after = await Promise.all(accounts.map((a) => balance(addressOf(a))));
  expected.forEach((want, i) => {
    const got = after[i] - before[i];
    assert(got <= want && got >= want - MAX_FEES, `account ${i} gained ${got}, not ${want} less fees`);
  });
};

// --- Scenarios

const settles = (release, expected) => ([seller, buyer]) =>
  gains([seller, buyer], async () => {
    const app = await deploy(seller);
    const api = buyerOf(buyer, app);
    const empty = await balance(app.address);
    await within(api.deposit(), 'deposit');
    assert(await balance(app.address) === empty + PRICE, 'the escrow holds the price');
    await within(api.settle(release), 'settle');
    await finished(app);
  }, expected);

const scenarios = {
  'release pays the Seller': settles(true, [PRICE, -PRICE]),
  'refund pays the Buyer back': settles(false, [0n, 0n]),

  'only the Buyer settles': async ([seller, buyer, stranger]) => {
    const app = await deploy(seller);
    await within(buyerOf(buyer, app).deposit(), 'deposit');
    await refusedByClient(buyerOf(stranger, app).settle(false), 'a stranger settling', 'only the buyer');
    await refusedByContract(app, () => buyerOf(stranger, app, skipsCheck).settle(false),
      'a stranger settling without the check');
    // The changed client works, so it was the contract that refused
    await within(buyerOf(buyer, app, skipsCheck).settle(true), 'the Buyer settling');
    await finished(app);
  },

  'only the exact price is accepted': async ([seller, buyer]) => {
    const app = await deploy(seller);
    for (const [client, amount] of [[underpays, PRICE - 1n], [overpays, PRICE + 1n]]) {
      await refusedByContract(app, () => buyerOf(buyer, app, client).deposit(), `a deposit of ${amount}`);
      assert(payments[app.address].at(-1) === amount, `${amount} was submitted`);
    }
    const api = buyerOf(buyer, app);
    await within(api.deposit(), 'deposit');
    await within(api.settle(true), 'settle');
    await finished(app);
  },

  'the client refuses calls out of order': async ([seller, buyer]) => {
    const app = await deploy(seller);
    const api = buyerOf(buyer, app);
    const reason = 'Expected the DApp to be in state';
    await refusedByClient(api.settle(true), 'settling first', reason);
    await within(api.deposit(), 'deposit');
    await refusedByClient(api.deposit(), 'depositing twice', reason);
    await within(api.settle(true), 'settle');
    await finished(app);
  },

  // The Solidity refuses this; see ../README.md
  'KNOWN: a payment with settle is accepted': async ([seller, buyer]) => {
    const app = await deploy(seller);
    await within(buyerOf(buyer, app).deposit(), 'deposit');
    await within(buyerOf(buyer, app, paysExtra).settle(true), 'settle with a payment');
    assert(payments[app.address].includes(EXTRA), 'the extra payment was submitted');
    await finished(app);
  },
};

const names = Object.keys(scenarios);
const accounts = [];
for (const _ of names) accounts.push(await std.newTestAccounts(3, std.parseCurrency(100)));
const results = await Promise.allSettled(names.map((name, i) => scenarios[name](accounts[i])));
results.forEach(({ status, reason }, i) => {
  console.log(status === 'fulfilled' ? `ok    ${names[i]}` : `FAIL  ${names[i]}\n${reason?.stack ?? reason}`);
});
const passed = results.filter((r) => r.status === 'fulfilled').length;
console.log(`${passed} of ${names.length} passed`);
process.exit(passed === names.length ? 0 : 1);
