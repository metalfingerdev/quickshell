.pragma library

// Where a click goes when there is no window to raise: the island's own notifications, and those of the system
// services it has a view for (Blueman, NetworkManager), open that view (Registry names). Pure, so node tests it.
var apps = {
    "power": "power",
    "screen recorder": "record",
    "voice memo": "record",
    "colour picker": "colours",
    "blueman": "bluetooth",
    "blueman-applet": "bluetooth",
    "blueman-manager": "bluetooth",
    "bluetooth": "bluetooth",
    "networkmanager": "network",
    "nm-applet": "network",
    "network": "network"
}
var jobs = { "cleanup": "generations", "agent": "agent" }

// names: every name the notification goes by (NotifyMatch.names: desktop entry, app name, forgiving forms)
function viewFor(names) {
    for (const n of names ?? []) {
        const v = apps[String(n ?? "").toLowerCase().trim()]
        if (v) return v
    }
    return ""
}
function viewForApp(appName) { return viewFor([appName]) }
function viewForJob(id) { return jobs[String(id ?? "")] ?? "" }
