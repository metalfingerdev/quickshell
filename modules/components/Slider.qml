import QtQuick

// moved() fires on every move, and the slider shows the drag position meanwhile, so a slow source
// doesn't make it jump back.
Item {
    id: root

    property real value: 0
    property string icon: ""
    property string title: ""             // the setting's name, inside the track after the icon
    property string valueText: Math.round(shown * 100) + "%"
    property bool iconClickable: false
    property real step: 0.05
    // the wheel over it moves it; off, it passes on to whatever scrolls (a page of sliders)
    property bool wheelNudges: true
    property bool keyboardSelected: activeFocus && Config.focusVisible
    readonly property bool dragging: drag.pressed && !overIcon
    property real dragValue: 0
    readonly property real shown: clamp(dragging ? dragValue : value)

    signal moved(real value)
    // the value the user settled on: on release, and on every key or wheel step. For a setting that
    // shouldn't change mid-drag (the island's Size: it rescales the slider under the pointer)
    signal committed(real value)
    signal iconClicked()

    function clamp(v) { return isFinite(v) ? Math.max(0, Math.min(1, v)) : 0 }

    activeFocusOnTab: true
    function nudge(dir) { const v = clamp(value + dir * step); moved(v); committed(v) }
    function activate() { if (iconClickable) iconClicked() }
    Accessible.role: Accessible.Slider
    Accessible.name: title !== "" ? title : Config.spoken(icon)
    Accessible.description: valueText
    Accessible.onIncreaseAction: nudge(1)
    Accessible.onDecreaseAction: nudge(-1)

    implicitWidth: 300
    implicitHeight: 52
    opacity: enabled ? 1 : 0.38

    property bool overIcon: false

    Rectangle {
        id: track
        anchors.fill: parent
        radius: Config.pill(height)
        color: Config.raised

        // the fill never gets narrower than the icon's circle, so the icon always sits on it
        Rectangle {
            id: fill
            width: track.height + (track.width - track.height) * root.shown
            height: parent.height
            radius: Config.pill(height)
            color: Config.primary
            Behavior on width { enabled: !root.dragging; NumberAnimation { duration: Config.durationFast } }
        }

        Icon {
            id: glyph
            x: (track.height - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: 22
            filled: true
            color: Config.primaryInk
        }

        FocusRing { on: root.keyboardSelected }

        Label {
            id: name
            visible: text !== ""
            x: root.icon !== "" ? track.height + 2 : 20
            width: amount.x - x - 12
            anchors.verticalCenter: parent.verticalCenter
            text: root.title
            elide: Text.ElideRight
            font.weight: Font.Medium
        }

        // the value, at the far end: dim on the track, and the same text clipped to the fill on
        // top of it, so it reads wherever the fill's edge cuts through it
        Label {
            id: amount
            x: track.width - width - 16
            anchors.verticalCenter: parent.verticalCenter
            text: root.valueText
            color: Config.dim
            font.weight: Font.Medium
            font.features: { "tnum": 1 }
        }
        Item {
            width: fill.width
            height: parent.height
            clip: true

            Text {
                textFormat: Text.PlainText
                visible: name.visible
                x: name.x
                y: name.y
                width: name.width
                text: name.text
                elide: Text.ElideRight
                color: Config.primaryInk
                font: name.font
            }
            Text {
                textFormat: Text.PlainText
                x: amount.x
                y: amount.y
                text: amount.text
                color: Config.primaryInk
                font: amount.font
            }
        }
    }

    ClickArea {
        id: drag
        preventStealing: true

        function at(x) { return root.clamp((x - track.height / 2) / Math.max(1, width - track.height)) }
        onPressed: mouse => {
            root.overIcon = root.iconClickable && mouse.x < track.height
            if (root.overIcon) return
            root.dragValue = at(mouse.x)
            root.moved(root.dragValue)
        }
        onPositionChanged: mouse => {
            if (!pressed || root.overIcon) return
            const v = at(mouse.x)
            if (Math.abs(v - root.dragValue) >= 0.005) { root.dragValue = v; root.moved(v) }
        }
        onReleased: mouse => {
            if (root.overIcon && mouse.x < track.height) root.iconClicked()
            else if (!root.overIcon) root.committed(root.dragValue)
            root.overIcon = false
        }
        onWheel: wheel => { if (root.wheelNudges) root.nudge(wheel.angleDelta.y > 0 ? 1 : -1); else wheel.accepted = false }
    }
}
