# Architecture

## Layers

| Layer | File | Knows about | Must not know about |
|---|---|---|---|
| Logic | `Machine.js` | phases, events, the `cfg` callbacks | QML, timers, the clock, the screen |
| Engine | `Engine.qml` | the snapshot, the one `Timer`, `Registry` (via `config()`) | pixels, windows |
| Data | `Registry.qml` | view names, priorities, timeouts, files | behaviour |
| Presentation | `Bar.qml`, `views/*` | `Engine`'s read-only properties, `Registry` URLs | how decisions are made |
| Input adapters | `Ipc.qml`, `Triggers.qml` | strings / system services → `Engine` calls, plus facts about the event (e.g. "critical", mapped to a priority by `Registry`) | priority rules, timing, queueing |

Keep it this way: behaviour goes in `Machine.js`, per-view settings go in `Registry.qml`, and everything
else turns input into one `Engine` call or turns `Engine` state into pixels.

## Engine

`Engine` is a singleton `QtObject`:

- `snapshot` is the only mutable state. `send(event)` replaces it with `Machine.reduce(snapshot, event, config())`.
- If `snapshot.timer` changes identity, `arm()` restarts the single `Timer` with `timer.ms`, or stops it when
  the timer is `null`. When it fires, `Engine` sends `Expire`.
- Read-only properties (`view`, `phase`, `hidden`, `pinned`, `toast`, `peeked`, `atRest`, `idle`, `hovered`, `autoHide`, `anchorX`)
  are what the UI binds to.
- The public API is one function per event: `open(v, x?)`, `close()`, `back()`, `alert(v, priority?)`,
  `hover(on)`, `edge(on, screenName)`, `setAutoHide(on)`, `key()`.
- `debug` is a plain setting (not machine state). It shows `Debug.qml`'s overlay and Bar's proxy box.

### Screens

The machine knows nothing about screens. `Engine` keeps `screenName` and exposes `activeScreen` (an empty
or unplugged name falls back to the first screen). `setScreen(name)` moves the island and sends `Leave`,
since the old surface is gone. `edge(true, name)` also moves the island to that screen, but only while it
is Hidden or at Rest, so an open view never jumps away. `screens()` lists the names.

## Bar: windows

