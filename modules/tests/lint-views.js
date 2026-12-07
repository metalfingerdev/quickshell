// Run: node modules/tests/lint-views.js [--strict]
// Style lint for views/, parts/ and components/. No dependencies. Prints a count per rule and fails on any violation (FAIL_ON).
// Every violation is a line you can fix, or, for a file that really is different, an ALLOW entry with the reason.
// Limits: it reads margins/padding/spacing and duration written as a plain positive number (a negative one is an
// optical overlap on purpose), not x/y, width expressions or `property int pad`.
const fs = require("fs"), path = require("path")
const root = path.join(__dirname, "..")
// every QML folder: the lock, the overview and the watermark follow the same tokens as the island
const dirs = ["island", "island/views", "parts", "components", "lock", "overview", "activatelinux", "../greeter"]

const SCALE = [0, 2, 4, 8, 12, 16, 24]        // Config.spaceHair..spaceXl (and 0)
const FAIL_ON = new Set(["hex", "duration", "spacing", "easing", "radius", "header", "hints", "empty", "markup", "glass"])                  // rules that fail the run; the rest only warn

// Panels and the files that are on purpose different. Rule names: hex, duration, spacing, easing, radius,
// header, hints, empty, markup, glass.
const ALLOW = {
    "components/Config.qml":      { rules: ["hex", "duration"], reason: "the palettes and the tokens themselves" },
    "components/ColourMap.qml":   { rules: ["hex"], reason: "the picker's own white/black gradients" },
    "components/HueStrip.qml":    { rules: ["hex"], reason: "the hue gradient: the pure colours of the wheel" },

    "parts/ActivityCard.qml":     { rules: ["easing"], reason: "the progress sweep is a loop, not a state change: it keeps its own ease" },
    "components/Knob.qml":        { rules: ["hex"], reason: "a white handle with a black shadow, on any palette" },
    "components/Swatch.qml":      { rules: ["hex"], reason: "black or white ink picked for contrast on an arbitrary swatch" },
    "island/Debug.qml":           { rules: ["hex", "spacing"], reason: "the debug overlay: off by default, fixed colours that read over anything" },
    "lock/LockSurface.qml":       { rules: ["hex", "duration"], reason: "a black shadow under words on a picture; the wrong-password shake, skipped with Reduce motion" },
    "activatelinux/ActivateLinux.qml": { rules: ["hex"], reason: "the watermark's look: translucent white over anything" },
    "../greeter/shell.qml":       { rules: ["hex", "duration"], reason: "the login screen runs as the greeter user, apart from the island and its Config" },
    "island/views/Compact.qml":   { rules: ["header", "hints", "empty"], reason: "the resting indicator, not a panel" },
    "island/views/Expanded.qml":  { rules: ["header", "hints", "empty"], reason: "the hover peek: pointer only by design" },
    "island/views/Tabs.qml":      { rules: ["header", "hints", "empty"], reason: "the hub that opens the panels" },
    "island/views/Dashboard.qml": { rules: ["header", "empty"], reason: "a hub of tiles, has its own hints" },
    "island/views/Launcher.qml":  { rules: ["header", "hints", "empty", "glass"], reason: "a search field with its own results and keys; the results sit on one card drawn under them as a sibling, so the list scrolls apart from it" },
    "island/views/Volume.qml":     { rules: ["header", "hints", "empty"], reason: "a toast" },
    "island/views/Brightness.qml": { rules: ["header", "hints", "empty"], reason: "a toast" },
    "island/views/Mic.qml":        { rules: ["header", "hints", "empty"], reason: "a toast" },
    "island/views/Switcher.qml":   { rules: ["header", "hints", "empty"], reason: "an overlay switcher with fixed keys" },
}
// Panels that show a list, which can be empty or unavailable
const LISTS = ["Activity", "Battery", "Board", "Clipboard", "Dock", "Forecast", "History", "Schedule", "TrayMenu", "Wallpapers"]
// Every view is a panel (a Header, KeyHints) unless ALLOW says why not: a list kept by hand fell behind as views were added.

