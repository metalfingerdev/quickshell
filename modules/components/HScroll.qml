import QtQuick
import QtQuick.Effects

// A row of things that scrolls sideways, as the iOS ones do: no bar, the ends fade out only where there is
// more to see, the wheel scrolls it, and it settles on a whole item (`step` wide). Whatever takes focus
// is brought into view. Children go in the row.
Item {
    id: root
    default property alias content: row.data
    property alias spacing: row.spacing
    property real step: 0                  // item width + spacing; 0 = no settling
    property real fade: 28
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
        NumberAnimation { id: glide; target: flick; property: "contentX"; duration: Config.durationMedium; easing.type: Easing.OutCubic }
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
            target: Window.window
            function onActiveFocusItemChanged() {
                let f = Window.window?.activeFocusItem
                for (let i = 0; f && i < 12; i++, f = f.parent) {
                    if (f.parent === row) { root.reveal(f); return }
                }
            }
        }
    }

    layer.enabled: leftFade > 0 || rightFade > 0
    layer.effect: MultiEffect { maskEnabled: true; maskSource: mask }

    // opaque where it shows, fading to nothing at an end that has more beyond it
    Item {
        id: mask
        visible: false
        layer.enabled: true
        width: root.width; height: root.height
        Rectangle {
            width: root.leftFade; height: parent.height
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#00000000" }
                GradientStop { position: 1; color: "#ff000000" }
            }
        }
        Rectangle { x: root.leftFade; width: parent.width - root.leftFade - root.rightFade; height: parent.height; color: "black" }
        Rectangle {
            x: parent.width - root.rightFade; width: root.rightFade; height: parent.height
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#ff000000" }
                GradientStop { position: 1; color: "#00000000" }
            }
        }
    }
}
