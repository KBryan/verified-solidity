'reach 0.1';
// A .rsh module can import a .rmo module.
import { double } from './rmo_lib.rmo';

assert(double(21) == 42);

export const main = Reach.App(() => {
  init();
});
