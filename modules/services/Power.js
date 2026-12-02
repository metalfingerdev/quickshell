.pragma library

// What the battery view writes and says, apart from the files and processes (services/Energy.qml, on UPower): pure, so node tests it.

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
