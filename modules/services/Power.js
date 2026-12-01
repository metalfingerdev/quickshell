.pragma library

// The battery's arithmetic and the one command that runs as root, apart from the files and processes (services/Energy.qml): pure, so node tests it.

// POWER_SUPPLY_NAME=BAT0 ... as an object, without the prefix
function parse(text) {
    const out = {}
    for (const line of String(text).split("\n")) {
        const i = line.indexOf("=")
        if (i > 0) out[line.slice(0, i).replace("POWER_SUPPLY_", "")] = line.slice(i + 1)
    }
    return out
}
// energy in µWh, or charge in µAh (some batteries only report that) times the voltage, in Wh
function wh(u, key) {
    if (u["ENERGY_" + key] !== undefined) return u["ENERGY_" + key] / 1e6
    if (u["CHARGE_" + key] !== undefined && u.VOLTAGE_NOW !== undefined) return u["CHARGE_" + key] / 1e6 * u.VOLTAGE_NOW / 1e6
    return 0
}
function watts(u) {
    if (u.POWER_NOW !== undefined) return Math.abs(u.POWER_NOW) / 1e6
    if (u.CURRENT_NOW !== undefined && u.VOLTAGE_NOW !== undefined) return Math.abs(u.CURRENT_NOW) / 1e6 * u.VOLTAGE_NOW / 1e6
    return 0
}
// The draw jumps with whatever is running, and so did "40 min left": a running average, restarted when it is plugged in or out
function ema(previous, now, alpha) { return previous > 0 && now > 0 ? previous * (1 - alpha) + now * alpha : now }
function minutes(avgWatts, energyWh, fullWh, charging, discharging) {
    if (!(avgWatts > 0)) return -1
    if (charging) return Math.max(0, Math.round((fullWh - energyWh) / avgWatts * 60))
    if (discharging) return Math.round(energyWh / avgWatts * 60)
    return -1
}
function duration(m) {
    if (m < 0) return ""
    const h = Math.floor(m / 60), r = m % 60
    return h > 0 ? h + " h " + String(r).padStart(2, "0") + " min" : r + " min"
}

// The charge limit is written by root (pkexec), so what goes to it is checked here: the file has to be a battery's own
// `charge_control_end_threshold` in /sys/class/power_supply, and the value a whole number 20..100. The file and the value are
// arguments of a fixed script, never part of it, so nothing a device is called can become a command.
function limitCommand(file, percent) {
    if (!/^\/sys\/class\/power_supply\/[A-Za-z0-9_.:-]+\/charge_control_end_threshold$/.test(String(file))) return null
    const n = Math.round(Number(percent))
    if (!isFinite(n)) return null
    return ["pkexec", "/run/current-system/sw/bin/sh", "-c", 'echo "$1" > "$2"', "sh", String(Math.max(20, Math.min(100, n))), file]
}
