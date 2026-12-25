'reach 0.1';
export const main = Reach.App(() => {
  // `A`, a newline, and more
  const A = Participant(Bytes.fromHex('0x410a42206576696c'), {});
  init();
  A.publish();
  commit();
  exit();
});
