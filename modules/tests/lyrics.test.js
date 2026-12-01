// Run: node modules/tests/lyrics.test.js
const assert = require("assert")
const { load, test } = require("./harness")
const L = load("services/Lyrics.js")
const A = load("services/Art.js")

test("synced lines read as seconds, in order", () => {
    const lines = L.parse("[00:12.50] second\n[00:05.00] first\nno stamp\n[01:00.00]")
    assert.deepStrictEqual(lines, [{ t: 5, text: "first" }, { t: 12.5, text: "second" }, { t: 60, text: "" }])
})
test("a line with two times is two lines", () => assert.deepStrictEqual(L.parse("[00:01.00][00:03.00] again").map(l => l.t), [1, 3]))
test("the line being sung is the last that has started", () => {
    const lines = L.parse("[00:05.00] a\n[00:10.00] b\n[00:20.00] c")
    assert.strictEqual(L.indexAt(lines, 2), -1); assert.strictEqual(L.indexAt(lines, 5), 0)
    assert.strictEqual(L.indexAt(lines, 19.9), 1); assert.strictEqual(L.indexAt(lines, 999), 2)
})
test("plain lyrics keep their paragraphs", () => assert.deepStrictEqual(L.plain("a\n\n\nb").map(l => l.text), ["a", "", "b"]))
test("the answer nearest in length wins, and one far off is another recording", () => {
    const json = JSON.stringify([{ duration: 300, syncedLyrics: "[00:01.00] x" }, { duration: 201, syncedLyrics: "[00:01.00] y" }])
    assert.strictEqual(L.pick(json, 200).lines[0].text, "y")
    assert.strictEqual(L.pick(json, 100), null)
})
test("instrumentals and nonsense are no lyrics", () => {
    assert.strictEqual(L.pick(JSON.stringify([{ instrumental: true }]), 0), null)
    assert.strictEqual(L.pick("not json", 0), null)
    assert.strictEqual(L.pick("[]", 0), null)
})
test("a search address is escaped", () => assert.strictEqual(L.searchUrl("AC/DC", "Back & Black"), "https://lrclib.net/api/search?track_name=Back%20%26%20Black&artist_name=AC%2FDC"))

test("covers: local and inline are shown, web only if allowed, plain http never", () => {
    assert.strictEqual(A.safe("/tmp/a.png", false), "file:///tmp/a.png")
    assert.strictEqual(A.safe("file:///tmp/a.png", false), "file:///tmp/a.png")
    assert.strictEqual(A.safe("data:image/png;base64,xx", false), "data:image/png;base64,xx")
    assert.strictEqual(A.safe("https://i.example/a.jpg", true), "https://i.example/a.jpg")
    assert.strictEqual(A.safe("https://i.example/a.jpg", false), "")
    assert.strictEqual(A.safe("http://i.example/a.jpg", true), "")
    assert.strictEqual(A.safe("ftp://x/a", true), ""); assert.strictEqual(A.safe(undefined, true), "")
})
