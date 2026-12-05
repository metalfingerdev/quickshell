import QtQuick

// "no": the field shakes on its Translate
SequentialAnimation {
    property Translate nudge
    NumberAnimation { target: nudge; property: "x"; to: -12; duration: 50 }
    NumberAnimation { target: nudge; property: "x"; to: 10; duration: 70 }
    NumberAnimation { target: nudge; property: "x"; to: -6; duration: 60 }
    NumberAnimation { target: nudge; property: "x"; to: 0; duration: 50 }
}