// Nothing on the bare glass (docs/design.md): a Label, Text or Icon in a view has a container somewhere above it. The tree is
// read from the indentation. A container is a Rectangle with a colour of its own, an item with such a Rectangle filling it
// (a backing, as Compact has), one of the components that draw their own tile, or any part. An inline component whose root is
// no container is skipped: where it lands depends on where it is used. What it can't see (a colour that is transparent at
// runtime, a visible switch) the debug overlay shows: `qs ipc call island debug true` outlines bare text in red.
const CONTAINERS = new Set(["Card", "Tile", "ListEntry", "ListSection", "Header", "Pill", "SearchBar", "Note", "SectionLabel", "EmptyState",
    "KeyHints", "Segmented", "Chip", "QuickTile", "SettingTile", "Slider", "VolumeSlider", "BrightnessSlider", "Menu", "PaletteDot", "Toggle",
    "Progress", "Sheet", "ColourMap", "ColourBar", "Amount", "BackButton", "CalendarGrid", "Swatch", "EyedropButton", "KeyBadge", "CountBadge"])
const PARTS = new Set(fs.readdirSync(path.join(root, "parts")).filter(n => n.endsWith(".qml")).map(n => n.replace(".qml", "")))
function glass(lines, hit) {
    const open = /^(\s*)(?:component\s+(\w+)\s*:\s*)?(?:[a-z][\w.]*\s*:\s*)?(?:property\s+\w+\s+\w+\s*:\s*)?([A-Z][\w.]*)\s*\{/
    const nodes = []
    lines.forEach((line, i) => {
        const m = line.match(open)
        if (!m) return
        const indent = m[1].length
        let j = i + 1
        if (!/\}\s*$/.test(line)) while (j < lines.length && !(lines[j].trim() !== "" && lines[j].search(/\S/) <= indent && /^\s*\}/.test(lines[j]))) j++
        const block = /\}\s*$/.test(line) ? [line] : lines.slice(i, j + 1)
        const colour = (block.join("\n").match(/\bcolor:\s*([^\n;}]+)/) || [])[1] ?? ""
        const coloured = colour !== "" && !/"transparent"|Qt\.rgba\([^)]*,\s*0\s*\)\s*$/.test(colour.trim())
        nodes.push({ i, indent, end: /\}\s*$/.test(line) ? i : j, type: m[3].split(".").pop(), def: m[2] ?? null, coloured,
                     fills: block.slice(0, 6).some(l => /\bfill:\s*parent\b/.test(l)) })
    })
    const defs = {}
    const parentOf = n => { for (let k = nodes.indexOf(n) - 1; k >= 0; k--) if (nodes[k].i < n.i && nodes[k].end >= n.end && nodes[k].indent < n.indent) return nodes[k]; return null }
    const container = n => (["Rectangle", "ClippingRectangle"].includes(n.type) && n.coloured) || CONTAINERS.has(n.type) || PARTS.has(n.type) || defs[n.type] === true
    nodes.forEach(n => { if (n.def) defs[n.def] = container(n) })
    const backed = n => nodes.some(c => parentOf(c) === n && ["Rectangle", "ClippingRectangle"].includes(c.type) && c.coloured && c.fills)
    for (const n of nodes) {
        if (!["Label", "Text", "Icon"].includes(n.type)) continue
        let ok = false
        for (let p = parentOf(n); p; p = parentOf(p)) {
            if (container(p) || backed(p)) { ok = true; break }
            if (p.def) { ok = true; break }                 // an inline component's own root: judged where it is used
        }
        if (!ok) hit("glass", n.i, n.type + " on the bare glass")
    }
}

