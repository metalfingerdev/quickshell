import QtQuick
import Quickshell
import Quickshell.Networking
import qs.modules.island
import qs.modules.components
import qs.modules.services
import qs.modules.parts

// While a panel is open the list keeps its order, so nothing moves under you.
Panel {
    id: root

    readonly property int tileH: 72
    readonly property int maxRows: 4

    property var selected: null
    property bool details: false
    // the list's order when that panel opened; networks that vanish since drop out, new ones wait
    property var frozen: []
    readonly property var shown: selected ? frozen.filter(n => Net.networks.includes(n)) : Net.networks
    readonly property bool asking: selected !== null && !selected.connected
    readonly property bool connecting: selected !== null && (Net.attempt === selected || Net.busy(selected))

    // a password typed for one network is never left in the field for the next
    function open(n) { password.text = ""; frozen = Net.networks.slice(); selected = n }
    function close()  { password.text = ""; selected = null; armedForget = false }
    // Forget asks twice, as the island's other undo-less buttons do
    property bool armedForget: false
    Timer { id: disarmForget; interval: 3000; onTriggered: root.armedForget = false }

    // a hidden network: the name, and a password unless it is open
    property bool hiddenOpen: false
    property bool hiddenSecured: true
    function closeHidden() { hiddenOpen = false; hiddenName.text = ""; hiddenPass.text = "" }
    function joinHidden() {
        if (hiddenName.text.trim() === "" || (hiddenSecured && !Net.validPsk(hiddenPass.text))) return
        Net.joinHidden(hiddenName.text, hiddenSecured ? hiddenPass.text : "")
        closeHidden()
    }

    function choose(n) {
        if (selected === n) { close(); return }
        if (n.connected || Net.needsPassword(n) || Net.needsSetup(n)) { open(n); return }
        close()
        if (!Net.busy(n)) Net.connect(n)
    }
    function status(n) {
        if (Net.attempt === n || Net.busy(n)) return n.connected ? "Disconnecting…" : "Connecting…"
        if (n.connected) return "Connected"
        const kind = Net.securityName(n)
        return n.known ? "Saved  ·  " + kind : Net.weak(n) ? kind + (n.security === WifiSecurityType.Open ? "  ·  not encrypted" : "  ·  weak") : kind
    }

    // the open network came up (password panel) or went down (actions panel): that panel is done
    Connections {
        target: root.selected
        function onConnectedChanged() { root.close() }
    }
    // focus the field as soon as it appears, and again after a failed try
    onAskingChanged: if (asking) password.forceActiveFocus()
    onConnectingChanged: if (asking && !connecting) password.forceActiveFocus()

    Component.onCompleted: { Net.scan(true); Net.readDetails(); Net.readVpns() }
    Component.onDestruction: Net.scan(false)

    // Escape closes the panel first (the field has its own); otherwise it goes on to "back"
    Keys.onEscapePressed: event => { if (root.selected) { root.close(); Engine.key() } else event.accepted = false }

    implicitWidth: 720

    icon: "language"
    title: "Internet"
    subtitle: Net.attempt ? "Connecting to " + Net.attempt.name + "…" : Net.summary
    spacing: Config.spaceL
    keys: [["1–9", "a network"], ["W", "Wi-Fi on/off"], ["H", "hidden network"], ["I", "details"], ["N", "manager"], ["⌫", "back"], ["Esc", root.selected ? "close the panel" : "close"]]
    // everything else (proxy, a fixed address, enterprise networks, bridges) is in NetworkManager's own text interface
    actions: Pill {
        visible: Defaults.usable("network")
        icon: "terminal"
        text: Defaults.label("network")
        shortcut: "n"
        onClicked: Engine.closeThen(() => Defaults.run("network"))
    }

    ListSection {
        ListEntry {
            flat: true
            focus: !Net.wifiEnabled || Net.networks.length === 0
            lit: Net.wifiEnabled
            icon: Net.wifiEnabled ? "wifi" : "wifi_off"
            title: "Wi-Fi"
            subtitle: Net.wifiBlocked ? "Blocked by a hardware switch or rfkill"
                    : !Net.wifiEnabled ? "Off" : Net.current ? Net.current.name : "On"
            shortcut: "w"
            enabled: Net.available && !Net.wifiBlocked
            onClicked: Net.setWifi(!Net.wifiEnabled)
        }
        ListEntry {
            flat: true
            visible: Net.ethernet
            height: visible ? implicitHeight : 0
            activeFocusOnTab: false
            lit: Net.ethernet
            icon: "lan"
            title: "Ethernet"
            subtitle: Net.linkSpeed > 0 ? "Connected  ·  " + Net.linkSpeed + " Mb/s" : "Connected"
        }
    }

    EmptyState {
        visible: title !== ""
        width: parent.width
        compact: true
        icon: !Net.wifiEnabled ? "wifi_off" : "wifi_find"
        title: !Net.available ? "NetworkManager isn't running"
             : Net.wifi === null ? "No Wi-Fi device"
             : !Net.wifiEnabled ? "Turn Wi-Fi on to see networks"
             : Net.networks.length === 0 ? "Searching…" : ""
    }

    // known networks first, as System Settings has them; each row opens the panel below
    ScrollList {
        id: list
        visible: Net.wifiEnabled && root.shown.length > 0
        width: parent.width
        maxHeight: Math.min(6 * 68 + 2 * 48 + 2 * inset, Engine.room - 420)

        Column {
            width: list.innerWidth
            spacing: Config.spaceM

            component NetworkRow: ListEntry {
                id: row
                required property var net
                required property int number
                flat: true
                focus: number === 0
                lit: net.connected
                icon: Net.glyph(net.signalStrength)
                title: net.name
                subtitle: root.status(net)
                shortcut: number < 9 ? String(number + 1) : ""
                active: root.selected === net
                onClicked: root.choose(net)

                Icon { visible: net.connected; name: "check"; size: 20; color: Config.primary }
                Icon { visible: Net.secured(net); name: "lock"; size: 16; color: Config.dim }
            }

            ListSection {
                title: "My networks"
                visible: mine.count > 0
                Repeater {
                    id: mine
                    model: ScriptModel { values: Net.wifiEnabled ? root.shown.filter(n => n.known || n.connected) : []; objectProp: "name" }
                    NetworkRow { required property var modelData; required property int index; net: modelData; number: index }
                }
            }
            ListSection {
                title: "Other networks"
                visible: other.count > 0
                Repeater {
                    id: other
                    model: ScriptModel { values: Net.wifiEnabled ? root.shown.filter(n => !(n.known || n.connected)) : []; objectProp: "name" }
                    NetworkRow { required property var modelData; required property int index; net: modelData; number: index + mine.count }
                }
            }
        }
    }

    ListSection {
        visible: Net.wifiEnabled && Net.wifi !== null
        ListEntry {
            flat: true
            icon: "add"
            title: "Join a hidden network"
            subtitle: Net.joining ? "Joining…" : "Its name is not announced: type it"
            shortcut: "h"
            onClicked: { root.hiddenOpen = !root.hiddenOpen; if (root.hiddenOpen) hiddenName.field.forceActiveFocus() }
        }
    }
    Rectangle {
        visible: root.hiddenOpen
        width: parent.width
        height: hiddenColumn.implicitHeight + 32
        radius: Config.cardRadius
        color: Config.tile

        Column {
            id: hiddenColumn
            x: 16; y: 16
            width: parent.width - 32
            spacing: Config.spaceM

            SearchBar {
                id: hiddenName
                width: parent.width
                implicitHeight: 52
                icon: "wifi"
                placeholder: "Network name"
                fieldSize: Config.body + 1
                onKey: Engine.key()
                onEscaped: root.closeHidden()
                onAccepted: root.hiddenSecured ? hiddenPass.field.forceActiveFocus() : root.joinHidden()
            }
            Segmented {
                width: parent.width
                options: [{ key: "wpa", label: "Password (WPA)", icon: "lock" }, { key: "open", label: "Open", icon: "lock_open" }]
                current: root.hiddenSecured ? "wpa" : "open"
                onPicked: key => root.hiddenSecured = key === "wpa"
            }
            SearchBar {
                id: hiddenPass
                visible: root.hiddenSecured
                width: parent.width
                implicitHeight: 52
                icon: "key"
                placeholder: "Password"
                fieldSize: Config.body + 1
                field.echoMode: TextInput.Password
                field.inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                onKey: Engine.key()
                onEscaped: root.closeHidden()
                onAccepted: root.joinHidden()
            }
            Row {
                spacing: Config.spaceM
                Pill {
                    implicitHeight: 52
                    kind: "filled"
                    text: "Join"
                    enabled: hiddenName.text.trim() !== "" && (!root.hiddenSecured || Net.validPsk(hiddenPass.text)) && !Net.joining
                    onClicked: root.joinHidden()
                }
                Pill { implicitHeight: 52; kind: "text"; text: "Cancel"; onClicked: root.closeHidden() }
            }
        }
    }

    // VPNs NetworkManager has (wireguard and the others), each switched with a click
    ListSection {
        title: "VPN"
        visible: Net.vpns.length > 0
        Repeater {
            model: Net.vpns
            ListEntry {
                required property var modelData
                flat: true
                lit: modelData.active
                icon: "vpn_key"
                title: modelData.name
                subtitle: modelData.active ? "Connected" : modelData.type === "wireguard" ? "WireGuard, off" : "Off"
                onClicked: Net.toggleVpn(modelData)
            }
        }
    }

    Rectangle {
        visible: root.selected !== null
        width: parent.width
        height: panel.implicitHeight + 32
        radius: Config.cardRadius
        color: Config.tile

        Column {
            id: panel
            x: 16; y: 16
            width: parent.width - 32
            spacing: Config.spaceM

            Label {
                leftPadding: Config.spaceXs
                text: !root.selected ? "" : root.asking ? "Connect to " + root.selected.name : root.selected.name
                font.pixelSize: Config.large
                font.weight: Font.Medium
            }

            // Enterprise and WEP networks are not joined with a password
            Label {
                visible: root.asking && root.selected !== null && Net.needsSetup(root.selected)
                width: parent.width
                wrapMode: Text.Wrap
                color: Config.dim
                text: root.selected && Net.securityName(root.selected) === "WEP"
                    ? "WEP is not safe and is not set up here. Use nmtui or nm-connection-editor if you must."
                    : "This network needs more than a password (a username or a certificate). Set it up in nmtui or nm-connection-editor, then it shows here as saved."
            }
            Pill {
                visible: root.asking && root.selected !== null && Net.needsSetup(root.selected)
                implicitHeight: 52
                kind: "text"
                text: "Close"
                onClicked: root.close()
            }

            Row {
                visible: root.asking && root.selected !== null && !Net.needsSetup(root.selected)
                width: parent.width
                spacing: Config.spaceM

                Rectangle {
                    width: parent.width - join.width - cancel.width - 2 * parent.spacing
                    height: 52
                    radius: height / 2
                    color: Config.raised
                    border.width: password.activeFocus ? 2 : 0
                    border.color: Config.primary

                    TextInput {
                        id: password
                        anchors { fill: parent; leftMargin: Config.spaceXl; rightMargin: Config.spaceXl }
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                        passwordMaskDelay: 0
                        enabled: !root.connecting
                        color: Config.text
                        font.family: Config.font
                        font.pixelSize: Config.large
                        clip: true

                        // the field accepts its keys, so ViewLoader never sees them: report them here
                        Keys.onPressed: event => { Engine.key(); event.accepted = false }
                        Keys.onReturnPressed: join.activate()
                        Keys.onEnterPressed:  join.activate()
                        Keys.onEscapePressed: root.close()

                        Text {
                            textFormat: Text.PlainText
                            visible: password.text === ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.connecting ? "Connecting…" : "Password"
                            color: Config.dim
                            font: password.font
                        }
                    }
                }
                Pill {
                    id: join
                    implicitHeight: 52
                    kind: "filled"
                    text: root.connecting ? "Connecting…" : "Connect"
                    enabled: Net.validPsk(password.text) && !root.connecting      // WPA: 8 to 63 characters, or the 64-digit key
                    onClicked: {
                        Net.connect(root.selected, password.text)
                        password.text = ""
                    }
                }
                Pill {
                    id: cancel
                    implicitHeight: 52
                    kind: "text"
                    text: "Cancel"
                    onClicked: root.close()
                }
            }

            Row {
                visible: root.selected !== null && !root.asking
                spacing: Config.spaceM

                Pill {
                    implicitHeight: 52
                    icon: "link_off"
                    text: "Disconnect"
                    shortcut: "x"
                    onClicked: Net.disconnect(root.selected)
                }
                Pill {
                    implicitHeight: 52
                    icon: "delete"
                    shortcut: "f"
                    kind: root.armedForget ? "filled" : "tonal"
                    text: root.armedForget ? "Again to forget" : "Forget"
                    onClicked: {
                        if (!root.armedForget) { root.armedForget = true; disarmForget.restart(); return }
                        Net.forget(root.selected)
                        root.close()
                    }
                }
                Pill {
                    implicitHeight: 52
                    kind: "text"
                    text: "Cancel"
                    onClicked: root.close()
                }
            }
        }
    }

    // Noctalia's info, out of the way: the row opens it, and a value copies with a click
    ListEntry {
        visible: Net.details.length > 0
        width: parent.width
        filled: true
        icon: "info"
        title: "Details"
        subtitle: Net.details.map(d => d.device + "  " + d.facts[0][1].split("/")[0]).join("  ·  ")
        shortcut: "i"
        onClicked: root.details = !root.details

        Icon { name: root.details ? "expand_less" : "expand_more"; size: 22; color: Config.dim }
    }
    Repeater {
        model: root.details ? Net.details : []

        Rectangle {
            id: card
            required property var modelData
            width: parent.width
            height: facts.implicitHeight + 2 * Config.spaceM
            radius: Config.innerRadius + 4
            color: Config.tile

            Column {
                id: facts
                x: Config.spaceL
                y: Config.spaceM
                width: parent.width - 2 * Config.spaceL

                SectionLabel { text: card.modelData.device + (card.modelData.connection ? "  ·  " + card.modelData.connection : "") }
                Repeater {
                    model: card.modelData.facts

                    Item {
                        id: fact
                        required property var modelData
                        width: facts.width
                        height: 32
                        activeFocusOnTab: true
                        function activate() { Toggles.launch(["wl-copy", "--", fact.modelData[1]]); done.restart() }
                        Accessible.role: Accessible.Button
                        Accessible.name: "Copy " + fact.modelData[0]
                        Accessible.onPressAction: activate()
                        FocusRing { on: fact.activeFocus && Config.focusVisible }

                        Label { anchors.verticalCenter: parent.verticalCenter; width: 4 * Config.spaceXl; text: fact.modelData[0]; color: Config.dim }
                        Label {
                            anchors { left: parent.left; leftMargin: 4 * Config.spaceXl; right: copied.left; verticalCenter: parent.verticalCenter }
                            text: fact.modelData[1]
                            elide: Text.ElideRight
                            font.family: Config.mono
                        }
                        Icon {
                            id: copied
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            visible: copyArea.containsMouse || done.running || fact.activeFocus
                            name: done.running ? "check" : "content_copy"
                            color: done.running ? Config.good : Config.dim
                        }
                        ClickArea {
                            id: copyArea
                            onClicked: fact.activate()
                        }
                        Timer { id: done; interval: 1500 }
                    }
                }
            }
        }
    }

    Label {
        visible: Net.lastError !== ""
        width: parent.width
        leftPadding: Config.spaceM
        text: Net.lastError
        elide: Text.ElideRight
        color: Config.bad
    }
}
