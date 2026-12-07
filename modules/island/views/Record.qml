import QtQuick
import qs.modules.island
import qs.modules.components
import qs.modules.services
import qs.modules.parts

// Recording, in one place: the screen (with or without the microphone) and voice memos. What is being
// recorded shows as the cards the hover shows (time, Stop, Discard); the three tiles start one. The screen
// goes after the island has let go, so the island is not in the picture; a memo starts here and stays in view.
Panel {
    id: root

    readonly property bool busy: Toggles.recording || Toggles.memoRecording
    readonly property bool canScreen: Toggles.has("wf-recorder")
    readonly property bool canMemo: Toggles.has("pw-record")

    icon: "screen_record"
    title: "Record"
    subtitle: Toggles.recording ? "Screen " + Toggles.recordTime + (Toggles.recordingMic ? ", with the microphone" : "")
            : Toggles.memoRecording ? "Voice memo " + Toggles.memoTime
            : !canScreen && !canMemo ? "Nothing to record with"
            : "The screen or your voice"
    implicitWidth: 640
    keys: [["S", "screen"], ["M", "screen and microphone"], ["V", "voice memo"]].concat(Toggles.lastSaved !== "" ? [["L", "the last one"]] : [], [["F", "folder"], ["⌫", "back"]])

    actions: [
        Pill {
            visible: Toggles.lastSaved !== ""
            icon: "play_circle"
            text: "Last"
            shortcut: "l"
            onClicked: Engine.closeThen(() => Toggles.open(Toggles.lastSaved))
        },
        Pill {
            icon: "folder_open"
            shortcut: "f"
            onClicked: Engine.closeThen(() => Toggles.openFolder(Toggles.recordDir))
        }
    ]

    RecordingCard { visible: Toggles.recording; width: parent.width }
    RecordingCard { visible: Toggles.memoRecording; width: parent.width; kind: "memo" }

    Row {
        id: tiles
        spacing: Config.spaceM

        // what each tile does, by what is going on: a screen tile is Stop while the screen records
        readonly property var items: [
            { id: "screen", key: "s", icon: Toggles.recording && !Toggles.recordingMic ? "stop_circle" : "screen_record",
              label: Toggles.recording && !Toggles.recordingMic ? "Stop" : "Screen",
              hint: root.canScreen ? "" : "wf-recorder is missing",
              on: Toggles.recording && !Toggles.recordingMic, usable: root.canScreen && !(Toggles.recording && Toggles.recordingMic),
              run: () => root.screen(false) },
            { id: "mic", key: "m", icon: Toggles.recording && Toggles.recordingMic ? "stop_circle" : "record_voice_over",
              label: Toggles.recording && Toggles.recordingMic ? "Stop" : "Screen + mic",
              hint: root.canScreen ? "" : "wf-recorder is missing",
              on: Toggles.recording && Toggles.recordingMic, usable: root.canScreen && !(Toggles.recording && !Toggles.recordingMic),
              run: () => root.screen(true) },
            { id: "memo", key: "v", icon: Toggles.memoRecording ? "stop_circle" : "mic",
              label: Toggles.memoRecording ? "Stop" : "Voice memo",
              hint: root.canMemo ? "" : "pw-record is missing",
              on: Toggles.memoRecording, usable: root.canMemo,
              run: () => Toggles.voiceMemo(!Toggles.memoRecording) }
        ]

        Repeater {
            model: tiles.items

            Tile {
                id: tile
                required property var modelData
                width: (root.implicitWidth - 2 * root.pad - 2 * tiles.spacing) / 3
                height: 128
                radius: Config.cardRadius + 4
                shortcut: modelData.key
                tint: modelData.on ? Config.recording : "transparent"
                enabled: modelData.usable
                opacity: enabled ? 1 : 0.38
                Accessible.name: modelData.label + (modelData.hint !== "" ? ", " + modelData.hint : "")
                onClicked: modelData.run()

                Column {
                    anchors.centerIn: parent
                    spacing: Config.spaceS

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 56; height: 56; radius: Config.pill(height)
                        color: tile.modelData.on ? Qt.rgba(0, 0, 0, 0.15) : Config.raised
                        Icon {
                            anchors.centerIn: parent
                            name: tile.modelData.icon
                            size: 28
                            filled: tile.modelData.on
                            color: tile.modelData.on ? Config.surface : Config.recording
                        }
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tile.modelData.label
                        color: tile.modelData.on ? Config.surface : Config.text
                        font.weight: tile.modelData.on ? Font.DemiBold : Font.Normal
                    }
                    Label {
                        visible: tile.modelData.hint !== ""
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tile.modelData.hint
                        color: Config.dim
                        font.pixelSize: Config.small
                    }
                }
            }
        }
    }

    // The island goes first, so it isn't what is recorded; a recording already going is stopped from here.
    function screen(mic) {
        if (Toggles.recording) Toggles.record(false, false)
        else Engine.closeThen(() => Toggles.record(true, mic))
    }
}
