//@ pragma Env QT_QPA_PLATFORM=wayland

// The login screen, run by greetd inside cage (modules/system/session in nixos-dotfiles) as the `greeter`
// user, so it can't read the island's settings or anyone's home: its few colours are its own, the pictures
// are the repo's (assets/wallpapers/greeter.gif, assets/avatar.gif), and what it needs from the machine comes as environment variables
// (GREETER_USER, GREETER_USERS as a JSON list, GREETER_SESSION as a JSON command, GREETER_SESSIONS a JSON file of the installed ones, GREETER_READY a file it touches once it is up).
// It looks as the island's lock screen does (modules/lock/LockSurface.qml), after Apple's: at rest the
// picture and the time; a key or the pointer wakes it, and the picture softens behind the sign-in.
// After Nihil-Shell's greeter (MIT). Try the look without logging in: GREETER_DRY=1 qs -p greeter
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd
import Quickshell.Widgets

ShellRoot {
    id: root

    // a shadow, not a backing: the words stay readable on a bright picture and cover none of it
    component Lifted: MultiEffect {
        shadowEnabled: true
        shadowColor: "#000000"
        shadowOpacity: 0.6
        shadowBlur: 0.6
        shadowVerticalOffset: 1
        blurMax: 24
    }

    // `user` owns the folder below (the pictures chosen in Settings); `users` are every account that can log in
    readonly property string user: Quickshell.env("GREETER_USER") || "admin"
    readonly property var users: { try { const l = JSON.parse(Quickshell.env("GREETER_USERS")); if (l.length > 0) return l } catch (e) {} return [user] }
    property string selected: users[0]
    readonly property var fallbackSession: { try { return JSON.parse(Quickshell.env("GREETER_SESSION")) } catch (e) { return ["uwsm", "start", "hyprland-uwsm.desktop"] } }
    // The installed Wayland sessions ([{ id, name, command }]): one means no choice, so no picker. Hyprland under
    // UWSM is the default while it exists.
    FileView { id: sessionsFile; path: Quickshell.env("GREETER_SESSIONS") || ""; blockLoading: true; printErrors: false }
    readonly property var sessions: { try { return JSON.parse(sessionsFile.text()).filter(s => s.command.length > 0) } catch (e) { return [] } }
    property int chosen: -1
    readonly property int chosenIndex: chosen >= 0 && chosen < sessions.length ? chosen : Math.max(0, sessions.findIndex(s => s.id === "hyprland-uwsm"))
    readonly property var session: sessions.length > 0 ? sessions[chosenIndex].command : fallbackSession
    readonly property bool dry: Quickshell.env("GREETER_DRY") === "1"
    // By shellPath, as the island's lock does: a URL resolved against this file outside its own folder
    // doesn't reach the picture (Quickshell intercepts the config's URLs)
    // What the island copied here for it (Settings, Lock screen: Login screen): config.json says which
    // pictures, and the name, shape and softness. Missing or broken, the shipped ones show.
    readonly property string dir: "/var/lib/greeter"
    FileView { id: cfgFile; path: root.dir + "/config.json"; blockLoading: true; printErrors: false }
    readonly property var conf: { try { return JSON.parse(cfgFile.text()) } catch (e) { return {} } }
    // the chosen pictures and name are `user`'s: the others show their login name and an initial
    readonly property bool mine: selected === user
    readonly property string person: mine ? conf.name || user : selected
    readonly property real softness: typeof conf.blur === "number" ? conf.blur : 1
    function asset(name) { return "file://" + Quickshell.shellPath("../assets/" + name) }

    property bool asking: false         // PAM wants an answer
    property bool echo: false           // and it may be seen as typed (a username, a code)
    property bool sent: false
    property string note: ""
    property bool wrong: false
    property int attempts: 0
    property bool going: false
    property real shown: 0              // the whole screen: in at the start, out on the way to the session
    property real ui: 1                 // the login controls alone: they fade first, the picture stays
    property bool playGif: false
    Behavior on shown { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

    // After a login: the controls fade away, the picture plays once (it waits on its first frame until
    // then), and everything fades into the session. A picture still loading, or one that never ends, doesn't
    // hold the login up: each step has its way out.
    property bool gifReady: false
    function farewell() {
        if (going) return
        going = true
        uiOut.start()
    }
    function play() {
        if (!gifReady) { finish(); return }
        playGif = true
        cap.restart()
    }
    function finish() {
        cap.stop()
        playGif = false
        leave.start()
    }

    // The lock's words-on-a-picture colours (Config.pictureInk/pictureDim), its frosted fill, Apple's red
    readonly property color ink: "#f5f5f7"
    readonly property color dim: "#c7c7cc"
    readonly property color muted: "#c7c7cc"
    readonly property color glass: Qt.rgba(0.96, 0.96, 0.97, 0.18)
    readonly property color bad: "#ff453a"
    readonly property string font: "Inter"

    // Awake: the sign-in is wanted, and the picture softens and dims behind it (the lock's veil). A while
    // with nothing typed and it rests again; anything typed keeps it.
    property bool awake: false
    property real veil: awake ? 1 : 0
    Behavior on veil { NumberAnimation { duration: 350 } }
    function wake() { if (going) return; awake = true; rest.restart() }
    Timer { id: rest; interval: 15000; onTriggered: if (input.text === "" && !root.sent) root.awake = false; else restart() }
    signal refused()        // the faces shake their field

    function start() {
        asking = false; echo = false; sent = false
        if (Greetd.available) Greetd.createSession(selected)
    }
    function submit(text) {
        if (text === "" || going || sent || !asking) return
        asking = false
        sent = true
        Greetd.respond(text)
    }
    // Another account: the half-done login is dropped and PAM starts over for the one chosen
    function pick(name) {
        if (going || sent || name === selected) return
        selected = name
        input.text = ""; note = ""; wrong = false; asking = false
        if (Greetd.available) { Greetd.cancelSession(); again.restart() }
        else asking = true
        input.forceActiveFocus()
    }
    // The control the keyboard is on ("" is the field), the same on every face: the accounts and the session when there is a
    // choice, then Restart and Shut down. A ring shows it (Ring); Enter or Space presses it (activate).
    property string focusKey: ""
    readonly property var powers: [{ label: "Restart", command: ["systemctl", "reboot"] }, { label: "Shut down", command: ["systemctl", "poweroff"] }]
    readonly property var controls: (users.length > 1 ? users.map(u => "user:" + u) : [])
        .concat(sessions.length > 1 ? ["session"] : [], powers.map(p => "power:" + p.label))
    function moveFocus(d) {
        const all = [""].concat(controls)
        focusKey = all[(Math.max(0, all.indexOf(focusKey)) + d + all.length) % all.length]
    }
    function activate() {
        if (focusKey.startsWith("user:")) pick(focusKey.slice(5))
        else if (focusKey === "session") { if (!going && sessions.length > 0) chosen = (chosenIndex + 1) % sessions.length }
        else if (focusKey.startsWith("power:")) press(powers.find(p => "power:" + p.label === focusKey))
    }
    // Restart and Shut down ask twice, as the island's Power does: one press by chance doesn't turn it off.
    // One armed state for every face and for the keyboard.
    property string armedPower: ""
    Timer { id: powerDisarm; interval: 3000; onTriggered: root.armedPower = "" }
    function press(p) {
        if (!p || going) return
        if (armedPower !== p.label) { armedPower = p.label; powerDisarm.restart(); return }
        armedPower = ""
        if (!dry) Quickshell.execDetached(p.command)
    }
    // the ring around the control the keyboard is on: outside its edge, so it shows on a lit pill too
    component Ring: Rectangle {
        property bool on: false
        property real u: 1
        visible: on
        anchors { fill: parent; margins: -4 * u }
        radius: height / 2
        color: "transparent"
        border.width: 2
        border.color: root.ink
    }
    // If launching fails, the faces come back instead of staying dark with the field off.
    function back() { leave.stop(); uiOut.stop(); cap.stop(); playGif = false; going = false; ui = 1; shown = 1 }
    function said(text) {
        const words = text.trim()
        if (/^authentication failure$/i.test(words)) return "Incorrect password"
        return words.length > 0 ? words.charAt(0).toUpperCase() + words.slice(1) : words
    }

    // One face per screen when cage extends over several, else one that fills the window
    readonly property var faces: {
        const full = [Qt.rect(0, 0, window.width, window.height)]
        const screens = Quickshell.screens
        if (screens.length < 2) return full
        let left = Infinity, top = Infinity
        for (const s of screens) { left = Math.min(left, s.x); top = Math.min(top, s.y) }
        const out = []
        for (const s of screens) {
            const r = Qt.rect(s.x - left, s.y - top, s.width, s.height)
            if (!(r.width > 0 && r.height > 0 && r.x + r.width <= window.width + 1 && r.y + r.height <= window.height + 1)) return full
            out.push(r)
        }
        return out
    }

    Connections {
        target: Greetd

        function onAuthMessage(message: string, error: bool, responseRequired: bool, echoResponse: bool): void {
            if (responseRequired) {
                root.echo = echoResponse
                root.note = echoResponse ? root.said(message) : root.wrong ? root.note : ""
                root.sent = false
                root.asking = true
                return
            }
            // a reader asking for a finger, or a message from PAM
            root.note = /finger|swipe|sensor|reader/i.test(message) ? "Touch the fingerprint reader" : root.said(message)
            root.wrong = error
        }
        function onAuthFailure(message: string): void {
            root.back()
            root.attempts += 1
            root.wrong = true
            root.note = root.said("authentication failure")
            root.asking = false
            root.sent = false
            input.text = ""
            root.refused()
            again.restart()
        }
        function onReadyToLaunch(): void { root.farewell() }
        function onError(error: string): void {
            root.back()
            root.wrong = true
            root.note = root.said(error)
            again.restart()
        }
    }
    Timer { id: again; interval: 400; onTriggered: root.start() }
    Timer { id: cap; interval: 20000; onTriggered: root.finish() }       // the longest the picture may play
    NumberAnimation { id: uiOut; target: root; property: "ui"; to: 0; duration: 350; easing.type: Easing.InOutQuad; onFinished: root.play() }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    // the start script waits for this file: without it, it falls back to the text greeter
    Process { id: ready; command: ["touch", Quickshell.env("GREETER_READY") || "/dev/null"] }

    FloatingWindow {
        id: window
        title: "Login"
        color: "#000000"
        fullscreen: true
        visible: true

        Component.onCompleted: {
            if (Greetd.available) ready.running = true
            if (Greetd.available) root.start()
            else root.asking = true     // outside greetd (a dry run): the field works, nothing is sent
            root.shown = 1
            input.forceActiveFocus()
        }

        // What's typed, for every face: out of sight, the one thing that takes the keys
        TextInput {
            id: input
            width: 1; height: 1
            opacity: 0
            echoMode: root.echo ? TextInput.Normal : TextInput.Password
            enabled: !root.going
            onTextEdited: { root.wrong = false; root.wake() }
            // a dry run plays the whole sequence on Enter, and sends and starts nothing
            onAccepted: { if (root.dry || !Greetd.available) root.farewell(); else root.submit(text) }
            // The keyboard reaches every control, as a Mac's full keyboard access does, while this field keeps the keys:
            // Tab and Shift+Tab move the ring (focusKey), Enter or Space presses what it is on, and Escape or any other
            // key goes back to the field (the key is typed there). On the field, Escape lets it rest, as Apple's does.
            Keys.onPressed: event => {
                root.wake()
                const k = event.key
                if (k === Qt.Key_Tab || k === Qt.Key_Backtab) { root.moveFocus(k === Qt.Key_Tab ? 1 : -1); event.accepted = true; return }
                if (root.focusKey !== "") {
                    if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) { root.activate(); event.accepted = true; return }
                    const leave = k === Qt.Key_Escape
                    root.focusKey = ""
                    event.accepted = leave           // any other key: on to the field, which types it
                    return
                }
                if (k === Qt.Key_Escape) { text = ""; root.awake = false; event.accepted = true; return }
                event.accepted = false
            }
        }

        Repeater {
            model: root.faces

            Item {
                id: face
                required property rect modelData
                required property int index
                // one unit for every size and gap, so the layout scales with the screen (1 at 1080 p)
                readonly property real u: Math.max(0.7, Math.min(width, height) / 1080)

                x: modelData.x; y: modelData.y
                width: modelData.width; height: modelData.height
                opacity: root.shown

                // Under everything. Only a real move wakes it: Qt re-sends hover while something animates
                // under a still pointer, and the picture fading in would wake it by itself.
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    property point from: Qt.point(-1, -1)
                    onPositionChanged: mouse => {
                        if (from.x < 0) { from = Qt.point(mouse.x, mouse.y); return }
                        if (Math.abs(mouse.x - from.x) + Math.abs(mouse.y - from.y) < 6) return
                        from = Qt.point(mouse.x, mouse.y)
                        root.wake()
                    }
                    onPressed: { root.wake(); input.forceActiveFocus() }
                }

                // The greeter's picture, held on its first frame while you log in, then played once. `playing`
                // also waits for the load: a GIF that isn't Ready yet ignores being told to play.
                AnimatedImage {
                    id: gif
                    anchors.fill: parent
                    // your picture, else the shipped one when yours is empty or can't be loaded
                    property string broken: ""
                    readonly property string mine: root.conf.background ?? ""
                    source: mine !== "" && mine !== broken ? "file://" + root.dir + "/" + mine : root.asset("wallpapers/greeter.gif")
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false            // its frames are tens of megabytes: read as it plays, not kept
                    playing: root.playGif && status === Image.Ready
                    onStatusChanged: {
                        // not right away: a missing file errors while `source` is being set
                        if (status === Image.Error && mine !== "" && mine !== broken) Qt.callLater(() => broken = mine)
                        if (face.index !== 0) return
                        root.gifReady = status === Image.Ready
                        if (status === Image.Error) console.warn("greeter: the picture didn't load:", source)
                    }
                    // one loop: from the last frame on, the screen fades into the session
                    onCurrentFrameChanged: if (face.index === 0 && root.playGif && frameCount > 1 && currentFrame === frameCount - 1) root.finish()

                    // awake, it softens and dims behind the sign-in, as the lock's does; at rest no effect runs.
                    // The login's own fade takes the veil off with the controls, so the loop plays clear.
                    layer.enabled: root.veil * root.ui > 0
                    layer.effect: MultiEffect {
                        blurEnabled: true
                        blur: root.veil * root.ui * root.softness
                        blurMax: 64
                        brightness: -0.18 * root.veil * root.ui
                    }
                }

                Column {
                    id: stack
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -face.height * 0.04
                    width: 360 * face.u
                    opacity: root.ui

                    // the date over the time, as on the lock and on a Mac
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        layer.enabled: true
                        layer.effect: Lifted {}

                        Text {
                            textFormat: Text.PlainText
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Qt.formatDate(clock.date, "dddd d MMMM")
                            color: root.ink
                            font.family: root.font
                            font.pixelSize: 22 * face.u
                            font.weight: Font.DemiBold
                        }
                        Text {
                            textFormat: Text.PlainText
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Qt.formatTime(clock.date, "HH:mm")
                            color: root.ink
                            // Qt's default text renderer looks rough this big
                            renderType: Text.NativeRendering
                            font.family: root.font
                            font.pixelSize: 140 * face.u
                            font.weight: Font.DemiBold
                            font.features: { "tnum": 1 }
                        }
                    }
                    Item { width: 1; height: 56 * face.u }

                    // the avatar the lock screen shows by default; the initial while it loads or if it can't
                    ClippingRectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 96 * face.u
                        height: width
                        radius: root.mine && root.conf.shape === "square" ? 14 * face.u : width / 2
                        color: root.glass

                        Text {
                            textFormat: Text.PlainText
                            anchors.centerIn: parent
                            visible: avatar.status !== Image.Ready
                            text: root.person.charAt(0).toUpperCase()
                            color: root.ink
                            font.family: root.font
                            font.pixelSize: 38 * face.u
                            font.weight: Font.DemiBold
                        }
                        AnimatedImage {
                            id: avatar
                            anchors.fill: parent
                            property string broken: ""
                            readonly property string mine: root.mine ? root.conf.avatar ?? "" : ""
                            source: mine !== "" && mine !== broken ? "file://" + root.dir + "/" + mine : root.mine ? root.asset("avatar.gif") : ""
                            onStatusChanged: if (status === Image.Error && mine !== "" && mine !== broken) Qt.callLater(() => broken = mine)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                            playing: status === Image.Ready
                        }
                    }
                    Item { width: 1; height: 14 * face.u }
                    Text {
                        textFormat: Text.PlainText
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.person
                        color: root.ink
                        font.family: root.font
                        font.pixelSize: 17 * face.u
                        font.weight: Font.DemiBold
                        layer.enabled: true
                        layer.effect: Lifted {}
                    }
                    Item { width: 1; height: 20 * face.u }

                    // the lock's field: a frosted pill, the password as dots, an arrow once something is typed
                    Rectangle {
                        id: field
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 320 * face.u
                        height: 48 * face.u
                        radius: height / 2
                        color: root.glass
                        transform: Translate { id: nudge }

                        Text {          // what a prompt that may be seen asks for, as typed
                            textFormat: Text.PlainText
                            anchors { fill: parent; leftMargin: 20 * face.u; rightMargin: 52 * face.u }
                            visible: root.echo
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideLeft
                            text: input.text
                            color: root.ink
                            font.family: root.font
                            font.pixelSize: 15 * face.u
                        }
                        Row {
                            anchors { left: parent.left; leftMargin: 20 * face.u; verticalCenter: parent.verticalCenter }
                            spacing: 6 * face.u
                            visible: !root.echo
                            Repeater {
                                model: Math.min(input.text.length, 20)
                                Rectangle { width: 8 * face.u; height: width; radius: width / 2; color: root.ink }
                            }
                        }
                        Text {
                            textFormat: Text.PlainText
                            anchors { left: parent.left; leftMargin: 20 * face.u; verticalCenter: parent.verticalCenter }
                            visible: input.text.length === 0
                            text: "Enter Password"
                            color: root.dim
                            font.family: root.font
                            font.pixelSize: 15 * face.u
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: { root.wake(); input.forceActiveFocus() } }

                        Rectangle {
                            anchors { right: parent.right; rightMargin: 6 * face.u; verticalCenter: parent.verticalCenter }
                            visible: input.text !== "" && !root.sent
                            width: 36 * face.u
                            height: width
                            radius: width / 2
                            color: root.ink

                            Text {
                                textFormat: Text.PlainText
                                anchors.centerIn: parent
                                text: "→"
                                color: "#000000"
                                font.family: root.font
                                font.pixelSize: 18 * face.u
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: input.accepted()
                            }
                        }

                        SequentialAnimation {
                            id: shake
                            NumberAnimation { target: nudge; property: "x"; to: -12; duration: 50 }
                            NumberAnimation { target: nudge; property: "x"; to: 10; duration: 70 }
                            NumberAnimation { target: nudge; property: "x"; to: -6; duration: 60 }
                            NumberAnimation { target: nudge; property: "x"; to: 0; duration: 50 }
                        }
                        Connections { target: root; function onRefused() { shake.restart() } }
                    }
                    // always its height, so a message appearing never moves the field
                    Item {
                        width: parent.width
                        height: 44 * face.u

                        Text {
                            textFormat: Text.PlainText
                            anchors.centerIn: parent
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: root.sent ? "Checking…" : root.note
                            color: root.wrong && !root.sent ? root.bad : root.dim
                            font.family: root.font
                            font.pixelSize: 14 * face.u
                            font.weight: Font.Medium
                            layer.enabled: true
                            layer.effect: Lifted {}
                        }
                    }
                }

                // With several sessions, one pill that names the chosen one and cycles on a click
                Rectangle {
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 40 * face.u }
                    visible: root.sessions.length > 1
                    opacity: root.ui
                    width: sessionName.implicitWidth + 32 * face.u
                    height: 38 * face.u
                    radius: height / 2
                    color: sessionArea.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : root.glass

                    Text {
                        textFormat: Text.PlainText
                        id: sessionName
                        anchors.centerIn: parent
                        text: root.sessions.length > 0 ? root.sessions[root.chosenIndex].name : ""
                        color: root.ink
                        font.family: root.font
                        font.pixelSize: 14 * face.u
                        font.weight: Font.Medium
                    }
                    MouseArea {
                        id: sessionArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: !root.going
                        onClicked: { root.chosen = (root.chosenIndex + 1) % root.sessions.length; input.forceActiveFocus() }
                    }
                    Ring { on: root.focusKey === "session"; u: face.u }
                }

                // With several accounts, one pill each: the chosen one is lit
                Row {
                    anchors { left: parent.left; bottom: parent.bottom; margins: 40 * face.u }
                    spacing: 12 * face.u
                    opacity: root.ui
                    visible: root.users.length > 1

                    Repeater {
                        model: root.users

                        Rectangle {
                            id: who
                            required property string modelData
                            readonly property bool on: modelData === root.selected
                            width: name.implicitWidth + 32 * face.u
                            height: 38 * face.u
                            radius: height / 2
                            color: on ? root.ink : whoArea.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : root.glass

                            Text {
                                textFormat: Text.PlainText
                                id: name
                                anchors.centerIn: parent
                                text: who.modelData
                                color: who.on ? "#000000" : root.ink
                                font.family: root.font
                                font.pixelSize: 14 * face.u
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                id: whoArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                enabled: !root.going
                                onClicked: root.pick(who.modelData)
                            }
                            Ring { on: root.focusKey === "user:" + who.modelData; u: face.u }
                        }
                    }
                }

                // Restart and Shut down ask twice, as the island's Power does: one click by chance doesn't turn it off
                Row {
                    anchors { right: parent.right; bottom: parent.bottom; margins: 40 * face.u }
                    spacing: 12 * face.u
                    opacity: root.ui

                    Repeater {
                        model: root.powers

                        Rectangle {
                            id: action
                            required property var modelData
                            readonly property bool armed: root.armedPower === modelData.label
                            width: label.implicitWidth + 32 * face.u
                            height: 38 * face.u
                            radius: height / 2
                            color: armed ? root.bad : area.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : root.glass

                            Text {
                                textFormat: Text.PlainText
                                id: label
                                anchors.centerIn: parent
                                text: action.armed ? "Again?" : action.modelData.label
                                color: action.armed ? "#000000" : root.ink
                                font.family: root.font
                                font.pixelSize: 14 * face.u
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                id: area
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                enabled: !root.going
                                onClicked: root.press(action.modelData)
                            }
                            Ring { on: root.focusKey === "power:" + action.modelData.label; u: face.u }
                        }
                    }
                }
            }
        }

        NumberAnimation {
            id: leave
            target: root
            property: "shown"
            to: 0
            duration: 250
            onFinished: { if (!root.dry && Greetd.available) Greetd.launch(root.session, ["XDG_SESSION_TYPE=wayland"]) }
        }
    }
}
