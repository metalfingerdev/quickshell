import Quickshell.Io
import qs.modules.components
import qs.modules.services

// Strings exist only here. Unknown names are rejected, never silently defaulted.
IpcHandler {
    target: "island"

    // A view opened from here is almost always a keybind, but focus rings and keycaps still wait for a
    // navigation key (ViewLoader): opening says nothing about whether the keys will be used.
    // The three that take a view name answer "" when it worked and say what was wrong otherwise, so a script
    // can tell a typo from success. The prompt for a password is not something to open by hand.
    function open(name: string): string {
        const e = Registry.byName(name)
        if (!e) return Registry.unknown(name)
        if (e.view === Engine.View.Auth && !Auth.active) return "nothing is asking for a password"
        Engine.open(e.view)
        return ""
    }

    // The Control Centre, in Edit: add, take off and move its modules
    function editControls(): void {
        Engine.editControls = true
        Engine.open(Engine.View.Dashboard)
    }

    // The eyedropper, for a colour to paste: the island steps aside, the pick is copied as "#rrggbb" and
    // announced (Super+Shift+U). Called again while the lens is open, it closes it.
    function pickColour(): void { Engine.closeThen(() => Toggles.pickColour("copy")) }

    // The launcher on one of its filters: all, apps, files, actions, clipboard, emoji (Super+. is emoji).
    // Already open, it switches there.
    function launch(filter: string): void {
        if (!["all", "apps", "files", "actions", "clipboard", "emoji"].includes(filter)) return
        Engine.launcherFilter = filter
        if (Engine.pinned && Engine.view === Engine.View.Launcher) Engine.launcherAsked(filter)
        else Engine.open(Engine.View.Launcher)
    }

    // Held, as Alt+Tab is: the first press opens the view, each one after moves on (1, or -1 for the
    // one before), and letting go of Super picks what was reached (Held.qml)
    function cycle(name: string, delta: int): string {
        const e = Registry.byName(name)
        if (!e) return Registry.unknown(name)
        Held.cycle(e.view, delta)
        return ""
    }

    function alert(name: string): string {
        const e = Registry.byName(name)
        if (!e) return Registry.unknown(name)
        if (e.view === Engine.View.Auth && !Auth.active) return "nothing is asking for a password"
        Engine.alert(e.view)
        return ""
    }

    function peek(on: bool): void { Engine.peek(on) }
    function togglePeek(): void   { Engine.togglePeek() }

    function screen(name: string): void { Engine.setScreen(name) }
    function screens(): string           { return Engine.screens().join("\n") }

    function close(): void { Engine.close() }
    function back(): void  { Engine.back() }
    // Whatever is showing, toasts and what waits behind them included, back to the resting view. One
    // binding for the keyboard, since a toast never takes it (Super+Escape).
    function home(): void  { Notifier.closeAll(); Engine.home() }

    function autohide(on: bool): void { Engine.setAutoHide(on) }
    function toggleAutohide(): void   { Engine.setAutoHide(!Engine.autoHideSetting) }
    function palette(name: string): void {
        if (Config.palettes[name] === undefined) return
        Config.name = name
        Config.source = "preset"
    }
    function colours(source: string): void { if (["preset", "accent", "wallpaper"].includes(source)) Config.source = source }
    function accent(hex: string): void {
        if (!/^#?[0-9a-fA-F]{6}$/.test(hex)) return
        Config.accent = hex.startsWith("#") ? hex : "#" + hex
        Config.source = "accent"
    }
    function tint(percent: int): void    { Config.tint = Math.max(0, Math.min(1, percent / 100)) }
    function surface(degrees: int): void { Config.surfaceHue = (((degrees % 360) + 360) % 360) / 360 }
    function mode(name: string): void    { if (name === "dark" || name === "light") Config.setDark(name === "dark") }
    function size(percent: int): void    { Config.scale = Math.max(0.8, Math.min(1.4, percent / 100)) }
    function palettes(): string          { return Config.names.join("\n") }
    function style(name: string): void   { if (name === "pill" || name === "notch") Config.style = name }
    function handle(name: string): void  { if (name === "strip" || name === "none") Config.handle = name }
    function activateLinux(on: bool): void { Config.activateLinux = on }
    function debug(on: bool): void    { Engine.debug = on }
    function toggleDebug(): void      { Engine.debug = !Engine.debug }

    // view numbers are resolved to names, so the output reads without the enum at hand
    function dump(): string {
        const s = Engine.snapshot
        return JSON.stringify(Object.assign({}, s, {
            view: Registry.name(s.view),
            queued: s.queued < 0 ? null : Registry.name(s.queued),
            history: s.history.map(h => Object.assign({}, h, { view: Registry.name(h.view) })),
            screen: Engine.activeScreen
        }), null, 2)
    }

    function status(): string {
        return Engine.phase + " / " + Registry.name(Engine.view) + " / " + Engine.activeScreen + (Engine.autoHide ? " / autohide" : "")
    }
}