// Run the participant once for each case, and write what it saw or why it
// failed, as JSON lines. run.py starts this and compares.
import fs from 'fs';
import { createRequire } from 'module';
import { pathToFileURL } from 'url';

const [, , lib, backendFile, env, casesFile] = process.argv;
const stdlib = createRequire(import.meta.url)(lib).loadStdlib(JSON.parse(env));
const backend = await import(pathToFileURL(backendFile));
const big = stdlib.bigNumberify;

const limit = (p) => Promise.race([p, new Promise((_, no) => setTimeout(() => no(Error('no answer in 60 seconds')), 60000))]);

const acc = await limit(stdlib.newTestAccount(stdlib.parseCurrency(1000)));
for (const args of JSON.parse(fs.readFileSync(casesFile))) {
  let saw = null, error = null;
  try {
    await limit(backend.D(acc.contract(backend), {
      get: () => args.map(big),
      see: (...r) => { saw = r.map((x) => big(x).toString()); },
    }));
  } catch (e) {
    error = String(e.message || e);
  }
  console.log(JSON.stringify({ saw, error }));
}
process.exit(0);
