// Run: node modules/tests/palettes.test.js
// The preset palettes (hex, in Config.qml) against the contrast they promise, and the colour roles against the schema.
const fs = require("fs"), path = require("path"), assert = require("assert")
const { test } = require("./harness")
const read = f => fs.readFileSync(path.join(__dirname, "..", f), "utf8")
const config = read("components/Config.qml")
const block = config.slice(config.indexOf("readonly property var palettes"), config.indexOf("readonly property var names"))
const presets = {}
for (const m of block.matchAll(/^\s+(\w+):\s+\{ label: "([^"]*)"([\s\S]*?)\},?\n/gm))
    presets[m[1]] = Object.fromEntries([...m[3].matchAll(/(\w+): "(#[0-9a-f]{6})"/g)].map(x => [x[1], x[2]]))

const lin = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
const lum = h => { const n = parseInt(h.slice(1), 16); return 0.2126 * lin((n >> 16 & 255) / 255) + 0.7152 * lin((n >> 8 & 255) / 255) + 0.0722 * lin((n & 255) / 255) }
const contrast = (a, b) => { const x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05) }

// [role, on, least ratio]
const pairs = [["text", "surface", 7], ["dim", "surface", 4.5], ["primary", "surface", 4.5], ["onPrimary", "primary", 4.5],
               ["onSecondary", "secondary", 4.5], ["text", "highest", 4.5], ["good", "surface", 3], ["warn", "surface", 3],
               ["bad", "surface", 3], ["outline", "surface", 3]]
// known misses, written down: a new one fails, and a fix is noticed. Paper's accent and outline are a hair under.
const known = { "paper primary on surface": 4.28, "paper outline on surface": 2.96 }

test("every preset reads on its surfaces", () => {
    const fails = []
    for (const [name, p] of Object.entries(presets))
        for (const [a, b, least] of pairs) {
            const c = contrast(p[a], p[b]), key = name + " " + a + " on " + b
            if (c < least && !(key in known)) fails.push(key + " " + c.toFixed(2) + " < " + least)
        }
    assert.deepStrictEqual(fails, [])
})
test("the known misses are still the ones they were", () => {
    for (const [key, ratio] of Object.entries(known)) {
        const [name, a, , b] = key.split(" ")
        assert.ok(Math.abs(contrast(presets[name][a], presets[name][b]) - ratio) < 0.02, key + " changed: update `known` or celebrate")
    }
})
test("there are presets", () => assert.ok(Object.keys(presets).length >= 8))

test("every role Colours lists is in the presets and the schema", () => {
    const colours = read("island/views/Colours.qml")
    const names = [...colours.match(/readonly property var names: \[([\s\S]*?)\]\]/)[1].matchAll(/\["(\w+)"/g)].map(m => m[1]).filter(r => r !== "accent")
    const key = r => r === "primaryInk" ? "onPrimary" : r === "secondaryInk" ? "onSecondary" : r
    const schema = read("services/PrefsSchema.js")
    const missing = []
    for (const r of names) {
        if (!(key(r) in presets.teal)) missing.push(r + " not in the presets")
        if (!schema.includes('"colours.rolesDark.' + key(r) + '"')) missing.push(r + " not in the schema")
    }
    assert.deepStrictEqual(missing, [])
})
