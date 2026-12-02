import QtQuick
import qs.modules.island
import qs.modules.components
import qs.modules.services

// The task board's open count, beside the island as the tray is: a capsule that opens the board.
BesideCapsule {
    id: root

    Accessible.role: Accessible.Button
    Accessible.name: "Tasks, " + Tasks.open + " open"
    Accessible.onPressAction: Engine.open(Engine.View.Tasks)
    onClicked: x => Engine.open(Engine.View.Tasks, x)

    Pill {
        implicitHeight: root.segmentHeight
        kind: "text"
        neutral: true
        icon: "checklist"
        iconSize: 18
        text: String(Tasks.open)
        onClicked: x => Engine.open(Engine.View.Tasks, x)
    }
}
