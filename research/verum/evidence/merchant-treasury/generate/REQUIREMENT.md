# Merchant treasury

A shop has a treasury contract.

- Anyone can pay any amount into the treasury.
- Only the merchant (the account that deploys the contract) can spend from it. Money spent goes to the merchant.
- The contract must prevent spending more than the treasury holds. Any smaller or equal spend must succeed.
- It keeps working for any number of payments and spends.

Interface, fixed so that tests can call it (Verum `api` functions, on Ethereum only):

- `Customer.pay(amount)`, paid with `amount`, returns the new treasury balance.
- `Owner.spend(amount)` returns the treasury balance left.

The deployer publishes nothing. Name the protocol `main`.
