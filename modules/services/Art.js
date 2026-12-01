.pragma library

// A cover is whatever address the player gives, and a web page's player can give any: a request to a host of its choosing.
// Local files and inline images are shown; https only if allowed (web covers), and never http or another scheme.
function safe(url, allowRemote) {
    const u = String(url ?? "")
    if (u === "") return ""
    if (u.startsWith("/")) return "file://" + u
    if (/^file:\/\//i.test(u) || /^data:image\//i.test(u)) return u
    if (/^https:\/\//i.test(u)) return allowRemote ? u : ""
    return ""
}
