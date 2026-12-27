'reach 0.1';
// --verum-only is about the program too, whatever it imports.
import * as Other from './verum_only_syntax.verum';
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', {});
  init();
  A.publish();
  commit();
  exit();
});
