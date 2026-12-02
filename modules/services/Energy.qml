pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.modules.components
import "Power.js" as Power

// The battery, from UPower (nixos-dotfiles' power module turns it on): its display device is every battery added up, and it
// says when anything changes, so nothing is polled. Each threshold warns once per discharge (check()). Without UPower there is
// no battery here: the views say so, and nothing fails. Only the charge limit and the cycle count are read from sysfs, by the
// battery's own name, when the Battery view opens.
Singleton {
    id: root

    property int lowAt: 15
    property int criticalAt: 5
    // something shows the battery (the Battery view): the cycle count and the limit are read then
    property int watchers: 0
    function watch(on) {
        watchers = Math.max(0, watchers + (on ? 1 : -1))
        if (on) { cycleRead.reload(); limitRead.reload() }
    }

    readonly property var device: UPower.displayDevice
    readonly property bool present: (device?.isLaptopBattery ?? false) && (device?.isPresent ?? true)
    // a laptop battery of its own, for its sysfs name (the display device has none)
    readonly property var cell: Array.from(UPower.devices?.values ?? []).find(d => d.isLaptopBattery && d.nativePath !== "") ?? null
    readonly property string battery: cell ? "/sys/class/power_supply/" + cell.nativePath : ""

    // UPower's percentage, whichever scale it comes on (0..1 or 0..100)
    readonly property int percent: {
        if (!present) return -1
        const p = device?.percentage ?? 0
        return Math.round(p > 1 ? p : p * 100)
    }
    readonly property bool plugged: present && !UPower.onBattery
    readonly property bool charging: device?.state === UPowerDeviceState.Charging || device?.state === UPowerDeviceState.PendingCharge
    readonly property bool full: device?.state === UPowerDeviceState.FullyCharged || (plugged && percent >= 100)
    readonly property bool discharging: present && !plugged
    readonly property real watts: Math.abs(device?.changeRate ?? 0)       // the draw, or the charge rate; 0 = it doesn't say
    readonly property real energyWh: device?.energy ?? 0
    readonly property real fullWh: device?.energyCapacity ?? 0
    readonly property int health: (device?.healthSupported ?? false) ? Math.round(device.healthPercentage) : -1
    // UPower's own estimate (seconds), averaged over its readings
    readonly property int minutesLeft: {
        const s = charging ? (device?.timeToFull ?? 0) : discharging ? (device?.timeToEmpty ?? 0) : 0
        return s > 0 ? Math.round(s / 60) : -1
    }
    property int cycles: -1

    readonly property string level: percent <= criticalAt ? "critical" : percent <= lowAt ? "low" : "ok"
    // a Config role, by name: services stay free of the theme. "" = the viewer's own colour
    readonly property string tone: charging || full ? "good" : level === "critical" ? "bad" : level === "low" ? "warn" : ""

    readonly property string glyph: {
        if (!present) return "power"
        if (charging) return "battery_charging_full"
        if (full || percent >= 95) return "battery_full"
        if (level === "critical") return "battery_alert"
        return "battery_" + Math.max(0, Math.min(6, Math.floor(percent / 15))) + "_bar"
    }

    // The charge limit: where the firmware stops charging, `charge_control_end_threshold` (ThinkPads, ASUS,
    // Frameworks and others have it; no file, no toggle). Only root may write it, so it goes through pkexec
    // as Generations' cleanup does. Many firmwares forget it at a reboot, and the island doesn't set it at start.
    property int limit: 100
    readonly property int limitTo: Config.chargeLimit       // what the toggle sets (Settings, and the Battery view)
    property bool limitAvailable: false
    property bool limitBusy: false
    readonly property bool limited: limitAvailable && limit < 100
    readonly property string limitFile: battery === "" ? "" : battery + "/charge_control_end_threshold"

    function setLimit(percent) {
        if (!limitAvailable || limitBusy) return
        // an absolute sh (pkexec gives the command a bare PATH); the file and the number are arguments of a fixed script, checked first
        const command = Power.limitCommand(limitFile, percent)
        if (!command) return
        limitBusy = true
        limiter.command = command
        limiter.running = true
    }
    function toggleLimit() { setLimit(limited ? 100 : limitTo) }
    Process {
        id: limiter
        onExited: { root.limitBusy = false; limitRead.reload() }
    }
    FileView {
        id: limitRead
        path: root.limitFile
        printErrors: false
        onLoaded: { const n = parseInt(text()); root.limitAvailable = !isNaN(n); if (!isNaN(n)) root.limit = n }
        onLoadFailed: root.limitAvailable = false
    }
    // UPower has no cycle count: the kernel's, where the battery gives one
    FileView {
        id: cycleRead
        path: root.battery === "" ? "" : root.battery + "/cycle_count"
        printErrors: false
        onLoaded: { const n = parseInt(text()); root.cycles = isNaN(n) || n <= 0 ? -1 : n }
        onLoadFailed: root.cycles = -1
    }

    signal warn(bool critical)

    function duration(minutes) { return Power.duration(minutes) }

    // 0 above the warnings, 1 low, 2 critical. Each band warns once per discharge, also when the
    // session starts already in it; charging only takes back the bands it climbs out of, so
    // plugging in for a minute and out again at the same level doesn't warn twice.
    readonly property int band: percent < 0 ? 0 : percent <= criticalAt ? 2 : percent <= lowAt ? 1 : 0
    property int warned: 0
    // UPower's first answers come in any order: until they have, `plugged` may still be false
    property bool settled: false
    Timer { interval: 3000; running: root.present; onTriggered: { root.settled = true; root.check() } }
    onPercentChanged: check()
    onPluggedChanged: check()

    function check() {
        if (!settled) return
        if (!discharging) { warned = Math.min(warned, band); return }
        if (band > warned) { warned = band; warn(band === 2) }
    }
}
