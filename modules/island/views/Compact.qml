import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.modules.island
import qs.modules.parts
import qs.modules.components
import qs.modules.services
import "../../services/Art.js" as Art

// The island grows to fit, so it's a capsule of whatever is there.
Item {
    id: root

    implicitWidth: Math.max(120, row.implicitWidth + 32)
    implicitHeight: 36

    // what the capsule shows, in words, for a screen reader: it is all icons and numbers
    Accessible.role: Accessible.StaticText
    Accessible.name: Qt.formatDateTime(clock.date, Config.timeFormat)
        + (Toggles.recording ? ", recording the screen " + Toggles.recordTime : "")
        + (Toggles.memoRecording ? ", recording a voice memo " + Toggles.memoTime : "")
        + (Players.hasTrack ? (Players.playing ? ", playing " : ", paused: ") + (Players.active?.trackTitle ?? "") : "")
        + (Activities.working ? ", " + Activities.label : "")
        + (Notifier.dnd ? ", Do not disturb" : "")
        + (Notifier.unread > 0 ? ", " + Notifier.unread + " unread notifications" : "")
        + (Energy.present && Energy.percent >= 0 && Energy.level !== "ok" && !Energy.plugged ? ", battery " + Energy.percent + " percent" : "")

    // the glass may be clear: what the capsule shows sits on a capsule of its own
    Rectangle {
        anchors { fill: parent; margins: Config.spaceXs }
        radius: Config.pill(height)
        color: Config.tile
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Config.spaceS

        // an activity running (Activities): how far it has got, or a stretch going back and forth
        // while it doesn't say, and what it is
        Row {
            visible: Activities.working
            anchors.verticalCenter: parent.verticalCenter
            spacing: Config.spaceS

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 28; height: 4; radius: Config.pill(height)
                color: Config.tile
                clip: true

                Rectangle {
                    property real sweep: 0
                    height: parent.height
                    radius: Config.pill(height)
                    color: Config.primary
                    width: Activities.level >= 0 ? Math.max(height, parent.width * Activities.level) : parent.width * 0.4
                    x: Activities.level >= 0 || Config.reduceMotion ? 0 : sweep
                    NumberAnimation on sweep {
                        running: Activities.working && Activities.level < 0 && !Config.reduceMotion
                        loops: Animation.Infinite
                        from: -12; to: 28; duration: Config.durationSweep
                    }
                }
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 160)
                elide: Text.ElideRight
                text: Activities.label
                color: Config.dim
            }
        }

        Row {
            visible: Toggles.recording
            anchors.verticalCenter: parent.verticalCenter
            spacing: Config.spaceXs

            Rectangle {
                id: recDot
                anchors.verticalCenter: parent.verticalCenter
                width: 8; height: 8; radius: Config.pill(height)
                color: Config.recording
                SequentialAnimation on opacity {
                    running: Toggles.recording && !Config.reduceMotion          // with Reduce motion it holds still
                    onRunningChanged: if (!running) recDot.opacity = 1
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: Config.durationPulse }
                    NumberAnimation { to: 1; duration: Config.durationPulse }
                }
            }
            // the microphone goes in too
            Icon {
                visible: Toggles.recordingMic
                anchors.verticalCenter: parent.verticalCenter
                name: "mic"
                size: 14
                filled: true
                color: Config.recording
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: Toggles.recordTime
                color: Config.recording
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }

        // a voice memo: the microphone, beating, and how long so far
        Row {
            visible: Toggles.memoRecording
            anchors.verticalCenter: parent.verticalCenter
            spacing: Config.spaceXs

            Icon {
                id: memoMic
                anchors.verticalCenter: parent.verticalCenter
                name: "mic"
                size: 16
                filled: true
                color: Config.recording
                SequentialAnimation on opacity {
                    running: Toggles.memoRecording && !Config.reduceMotion
                    onRunningChanged: if (!running) memoMic.opacity = 1
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.4; duration: Config.durationPulse }
                    NumberAnimation { to: 1; duration: Config.durationPulse }
                }
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: Toggles.memoTime
                color: Config.recording
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }

        ClippingRectangle {
            visible: Players.hasTrack
            anchors.verticalCenter: parent.verticalCenter
            width: 22
            height: 22
            radius: Config.tinyRadius
            color: Config.tile

            CoverImage {
                id: cover
                source: Art.safe(Players.active?.trackArtUrl, Config.remoteArt)
                sourceSize: Qt.size(44, 44)
                visible: status === Image.Ready
                opacity: Players.playing ? 1 : 0.5
            }
            Icon {
                anchors.centerIn: parent
                visible: cover.status !== Image.Ready
                name: "music_note"
                size: 14
                color: Config.primary
            }
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(clock.date, Config.timeFormat)
            font.pixelSize: Config.body + 1
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }

        // sound playing, as the Dynamic Island shows it: bars moving beside the cover (a cue, not a spectrum);
        // paused, a pause mark in their place
        Equalizer {
            visible: Players.hasTrack && Players.playing
            anchors.verticalCenter: parent.verticalCenter
            running: Players.playing
            barWidth: 2
            height: 12
            color: Config.primary
        }
        Icon {
            visible: Players.hasTrack && !Players.playing
            anchors.verticalCenter: parent.verticalCenter
            name: "pause"
            size: 14
            filled: true
            color: Config.dim
        }

        Icon {
            visible: Notifier.dnd
            anchors.verticalCenter: parent.verticalCenter
            name: "do_not_disturb_on"
            size: 16
            filled: true
            color: Config.dim
        }

        // something unread in the notification center
        Icon {
            visible: Notifier.unread > 0
            anchors.verticalCenter: parent.verticalCenter
            name: "notifications_unread"
            size: 16
            filled: true
            color: Config.primary
        }

        // low or critical, and not charging: the level, since the bolt is the only other battery sign
        Row {
            visible: Energy.present && Energy.percent >= 0 && Energy.level !== "ok" && !Energy.charging && !Energy.plugged
            anchors.verticalCenter: parent.verticalCenter
            spacing: Config.spaceXs
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: Energy.glyph
                size: 16
                filled: true
                color: Energy.level === "critical" ? Config.bad : Config.warn
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: Energy.percent + "%"
                color: Energy.level === "critical" ? Config.bad : Config.warn
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }

        Icon {
            visible: Energy.charging
            anchors.verticalCenter: parent.verticalCenter
            name: "bolt"
            size: 16
            filled: true
            color: Config.good
        }
    }
}
