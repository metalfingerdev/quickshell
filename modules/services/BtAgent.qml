pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "BtPrompt.js" as BtPrompt

// The island as BlueZ's pairing agent, in Blueman's applet's place: what a device asks while pairing (compare a code, type a
// PIN, may it pair or use a service) comes up as the island's Pair view. Quickshell has no agent of its own, so bluetoothctl
// is: it registers one as it starts (KeyboardDisplay), is made the default, and its questions (BtPrompt.js) are answered on
// its standard input, never in an argument. A question left unanswered is declined after 30 s. It comes back if it stops.
Singleton {
    id: root

    // the question waiting: { kind, code, device } (kinds in BtPrompt.js), or null
    property var asking: null
    signal asked()
    signal ended()

    readonly property bool available: Toggles.has("bluetoothctl")

    function answer(text) {
        if (!asking) return
        agent.write(String(text).replace(/[\r\n]/g, "") + "\n")
        asking = null
        giveUp.stop()
        ended()
    }
    function yes() { if (asking?.kind === "file") fileAnswer(true); else answer("yes") }
    function no()  {
        if (asking?.kind === "file") fileAnswer(false)
        else answer(asking && (asking.kind === "pin" || asking.kind === "passkey") ? "" : "no")
    }

    // Files offered by a device (bt-obex agent, obexd's agent): asked here as kind "file" { ask, name, size }, answered on its
    // stdin. Taken ones land in ~/Downloads/Bluetooth, and a notification says so.
    function fileAnswer(take) {
        if (!asking) return
        obex.write((take ? "yes " : "no ") + asking.ask + "\n")
        asking = null
        giveUp.stop()
        ended()
    }
    function say(title, body) {
        if (Toggles.has("notify-send")) Quickshell.execDetached(["notify-send", "-a", "Bluetooth", "-i", "bluetooth", title, body ?? ""])
    }
    function obexLine(line) {
        let e
        try { e = JSON.parse(line) } catch (err) { return }
        if (e.ask !== undefined) {
            const d = Bluez.byAddress(String(e.device ?? ""))
            asking = { kind: "file", ask: String(e.ask), name: String(e.name ?? "a file"), size: Number(e.size ?? 0),
                       device: d ? (d.name || d.address) : (e.device || "A device") }
            giveUp.restart()
            asked()
        } else if (e.cancel !== undefined) {
            if (asking?.kind === "file" && asking.ask === String(e.cancel)) { asking = null; giveUp.stop(); ended() }
        } else if (e.received !== undefined) {
            say("Received " + String(e.received).split("/").pop(), String(e.received))
        } else if (e.failed !== undefined) {
            say("Couldn't receive " + e.failed, "The transfer stopped (out of range, or cancelled on the device).")
        }
    }
    Process {
        id: obex
        running: Toggles.has("bt-obex")
        command: ["bt-obex", "agent"]
        stdinEnabled: true
        stdout: SplitParser { onRead: line => root.obexLine(line) }
        onRunningChanged: if (!running && Toggles.has("bt-obex")) obexBack.start()
    }
    Timer { id: obexBack; interval: 3000; onTriggered: obex.running = Toggles.has("bt-obex") }

    // which device asks: bluetoothctl doesn't say, so the one pairing now, as Bluez knows it
    function device() {
        const d = Bluez.devices.find(x => x.pairing) ?? Bluez.byAddress(Bluez.pairingAddress)
        return d ? (d.name || d.address) : "A device"
    }

    property string buffer: ""
    function read(text) {
        const r = BtPrompt.read(buffer + text)
        buffer = r.rest
        for (const a of r.asks) {
            if (a.kind === "cancel") { if (asking) { asking = null; giveUp.stop(); ended() } continue }
            // a code to type on the device is shown, not answered
            asking = Object.assign({ device: device() }, a)
            if (a.kind !== "show") giveUp.restart()
            asked()
        }
    }
    Timer { id: giveUp; interval: 30000; onTriggered: root.no() }

    Process {
        id: agent
        running: root.available
        command: ["bluetoothctl", "--agent", "KeyboardDisplay"]
        stdinEnabled: true
        stdout: SplitParser { splitMarker: ""; onRead: data => root.read(data) }
        onStarted: write("default-agent\n")
        onRunningChanged: if (!running && root.available) comeBack.start()
    }
    Timer { id: comeBack; interval: 3000; onTriggered: agent.running = root.available }
}
