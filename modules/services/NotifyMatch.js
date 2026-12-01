.pragma library

// The window class names a notification's app may go by, to find its window: the desktop entry and the app
// name as given, then forgiving forms of them ("Google Chrome" -> google-chrome, org.mozilla.firefox -> firefox).
// Pure, so node tests it.
function names(desktopEntry, appName) {
    const out = []
    const add = s => { s = String(s ?? "").toLowerCase().trim().replace(/\.desktop$/, ""); if (s !== "" && !out.includes(s)) out.push(s) }
    for (const raw of [desktopEntry, appName]) {
        const s = String(raw ?? "").toLowerCase().trim().replace(/\.desktop$/, "")
        add(s)
        add(s.replace(/[\s_]+/g, "-"))
        add(s.replace(/[\s_-]+/g, ""))
        if (s.includes(".")) add(s.split(".").pop())
    }
    return out
}
