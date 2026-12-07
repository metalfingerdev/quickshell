import QtQuick
import qs.modules.island
import qs.modules.components
import qs.modules.services
import qs.modules.parts

// Every colour, in full: the custom colour the theme starts from, and each role of the palette, for dark and
// for light apart. A role set here is drawn exactly as set (alpha too), over whatever the theme made, until
// "Use the theme's" gives it back. Theme is where the colours come from; this is where they end up.
Panel {
    id: root

    readonly property int contentW: 780
    // which mode's colours are being edited; the one showing, to begin with
    property bool editDark: Config.dark
    property string role: "accent"
    readonly property var palette: Config.paletteFor(editDark)
    readonly property var roles: editDark ? Config.rolesDark : Config.rolesLight
    readonly property bool accent: role === "accent"
    readonly property bool overridden: !accent && roles[role] !== undefined && roles[role] !== ""
    readonly property color shown: colourOf(role)

    readonly property var names: [
        ["accent", "Custom colour"], ["primary", "Accent as drawn"], ["primaryInk", "On the accent"],
        ["surface", "Surface"], ["container", "Container"], ["high", "Raised"], ["highest", "Highest"],
        ["secondary", "Selection"], ["secondaryInk", "On selection"], ["text", "Text"], ["dim", "Secondary text"],
        ["outline", "Outline"], ["good", "Good"], ["warn", "Warning"], ["bad", "Bad"]]
    // the palette's own key for a role (primaryInk is onPrimary there: a property can't be called onX)
    function key(r) { return r === "primaryInk" ? "onPrimary" : r === "secondaryInk" ? "onSecondary" : r }
    // a palette keeps some colours as strings ("#aarrggbb", a preset's hex): Qt.darker(x, 1) is the colour itself
    function colourOf(r) { return r === "accent" ? Config.accentFor(editDark) : Qt.darker(palette[key(r)] ?? "transparent", 1) }

    // The colour as the picker holds it (HSV and alpha): a colour forgets its hue in grey, and a knob mustn't
    // jump when it gets there.
    property real hue: 0
    property real saturation: 1
    property real value: 1
    property real alpha: 1
    function load() {
        const c = colourOf(role)
        if (c.hsvHue >= 0) hue = c.hsvHue
        if (c.hsvValue > 0) saturation = c.hsvSaturation
        value = c.hsvValue
        alpha = c.a
    }
    function write(c) {
        Engine.key()
        if (accent) { Config.setAccentFor(editDark, Qt.rgba(c.r, c.g, c.b, 1)); Config.source = "accent"; return }
        const all = Object.assign({}, roles)
        all[key(role)] = Config.argb(c)
        if (editDark) Config.rolesDark = all; else Config.rolesLight = all
    }
    function commit() { if ([hue, saturation, value, alpha].every(isFinite)) write(Qt.hsva(hue, saturation, value, alpha)) }
    function reset() {
        const all = Object.assign({}, roles)
        delete all[key(role)]
        if (editDark) Config.rolesDark = all; else Config.rolesLight = all
        Qt.callLater(load)
    }
    // What a role is drawn on, and how readable it is there: a colour set by hand can make the island unreadable,
    // so the ratio is shown (WCAG: 4.5 reads, 3 is the least for large text and icons).
    readonly property var againstRole: ({ text: "surface", dim: "surface", primary: "surface", outline: "surface", good: "surface",
                                          warn: "surface", bad: "surface", primaryInk: "primary", secondaryInk: "secondary" })
    readonly property string against: againstRole[role] ?? ""
    readonly property real ratio: against === "" ? 0 : Config.contrast(shown, colourOf(against))
    readonly property bool anyOverride: Object.values(roles).some(v => v !== "" && v !== undefined)
    // every role of this mode back to the theme's, the one way out whatever was set
    function resetAll() {
        if (editDark) Config.rolesDark = ({}); else Config.rolesLight = ({})
        Qt.callLater(load)
    }
    onRoleChanged: load()
    onEditDarkChanged: load()
    Component.onCompleted: {
        const b = Toggles.pickBack.split(":")          // back from the eyedropper: the colour it was for
        if (b[0] === "role") { editDark = b[1] === "dark"; role = names.find(n => key(n[0]) === b[2])?.[0] ?? "accent" }
        Toggles.pickBack = ""
        load()
    }
    Component.onDestruction: if (accent) Config.remember(Config.accentFor(editDark))
    readonly property var savedNow: accent ? Config.savedAccents.find(e => e.hex === Config.hex(Config.accentFor(editDark))) ?? null : null

    // the eyedropper (hyprpicker): the island lets go of the screen first; Triggers brings this view back
    function pick() {
        const view = Engine.view, target = accent ? "accent" : "role:" + (editDark ? "dark" : "light") + ":" + key(role)
        Engine.closeThen(() => Toggles.pickColour(target, view))
    }

    // the colour as typed (#rrggbb, or #rrggbbaa where it has an alpha), to the clipboard
    property bool copied: false
    function copyShown() {
        Toggles.copyText(Config.hex(shown) + (accent || shown.a >= 1 ? "" : Math.round(shown.a * 255).toString(16).padStart(2, "0")))
        copied = true
        copiedReset.restart()
    }
    Timer { id: copiedReset; interval: 1500; onTriggered: root.copied = false }

    implicitWidth: contentW + 2 * pad

    icon: Config.symbol.colours
    title: "Colours"
    subtitle: (root.names.find(n => n[0] === root.role)?.[1] ?? root.role) + "  ·  " + Config.hex(root.shown) + (root.accent ? "" : Math.round(root.shown.a * 255).toString(16).padStart(2, "0"))
              + (root.overridden ? "  ·  set by you" : root.accent ? "" : "  ·  the theme's")
    actions: Row {
        spacing: Config.spaceS

        Pill {
            icon: "content_copy"
            text: root.copied ? "Copied" : "Copy"
            implicitHeight: 48
            shortcut: "c"
            onClicked: root.copyShown()
        }
        Pill {
            visible: Toggles.has("hyprpicker")
            icon: "colorize"
            text: "Pick from the screen"
            implicitHeight: 48
            shortcut: "e"
            onClicked: root.pick()
        }
    }
    spacing: Config.spaceL
    keys: [["← → ↑ ↓", "saturation, brightness"], ["Tab", "hue, opacity, hex"], ["C", "copy hex"], ["E", "pick from the screen"], ["S", "save with a name"], ["U", "the theme's colour"], ["A", "the theme's for all"], ["⌫", "back"], ["Esc", "close"]]

    Segmented {
        width: parent.width
        options: [{ key: "dark", label: "Dark colours", icon: "dark_mode" }, { key: "light", label: "Light colours", icon: "light_mode" }]
        current: root.editDark ? "dark" : "light"
        onPicked: key => root.editDark = key === "dark"
    }

    // every role, as a swatch: the ring marks the one being edited, the dot one set by hand
    Grid {
        width: parent.width
        columns: 5
        columnSpacing: Config.spaceS
        rowSpacing: Config.spaceS

        Repeater {
            model: root.names

            Rectangle {
                id: cell
                required property var modelData
                readonly property bool chosen: root.role === modelData[0]
                readonly property bool set: modelData[0] !== "accent" && root.roles[root.key(modelData[0])] !== undefined
                readonly property bool keyboardSelected: activeFocus && Config.focusVisible
                width: (parent.width - 4 * Config.spaceS) / 5
                height: 52
                radius: Config.innerRadius
                color: chosen ? Config.raised : Config.state(Config.tile, Config.text, area.containsMouse, area.pressed || keyboardSelected)
                activeFocusOnTab: true
                function activate() { root.role = modelData[0] }
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData[1]
                Accessible.description: Config.hex(root.colourOf(modelData[0])) + (set ? ", set by you" : "")
                Accessible.checked: chosen

                Rectangle {
                    id: swatch
                    x: Config.spaceS
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28; height: 28; radius: Config.pill(height)
                    color: root.colourOf(cell.modelData[0])
                    border.width: 1
                    border.color: Config.raised
                }
                Label {
                    anchors { left: swatch.right; leftMargin: Config.spaceS; right: parent.right; rightMargin: Config.spaceS; verticalCenter: parent.verticalCenter }
                    text: cell.modelData[1]
                    elide: Text.ElideRight
                    font.pixelSize: Config.small + 1
                    font.weight: cell.chosen ? Font.DemiBold : Font.Normal
                }
                Rectangle {
                    visible: cell.set
                    anchors { right: parent.right; top: parent.top; margins: Config.spaceXs }
                    width: 6; height: 6; radius: Config.pill(height)
                    color: Config.primary
                }
                ClickArea { id: area; onClicked: cell.activate() }
                FocusRing { on: cell.keyboardSelected }
            }
        }
    }

    Row {
        width: parent.width
        spacing: Config.spaceL

        ColourMap {
            width: parent.width - side.width - parent.spacing
            height: 260
            hue: root.hue
            saturation: root.saturation
            value: root.value
            onMoved: (h, s, v) => { root.hue = h; root.saturation = s; root.value = v; root.commit() }
        }

        Column {
            id: side
            width: 260
            spacing: Config.spaceM

            // the colour as it will be drawn, on the island's own surface, so its alpha shows
            Rectangle {
                width: parent.width
                height: 80
                radius: Config.innerRadius
                color: Config.surface
                Rectangle {
                    anchors { fill: parent; margins: Config.spaceS }
                    radius: Config.innerRadius - Config.spaceS
                    color: root.shown
                    border.width: 1
                    border.color: Config.raised
                }
            }

            // how readable the role is on what it is drawn on
            Label {
                visible: root.against !== ""
                width: parent.width
                wrapMode: Text.Wrap
                font.pixelSize: Config.small + 1
                color: root.ratio < 3 ? Config.bad : root.ratio < 4.5 ? Config.warn : Config.dim
                text: root.ratio.toFixed(1) + " : 1 on " + (root.names.find(n => n[0] === root.against)?.[1] ?? root.against).toLowerCase()
                      + "  ·  " + (root.ratio >= 7 ? "very readable" : root.ratio >= 4.5 ? "readable" : root.ratio >= 3 ? "low" : "hard to read")
            }

            Label { visible: !root.accent; text: "Opacity"; color: Config.dim }
            ColourBar {
                visible: !root.accent
                width: parent.width
                title: "Opacity"
                checker: true
                value: root.alpha
                colourAt: t => Qt.hsva(root.hue, root.saturation, root.value, t)
                onMoved: v => { root.alpha = v; root.commit() }
            }

            Rectangle {
                width: parent.width
                height: 44
                radius: height / 2
                color: Config.tile
                // a hex of the wrong length does nothing, so it says so
                readonly property bool wrongLength: hex.text !== "" && ![6, 8].includes(hex.text.replace("#", "").length)
                border.width: hex.activeFocus || wrongLength ? 2 : 0
                border.color: wrongLength ? Config.bad : Config.primary

                TextInput {
                    id: hex
                    anchors { fill: parent; leftMargin: Config.spaceL; rightMargin: Config.spaceL }
                    verticalAlignment: TextInput.AlignVCenter
                    activeFocusOnTab: true
                    color: Config.text
                    font.family: Config.mono
                    font.pixelSize: Config.body + 1
                    maximumLength: 9
                    validator: RegularExpressionValidator { regularExpression: /#?[0-9A-Fa-f]{0,8}/ }
                    clip: true
                    // #rrggbb, or #rrggbbaa with the alpha last, as people write it
                    function apply() {
                        const d = text.replace("#", "")
                        if (d.length !== 6 && d.length !== 8) return
                        const n = i => parseInt(d.substr(i, 2), 16) / 255
                        root.write(Qt.rgba(n(0), n(2), n(4), d.length === 8 ? n(6) : 1))
                        text = ""
                        root.load()
                    }
                    Keys.onPressed: event => {
                        Engine.key()
                        // empty, Backspace goes back as in every other field
                        if (event.key === Qt.Key_Backspace && hex.text === "") { Engine.back(); event.accepted = true; return }
                        event.accepted = false
                    }
                    Keys.onReturnPressed: apply()
                    Keys.onEnterPressed: apply()

                    Text {
                        textFormat: Text.PlainText
                        visible: hex.text === ""
                        anchors.verticalCenter: parent.verticalCenter
                        text: Config.hex(root.shown) + (root.accent ? "" : Math.round(root.shown.a * 255).toString(16).padStart(2, "0"))
                        color: Config.dim
                        font: hex.font
                    }
                }
            }

            // name the custom colour and keep it in the Custom row, as the ready-made ones are
            Row {
                visible: root.accent
                width: parent.width
                spacing: Config.spaceS

                Rectangle {
                    width: parent.width - savePill.width - parent.spacing
                    height: 44
                    radius: height / 2
                    color: Config.tile
                    border.width: nameField.activeFocus ? 2 : 0
                    border.color: Config.primary

                    TextInput {
                        id: nameField
                        anchors { fill: parent; leftMargin: Config.spaceL; rightMargin: Config.spaceL }
                        verticalAlignment: TextInput.AlignVCenter
                        activeFocusOnTab: true
                        color: Config.text
                        font.pixelSize: Config.body + 1
                        maximumLength: 24
                        clip: true
                        function save() {
                            if (Config.saveAccent(text, Config.accentFor(root.editDark))) { text = ""; Engine.key() }
                        }
                        Keys.onPressed: event => {
                            Engine.key()
                            if (event.key === Qt.Key_Backspace && nameField.text === "") { Engine.back(); event.accepted = true; return }
                            event.accepted = false
                        }
                        Keys.onReturnPressed: save()
                        Keys.onEnterPressed: save()

                        Text {
                            textFormat: Text.PlainText
                            visible: nameField.text === ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.savedNow ? "Saved as " + root.savedNow.name : "Name this colour"
                            color: Config.dim
                            font: nameField.font
                        }
                    }
                }
                Pill {
                    id: savePill
                    implicitHeight: 44
                    icon: root.savedNow && nameField.text === "" ? "delete" : "bookmark_add"
                    text: root.savedNow && nameField.text === "" ? "Remove" : "Save"
                    shortcut: "s"
                    onClicked: root.savedNow && nameField.text === "" ? Config.forgetAccent(root.savedNow.hex) : nameField.save()
                }
            }

            Pill {
                visible: root.overridden
                width: parent.width
                icon: "restart_alt"
                text: "Use the theme's"
                shortcut: "u"
                onClicked: root.reset()
            }
            // every colour set by hand, gone with no undo: a second press, as the island's other such buttons ask
            Pill {
                id: resetAllPill
                property bool armed: false
                visible: root.anyOverride
                width: parent.width
                kind: armed ? "filled" : "text"
                icon: "undo"
                text: armed ? "Again: every colour set by hand goes" : "Use the theme's for all"
                shortcut: "a"
                onClicked: {
                    if (!armed) { armed = true; disarmAll.restart(); return }
                    armed = false
                    root.resetAll()
                }
                Timer { id: disarmAll; interval: 3000; onTriggered: resetAllPill.armed = false }
            }
        }
    }
}
