pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.modules.components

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
    readonly property string icon: connected.length > 0 ? "bluetooth_connected" : enabled ? "bluetooth" : "bluetooth_disabled"

    readonly property string summary: {
        if (!available) return "No adapter"
        if (blocked) return "Blocked"
        if (!enabled) return "Off"
        if (connected.length === 1) return connected[0].name
        if (connected.length > 1) return connected.length + " devices connected"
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
                                        || d.state === BluetoothDeviceState.Disconnecting }
    function activate(d) {
        if (d.pairing) { d.cancelPair(); return }                  // a second click gives up on a pairing that does not finish
        if (busy(d)) return
        lastError = ""
        if (d.connected) d.disconnect()
        else if (d.paired) tryConnect(d)
        else pair(d)
    }
    function forget(d) { if (pending === d) pending = null; if (attempt === d) attempt = null; d.forget() }

    // A connection that starts and ends disconnected did not work: say so (BlueZ's own reason is not passed on).
    property string lastError: ""
    property var attempt: null
    property bool attemptSeen: false
    function tryConnect(d) { attempt = d; attemptSeen = false; d.connect() }
    Connections {
        target: root.attempt
        function onStateChanged() {
            const d = root.attempt
            if (!d) return
            if (d.state === BluetoothDeviceState.Connecting) root.attemptSeen = true
            else if (d.connected) root.attempt = null
            else if (root.attemptSeen && d.state === BluetoothDeviceState.Disconnected) {
                root.lastError = (d.name || d.address) + ": couldn't connect. Is it on and in range?"
                root.attempt = null
            }
        }
    }
    Timer { running: root.lastError !== ""; interval: 6000; onTriggered: root.lastError = "" }

    // A device is trusted (so it may reconnect by itself) only once it has paired: trusting one that is only
    // asking to pair would let it in before you said yes. Then it is connected.
    property var pending: null
    function pair(d) { pending = d; d.pair() }
    Connections {
        target: root.pending
        function onPairedChanged() {
            if (root.pending.paired) { root.pending.trusted = true; root.pending.connect() }
            root.pending = null
        }
        function onPairingChanged() {                       // gave up or was refused
            if (!root.pending.pairing && !root.pending.paired) root.pending = null
        }
    }

    function status(d) {
        if (d.pairing) return "Pairing…"
        if (d.state === BluetoothDeviceState.Connecting) return "Connecting…"
        if (d.state === BluetoothDeviceState.Disconnecting) return "Disconnecting…"
        if (d.connected) return "Connected" + (d.batteryAvailable ? " · " + Math.round(d.battery * 100) + "%" : "")
        return d.paired ? "Paired" : "New · click to pair"
    }
}
