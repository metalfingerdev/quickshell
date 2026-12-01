// Run: node modules/tests/markdown.test.js
const assert = require("assert")
const { load, test } = require("./harness")
const M = load("services/Markdown.js")

test("an image becomes its words, with no address left", () => assert.strictEqual(M.safe("see ![the chart](https://evil.example/p.png?q=secret) here"), "see the chart here"))
test("a reference image too", () => assert.strictEqual(M.safe("![logo][1]"), "logo"))
test("raw HTML is shown, not run", () => assert.strictEqual(M.safe('<img src="https://x/y.png">'), '\\<img src="https://x/y.png">'))
test("links, lists and code stay Markdown", () => {
    const t = "- [docs](https://example.org)\n\n```js\nif (a < b) run()\n```"
    assert.strictEqual(M.safe(t).replace("\\<", "<"), t)
})
test("not text at all is still text", () => assert.strictEqual(M.safe(undefined), "undefined"))
