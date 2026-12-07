import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell.Widgets
import qs.modules.island
import qs.modules.components
import qs.modules.services
import "../../services/Art.js" as Art

Item {
    id: root

    readonly property var player: Players.active
    readonly property bool hasLength: Players.length > 0
    readonly property int pad: 24

    function clock(seconds) {
        if (!(seconds >= 0)) return "-:--"
        const s = Math.floor(seconds), m = Math.floor(s / 60)
        return (m >= 60 ? Math.floor(m / 60) + ":" + String(m % 60).padStart(2, "0") : m) + ":" + String(s % 60).padStart(2, "0")
    }

    component MixerButton: Pill {
        kind: "text"
        icon: Config.symbol.mixer
        iconSize: 22
        shortcut: "v"
        onClicked: Engine.open(Engine.View.Mixer)
    }

    // the player's own window, once the island has let go of the keyboard (or it would come up unfocused)
    function openPlayer() {
        const p = player
        if (!p) return
        // as the Dock does: the window itself (through Toplevels), since MPRIS Raise is ignored by most players
        const ids = [p.desktopEntry, p.identity].map(s => String(s ?? "").toLowerCase().replace(/\.desktop$/, "")).filter(Boolean)
        const win = Toplevels.list.find(t => ids.includes((t.appId ?? "").toLowerCase()))
        if (win) Engine.closeThen(() => win.activate())
        else if (p.canRaise) Engine.closeThen(() => p.raise())
        else if (p.desktopEntry) { const e = Defaults.entryFor(p.desktopEntry); if (e) Engine.closeThen(() => Pins.run(e)) }
    }

    Component.onCompleted: Players.watch(true)
    Component.onDestruction: Players.watch(false)

    implicitWidth: player ? 780 : 520
    implicitHeight: (player ? column.implicitHeight : empty.implicitHeight) + 2 * pad

    // clipped to the island's own corners (a notch's top ones are square): unclipped, the blur's square
    // corners stood out past the island's round ones
    ClippingRectangle {
        visible: root.player !== null && backdrop.status === Image.Ready
        anchors.fill: parent
        color: "transparent"
        radius: Config.radius
        topLeftRadius: Config.style === "notch" ? 0 : Config.radius
        topRightRadius: Config.style === "notch" ? 0 : Config.radius

        CoverImage {
            id: backdrop
            source: Art.safe(root.player?.trackArtUrl, Config.remoteArt)
            sourceSize: Qt.size(192, 192)
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: backdrop
            blurEnabled: true
            blur: 1.0
            blurMax: 64
            saturation: 0.2
            opacity: 0.5
        }
    }

    Column {
        id: empty
        visible: !root.player
        x: root.pad; y: root.pad
        width: parent.width - 2 * root.pad
        spacing: Config.spaceL

        Header {
            width: parent.width
            icon: Config.symbol.media
            title: "Media"
            subtitle: "Nothing is playing"
            onBack: Engine.back()

            MixerButton {}
        }
        EmptyState {
            width: parent.width
            icon: "music_off"
            title: "Nothing is playing"
            hint: "Play something in a player or a browser tab and it shows here, with its controls"
        }
        KeyHints {
            width: parent.width
            keys: [["V", "mixer"], ["⌫", "back"], ["Esc", "close"]]
        }
    }

    Column {
        id: column
        visible: root.player !== null
        x: root.pad; y: root.pad
        width: parent.width - 2 * root.pad
        spacing: Config.spaceL

        Header {
            width: parent.width
            icon: Config.symbol.media
            title: "Now playing"
            subtitle: (root.player?.identity ?? "") + "  ·  " + Audio.label(Audio.sink)
            onBack: Engine.back()

            // lyrics, from lrclib.net: off until you ask (it is told the artist and title)
            Pill {
                kind: "text"
                icon: "lyrics"
                iconSize: 22
                active: Config.lyrics
                shortcut: "l"
                Accessible.name: "Lyrics"
                onClicked: Config.lyrics = !Config.lyrics
            }
            Pill {
                visible: root.player !== null
                kind: "text"
                icon: "open_in_new"
                iconSize: 22
                shortcut: "o"
                Accessible.name: "Open " + (root.player?.identity ?? "the player")
                onClicked: root.openPlayer()
            }
            MixerButton {}
        }

        Row {
            width: parent.width
            spacing: Config.spaceXl

            ClippingRectangle {
                id: art
                width: 240
                height: 240
                radius: Config.cardRadius + 4
                color: Config.tile

                Icon {
                    anchors.centerIn: parent
                    visible: cover.status !== Image.Ready
                    name: "music_note"
                    size: 64
                    color: Config.outline
                }
                CoverImage {
                    id: cover
                    source: Art.safe(root.player?.trackArtUrl, Config.remoteArt)
                    sourceSize: Qt.size(480, 480)
                }
                // the picture is also the way to the player itself, where the player can come forward
                ClickArea {
                    enabled: root.player !== null
                    onClicked: root.openPlayer()
                }
            }

            // what plays and its controls, on a tile as tall as the cover: nothing on the bare glass (the blurred cover
            // behind is only there once a cover has loaded, and half see-through)
            Rectangle {
                width: parent.width - art.width - parent.spacing
                height: art.height
                radius: Config.cardRadius + 4
                color: Config.tile

                Column {
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: Config.spaceL }
                    spacing: Config.spaceXs

                    Label {
                        width: parent.width
                        text: root.player?.trackTitle || "Unknown title"
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.Wrap
                        font.pixelSize: Config.headline
                        font.weight: Font.DemiBold
                    }
                    Label {
                        width: parent.width
                        text: root.player?.trackArtist || root.player?.trackAlbum || ""
                        elide: Text.ElideRight
                        color: Config.dim
                        font.pixelSize: Config.large + 1
                    }
                }

                Column {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Config.spaceL }
                    spacing: Config.spaceL

                    Item {
                        visible: root.hasLength
                        width: parent.width
                        height: 20

                        Label {
                            id: elapsed
                            anchors.verticalCenter: parent.verticalCenter
                            width: 52
                            // while dragging: where the drop would seek to
                            text: root.clock(seekBar.dragging ? seekBar.shownFraction * Players.length : Players.position)
                            color: Config.dim
                            font.features: { "tnum": 1 }
                        }
                        Progress {
                            id: seekBar
                            anchors { left: elapsed.right; right: total.left; verticalCenter: parent.verticalCenter }
                            thickness: 6
                            fraction: root.hasLength ? Players.position / Players.length : 0
                            seekable: Players.canSeek
                            onSeek: f => Players.seek(f)
                        }
                        Label {
                            id: total
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            width: 52
                            horizontalAlignment: Text.AlignRight
                            text: root.clock(Players.length)
                            color: Config.dim
                            font.features: { "tnum": 1 }
                        }
                    }

                    Item {
                        width: parent.width
                        height: 76

                        Pill {
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            kind: "text"
                            icon: "shuffle"
                            iconSize: 24
                            implicitHeight: 52
                            active: Players.shuffle
                            shortcut: "s"
                            enabled: root.player?.shuffleSupported ?? false
                            onClicked: Players.toggleShuffle()
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: Config.spaceL

                            Pill {
                                anchors.verticalCenter: parent.verticalCenter
                                icon: "skip_previous"
                                iconSize: 30
                                implicitHeight: 64
                                shortcut: "b"
                                enabled: root.player?.canGoPrevious ?? false
                                onClicked: Players.previous()
                            }
                            // the play button: a rounded square while playing (Material 3's expressive FAB)
                            Pill {
                                anchors.verticalCenter: parent.verticalCenter
                                kind: "filled"
                                icon: Players.playing ? "pause" : "play_arrow"
                                iconSize: 36
                                implicitHeight: 76
                                implicitWidth: 96
                                radius: Players.playing ? 24 : 38
                                shortcut: "p"
                                focus: true                    // Enter/Space toggle playback straight away
                                enabled: Players.canToggle
                                onClicked: Players.toggle()
                                Behavior on radius { NumberAnimation { duration: Config.durationMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: Config.curve } }
                            }
                            Pill {
                                anchors.verticalCenter: parent.verticalCenter
                                icon: "skip_next"
                                iconSize: 30
                                implicitHeight: 64
                                shortcut: "n"
                                enabled: root.player?.canGoNext ?? false
                                onClicked: Players.next()
                            }
                        }

                        Pill {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            kind: "text"
                            icon: Players.loop === "track" ? "repeat_one" : "repeat"
                            iconSize: 24
                            implicitHeight: 52
                            active: Players.loop !== "none"
                            shortcut: "r"
                            enabled: root.player?.loopSupported ?? false
                            onClicked: Players.cycleLoop()
                        }
                    }
                }
            }
        }

        // this player's own volume, apart from the output's
        Slider {
            visible: root.player?.volumeSupported ?? false
            width: parent.width
            icon: (root.player?.volume ?? 0) <= 0 ? "volume_off" : "volume_up"
            title: "Player volume"
            value: root.player?.volume ?? 0
            onMoved: v => { if (root.player) root.player.volume = Math.max(0, Math.min(1, v)) }
        }

        // the words, from lrclib.net: synced ones follow the song
        Rectangle {
            visible: Config.lyrics
            width: parent.width
            height: (Lyrics.lines.length === 0 ? 72 : 176) + 2 * Config.spaceM + (note.visible ? note.implicitHeight + Config.spaceS : 0)
            radius: Config.cardRadius
            color: Config.tile

            EmptyState {
                visible: Lyrics.lines.length === 0
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: Config.spaceM }
                compact: true
                color: Config.raised
                icon: "lyrics"
                title: Lyrics.status === "loading" ? "Looking for the words…"
                     : Lyrics.status === "none" ? "No lyrics found for this one"
                     : Lyrics.status === "error" ? "lrclib.net didn't answer"
                     : "Nothing is playing"
            }
            ListView {
                id: words
                visible: Lyrics.lines.length > 0
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: Config.spaceM }
                height: 176
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: Lyrics.lines
                // a synced song keeps the line being sung in the middle
                Connections {
                    target: Lyrics
                    function onIndexChanged() { if (Lyrics.synced && Lyrics.index >= 0) words.positionViewAtIndex(Lyrics.index, ListView.Center) }
                }
                delegate: Label {
                    required property var modelData
                    required property int index
                    readonly property bool now: Lyrics.synced && index === Lyrics.index
                    width: words.width
                    height: Math.max(implicitHeight + Config.spaceS, 12)
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: modelData.text
                    color: now || !Lyrics.synced ? Config.text : Config.dim
                    font.pixelSize: now ? Config.large + 2 : Config.body + 1
                    font.weight: now ? Font.DemiBold : Font.Normal
                    opacity: now || !Lyrics.synced ? 1 : 0.7
                    Behavior on font.pixelSize { NumberAnimation { duration: Config.durationFast } }
                }
            }
            Label {
                id: note
                visible: true
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Config.spaceM }
                horizontalAlignment: Text.AlignHCenter
                color: Config.dim
                font.pixelSize: Config.small
                text: "From lrclib.net, which is told the artist and title"
            }
        }

        Row {
            width: parent.width
            spacing: Config.spaceXl

            ListSection {
                title: "Output"
                visible: Audio.sinks.length > 0
                width: Players.list.length > 1 ? (parent.width - parent.spacing) / 2 : parent.width
                Repeater {
                    model: Audio.sinks.slice(0, 5)

                    ListEntry {
                        id: output
                        required property var modelData
                        readonly property int level: Audio.level(modelData)
                        readonly property bool silent: Audio.isMuted(modelData)
                        function step(by) { Audio.setLevel(modelData, level + 5 * by) }

                        flat: true
                        icon: Audio.glyph(modelData)
                        title: Audio.label(modelData)
                        active: modelData === Audio.sink
                        wheelable: true
                        onClicked: Audio.setSink(modelData)
                        onScrolled: by => step(by)
                        Keys.onPressed: event => {
                            const t = event.text
                            if (t === "+" || t === "=") step(1)
                            else if (t === "-") step(-1)
                            else { event.accepted = false; return }
                            Engine.key()
                        }

                        Progress {
                            Layout.preferredWidth: 72
                            Layout.alignment: Qt.AlignVCenter
                            fraction: output.silent ? 0 : output.level / 100
                        }
                        Label {
                            Layout.preferredWidth: 44
                            Layout.alignment: Qt.AlignVCenter
                            horizontalAlignment: Text.AlignRight
                            text: output.silent ? "Muted" : output.level + "%"
                            color: output.active ? Config.secondaryInk : Config.dim
                            font.pixelSize: Config.small + 1
                            font.features: { "tnum": 1 }
                        }
                    }
                }
                ListEntry {
                    visible: Audio.sinks.length > 5
                    flat: true
                    icon: "tune"
                    title: (Audio.sinks.length - 5) + " more in the Mixer"
                    onClicked: Engine.open(Engine.View.Mixer)
                }
            }

            ListSection {
                title: "Players"
                visible: Players.list.length > 1
                width: (parent.width - parent.spacing) / 2
                Repeater {
                    model: Players.list

                    ListEntry {
                        id: entry
                        required property var modelData
                        flat: true
                        title: modelData.trackTitle || modelData.identity
                        subtitle: (modelData.trackArtist ? modelData.trackArtist + "  ·  " : "") + modelData.identity
                        active: modelData === Players.active
                        lead: Component {
                            ClippingRectangle {
                                width: 44; height: 44; radius: Config.smallRadius
                                color: Config.raised
                                CoverImage {
                                    source: Art.safe(entry.modelData.trackArtUrl, Config.remoteArt)
                                    sourceSize: Qt.size(88, 88)
                                }
                            }
                        }
                        // chosen by you, it stays the one shown; again, it follows whatever is playing
                        onClicked: Players.picked = Players.picked === modelData ? null : modelData
                        Icon { visible: Players.picked === entry.modelData; name: "keep"; size: 18; color: Config.dim }
                    }
                }
            }
        }

        KeyHints {
            width: parent.width
            keys: [["P", "play / pause"], ["B N", "previous, next"], ["S R", "shuffle, repeat"], ["← →", "seek, on the bar"], ["+ −", "an output's volume"], ["O", "open the player"], ["L", "lyrics"], ["V", "mixer"], ["⌫", "back"], ["Esc", "close"]]
        }
    }
}