`shell.qml` creates one `Bar` per screen (`Variants { model: Quickshell.screens }`). `Ipc` and `Triggers`
are created once in `shell.qml`, not per Bar. All Bars share the `Engine`, and `Bar.active` is
`Engine.activeScreen === screen.name`. Only the active Bar shows the island; inactive Bars keep only the
auto-hide hot zone, and their Loader is inactive, so a view (for example the launcher's text field) exists
on one screen only.

Each `Bar` creates two layer-shell `PanelWindow`s:

1. spacer: a full-width strip at the top.
   - With auto-hide off, it exists on the active screen only. It is `space` px tall and reserves that
     space (`ExclusionMode.Auto`), so tiled windows stay below the island. Input passes through it.
   - With auto-hide on, it exists on every screen. It is `hotZone` px tall, reserves nothing, and its
     input mask is the strip. Hovering the strip sends `Engine.edge(true/false, screen)`
     (`Reach`/`Retreat`), which can also move the island to that screen.
   - It is on `WlrLayer.Overlay` too, so the hot zone works over a fullscreen window.
2. overlay: full-screen, on `WlrLayer.Overlay` (so it shows over fullscreen windows), namespace
   `glass:island`, active screen only, reserves nothing. Its input mask follows the phase:
   - normally only the proxy rect, so the rest of the screen stays clickable;
   - the whole screen while a view is Pinned: a click anywhere outside the island closes it;
   - nothing while Hidden: the strip handle is only a hint, the spacer's hot zone reveals.
   - Keyboard: while `Engine.pinned` the overlay takes
     exclusive keyboard focus (`WlrKeyboardFocus.Exclusive`). See [Keyboard and hover](#keyboard-and-hover).

## Bar: the proxy/surface morph

```
Loader item ──implicit size──► proxy (invisible, snaps instantly, the truth)
                                 └──► sx/sy/sw/sh (eased) ──► surface (visible)
```

- proxy is an invisible `Item` placed at the island's *final* rect:
  - size = the loaded view's `implicitWidth/Height`, held across view swaps so it never collapses to 0
  - x = `abscissa(width, anchor)`: centred on the click x (or the screen), clamped to `edgePad`.
    `anchor` is `Engine.anchorX`, but taken only when the swap loads the view it belongs to (see View swaps)
  - y = `gap` from the top (0 in notch style), or above the screen when `Engine.hidden`; with the strip
    handle, a `stripW` x `stripH` bar at the top edge instead

  It is never animated, so the input mask is correct on the first frame.
- Any change to the proxy's x/y/width/height is coalesced with `Qt.callLater(snap)`. `snap()`
  assigns the proxy rect to `sx/sy/sw/sh`. Each has a `Behavior` with a `Motion` (`Config.curve` over
  `Config.motionMs`: an ease-out that never overshoots, the same as Hyprland's windows). A redirect
  mid-flight starts a new ease from wherever the island is and drops the speed it had, so Bar avoids
  redirects it can see coming (see View swaps).
- The Behaviors are enabled only while `armed`, so the same assignment jumps instead of animating.
  `disarm(ms)` turns them off for a while: 500 ms at startup (so the
  window going from 0 to its real size doesn't animate in) and 150 ms when a Bar becomes the active one.
- surface is the visible `Rectangle`, drawn at `sx/sy/sw/sh` with `clip: true`. Its corners come
  from `Config`: `min(height / 2, Config.radius)` (so low shapes are capsules), and a square top in notch style, where two
  anti-corners (Shapes outside the surface, from the same animated rect) curve it into the screen
  edge. The glass is Hyprland's: its colour is `Config.island`, the surface at the windows' opacity
  (`decoration.active_opacity`, read by `Desktops.windowOpacity`), and hypr/modules/look.lua's `glass` layer rule
  blurs the overlay (namespace `glass:island`) under whatever isn't transparent.
- A click on the surface's own background (under the view's controls), `pinShown()`: a toast opens its
  full view, the Registry's `opens` (the workspace dots open the overview, the volume and brightness
  toasts the dashboard), or else its own view, Pinned; the clock (Compact, at rest) and Expanded (the
  peek) pin the hub, `Tabs`. Elsewhere it does nothing.
- Panels, after Apple's (docs/design.md): a `Header` navigation bar, content on fills of the text colour at low
  alpha (`Config.fill1`..`fill4`, so they hold on any opacity), ListSection platters, all on the island's glass (`Config.island`, under hyprglass when the plugin is loaded:
  hypr/modules/plugins.lua, `services/Glass.qml`).
- Locking: `Session.covering` (set by `lock/Lock.qml`) makes the proxy the whole screen, the input mask
  the whole screen and the keyboard exclusive, so the island grows over everything and takes every input;
  the session lock engages once it has (a lock someone asked for), or at once (idle, logind before sleep).
  It stays under the lock, so unlocking (the picture fades to black first) shows the island shrinking back.
  A lock the compositor never confirms gives the screen back after 3 s.
- Opacity and glass: the surface is `Config.island`, the palette's surface at `Config.islandAlpha` (the
  windows' opacity, or the island's own from Settings, down to 0.02 so the glass still has a shape). The
  `glass` layer rule's `ignore_alpha` and hyprglass's `mask_threshold` are 0.01 for that.
  `services/Glass.qml` sets Hyprland's blur level, the windows' opacity and hyprglass at runtime, and again
  after a config reload.
- Settings: `services/Prefs.qml` owns `~/.config/island/settings.json`, from the table in
  `PrefsSchema.js` (key, target object, property, kind). shell.qml names the target objects, so Prefs imports
  none of the island or lock modules. Numbers the shell derives (radii, the notch's gap, the shadow) live in
  `Config.tuning`, and colour roles in `Config.roles`: a key there wins, a missing one is derived. A derived value
  is never assigned over. The accent is used exactly as picked (no per-mode shade).
- Shadow: a `RectangularShadow` from the same animated rect, close and light at Rest, wider and deeper
  once the island opens. Bar draws it because Hyprland only shadows windows, not layers, in a window of its
  own on the top layer (namespace `quickshell:shadow`, no input), under the island's overlay: in the overlay
  its soft alpha would take the glass. It fades out as the island goes see-through, and isn't there over a
  fullscreen window.
- The task chip (open count) sits beside the island, right of the privacy dots, while any task is open.
- Privacy dots sit beside the surface while `Privacy.microphone` / `Privacy.camera` / `Privacy.screen` is true, for any app (PipeWire links, plus a V4L2 poll for cameras).
- The Loader inside the surface (`ViewLoader.qml`) is always the view's *final* size. As the surface grows, it reveals
  the content instead of squashing it. It is centred horizontally (or pinned to its final screen position
  when `pinView` is true).

### View swaps

When `Engine.view` changes, `show()` loads the new view into the idle one of two loaders (`asynchronous`, so no frame
freezes) while the old view stays on screen. When it is ready its size is known: at that moment `commit()` takes the new
`Engine.anchorX`, sets `shown`, and the proxy takes the new size, so the morph starts at once, while the two views
cross-fade inside the growing surface (160 ms in, 100 ms out). Then the old one is unloaded. A target that changes
during the load restarts it. Reduce motion makes the cross-fade instant.

The commit takes the new `Engine.anchorX` at that moment, not when it changes, so x, width and height all start
together once the view is in. Starting x first, or loading the view in the middle of the slide, made the island stutter.

### Keyboard and hover

| | Peek (hover) | Pinned (click, IPC) | Rest, Toast, Hidden |
|---|---|---|---|
| keyboard | never, so the pointer passing over can't steal typing from an app | yes | never, for the same reason with a toast |
| hover | the view lives as long as the hover (plus `graceMs`) | pauses the countdown; leaving restarts it | holds a toast; at Rest, starts the peek (on the island only, a notch's corners and top strip included; with auto-hide on, the top `hotZone` pixels are the edge's) |
| keystroke | nothing (no countdown) | restarts the countdown from the top | - |

The peek key (IPC `peek true`/`peek false`, see [ipc.md](ipc.md)) calls `Engine.peek(on)`: it shows the
rest view while held (revealing it from Hidden) and, in auto-hide mode, hides it at once on release. The
rest view doesn't take the keyboard. `Engine.togglePeek()` (IPC `togglePeek`) is the one-binding version:
`peek(!snapshot.peeking)`.

While the island holds the keyboard (an exclusive layer), Hyprland refuses to focus any window, so the
window it thinks is focused goes stale. When the island lets go, Hyprland focuses that window again and
goes back to its workspace, or reopens its special workspace, undoing a switch made in the meantime. A
view that closes the island to move Hyprland's focus (the overview going to a workspace, a window or a
special workspace) calls `Engine.closeThen(action)`, which closes the island and runs the action once
the overlay window has really lost the keyboard (`Engine.hasKeyboard`, from its `Window.active`), or
after `releaseMs` (200) if that never comes. For the same reason the overview's arrows, digits and wheel
only move a selection; Enter goes there through `closeThen`, like a click.

