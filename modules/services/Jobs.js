.pragma library

// The activities as data (services/Activities.qml), so what an IPC call can do to them is tested. Every change returns a new object.

var maxJobs = 20
var maxLabel = 120
var staleMs = 2 * 60 * 60 * 1000          // a job nobody has touched for two hours is one whose program is gone

function clean(label, id) { return String(label || id).replace(/\s+/g, " ").trim().slice(0, maxLabel) || String(id).slice(0, maxLabel) }

// fraction below 0 or not a number: unknown. `at` is when it was last touched.
function put(jobs, id, label, fraction, own, now) {
    const key = String(id).slice(0, 64)
    if (key === "") return jobs
    if (!(key in jobs) && Object.keys(jobs).length >= maxJobs) return jobs
    const next = Object.assign({}, jobs)
    next[key] = { label: clean(label, key), fraction: isFinite(fraction) && fraction >= 0 ? Math.min(1, fraction) : -1, own: !!own, at: now }
    return next
}
function remove(jobs, id) {
    if (!(id in jobs)) return jobs
    const next = Object.assign({}, jobs)
    delete next[id]
    return next
}
// the ones not heard of for `staleMs`, other than a download (which the folder knows about) or one the shell itself owns
function stale(jobs, now) {
    return Object.keys(jobs).filter(id => id !== "downloads" && !jobs[id].own && now - (jobs[id].at ?? now) > staleMs)
}
// "Download: report.pdf", "3 downloads": the names of the partial files, without what the browser adds
function downloadLabel(names) {
    const clean = names.map(n => String(n).replace(/\.(part|crdownload)$/i, ""))
    if (clean.length === 0) return "Download"
    return clean.length === 1 ? "Download: " + clean[0] : clean.length + " downloads"
}
