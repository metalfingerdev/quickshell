import QtQuick
import qs.modules.island
import qs.modules.components
import qs.modules.services

// The tray beside the island, built as StatusGroup is: a capsule (BesideCapsule) whose own surface (anywhere that isn't
// an icon) and its first button open the list of background apps (the Tray view); each app's icon opens its menu.
BesideCapsule {
    id: root

    onClicked: x => Engine.open(Engine.View.Tray, x)

    Pill {
        implicitHeight: root.segmentHeight
        kind: "text"
        icon: "apps"
        iconSize: 18
        onClicked: x => Engine.open(Engine.View.Tray, x)
    }
    Repeater {
        model: Tray.strip

        Rectangle {
            id: seg
            required property var modelData
            required property int index
            readonly property bool first: index === 0
            readonly property bool last: index === Tray.strip.length - 1

            width: root.segmentHeight + 4
            height: root.segmentHeight
            topLeftRadius: first ? height / 2 : 6
            bottomLeftRadius: first ? height / 2 : 6
            topRightRadius: last ? height / 2 : 6
            bottomRightRadius: last ? height / 2 : 6
            color: Config.layer(icon.hovered, false)
            Behavior on color { ColorAnimation { duration: Config.durationFast } }

            TrayIcon {
                id: icon
                anchors.centerIn: parent
                app: seg.modelData
                size: root.segmentHeight
                color: "transparent"
            }
        }
    }
}
