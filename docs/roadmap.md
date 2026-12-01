# Roadmap

## Open

- [x] Battery: a charge limit, on hardware that has `charge_control_end_threshold`.
- [x] Alerts at Peek ignore priority: hovering the hub, any alert replaces it under the pointer and the hub
      doesn't come back (Triggers.qml special-cases only the switcher). Route Peek's alert through
      `alertPinned`, so it waits while the pointer holds the island.
- [x] An alert blocked only by hover waits for the whole view: leaving a pinned, hovered view, a parked
      critical alert should show at once (as `alertPinned` would), not after the view's countdown.
- [x] The media view's "Playing next": MPRIS has no queue, so it lists outputs and other players instead (the Output and Players lists under the controls).
- [x] Keyboard, next steps: give each view real keyboard rules as it gets real content (the Settings pages' switches and segments have letters and digits now; the read-only views, Activity and System, and the toasts have nothing to act on, so the default is their rule).

## Ideas: what a full desktop would add

- [ ] Focus modes: DND exists as one switch; add schedules and per-app rules, shown on the island.
- [ ] Screenshot tool: a choice of region, window or screen, a countdown, a thumbnail with copy / open / delete.
- [ ] Night light on a schedule (sunset to sunrise); today it is a manual toggle with a warmth slider.
- [ ] Launcher search for files, a calculator and unit conversion.
- [ ] Quick Look: space on a file previews it.
- [ ] Display settings: arrangement, scale, refresh rate (monitors are fixed per host today).
- [ ] Fingerprint / face unlock on the lock screen.
- [ ] Permission prompts for camera, microphone and screen share, with revoke (the privacy dot only shows use).
- [ ] Hot corners and trackpad gestures.
- [ ] File sharing and phone link (LocalSend, KDE Connect).
- [ ] Backups with status in the island.
- [ ] Accessibility: screen reader, large text, high contrast, magnifier.
- [ ] Undo for dismissed notifications and deleted files.

## Audit follow-ups

- [x] Idle: let the lock step run while media plays (media only holds dim, off and suspend).
- [x] Idle: one inhibit check per step, and a test for the logind parser.
- [ ] Toggles: queue `launch` until the tool probe has answered, so uwsm scoping is not missed at startup.
- [ ] Screenshot and recording paths and delays: replace the `sleep` hacks with a signal from the island that it has gone.
- [ ] Lock: optional fingerprint through a second PAM config.


- [x] Audit every surface one at a time (42 views and 19 standalone features): done; the notes are kept locally, not in the repo.
- [ ] Settings pages for what only Advanced has: the island's tuning numbers and the motion timings.
- [ ] Settings: default apps (terminal, files, browser), Displays, Keyboard and input, Time zone and language, About, Privacy permissions, calendar sources, clipboard size.
- [ ] Settings pages on `parts/Panel.qml`, as `Settings.qml` is, instead of seven copies of Header + KeyHints.
- [ ] Audit `Advanced.qml`, `SettingsGlass.qml`, `Theme.qml`, `Colours.qml`.
- [ ] A test for `Config.scheme` and `Config.readable` (contrast maths): no text on its background below the WCAG ratio, for every preset, light and dark.
- [ ] Clock: a timer, a stopwatch, alarms and world clocks (the Clock view is the calendar and the time only).
