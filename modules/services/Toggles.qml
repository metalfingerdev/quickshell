pragma Singleton

import QtQuick
import QtCore
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.UPower
import qs.modules.components

// Each one needs a program; `has(tool)` says whether it's installed, and the dashboard only shows
// the tiles that can work.
Singleton {
    id: root

    property var tools: []
    function has(tool) { return tools.includes(tool) }
    // Until the probe answers, has() says no to everything: an app started then would have run inside the shell's
    // service (no uwsm) and closed with it at the next restart. Launches wait for the answer instead.
    property bool probed: false
    property var pendingLaunches: []

    Process {
        running: true
        command: ["sh", "-c", "for t in systemd-inhibit hyprsunset wf-recorder powerprofilesctl grimblast gsettings notify-send xdg-open uwsm pw-play hyprpicker wtype pw-record nilo-agent crush nmtui bluetuith wiremix bt-windows-keys bluetoothctl bt-obex; "
                            + "do command -v \"$t\" >/dev/null 2>&1 && echo \"$t\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.tools = text.split("\n").filter(t => t !== "")
                root.probed = true
                const run = root.pendingLaunches
                root.pendingLaunches = []
                run.forEach(f => f())
            }
        }
    }

    property bool caffeine: false
    Process {
        running: root.caffeine && root.has("systemd-inhibit")
        command: ["systemd-inhibit", "--what=idle", "--who=Island", "--why=Caffeine", "--mode=block", "sleep", "infinity"]
    }
    // Kept through a restart of the shell (a crash, Super+R), so the screen doesn't start to dim
    // behind your back; in the runtime folder, so the next session starts without it.
    FileView {
        id: caffeineFile
        path: (Quickshell.env("XDG_RUNTIME_DIR") ?? "") !== "" ? Quickshell.env("XDG_RUNTIME_DIR") + "/island-caffeine" : ""
        printErrors: false
        onLoaded: root.caffeine = text().trim() === "on"
    }
    onCaffeineChanged: if (caffeineFile.path !== "") caffeineFile.setText(caffeine ? "on\n" : "")

    property bool nightLight: false
    property int warmth: 4500
    Process {
        running: root.nightLight && root.has("hyprsunset")
        command: ["hyprsunset", "-t", String(root.warmth)]
    }

    property Store store: Store {
        category: "toggles"
        property alias nightLight: root.nightLight
        property alias warmth: root.warmth
    }

    readonly property bool airplane: !Net.wifiEnabled && (!Bluez.available || !Bluez.enabled)
    function setAirplane(on) { Net.setWifi(!on); Bluez.setEnabled(!on) }

    readonly property bool recording: recorder.running
    property string recordFile: ""
    // where they go, and the last one that was kept (the Record view opens both)
    readonly property string recordDir: StandardPaths.writableLocation(StandardPaths.MoviesLocation).toString().replace("file://", "") + "/Recordings"
    readonly property string memoDir: StandardPaths.writableLocation(StandardPaths.MusicLocation).toString().replace("file://", "") + "/Voice memos"
    property string lastSaved: ""
    property int recordSeconds: 0
    readonly property string recordTime: Math.floor(recordSeconds / 60) + ":" + String(recordSeconds % 60).padStart(2, "0")

    // `mic`: the microphone goes in too (wf-recorder --audio: the default source)
    property bool recordingMic: false
    function record(on, mic) {
        if (on && !recorder.running && has("wf-recorder")) {
            const dir = recordDir
            const output = Hyprland.focusedMonitor?.name ?? ""
            recordFile = dir + "/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss") + ".mp4"
            recordSeconds = 0
            recordingMic = !!mic
            recorder.command = ["sh", "-c", "mkdir -p \"$1\" && shift && exec wf-recorder -y \"$@\"", "sh", dir]
                .concat(output ? ["-o", output] : []).concat(mic ? ["--audio"] : []).concat(["-f", recordFile])
            recorder.running = true
        } else if (!on && recorder.running) {
            recorder.signal(2)                              // SIGINT: wf-recorder finishes the file
        }
    }
    // Stopped the same way, and the finished file deleted once wf-recorder lets go of it.
    property bool recordDiscard: false
    function discardRecording() {
        if (!recorder.running) return
        recordDiscard = true
        recorder.signal(2)
    }
    Process {
        id: recorder
        onExited: {
            if (root.recordDiscard && root.recordFile !== "")
                Quickshell.execDetached(["rm", "-f", "--", root.recordFile])
            else if (root.recordFile !== "") recordCheck.look(root.recordFile)
            root.recordFile = ""
            root.recordDiscard = false
        }
    }
    // A recorder that could not start (no such output, no microphone, a folder it can't make) exits at once and writes
    // nothing: that is not "saved", and "Last" must not point at a file that isn't there.
    function kept(ok, file, app, icon, saved) {
        if (ok) lastSaved = file
        if (has("notify-send"))
            Quickshell.execDetached(["notify-send", "-a", app, "-i", icon, ok ? saved : "Nothing was recorded",
                                     ok ? file : "The recorder stopped before it wrote anything."])
    }
    Process {
        id: recordCheck
        property string file: ""
        function look(f) { file = f; command = ["test", "-s", f]; running = true }
        onExited: code => root.kept(code === 0, file, "Screen recorder", "media-record", "Recording saved")
    }
    Process {
        id: memoCheck
        property string file: ""
        function look(f) { file = f; command = ["test", "-s", f]; running = true }
        onExited: code => root.kept(code === 0, file, "Voice memo", "audio-input-microphone", "Voice memo saved")
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.recording
        onTriggered: root.recordSeconds++
    }

    // A voice memo: the microphone alone (pw-record), into Music/Voice memos as FLAC. Stopped with
    // SIGINT, so the file is finished; a notification says where it went.
    readonly property bool memoRecording: memo.running
    property string memoFile: ""
    property int memoSeconds: 0
    readonly property string memoTime: Math.floor(memoSeconds / 60) + ":" + String(memoSeconds % 60).padStart(2, "0")
    function voiceMemo(on) {
        if (on && !memo.running && has("pw-record")) {
            const dir = memoDir
            memoFile = dir + "/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss") + ".flac"
            memoSeconds = 0
            memo.command = ["sh", "-c", "mkdir -p \"$1\" && exec pw-record \"$2\"", "sh", dir, memoFile]
            memo.running = true
        } else if (!on && memo.running) {
            memo.signal(2)
        }
    }
    property bool memoDiscard: false
    function discardMemo() {
        if (!memo.running) return
        memoDiscard = true
        memo.signal(2)
    }
    Process {
        id: memo
        onExited: {
            if (root.memoDiscard && root.memoFile !== "")
                Quickshell.execDetached(["rm", "-f", "--", root.memoFile])
            else if (root.memoFile !== "") memoCheck.look(root.memoFile)
            root.memoDiscard = false
            root.memoFile = ""
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.memoRecording
        onTriggered: root.memoSeconds++
    }

    // Types `text` into the window that has the keyboard (wtype), as if from the keyboard: the launcher's emoji and its
    // clipboard. Called through Engine.closeThen, which runs it once the island's window has lost the keyboard; Hyprland
    // moves the focus to the window before it tells the island so, so by then the window has it. No wait of a guessed length.
    function typeText(text) {
        if (text && has("wtype")) Quickshell.execDetached(["wtype", "--", text])
    }

    // A capture the island starts (its screenshot, the colour picker) must not catch the island: `capturing` takes it off
    // the screen (Bar draws nothing meanwhile), and the capture starts once Bar says it is gone (gone(): two frames drawn
    // without it), or after 300 ms if no frame is drawn (the screens are off). It ends with the capture's process. The
    // Print keys don't come here: their shots have the island in them, which is how to take a picture of it.
    property bool capturing: false
    property bool waiting: false             // capturing, and the capture not started yet: Bar counts frames meanwhile
    property var pendingCapture: null
    function capture(run) {
        if (capturing) return
        pendingCapture = run
        capturing = true
        waiting = true
        captureFallback.restart()
    }
    function gone() {
        if (!waiting) return
        waiting = false
        captureFallback.stop()
        const run = pendingCapture
        pendingCapture = null
        if (run) run()
        captureStarted.restart()
    }
    Timer { id: captureFallback; interval: 300; onTriggered: root.gone() }
    // a capture whose program never started (gone, or refused) must not leave the island off the screen
    Timer { id: captureStarted; interval: 1000; onTriggered: if (!shooter.running && !picker.running) root.capturing = false }

    IpcHandler {
        target: "record"

        function screen(mic: bool): void { root.record(!root.recording, mic) }
        function memo(): void            { root.voiceMemo(!root.memoRecording) }
        function status(): string {
            return JSON.stringify({ screen: root.recording, mic: root.recording && root.recordingMic, memo: root.memoRecording,
                                    time: root.recording ? root.recordTime : root.memoRecording ? root.memoTime : "" })
        }
    }

    // Live from power-profiles-daemon over D-Bus, so a change made anywhere (powerprofilesctl, a key, the
    // daemon on low battery) shows at once. "" where the daemon isn't installed.
    readonly property string profile: !has("powerprofilesctl") ? ""
        : PowerProfiles.profile === PowerProfile.PowerSaver ? "power-saver"
        : PowerProfiles.profile === PowerProfile.Performance ? "performance" : "balanced"
    readonly property var profiles: [
        { key: "power-saver", label: "Saver",       icon: "eco" },
        { key: "balanced",    label: "Balanced",    icon: "balance" },
        { key: "performance", label: "Performance", icon: "speed" }
    ]
    function setProfile(p) {
        if (!has("powerprofilesctl")) return
        PowerProfiles.profile = p === "power-saver" ? PowerProfile.PowerSaver
            : p === "performance" ? PowerProfile.Performance : PowerProfile.Balanced
    }

    // An area, saved to Pictures/Screenshots and copied, with the island off the screen (capture)
    function screenshot() {
        if (!has("grimblast") || shooter.running) return
        capture(() => shooter.running = true)
    }
    Process {
        id: shooter
        command: ["sh", "-c", "d=\"$HOME/Pictures/Screenshots\"; mkdir -p \"$d\"; exec grimblast --notify copysave area \"$d/$(date +%s).png\""]
        onRunningChanged: if (!running) root.capturing = false
    }
    // A colour from anywhere on the screen (hyprpicker: the zoom lens, a click), as "#rrggbb", or ""
    // if it was left with Escape. A signal, not a callback: whoever asked may be gone by then (a view).
    // The island is off the screen first (capture), so it isn't in what the lens freezes.
    // Where it goes is a string, as the asker may be gone: "copy" (the clipboard), "accent", "role:dark|light:<role>", "hg:<windows|island>:
    // <shared|dark|light>:<key>", "hl:<table>:<key>" or "pref:<settings key>". pickBack is how the view that
    // asked finds its place again when it comes back.
    signal colourPicked(string colour)
    property string pickTarget: "accent"
    property string pickBack: ""
    property int pickView: -1
    // Every pick also copies its hex (wl-copy, held by a scope of its own: the island has no focus to
    // set the clipboard with by then) and says so in a notification, wherever the colour is going: a pick
    // for a setting is also a pick to paste. A second call while one is open cancels it, so a lens that
    // got stuck never blocks the next try; it gives up by itself after two minutes. What went wrong
    // (hyprpicker's own words) comes back as a notification instead of nothing.
    property bool picking: false
    function pickColour(target, view) {
        if (!has("hyprpicker")) return
        if (picker.running) { picker.running = false; return }
        pickTarget = target ?? "accent"
        pickView = view ?? -1
        capture(() => picker.running = true)
    }
    function copyText(text) { if (text !== "") launch(["wl-copy", "--", text]) }
    function say(title, body) {
        if (has("notify-send")) Quickshell.execDetached(["notify-send", "-a", "Colour picker", "-i", "colorize", title, body ?? ""])
    }
    Process {
        id: picker
        onRunningChanged: { root.picking = running; if (!running) root.capturing = false }
        // stderr into stdout: hyprpicker prints the colour, or what stopped it. Not --quiet: it silences the colour too
        // (tried with a click: no output at all), which is why the picker never gave one back
        command: ["sh", "-c", "exec timeout 120 hyprpicker --no-fancy --format=hex --lowercase-hex 2>&1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = text.match(/#[0-9a-fA-F]{6}/)
                const hex = found ? found[0].toLowerCase() : ""
                if (hex !== "") { root.copyText(hex); root.say("Copied " + hex, "") }
                else if (text.trim() !== "") root.say("The colour picker stopped", text.trim().slice(0, 200))
                root.colourPicked(hex)
            }
        }
    }

    function colorScheme(dark) {
        if (has("gsettings"))
            Quickshell.execDetached(["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", dark ? "prefer-dark" : "prefer-light"])
    }
    function open(path) { if (path) launch(["xdg-open", path]) }
    // The recordings folder only exists once something has been recorded, and xdg-open does nothing for a path that
    // isn't there: make it first.
    function openFolder(path) { if (path) launch(["sh", "-c", "mkdir -p \"$1\" && exec xdg-open \"$1\"", "sh", path]) }

    // An app the shell starts goes in a scope of its own (uwsm app), not in the shell's service:
    // restarting the shell (a crash, Super+R) would otherwise close it, and the session ends it
    // properly when it ends. A desktop entry goes by its id: launch(["firefox.desktop"]).
    function launch(command, dir) {
        if (!command || command.length === 0) return
        if (!probed) { pendingLaunches.push(() => launch(command, dir)); return }
        const line = has("uwsm") ? ["uwsm", "app", "--"].concat(command) : command
        Quickshell.execDetached(dir ? { command: line, workingDirectory: dir } : line)
    }
    // A desktop entry: by its id through uwsm, or by itself where there is no uwsm (Pins.run adds the terminal ones).
    function launchApp(app) {
        if (!app) return
        if (!probed) { pendingLaunches.push(() => launchApp(app)); return }
        if (has("uwsm")) launch([app.id + ".desktop"])
        else app.execute()
    }
}
