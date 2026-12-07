import QtQuick
import qs.modules.components
import qs.modules.services

// What is listening or watching right now: the microphone, the camera, a screen share. Dots beside the island,
// or with `icons` (the lock screen), a glyph in its colour, so the colour is not the only sign.
Row {
    id: root
    property int dot: 8
    property bool icons: false

    visible: Privacy.active
    spacing: icons ? Config.spaceS : dot * 0.75

    Repeater {
        model: [
            { on: Privacy.microphone, color: Config.microphone, icon: "mic" },
            { on: Privacy.camera,     color: Config.camera,     icon: "videocam" },
            { on: Privacy.screen,     color: Config.screenShare, icon: "screen_share" }
        ]

        Item {
            id: light
            required property var modelData
            visible: modelData.on
            width: root.icons ? 20 : root.dot
            height: width

            Rectangle {
                visible: !root.icons
                anchors.centerIn: parent
                width: root.dot; height: width; radius: Config.pill(width)
                color: light.modelData.color
            }
            Icon {
                visible: root.icons
                anchors.centerIn: parent
                name: light.modelData.icon
                size: 20
                filled: true
                color: light.modelData.color
                renderType: Text.NativeRendering
            }
        }
    }
}
