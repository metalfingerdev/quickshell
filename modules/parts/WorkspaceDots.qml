import QtQuick
import qs.modules.components
import qs.modules.services

// One pip per workspace. Like WorkspaceButtons, a pip that comes or goes (a workspace made, or destroyed
// when you leave it) grows in or shrinks away with its gap, instead of popping, and the row narrows with it.
Row {
    id: root

    property real dot: 8
    property real bar: 28
    property bool clickable: false

    readonly property int count: Desktops.shown

    // One entry per pip. Pips on their way out stay until they have shrunk away (trim).
    ListModel { id: slots }
    function grow() { while (slots.count < count) slots.append({ ws: slots.count + 1 }) }
    function trim() { while (slots.count > count && pips.itemAt(slots.count - 1)?.gone) slots.remove(slots.count - 1) }
    onCountChanged: grow()

    // the pips there at the start are simply there; only later ones grow in
    property bool ready: false
    Component.onCompleted: { grow(); ready = true }

    Repeater {
        id: pips
        model: slots

        // A slot is the pip plus the gap before it, so a pip that comes or goes takes its gap with it.
        Item {
            id: slot
            required property int index
            readonly property int wsId: index + 1
            readonly property bool present: index < root.count
            readonly property bool active: wsId === Desktops.activeId
            readonly property bool used: Desktops.occupied(wsId)
            readonly property real lead: index > 0 ? Config.spaceS : 0
            readonly property real goal: present ? lead + (active ? root.bar : root.dot) : 0
            readonly property real full: lead + root.dot
            readonly property real grown: Math.max(0, Math.min(1, span / full))
            readonly property bool gone: !present && !motion.running && Math.abs(span) < 0.5

            property real span: 0
            Behavior on span {
                enabled: root.ready
                Motion {
                    id: motion
                    onRunningChanged: if (!running) Qt.callLater(root.trim)
                }
            }
            // set after completion, so a slot created later grows open from nothing
            Component.onCompleted: span = Qt.binding(() => slot.goal)

            width: span
            height: root.dot

            Rectangle {
                x: slot.lead * slot.grown
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(root.dot, slot.span - slot.lead)
                height: root.dot
                scale: slot.grown
                transformOrigin: Item.Left
                visible: slot.grown > 0
                radius: Config.pill(height)
                color: slot.active ? Config.primary : slot.used ? Config.text : Config.outline
                opacity: (slot.active || slot.used ? 1 : 0.7) * slot.grown
                Behavior on color { ColorAnimation { duration: Config.durationMedium } }

                MouseArea {
                    anchors { fill: parent; margins: -4 }
                    enabled: root.clickable && slot.present
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Desktops.focus(slot.wsId)
                }
            }
        }
    }
}
