# coconut-portable

A deliberately thin compile-time interface over Coconut backends:

- JavaScript: `coconut-portable` → `coconut-vdom` → browser DOM.
- Native: `coconut-portable` → `coconut-helder` → Helder DOM/UI → hxmc native output.

## Why the browser build links `coconut.vdom`

`coconut-portable` is a compile-time interface, not a renderer: it owns no VNode type,
diffing engine or DOM backend. It cannot compile or run on its own, and it deliberately
does not reimplement a VDOM. The build therefore links exactly one backend:

- **Browser:** `coconut.vdom` supplies the DOM/diffing runtime and the browser
  `coconut.ui.View`, `coconut.ui.Renderer`, `coconut.ui.RenderResult` and `coconut.ui.Children`
  modules. `coconut-portable`'s browser sources forward to it:
  - `portable/Hxx.coconut_js.hx` → `coconut.vdom.macros.HXX.parse`
  - `portable/Ui.js.hx` → `coconut.vdom.Html`
  - `portable/BrowserViewMacro.macro.hx` → `coconut.diffing.macros.ViewBuilder` with
    `coconut.vdom.RenderResult`
  - `portable/Dom.js.hx`, `portable/Platform.js.hx` → `js.html.*` / browser DOM APIs

  `-cp coconut-portable/overlays/coconut_vdom` puts portable's patched
  `coconut.vdom.{Html,Renderer,View}` modules ahead of the stock haxelib. Those are the
  upstream candidates for controlled `value`/`checked` reconciliation, event hydration,
  `<select>` support, focus-preserving keyed moves and detached-node diagnostics (see
  `doc/upstream-candidates.md`). They are a reviewable patch set, not a VDOM fork.

- **Native:** `coconut-helder/src` and Helder supply the native `coconut.ui.*` modules and
  Helder's DOM/diffing backend; `portable/Hxx.coconut_hxmc.hx`, `portable/Ui.hxmc.hx`,
  `portable/Dom.hxmc.hx` and `portable/Platform.hxmc.hx` forward to Helder. The native
  build never links `coconut.vdom`.

The shared kit sources (`next-ui-kit/src`) and shared fixture (`tests/kit/shared`) import
only `coconut.ui.*`, `portable.*` and `nextui.*` — never `coconut.vdom`, `coconut.helder`,
`helder.*` or `js.*` (the sole exception is `nextui.css.UiCss`, a compile-time macro that
uses Helder's shared CSS engine on both lanes). The backend-specific files are the build
configs and the two test drivers (`tests/kit/native/src/Main.hx` uses `helder.*`;
`tests/kit/browser/src/Main.hx` uses `js.*`), which drive and assert their platform's DOM.

## Owns

- The shared programmatic VNode construction API.
- Portable DOM type aliases and capabilities: geometry/focus, scroll offsets and scroll events,
  outside-click subscription, pointer-drag tracking, clipboard/scroll lock/back, and file picking
  (browser input dialog; native `helder.app.os.FileDialog`).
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
