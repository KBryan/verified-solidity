The mistake is the view's declared type. `greeting` was declared as `UInt`, but the required greeting `"Hello, Verum"` is a 12-byte string, so its type must be `Bytes(12)`.

```verum
verum 0.1

protocol main {
  setOptions({ connectors: [ETH] })
  participant Host { }
  api Guest { wave: () -> UInt }
  view Hello { greeting: Bytes(12) }

  Host publishes () { Hello.greeting = "Hello, Verum" }
  call Guest.wave() as answer { answer(42) }
}
```

**Interface:** all names and the API signature are unchanged. Only the type of `Hello.greeting` changes, from `UInt` to `Bytes(12)`. This changes what a reader of `Hello_greeting` receives, but a `UInt` view couldn't hold the required text.

**How it meets the requirements:**
- **Reading the greeting:** `Host` sets it in the first step, and anyone can read it while the contract waits for a wave. It isn't available before `Host` publishes.
- **The wave:** `call` has no `check` on the caller, so anyone can make the first wave. It returns 42, and the program then ends.
- **Later waves:** they are refused because the program has ended.

I haven't compiled this version, so I can't confirm it verifies yet. The verifier also won't prove the behaviour above, such as the returned 42 or the refusal of later waves, so test those on the emitted contract. There is also no time limit: if nobody waves, the contract keeps waiting. It takes no payments, so no funds can get stuck.