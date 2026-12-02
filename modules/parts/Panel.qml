import QtQuick
import qs.modules.island
import qs.modules.components

// What every panel repeats: the Header on top (back goes to Engine.back()), the content in a column of its
// own, the KeyHints footer, inside padding that sets the panel's height. A panel is
//     Panel { id: root; icon: "..."; title: "..."; subtitle: "..."; keys: [["Enter", "open"]]; width: ...; <content> }
// Header actions (Pills) go in `actions: [ ... ]`. A list still brings its own EmptyState (lint-views checks).
Item {
    id: root

    readonly property int pad: Config.spaceXl
    property alias icon: header.icon
    property alias title: header.title
    property alias subtitle: header.subtitle
    property alias actions: header.actions
    property int spacing: Config.spaceM        // between the header, the content and the hints, and inside the content
    // true: the panel's own back button raises `back()` instead of leaving the view (a panel with a level inside)
    property bool ownBack: false
    signal back()
    property var keys: []                      // KeyHints' pairs, [["key", "what it does"], ...]
    default property alias content: body.rows

    implicitWidth: 640
    implicitHeight: column.implicitHeight + 2 * pad

    Column {
        id: column
        x: root.pad
        y: root.pad
        width: parent.width - 2 * root.pad
        spacing: root.spacing

        Header {
            id: header
            width: parent.width
            onBack: root.ownBack ? root.back() : Engine.back()
        }
        // taller than the screen: the body scrolls (the island is never scaled to fit); the header and hints stay
        ScrollList {
            id: body
            x: -inset
            width: parent.width + 2 * inset
            spacing: root.spacing
            maxHeight: Math.max(160, Engine.room / Config.scale - 2 * root.pad - header.height - hints.height - 2 * root.spacing)
        }
        KeyHints {
            id: hints
            width: parent.width
            keys: root.keys
        }
    }
}
