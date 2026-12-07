import QtQuick
import Quickshell.Widgets
import qs.modules.island
import qs.modules.parts
import qs.modules.components
import qs.modules.services

// A stream each, so a browser's tabs are apart.
Panel {
    id: root

    // which device it is, when there is a choice: one chip each, the one in use lit
    component Devices: Item {
        id: devices
        property var nodes: []
        property var current: null
        property string key: "o"                 // each choice its own key: two with the same one leave the second out of reach
        signal picked(var node)

        visible: nodes.length > 1
        width: parent.width
        height: visible ? 40 : 0

        Pill {
            id: button
            icon: "expand_more"
            text: Audio.label(devices.current)
            implicitHeight: 40
            shortcut: devices.key
            onClicked: menu.open = !menu.open
        }
        Menu {
            id: menu
            x: 0; y: button.height + Config.spaceXs
            width: 300
            items: devices.nodes.map((n, i) => ({ key: String(i), label: Audio.label(n), checked: n === devices.current }))
            onChosen: key => devices.picked(devices.nodes[Number(key)])
        }
    }

    readonly property int maxRows: 4
    readonly property int rowH: 66
    readonly property int rowGap: 14

    implicitWidth: 640

    icon: Config.symbol.mixer
    title: "Mixer"
    subtitle: Audio.streams.length === 0 ? "No app is playing sound"
            : Audio.streams.length === 1 ? "1 app playing sound" : Audio.streams.length + " apps playing sound"
    actions: [
        Pill {
            kind: "text"
            icon: Config.symbol.media
            iconSize: 22
            shortcut: "m"
            onClicked: Engine.open(Engine.View.Media)
        },
        Pill {
            visible: Defaults.usable("mixer")
            implicitHeight: 48
            icon: "terminal"
            text: Defaults.label("mixer")
            shortcut: "t"
            onClicked: Engine.closeThen(() => Defaults.run("mixer"))
        }]
    spacing: Config.spaceL
    keys: [["← →", "volume, on a slider"], ["Space", "mute"], ["O I", "output, input device"], ["M", "media"], ["⌫", "back"], ["Esc", "close"]]

    Card {
        title: "Output  ·  " + Audio.label(Audio.sink)
        VolumeSlider {
            width: parent.width
            focus: true
            enabled: Audio.sink !== null
        }
        Devices { nodes: Audio.sinks; current: Audio.sink; onPicked: node => Audio.setSink(node) }
    }

    Card {
        visible: Audio.hasMic
        title: "Microphone  ·  " + Audio.label(Audio.source)
        VolumeSlider {
            width: parent.width
            node: Audio.source
            icon: silent ? "mic_off" : "mic"
        }
        Devices { key: "i"; visible: nodes.length > 1; nodes: Audio.sources; current: Audio.source; onPicked: node => Audio.setSource(node) }
    }

    Card {
        title: "Apps"
        EmptyState {
            visible: Audio.streams.length === 0
            width: parent.width
            compact: true
            icon: Config.symbol.muted
            title: "Nothing is playing sound right now"
            color: Config.raised
        }

        // out by its inset, so the rows line up with the sliders above
        ScrollList {
            id: list
            visible: Audio.streams.length > 0
            x: -inset
            width: parent.width + 2 * inset
            spacing: root.rowGap
            maxHeight: root.maxRows * (root.rowH + root.rowGap) - root.rowGap + 2 * inset

            Repeater {
                model: Audio.streams

                Item {
                    id: app
                    required property var modelData
                    readonly property string iconPath: Audio.appIcon(modelData)

                    width: list.innerWidth
                    height: root.rowH

                    Item {
                        id: lead
                        anchors.verticalCenter: parent.verticalCenter
                        width: 44
                        height: 44

                        IconImage {
                            visible: app.iconPath !== ""
                            anchors.centerIn: parent
                            implicitSize: 40
                            asynchronous: true
                            source: app.iconPath
                        }
                        Rectangle {
                            visible: app.iconPath === ""
                            anchors.fill: parent
                            radius: Config.cardRadius
                            color: Config.raised

                            Icon {
                                anchors.centerIn: parent
                                name: Config.symbol.media
                                size: 22
                                color: Config.text
                            }
                        }
                    }

                    Column {
                        id: info
                        anchors { left: lead.right; leftMargin: Config.spaceL; right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: Config.spaceS

                        Item {
                            width: parent.width
                            height: name.implicitHeight

                            Label {
                                id: name
                                x: 2
                                width: Math.min(implicitWidth, parent.width - 2)
                                text: Audio.appName(app.modelData)
                                elide: Text.ElideRight
                                font.pixelSize: Config.body + 1
                                font.weight: Font.Medium
                            }
                            Label {
                                anchors { left: name.right; leftMargin: Config.spaceS; right: parent.right; baseline: name.baseline }
                                visible: text !== ""
                                text: Audio.mediaName(app.modelData)
                                elide: Text.ElideRight
                                color: Config.dim
                                font.pixelSize: Config.small + 1
                            }
                        }

                        VolumeSlider {
                            width: parent.width
                            implicitHeight: 40
                            node: app.modelData
                        }
                    }
                }
            }
        }

    }

    // Who is recording sound: the same apps the microphone light is for, by name
    Card {
        visible: Audio.captures.length > 0
        title: "Listening  ·  apps recording sound"

        Repeater {
            model: Audio.captures

            Item {
                id: rec
                required property var modelData
                readonly property string iconPath: Audio.appIcon(modelData)
                width: parent.width
                height: 44

                IconImage {
                    id: recIcon
                    visible: rec.iconPath !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    implicitSize: 32
                    asynchronous: true
                    source: rec.iconPath
                }
                Rectangle {
                    visible: rec.iconPath === ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32; height: 32; radius: Config.pill(height)
                    color: Config.raised
                    Icon { anchors.centerIn: parent; name: "mic"; size: 18; color: Config.microphone }
                }
                Label {
                    anchors { left: parent.left; leftMargin: 32 + Config.spaceM; right: dot.left; rightMargin: Config.spaceM; verticalCenter: parent.verticalCenter }
                    text: Audio.appName(rec.modelData) + (Audio.mediaName(rec.modelData) !== "" ? "  ·  " + Audio.mediaName(rec.modelData) : "")
                    elide: Text.ElideRight
                }
                Rectangle {
                    id: dot
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: 8; height: 8; radius: Config.pill(height)
                    color: Config.microphone
                }
            }
        }
    }
}
