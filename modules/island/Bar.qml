import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

import qs.modules.island
import qs.modules.components
import qs.modules.services
import qs.modules.parts

//   Loader item ──implicit size──► proxy (invisible, snaps instantly, the truth)
//                                    └──► sx/sy/sw/sh (eased) ──► surface (visible)
// Two rects so input and layout get the final rect at once, while only the picture animates.
//
// Every Bar shares the Engine, but only the one on Engine.activeScreen draws the island: a second copy
// would load every view, and its text fields, twice. The others only keep their top-edge hot zone.
// The glass is Hyprland's (hypr/modules/look.lua blurs layers named glass:*), or hyprglass's. The shadow
// isn't: Hyprland only shadows windows, so the island casts its own, from a window of its own.
Scope {
    id: root

    required property var modelData
    readonly property var screen: modelData
    readonly property bool active: Engine.activeScreen === screen.name

    readonly property bool notch: Config.style === "notch"
    readonly property real gap: Config.tv("gap", notch ? 0 : 8)
    Binding { target: Engine; property: "room"; value: root.screen.height - 2 * root.gap - 24; when: root.active }
    Binding { target: Engine; property: "roomWidth"; value: root.screen.width - 2 * root.edgePad; when: root.active }
    Binding { target: Engine; property: "screenW"; value: root.screen.width; when: root.active }
    Binding { target: Engine; property: "screenH"; value: root.screen.height; when: root.active }
    readonly property real edgePad: Config.tv("edgePad", 8)
    readonly property real hotZone: Config.tv("hotZone", 4)
    readonly property bool debug: Engine.debug
    readonly property int space: gap + Math.ceil(36 * Config.scale)

    // no handle over a fullscreen window: it would sit on the video or the game; the hot zone still reveals
    readonly property bool fullscreen: Desktops.fullscreenOn(screen)
    readonly property bool strip: Engine.hidden && Config.handle === "strip" && !fullscreen
    readonly property real stripW: Config.tv("stripW", 96)
    readonly property real stripH: Config.tv("stripH", 5)

    // true: the view sits at its final screen position and the surface slides over it, instead of riding inside it
    readonly property bool pinView: false

    // `shown` is the view the island has taken the size of: it lags `target` until the next view has loaded
    readonly property int target: Engine.view
    property int shown: -1
    // Locking, the island grows over the whole screen and takes every input, and the lock takes over
    // from it (Lock.qml); unlocked, it shrinks back from there. A view open then closes first.
    readonly property bool covering: Session.covering && active
    onCoveringChanged: if (covering) Engine.close()
    // A capture the island started (Toggles.capture: its screenshot, the colour picker): nothing of the island is drawn,
    // at once and not faded, so no half of it is caught. The frames counted in the overlay say when it is gone.
    readonly property bool capturing: Toggles.capturing && active
    // A view that asks for the whole screen (`cover`, the agent's full screen) gets what the lock gets: the surface
    // grows to the screen's edges, solid. Unlike covering, the view stays, and the island stays open and takes keys as usual.
    readonly property bool filling: active && !covering && current.item?.cover === true
    readonly property bool wholeScreen: covering || filling
    // covering the screen the island is solid, whatever its opacity: it hides the screen as the lock comes
    // Never below hyprland's ignore_alpha (look.lua, 0.01) and the glass mask's threshold (plugins.lua): at 0 the
    // island would draw nothing, and the glass, which takes its shape from what is drawn, would go with it.
    // 3/255 is that and no more: a shape for the glass, with no tint of the dark or light colour on it.
    // Filling it is the colour of the containers on it (Config.tile), so the view reads as one sheet, not boxes on a backdrop.
    property color fill: filling ? Qt.rgba(Config.tile.r, Config.tile.g, Config.tile.b, 1)
                       : covering ? Qt.rgba(Config.surface.r, Config.surface.g, Config.surface.b, 1)
                                  : Qt.rgba(Config.island.r, Config.island.g, Config.island.b, Math.max(0.012, Config.islandAlpha))
    Behavior on fill { ColorAnimation { duration: Config.durationMedium } }
    onTargetChanged: show()

    // The x the shown view is centred on (Engine.anchorX, -1 = screen centre). Opening a view moves
    // Engine.anchorX at once, but the island only follows once swap has loaded that view, so it moves
    // in one go. Sliding off at the old size first put the load (it blocks) and the new size's
    // redirect in the middle of the slide: a visible stutter.
    property real anchor: -1
    Connections {
        target: Engine
        // the snapshot, not Engine.view: that binding may not have caught up yet
        function onAnchorXChanged() { if (Engine.snapshot.view === root.shown) root.anchor = Engine.anchorX }
        // Expanded has no keyboard, so no focus ring or keycap means anything in it
        function onPeekedChanged() { if (Engine.peeked) Config.focusVisible = false }
    }

    // The Behaviors are off until `armed`, so the startup layout (window going 0 -> real size) and
    // the moment this Bar becomes the active one snap into place instead of sliding in.
    property real sx: 0
    property real sy: 0
    property real sw: 0
    property real sh: 0

    Behavior on sx { enabled: root.armed; Motion {} }
    Behavior on sy { enabled: root.armed; Motion {} }
    Behavior on sw { enabled: root.armed; Motion {} }
    Behavior on sh { enabled: root.armed; Motion {} }

    property bool armed: false
    Timer { id: armTimer; onTriggered: root.armed = true }
    function disarm(ms) { armed = false; armTimer.interval = ms; armTimer.restart() }

    // Arriving on this screen (the island followed you here) it fades in at its size, rather than appearing
    property real arrival: 1
    NumberAnimation { id: arrive; target: root; property: "arrival"; to: 1; duration: Config.reduceMotion ? 0 : Config.durationMedium }
    onActiveChanged: { if (active) { disarm(150); arrival = 0; arrive.restart(); show() } else armed = false }

    // Clamped against the FINAL width, so it is right on the first frame.
    function abscissa(w, center) {
        const c = center >= 0 ? center : overlay.width / 2
        return Math.round(Math.max(edgePad, Math.min(overlay.width - w - edgePad, c - w / 2)))
    }
    function snap() {
        sx = proxy.x; sy = proxy.y
        sw = proxy.width; sh = proxy.height
    }

    // The pointer is at the screen's top edge: on the spacer's hot zone or, where the overlay lies
    // over it (a notch), in the overlay's own top strip. That holds the island but isn't "on" it.
    // A notch's top strip over the island is the island's own, unless auto-hide is on: then it is the edge
    // that reveals it.
    // The tray is the island's too, though it's a window of its own: passing between them keeps a peek, the
    // pointer on it pauses countdowns, and auto-hide can't take the tray from under the pointer. One flag for
    // both, so the crossing sends nothing when the two touch, and only the grace when they don't.
    readonly property bool hovering: overlay.onIsland || trayHover.hovered
    onHoveringChanged: Engine.hover(hovering, !overlay.onIsland)

    readonly property bool atEdge: !covering && (edgeHover.hovered
        || (pointer.hovered && pointer.point.position.y < hotZone && (Engine.autoHide || !root.notch || !overlay.overX(pointer.point.position.x))))
    onAtEdgeChanged: Engine.edge(atEdge, screen.name)
    // A screen unplugged with the pointer on it takes its Bar away without a "left": the engine would hold its
    // countdowns for good.
    Component.onDestruction: {
        if (hovering) Engine.hover(false)
        if (atEdge) Engine.edge(false)
    }

    function pinShown() {
        if (Engine.toast) Engine.open(Registry.get(Engine.view)?.opens ?? Engine.view)
        else if (Engine.atRest || Engine.peeked) Engine.open(Engine.View.Tabs)
    }

    // One motion, not three steps. Two loaders: the view being left stays on show while the next one loads, off the
    // main thread (a Loader destroys its item the moment its source changes, and a synchronous load froze a frame).
    // When the new view is ready its size is known, so at once the island starts to morph to it, takes its x, and the
    // two views cross-fade inside the growing surface. Then the old one is let go.
    property Item current: slotA              // the view the island has the size of
    property Item outgoing: null              // the one fading out, until `cleanup`
    readonly property Item other: current === slotA ? slotB : slotA

    function show() {
        if (!active) { shown = target; return }
        finishFade()
        if (current.view === target && current.status !== Loader.Null) {      // already there: drop what was loading
            other.source = ""; other.view = -1
            return
        }
        other.view = target
        other.source = Registry.get(target)?.url ?? ""
    }
    // called as a slot becomes Ready: only the one that was asked for, and only once
    function commit(slot) {
        if (slot !== other || slot.view !== target) return
        anchor = Engine.anchorX
        shown = slot.view
        outgoing = current
        current = slot
        cleanup.restart()
        // two siblings can't both hold the focus: this one takes it, once it is on show (and so can have it)
        Qt.callLater(() => {
            if (slot !== current) return
            slot.forceActiveFocus()
            if (!slot.focusedInside(slot.item)) slot.step(true)
        })
    }
    function finishFade() {
        cleanup.stop()
        if (outgoing) { outgoing.source = ""; outgoing.view = -1; outgoing = null }
    }
    Timer { id: cleanup; interval: 160; onTriggered: root.finishFade() }

    Component.onCompleted: { snap(); show(); disarm(500) }

    // Its own window: it reserves the screen space (auto-hide off), or is the hot zone on EVERY screen
    // (auto-hide on), so reaching any screen's edge can call an idle island there.
    PanelWindow {
        id: spacer

        screen: root.screen
        visible: root.active || Engine.autoHide
        anchors { top: true; left: true; right: true }
        implicitHeight: Engine.autoHide ? root.hotZone : root.space
        exclusionMode: Engine.autoHide ? ExclusionMode.Ignore : ExclusionMode.Auto
        color: "transparent"
        mask: Region { item: Engine.autoHide ? edge : null }
        WlrLayershell.layer: WlrLayer.Overlay       // or the hot zone is under a fullscreen window

        // only over the island, so the rest of the edge stays the app's (Firefox's tabs in fullscreen)
        Item {
            id: edge
            readonly property real w: Math.max(proxy.width, root.stripW) + (root.notch ? 2 * cornerL.width : 0)
            x: proxy.x + proxy.width / 2 - w / 2
            width: w
            height: parent.height
            HoverHandler { id: edgeHover }
        }
    }

    // The island's shadow, in a window of its own on the top layer, under the island's (overlay): in the
    // overlay its soft alpha would take the glass (Hyprland's blur, hyprglass) too, so their cut-off had
    // to sit above it, and an island more see-through than that lost its glass. Takes no input. It fades
    // out as the island goes see-through, where its dark core would show; over a fullscreen window
    // (above the top layer) there is none.
    PanelWindow {
        screen: root.screen
        visible: root.active && Config.shadowStrength > 0 && !root.capturing
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        WlrLayershell.namespace: "quickshell:shadow"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        RectangularShadow {
            readonly property bool open: !Engine.atRest
            property real lift: open ? Config.tv("shadowLiftOpen", 16) : Config.tv("shadowLift", 5)

            // in a notch it carries on above the screen, so it doesn't thin out toward the top edge
            x: root.sx
            y: root.sy - (root.notch ? radius : 0)
            width: root.sw
            height: root.sh + (root.notch ? radius : 0)
            radius: surface.r
            offset: Qt.vector2d(0, lift)
            blur: open ? Config.tv("shadowBlurOpen", 56) : Config.tv("shadowBlur", 22)
            color: Qt.rgba(0, 0, 0, open ? Config.tv("shadowAlphaOpen", 0.5) : Config.tv("shadowAlpha", 0.42))
            opacity: Engine.hidden || root.wholeScreen ? 0 : Math.max(0, Math.min(1, (Config.islandAlpha - 0.3) / 0.5)) * Config.shadowStrength

            Behavior on lift    { Motion {} }
            Behavior on blur    { Motion {} }
            Behavior on color   { ColorAnimation { duration: Config.motionMs } }
            Behavior on opacity { NumberAnimation { duration: Config.durationMedium } }
        }
    }

    // Input only where it counts: the island's FINAL rect, the whole screen while a view is pinned (a
    // click outside closes it), nothing while hidden (the handle is only a hint; the hot zone reveals).
    PanelWindow {
        id: overlay

        screen: root.screen
        visible: root.active
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        // the notch's inverted corners are the island's too, so they take the pointer as it does
        mask: Region {
            item: root.covering ? outside : Engine.hidden ? null : Engine.pinned && !Engine.focusGrab ? outside : proxy
            Region { item: root.notch && !root.covering && !Engine.hidden && !Engine.pinned ? cornerL : null }
            Region { item: root.notch && !root.covering && !Engine.hidden && !Engine.pinned ? cornerR : null }
        }

        WlrLayershell.namespace: "glass:island"     // Hyprland's glass (hypr/modules/look.lua)
        WlrLayershell.layer: WlrLayer.Overlay       // the top layer is drawn under fullscreen windows
        // Pinned views get the keyboard (the user is here). Rest, Peek and Toast never take it, so
        // neither the pointer passing over the island nor a toast can steal typing from an app.
        // The lock's cover is always Exclusive; a pinned view OnDemand with a focus grab (Engine.focusGrab), as Hyprland drops
        // every focus grab while a layer is exclusive, or Exclusive as before.
        WlrLayershell.keyboardFocus: !root.active ? WlrKeyboardFocus.None
            : root.covering ? WlrKeyboardFocus.Exclusive
            : Engine.pinned ? (Engine.focusGrab ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive)
            : WlrKeyboardFocus.None

        // The grab gives the island the keyboard while a view is pinned, and is cleared by a click anywhere else (on a window,
        // another layer): the view closes then, and the click goes on to what was clicked.
        HyprlandFocusGrab {
            windows: [overlay]
            active: root.active && Engine.focusGrab && Engine.pinned && !root.covering
            onCleared: if (Engine.pinned && Engine.focusGrab) Engine.close()
        }

        // Whether this window really has the keyboard (Hyprland sent it), not only asked for it.
        // Engine.closeThen waits for it to go before it moves Hyprland's focus.
        Item {
            readonly property bool has: Window.active
            onHasChanged: if (root.active) Engine.hasKeyboard = has
        }

        // Two frames drawn with the island at nothing, and it is off the screen: the capture may start (Toggles.gone)
        FrameAnimation {
            property int frames: 0
            running: root.capturing && Toggles.waiting
            onRunningChanged: frames = 0
            onTriggered: if (++frames >= 2) Toggles.gone()
        }

        MouseArea {
            id: outside
            anchors.fill: parent
            enabled: (Engine.pinned && !Engine.focusGrab) || root.covering
            acceptedButtons: Qt.AllButtons
            onPressed: mouse => {
                if (root.covering) return
                if (mouse.button === Qt.BackButton) Engine.back(); else Engine.close()
            }
        }

        // The pointer is on the island while it is inside the FINAL rect (the proxy, like the input mask), not
        // the moving surface, so what counts as on the island doesn't shift while it animates, and below the
        // top-edge strip (atEdge), so reaching for the edge never expands a notch. On the window's root item,
        // so no control in the view can take the hover from it.
        HoverHandler {
            id: pointer
            // The pointer is back: focus rings hide until the keyboard moves focus again. Only a real
            // move counts: Qt re-sends hover every frame something animates under a still pointer
            // (the morph, a toast), and that used to hide the ring right after every key.
            // The first position after the pointer enters (or the island appears under it) is
            // only the baseline.
            property point last: Qt.point(-1, -1)
            onHoveredChanged: if (!hovered) last = Qt.point(-1, -1)
            onPointChanged: {
                const p = point.position
                if (last.x < 0) { last = Qt.point(p.x, p.y); return }
                if (Math.abs(p.x - last.x) + Math.abs(p.y - last.y) < 3) return
                last = Qt.point(p.x, p.y)
                if (Config.focusVisible) Config.focusVisible = false
            }
        }
        // Whether x is over the island: its final rect, and in a notch the two corners beside it.
        function overX(x) {
            return x >= proxy.x - (root.notch ? cornerL.width : 0) && x < proxy.x + proxy.width + (root.notch ? cornerR.width : 0)
        }
        // not while covering: the whole screen is the island then, and a hover would start the peek under the lock
        readonly property bool onIsland: !root.covering && pointer.hovered
            && overX(pointer.point.position.x)
            && pointer.point.position.y >= (Engine.autoHide || !root.notch ? Math.max(proxy.y, root.hotZone) : proxy.y)
            && pointer.point.position.y < proxy.y + proxy.height

        // the final rects of the anti-corners (AntiCorner draws them from the animated one)
        component CornerBox: Item {
            y: proxy.y
            width: Math.min(12, proxy.height / 2)
            height: width
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.BackButton
                onClicked: mouse => mouse.button === Qt.BackButton ? Engine.back() : root.pinShown()
            }
        }
        CornerBox { id: cornerL; x: proxy.x - width }
        CornerBox { id: cornerR; x: proxy.x + proxy.width }

        Item {
            id: proxy

            // held while the next view loads, so the island never flashes to 0
            property real viewW: 0
            property real viewH: 0

            Binding {
                target: proxy; property: "viewW"
                value: root.current.viewW
                when: root.current.item !== null
                restoreMode: Binding.RestoreNone
            }
            Binding {
                target: proxy; property: "viewH"
                value: root.current.viewH
                when: root.current.item !== null
                restoreMode: Binding.RestoreNone
            }

            width: root.wholeScreen ? overlay.width : root.strip ? root.stripW : viewW
            height: root.wholeScreen ? overlay.height : root.strip ? root.stripH : viewH
            x: root.wholeScreen ? 0 : root.abscissa(width, root.anchor)
            y: root.wholeScreen ? 0 : root.strip ? 0 : Engine.hidden ? -height - root.gap : root.gap

            // callLater coalesces the burst of x/y/w/h changes into one snap
            onXChanged:      Qt.callLater(root.snap)
            onYChanged:      Qt.callLater(root.snap)
            onWidthChanged:  Qt.callLater(root.snap)
            onHeightChanged: Qt.callLater(root.snap)

            Rectangle {
                anchors.fill: parent
                visible: root.debug
                color: Qt.rgba(Config.primary.r, Config.primary.g, Config.primary.b, 0.2)
            }
        }

        // Drawn outside the surface (which clips), from the same animated rect.
        component AntiCorner: Shape {
            id: corner
            property bool leading: true
            readonly property real a: width

            y: root.sy
            width: Math.min(12, root.sh / 2)
            height: width
            visible: root.notch && root.sh > 1 && !root.filling
            opacity: root.capturing ? 0 : root.arrival
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: root.fill
                strokeColor: "transparent"
                startX: 0; startY: corner.leading ? 0 : corner.a
                PathLine { x: corner.leading ? corner.a : 0; y: 0 }
                PathLine { x: corner.a; y: corner.leading ? corner.a : 0 }
                PathQuad {
                    x: 0; y: corner.leading ? 0 : corner.a
                    controlX: corner.leading ? corner.a : 0; controlY: 0
                }
            }
        }
        AntiCorner { leading: true;  x: root.sx - width }
        AntiCorner { leading: false; x: root.sx + root.sw }

        Rectangle {
            id: surface
            opacity: root.capturing ? 0 : root.arrival

            // the corners square off over the last quarter of the screen's height, so covering it the island
            // fills it to its corners, and they round again as it shrinks back (no view is that tall)
            readonly property real r: Math.min(height / 2, Config.radius * Config.scale)
                                      * Math.max(0, Math.min(1, 4 * (1 - height / overlay.height)))

            x: root.sx
            y: root.sy
            width: root.sw
            height: root.sh

            topLeftRadius: root.notch ? 0 : r
            topRightRadius: root.notch ? 0 : r
            bottomLeftRadius: r
            bottomRightRadius: r
            color: root.fill
            clip: true                     // content is revealed, never squished

            // Under every control of the view, and no control takes the mouse's back button, so it works anywhere on the island.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.BackButton
                onClicked: mouse => mouse.button === Qt.BackButton ? Engine.back() : root.pinShown()
            }

            // Hidden behind the handle, the view fades out instead of showing a sliver of itself.
            Item {
                anchors.fill: parent
                opacity: Engine.hidden || root.covering ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: Config.durationMedium } }

                // The view always has its FINAL size, even while the surface is still smaller.
                // Inactive screens load nothing, so e.g. the launcher's text field exists once, not per monitor.
                component Slot: ViewLoader {
                    id: slot

                    property int view: -1                  // what it was asked to hold
                    // The island's Size, and nothing else: a view taller than the screen scrolls its own body (Panel,
                    // ScrollList), it is never shrunk, so the corners and the type stay as chosen.
                    readonly property real fit: Config.scale
                    readonly property real viewW: item ? Math.round(item.implicitWidth * fit) : 0
                    readonly property real viewH: item ? Math.min(Math.round(item.implicitHeight * fit), item.cover === true ? 1e9 : Engine.room) : 0

                    active: root.active
                    asynchronous: true
                    enabled: slot !== root.outgoing        // the view being left takes no more keys
                    // the current one is shown, the other waits (loading) or fades out
                    opacity: slot === root.current ? 1 : 0
                    visible: slot === root.current || slot === root.outgoing     // an unseen item can't take the focus, so not while it fades in
                    Behavior on opacity { NumberAnimation { duration: slot === root.current ? Config.durationMedium : Config.durationFast } }

                    onCancel: Engine.close()
                    onBack: Engine.back()
                    onActivity: Engine.key()
                    onNavigated: Config.focusVisible = true
                    onStatusChanged: if (status === Loader.Ready) root.commit(slot)

                    // laid out at 100 %, drawn at the island's Size
                    width: viewW / fit
                    height: viewH / fit
                    scale: fit
                    transformOrigin: Item.TopLeft

                    x: root.pinView ? proxy.x - surface.x : (surface.width - viewW) / 2
                    y: root.pinView ? proxy.y - surface.y : 0
                }
                Slot { id: slotA }
                Slot { id: slotB }
            }

            // Debug: text on the bare glass outlined in red (docs/design.md: every label sits in a container), for what the
            // lint can't see statically (a colour transparent at runtime, a visible switch). Read once a second, only in debug.
            Repeater {
                model: root.bare
                Rectangle {
                    required property rect modelData
                    x: modelData.x; y: modelData.y; width: modelData.width; height: modelData.height
                    color: "transparent"
                    border.width: 2
                    border.color: Config.bad
                }
            }
        }

    }

    property var bare: []
    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: Engine.debug && root.active
        onTriggered: root.bare = root.findBare()
        onRunningChanged: if (!running) root.bare = []
    }
    // Every visible text in the view on show whose middle no filled rectangle (a tile, a card, a backing) lies under.
    // Paint order is not checked: a debug aid, not a proof.
    function findBare() {
        const view = current.item
        if (!view) return []
        const fills = [], texts = []
        const walk = it => {
            for (let k = 0; k < it.children.length; k++) {
                const c = it.children[k]      // an index loop: Qt's list properties, as ViewLoader walks them
                if (!c.visible || c.opacity === 0) continue
                const r = c.mapToItem(surface, 0, 0, c.width, c.height)
                if (c.border !== undefined && c.color !== undefined && c.color.a > 0.05) fills.push(r)
                else if (c.font !== undefined && typeof c.text === "string" && c.text !== "" && c.width > 0) texts.push(r)
                walk(c)
            }
        }
        walk(view)
        return texts.filter(t => {
            const cx = t.x + t.width / 2, cy = t.y + t.height / 2
            return !fills.some(f => cx >= f.x && cx <= f.x + f.width && cy >= f.y && cy <= f.y + f.height)
        })
    }

    // Beside the island, not on it: the tray to its left, the camera and microphone lights to its right. A
    // window of its own, off the glass layer, so neither takes a glass edge of its own.
    PanelWindow {
        screen: root.screen
        visible: root.active && !root.wholeScreen && !root.capturing
        anchors { top: true; left: true; right: true }
        implicitHeight: 64
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region { item: tray.visible ? tray : null; Region { item: tasks.visible ? tasks : null } }
        WlrLayershell.namespace: "quickshell:beside"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        // the mask is the tray alone, so this is the pointer on the tray
        HoverHandler { id: trayHover }

        // beside the island whatever it shows, as the lights are; this window takes its own clicks, so a
        // view's click-outside doesn't reach it
        TrayGroup {
            id: tray
            visible: Tray.strip.length > 0 && !Engine.hidden
            x: Math.max(root.edgePad, root.sx - width - (root.notch ? Config.spaceL : Config.spaceS))
            y: Math.max(4, root.sy + Math.min(root.sh, 36 * Config.scale) / 2 - height / 2)      // the resting island, at its Size
        }

        // right of the lights when they show, else right of the island, and never off the screen
        TasksChip {
            id: tasks
            visible: Tasks.open > 0 && !Engine.hidden
            x: Math.min(root.screen.width - width - root.edgePad,
                        (privacy.visible ? privacy.x + privacy.width : root.sx + root.sw) + (root.notch ? Config.spaceL : Config.spaceS))
            y: Math.max(4, root.sy + Math.min(root.sh, 36 * Config.scale) / 2 - height / 2)      // the resting island, at its Size
        }

        PrivacyLights {
            id: privacy
            readonly property bool small: Engine.hidden
            dot: small ? 5 : 8

            // beside the island, but never off the screen when the island sits near its edge
            x: Math.min(root.screen.width - width - root.edgePad, root.sx + root.sw + (root.notch ? Config.spaceL : Config.spaceS))
            y: Math.max(small ? 0 : 4, root.sy + Math.min(root.sh, 36 * Config.scale) / 2 - height / 2)      // the resting island, at its Size
        }
    }
}
