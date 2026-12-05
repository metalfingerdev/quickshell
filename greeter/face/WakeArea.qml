import QtQuick

// Under everything. Only a real move wakes: Qt re-sends hover while something animates under a still
// pointer, and the picture fading in would wake the sign-in by itself.
MouseArea {
    signal woke()
    anchors.fill: parent
    hoverEnabled: true
    property point from: Qt.point(-1, -1)
    onPositionChanged: mouse => {
        if (from.x < 0) { from = Qt.point(mouse.x, mouse.y); return }
        if (Math.abs(mouse.x - from.x) + Math.abs(mouse.y - from.y) < 6) return
        from = Qt.point(mouse.x, mouse.y)
        woke()
    }
    onPressed: woke()
}
