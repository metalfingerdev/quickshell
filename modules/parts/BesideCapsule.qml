import QtQuick
import QtQuick.Effects
import qs.modules.components

// What sits beside the island (the tray, the tasks count): in a window of its own, off the glass, so it brings its
// own ground, as Apple's floating controls do: the surface colour, solid in either mode, a hairline edge for a
// wallpaper of that very colour, and a soft shadow to lift it off a light one. As tall as the resting island, so
// the three read as one row. Its own surface (anywhere that isn't a button) is a button too: `clicked`.
Rectangle {
    id: root

    readonly property int pad: 3
    readonly property real segmentHeight: Math.round(36 * Config.scale) - 2 * pad
    default property alias buttons: row.data
    signal clicked(real sceneX)

    implicitWidth: row.implicitWidth + 2 * pad
    implicitHeight: segmentHeight + 2 * pad
    radius: Config.pill(height)
    color: Config.state(Config.surface, Config.text, back.containsMouse, back.pressed)
    border.width: 1
    border.color: Config.divider
    Behavior on color { ColorAnimation { duration: Config.durationFast } }

    // under the capsule (a negative z draws below its parent's own fill)
    RectangularShadow {
        z: -1
        anchors.fill: parent
        radius: root.radius
        offset: Qt.vector2d(0, 2)
        blur: 10
        color: Qt.rgba(0, 0, 0, 0.28)
    }

    // under the buttons, so it only sees what misses them
    ClickArea {
        id: back
        onClicked: mouse => root.clicked(back.sceneX(mouse))
    }

    Row {
        id: row
        x: root.pad
        y: root.pad
        spacing: Config.spaceHair
    }
}
