import QtQuick
import Quickshell.Widgets
import qs.modules.island
import qs.modules.components
import qs.modules.services
import qs.modules.parts

// The clipboard history (ClipHistory), newest first. Enter or a click pastes one into the window you
// were in (ClipHistory.paste: one line is typed there, more lines and pictures are only copied), Delete
// forgets it. Held: Super+Shift+V again moves down the list, and letting go of Super pastes the one
// reached (Held). The launcher's Clipboard filter searches the same history.
Panel {
    id: root

    readonly property int rowH: 64

    icon: "content_paste"
    title: "Clipboard"
    subtitle: !ClipHistory.enabled ? "Needs cliphist and wl-clipboard"
            : ClipHistory.items.length === 0 ? "What you copy shows here" + (Config.clipboardPersist ? ", kept on disk" : ", until you log out")
            : ClipHistory.items.length + (ClipHistory.items.length === 1 ? " copy" : " copies") + (Config.clipboardPersist ? ", kept on disk" : ", kept until you log out")
    keys: [["Enter", "paste"], ["Del", "forget one"], ["X", root.armed ? "again clears all" : "clear all"], ["⌫", "back"]]
    actions: Pill {
        visible: ClipHistory.items.length > 0
        implicitHeight: 48
        icon: "delete_sweep"
        kind: root.armed ? "filled" : "tonal"
        text: root.armed ? "Again to clear" : "Clear"
        shortcut: "x"
        onClicked: {
            if (!root.armed) { root.armed = true; disarm.restart(); return }
            root.armed = false
            ClipHistory.wipe()
        }
    }
    // Clear asks twice: it forgets everything, with no way back
    property bool armed: false
    Timer { id: disarm; interval: 3000; onTriggered: root.armed = false }
    // new copies show while the view is open
    Timer { interval: 2000; repeat: true; running: ClipHistory.enabled; onTriggered: ClipHistory.refresh() }

    Component.onCompleted: ClipHistory.refresh()

    function copy(item) {
        Engine.closeThen(() => ClipHistory.paste(item))
    }

    // Held: move the focus down the list (wrapping), or copy the one it's on
    function focusedIndex() {
        for (let i = 0; i < rows.count; i++) if (rows.itemAt(i)?.activeFocus) return i
        return -1
    }
    Connections {
        target: Held
        function onStepped(view, delta) {
            if (view !== Engine.View.Clipboard || rows.count === 0) return
            const i = (Math.max(0, root.focusedIndex()) + delta + rows.count) % rows.count
            rows.itemAt(i)?.forceActiveFocus()
        }
        function onChosen(view) {
            if (view === Engine.View.Clipboard) root.copy(ClipHistory.items[Math.max(0, root.focusedIndex())])
        }
    }

    ScrollList {
        width: parent.width
        visible: ClipHistory.items.length > 0
        maxHeight: 6 * (root.rowH + spacing) + 14
        spacing: Config.spaceXs

        Repeater {
            id: rows
            model: ClipHistory.items

            ListEntry {
                id: row
                required property var modelData
                required property int index

                width: parent.width
                filled: true
                focus: index === 0
                icon: /^\s*https?:\/\//.test(modelData.text) ? "link" : "notes"
                title: modelData.picture !== "" ? "Picture" : modelData.text.replace(/\s+/g, " ").trim()
                subtitle: modelData.info
                lead: modelData.picture !== "" ? thumb : null
                onClicked: root.copy(modelData)
                Keys.onDeletePressed: { Engine.key(); ClipHistory.remove(modelData) }

                property Component thumb: Component {
                    ClippingRectangle {
                        width: 44; height: 44; radius: Config.pill(height)
                        color: Config.raised
                        CoverImage { source: row.modelData.picture; sourceSize: Qt.size(88, 88) }
                    }
                }
            }
        }
    }

    EmptyState {
        width: parent.width
        visible: ClipHistory.items.length === 0
        icon: ClipHistory.enabled ? "content_paste" : "content_paste_off"
        title: ClipHistory.enabled ? "Nothing copied yet" : "Clipboard history is off"
        hint: ClipHistory.enabled ? "What you copy shows here" + (Config.clipboardPersist ? ", and is kept on disk after a restart." : ", until you log out.")
                                  : "It needs cliphist and wl-clipboard installed."
    }
}
