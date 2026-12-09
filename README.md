# coconut-portable

A deliberately thin compile-time interface over Coconut backends:

- JavaScript: `coconut-portable` → `coconut-vdom` → browser DOM.
- Native: `coconut-portable` → `coconut-helder` → Helder DOM/UI → hxmc native output.

## Owns

- The shared programmatic VNode construction API.
- Portable DOM type aliases.
- Compile-time HXX forwarding.
- The small local Coconut VDOM patches needed by the cross-backend fixture.

Target-specific runtime modules use Haxe 5's `.js.hx` and `.hxmc.hx` filename selection. Macro-only forwarding uses the private `coconut_js`/`coconut_hxmc` custom extensions because macro module resolution does not inherit the target platform.

## Tests

From the next-ui root:

```sh
node tools/setup.mjs
node tests/scripts/check-browser.mjs
node tests/scripts/check-native.mjs
```

The same `CounterView` source runs on both backends. The overlay is not a Coconut VDOM fork; its remaining differences are documented upstream candidates.
