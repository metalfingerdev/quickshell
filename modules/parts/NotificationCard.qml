import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.modules.island
import qs.modules.components
import qs.modules.services
import "../services/Art.js" as Art

// One notification as a card (Material 3): the app's icon in a circle, "app · time", the summary,
// up to two lines of body, its named actions, and a close button. A critical one has a red edge.
//   center: true   (the notification center) click or Enter: go to the app, x or Delete: dismiss.
//                  Focusable: Tab/arrows reach it
//   center: false  (a popup) left click: go to the app, middle or x: close it (it stays in the center),
//                  right: close all
Rectangle {
    id: root

    required property var modelData          // a Notifier item: { id, ref, critical, count, time }
    property bool center: true
    readonly property var n: modelData.ref

    function iconFor(name) {
        if (!name) return ""
        if (name.startsWith("/")) return "file://" + name
        if (name.startsWith("image://")) return name
        if (name.includes("://")) return Art.safe(name, Config.remoteArt)          // an app's icon from the web, only if web covers are allowed
        return Quickshell.iconPath(name, true)
    }
    // A picture given as a bare path (`notify-send -h string:image-path:/a.png`) reaches us as an
    // icon's name, "image://icon//a.png", which draws the missing-icon squares: make it a file URL.
    // A real icon name goes through the theme, and is nothing if the theme hasn't got it.
    function picture(given) {
        const prefix = "image://icon/"
        if (given.includes("://") && !given.startsWith("image://")) return Art.safe(given, Config.remoteArt)
        if (!given.startsWith(prefix) || given.includes("?")) return given
        let name = given.slice(prefix.length)
        try { name = decodeURIComponent(name) } catch (e) {}
        if (name.startsWith("file://")) return name
        if (name.startsWith("/")) return "file://" + name.split("/").map(encodeURIComponent).join("/")
        return Quickshell.iconPath(name, true)
    }
    // "now" and "5 min" move on while the card is up
    property int tick: 0
    Timer { interval: 30000; repeat: true; running: true; onTriggered: root.tick++ }
    function ago(t) {
        const m = Math.floor((Date.now() - t + 0 * root.tick) / 60000)
        return m < 1 ? "now" : m < 60 ? m + " min" : Qt.formatTime(new Date(t), Config.timeFormat)
    }

    Accessible.role: Accessible.Button
    Accessible.name: (n?.appName || "Notification") + ": " + (n?.summary ?? "")
    Accessible.description: n?.body ?? ""
    Accessible.onPressAction: press()
    activeFocusOnTab: center
    // The island holds the keyboard in the center, and a window can't take it meanwhile: close first.
    function press() {
        const id = modelData.id
        if (center) Engine.closeThen(() => Notifier.open(id)); else Notifier.open(id)
    }
    Keys.onDeletePressed: { Engine.key(); Notifier.dismiss(modelData.id) }

    implicitWidth: 420
    implicitHeight: Math.max(72, column.implicitHeight + 32)
    radius: Config.innerRadius + 4
    color: Config.state(Config.tile, Config.text, area.containsMouse, area.pressed || (activeFocus && Config.focusVisible))
    border.width: modelData.critical ? 1 : 0
    border.color: Config.bad
    Behavior on color { ColorAnimation { duration: Config.durationFast } }

    ClickArea {
        id: area
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton && !root.center) Notifier.closeAll()
            else if (mouse.button === Qt.MiddleButton && !root.center) Notifier.close(root.modelData.id)
            else root.press()
        }
    }

    ClippingRectangle {
        id: badge
        x: 16; y: 16
        width: 40
        height: 40
        radius: Config.pill(height)
        color: Config.raised

        CoverImage {
            id: picture
            source: root.picture(root.n?.image ?? "")
            visible: source != "" && status === Image.Ready
        }
        IconImage {
            id: appIcon
            anchors { fill: parent; margins: Config.spaceS }
            source: root.iconFor(root.n?.appIcon ?? "")
            visible: !picture.visible && source != ""
        }
        Icon {
            anchors.centerIn: parent
            visible: !picture.visible && !appIcon.visible
            name: root.modelData.critical ? "priority_high" : "notifications"
            size: 20
            filled: true
            color: root.modelData.critical ? Config.bad : Config.primary
        }
    }

    Column {
        id: column
        anchors { left: badge.right; leftMargin: Config.spaceL; right: close.left; rightMargin: Config.spaceS; top: parent.top; topMargin: Config.spaceL }
        spacing: Config.spaceHair

        Label {
            width: parent.width
            text: (root.n?.appName || "Notification") + "  ·  " + root.ago(root.modelData.time)
            elide: Text.ElideRight
            color: Config.dim
            font.pixelSize: Config.small
        }
        Label {
            width: parent.width
            text: (root.n?.summary ?? "") + (root.modelData.count > 1 ? "  (" + root.modelData.count + ")" : "")
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: root.modelData.critical ? Config.bad : Config.text
            font.pixelSize: Config.body + 1
            font.weight: Font.DemiBold
        }
        Label {
            width: parent.width
            visible: text !== ""
            text: root.n?.body ?? ""
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            elide: Text.ElideRight
            maximumLineCount: 2
            color: Config.dim
            font.pixelSize: Config.small + 1
        }

        // named actions (the default one is the click on the card)
        Row {
            readonly property var actions: Array.from(root.n?.actions ?? []).filter(a => a.identifier !== "default").slice(0, 2)
            visible: actions.length > 0
            topPadding: Config.spaceS
            spacing: Config.spaceS

            Repeater {
                model: parent.actions
                delegate: Pill {
                    required property var modelData
                    implicitHeight: 36
                    text: modelData.text
                    // as press(): in the center the island holds the keyboard, and an action that raises its window would come up unfocused
                    onClicked: {
                        const id = root.modelData.id, action = modelData.identifier
                        if (root.center) Engine.closeThen(() => Notifier.invoke(id, action)); else Notifier.invoke(id, action)
                    }
                }
            }
        }
    }

    Pill {
        id: close
        anchors { right: parent.right; rightMargin: Config.spaceS; top: parent.top; topMargin: Config.spaceS }
        kind: "text"
        icon: "close"
        iconSize: 20
        implicitHeight: 36
        activeFocusOnTab: false
        onClicked: root.center ? Notifier.dismiss(root.modelData.id) : Notifier.close(root.modelData.id)
    }

    FocusRing {}
}
