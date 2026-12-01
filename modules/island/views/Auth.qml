import QtQuick
import qs.modules.island
import qs.modules.components
import qs.modules.services

// What a program asked to do as root (polkit), and the password for it. Escape or Cancel refuses, and
// so does the view going away: a request nobody can see must not stay open.
Item {
    id: root

    readonly property var flow: Auth.flow
    // who will be authenticated: the identity the agent chose (the first the request lists), by whatever name it has
    readonly property string who: String(flow?.selectedIdentity?.displayName ?? flow?.selectedIdentity?.name ?? "")

    implicitWidth: 480
    implicitHeight: column.implicitHeight + 48
    Component.onDestruction: Auth.cancel()

    Column {
        id: column
        x: 24; y: 24
        width: parent.width - 48
        spacing: Config.spaceL

        Header {
            width: parent.width
            icon: "lock"
            title: "Authentication required"
            subtitle: "A program needs your permission"
            showBack: false
        }

        Rectangle {
            width: parent.width
            height: message.implicitHeight + 2 * Config.spaceM
            radius: Config.innerRadius
            color: Config.tile

            Label {
                id: message
                anchors { left: parent.left; right: parent.right; margins: Config.spaceM; verticalCenter: parent.verticalCenter }
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                text: root.flow ? root.flow.message : ""
            }
        }

        // what is being asked, by its name in polkit (what the policy file calls it), and as whom: to know a real request
        Label {
            visible: text !== ""
            width: parent.width
            wrapMode: Text.WrapAnywhere
            textFormat: Text.PlainText
            color: Config.dim
            font.family: Config.mono
            font.pixelSize: Config.small
            text: (root.flow?.actionId ?? "") + (root.who !== "" ? "\nas " + root.who : "")
        }

        Label {
            visible: text !== ""
            width: parent.width
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: root.flow ? root.flow.supplementaryMessage : ""
            color: root.flow?.supplementaryIsError ? Config.bad : Config.dim
        }

        SearchBar {
            id: password
            visible: root.flow?.isResponseRequired ?? false
            width: parent.width
            implicitHeight: 52
            icon: "key"
            placeholder: (root.flow?.inputPrompt ?? "").replace(/:\s*$/, "") || "Password"
            focus: true
            // it appears when the agent asks (a moment after the view): it takes the keyboard then
            onVisibleChanged: if (visible) field.forceActiveFocus()
            field.echoMode: root.flow?.responseVisible ? TextInput.Normal : TextInput.Password
            field.inputMethodHints: Qt.ImhSensitiveData
            onAccepted: root.send()
            onEscaped: Engine.close()
            // a refused password asks again: the field starts empty
            Connections {
                target: root.flow
                ignoreUnknownSignals: true
                function onIsResponseRequiredChanged() { password.text = "" }
            }
        }
        Label {
            visible: !password.visible
            text: "Waiting for the check to finish…"
            color: Config.dim
        }

        Row {
            spacing: Config.spaceM
            Pill { kind: "filled"; text: "Allow"; icon: "check"; enabled: password.visible; onClicked: root.send() }
            Pill { kind: "text"; text: "Cancel"; onClicked: Engine.close() }
        }

        KeyHints {
            width: parent.width
            keys: [["↵", "allow"], ["Esc", "cancel"]]
        }
    }

    function send() {
        if (password.text === "") return
        Auth.submit(password.text)
        password.text = ""
    }
}
