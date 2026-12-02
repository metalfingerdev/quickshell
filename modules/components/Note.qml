import QtQuick

// A line of explanation, or what went wrong, under a group: on a tile of its own, as nothing sits on the bare glass
// (docs/design.md). A Label, so a view sets its text, colour and size as it would on one.
Label {
    id: root

    leftPadding: Config.spaceM
    rightPadding: Config.spaceM
    topPadding: Config.spaceS
    bottomPadding: Config.spaceS
    wrapMode: Text.Wrap
    color: Config.dim
    font.pixelSize: Config.small

    Rectangle {
        z: -1
        anchors.fill: parent
        radius: Math.min(height / 2, Config.innerRadius)
        color: Config.tile
    }
}
