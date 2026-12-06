// Run: node modules/tests/palettes.test.js
// The colour roles Colours lists against the built-in palette (Config.qml) and the schema. The themes' own
// palettes, and the contrast they promise, are checked in nixos-dotfiles' themes repo (tests/contrast.js).
const fs = require("fs"), path = require("path"), assert = require("assert")
const { test } = require("./harness")
const read = f => fs.readFileSync(path.join(__dirname, "..", f), "utf8")
const presets = { teal: JSON.parse(read("components/Config.qml").match(/property var palettes: \(\{ teal: (\{.*?\}) \}\)/)[1]) }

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
