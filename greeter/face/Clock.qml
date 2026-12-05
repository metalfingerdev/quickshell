import QtQuick
import Quickshell

// the date over the time, as on a Mac
Column {
    id: root
    property color color
    property string family
    property real unit: 1        // the greeter scales with its screen
    property string timeFormat: "HH:mm"

    layer.enabled: true
    layer.effect: Lifted {}

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: Qt.formatDateTime(clock.date, "dddd d MMMM")
        color: root.color
        font.family: root.family
        font.pixelSize: 22 * root.unit
        font.weight: Font.DemiBold
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: Qt.formatDateTime(clock.date, root.timeFormat)
        color: root.color
        // Qt's default text renderer looks rough this big
        renderType: Text.NativeRendering
        font.family: root.family
        font.pixelSize: 140 * root.unit
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }
}
