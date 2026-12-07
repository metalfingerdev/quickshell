import QtQuick
import Quickshell
import qs.modules.island
import qs.modules.parts
import qs.modules.components
import qs.modules.services

// Expanded's own top row sits at its ends (the same clock and the same group at the same height), so
// the island opens up between them.
Item {
    id: root

    readonly property int margin: Config.spaceM
    readonly property int control: 40               // a button's height, as in StatusGroup
    readonly property int pad: 4                    // a capsule around its buttons, as in StatusGroup
    // Taken once: opening a view from here adds to the history while this one is still fading out,
    // and the island mustn't resize for that.
    property bool hasBack: Engine.snapshot.history.length > 0
    Component.onCompleted: hasBack = hasBack

    // Sized to where the workspace buttons are going (finalWidth), not to where they are: they
    // ease there on the island's own motion, so the strip (centred) and the island's edges move
    // as one.
    implicitWidth: 2 * margin + (hasBack ? back.width + row.spacing : 0)
                 + (workspaces.finalWidth + spaces.spacing + control + 2 * pad) + row.spacing
                 + actions.width + row.spacing + status.implicitWidth + row.spacing
    implicitHeight: 76                              // Expanded's top row and its padding

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Keys.onPressed: event => {
        // 1 to 9 go to that workspace, 0 to the tenth (as in the Workspaces view)
        if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            Engine.key()
            Desktops.focus(event.key === Qt.Key_0 ? 10 : event.key - Qt.Key_0)
            event.accepted = true
        } else event.accepted = false
    }

    component Capsule: Rectangle {
        default property alias buttons: inner.data
        property alias spacing: inner.spacing

        anchors.verticalCenter: parent.verticalCenter
        width: inner.implicitWidth + 2 * root.pad
        height: root.control + 2 * root.pad
        radius: Config.pill(height)
        color: Config.tile

        Row {
            id: inner
            x: root.pad
            y: root.pad
            spacing: Config.spaceHair
        }
    }

    component Tab: Pill {
        required property int view
        anchors.verticalCenter: parent.verticalCenter
        implicitHeight: root.control
        kind: "text"
        onClicked: x => Engine.open(view, x)
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Config.spaceM


        BackButton {
            id: back
            visible: root.hasBack
            anchors.verticalCenter: parent.verticalCenter
            implicitHeight: root.control + 2 * root.pad
            onClicked: Engine.back()
        }

        Capsule {
            id: spaces
            spacing: Config.spaceXs

            WorkspaceButtons {
                id: workspaces
                anchors.verticalCenter: parent.verticalCenter
                size: root.control
                spacing: Config.spaceXs
            }
            Tab { icon: Config.symbol.overview; shortcut: "w"; view: Engine.View.Workspaces }
        }

        Capsule {
            id: actions

            Tab {
                icon: Config.symbol.notifications; shortcut: "n"; view: Engine.View.Notifications

                CountBadge { count: Notifier.count }
            }
            Tab { icon: Config.symbol.mixer;    shortcut: "v"; view: Engine.View.Mixer }
            Tab { icon: Config.symbol.launcher; shortcut: "d"; view: Engine.View.Launcher; focus: true }
            Tab { icon: Config.symbol.settings; shortcut: "i"; view: Engine.View.Settings }
            Tab { icon: Config.symbol.power;    shortcut: "x"; view: Engine.View.Power }
        }

        StatusGroup {
            id: status
            anchors.verticalCenter: parent.verticalCenter
            maxText: 100
            onClicked: (view, x) => Engine.open(view, x)
        }
    }
}
