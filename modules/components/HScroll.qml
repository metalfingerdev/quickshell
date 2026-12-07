import QtQuick

// A row of things that scrolls sideways, as the iOS ones do: no bar, the ends fade out only where there is
// more to see, the wheel scrolls it, and it settles on a whole item (`step` wide). Whatever takes focus
// is brought into view. Children go in the row.
Item {
    id: root
    default property alias content: row.data
    property alias spacing: row.spacing
    property real step: 0                  // item width + spacing; 0 = no settling
    property real fade: 28
    // what it sits on: the fades go from clear to this (a Card's tile, where it is used)
    property color fadeColor: Config.tile
    readonly property real inset: 3        // room for a focus ring, which the clip would cut

    implicitHeight: row.implicitHeight + 2 * inset

    readonly property real maxX: Math.max(0, flick.contentWidth - flick.width)
    readonly property real leftFade: Math.min(fade, flick.contentX)
    readonly property real rightFade: Math.min(fade, maxX - flick.contentX)

    function settle() {
        if (step <= 0) return
        glide.to = Math.max(0, Math.min(maxX, Math.round(flick.contentX / step) * step))
        glide.restart()
    }
    function reveal(item) {
        const x = row.mapFromItem(item, 0, 0).x
        const w = item.width
        let to = flick.contentX
        if (x < flick.contentX + fade) to = x - fade
        else if (x + w > flick.contentX + flick.width - fade) to = x + w - flick.width + fade
        glide.to = Math.max(0, Math.min(maxX, to))
        glide.restart()
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: row.implicitWidth
        contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        onMovementStarted: glide.stop()
        onMovementEnded: root.settle()

        // an ease that settles, never overshoots
        NumberAnimation { id: glide; target: flick; property: "contentX"; duration: Config.durationMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: Config.curve }
        Timer { id: after; interval: 140; onTriggered: root.settle() }

        Row { id: row; y: root.inset; spacing: Config.spaceXs }

        WheelHandler {
            target: null
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                glide.stop()
                const d = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
                flick.contentX = Math.max(0, Math.min(root.maxX, flick.contentX - d))
                after.restart()
            }
        }
        Connections {
            target: root.Window.window          // the attached Window of an item: a Connections has none
            function onActiveFocusItemChanged() {
                let f = root.Window.window?.activeFocusItem
                for (let i = 0; f && i < 12; i++, f = f.parent) {
                    if (f.parent === row) { root.reveal(f); return }
                }
            }
        }
    }

    // The ends fade where there is more beyond them: a strip over each, from clear to what it sits on. Not a layer
    // masked with MultiEffect, as it was: that resized itself without end as Theme loaded and took the shell down.
    Rectangle {
        visible: root.leftFade > 0
        width: root.leftFade; height: root.height
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: root.fadeColor }
            GradientStop { position: 1; color: Qt.rgba(root.fadeColor.r, root.fadeColor.g, root.fadeColor.b, 0) }
        }
    }
    Rectangle {
        visible: root.rightFade > 0
        x: root.width - width; width: root.rightFade; height: root.height
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.rgba(root.fadeColor.r, root.fadeColor.g, root.fadeColor.b, 0) }
            GradientStop { position: 1; color: root.fadeColor }
        }
    }
}
