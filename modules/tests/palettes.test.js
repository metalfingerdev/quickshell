// Run: node modules/tests/palettes.test.js
// The built-in palette (Config.qml, the island's own without the theme engine) has every role. The themes'
// palettes, and the contrast they promise, are checked in nixos-dotfiles' themes repo (tests/contrast.js).
const fs = require("fs"), path = require("path"), assert = require("assert")
const { test } = require("./harness")
const read = f => fs.readFileSync(path.join(__dirname, "..", f), "utf8")
const presets = { teal: JSON.parse(read("components/Config.qml").match(/property var palettes: \(\{ teal: (\{.*?\}) \}\)/)[1]) }

test("the built-in palette has every role", () => {
    const roles = ["dark", "surface", "container", "high", "highest", "primary", "onPrimary", "secondary", "onSecondary",
                   "text", "dim", "outline", "good", "warn", "bad"]
    assert.deepStrictEqual(roles.filter(r => !(r in presets.teal)), [])
})
