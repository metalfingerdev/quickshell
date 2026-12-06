# IPC

Target: `island`. View names come from `Registry.qml`. Unknown names are rejected, never replaced with a
default.

| Command | Effect |
|---|---|
| `qs ipc call island open <name>` | pin a view, centred horizontally at the top gap. Opening the open view closes it |
| `qs ipc call island editControls` | the Control Centre, in Edit: add, take off and move its modules (Super+Shift+G) |
| `qs ipc call island launch <filter>` | the launcher on a filter: `all`, `apps`, `files`, `actions`, `clipboard`, `emoji` (Super+.) |
| `qs ipc call island cycle <name> <1\|-1>` | as Alt+Tab, with Super held: the first call opens the view, the next ones move on (`-1`: back), and letting go of Super picks what was reached. `workspaces`, `wallpapers` and `clipboard` take part (`Held.qml`, which hears Super through Hyprland's global shortcut `quickshell:island-super`) |
| `qs ipc call island alert <name>` | raise the view as a toast (priority and queue rules apply) |
| `qs ipc call island peek <true\|false>` | show the rest view (Compact) until `peek false`, then hide it (auto-hide) |
| `qs ipc call island togglePeek` | `peek true` if the peek isn't on, else `peek false`: the peek key as one binding |
| `qs ipc call island screen <name>` | show the island on that screen (e.g. `DP-1`); an unknown name is answered with the screens there are. It also follows you between screens on its own: Settings > Island turns that off (`island.followScreens`) |
| `qs ipc call island screens` | list screen names, one per line |
| `qs ipc call island close` | close the current view |
| `qs ipc call island back` | go back one step in history |
| `qs ipc call island home` | back to the resting view from anything: toasts, stacked views and queued alerts included (the keyboard's way out of a toast) |
| `qs ipc call island autohide <true\|false>` | set auto-hide |
| `qs ipc call island toggleAutohide` | toggle auto-hide |
| `qs ipc call island palette <name>` | a theme (with nixos-dotfiles' engine: `theme set <name>`); `palettes` lists them |
| `qs ipc call theme changed` | the theme engine applied a theme: read its palette, look and pictures again (`theme` sends it) |
| `qs ipc call island colours <preset\|accent\|wallpaper>` | where colours come from |
| `qs ipc call island accent <#rrggbb>` | a scheme generated around that colour, which is its primary, drawn as given. With "Light and dark" on it is the colour of the mode showing; it also goes into the recent colours |
| `qs ipc call island pickColour` | the eyedropper: a colour from anywhere on the screen, copied as `#rrggbb` (Super + Shift + U); again while it is open cancels it |
| `qs ipc call island tint <0..100>` | how much of their own hue a generated scheme's surfaces take, in percent (0: grey); the mode showing's, with "Light and dark" on |
| `qs ipc call island surface <0..360>` | the surfaces' hue, in degrees: their own, apart from the accent's |
| `qs ipc call island mode <dark\|light>` | a generated scheme's dark or light version |
| `qs ipc call island size <80..140>` | the whole island's size, in percent |
| `qs ipc call island style <pill\|notch>` | the island's shape |
| `qs ipc call island handle <strip\|none>` | auto-hide: what stays at the top edge while hidden |
| `qs ipc call island activateLinux <true\|false>` | the "Activate Linux" text in each screen's corner |
| `qs ipc call island debug <true\|false>` | show the debug overlay, the proxy box, and text on the bare glass outlined in red |
| `qs ipc call island toggleDebug` | toggle debug |
| `qs ipc call island dump` | the full machine snapshot as JSON, with view names instead of numbers |
| `qs ipc call island status` | prints `phase / view / screen`, plus ` / autohide` when it is on |

`open`, `alert` and `cycle` print nothing when they worked and `unknown view: <name> (<the names>)` for a name that is not a view. `launch`, `screen`, `palette`, `colours`, `accent`, `mode`, `style` and `handle` answer the same way: nothing, or what was wrong and what is allowed. `open auth` and `alert auth` say "nothing is asking for a password" when no program is.

`open compact` (the rest view) goes home, the same as `close`. `alert compact` is ignored.

Every view opened this way is Pinned, so it has the keyboard (Tab/arrows, Enter, Escape, each
control's shortcut key) until it closes, and each keystroke restarts its timeout. It opens in keyboard
mode: focus rings and shortcut keycaps show until the pointer moves. Names: `tabs` (the hub, also
what hovering shows), `dashboard` (everything), `launcher`, `network`, `bluetooth`, `media`, `mixer`,
`notifications` (`open` = the center, `alert` = the popups), `workspaces` (the overview), `clock`,
`battery`, `power`, `theme` (colours and the wallpaper), `settings` (its pages: `island`, `glass`, `alerts`, `energy`, `lockscreen`, `wallpaper-settings`, `apps`, each a view of its own), `advanced` (`prefs`: every setting raw), `shortcuts` (`keys`, `binds`),
`clipboard` (the history), `activity` (what's running), `system` (processor, memory, temperature, disk,
network and the local model; alias `stats`), `weather` (`forecast`), `agenda` (`events`, `schedule`), `tray` (the tray's apps and their menus), `generations` (`updates`, `nixos`: NixOS's
generations and the flake's inputs), `tasks` (`todo`, `kanban`: the task board), `record` (`recording`, `recorder`, `capture`: the screen, with the microphone, or a voice memo), `dock` (`favourites`: pinned apps),
and the toasts `switcher`
(`alert switcher` shows the workspace dots) and `mic`.

`peek` is meant for a key's press and release: `peek true` on press, `peek false` on release. When
auto-hide has hidden the island, the press reveals the rest view (Compact) and the release hides it
again at once, with no linger. If the pointer is on the island when you release, it stays until the
pointer leaves (then it lingers `hideMs`, as usual). The rest view never takes the keyboard, so holding
the key doesn't steal typing. Without auto-hide the rest view is always up and the key changes nothing
visible. While a hover peek, a pinned view or a toast is up, `peek` does nothing. Hovering the island
still peeks into `Engine.peekView`; for the hub from the keyboard, use `open tabs`.

`togglePeek` is the same from a single binding on the key's press: the first press is `peek true`,
the next `peek false`. It reads the snapshot's `peeking`, so it never gets out of step: when something else
clears the peek (a hover peek, a view opening), the next press shows it again.

## Wallpaper

`Wallpaper.qml` has its own target, `wallpaper` (awww; images in `~/Pictures/Wallpapers`):

| Command | Effect |
|---|---|
| `qs ipc call wallpaper next` / `prev` / `random` | change it |
| `qs ipc call wallpaper set <path>` | show that image |
| `qs ipc call wallpaper reload` | re-read the folder |
| `qs ipc call wallpaper current` | print the path showing now |

## Settings

Every setting is in `~/.config/island/settings.json`, nested as the code is (`colours.roles.text`,
`island.tuning.gap`, ...). Hand edits apply at once. Only what differs from its default is written, so deleting a key
resets it and deleting the file resets everything. Nothing is clamped. Settings, Advanced shows them all
(`qs ipc call island open advanced`).
`open shortcuts` is the keybind cheat-sheet, written by hand from hypr's `binds.lua`.

| Command | Effect |
|---|---|
| `qs ipc call prefs reset [section]` | back to defaults: everything, or a section (`colours`, `island.tuning`, ...) |
| `qs ipc call prefs get <key>` | one setting's value in use |
| `qs ipc call prefs list` | every key |
| `qs ipc call prefs path` | the file |

## Tasks and generations

| Command | Effect |
|---|---|
| `qs ipc call tasks add <text>` | a card on top of To do |
| `qs ipc call tasks list` | the board, as `tasks.json` has it |
| `qs ipc call generations flake <folder>` | the flake this machine is built from (`~/nixos-dotfiles`), for the Updates section |
| `qs ipc call generations list` | the generations, as JSON |

The board is `~/.local/state/quickshell/tasks.json` (`{ "cards": [{ "id", "text", "column" }] }`,
column 0 to do, 1 doing, 2 done): edit it by hand and the board follows.

## Lock screen

`Lock.qml` has its own target, `lock`. Everything but `screen` and `status` is remembered across
restarts and shows at once, even while locked.

It shows the privacy lights (microphone, camera, screen share) top right of every screen, while any is in use. Top left: Wi-Fi and battery. Bottom left: what is playing, with previous, play/pause and next. Awake: a Caps Lock warning in the password field, and Sleep, Restart and Shut down below it (the last two on a second press).

| Command | Effect |
|---|---|
| `qs ipc call lock screen` | lock now |
| `qs ipc call lock image <path>` | the background picture (`""`: the wallpaper) |
| `qs ipc call lock avatar <path>` | the profile picture, GIFs play (`""`: a person glyph) |
| `qs ipc call lock avatarShape <circle\|square>` | the profile picture's frame |
| `qs ipc call lock name <text>` | the name shown (`""`: the full name in the passwd entry, or the user name) |
| `qs ipc call lock info <text>` | the line under the name (`""`: `user@host`) |
| `qs ipc call lock status` | all of the above as JSON, plus whether it is locked |

The Settings view's Lock section sets the same things. `image` and `avatar` need an absolute path: anything else prints an error and changes nothing. A picture
that can't be loaded isn't an error until it shows: the background falls back to the wallpaper, the
avatar to the glyph.

The profile picture is one setting for the lock screen and the login screen: the greeter gets a copy of `avatar` (and of the
shape and name). Only the background has a login screen setting of its own (`greeterImage`, in Settings).

## Idle

`Idle.qml` (in `modules/lock`) does hypridle's job and has its own target, `idle`. Each step counts from
the last input, and everything set here is remembered across restarts.

| Command | Effect |
|---|---|
| `qs ipc call idle enable <true\|false>` | run the steps or not (the lock before sleep stays either way) |
| `qs ipc call idle toggle` | flip that |
| `qs ipc call idle set <step> <seconds>` | when a step runs, `0` = never: `dim` (150), `lock` (300), `off` (330), `suspend` (1800) |
| `qs ipc call idle dimTo <percent>` | how far `dim` goes (10) |
| `qs ipc call idle status` | all of the above as JSON, whether media is holding the steps back, and the steps that have run since the last input |

The Settings view's Idle section sets the same things.

`dim` and `off` undo themselves on input; `lock` waits for the password. A step doesn't run while a
Wayland idle inhibitor is active or logind has an `idle` inhibitor (Caffeine is one). One skipped this
way waits for the next time the session goes idle.

Media counts as input for `dim`, `off` and `suspend`: starting it undoes `dim` and `off`, those three don't
count down while it plays, and the wait starts over when it stops. `lock` does not wait for media: the screen
locks at its time and the sound keeps playing (a fullscreen video still holds it, through its Wayland
inhibitor). Media is any MPRIS player that's playing, or an unmuted app stream that has been sending sound to
an output for 10 s (so a chime doesn't count). An app holding a stream open on silence looks like media too:
mute it in the Mixer to let the other steps run.

Separately from the steps, the screen locks before any sleep (logind's `PrepareForSleep`, held back with
a delay inhibitor until the lock is up) and on `loginctl lock-session`.

If the shell goes while locked (a crash), systemd starts it again (the `quickshell` user service) and it
locks again at once: `Lock.qml` keeps `$XDG_RUNTIME_DIR/island-locked` while locked, and Hyprland's
`misc.allow_session_lock_restore` lets the new lock take the session over. Super+Z works while locked, as
the last resort.

## Activities

`Activities.qml` has its own target, `activity`: work that takes a while, shown in Compact while it runs
(a bar, or a stretch going back and forth when it doesn't say how far) and as a toast when it ends.
Browser downloads (a growing `*.part` or `*.crdownload` in the downloads folder) are one on their own.

| Command | Effect |
|---|---|
| `qs ipc call activity start <id> <label>` | begin one, with no idea yet how far it is |
| `qs ipc call activity progress <id> <0..1>` | how far it has got (below 0: unknown again) |
| `qs ipc call activity done <id>` / `failed <id>` | end it, with a toast and a sound |
| `qs ipc call activity clear <id>` | end it quietly |
| `qs ipc call activity list` | the running ones, as JSON |

```sh
qs ipc call activity start rebuild "Rebuilding NixOS"
nixos-rebuild switch ... && qs ipc call activity done rebuild || qs ipc call activity failed rebuild
```

## Clipboard

`ClipHistory.qml` keeps every copy with cliphist in `$XDG_STATE_HOME/island/clipboard` (on disk, so
it survives a reboot), never what a password manager marks secret. `open clipboard` (Super+Shift+V)
shows it, and the launcher's Clipboard filter searches it. Enter pastes into the window you were in: one
line of text is typed there (wtype), so it works in a terminal too; more lines and pictures are only
copied. `qs ipc call clipboard wipe` forgets everything.

## Agent

`Agent.qml` (shown by `views/Conversation.qml`, `open agent`, Super+/, or `?question` in the launcher)
talks to the local model through Nihil-Shell's agent (`nilo-agent`, from nixos-dotfiles'
features/nilo-agent), in JSON lines on its stdin and stdout. The model may search the web (SearXNG, with
Internet on) and read pages, look up this computer and open apps; once it has read this computer, what
goes out to the web waits for Allow. The conversation stays in the agent while the shell runs, and the
switches in its own file (`~/.local/state/quickshell/agent.json`). Its target is `agent`:

| Command | Effect |
|---|---|
| `qs ipc call agent ask <text>` | ask (an answer that ends with the view closed peeks as a toast) |
| `qs ipc call agent stop` | stop the answer |
| `qs ipc call agent reset` | a new conversation |
| `qs ipc call agent last` | the latest answer, as Markdown |

In the view: Enter asks, Ctrl+C stops, Ctrl+N starts over, Escape closes and the answer goes on.

## Weather and calendar

Expanded's glance card shows them once they're set up, over the processor, memory, temperature and
the network's rates (`SysStats.qml`, read only while it's shown). `Weather.qml` reads Open-Meteo (no
key) every half hour for one place; only its coordinates go out. Its target is `weather`:

| Command | Effect |
|---|---|
| `qs ipc call weather place <name>` | find a place by name and keep it; an empty name forgets it |
| `qs ipc call weather read` | read it again now |
| `qs ipc call weather status` | the place and what was last read, as JSON |

`Calendar.qml` shows what's next in calendars subscribed to by their secret iCal address, read by
`calendar` (`calendars.py` in this repo, packaged by its `flake.nix`) every quarter of an
hour. An address is a secret, so it's added in a terminal, never through the shell: run
`calendar add` and paste it (`calendar list` and `remove <id>` for the rest). Its
target is `calendar`:

| Command | Effect |
|---|---|
| `qs ipc call calendar sync` | read the calendars now (after adding one, say) |
| `qs ipc call calendar next` | what's next, in a few words |

## Recording

`Toggles.qml` has its own target, `record` (also the launcher's actions: Record the screen, with the
microphone, Voice memo). Compact shows each while it runs, with its time.

| Command | Effect |
|---|---|
| `qs ipc call record screen <true\|false>` | start or stop a screen recording (wf-recorder, into Videos/Recordings); `true`: with the microphone |
| `qs ipc call record memo` | start or stop a voice memo (pw-record, into Music/Voice memos, FLAC) |
| `qs ipc call record status` | what's recording, as JSON |

## Brightness

`Backlight.qml` has the target `brightness`. sysfs says nothing when the level changes, so whatever changes it outside the
island says so:

| Command | Effect |
|---|---|
| `qs ipc call brightness changed` | read the level now (the toast shows it) |

hypr's brightness keys run `brightnessctl …` and then this, so they still work with the shell down. Otherwise the level is
read every 10 s, and every 500 ms while a brightness slider is on show.

## Sounds

`Sounds.qml` plays the freedesktop sound theme with `pw-play`: a notification, a critical one, the charger
in and out, a battery warning, an activity done or failed. Its target is `sounds`; both settings are remembered.

| Command | Effect |
|---|---|
| `qs ipc call sounds enable <true\|false>` / `toggle` | sounds on or off |
| `qs ipc call sounds volume <0..100>` | how loud (50) |
| `qs ipc call sounds play <name>` | play one from the theme, e.g. `message-new-instant` |

## Notifications

`Notifier.qml` has its own target, `notifications`, modelled on `dunstctl`:

| Command | Effect |
|---|---|
| `qs ipc call notifications close` | close the top popup (it stays in the center) |
| `qs ipc call notifications closeAll` | close all popups |
| `qs ipc call notifications action` | go to the top popup's app (its default action, else its window) |
| `qs ipc call notifications pop` | pop the newest closed notification up again |
| `qs ipc call notifications clear` | dismiss everything |

The center keeps the last 50 (`historySize`). Notifications with the same `x-dunst-stack-tag` (or
`x-canonical-private-synchronous`) from the same app replace each other, and a picture sent as a bare
path (`-h string:image-path:/a.png`) shows.

## Compositor binding examples

Hyprland:

```ini
bind = SUPER, Space, exec, qs ipc call island open launcher
bind = SUPER, O, exec, qs ipc call island open mixer          # every app's volume
bind = SUPER, G, exec, qs ipc call island open dashboard
bind = SUPER, H, exec, qs ipc call island open tabs
bind  = SUPER, B, exec, qs ipc call island peek true          # hold Super+B to show the clock
bindr = SUPER, B, exec, qs ipc call island peek false
bind = SUPER, Z, exec, qs ipc call island togglePeek          # or: Super+Z shows it, Super+Z again hides it
bind = SUPER, Escape, exec, qs ipc call island home
bind = SUPER, N, exec, qs ipc call island open notifications
bind = SUPER CTRL, BackSpace, exec, qs ipc call notifications close          # popups never take focus
bind = SUPER CTRL SHIFT, BackSpace, exec, qs ipc call notifications closeAll
bind = SUPER CTRL SHIFT, N, exec, qs ipc call notifications pop
```

Note: a view opened over IPC isn't hovered, so its Registry `timeout` starts right away, and each
keystroke starts it over. The timeout is the longest pause allowed between keys, so give views you open
from keybinds one long enough to read and decide (the hub's is 8000 ms).

## Adding a command

Add a typed function to `Ipc.qml` that resolves strings with `Registry.byName` and calls one `Engine`
method. Keep string handling in this file only. A Registry entry's `aliases` are other names
`byName` accepts.
