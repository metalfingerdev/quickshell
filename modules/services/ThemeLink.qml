pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.components

// The island's side of nixos-dotfiles' theme engine (docs/adr/0003 there), which decides the theme. The
// island lists its themes (`theme list --json`), shows the one applied (current/spec.json, its look and
// pictures through Prefs) and changes it only through `theme`: picking one runs `theme set`; a colour changed
// here (the accent, the wallpaper's colours, contrast, a role) shows on the island at once and, after a pause,
// is kept as that theme's own (`theme tweak`), so every app follows once and the theme remembers it. The
// engine pings `qs ipc call theme changed` after each switch. Without the `theme` command the island is on
// its own: Config's built-in palette and what it makes from the accent or the wallpaper.
Singleton {
    id: root

    readonly property string dir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/theme/current"
    readonly property var roles: ["surface", "container", "high", "highest", "primary", "onPrimary", "secondary",
        "onSecondary", "text", "dim", "outline", "good", "warn", "bad"]
    property bool listed: false
    property var spec: null
    readonly property bool ready: listed && spec !== null
    // what the island made last time it was in step with the engine: a change from that is the person's
    property string baseline: ""
    property bool dirty: false

    function hexes(p) {
        const out = { dark: !!p.dark }
        for (const r of roles) out[r] = Config.hex(Qt.color(p[r]))
        return out
    }
    readonly property string local: JSON.stringify(hexes(Config.local))
    readonly property string applied: spec ? JSON.stringify(hexes(spec.palette)) : ""

    // Config follows the engine: its theme, where its colours come from, and the palette every app has.
    function sync() {
        if (!ready) return
        Config.syncing = true
        Config.name = spec.name || Config.name
        Config.source = spec.source === "accent" || spec.source === "wallpaper" ? spec.source : "preset"
        Config.applied = spec.palette
        Config.syncing = false
        baseline = local
        dirty = false
        Config.editing = Prefs.hold
    }
    onReadyChanged: sync()
    onSpecChanged: sync()

    // A theme picked here: the engine applies it (and pings back). A pick Theme only previews waits for Apply.
    function pick() {
        if (!ready || Config.syncing || Prefs.loading || Prefs.hold || Config.name === spec.name) return
        Quickshell.execDetached(["theme", "set", Config.name])
    }
    Connections {
        target: Config
        function onNameChanged() { root.pick() }
    }
    // A colour changed here: shown at once, kept after a pause. While Theme previews a pick (Prefs.hold) it
    // only shows; putting it back brings the baseline back, applying it keeps it.
    onLocalChanged: {
        if (!ready || Config.syncing || Prefs.loading) return
        dirty = local !== baseline
        Config.editing = dirty || Prefs.hold
        if (dirty) keep.restart()
    }
    Connections {
        target: Prefs
        function onHoldChanged() {
            Config.editing = root.dirty || Prefs.hold
            if (Prefs.hold) return
            root.pick()                                     // a previewed theme, applied
            if (root.dirty) keep.restart()
        }
        // settings read again (a hand edit, the theme's look): what they make is the new starting point
        function onLoadingChanged() { if (!Prefs.loading && root.ready && !root.dirty) root.baseline = root.local }
    }
    Timer {
        id: keep
        interval: 800
        onTriggered: {
            if (!root.ready || Prefs.hold || !root.dirty) return
            if (Config.name !== root.spec.name) return          // a `theme set` is on its way
            if (root.local === root.applied) { root.dirty = false; Config.editing = false; return }
            // back to the theme's own colours: its tweak goes; else these are its colours now
            const own = Config.palettes[Config.name]
            const tweak = Config.source === "preset" && own && root.local === JSON.stringify(root.hexes(own))
                ? { roles: null, source: null }
                : { roles: JSON.parse(root.local), source: Config.source }
            root.tweak(tweak)
        }
    }
    function tweak(json) {
        Quickshell.execDetached(["sh", "-c", 'printf "%s" "$1" | theme tweak -', "sh", JSON.stringify(json)])
    }

    // the theme list: names, labels and each theme's own palette (Theme's picker)
    Process {
        id: lister
        command: ["sh", "-c", "command -v theme > /dev/null || exit 3; theme list --json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let list = []
                try { list = JSON.parse(text) } catch (e) { return }
                const out = {}, pairs = {}, variants = {}
                for (const t of list) {
                    if (t.roles) out[t.name] = Object.assign({}, t.roles, { label: t.label })
                    if (t.pair) pairs[t.name] = t.pair
                    if (t.variantOf) variants[t.name] = t.variantOf
                }
                if (Object.keys(out).length === 0) return
                Config.palettes = out
                Config.pairs = pairs
                Config.variants = variants
                Prefs.engineDecides = true
                root.listed = true
            }
        }
    }
    FileView {
        id: specFile
        path: root.dir + "/spec.json"
        printErrors: false
        onLoaded: { try { root.spec = JSON.parse(text()) } catch (e) {} }
    }
    // the theme's look and pictures, as settings keys (nixos-dotfiles' features/quickshell/theme.jq)
    property var look: ({ values: {}, slots: {} })
    property var pictures: ({ values: {}, slots: {} })
    FileView {
        id: lookFile
        path: root.dir + "/island.json"
        printErrors: false
        onLoaded: { try { root.look = JSON.parse(text()) } catch (e) {} root.themed() }
    }
    FileView {
        id: picturesFile
        path: root.dir + "/pictures.json"
        printErrors: false
        onLoaded: { try { root.pictures = JSON.parse(text()) } catch (e) {} root.themed() }
    }
    // The theme's wallpaper (nixos-dotfiles' features/awww/theme.jq): what shows, once awww has said what it
    // restored; one you pick becomes the theme's. A theme without one leaves whatever is up.
    property string wallpaper: ""
    FileView {
        id: wallpaperFile
        path: root.dir + "/wallpaper.json"
        printErrors: false
        onLoaded: { try { root.wallpaper = JSON.parse(text()).values?.wallpaper ?? "" } catch (e) {} root.showWallpaper() }
    }
    function showWallpaper() {
        if (!Wallpaper.queried || !Wallpaper.listed || wallpaper === "") return
        if (wallpaper === (Wallpaper.animated || Wallpaper.current)) return
        Wallpaper.put(wallpaper)
        Wallpaper.applySaver()
    }
    Connections {
        target: Wallpaper
        function onQueriedChanged() { root.showWallpaper() }
        function onListedChanged() { root.showWallpaper() }
        function onChosen(path) {
            if (!root.ready || path === root.wallpaper) return
            root.wallpaper = path
            root.tweak({ apps: { wallpaper: { image: path } } })
        }
    }

    function themed() {
        Prefs.setThemed(Object.assign({}, look.values, pictures.values), Object.assign({}, look.slots, pictures.slots))
        sync()
    }

    function changed() {
        lister.running = true
        specFile.reload()
        lookFile.reload()
        picturesFile.reload()
        wallpaperFile.reload()
    }
    IpcHandler {
        target: "theme"
        function changed(): void { root.changed() }
    }
}
