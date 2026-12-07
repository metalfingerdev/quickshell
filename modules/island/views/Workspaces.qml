import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.modules.island
import qs.modules.components
import qs.modules.services
import qs.modules.overview

// The keys and the wheel only move the selection: Hyprland moves once, when the island has let go of
// the keyboard (see selectWorkspace), so it never goes back to where it was.
Item {
    id: root

    readonly property var cfg: OverviewConfig

    readonly property var screen: QsWindow.window?.screen ?? null
    readonly property var monitor: (screen ? Hyprland.monitorFor(screen) : null) ?? Hyprland.focusedMonitor
    readonly property var monitorData: Desktops.monitorById(monitor?.id)

    // usable area of that monitor in logical px (what a window's `at`/`size` are measured in)
    readonly property real monitorScale: monitorData?.scale ?? monitor?.scale ?? 1
    readonly property bool rotated: (monitorData?.transform ?? 0) % 2 === 1
    readonly property var reserved: monitorData?.reserved ?? [0, 0, 0, 0]
    readonly property real physicalW: monitorData?.width ?? monitor?.width ?? 1920
    readonly property real physicalH: monitorData?.height ?? monitor?.height ?? 1080
    readonly property real usableW: Math.max(1, (rotated ? physicalH : physicalW) / monitorScale - reserved[0] - reserved[2])
    readonly property real usableH: Math.max(1, (rotated ? physicalW : physicalH) / monitorScale - reserved[1] - reserved[3])

    readonly property int rows: cfg.rows
    readonly property int columns: cfg.columns
    readonly property int workspacesShown: rows * columns
    readonly property int gap: cfg.workspaceSpacing
    readonly property int pad: cfg.padding

    // the configured scale, shrunk when the island wouldn't fit on the screen
    // Bar draws views at Config.scale, so at 100 % the screen is that much narrower
    readonly property real maxContentWidth: (screen?.width ?? usableW) * cfg.maxWidthFraction / Config.scale - pad * 2
    readonly property real previewScale: Math.max(0.02, Math.min(cfg.scale,
        (maxContentWidth - (columns - 1) * gap) / (columns * usableW)))
    readonly property real tileW: Math.round(usableW * previewScale)
    readonly property real tileH: Math.round(usableH * previewScale)
    readonly property real numberSize: cfg.workspaceNumberBaseSize * monitorScale * previewScale

    readonly property int workspaceOffset: cfg.useWorkspaceMap ? Number(cfg.workspaceMap[monitor?.id] ?? 0) : 0
    readonly property int activeWorkspaceId: Math.max(1, Math.min(100, monitor?.activeWorkspace?.id ?? Desktops.activeId))
    property int selectedId: activeWorkspaceId
    onActiveWorkspaceIdChanged: selectedId = activeWorkspaceId
    readonly property int workspaceGroup: Math.floor((selectedId - workspaceOffset - 1) / workspacesShown)
    readonly property int minWorkspaceId: workspaceGroup * workspacesShown + 1 + workspaceOffset
    readonly property int maxWorkspaceId: minWorkspaceId + workspacesShown - 1

    // the wheel steps through every workspace, not only the visible group
    readonly property int stepMin: workspaceOffset + 1
    readonly property int stepMax: Math.max(stepMin + workspacesShown - 1, Desktops.highestId(stepMin), activeWorkspaceId)

    function toVisualRow(r)    { return cfg.orderBottomUp ? rows - r - 1 : r }
    function toVisualColumn(c) { return cfg.orderRightLeft ? columns - c - 1 : c }
    function rowOf(id)    { return toVisualRow(Math.floor((id - workspaceOffset - 1) / columns) % rows) }
    function columnOf(id) { return toVisualColumn((id - workspaceOffset - 1) % columns) }
    function workspaceInCell(r, c) { return minWorkspaceId + toVisualRow(r) * columns + toVisualColumn(c) }
    function inGroup(id) { return id >= minWorkspaceId && id <= maxWorkspaceId }

    readonly property var rowsWithContent: {
        if (!cfg.hideEmptyRows) return null
        const used = ({})
        for (const id of [activeWorkspaceId, selectedId]) if (inGroup(id)) used[rowOf(id)] = true
        for (const win of Desktops.windowList) {
            const id = Number(win?.workspace?.id ?? -1)
            if (id >= minWorkspaceId && id <= maxWorkspaceId) used[rowOf(id)] = true
        }
        return used
    }
    readonly property int visibleRowCount: {
        if (!rowsWithContent) return rows
        let n = 0
        for (let i = 0; i < rows; i++) if (rowsWithContent[i]) n++
        return Math.max(1, n)
    }
    function rowVisible(r) { return !rowsWithContent || !!rowsWithContent[r] }
    function visibleRowPosition(r) {
        if (!rowsWithContent) return r
        let p = 0
        for (let i = 0; i < r; i++) if (rowsWithContent[i]) p++
        return p
    }

    readonly property var specialNames: cfg.showSpecialWorkspaces
        ? Desktops.specialWorkspaceNames(monitor?.name, monitor?.id, cfg.specialWorkspaces) : []

    readonly property real gridW: columns * tileW + (columns - 1) * gap
    readonly property real gridH: visibleRowCount * tileH + (visibleRowCount - 1) * gap
    readonly property real stripGap: gap * 2.8

    readonly property real headerH: header.implicitHeight + Config.spaceM

    implicitWidth: content.width + pad * 2
    readonly property real footerH: 36
    implicitHeight: content.height + headerH + footerH + pad * 2

    Component.onCompleted: Desktops.watch(true)
    Component.onDestruction: Desktops.watch(false)

    readonly property string openSpecial: String(monitorData?.specialWorkspace?.name ?? "").replace(/^special:/, "")

    // Each closes the island first and acts once it has let go of the keyboard (Engine.closeThen).
    // The other way round, Hyprland went back to the window it had before: a switch to an empty
    // workspace bounced back, and a hidden special workspace reopened.
    function selectWorkspace(id) {
        const special = openSpecial        // a workspace switch alone leaves it open over the workspace
        if (id === activeWorkspaceId && !special) { Engine.close(); return }
        Engine.closeThen(() => { if (special) Desktops.toggleSpecial(special); Desktops.focus(id) })
    }
    function selectWindow(address) { Engine.closeThen(() => Desktops.focusWindow(address)) }

    // A window from the keyboard: Tab steps through the selected workspace's windows (a ring on its preview), Enter goes to
    // it, Shift with a digit moves it to that workspace, Delete twice closes it (as a middle click twice does).
    property string pickedAddress: ""
    onSelectedIdChanged: pickedAddress = ""
    function windowsHere() {
        return Toplevels.inRange(selectedId, selectedId).map(t => Toplevels.addressOf(t)).filter(a => a !== "")
    }
    function pickWindow(d) {
        const all = windowsHere()
        if (all.length === 0) { pickedAddress = ""; return }
        const i = all.indexOf(pickedAddress)
        pickedAddress = all[i < 0 ? (d > 0 ? 0 : all.length - 1) : (i + d + all.length) % all.length]
    }
    function pickedPreview() {
        for (let i = 0; i < previews.count; i++) if (previews.itemAt(i)?.address === pickedAddress) return previews.itemAt(i)
        return null
    }
    function moveWindow(ws) {
        if (pickedAddress === "") return
        Desktops.moveWindowToWorkspace(pickedAddress, ws)
        const a = pickedAddress
        selectedId = ws                       // the ring goes with it
        pickedAddress = a
    }
    function toggleSpecial(name)   { Engine.closeThen(() => Desktops.toggleSpecial(name)) }
    function createSpecial() {
        const name = Desktops.nextSpecialWorkspaceName(specialNames)
        Engine.closeThen(() => Desktops.toggleSpecial(name))
    }

    function navigate(key) {
        const index = Math.max(0, Math.min(workspacesShown - 1, selectedId - minWorkspaceId))
        let row = toVisualRow(Math.floor(index / columns))
        let column = toVisualColumn(index % columns)
        let target = -1

        if (key === Qt.Key_Left || key === Qt.Key_H)       column = (column - 1 + columns) % columns
        else if (key === Qt.Key_Right || key === Qt.Key_L) column = (column + 1) % columns
        else if (key === Qt.Key_Up || key === Qt.Key_K)    row = (row - 1 + rows) % rows
        else if (key === Qt.Key_Down || key === Qt.Key_J)  row = (row + 1) % rows
        else if (key >= Qt.Key_1 && key <= Qt.Key_9) {
            if (key - Qt.Key_0 > workspacesShown) return false
            target = minWorkspaceId + key - Qt.Key_1
        } else if (key === Qt.Key_0 && workspacesShown >= 10) target = minWorkspaceId + 9
        else return false

        if (target === -1) target = minWorkspaceId + toVisualRow(row) * columns + toVisualColumn(column)
        selectedId = Math.max(minWorkspaceId, Math.min(maxWorkspaceId, target))
        return true
    }
    function step(delta) {
        let target = selectedId + delta
        if (target < stepMin) target = stepMax
        if (target > stepMax) target = stepMin
        selectedId = target
    }

    // Super+Tab held (Held): each Tab moves the selection, letting go of Super goes there
    Connections {
        target: Held
        function onStepped(view, delta) { if (view === Engine.View.Workspaces) root.step(delta) }
        function onChosen(view) { if (view === Engine.View.Workspaces) root.selectWorkspace(root.selectedId) }
    }

    QtObject {
        id: dragState

        readonly property string createTarget: "__create_special_workspace__"
        property int fromWorkspace: -1
        property int targetWorkspace: -1
        property string targetSpecial: ""
        property var specialNames: root.specialNames
        readonly property bool idle: targetWorkspace === -1 && targetSpecial === ""

        function reset() { fromWorkspace = -1; targetWorkspace = -1; targetSpecial = "" }
    }

    // Snapshot mode: previews re-capture when windows change.
    property int recaptureToken: 0
    Connections {
        target: Hyprland
        enabled: root.cfg.eventPreviews
        function onRawEvent(event) {
            const name = String(event?.name ?? "")
            if (name === "openwindow" || name === "closewindow" || name === "movewindow") root.recaptureToken += 1
        }
    }

    // This view owns its keys; Escape still bubbles to ViewLoader.
    Item {
        focus: true
        Keys.onPressed: event => {
            event.accepted = false                               // unhandled keys go on to ViewLoader
            if (event.key === Qt.Key_Escape) {
                if (root.pickedAddress !== "") { root.pickedAddress = ""; event.accepted = true }      // off the window first
                return
            }
            Engine.key()
            // Shift with a digit: by the key, not its symbol (Shift+1 is "!" on one layout and something else on another)
            const digit = event.nativeScanCode >= 10 && event.nativeScanCode <= 19 ? (event.nativeScanCode - 9) % 10 || 10 : -1
            if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) { root.pickWindow(event.key === Qt.Key_Tab ? 1 : -1); event.accepted = true }
            else if ((event.modifiers & Qt.ShiftModifier) && digit > 0 && root.pickedAddress !== "") { root.moveWindow(digit); event.accepted = true }
            else if (event.key === Qt.Key_Delete && root.pickedAddress !== "") { root.pickedPreview()?.askClose(); event.accepted = true }
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (root.pickedAddress !== "") root.selectWindow(root.pickedAddress); else root.selectWorkspace(root.selectedId)
                event.accepted = true
            }
            else if (event.key === Qt.Key_Backspace) { Engine.back(); event.accepted = true }
            else if (root.navigate(event.key)) event.accepted = true
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const dy = event.angleDelta.y
            if (!dy) return
            root.step(dy > 0 ? -1 : 1)
            event.accepted = true
        }
    }

    // clicks on the padding between tiles belong to the view, not to the island behind it
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: mouse => mouse.accepted = true
    }

    Header {
        id: header
        x: root.pad
        y: root.pad
        width: content.width
        icon: Config.symbol.overview
        title: "Workspaces"
        subtitle: "Click to go · drag a window to move it · middle-click twice closes it"
        onBack: Engine.back()
    }

    Item {
        id: content

        x: root.pad
        y: root.pad + root.headerH
        width: root.gridW
        height: root.gridH + (strip.visible ? root.stripGap + strip.height : 0)

        Item {
            width: root.gridW
            height: root.gridH

            Repeater {
                model: root.workspacesShown

                delegate: WorkspaceTile {
                    required property int index
                    readonly property int rowIndex: Math.floor(index / root.columns)
                    readonly property int colIndex: index % root.columns

                    visible: root.rowVisible(rowIndex)
                    x: colIndex * (root.tileW + root.gap)
                    y: root.visibleRowPosition(rowIndex) * (root.tileH + root.gap)
                    width: root.tileW
                    height: root.tileH
                    workspaceId: root.workspaceInCell(rowIndex, colIndex)
                    previewScale: root.previewScale
                    numberSize: root.numberSize
                    dnd: dragState

                    onActivated: id => root.selectWorkspace(id)
                }
            }
        }

        SpecialStrip {
            id: strip

            visible: root.cfg.showSpecialWorkspaces
            y: root.gridH + root.stripGap
            names: root.specialNames
            openName: root.openSpecial
            sectionWidth: root.gridW
            tileHeight: root.tileH
            fallbackTileWidth: root.tileW
            previewScale: root.previewScale
            spacing: root.gap
            monitorData: root.monitorData
            monitorId: root.monitor?.id ?? 0
            dnd: dragState
            tip: sharedTip
            dragLayer: floatLayer
            recaptureToken: root.recaptureToken

            onToggleRequested: name => root.toggleSpecial(name)
            onCreateRequested: root.createSpecial()
            onWindowActivated: address => root.selectWindow(address)
        }

        // The windows of the visible workspaces: one layer over the whole grid (not one per tile),
        // so a thumbnail can be dragged from any tile onto any other, or onto the special strip.
        Item {
            width: content.width
            height: content.height
            z: root.cfg.windowZ

            Repeater {
                id: previews
                model: ScriptModel { values: Toplevels.inRange(root.minWorkspaceId, root.maxWorkspaceId) }

                delegate: WindowPreview {
                    required property var modelData
                    required property int index
                    readonly property int tileColumn: root.columnOf(workspaceId)
                    readonly property int tileRow: root.visibleRowPosition(root.rowOf(workspaceId))

                    toplevel: modelData
                    dnd: dragState
                    tip: sharedTip
                    widgetMonitorData: root.monitorData
                    widgetMonitorId: root.monitor?.id ?? 0
                    previewScale: root.previewScale
                    availableWorkspaceWidth: root.tileW
                    availableWorkspaceHeight: root.tileH
                    xOffset: (root.tileW + root.gap) * tileColumn
                    yOffset: (root.tileH + root.gap) * tileRow
                    baseZ: root.cfg.windowZ + index
                    recaptureToken: root.recaptureToken

                    picked: address !== "" && address === root.pickedAddress
                    onActivated: address => root.selectWindow(address)
                }
            }

            component Outline: Rectangle {
                property int workspaceId: -1
                readonly property int column: root.columnOf(workspaceId)
                readonly property int row: root.visibleRowPosition(root.rowOf(workspaceId))

                visible: root.inGroup(workspaceId)
                x: (root.tileW + root.gap) * column
                y: (root.tileH + root.gap) * row
                width: root.tileW
                height: root.tileH
                color: "transparent"
                radius: Math.max(4, root.cfg.screenRounding * root.previewScale)
                border.width: 2
            }

            Outline {
                workspaceId: root.activeWorkspaceId
                visible: root.inGroup(workspaceId) && workspaceId !== root.selectedId
                z: root.cfg.dragZ - 2
                border.color: Qt.alpha(root.cfg.colors.accent, 0.35)
            }

            Outline {
                workspaceId: root.selectedId
                z: root.cfg.dragZ - 1
                border.color: root.cfg.colors.accent

                Behavior on x { NumberAnimation { duration: root.cfg.moveFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Config.curve } }
                Behavior on y { NumberAnimation { duration: root.cfg.moveFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Config.curve } }
            }
        }
    }

    KeyHints {
        x: root.pad
        y: root.pad + root.headerH + content.height + Config.spaceM
        width: content.width
        keys: root.pickedAddress !== ""
            ? [["Tab", "next window"], ["↵", "go to it"], ["⇧ 1–9", "move it there"], ["Del Del", "close it"], ["Esc", "back to workspaces"]]
            : [["← → ↑ ↓ · H J K L", "select"], ["1–9", "pick one"], ["Tab", "its windows"], ["wheel", "step through all"], ["↵", "go"], ["⌫", "back"], ["Esc", "close"]]
    }

    // thumbnails dragged out of a special tile live here (the tile clips them)
    Item {
        id: floatLayer
        anchors.fill: parent
        z: root.cfg.dragZ + 1
    }

    WindowTip {
        id: sharedTip
        z: root.cfg.dragZ + 2
    }
}
