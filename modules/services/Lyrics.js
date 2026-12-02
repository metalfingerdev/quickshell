.pragma library

// Lyrics from lrclib.net, as the media view shows them: synced ones ([mm:ss.xx] lines) follow the song, plain ones just scroll.
// Pure: the fetching is services/Lyrics.qml.

// "[01:02.50] words" -> [{ t: 62.5, text: "words" }]; a line may carry several times; the empty ones are pauses and stay
function parse(lrc) {
    const out = []
    for (const raw of String(lrc ?? "").split("\n")) {
        // an exec loop, not matchAll: Qt's engine has no matchAll (engine.test.js), and synced lyrics never parsed there
        const stamps = [], stamp = /\[(\d+):(\d{1,2})(?:[.:](\d{1,3}))?\]/g
        for (let m = stamp.exec(raw); m !== null; m = stamp.exec(raw)) stamps.push(m)
        if (stamps.length === 0) continue
        const text = raw.replace(/\[[^\]]*\]/g, "").trim()
        for (const m of stamps) {
            const frac = m[3] ? parseInt(m[3]) / Math.pow(10, m[3].length) : 0
            out.push({ t: parseInt(m[1]) * 60 + parseInt(m[2]) + frac, text: text })
        }
    }
    return out.sort((a, b) => a.t - b.t)
}
function plain(text) {
    return String(text ?? "").split("\n").map(l => ({ t: -1, text: l.trim() })).filter((l, i, all) => l.text !== "" || (i > 0 && all[i - 1].text !== ""))
}
// the line being sung at `position` seconds: the last one that has started, -1 before the first
function indexAt(lines, position) {
    let lo = 0, hi = lines.length - 1, at = -1
    while (lo <= hi) {
        const mid = (lo + hi) >> 1
        if (lines[mid].t <= position) { at = mid; lo = mid + 1 } else hi = mid - 1
    }
    return at
}
// lrclib's search answers a list: the best is the one whose length is nearest (when it is known), and one with synced words
function pick(json, length) {
    let list
    try { list = JSON.parse(json) } catch (e) { return null }
    if (!Array.isArray(list)) list = list && typeof list === "object" ? [list] : []
    list = list.filter(x => x && !x.instrumental && (x.syncedLyrics || x.plainLyrics))
    if (list.length === 0) return null
    const gap = x => length > 0 && x.duration ? Math.abs(x.duration - length) : 0
    list.sort((a, b) => (gap(a) - gap(b)) || (!!b.syncedLyrics - !!a.syncedLyrics))
    const best = list[0]
    if (length > 0 && best.duration && Math.abs(best.duration - length) > 5) return null     // another recording
    return best.syncedLyrics ? { synced: true, lines: parse(best.syncedLyrics) } : { synced: false, lines: plain(best.plainLyrics) }
}
function searchUrl(artist, title) {
    return "https://lrclib.net/api/search?track_name=" + encodeURIComponent(title) + (artist ? "&artist_name=" + encodeURIComponent(artist) : "")
}
