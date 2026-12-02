import QtQuick
import qs.modules.island
import qs.modules.components
import qs.modules.services
import qs.modules.parts

Panel {
    id: root

    readonly property int tileH: 72
    readonly property int maxRows: 4

    function glyph(d) {
        const i = d.icon || ""
        if (i.includes("headset") || i.includes("headphone")) return "headphones"
        if (i.startsWith("audio")) return "speaker"
        if (i.includes("mouse")) return "mouse"
        if (i.includes("keyboard")) return "keyboard"
        if (i.includes("gaming")) return "stadia_controller"
        if (i.includes("phone")) return "smartphone"
        if (i.includes("computer")) return "computer"
        if (i.includes("tablet")) return "tablet"
        if (i.includes("watch")) return "watch"
        return "bluetooth"
    }

    Component.onDestruction: Bluez.scan(false)

    // the device whose panel is open (more than connect and disconnect: trust, forget)
    property var selected: null
    // an audio device's profiles are read as its panel opens, and again once it is connected
    onSelectedChanged: Bluez.readProfiles(selected?.connected ? selected.address : "")
    Connections {
        target: root.selected
        function onConnectedChanged() { Bluez.readProfiles(root.selected?.connected ? root.selected.address : "") }
    }
    property bool armedForget: false
    Timer { id: disarmForget; interval: 3000; onTriggered: root.armedForget = false }
    function closePanel() { selected = null; armedForget = false }
    // a device forgotten (here or elsewhere) is gone from the list: its panel goes with it
    readonly property bool selectedGone: selected !== null && !Bluez.devices.includes(selected)
    onSelectedGoneChanged: if (selectedGone) closePanel()
    Keys.onEscapePressed: event => { if (root.selected) { root.closePanel(); Engine.key() } else event.accepted = false }

    implicitWidth: 720

    icon: "bluetooth"
    title: "Bluetooth"
    subtitle: Bluez.summary
    actions: [
        Pill {
            visible: Defaults.usable("bluetooth")
            implicitHeight: 48
            icon: "terminal"
            text: Defaults.label("bluetooth")
            shortcut: "t"
            onClicked: Engine.closeThen(() => Defaults.run("bluetooth"))
        },
        Pill {
            visible: Bluez.enabled
            implicitHeight: 48
            icon: "radar"
            text: Bluez.scanning ? "Stop" : "Search"
            active: Bluez.scanning
            shortcut: "s"
            onClicked: Bluez.scan(!Bluez.scanning)
        }
    ]
    spacing: Config.spaceL
    keys: [["1–9", "a device"], ["B", "Bluetooth on/off"], ["S", "search"], ["V", "visible"], ["T", "manager"]].concat(Bluez.canUseWindowsKeys ? [["W", "Windows' pairings"]] : [])
        .concat(Bluez.fixLabel !== "" ? [["P", Bluez.fixLabel.toLowerCase()]] : [], root.selected ? [["R", "pair again"]] : [],
                [["⌫", "back"], ["Esc", root.selected ? "close the panel" : "close"]])

    ListSection {
        ListEntry {
            flat: true
            focus: !Bluez.enabled || Bluez.devices.length === 0
            lit: Bluez.enabled
            icon: Bluez.icon
            title: "Bluetooth"
            subtitle: !Bluez.available ? "No adapter" : Bluez.blocked ? "Blocked by rfkill" : !Bluez.enabled ? "Off" : Bluez.summary
            shortcut: "b"
            enabled: Bluez.available && !Bluez.blocked
            onClicked: Bluez.setEnabled(!Bluez.enabled)
        }
    }

    // This computer, as others see it: visible to a search (for as long as BlueZ allows), and open to pairing
    ListSection {
        visible: Bluez.enabled
        title: "This computer" + (Bluez.adapter?.name ? "  ·  " + Bluez.adapter.name : "")
        ListEntry {
            flat: true
            lit: Bluez.adapter?.discoverable ?? false
            icon: "visibility"
            title: "Visible to others"
            subtitle: (Bluez.adapter?.discoverable ?? false)
                ? "A phone searching can find it" + ((Bluez.adapter?.discoverableTimeout ?? 0) > 0 ? " for " + Math.round(Bluez.adapter.discoverableTimeout / 60) + " min" : "")
                : "Hidden: only devices already paired see it"
            shortcut: "v"
            onClicked: Bluez.setVisible(!(Bluez.adapter?.discoverable ?? false))
        }
        ListEntry {
            flat: true
            lit: Bluez.adapter?.pairable ?? false
            icon: "link"
            title: "Open to pairing"
            subtitle: (Bluez.adapter?.pairable ?? false) ? "A new device may ask to pair" : "Only devices already paired"
            onClicked: Bluez.setPairable(!(Bluez.adapter?.pairable ?? false))
        }
    }

    // A machine that dual-boots: Windows' pairings into Linux, so a device paired in both works in both. Pair it in Linux,
    // then in Windows, then this once here.
    ListSection {
        visible: Bluez.canUseWindowsKeys && Bluez.available
        ListEntry {
            flat: true
            icon: "sync_alt"
            title: Bluez.usingWindowsKeys ? "Using Windows' pairings…" : "Use Windows' pairings"
            subtitle: "For a device paired in Windows too: no pairing again. Asks for your password."
            shortcut: "w"
            enabled: !Bluez.usingWindowsKeys
            onClicked: Bluez.useWindowsKeys()
        }
    }
    Note {
        visible: Bluez.windowsResult !== ""
        width: parent.width
        text: Bluez.windowsResult
        wrapMode: Text.Wrap
        font.family: Config.mono
    }

    EmptyState {
        visible: title !== ""
        width: parent.width
        compact: true
        icon: Bluez.enabled ? "bluetooth_searching" : "bluetooth_disabled"
        title: !Bluez.available ? "No Bluetooth adapter"
             : !Bluez.enabled ? "Turn Bluetooth on to see devices"
             : Bluez.devices.length === 0 ? (Bluez.scanning ? "Searching…" : "No devices yet: Search to find some") : ""
    }

    ScrollList {
        id: list
        visible: Bluez.enabled && Bluez.devices.length > 0
        width: parent.width
        maxHeight: Math.min(6 * 68 + 2 * 48 + 2 * inset, Engine.room - 300)

        Column {
            width: list.innerWidth
            spacing: Config.spaceM

            component DeviceRow: ListEntry {
                required property var device
                required property int number
                flat: true
                focus: number === 0                         // the keyboard starts on the list
                lit: device.connected
                icon: root.glyph(device)
                title: device.name || device.address
                subtitle: Bluez.status(device)
                shortcut: number < 9 ? String(number + 1) : ""
                onClicked: Bluez.activate(device)
                Icon { visible: device.connected; name: "check"; size: 20; color: Config.primary }
                // trust, forget, the address: for a device that is kept
                Pill {
                    visible: device.paired
                    implicitHeight: 36
                    kind: "text"
                    icon: "more_horiz"
                    iconSize: 20
                    Accessible.name: "More about " + (device.name || device.address)
                    onClicked: root.selected = root.selected === device ? null : device
                }
            }

            ListSection {
                title: "My devices"
                visible: mine.count > 0
                Repeater {
                    id: mine
                    model: Bluez.enabled ? Bluez.devices.filter(d => d.paired || d.connected) : []
                    DeviceRow { required property var modelData; required property int index; device: modelData; number: index }
                }
            }
            ListSection {
                title: "Other devices"
                visible: other.count > 0
                Repeater {
                    id: other
                    model: Bluez.enabled ? Bluez.devices.filter(d => !(d.paired || d.connected)) : []
                    DeviceRow { required property var modelData; required property int index; device: modelData; number: index + mine.count }
                }
            }
        }
    }

    // the chosen device: connect or not, whether it may connect by itself, forget
    Rectangle {
        visible: root.selected !== null && !root.selectedGone
        width: parent.width
        height: more.implicitHeight + 32
        radius: Config.cardRadius
        color: Config.tile

        Column {
            id: more
            x: 16; y: 16
            width: parent.width - 32
            spacing: Config.spaceM

            Label {
                leftPadding: Config.spaceXs
                text: root.selected ? (root.selected.name || root.selected.address) : ""
                font.pixelSize: Config.large
                font.weight: Font.Medium
            }
            Label {
                leftPadding: Config.spaceXs
                color: Config.dim
                text: root.selected ? root.selected.address + (root.selected.batteryAvailable ? "  ·  battery " + Math.round(root.selected.battery * 100) + "%" : "") : ""
                font.family: Config.mono
                font.pixelSize: Config.small + 1
            }
            // for headphones: high quality, or the headset with its microphone (calls)
            Segmented {
                visible: Bluez.profiles !== null && Bluez.profiles.profiles.length > 1 && Bluez.profilesFor === (root.selected?.address ?? "")
                width: parent.width
                options: (Bluez.profiles?.profiles ?? []).map(p => ({ key: String(p.index), label: p.label }))
                current: String(Bluez.profiles?.current ?? -1)
                onPicked: key => Bluez.setProfile(Number(key))
            }
            // a file to the device: its path, Enter sends it (progress in Activities)
            SearchBar {
                visible: Bluez.canSend && (root.selected?.connected ?? false)
                width: parent.width
                implicitHeight: 48
                icon: "upload_file"
                placeholder: "Send a file: its path (Enter)"
                fieldSize: Config.body
                onKey: Engine.key()
                onAccepted: { if (root.selected) Bluez.sendFile(root.selected, text); text = "" }
                onEscaped: root.closePanel()
            }
            // its name here; empty puts back its own
            SearchBar {
                id: renameField
                width: parent.width
                implicitHeight: 48
                icon: "edit"
                placeholder: "Rename " + (root.selected?.name ?? "") + " (Enter)"
                fieldSize: Config.body
                onKey: Engine.key()
                onAccepted: { if (root.selected) Bluez.rename(root.selected, text); text = "" }
                onEscaped: root.closePanel()
            }
            SettingTile {
                width: parent.width
                title: "Block it: it may not connect"
                icon: "block"
                checked: root.selected?.blocked ?? false
                onFlipped: on => { if (root.selected) root.selected.blocked = on }
            }
            SettingTile {
                width: parent.width
                title: "It may wake this computer"
                icon: "alarm_on"
                checked: root.selected?.wakeAllowed ?? false
                onFlipped: on => { if (root.selected) root.selected.wakeAllowed = on }
            }
            SettingTile {
                width: parent.width
                title: "Connect by itself when it is near"
                icon: "bluetooth_connected"
                checked: root.selected?.trusted ?? false
                onFlipped: on => { if (root.selected) root.selected.trusted = on }
            }
            Row {
                spacing: Config.spaceM

                Pill {
                    implicitHeight: 52
                    icon: root.selected?.connected ? "link_off" : "link"
                    text: root.selected?.connected ? "Disconnect" : "Connect"
                    shortcut: "x"
                    onClicked: Bluez.activate(root.selected)
                }
                Pill {
                    implicitHeight: 52
                    icon: "delete"
                    shortcut: "f"
                    kind: root.armedForget ? "filled" : "tonal"
                    text: root.armedForget ? "Again to forget" : "Forget"
                    onClicked: {
                        if (!root.armedForget) { root.armedForget = true; disarmForget.restart(); return }
                        const d = root.selected
                        root.closePanel()
                        Bluez.forget(d)
                    }
                }
                // a pairing that went stale (paired again in Windows or on a phone): forget it and pair it anew
                Pill {
                    implicitHeight: 52
                    kind: "tonal"
                    icon: "sync"
                    text: "Pair again"
                    shortcut: "r"
                    onClicked: { const d = root.selected; root.closePanel(); Bluez.repair(d) }
                }
                Pill { implicitHeight: 52; kind: "text"; text: "Close"; onClicked: root.closePanel() }
            }
        }
    }

    // What went wrong, in BlueZ's own reason (BtError.js), and the one thing that fixes it where there is one: Pair again
    // for a stale pairing, Turn on, Try again
    Row {
        visible: Bluez.lastError !== ""
        width: parent.width
        spacing: Config.spaceS
        Note {
            width: parent.width - (fixPill.visible ? fixPill.width + parent.spacing : 0)
            anchors.verticalCenter: parent.verticalCenter
            text: Bluez.lastError
            color: Config.bad
            font.pixelSize: Config.body
        }
        Pill {
            id: fixPill
            visible: Bluez.fixLabel !== ""
            anchors.verticalCenter: parent.verticalCenter
            implicitHeight: 44
            kind: "filled"
            text: Bluez.fixLabel
            shortcut: "p"
            onClicked: Bluez.fix()
        }
    }
}
