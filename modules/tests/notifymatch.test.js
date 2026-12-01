// Run: node modules/tests/notifymatch.test.js
const assert = require("assert")
const { load, test } = require("./harness")
const M = load("services/NotifyMatch.js")

test("the entry comes first, as given", () => assert.strictEqual(M.names("firefox.desktop", "Firefox")[0], "firefox"))
test("a reverse-domain entry also goes by its last part", () => assert.ok(M.names("org.mozilla.firefox", "").includes("firefox")))
test("spaces become dashes, or go", () => {
    const n = M.names("", "Google Chrome")
    assert.ok(n.includes("google-chrome") && n.includes("googlechrome"))
})
test("empty gives nothing, and nothing repeats", () => {
    assert.deepStrictEqual(M.names(undefined, null), [])
    const n = M.names("a", "a"); assert.strictEqual(n.length, new Set(n).size)
})
