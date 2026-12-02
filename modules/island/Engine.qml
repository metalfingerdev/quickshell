pragma Singleton

import QtQuick
import Quickshell
import "Machine.js" as Machine

// Shell around the pure machine, which is what makes it testable: it owns the snapshot and its Timer.
// No logic lives here, apart from closeThen().
QtObject {
    id: root

    enum View {
        Compact,
        Network,
        Launcher,
        Bluetooth,
        Volume,
        Brightness,
        Notifications,
        Media,
        Battery,
        Clock,
        Power,
        Theme,
        Workspaces,
        Tabs,
        Dashboard,
        Switcher,
        Mixer,
        Settings,
        Colours,
        Wallpapers,
        Expanded,
        Mic,
        Activity,
        Clipboard,
        Agent,
        System,
        Weather,
        Agenda,
        Tray,
        Generations,
        Tasks,
        Dock,
        Advanced,
        // Settings' pages, each a view of its own
        SettingsIsland,
        SettingsGlass,
        SettingsAlerts,
        SettingsEnergy,
        SettingsLock,
        SettingsWallpaper,
        Shortcuts,
        Auth,
        Record,
        SettingsApps,
        Pair                    // last: a view added in the middle renumbers the rest
    }

    readonly property int restView: Engine.View.Compact
    property int peekView: Engine.View.Expanded          // what hovering the island at rest shows. -1 = off
    property int graceMs: 140
    property int hoverMs: 140
    property int hideMs: 700
    property bool debug: false
    // Settings: a view opened by a click (Expanded, Tabs, the tray icons) opens where it was clicked, and what comes after stays there
    property bool followPointer: true
    // Settings (with more than one screen): the island moves to the screen you are on, while it rests. Off, it stays
    // on `screenName` (also remembered), and only `island screen` moves it.
    property bool followScreens: true
    // Settings (a trial, after Nihil-Shell): a pinned view holds the keyboard through a Hyprland focus grab (OnDemand), not as
    // an exclusive layer. Hyprland then never loses track of the focused window, a click outside goes to the window under
    // it and closes the view (the grab is cleared), and only the island's own rect takes the pointer. Off: Exclusive, as before.
    property bool focusGrab: true
    // an alert is about to be sent: Triggers may first move the island somewhere it can be seen
    signal alerting()
    // the filter the launcher opens on (IPC `launch <filter>`); it reads it as it opens, and puts "all" back
    property string launcherFilter: "all"

    property var snapshot: Machine.initial(restView, false)

    readonly property bool   autoHide: snapshot.autoHide
    readonly property bool   hidden:   snapshot.phase === Machine.Phase.Hidden
    readonly property string phase:   snapshot.phase
    readonly property int    view:    snapshot.view
    readonly property bool   hovered: snapshot.hovered
    readonly property real   anchorX: snapshot.x      // window x to centre on, -1 = screen centre
    readonly property bool   pinned:  snapshot.phase === Machine.Phase.Pinned
    readonly property bool   toast:   snapshot.phase === Machine.Phase.Toast
    readonly property bool   peeked:  snapshot.phase === Machine.Phase.Peek
    readonly property bool   atRest:  snapshot.phase === Machine.Phase.Rest
    readonly property bool   idle:    hidden || atRest

    property string screenName: ""
    // a screen that was unplugged falls back to the first one
    readonly property var screen: Array.from(Quickshell.screens).find(s => s.name === screenName) ?? Quickshell.screens[0] ?? null
    readonly property string activeScreen: screen?.name ?? ""

    function screens() { return Array.from(Quickshell.screens, s => s.name) }
    function setScreen(name) {
        if (!screens().includes(name) || name === activeScreen) return
        screenName = name
        send({ type: Machine.Event.Leave })           // the old surface is gone: nothing is hovered any more
    }

    function open(v, x)    { send({ type: Machine.Event.Open, view: v, x: x }) }
    function close()       { send({ type: Machine.Event.Close }) }
    function back()        { send({ type: Machine.Event.Back }) }
    function home()        { send({ type: Machine.Event.Home }) }
    function alert(v, priority, force) { alerting(); send({ type: Machine.Event.Alert, view: v, priority: priority, force: !!force }) }
    // Reaching a screen's top edge while the island is idle moves it there; otherwise it stays put.
    function edge(on, name) {
        if (on && name !== undefined && idle && followScreens) setScreen(name)
        send({ type: on ? Machine.Event.Reach : Machine.Event.Retreat })
    }
    // `autoHide` is what the machine is doing: the user's setting, or a fullscreen window on the
    // screen (Triggers). Settings and IPC read and write only the setting, so a fullscreen window's
    // temporary hiding never changes it.
    property bool autoHideSetting: false
    property bool fullscreenHide: false
    function setAutoHide(on)   { autoHideSetting = on; syncHide() }
    function setFullscreenHide(on) { fullscreenHide = on; syncHide() }
    function syncHide()        { send({ type: Machine.Event.Mode, on: autoHideSetting || fullscreenHide }) }
    function hover(on, beside) { send({ type: on ? Machine.Event.Hover : Machine.Event.Leave, beside: !!beside }) }
    function peek(on)      { send({ type: on ? Machine.Event.Peek : Machine.Event.Unpeek }) }
    // The peek key as one binding: press to show, press again to hide. Reads the snapshot, so it never
    // gets out of step: anything that clears `peeking` (a hover peek, a view opening) resets it too.
    function togglePeek()  { peek(!snapshot.peeking) }
    function key()         { send({ type: Machine.Event.Key }) }

    // the Control Centre opens in Edit (the IPC and the keyboard bind that ask for it)
    property bool editControls: false
    // the launcher, already open, asked for a filter (IPC `launch`); on opening it reads launcherFilter
    signal launcherAsked(string filter)
    // how tall a view can be on the island's screen (Bar sets it): a view's scrolling list takes what's left,
    // so its header and key hints always fit
    property real room: 1040
    property real roomWidth: 1880          // and how wide (Bar sets it): a view that fills the screen, as the agent's full screen does
    property real screenW: 1920            // the screen itself (Bar sets it), for a view that covers all of it (`cover`)
    property real screenH: 1080
    // While the island holds the keyboard (an exclusive layer), Hyprland refuses to focus any window,
    // so the window it thinks is focused goes stale. When the island lets go, Hyprland focuses that
    // window again and goes back to its workspace (or reopens its special workspace), undoing a
    // switch made in the meantime. So an action that moves Hyprland's focus comes after the release:
    // closeThen(action) closes the island and runs `action` once Bar reports the keyboard gone
    // (hasKeyboard), or after releaseMs if that never comes.
    property bool hasKeyboard: false   // Bar: the island's window has the keyboard right now
    property int releaseMs: 200
    property var afterRelease: []
    function closeThen(action) {
        // Exclusive: wait whenever a view is pinned, as Hyprland's focus is stale until the release. Through a focus grab its
        // focus is never stale: wait only while the island really has the keyboard, so typing (emoji, a paste) lands in the window.
        const waits = focusGrab ? hasKeyboard : pinned || hasKeyboard
        close()
        if (!waits) { action(); return }
        afterRelease.push(action)
        released.restart()
    }
    function runReleased() {
        released.stop()
        const run = afterRelease
        afterRelease = []
        // one that throws must not drop the ones queued after it
        for (const action of run) {
            try { action() } catch (e) { console.warn("Engine.closeThen: an action failed:", e) }
        }
    }
    onHasKeyboardChanged: if (!hasKeyboard) runReleased()
    property Timer released: Timer {
        interval: root.releaseMs
        onTriggered: root.runReleased()
    }

    function config() {
        return { restView: restView, peekView: peekView, graceMs: graceMs, hoverMs: hoverMs, hideMs: hideMs,
                 known:   v => Registry.get(v) !== null,
                 priority: v => Registry.priority(v),
                 queues:   v => Registry.queues(v),
                 timeout: v => Registry.timeout(v),
                 follows: () => followPointer }     // any view opened from a click (Expanded, Tabs, the tray icons) opens there
    }

    function send(event) {
        const prev = snapshot
        const next = Machine.reduce(prev, event, config())
        snapshot = next
        if (next.timer !== prev.timer) arm(next.timer)
    }

    function arm(t) {
        clock.stop()
        if (t) { clock.interval = t.ms; clock.start() }
    }

    property Timer clock: Timer {
        onTriggered: root.send({ type: Machine.Event.Expire })
    }
}