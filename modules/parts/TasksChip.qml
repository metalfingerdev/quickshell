import QtQuick
import qs.modules.island
import qs.modules.components
import qs.modules.services

// The task board's open count, beside the island as the tray is: a see-through pill that opens the board.
Rectangle {
    id: root

    readonly property int pad: 3
    property real segmentHeight: 32

    implicitWidth: pill.implicitWidth + 2 * pad
    implicitHeight: segmentHeight + 2 * pad
    radius: height / 2
    color: Config.layer(back.containsMouse, back.pressed)
    Behavior on color { ColorAnimation { duration: Config.durationFast } }

    Accessible.role: Accessible.Button
    Accessible.name: "Tasks, " + Tasks.open + " open"
    Accessible.onPressAction: Engine.open(Engine.View.Tasks)

    // under the pill, so it only sees what misses it
    ClickArea {
        id: back
        onClicked: mouse => Engine.open(Engine.View.Tasks, back.sceneX(mouse))
    }

    Pill {
        id: pill
        x: root.pad
        y: root.pad
        implicitHeight: root.segmentHeight
        kind: "text"
        neutral: true
        icon: "checklist"
        iconSize: 18
        text: String(Tasks.open)
        onClicked: x => Engine.open(Engine.View.Tasks, x)
    }
}
