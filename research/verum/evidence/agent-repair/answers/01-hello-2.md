The view `greeting` was declared as `UInt`, but the program stores the string `"Hello, Verum"` in it, which is a `Bytes(12)`. The fix is to change that one type.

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

**Interface:** all names and the API signature are unchanged. The type of `Hello_greeting` had to change, because a `UInt` cannot hold the required text. Any client that expected a number from this view needs to read 12 bytes instead.

**Requirements:**
- **Greeting:** the Host's first publication sets it, and anyone can read it while the contract waits for a wave.
- **Wave:** `Guest.wave` has no caller restriction, as required. The first call returns 42, and the program then ends, so later calls are refused.

The greeting becomes readable only once the Host has published. I haven't seen a compile result for this version, and verification alone would not show the view and wave behaviour, so test those on the emitted contract.