The mistake is in the view's declaration. `greeting` is declared as `UInt`, but the program assigns it `"Hello, Verum"`, which is a 12-byte string (`Bytes(12)`). Declaring the field as `Bytes(12)` fixes the mismatch.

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

**Interface change:** you asked me to keep the interface, but the return type of the `Hello_greeting` view has to change from `UInt` to `Bytes(12)`. A `UInt` field can't hold the text the requirements ask for. All names and the `Guest_wave` signature are unchanged. Any client that expects a number from the view needs updating.

How this meets the requirements (I haven't compiled this version):
- **Greeting:** anyone can read it once `Host` has published. It isn't available before that first step. It stops being available when the program ends after the wave.
- **Wave:** `Guest.wave` has no caller restriction, so anyone can make the first call. It returns 42 and the program ends, so later calls are refused.

If `Host` never publishes, the greeting never appears and nobody can wave. The contract takes no payments, so no funds can get stuck.