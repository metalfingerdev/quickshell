import QtQuick
import qs.modules.island
import qs.modules.parts
import qs.modules.components
import qs.modules.services

// One view, two uses: pinned, and the toast Triggers raises when the charger comes or goes or the
// battery runs low.
Item {
    id: root


    Keys.onPressed: event => {
        const t = event.text
        if (t === "]") Backlight.set(Backlight.percent + 5)
        else if (t === "[") Backlight.set(Backlight.percent - 5)
        else { event.accepted = false; return }
        Engine.key()
    }

    Component.onCompleted: Energy.watch(true)
    Component.onDestruction: Energy.watch(false)

    readonly property color levelColor: Config[Energy.tone] ?? Config.primary

    readonly property string status: {
        if (!Energy.present) return "No battery"
        const left = Energy.duration(Energy.minutesLeft)
        if (Energy.full && Energy.plugged) return "Fully charged"
        if (Energy.charging) return "Charging" + (left ? "  ·  full in " + left : "")
        if (Energy.plugged) return "Plugged in, not charging"
        return "On battery" + (left ? "  ·  " + left + " left" : "")
    }

    readonly property var details: [
        Energy.watts > 0 ? { icon: "bolt", text: Energy.watts.toFixed(1) + " W" } : null,
        Energy.fullWh > 0 ? { icon: "battery_full", text: Energy.energyWh.toFixed(1) + " / " + Energy.fullWh.toFixed(1) + " Wh" } : null,
        Energy.health > 0 ? { icon: "favorite", text: "Health " + Energy.health + "%" } : null,
        Energy.cycles > 0 ? { icon: "autorenew", text: Energy.cycles + " cycles" } : null
    ].filter(d => d !== null)

    implicitWidth: 600
    implicitHeight: column.implicitHeight + 48

    // a toast pins on click; the pinned view has the back arrow instead
    MouseArea {
        anchors.fill: parent
        enabled: !Engine.pinned
        onClicked: Engine.open(Engine.View.Battery)
    }

    Column {
        id: column
        x: 24; y: 24
        width: parent.width - 48
        spacing: Config.spaceL

        Header {
            visible: Engine.pinned
            width: parent.width
            icon: Config.symbol.battery
            title: "Battery"
            subtitle: root.status
            onBack: Engine.back()
        }

        Card {
            Item {
                width: parent.width
                height: 76

                Rectangle {
                    id: badge
                    anchors.verticalCenter: parent.verticalCenter
                    width: 76; height: 76; radius: 38
                    color: Config.mix(Config.tile, root.levelColor, 0.22)

                    Icon {
                        anchors.centerIn: parent
                        name: Energy.glyph
                        size: 38
                        filled: true
                        color: root.levelColor
                    }
                }
                Column {
                    anchors { left: badge.right; leftMargin: Config.spaceL; right: parent.right; verticalCenter: parent.verticalCenter }

                    Label {
                        text: Energy.present ? (Energy.percent >= 0 ? Energy.percent + "%" : "…") : "No battery"
                        font.pixelSize: Config.display
                        font.weight: Font.Normal
                        font.features: { "tnum": 1 }
                    }
                    Label {
                        visible: !Engine.pinned
                        width: parent.width
                        text: root.status
                        elide: Text.ElideRight
                        color: Config.dim
                    }
                }
            }

            Progress {
                visible: Energy.present
                width: parent.width
                thickness: 16
                fraction: Energy.percent / 100
                color: root.levelColor
            }
        }

        Flow {
            visible: Energy.present && root.details.length > 0
            width: parent.width
            spacing: Config.spaceS

            Repeater {
                model: root.details

                Rectangle {
                    required property var modelData
                    width: chip.implicitWidth + 28
                    height: 40
                    radius: 20
                    color: Config.tile

                    Row {
                        id: chip
                        anchors.centerIn: parent
                        spacing: Config.spaceS
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: modelData.icon; size: 16; color: Config.dim }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.text
                            font.pixelSize: Config.small + 1
                        }
                    }
                }
            }
        }

        // only on hardware with `charge_control_end_threshold`; asks for the password, as it needs root
        ListSection {
            visible: Engine.pinned && Energy.limitAvailable
            width: parent.width

            ListEntry {
                flat: true
                lit: Energy.limited
                enabled: !Energy.limitBusy
                icon: "battery_saver"
                title: "Charge limit"
                subtitle: Energy.limitBusy ? "Waiting for the password…"
                        : Energy.limited ? "Stops charging at " + Energy.limit + "%" : "Charges to full"
                shortcut: "l"
                onClicked: Energy.toggleLimit()
            }
        }
        // where it stops; many laptops forget it at a restart, so the island says so
        Segmented {
            visible: Engine.pinned && Energy.limitAvailable
            width: parent.width
            options: [60, 70, 80, 90].map(p => ({ key: String(p), label: p + " %" }))
            current: String(Config.chargeLimit)
            onPicked: key => { Config.chargeLimit = Number(key); if (Energy.limited) Energy.setLimit(Config.chargeLimit) }
        }
        Label {
            visible: Engine.pinned && Energy.limitAvailable
            width: parent.width
            wrapMode: Text.Wrap
            color: Config.dim
            font.pixelSize: Config.small
            text: "Changing it asks for your password. Many laptops forget the limit when they restart; a service (TLP, or a systemd unit) keeps it."
        }

        BrightnessSlider {
            visible: Engine.pinned && Backlight.available
            width: parent.width
            implicitHeight: 48
        }

        EmptyState {
            width: parent.width
            visible: !Energy.present
            icon: "battery_unknown"
            title: "No battery"
            hint: "This machine doesn't report one."
        }

        EmptyState {
            width: parent.width
            visible: Engine.pinned && !Toggles.has("powerprofilesctl")
            compact: true
            icon: "speed"
            title: "Power profiles unavailable"
            hint: "Needs power-profiles-daemon (powerprofilesctl)."
        }

        Segmented {
            visible: Engine.pinned && Toggles.profile !== ""
            width: parent.width
            options: Toggles.profiles.map((p, i) => Object.assign({ shortcut: String(i + 1) }, p))      // 1, 2, 3
            current: Toggles.profile
            onPicked: key => Toggles.setProfile(key)
        }

        KeyHints {
            visible: Engine.pinned
            width: parent.width
            keys: [].concat(Backlight.available ? [["[ ]", "brightness"]] : [], Energy.limitAvailable ? [["L", "charge limit"]] : [], [["⌫", "back"]])
        }
    }
}