A view that stays open can still switch workspace (the buttons in Tabs, a keybind). Then nothing can be
done before the release, so `Desktops.keyboardHeld` handles it after: if the workspace changed while the
island was pinned, the release arms a 300 ms window in which a move away from it is put back. A dispatch
through `Desktops` in that window (a `closeThen` action, say) cancels it.

A `HoverHandler` on the overlay's root item reports `Engine.hover(on)` while the pointer is inside the
proxy rect, the same final rect the input mask uses, not the moving surface, so what counts as on
the island doesn't shift while it animates. It's on the root item
because Qt stops hover at the first sibling that takes it, while ancestors always get it.

`ViewLoader` is a focus scope with the default keys. A key goes to the focused item and bubbles up
through the view, and whatever the view doesn't accept reaches the defaults:

| Key | Default |
|---|---|
| Tab / Backtab | next / previous item with `activeFocusOnTab` in the view, wrapping |
| arrows | the nearest focusable item that way, by screen position (so grids work); nothing that way: next (Right/Down) or previous (Left/Up), wrapping |
| a letter, digit or sign | presses the control whose `shortcut` it is (shown as a keycap while the keyboard is in use) |
| Enter, Space | call the focused control's `press()` (Enter only, where it differs from Space) or `activate()` |
| Left, Right on a control that steps | its `nudge(-1 \| 1)` (Slider, Progress), and focus stays; otherwise as the arrows above |
| Escape | `cancel()`, which Bar maps to `Engine.close()`: everything closes, back to the clock |
| Backspace | `back()`, which Bar maps to `Engine.back()`: the view that was open before (closes when there is none). The mouse's back button does the same, anywhere on the island or outside it |

Every key that reaches `ViewLoader`, and every focus move inside the view, emits `activity()`, which Bar
maps to `Engine.key()`. That's why Enter, Space and stepping live here and not in the controls: a `Keys`
handler on a control accepts the key, so it would never count, and a pinned view would time out while it
was being used. Keys a view does accept itself (text fields) never reach it, so such a view calls
`Engine.key()` itself (the launcher's field does, in `Keys.onPressed`).

The same, minus the focus a view takes as it loads (`settleMs`), emits `navigated()`, which turns on
`Config.focusVisible`; so does `Ipc.open` (a view opened over IPC is a keybind). The pointer *moving*
over the island turns it off: Bar compares positions, because Qt re-sends hover every frame something
animates under a still pointer. While it is on, components draw a `FocusRing` (3 px, just outside the
control, in the primary colour) and their `KeyBadge`, and views show their `KeyHints` footer; a view
opened with the mouse shows none of them.

Bar draws the view slot at `Config.scale` (Theme's Size): the proxy takes the view's implicit size
times the scale, and `ViewLoader` is laid out at 100 % with a `scale` transform, so views know nothing
about it. The island grows to the screen's height (`Engine.room`) and no further, and a view is never
shrunk to fit: `Panel` (and the Settings and Dashboard bodies) put the body in a `ScrollList` capped at the
room, with the header and key hints fixed, so the type and the corner radius stay as chosen on any screen.

On load, the item the view marked `focus: true` gets focus, else the first focusable one. `ViewLoader`
is plain QtQuick (no `Engine`), so `modules/tests/tst_keyboard.qml` tests it with real key events.
