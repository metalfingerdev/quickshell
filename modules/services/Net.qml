pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Io
import "Nmcli.js" as Nmcli

// Networks sort by signal in quarters, which keeps the order from reshuffling on every scan.
// Scanning costs power, so it only runs while someone holds a scan(true).
// A failed first attempt leaves a broken profile behind: it is forgotten.
Singleton {
    id: root

    readonly property bool available: Networking.backend !== NetworkBackendType.None

    readonly property var devices: Array.from(Networking.devices.values)
    readonly property var wifi:  devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired) ?? null

    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiBlocked: !Networking.wifiHardwareEnabled   // rfkill / hardware switch
    function setWifi(on) { Networking.wifiEnabled = on }

    readonly property var networks: {
        if (!wifi) return []
        return Array.from(wifi.networks.values)
            .filter(n => n.name !== "")
            .sort((a, b) => (b.connected - a.connected)
                         || (Math.floor(b.signalStrength * 4) - Math.floor(a.signalStrength * 4))
                         || a.name.localeCompare(b.name))
    }
    readonly property var current: networks.find(n => n.connected) ?? null

    readonly property bool ethernet: wired?.connected ?? false
    readonly property int linkSpeed: wired?.linkSpeed ?? 0                // Mb/s

    // What each connected device is on the network: Quickshell.Networking has no addresses, so nmcli,
    // read when the Network view asks. In terse mode nmcli escapes the colons inside a value.
    property var details: []
    function readDetails() { detailsProc.running = true }
    onSummaryChanged: if (details.length > 0) readDetails()
    Process {
        id: detailsProc
        command: ["nmcli", "-t", "-f", "GENERAL.DEVICE,GENERAL.TYPE,GENERAL.CONNECTION,GENERAL.HWADDR,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS",
                  "device", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const block of text.split("\n\n")) {
                    const f = {}
                    for (const line of block.split("\n")) {
                        const i = line.indexOf(":")
                        if (i < 0) continue
                        const key = line.slice(0, i).replace(/\[\d+\]$/, ""), value = line.slice(i + 1).replace(/\\:/g, ":")
                        if (value !== "") f[key] = f[key] ? f[key] + ", " + value : value
                    }
                    if (f["IP4.ADDRESS"] && f["GENERAL.TYPE"] !== "loopback")
                        out.push({ device: f["GENERAL.DEVICE"], connection: f["GENERAL.CONNECTION"] ?? "",
                                   facts: [["Address", f["IP4.ADDRESS"]], ["Gateway", f["IP4.GATEWAY"] ?? ""],
                                           ["DNS", f["IP4.DNS"] ?? ""], ["Hardware", f["GENERAL.HWADDR"] ?? ""]].filter(x => x[1] !== "") })
                }
                root.details = out
            }
        }
    }

    readonly property string summary: {
        if (!available) return "NetworkManager isn't running"
        if (current) return current.name
        if (ethernet) return "Ethernet"
        if (wifiBlocked) return "Wi-Fi is blocked"
        if (!wifiEnabled) return "Wi-Fi is off"
        return "Not connected"
    }

    function glyph(strength) {
        if (strength >= 0.75) return "signal_wifi_4_bar"
        if (strength >= 0.5)  return "network_wifi_3_bar"
        if (strength >= 0.25) return "network_wifi_2_bar"
        if (strength > 0)     return "network_wifi_1_bar"
        return "signal_wifi_0_bar"
    }
    readonly property string icon: current ? glyph(current.signalStrength)
                                 : ethernet ? "lan" : !wifiEnabled ? "wifi_off" : "wifi_find"

    // Counted, so two holders can't switch it off under each other.
    property int scanners: 0
    function scan(on) { scanners = Math.max(0, scanners + (on ? 1 : -1)) }
    Binding {
        when: root.wifi !== null
        target: root.wifi
        property: "scannerEnabled"
        value: root.scanners > 0 && root.wifiEnabled
    }

    function secured(n)      { return n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe }
    // What the network's security is, in the words on the router. Enterprise networks (a username, a certificate) and WEP
    // are not something a password field can join: they are set up in NetworkManager's own tools.
    function securityName(n) {
        switch (n.security) {
        case WifiSecurityType.Open: return "Open"
        case WifiSecurityType.Owe: return "Open, encrypted"
        case WifiSecurityType.Sae: return "WPA3"
        case WifiSecurityType.Wpa2Psk: return "WPA2"
        case WifiSecurityType.WpaPsk: return "WPA"
        case WifiSecurityType.Wpa2Eap: case WifiSecurityType.WpaEap: return "WPA Enterprise"
        case WifiSecurityType.Wpa3SuiteB192: return "WPA3 Enterprise"
        case WifiSecurityType.StaticWep: case WifiSecurityType.DynamicWep: return "WEP"
        case WifiSecurityType.Leap: return "LEAP"
        }
        return "Secured"
    }
    // a network that gives away what you send, or hardly protects it
    function weak(n) { return n.security === WifiSecurityType.Open || n.security === WifiSecurityType.StaticWep
                           || n.security === WifiSecurityType.DynamicWep || n.security === WifiSecurityType.WpaPsk }
    function unsupported(n) {
        return [WifiSecurityType.Wpa2Eap, WifiSecurityType.WpaEap, WifiSecurityType.Wpa3SuiteB192, WifiSecurityType.StaticWep,
                WifiSecurityType.DynamicWep, WifiSecurityType.Leap].includes(n.security)
    }
    // a password of the kind WPA takes: 8 to 63 characters, or exactly 64 hex digits (the key itself)
    function validPsk(t) { return (t.length >= 8 && t.length <= 63) || /^[0-9a-fA-F]{64}$/.test(t) }
    // a secured network NetworkManager has no saved profile for: ask for the password first
    function needsPassword(n) { return secured(n) && !n.known && !unsupported(n) }
    // one that needs more than a password: say so, and where to do it
    function needsSetup(n) { return !n.known && unsupported(n) }
    function busy(n)          { return n.stateChanging }

    function disconnect(n)    { n.disconnect() }
    function forget(n)        { n.forget() }

    // A hidden network is joined by name, which Quickshell.Networking cannot do: nmcli. A password goes in on its standard
    // input (`--ask`), never in the arguments, where every program could read it.
    property bool joining: false
    function joinHidden(ssid, psk) {
        const name = String(ssid).trim()
        if (joining || name === "") return
        lastError = ""
        joining = true
        joiner.name = name
        joiner.secret = psk ?? ""
        joiner.errText = ""
        joiner.command = joiner.secret !== "" ? ["nmcli", "--ask", "device", "wifi", "connect", name, "hidden", "yes"]
                                              : ["nmcli", "device", "wifi", "connect", name, "hidden", "yes"]
        joiner.running = true
    }
    Process {
        id: joiner
        property string name: ""
        property string secret: ""
        property string errText: ""
        stdinEnabled: true
        onStarted: if (secret !== "") { write(secret + "\n"); secret = "" }
        stderr: StdioCollector { onStreamFinished: joiner.errText = text }
        stdout: StdioCollector { onStreamFinished: if (joiner.errText === "") joiner.errText = text }
        onExited: code => {
            secret = ""
            Qt.callLater(() => {
                root.joining = false
                if (code !== 0) root.lastError = joiner.name + ": " + (joiner.errText.trim().split("\n").pop().replace(/^Error: /, "") || "couldn't join")
                root.readVpns()
            })
        }
    }

    // VPNs NetworkManager has: nmcli lists them (a colon inside a name is written \: in terse mode), `up` and `down` switch them.
    property var vpns: []
    function readVpns() { if (!vpnList.running) vpnList.running = true }
    Process {
        id: vpnList
        command: ["nmcli", "-t", "-f", "NAME,TYPE,ACTIVE", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.vpns = Nmcli.vpns(text)
            }
        }
    }
    function toggleVpn(v) {
        if (vpnAct.running) return
        lastError = ""
        vpnAct.name = v.name
        vpnAct.command = ["nmcli", "connection", v.active ? "down" : "up", "id", v.name]
        vpnAct.running = true
    }
    Process {
        id: vpnAct
        property string name: ""
        stderr: StdioCollector { id: vpnErr }
        onExited: code => {
            Qt.callLater(() => {
                if (code !== 0) root.lastError = vpnAct.name + ": " + (vpnErr.text.trim().split("\n").pop().replace(/^Error: /, "") || "couldn't switch")
                root.readVpns()
            })
        }
    }

    property var attempt: null
    property bool attemptWasKnown: false
    property string lastError: ""
    property int errorMs: 6000

    function connect(n, psk) {
        lastError = ""
        attempt = n
        attemptWasKnown = n.known
        if (psk) n.connectWithPsk(psk); else n.connect()
    }

    Connections {
        target: root.attempt
        function onConnectedChanged() { if (root.attempt.connected) root.attempt = null }
        function onConnectionFailed(reason) {
            root.lastError = root.attempt.name + ": " + root.failure(reason)
            if (!root.attemptWasKnown) root.attempt.forget()
            root.attempt = null
        }
    }
    Timer {
        running: root.lastError !== ""
        interval: root.errorMs
        onTriggered: root.lastError = ""
    }

    function failure(reason) {
        if (reason === ConnectionFailReason.NoSecrets) return "Wrong password"
        if (reason === ConnectionFailReason.WifiAuthTimeout) return "Timed out"
        if (reason === ConnectionFailReason.WifiNetworkLost) return "Network lost"
        return "Couldn't connect"
    }
}
