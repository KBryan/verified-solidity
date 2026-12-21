'reach 0.1';
// A .rsh module importing a Verum library.
import { Coin, Heads, Tails, flip, ninefold } from './verum_lib.verum';
assert(flip(Heads) == Tails);
assert(ninefold(2) == 18);
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', {});
  init();
  A.publish();
  commit();
  exit();
});
