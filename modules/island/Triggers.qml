import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.modules.services
import qs.modules.lock
import qs.modules.components

// System events -> alerts. Knows nothing about priority, timing or queueing: the machine decides.
Scope {
    id: root

    readonly property bool switcherToasts: Config.switcherToasts

    // services report their initial values at startup; don't toast those
    property bool armed: false
    Timer { interval: 2000; running: true; onTriggered: root.armed = true }

    function alert(view) { if (armed) Engine.alert(view) }

    // the toasts that only echo a key can be turned off (Settings' Alerts)
    Connections {
        target: Audio
        enabled: Config.levelToasts
        function onVolumeChanged() { root.alert(Engine.View.Volume) }
        function onMutedChanged()  { root.alert(Engine.View.Volume) }
        // only muting: apps with automatic gain move the mic's level all the time
        function onMicMutedChanged() { if (Audio.hasMic) root.alert(Engine.View.Mic) }
    }

    Connections {
        target: Backlight
        enabled: Config.levelToasts
        function onPercentChanged() { if (!Idle.dimBusy) root.alert(Engine.View.Brightness) }
    }

    Connections {
        target: Hyprland
        enabled: Engine.followScreens
        function onFocusedMonitorChanged() {
            const name = Hyprland.focusedMonitor?.name
            if (name && Engine.idle) Engine.setScreen(name)
        }
    }

    // The island is hidden over a fullscreen window, so an alert for that screen would be missed: show it on a screen
    // that has none, and go back to the screen you are on once it is done. (Needs two screens; untried on one.)
    Connections {
        target: Engine
        enabled: Engine.followScreens
        function onAlerting() {
            if (!Engine.idle || !Desktops.fullscreenOn(Engine.screen)) return
            const free = Array.from(Quickshell.screens).find(s => s.name !== Engine.activeScreen && !Desktops.fullscreenOn(s))
            if (free) Engine.setScreen(free.name)
        }
        function onIdleChanged() {
            const name = Hyprland.focusedMonitor?.name
            if (Engine.idle && name && name !== Engine.activeScreen) Engine.setScreen(name)
        }
    }

    // A fullscreen window on the island's screen hides the island, so it isn't drawn over a game or a
    // video (it's on the overlay layer). This is separate from the "Hide when not in use" setting,
    // which it never changes.
    readonly property bool fullscreen: Desktops.fullscreenOn(Engine.screen)
    onFullscreenChanged: Engine.setFullscreenHide(fullscreen)
    // a program asks for root: the prompt comes up whatever is open, and goes when it is answered
    Connections {
        target: Auth
        function onAsked() { Engine.alert(Engine.View.Auth, Registry.priority(Engine.View.Auth), true) }
        function onEnded() { if (Engine.view === Engine.View.Auth) Engine.close() }
    }
    // a Bluetooth device asks something while pairing (BtAgent): the question comes up, and goes when it's answered or withdrawn
    Connections {
        target: BtAgent
        function onAsked() { Engine.alert(Engine.View.Pair, Registry.priority(Engine.View.Pair), true) }
        function onEnded() { if (Engine.view === Engine.View.Pair) Engine.close() }
    }
    // the agent is about to use the screen: the island steps aside first
    Connections {
        target: Agent
        function onAside() { Engine.close() }
    }

    // Priority 1 and queue: false (Registry), so it never interrupts a view and is never kept (nor the peeked
    // Expanded: the machine parks or drops an alert that comes while the pointer holds Peek).
    Connections {
        target: Hyprland
        enabled: root.switcherToasts
        function onFocusedWorkspaceChanged() {
            const id = Hyprland.focusedWorkspace?.id ?? -1
            if (id > 0) root.alert(Engine.View.Switcher)
        }
    }

    Connections {
        target: Energy
        function onPluggedChanged() {
            if (!Energy.present) return
            root.alert(Engine.View.Battery)
            if (!root.armed) return
            Sounds.play(Energy.plugged ? "power-plug" : "power-unplug")
        }
        function onWarn(critical) {
            const v = Engine.View.Battery
            Engine.alert(v, Registry.priority(v, critical))         // a warning skips the startup guard
            Sounds.play("dialog-warning")
        }
    }

    // The eyedropper: the colour picked goes where Toggles.pickTarget says, and the view that asked comes
    // back (Escape, and it comes back as it was).
    function place(target, colour) {
        const p = target.split(":"), alpha = (old, key) => key === "tint_color" ? String(old).slice(7, 9) || "ff" : "ff"
        // "copy" has nothing to place: Toggles already copied the hex, as it does for every pick
        if (p[0] === "accent") { Config.setAccentFor(Config.dark, colour); Config.source = "accent"; Config.remember(colour) }
        else if (p[0] === "role") {
            const all = Object.assign({}, p[1] === "dark" ? Config.rolesDark : Config.rolesLight)
            all[p[2]] = Config.argb(Qt.color(colour))
            if (p[1] === "dark") Config.rolesDark = all; else Config.rolesLight = all
        }
        else if (p[0] === "hg") Glass.setIn("hg", p[1], p[2], p[3], colour + alpha(Glass.glassValue(p[1], p[3]), p[3]))
        else if (p[0] === "hl") Glass.setIn("hl", "", p[1], p.slice(2).join(":"), colour + "ff")
        else if (p[0] === "pref") { const e = Prefs.entries.find(e => e.key === p[1]); if (e) Prefs.set(e, e.p.startsWith("roles") ? Config.argb(Qt.color(colour)) : colour) }
    }
    Connections {
        target: Toggles
        function onColourPicked(colour) {
            if (colour !== "") root.place(Toggles.pickTarget, colour)
            if (Toggles.pickTarget === "copy") return              // nothing to come back to
            Toggles.pickBack = Toggles.pickTarget
            Engine.open(Toggles.pickView >= 0 ? Toggles.pickView : Engine.View.Colours)
        }
    }

    Connections {
        target: Notifier
        function onOpenView(name) { const e = Registry.byName(name); if (e) Engine.open(e.view) }
    }

    Connections {
        target: Activities
        function onEnded(ok) {
            root.alert(Engine.View.Activity)
            Sounds.play(ok ? "complete" : "dialog-error")
        }
    }

    // The agent's answer, when it ends with the conversation closed (Escape while it answered): a peek
    // with the question and how the answer starts; a click opens the conversation. As Nilo's: longer
    // for a longer answer (7 to 20 s), held while the pointer is on it; Do not disturb leaves it in the
    // conversation alone. A question the agent waits on peeks the same way, for half a minute: without
    // it, the answer would sit unasked for the five minutes the agent gives it.
    Connections {
        target: Agent
        function onAnswered(question, answer, ok) {
            if (!ok || answer === "") return
            root.agentAlert()
        }
        function onAskingChanged() { if (Agent.asking) root.agentAlert() }
    }
    function agentAlert() {
        if (Notifier.dnd || (Engine.pinned && Engine.view === Engine.View.Agent)) return
        root.alert(Engine.View.Agent)
        Sounds.play("message-new-instant")
    }
    readonly property bool agentPeek: Engine.toast && Engine.view === Engine.View.Agent
    Timer {
        interval: Agent.asking ? 30000 : Math.min(20000, 7000 + Math.ceil(Agent.lastAnswer.length / 45) * 1000)
        running: root.agentPeek && !Engine.hovered
        onTriggered: Engine.close()
    }

    // As a toast the view lives exactly as long as there are popups; pinned it is the center.
    readonly property bool notifications: Engine.view === Engine.View.Notifications
    readonly property bool popupShown: notifications && Engine.toast
    readonly property bool centerShown: notifications && Engine.pinned

    onCenterShownChanged: if (centerShown) Notifier.markSeen()
    Connections {
        target: Notifier
        enabled: root.centerShown
        function onCountChanged() { Notifier.markSeen() }
    }

    // Popups count down only while on screen and not under the pointer.
    Binding { target: Notifier; property: "held"; value: !root.popupShown || Engine.hovered }

    // Called later, never from inside Engine.send(): the center has seen everything, so nothing
    // is left to pop up; an emptied (or delivered-but-already-empty) popup view closes.
    function settle() {
        if (centerShown) Notifier.closeAll()
        else if (popupShown && Notifier.popups.length === 0) Engine.close()
    }

    // Notifications skip the startup guard: one arriving in the first 2 s should show.
    Connections {
        target: Notifier
        // Do not disturb: a quiet one never gets here, so it makes no sound either
        function onReceived(critical, fresh) {
            const v = Engine.View.Notifications
            if (!root.centerShown) Engine.alert(v, Registry.priority(v, critical))
            if (!fresh) return
            Sounds.play(critical ? "dialog-warning" : "message-new-instant")
        }
        function onPopupsChanged() { Qt.callLater(root.settle) }
    }

    Connections {
        target: Engine
        function onViewChanged()  { Qt.callLater(root.settle) }
        function onPhaseChanged() { Qt.callLater(root.settle) }     // popups -> center keeps the view
        // Pinned is when the island holds the keyboard. This fires before the release reaches Hyprland.
        // Only the exclusive keyboard needs it: Hyprland lost track of the focused window and went back to its workspace on
        // the release (Desktops.keep). Through a focus grab it never loses track (measured: no bounce), so nothing is put back.
        function onPinnedChanged() { if (!Engine.focusGrab) Desktops.keyboardHeld(Engine.pinned) }
    }
}