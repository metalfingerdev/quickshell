.pragma library

// Theme's preview and Apply: what a pick changes, as plain values, so it can be taken, compared and put back.
// Colours are kept as "#aarrggbb" text, so two of them compare by value.
var fields = ["source", "name", "accent", "wallpaperSaturation", "wallpaperTone", "surfaceHue", "tint", "surfaceFollows",
                "perMode", "accentLight", "accentDark", "surfaceHueLight", "surfaceHueDark", "tintLight", "tintDark"]

// `read(field)` gives the live value of a field; `text(colour)` is Config.argb
function take(read, text) {
    const out = {}
    for (const f of fields) {
        const v = read(f)
        out[f] = v !== null && typeof v === "object" ? text(v) : v
    }
    return out
}
// the fields that differ (numbers within a hair, as sliders and saved values round)
function changed(a, b) {
    if (!a || !b) return []
    return fields.filter(f => typeof a[f] === "number" && typeof b[f] === "number" ? Math.abs(a[f] - b[f]) > 0.0005 : a[f] !== b[f])
}
// the field names, for putting a snapshot back
function names() { return fields.slice() }
