# data-digest

Shows that equal values of a `Data` type have equal digests, whoever sends them.

In Solidity, a `Data` is a struct with a field for each variant, and the caller chooses what is in the fields that are not in use.
`digest`, `==` on types that Solidity cannot compare, and the keys of a `Map` all hash the struct.
Compiled with Reach from before this example was added, the hash covers those fields too, so a caller could make `==` false for two equal values, or miss an entry of a `Map`.

The tests call the contract with clean values and with junk in every field that is not in use.
They also compare each digest with that of the value as the frontend encodes it.

## Compile

```
make run
```

This needs [Foundry](https://getfoundry.sh) for the tests, and skips them without it.
