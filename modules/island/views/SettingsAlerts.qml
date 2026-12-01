import QtQuick
import qs.modules.island
import qs.modules.components
import qs.modules.parts
import qs.modules.lock
import qs.modules.services

// Settings: how notifications pop up and sound, and which toasts show.
Item {
    id: root

    readonly property int pad: 24
    readonly property int colW: 520

    implicitWidth: colW + 2 * pad
    implicitHeight: column.implicitHeight + 2 * pad

    Column {
        id: column
        x: root.pad
        y: root.pad
        width: root.colW
        spacing: Config.spaceL

        Header {
            width: parent.width
            icon: "notifications"
            title: "Notifications"
            subtitle: (Notifier.dnd ? "Do not disturb is on" : "Popups: " + Notifier.popupLength) + (Sounds.enabled ? "  ·  sounds" : "")
            onBack: Engine.back()
        }

        ScrollList {
            x: -inset
            width: parent.width + 2 * inset
            maxHeight: Math.max(160, Engine.room / Config.scale - 2 * root.pad - 190)
            spacing: Config.spaceL

            // for a notification that doesn't say how long it should stay; a critical one stays
            SectionLabel { text: "Popups stay"; topPadding: Config.spaceS }
            Segmented {
                width: parent.width
                options: [{ key: "short", label: "5 s", shortcut: "1" }, { key: "normal", label: "10 s", shortcut: "2" }, { key: "long", label: "20 s", shortcut: "3" }]
                current: Notifier.popupLength
                onPicked: key => Notifier.popupLength = key
            }
            SettingTile {
                width: parent.width
                title: "Do not disturb"
                shortcut: "d"
                icon: "do_not_disturb_on"
                checked: Notifier.dnd
                onFlipped: on => Notifier.dnd = on
            }
            SettingTile {
                width: parent.width
                title: "Sounds"
                shortcut: "s"
                icon: "volume_up"
                checked: Sounds.enabled
                onFlipped: on => Sounds.enabled = on
            }
            Slider {
                width: parent.width
                enabled: Sounds.enabled
                icon: "volume_down"
                value: Sounds.volume
                valueText: "Sound volume  " + Math.round(shown * 100) + "%"
                step: 0.05
                onCommitted: v => Sounds.volume = Math.round(v * 20) / 20
            }

            SectionLabel { text: "Popups and the center"; topPadding: Config.spaceXs }
            SettingTile {
                width: parent.width
                title: "Stack repeated notifications"
                icon: "layers"
                checked: Notifier.stackDuplicates
                onFlipped: on => Notifier.stackDuplicates = on
            }
            Segmented {
                width: parent.width
                options: [{ key: "1", label: "1 popup" }, { key: "3", label: "3 popups" }, { key: "5", label: "5 popups" }]
                current: String(Notifier.maxPopups)
                onPicked: key => Notifier.maxPopups = Number(key)
            }
            Segmented {
                width: parent.width
                options: [{ key: "25", label: "Keep 25" }, { key: "50", label: "Keep 50" }, { key: "100", label: "Keep 100" }]
                current: String(Notifier.historySize)
                onPicked: key => Notifier.historySize = Number(key)
            }

            SectionLabel { text: "Toasts"; topPadding: Config.spaceXs }
            SettingTile {
                width: parent.width
                title: "Volume, brightness, microphone"
                shortcut: "l"
                icon: "tune"
                checked: Config.levelToasts
                onFlipped: on => Config.levelToasts = on
            }
            SettingTile {
                width: parent.width
                title: "Switching workspace"
                shortcut: "w"
                icon: "view_carousel"
                checked: Config.switcherToasts
                onFlipped: on => Config.switcherToasts = on
            }
        }

        KeyHints {
            width: parent.width
            keys: [["⏎", "switch"], ["1–3", "popup time"], ["D S L W", "a switch"], ["⌫", "back"], ["Esc", "close"]]
        }
    }
}
