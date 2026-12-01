.pragma library

// The launcher's file search, apart from the process that finds them: `find -printf` lines in, ranked rows out. Pure, so
// node tests it. A line is "mtime<TAB>size<TAB>type<TAB>path" (type f, d, l).

function parse(text, home) {
    const out = []
    for (const line of String(text).split("\n")) {
        const i1 = line.indexOf("\t"), i2 = line.indexOf("\t", i1 + 1), i3 = line.indexOf("\t", i2 + 1)
        if (i3 < 0) continue
        const path = line.slice(i3 + 1)
        if (path === "") continue
        out.push({ path: path, base: path.split("/").pop(), mtime: parseFloat(line.slice(0, i1)) || 0,
                   size: parseInt(line.slice(i1 + 1, i2)) || 0, dir: line.slice(i2 + 1, i3) === "d",
                   under: path.startsWith(home + "/") ? path.slice(home.length + 1) : path })
    }
    return out
}

var common = ["Documents", "Downloads", "Desktop", "Pictures", "Videos", "Music", "Projects"]

// every word has to be somewhere in the path; the better the name matches, the higher, and the nearer to home, the newer and the
// more often opened, the higher still. `uses` is { path: times opened }.
function score(f, terms, now, uses) {
    const name = f.base.toLowerCase(), path = f.under.toLowerCase()
    let s = 0
    for (const t of terms) {
        if (!path.includes(t)) return 0
        if (name === t) s += 1000
        else if (name.startsWith(t)) s += 600
        else if (name.split(/[\s\-_.]+/).some(w => w.startsWith(t))) s += 450
        else if (name.includes(t)) s += 300
        else s += 100                                           // only a folder above it matches
    }
    const depth = f.under.split("/").length - 1
    s -= 25 * depth
    const days = Math.max(0, (now - f.mtime) / 86400)
    s += Math.max(0, 200 - days * 10)
    s += 80 * Math.min(uses[f.path] ?? 0, 5)
    if (common.includes(f.under.split("/")[0])) s += 40
    return Math.max(1, s)
}

function rank(files, query, now, uses, limit) {
    const terms = String(query).toLowerCase().split(/\s+/).filter(t => t !== "")
    if (terms.length === 0) return []
    return files.map(f => ({ f: f, s: score(f, terms, now, uses ?? {}) })).filter(x => x.s > 0)
        .sort((a, b) => (b.s - a.s) || a.f.base.localeCompare(b.f.base))
        .slice(0, limit).map(x => x.f)
}

function ago(mtime, now) {
    const s = Math.max(0, now - mtime)
    if (s < 3600) return "just now"
    if (s < 86400) return Math.floor(s / 3600) + " h ago"
    const d = Math.floor(s / 86400)
    if (d < 14) return d === 1 ? "yesterday" : d + " days ago"
    if (d < 60) return Math.floor(d / 7) + " weeks ago"
    if (d < 700) return Math.floor(d / 30) + " months ago"
    return Math.floor(d / 365) + " years ago"
}
function sizeText(bytes) {
    if (bytes < 1024) return bytes + " B"
    const u = ["KB", "MB", "GB", "TB"]
    let v = bytes / 1024, i = 0
    while (v >= 1024 && i < u.length - 1) { v /= 1024; i++ }
    return (v >= 10 ? Math.round(v) : Math.round(v * 10) / 10) + " " + u[i]
}
// "~/Documents · 2 days ago · 1.2 MB"
function describe(f, now) {
    const where = "~/" + f.under.slice(0, Math.max(0, f.under.length - f.base.length - 1))
    return where.replace(/\/$/, "") + "  ·  " + ago(f.mtime, now) + (f.dir ? "" : "  ·  " + sizeText(f.size))
}
function glyph(f) {
    if (f.dir) return "folder"
    const name = f.base, ext = name.includes(".") ? name.split(".").pop().toLowerCase() : ""
    if (["png", "jpg", "jpeg", "webp", "gif", "svg", "bmp", "avif"].includes(ext)) return "image"
    if (["mp4", "mkv", "webm", "mov", "avi"].includes(ext)) return "movie"
    if (["mp3", "flac", "ogg", "wav", "m4a", "opus"].includes(ext)) return "music_note"
    if (ext === "pdf") return "picture_as_pdf"
    if (["zip", "tar", "gz", "xz", "7z", "zst", "rar"].includes(ext)) return "folder_zip"
    if (["nix", "qml", "js", "ts", "py", "rs", "go", "c", "h", "lua", "sh", "json", "toml", "md"].includes(ext)) return "code"
    return "description"
}
// the opens kept: the newest 200, as { path: times }
function remember(uses, path) {
    const out = Object.assign({}, uses)
    out[path] = (out[path] ?? 0) + 1
    const keys = Object.keys(out)
    if (keys.length > 200) for (const k of keys.sort((a, b) => out[a] - out[b]).slice(0, keys.length - 200)) delete out[k]
    return out
}
