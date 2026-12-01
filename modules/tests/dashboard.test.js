// Run: node modules/tests/dashboard.test.js
// The Control Centre's QML against its data: every module has a drawing and a size, and no two share a key.
const fs = require("fs"), path = require("path"), assert = require("assert")
const { load, test } = require("./harness")
const L = load("services/ControlLayout.js")
const src = fs.readFileSync(path.join(__dirname, "../island/views/Dashboard.qml"), "utf8")

const defsBlock = src.slice(src.indexOf("readonly property var defs: ({"), src.indexOf("\n    })", src.indexOf("readonly property var defs: ({")))
const defIds = [...defsBlock.matchAll(/^        (\w+): \{ kind:/gm)].map(m => m[1])
const sizeIds = [...fs.readFileSync(path.join(__dirname, "../services/ControlLayout.js"), "utf8").match(/const sizes = \{([\s\S]*?)\n\}/)[1].matchAll(/(\w+): \[/g)].map(m => m[1])

test("every module in the layout has a drawing", () => assert.deepStrictEqual(sizeIds.filter(id => !defIds.includes(id)), []))
test("every drawing has a size", () => assert.deepStrictEqual(defIds.filter(id => !sizeIds.includes(id)), []))
test("the default grid only uses known modules", () => {
    const defaults = JSON.parse(fs.readFileSync(path.join(__dirname, "../services/ControlLayout.js"), "utf8").match(/const defaults = (\[[\s\S]*?\])/)[1])
    assert.deepStrictEqual(defaults.filter(id => !defIds.includes(id)), [])
})

// a key is pressed once: two controls with the same one and different jobs make one unreachable
test("no two controls share a key", () => {
    const keys = {}
    for (const m of src.matchAll(/(?:letter|shortcut): "(.)"/g)) keys[m[1]] = (keys[m[1]] ?? 0) + 1
    // "i": the Settings tile and the header's Settings button do the same thing. "r": Record the screen, and Edit's
    // Reset: the tiles are disabled while editing, so never both at once.
    const clash = Object.entries(keys).filter(([k, n]) => n > 1 && k !== "i" && k !== "r").map(([k]) => k)
    assert.deepStrictEqual(clash, [])
})
