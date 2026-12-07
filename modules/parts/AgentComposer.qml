import QtQuick
import qs.modules.components
import qs.modules.services

// Where you ask the agent, after Claude's: one rounded card with the field, and under it one row. A `+` for what it
// may do (search the web, think first, how far it may go), a pill for the repository when it works in one, the model at
// the right, and the send button, which is the stop button while it answers. Nothing else of the agent's settings is
// on show: they are in the menus.
Rectangle {
    id: root

    property alias text: input.text
    property string placeholder: "Ask anything"
    readonly property bool busy: Agent.busy
    readonly property bool hasText: input.text.trim() !== ""
    readonly property real lineH: Math.ceil(Config.body * 1.5)
    signal submit()
    signal stop()
    signal newChat()
    signal toggleFull()
    signal escaped()
    signal backspaceEmpty()
    signal key()

    function focusField() { input.forceActiveFocus() }

    implicitWidth: 640
    implicitHeight: column.implicitHeight + 2 * Config.spaceM
    radius: Config.cardRadius
    color: Config.tile
    border.width: input.activeFocus ? 2 : 1
    border.color: input.activeFocus ? Config.primary : Config.divider
    Behavior on border.color { ColorAnimation { duration: Config.durationFast } }

    MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.IBeamCursor; onClicked: input.forceActiveFocus() }

    Column {
        id: column
        x: Config.spaceL; y: Config.spaceM
        width: parent.width - 2 * Config.spaceL
        spacing: Config.spaceS

        // grows with what is typed, to six lines, then scrolls
        Flickable {
            id: flick
            width: parent.width
            height: Math.min(Math.max(input.contentHeight, root.lineH), 6 * root.lineH)
            contentWidth: width
            contentHeight: input.contentHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            TextEdit {
                id: input
                width: flick.width
                focus: true
                activeFocusOnTab: true
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                color: Config.text
                selectionColor: Config.secondary
                selectedTextColor: Config.secondaryInk
                font.family: Config.font
                font.pixelSize: Config.body + 1
                inputMethodHints: Qt.ImhMultiLine
                // keep the cursor in view as the text grows past six lines
                onCursorRectangleChanged: {
                    const r = cursorRectangle
                    if (r.y < flick.contentY) flick.contentY = r.y
                    else if (r.y + r.height > flick.contentY + flick.height) flick.contentY = r.y + r.height - flick.height
                }
                Accessible.role: Accessible.EditableText
                Accessible.name: root.placeholder

                Keys.onPressed: event => {
                    root.key()
                    const ctrl = event.modifiers & Qt.ControlModifier
                    if (ctrl && event.key === Qt.Key_N) { root.newChat(); event.accepted = true; return }
                    if (ctrl && event.key === Qt.Key_F) { root.toggleFull(); event.accepted = true; return }
                    if (ctrl && event.key === Qt.Key_C && root.busy && input.selectedText === "") { root.stop(); event.accepted = true; return }
                    switch (event.key) {
                    case Qt.Key_Return: case Qt.Key_Enter:
                        if (event.modifiers & Qt.ShiftModifier) { event.accepted = false; return }      // a new line
                        root.submit(); event.accepted = true; return
                    case Qt.Key_Escape: root.escaped(); event.accepted = true; return
                    case Qt.Key_Backspace:
                        if (text.length === 0) { root.backspaceEmpty(); event.accepted = true; return }
                    }
                    event.accepted = false
                }

                Text {
                    textFormat: Text.PlainText
                    visible: input.text === "" && input.preeditText === ""
                    text: root.placeholder
                    color: Config.dim
                    font: input.font
                }
            }
        }

        // the row under the field
        Item {
            width: parent.width
            height: 40

            // + : what it may do
            Rectangle {
                id: plus
                width: 36; height: 36; radius: Config.pill(height)
                anchors.verticalCenter: parent.verticalCenter
                activeFocusOnTab: true
                readonly property bool keyboardSelected: activeFocus && Config.focusVisible
                color: Config.state(Config.raised, Config.text, plusArea.containsMouse, plusArea.pressed || keyboardSelected)
                function activate() { plusMenu.open = !plusMenu.open }
                Accessible.role: Accessible.Button
                Accessible.name: "Tools and permissions"
                Accessible.onPressAction: activate()
                Icon { anchors.centerIn: parent; name: "add"; size: 22; color: Config.text }
                ClickArea { id: plusArea; onClicked: plus.activate() }
                FocusRing { on: plus.keyboardSelected }
            }

            // how far it may go, shown only above Chat; the repository of Files and commands is chosen here
            Rectangle {
                id: level
                visible: Agent.has("access") && Agent.access !== "chat"
                anchors { left: plus.right; leftMargin: Config.spaceS; verticalCenter: parent.verticalCenter }
                readonly property bool desktop: Agent.access === "system"
                readonly property color ink: desktop ? Config.warn : Config.text
                readonly property bool keyboardSelected: activeFocus && Config.focusVisible
                height: 32
                width: Math.min(levelRow.implicitWidth + 2 * Config.spaceM, 300)
                radius: Config.pill(height)
                activeFocusOnTab: true
                color: desktop ? Qt.rgba(Config.warn.r, Config.warn.g, Config.warn.b, 0.16)
                               : Config.state(Config.raised, Config.text, levelArea.containsMouse, levelArea.pressed || keyboardSelected)
                function activate() { if (desktop || Agent.repos.length === 0) plusMenu.open = true; else repoMenu.open = !repoMenu.open }
                Accessible.role: Accessible.Button
                Accessible.name: levelLabel.text
                Accessible.onPressAction: activate()

                Row {
                    id: levelRow
                    anchors.centerIn: parent
                    spacing: Config.spaceXs
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: level.desktop ? "desktop_windows" : "terminal"; size: 18; color: level.ink }
                    Label {
                        id: levelLabel
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, 230)
                        elide: Text.ElideRight
                        color: level.ink
                        font.pixelSize: Config.small + 1
                        font.weight: Font.Medium
                        text: level.desktop ? "Desktop" : "Files and commands" + (Agent.repo !== "" ? " · " + Agent.repo.split("/").pop() : "")
                    }
                    Icon { visible: !level.desktop && Agent.repos.length > 0; anchors.verticalCenter: parent.verticalCenter; name: "expand_more"; size: 18; color: level.ink }
                }
                ClickArea { id: levelArea; onClicked: level.activate() }
                FocusRing { on: level.keyboardSelected }
            }

            // send, and stop while it answers
            Rectangle {
                id: send
                width: 40; height: 40; radius: Config.pill(height)
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                activeFocusOnTab: true
                readonly property bool ready: root.busy || root.hasText
                readonly property bool keyboardSelected: activeFocus && Config.focusVisible
                color: ready ? Config.state(Config.primary, Config.primaryInk, sendArea.containsMouse, sendArea.pressed || keyboardSelected) : Config.raised
                opacity: ready ? 1 : 0.5
                Behavior on color { ColorAnimation { duration: Config.durationFast } }
                function activate() { if (root.busy) root.stop(); else if (root.hasText) root.submit() }
                Accessible.role: Accessible.Button
                Accessible.name: root.busy ? "Stop" : "Send"
                Accessible.onPressAction: activate()
                Icon { anchors.centerIn: parent; name: root.busy ? "stop" : "arrow_upward"; size: 22; filled: root.busy; color: send.ready ? Config.primaryInk : Config.dim }
                ClickArea { id: sendArea; onClicked: send.activate() }
                FocusRing { on: send.keyboardSelected }
            }

            // the model: a choice when there is more than one
            Rectangle {
                id: model
                visible: Agent.inUse !== ""
                readonly property bool choice: Agent.models.length > 1
                readonly property bool keyboardSelected: activeFocus && Config.focusVisible
                anchors { right: send.left; rightMargin: Config.spaceS; verticalCenter: parent.verticalCenter }
                height: 32
                width: Math.min(modelRow.implicitWidth + 2 * Config.spaceM, 240)
                radius: Config.pill(height)
                activeFocusOnTab: choice
                color: choice ? Config.state(Config.raised, Config.text, modelArea.containsMouse, modelArea.pressed || keyboardSelected) : "transparent"
                function activate() { if (choice) modelMenu.open = !modelMenu.open }
                Accessible.role: Accessible.Button
                Accessible.name: "Model " + Agent.inUse
                Accessible.onPressAction: activate()

                Row {
                    id: modelRow
                    anchors.centerIn: parent
                    spacing: Config.spaceXs
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, 190)
                        elide: Text.ElideRight
                        text: Agent.inUse
                        color: model.choice ? Config.text : Config.dim
                        font.pixelSize: Config.small + 1
                        font.weight: Font.Medium
                    }
                    Icon { visible: model.choice; anchors.verticalCenter: parent.verticalCenter; name: "expand_more"; size: 18; color: Config.dim }
                }
                ClickArea { id: modelArea; enabled: model.choice; onClicked: model.activate() }
                FocusRing { on: model.keyboardSelected }
            }
        }
    }

    // The menus open upwards, over the conversation, where there is room
    Menu {
        id: plusMenu
        x: Config.spaceM
        y: -height - Config.spaceXs
        width: 280
        items: {
            const out = [{ key: "web", label: "Search the web", icon: "travel_explore", checked: Agent.web },
                         { key: "think", label: "Think before answering", icon: "psychology", checked: Agent.think }]
            if (Agent.has("access")) {
                out.push({ separator: true })
                out.push({ key: "chat", label: "Chat only", icon: "chat", checked: Agent.access === "chat" })
                out.push({ key: "terminal", label: "Files and commands", icon: "terminal", checked: Agent.access === "terminal", hint: "asks first" })
                out.push({ key: "system", label: "Desktop", icon: "desktop_windows", checked: Agent.access === "system", hint: "asks first" })
            }
            return out
        }
        onChosen: key => {
            if (key === "web") Agent.set("web", !Agent.web)
            else if (key === "think") Agent.set("think", !Agent.think)
            else { Agent.set("access", key); if (key !== "chat") Agent.loadRepos() }
        }
    }
    Menu {
        id: repoMenu
        x: Config.spaceM + 44
        y: -height - Config.spaceXs
        width: 300
        items: Agent.repos.slice(0, 8).map(r => ({ key: r, label: r.split("/").pop(), icon: "folder", checked: Agent.repo === r, hint: "" }))
        onChosen: key => Agent.set("repo", key)
    }
    Menu {
        id: modelMenu
        x: root.width - width - Config.spaceM
        y: -height - Config.spaceXs
        width: 260
        items: Agent.models.map(m => ({ key: m, label: m, checked: Agent.inUse === m }))
        onChosen: key => { Agent.set("model", key); Agent.warm() }
    }
}
