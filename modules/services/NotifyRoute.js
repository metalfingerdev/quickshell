.pragma library

// Where a click goes when there is no window to raise: the island's own notifications and activities open the
// view that belongs to them (Registry names). Pure, so node tests it.
var apps = {
    "power": "power",
    "screen recorder": "record",
    "voice memo": "record",
    "colour picker": "colours"
}
var jobs = { "cleanup": "generations", "agent": "agent" }

function viewForApp(appName) { return apps[String(appName ?? "").toLowerCase().trim()] ?? "" }
function viewForJob(id) { return jobs[String(id ?? "")] ?? "" }