const strip = src => src.replace(/\/\*[\s\S]*?\*\//g, m => m.replace(/[^\n]/g, " "))
                        .replace(/(^|[^:"'])\/\/.*$/gm, "$1")
const rules = { hex: [], duration: [], spacing: [], easing: [], radius: [], header: [], hints: [], empty: [], markup: [], glass: [] }

for (const dir of dirs) {
    for (const f of fs.readdirSync(path.join(root, dir)).filter(n => n.endsWith(".qml")).sort()) {
        const rel = dir + "/" + f, name = f.replace(".qml", "")
        const allowed = (ALLOW[rel] || {}).rules || []
        const lines = strip(fs.readFileSync(path.join(root, rel), "utf8")).split("\n")
        const hit = (rule, i, what) => { if (!allowed.includes(rule)) rules[rule].push(`${rel}:${i + 1}  ${what}`) }
        lines.forEach((line, i) => {
            for (const m of line.matchAll(/#[0-9a-fA-F]{6}\b|#[0-9a-fA-F]{8}\b|#[0-9a-fA-F]{3}\b/g)) hit("hex", i, m[0])
            // a colour by its name is as hard-coded as one by its hex ("transparent" is no colour)
            for (const m of line.matchAll(/"(white|black|red|green|blue|gr[ae]y|yellow|orange|purple|pink)"/g)) hit("hex", i, m[0])
            for (const m of line.matchAll(/\bduration:\s*(\d+(?:\.\d+)?)\s*(?:[;}\n]|$)/g)) hit("duration", i, "duration: " + m[1])
            for (const m of line.matchAll(/\b\w*(?:[mM]argin\w*|[sS]pacing|[pP]adding\w*):\s*(\d+(?:\.\d+)?)\s*(?:[;}\n]|$)/g))
                if (!SCALE.includes(Number(m[1]))) hit("spacing", i, m[0].trim())
            for (const m of line.matchAll(/Easing\.(OutBack|InBack|InOutBack|OutElastic|InElastic|InOutElastic|OutBounce)/g)) hit("easing", i, m[0])
            // a state change moves on the theme's curve (Config.curve); a loop (a pulse, a sweep) keeps its own shape
            for (const m of line.matchAll(/Easing\.(OutCubic|InCubic|InOutCubic|OutQuad|InQuad|InOutQuad|OutQuart|OutQuint|OutExpo|OutCirc)\b/g)) hit("easing", i, m[0])
            // corners follow the theme's radius (Config.radius..tinyRadius, Config.pill for pills and circles)
            for (const m of line.matchAll(/\bradius:\s*(\d+(?:\.\d+)?)\s*(?:[;}\n]|$)/g)) if (m[1] !== "0") hit("radius", i, "radius: " + m[1])
            // a pill as half its height stays round under a square theme: Config.pill(height) follows it
            for (const m of line.matchAll(/\bradius:\s*\(?[A-Za-z_][\w.]*\)?\s*\/\s*2\b/g)) hit("radius", i, m[0])
        })
        // A plain Text guesses rich text from what it is given, and rich text fetches an <img src=...>: a window title, a
        // workspace name or an app's name is set by a program or a web page. Label is plain text; a raw Text must say so too.
        lines.forEach((line, i) => {
            const m = line.match(/^(\s*)Text\s*\{\s*$/)
            if (!m) return
            let j = i + 1
            while (j < lines.length && !new RegExp("^" + m[1] + "\\}").test(lines[j])) j++
            if (!lines.slice(i, j).some(l => /\btextFormat:/.test(l))) hit("markup", i, "Text without textFormat")
        })
        if (dir === "island/views") glass(lines, hit)
        if (dir === "island/views") {
            const text = lines.join("\n")
            const onPanel = /^Panel\s*\{/m.test(text)   // parts/Panel.qml has the Header and the KeyHints; the view says what they show
            if (!(onPanel ? /^\s*title:/m.test(text) : /\bHeader\s*\{/.test(text))) hit("header", -1, onPanel ? "Panel without a title" : "no Header")
            if (!(onPanel ? /^\s*keys:/m.test(text) : /\bKeyHints\s*\{/.test(text))) hit("hints", -1, onPanel ? "Panel without keys" : "no KeyHints")
            if (LISTS.includes(name) && !/\bEmptyState\s*\{/.test(text)) hit("empty", -1, "no EmptyState")
        }
    }
}

let failed = false
const strict = process.argv.includes("--strict")
for (const [rule, found] of Object.entries(rules)) {
    const fails = found.length && (strict || FAIL_ON.has(rule))
    console.log(`${fails ? "FAIL" : found.length ? "warn" : "ok  "} ${rule.padEnd(9)} ${found.length}`)
    if (process.argv.includes("-v")) found.forEach(l => console.log("       " + l))
    if (fails) failed = true
}
process.exit(failed ? 1 : 0)
