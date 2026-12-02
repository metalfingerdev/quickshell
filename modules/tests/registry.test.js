// Run: node modules/tests/registry.test.js
// The Registry against the Engine's enum and the files: a name or alias that two views share opens whichever comes
// first (the Dock's "apps" alias went dead when Settings > Apps took the name), and a view with no entry or no file
// can be asked for but never shown.
const fs = require("fs"), path = require("path"), assert = require("assert")
const { test } = require("./harness")
const island = path.join(__dirname, "..", "island")
const registry = fs.readFileSync(path.join(island, "Registry.qml"), "utf8")
const engine = fs.readFileSync(path.join(island, "Engine.qml"), "utf8")

const entries = [...registry.matchAll(/\{\s*name:\s*"([\w-]+)"(?:,\s*aliases:\s*\[([^\]]*)\])?[^}]*?view:\s*Engine\.View\.(\w+),\s*url:\s*Qt\.resolvedUrl\("([^"]+)"\)/g)]
    .map(m => ({ name: m[1], aliases: [...(m[2] ?? "").matchAll(/"([\w-]+)"/g)].map(a => a[1]), view: m[3], url: m[4] }))
const views = engine.match(/enum View \{([\s\S]*?)\}/)[1].split("\n").map(l => l.replace(/\/\/.*/, "").replace(/,/g, "").trim()).filter(Boolean)

test("the entries are read", () => assert.ok(entries.length > 40))
test("every name and alias belongs to one view", () => {
    const seen = {}, clash = []
    for (const e of entries) for (const n of [e.name, ...e.aliases]) { if (seen[n]) clash.push(n + ": " + seen[n] + " and " + e.view); seen[n] = e.view }
    assert.deepStrictEqual(clash, [])
})
test("every view in the enum has one entry", () => {
    assert.deepStrictEqual(views.filter(v => entries.filter(e => e.view === v).length !== 1), [])
})
test("every entry's file exists", () => {
    assert.deepStrictEqual(entries.filter(e => !fs.existsSync(path.join(island, e.url))).map(e => e.url), [])
})
