// A frontend for examples/verum/07-merchant-shop: the merchant deploys the
// shop; a customer calls its API, reads its view and sees its event.
import { loadStdlib } from '@reach-sh/stdlib';
import * as backend from './build/index.main.mjs';
const stdlib = loadStdlib(process.env);

const accMerchant = await stdlib.newTestAccount(stdlib.parseCurrency(100));
const accCustomer = await stdlib.newTestAccount(stdlib.parseCurrency(100));
const fmt = (x) => stdlib.formatCurrency(x, 4);

// The merchant runs the participant `Merchant`. Its promise settles when the
// program ends: here, when the stock is sold.
const ctcMerchant = accMerchant.contract(backend);
const merchantDone = ctcMerchant.p.Merchant({
  price: stdlib.parseCurrency(1),
  stock: 3,
});

// getInfo resolves once the merchant's first publish has deployed the contract.
const ctcCustomer = accCustomer.contract(backend, ctcMerchant.getInfo());
const { Customer } = ctcCustomer.a;
const { Shop } = ctcCustomer.v;

// A view returns ['Some', value], or ['None', null] before it is set.
const showStock = async () => {
  const [tag, stock] = await Shop.stock();
  console.log(`Stock: ${tag === 'Some' ? stock : 'not set'}`);
};
await showStock();

// An API call pays what `paying` asks for and returns the value passed to
// the `as` name: here, the stock left.
const left = await Customer.buy(2);
console.log(`Bought 2; ${left} left`);
await showStock();

// A failed `check` in `checking` refuses the call before anything is sent.
try {
  await Customer.buy(5);
} catch (e) {
  console.log(`Refused: ${e.message.split('\n')[0]}`);
}

// An event stream starts at the contract's first event.
const { what: [buyer, quantity] } = await ctcMerchant.e.Log.sold.next();
console.log(`Event: ${stdlib.formatAddress(buyer)} bought ${quantity}`);

await Customer.buy(1);
await merchantDone;
console.log(`Sold out. The merchant has ${fmt(await stdlib.balanceOf(accMerchant))}`);
