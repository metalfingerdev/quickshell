import QtQuick
import Quickshell.Widgets

// The picture, else the fallback when it's empty or can't be loaded; what the face puts inside shows
// while neither is ready (an icon, an initial).
ClippingRectangle {
    id: root
    property string picture
    property string fallback
    property bool playing: true
    readonly property bool ready: image.status === Image.Ready

    width: 96
    height: width

    AnimatedImage {
        id: image
        property string broken: ""
        readonly property string shown: root.picture !== "" && root.picture !== broken ? root.picture : root.fallback
        anchors.fill: parent
        source: shown
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false                 // a long GIF would keep every frame in memory
        // It turns itself off for a still picture and wouldn't start the next GIF: the status makes
        // this say it again after every load.
        playing: root.playing && status === Image.Ready
        // not right away: a missing file errors while `source` is being set
        onStatusChanged: if (status === Image.Error && shown === root.picture) Qt.callLater(() => broken = root.picture)
    }
}
