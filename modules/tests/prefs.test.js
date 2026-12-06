// Run: node modules/tests/prefs.test.js
// The settings schema against the objects it writes to: no setting is saved to a property nothing declares.
const fs = require("fs"), path = require("path"), assert = require("assert")
const { test } = require("./harness")
const read = f => fs.readFileSync(path.join(__dirname, "..", f), "utf8")
const schema = new Function(read("services/PrefsSchema.js").replace(/^\.pragma library.*$/m, "") + "\nreturn entries")()
const files = { Config: "components/Config.qml", Engine: "island/Engine.qml", Glass: "services/Glass.qml", Defaults: "services/Defaults.qml", Notifier: "services/Notifier.qml", Sounds: "services/Sounds.qml", LockConfig: "lock/LockConfig.qml" }

test("every key appears once", () => {
    const seen = new Set(), dup = []
    for (const e of schema) { if (seen.has(e.key)) dup.push(e.key); seen.add(e.key) }
    assert.deepStrictEqual(dup, [])
})
test("every setting's property is declared on its object", () => {
    const missing = []
    for (const e of schema) {
        if (!files[e.t]) { missing.push(e.key + " (no object " + e.t + ")"); continue }
        if (!new RegExp("property\\s+\\w+\\s+" + e.p + "\\b").test(read(files[e.t]))) missing.push(e.key + " -> " + e.t + "." + e.p)
    }
    assert.deepStrictEqual(missing, [])
})
test("a number has bounds, a choice has options", () => {
    const bad = schema.filter(e => (e.kind === "number" && (e.min === undefined || e.max === undefined)) || (e.kind === "choice" && !e.options)).map(e => e.key)
    assert.deepStrictEqual(bad, [])
})

const P = require("./harness").load("services/PrefsSchema.js")
test("a colour value is written as #aarrggbb text, and what is not a colour is not written", () => {
    assert.strictEqual(P.colourText({ r: 0.8666666666666667, g: 0.7294117647058823, b: 0.37254901960784315, a: 1 }), "#ffddba5f")
    assert.strictEqual(P.colourText("#ddba5f"), "#ddba5f")
    assert.strictEqual(P.colourText({ r: NaN, g: 0, b: 0, a: 1 }), undefined)
    assert.strictEqual(P.colourText(undefined), undefined)
})
