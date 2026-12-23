// A frontend for examples/rps-5-loop-verum: Alice and Bob play until one wins.
import { loadStdlib } from '@reach-sh/stdlib';
import * as backend from './build/index.main.mjs';
const stdlib = loadStdlib(process.env);

const accAlice = await stdlib.newTestAccount(stdlib.parseCurrency(100));
const accBob = await stdlib.newTestAccount(stdlib.parseCurrency(100));
const fmt = (x) => stdlib.formatCurrency(x, 4);
const balance = async (acc) => fmt(await stdlib.balanceOf(acc));
const before = [await balance(accAlice), await balance(accBob)];

// Alice deploys; Bob attaches to her contract.
const ctcAlice = accAlice.contract(backend);
const ctcBob = accBob.contract(backend, ctcAlice.getInfo());

// makeEnum numbers its values from 0 in the order they are declared.
const HAND = ['Rock', 'Paper', 'Scissors'];
const OUTCOME = ['Bob wins', 'Draw', 'Alice wins'];

// The fields of `interface Player`.
const Player = (who) => ({
  ...stdlib.hasRandom,
  getHand: () => {
    const hand = Math.floor(Math.random() * 3);
    console.log(`${who} played ${HAND[hand]}`);
    return hand;
  },
  seeOutcome: (outcome) => {
    console.log(`${who} saw: ${OUTCOME[stdlib.bigNumberToNumber(outcome)]}`);
  },
  informTimeout: () => {
    console.log(`${who} saw a timeout`);
  },
});

await Promise.all([
  ctcAlice.p.Alice({
    ...Player('Alice'),
    wager: stdlib.parseCurrency(5),
    deadline: 10,
  }),
  ctcBob.p.Bob({
    ...Player('Bob'),
    acceptWager: (wager, deadline) => {
      // Throwing here stops Bob before he pays.
      if (stdlib.gt(deadline, 100)) { throw Error('deadline too long'); }
      console.log(`Bob accepts the wager of ${fmt(wager)} with a deadline of ${deadline} blocks`);
    },
  }),
]);

const after = [await balance(accAlice), await balance(accBob)];
console.log(`Alice went from ${before[0]} to ${after[0]}`);
console.log(`Bob went from ${before[1]} to ${after[1]}`);
