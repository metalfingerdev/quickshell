pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import qs.modules.components
import "BtError.js" as BtError
import "BtProfiles.js" as BtProfiles

// Devices discovery found that have no name of their own (just an address) are left out.
Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool enabled: adapter?.enabled ?? false
    readonly property bool blocked: adapter?.state === BluetoothAdapterState.Blocked
    readonly property bool scanning: adapter?.discovering ?? false

    function setEnabled(on) { off = !on; if (adapter) adapter.enabled = on }
    // Off stays off: BlueZ powers on any adapter it finds, so at a restart, after sleep or when bluetoothd comes back the
    // radio was on again. The choice is kept here, and an adapter that shows up while it is off is turned off; turning it
    // on elsewhere (bluetoothctl) is left alone. (Nihil-Shell found the same.)
    property bool off: false
    property Store store: Store {
        category: "bluetooth"
        property alias off: root.off
    }
    function keepOff() { if (off && adapter && adapter.enabled) adapter.enabled = false }
    onAdapterChanged: keepOff()
    Component.onCompleted: keepOff()

    readonly property var devices: {
        if (!adapter) return []
        return Array.from(adapter.devices.values)
            .filter(d => d.paired || (d.deviceName !== "" && d.deviceName !== d.address))
            .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
    }
    readonly property var connected: devices.filter(d => d.connected)
    // Connected or gone, as Blueman's applet says it: a notification (a click opens the Bluetooth view). Not for those already
    // connected as the shell starts, nor while the adapter goes off (every device goes with it).
    property var wasConnected: []
    property bool settled: false
    Timer { interval: 4000; running: true; onTriggered: { root.wasConnected = root.connected.map(d => d.address); root.settled = true } }
    onConnectedChanged: {
        const now = connected.map(d => d.address)
        if (settled && enabled) {
            for (const d of connected) if (!wasConnected.includes(d.address))
                tell((d.name || d.address) + " connected", d.batteryAvailable ? "Battery " + Math.round(d.battery * 100) + "%" : "")
            for (const a of wasConnected) if (!now.includes(a)) {
                const d = byAddress(a)
                tell((d ? d.name || a : a) + " disconnected", "")
            }
        }
        wasConnected = now
    }
    function tell(title, body) {
        if (Toggles.has("notify-send")) Quickshell.execDetached(["notify-send", "-a", "Bluetooth", "-i", "bluetooth", "-u", "low", title, body])
    }
    readonly property string icon: connected.length > 0 ? "bluetooth_connected" : enabled ? "bluetooth" : "bluetooth_disabled"

    readonly property string summary: {
        if (!available) return "No adapter"
        if (blocked) return "Blocked"
        if (!enabled) return "Off"
        if (connected.length === 1) return connected[0].name
        if (connected.length > 1) return connected.length + " devices connected"
        if (repairing) return "Pairing again: put " + repairing.name + " in pairing mode"
        return scanning ? "Searching…" : "Not connected"
    }

    // Only stopped by whoever started it, and by itself after 45 s: searching keeps the radio busy and costs battery.
    property bool ownScan: false
    Timer { interval: 45000; running: root.ownScan; onTriggered: root.scan(false) }
    function scan(on) {
        if (!adapter) return
        if (on && !scanning) { ownScan = true; adapter.discovering = true }
        if (!on && ownScan)  { ownScan = false; adapter.discovering = false }
    }

    function busy(d) { return d.pairing || d.state === BluetoothDeviceState.Connecting
                                        || d.state === BluetoothDeviceState.Disconnecting || (caller.running && caller.address === d.address) }
    function activate(d) {
        if (d.pairing) { d.cancelPair(); return }                  // a second click gives up on a pairing that does not finish
        if (busy(d)) return
        clearError()
        if (d.connected) call(d, "Disconnect")
        else if (d.paired) call(d, "Connect")
        else pair(d)
    }
    function forget(d) {
        if (failedAddress === d.address) clearError()
        d.forget()
    }

    // Connect, Disconnect and Pair go to BlueZ over D-Bus (dbus-send), not through Quickshell's methods, which drop BlueZ's
    // answer: the reason a connection failed comes back ("Error org.bluez.Error.Failed: br-connection-key-missing") and is
    // said in words (BtError.js). The state shown still comes from Quickshell's live properties. One call at a time.
    property string lastError: ""
    property string failure: ""            // BtError's kind: what the view offers to do about it
    property string failedAddress: ""
    function clearError() { lastError = ""; failure = ""; failedAddress = "" }
    function call(d, method) {
        if (caller.running || !d?.dbusPath) return
        caller.address = d.address
        caller.name = d.name || d.address
        caller.method = method
        caller.command = ["dbus-send", "--system", "--print-reply", "--reply-timeout=40000", "--dest=org.bluez",
                          String(d.dbusPath), "org.bluez.Device1." + method]
        caller.running = true
    }
    Process {
        id: caller
        property string address: ""
        property string name: ""
        property string method: ""
        stderr: StdioCollector { id: callerErr }
        onExited: code => {
            if (code === 0) {
                if (method === "Pair") root.paired(address)
                return
            }
            const k = BtError.kind(callerErr.text)
            if (k === "busy" || k === "connected") return            // under way, or done: nothing to say
            root.failure = k
            root.failedAddress = address
            root.lastError = BtError.sentence(k, name, BtError.said(callerErr.text))
        }
    }
    // a stale pairing waits to be acted on; the rest go after a while
    Timer { running: root.lastError !== "" && root.failure !== "keys" && root.failure !== "code"; interval: 12000; onTriggered: root.clearError() }
    // the device being paired from here, for the agent (bluetoothctl doesn't say who asks)
    readonly property string pairingAddress: caller.running && caller.method === "Pair" ? caller.address : ""
    function byAddress(a) { return adapter ? Array.from(adapter.devices.values).find(d => d.address === a) ?? null : null }
    // what the error line offers, by its kind
    function fix() {
        const d = byAddress(failedAddress)
        if (failure === "off") { setEnabled(true); clearError(); return }
        if (!d) { clearError(); return }
        if (failure === "keys" || failure === "code") repair(d)
        else { clearError(); call(d, d.paired ? "Connect" : "Pair") }
    }
    readonly property string fixLabel: failure === "off" ? "Turn on" : failure === "keys" || failure === "code" ? "Pair again" : failure !== "" ? "Try again" : ""

    // Pairing; once it has paired it is trusted (so it may come back by itself) and connected. Trusting one that is only
    // asking to pair would let it in before you said yes.
    function pair(d) { call(d, "Pair") }
    function paired(address) {
        const d = byAddress(address)
        if (!d) return
        d.trusted = true
        call(d, "Connect")
    }

    // Pair again: the pairing went stale (the device was paired elsewhere, Windows or a phone, and forgot this one). It is
    // forgotten, searched for, and paired as soon as it shows up again, in its pairing mode. 45 s, the search's own length.
    property var repairing: null           // { address, name }
    function repair(d) {
        repairing = { address: d.address, name: d.name || d.address }
        clearError()
        d.forget()
        scan(true)
        repairGiveUp.restart()
    }
    Timer {
        id: repairGiveUp
        interval: 45000
        onTriggered: {
            if (!root.repairing) return
            root.lastError = root.repairing.name + " didn't show up. Put it in pairing mode, then Pair again."
            root.failure = "other"
            root.repairing = null
        }
    }
    onDevicesChanged: {
        if (!repairing || caller.running) return
        const d = byAddress(repairing.address)
        if (!d || d.paired) return
        repairing = null
        repairGiveUp.stop()
        pair(d)
    }

    // A device's own name here (its Alias; Quickshell has no setter): Properties.Set over D-Bus, the name as an argument.
    // Empty puts back the name the device gives itself.
    function rename(d, name) {
        if (!d?.dbusPath || renamer.running) return
        renamer.command = ["dbus-send", "--system", "--print-reply", "--dest=org.bluez", String(d.dbusPath),
                           "org.freedesktop.DBus.Properties.Set", "string:org.bluez.Device1", "string:Alias",
                           "variant:string:" + String(name).replace(/[\r\n]/g, " ").trim().slice(0, 64)]
        renamer.running = true
    }
    Process { id: renamer }
    // Others can find this computer (discoverable, for as long as the adapter says, 3 min by BlueZ's default), and pair with it
    function setVisible(on) { if (adapter) adapter.discoverable = on }
    function setPairable(on) { if (adapter) adapter.pairable = on }

    // An audio device's profiles (high quality, or a headset with its microphone), as PipeWire has them: read from pw-dump
    // when its panel opens, set with wpctl. { id, current, profiles } or null (not an audio device, or not connected).
    property var profiles: null
    property string profilesFor: ""
    function readProfiles(address) {
        profilesFor = address ?? ""
        profiles = null
        if (profilesFor !== "" && !profileReader.running) profileReader.running = true
    }
    function setProfile(index) {
        if (!profiles || profileSetter.running) return
        profileSetter.command = ["wpctl", "set-profile", String(profiles.id), String(index)]
        profileSetter.running = true
    }
    Process {
        id: profileReader
        command: ["pw-dump"]
        stdout: StdioCollector { onStreamFinished: root.profiles = BtProfiles.read(text, root.profilesFor) }
    }
    Process { id: profileSetter; onExited: root.readProfiles(root.profilesFor) }

    // Send a file to a device (bt-obex send: Object Push through obexd), its progress in Activities
    readonly property bool canSend: Toggles.has("bt-obex")
    function sendFile(d, path) {
        const p = String(path ?? "").trim()
        if (!d || p === "" || sender.running) return
        sender.label = "Sending " + p.split("/").pop() + " to " + (d.name || d.address)
        sender.command = ["bt-obex", "send", d.address, p]
        Activities.start("bt-send", sender.label)
        sender.running = true
    }
    Process {
        id: sender
        property string label: ""
        property string error: ""
        stdout: SplitParser {
            onRead: line => {
                let e
                try { e = JSON.parse(line) } catch (err) { return }
                if (e.progress !== undefined && e.size > 0) Activities.progress("bt-send", e.progress / e.size)
                if (e.error !== undefined) sender.error = String(e.error)
            }
        }
        onRunningChanged: if (running) error = ""
        onExited: code => {
            Activities.finish("bt-send", code === 0 ? "done" : "failed")
            if (code !== 0) { root.failure = "other"; root.lastError = sender.label + ": " + (sender.error || "it stopped") }
        }
    }

    // Windows' pairings into Linux (nixos-dotfiles' bt-windows-keys, as root through pkexec: the island is the polkit agent),
    // for a machine that dual-boots: a device paired in both then works in both. What it did is said as it said it.
    readonly property bool canUseWindowsKeys: Toggles.has("bt-windows-keys")
    property string windowsResult: ""
    readonly property bool usingWindowsKeys: windowsKeys.running
    function useWindowsKeys() {
        if (windowsKeys.running) return
        windowsResult = ""
        windowsKeys.running = true
    }
    Process {
        id: windowsKeys
        command: ["pkexec", "/run/current-system/sw/bin/bt-windows-keys"]
        stdout: StdioCollector { id: windowsOut }
        onExited: code => {
            const said = windowsOut.text.trim()
            root.windowsResult = code === 126 || code === 127 ? "Not done: the password was refused or cancelled."
                               : said !== "" ? said : code === 0 ? "Nothing to do." : "It stopped (" + code + ")."
        }
    }

    function status(d) {
        if (caller.running && caller.address === d.address)
            return caller.method === "Pair" ? "Pairing…" : caller.method === "Disconnect" ? "Disconnecting…" : "Connecting…"
        if (d.pairing) return "Pairing…"
        if (d.state === BluetoothDeviceState.Connecting) return "Connecting…"
        if (d.state === BluetoothDeviceState.Disconnecting) return "Disconnecting…"
        if (d.connected) return "Connected" + (d.batteryAvailable ? " · " + Math.round(d.battery * 100) + "%" : "")
        return d.paired ? "Paired" : "New · click to pair"
    }
}
