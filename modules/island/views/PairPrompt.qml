import QtQuick
import qs.modules.island
import qs.modules.components
import qs.modules.services

// What a Bluetooth device asks while pairing (services/BtAgent.qml, in Blueman's applet's place): a code to compare, a PIN
// or a passkey to type, whether it may pair or use a service, or a code to type on the device. Escape or Don't declines, and
// so does the view going away while it asks: a question nobody can see is not left open.
Item {
    id: root

    readonly property var ask: BtAgent.asking
    readonly property string kind: ask?.kind ?? ""
    readonly property bool typed: kind === "pin" || kind === "passkey"
    readonly property bool shown: kind === "show"

    implicitWidth: 480
    implicitHeight: column.implicitHeight + 48
    Component.onDestruction: if (BtAgent.asking && !shown) BtAgent.no()

    function allow() {
        if (typed) { if (field.text !== "") BtAgent.answer(field.text) }
        else if (shown) { BtAgent.asking = null; Engine.close() }
        else BtAgent.yes()
    }

    Column {
        id: column
        x: 24; y: 24
        width: parent.width - 48
        spacing: Config.spaceL

        Header {
            width: parent.width
            icon: "bluetooth"
            title: root.kind === "file" ? "A file" : "Pairing"
            subtitle: root.ask?.device ?? ""
            showBack: false
        }

        Note {
            width: parent.width
            font.pixelSize: Config.body
            color: Config.text
            text: root.kind === "confirm" ? "Does " + (root.ask?.device ?? "the device") + " show this code?"
                : root.kind === "authorize" ? (root.ask?.device ?? "A device") + " wants to pair with this computer."
                : root.kind === "service" ? (root.ask?.device ?? "A device") + " wants to use a service (" + (root.ask?.code ?? "") + ")."
                : root.kind === "pin" ? "Type the PIN for " + (root.ask?.device ?? "the device") + " (often 0000 or 1234)."
                : root.kind === "passkey" ? "Type the 6-digit number " + (root.ask?.device ?? "the device") + " shows."
                : root.kind === "show" ? "Type this code on " + (root.ask?.device ?? "the device") + ", then Enter there."
                : root.kind === "file" ? (root.ask?.device ?? "A device") + " wants to send you " + (root.ask?.name ?? "a file")
                                         + (root.ask?.size > 0 ? " (" + Math.max(1, Math.round(root.ask.size / 1024)) + " KB)" : "")
                                         + ". It goes to Downloads/Bluetooth."
                : "Waiting…"
        }

        // the code to compare, or to type on the device: big, in a tile of its own
        Rectangle {
            visible: root.kind === "confirm" || root.shown
            width: parent.width
            height: code.implicitHeight + 2 * Config.spaceL
            radius: Config.cardRadius
            color: Config.tile
            Label {
                id: code
                anchors.centerIn: parent
                text: root.ask?.code ?? ""
                font.family: Config.mono
                font.pixelSize: Config.headline
                font.letterSpacing: 4
            }
        }

        SearchBar {
            id: field
            visible: root.typed
            width: parent.width
            implicitHeight: 52
            icon: "key"
            placeholder: root.kind === "pin" ? "PIN" : "Passkey"
            focus: true
            onVisibleChanged: if (visible) { text = ""; field.forceActiveFocus() }
            onAccepted: root.allow()
            onEscaped: BtAgent.no()
        }

        Row {
            spacing: Config.spaceM
            Pill {
                kind: "filled"
                icon: "check"
                text: root.shown ? "Done" : root.typed ? "Send" : root.kind === "confirm" ? "It matches" : root.kind === "file" ? "Accept" : "Allow"
                enabled: !root.typed || field.text !== ""
                focus: !root.typed
                onClicked: root.allow()
            }
            Pill { visible: !root.shown; kind: "text"; text: "Don't"; onClicked: BtAgent.no() }
        }

        KeyHints {
            width: parent.width
            keys: [["↵", root.shown ? "done" : "allow"], ["Esc", "don't"]]
        }
    }
}
