import QtQuick
import Quickshell
import qs.modules.island
import qs.modules.components
import qs.modules.parts
import qs.modules.services

// Settings: what each launcher of the island starts, and what the system opens things with. The system's
// defaults are Nix's (xdg.mimeApps), so they are only shown; a launcher's choice is the island's own.
Item {
    id: root

    readonly property int pad: 24
    readonly property int colW: 520

    implicitWidth: colW + 2 * pad
    implicitHeight: column.implicitHeight + 2 * pad

    readonly property var launchers: [
        { key: "files", name: "Files", icon: "folder", category: "FileManager" },
        { key: "terminal", name: "Terminal", icon: "terminal", category: "TerminalEmulator" },
        { key: "bluetooth", name: "Bluetooth", icon: "bluetooth", category: "" },
        { key: "network", name: "Network", icon: "wifi", category: "" },
        { key: "agent", name: "Coding agent", icon: "code", category: "" },
        { key: "mixer", name: "Mixer", icon: "tune", category: "" }]

    property string selected: ""
    readonly property var current: launchers.find(l => l.key === selected) ?? null
    readonly property string value: selected !== "" ? (Defaults.appFor[selected] ?? "") : ""

    function choose(v) {
        const o = Object.assign({}, Defaults.appFor)
        o[selected] = v
        Defaults.appFor = o
    }
    function inTerminal(on) {
        const o = Object.assign({}, Defaults.inTerminalFor)
        o[selected] = on
        Defaults.inTerminalFor = o
    }

    // the apps that fit what is typed; a file manager or a terminal is picked among its own kind
    readonly property var apps: {
        const q = field.text.trim().toLowerCase()
        const cat = current?.category ?? ""
        return Array.from(DesktopEntries.applications.values)
            .filter(a => !a.noDisplay && (cat === "" || (a.categories ?? []).includes(cat)) && (q === "" || (a.name + " " + a.id).toLowerCase().includes(q)))
            .sort((a, b) => a.name.localeCompare(b.name))
            .slice(0, 40)
    }

    Column {
        id: column
        x: root.pad
        y: root.pad
        width: root.colW
        spacing: Config.spaceL

        Header {
            width: parent.width
            icon: "apps"
            title: "Apps"
            subtitle: "What the pills and tiles open"
            onBack: root.selected !== "" ? root.selected = "" : Engine.back()
        }

        ListSection {
            title: "The island opens"
            footer: "Automatic uses what the system has. Pick an app, or type a command."
            Repeater {
                model: root.launchers
                ListEntry {
                    required property var modelData
                    flat: true
                    lit: root.selected === modelData.key
                    icon: modelData.icon
                    title: modelData.name
                    subtitle: Defaults.label(modelData.key) + ((Defaults.appFor[modelData.key] ?? "") === "" ? "  ·  automatic" : "")
                    onClicked: { root.selected = root.selected === modelData.key ? "" : modelData.key; field.text = "" }
                    Icon { name: root.selected === modelData.key ? "expand_less" : "expand_more"; size: 22; color: Config.outline }
                }
            }
        }

        // the chosen launcher: automatic, an installed app, or a command of one's own
        Rectangle {
            visible: root.current !== null
            width: parent.width
            height: picker.implicitHeight + 32
            radius: Config.cardRadius
            color: Config.tile

            Column {
                id: picker
                x: 16; y: 16
                width: parent.width - 32
                spacing: Config.spaceM

                Label { leftPadding: Config.spaceXs; text: root.current?.name ?? ""; font.pixelSize: Config.large; font.weight: Font.Medium }

                SearchBar {
                    id: field
                    width: parent.width
                    height: 52
                    fieldSize: Config.body
                    placeholder: "Search apps, or type a command"
                    onKey: Engine.key()
                    onEscaped: root.selected = ""
                    onBackspaceEmpty: root.selected = ""
                    onAccepted: if (text.trim() !== "") { root.choose(root.apps.length === 1 ? root.apps[0].id : text.trim()); text = "" }
                }

                ScrollList {
                    id: list
                    width: parent.width
                    maxHeight: 280
                    ListEntry {
                        width: list.innerWidth
                        flat: true
                        icon: "auto_mode"
                        title: "Automatic"
                        lit: root.value === ""
                        onClicked: root.choose("")
                    }
                    ListEntry {
                        width: list.innerWidth
                        visible: field.text.trim() !== "" && !root.apps.some(a => a.id === field.text.trim())
                        flat: true
                        icon: "terminal"
                        title: "Use “" + field.text.trim() + "” as a command"
                        onClicked: { root.choose(field.text.trim()); field.text = "" }
                    }
                    Repeater {
                        model: root.apps
                        ListEntry {
                            required property var modelData
                            width: list.innerWidth
                            flat: true
                            lit: root.value === modelData.id
                            icon: "apps"
                            title: modelData.name
                            subtitle: modelData.runInTerminal ? "Runs in a terminal" : ""
                            onClicked: root.choose(modelData.id)
                        }
                    }
                }

                // a command of one's own is a program, unless this says it needs a terminal
                SettingTile {
                    width: parent.width
                    visible: root.selected !== "terminal" && root.value !== "" && !Defaults.entryFor(root.value)
                    title: "Run it in a terminal"
                    icon: "terminal"
                    checked: Defaults.inTerminalFor[root.selected] === true
                    onFlipped: on => root.inTerminal(on)
                }
            }
        }

        ListSection {
            title: "The system opens"
            footer: "Set in Nix (xdg.mimeApps). The island shows them and does not change them."
            Repeater {
                model: Defaults.systemDefaults
                ListEntry {
                    required property var modelData
                    flat: true
                    icon: "open_in_new"
                    title: modelData.kind
                    subtitle: modelData.name
                    activeFocusOnTab: false
                }
            }
        }
    }
}
