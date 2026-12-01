// Run: node modules/tests/filesearch.test.js
const assert = require("assert")
const { load, test } = require("./harness")
const F = load("services/FileSearch.js")
const now = 1_800_000_000, home = "/home/u"
const line = (days, size, type, path) => [now - days * 86400, size, type, path].join("\t")
const files = F.parse([
    line(1, 2048, "f", home + "/Documents/report.pdf"),
    line(300, 900, "f", home + "/Documents/old/archive/report-2019.pdf"),
    line(2, 100, "f", home + "/Projects/app/node/deep/a/b/report.txt"),
    line(5, 0, "d", home + "/Documents/reports"),
    line(40, 1048576, "f", home + "/Downloads/Report Final.docx"),
    line(3, 10, "f", home + "/Documents/notes.md"),
    ""].join("\n"), home)

test("a line becomes a file", () => {
    assert.strictEqual(files.length, 6)
    assert.deepStrictEqual([files[0].base, files[0].size, files[0].dir, files[0].under], ["report.pdf", 2048, false, "Documents/report.pdf"])
    assert.strictEqual(files[3].dir, true)
})
test("the exact name, near home and recent, comes first", () => assert.strictEqual(F.rank(files, "report", now, {}, 10)[0].base, "report.pdf"))
test("every word has to match", () => {
    const names = F.rank(files, "report final", now, {}, 10).map(f => f.base)
    assert.deepStrictEqual(names, ["Report Final.docx"])
})
test("a word that matches nothing gives nothing", () => assert.deepStrictEqual(F.rank(files, "zzz", now, {}, 10), []))
test("a name beats a folder above it", () => {
    const r = F.rank(files, "documents", now, {}, 10)
    assert.ok(r.length > 0)
    assert.ok(r.every(f => f.under.toLowerCase().includes("documents")))
})
test("what you open often rises", () => {
    const plain = F.rank(files, "report", now, {}, 10).map(f => f.base)
    const boosted = F.rank(files, "report", now, { [home + "/Downloads/Report Final.docx"]: 5 }, 10).map(f => f.base)
    assert.ok(boosted.indexOf("Report Final.docx") < plain.indexOf("Report Final.docx"))
})
test("the limit is kept", () => assert.strictEqual(F.rank(files, "report", now, {}, 2).length, 2))
test("a description says where, when and how big", () => {
    assert.strictEqual(F.describe(files[0], now), "~/Documents  ·  yesterday  ·  2 KB")
    assert.strictEqual(F.describe(files[3], now), "~/Documents  ·  5 days ago")
})
test("sizes and ages read plainly", () => {
    assert.strictEqual(F.sizeText(1048576), "1 MB"); assert.strictEqual(F.sizeText(1536), "1.5 KB"); assert.strictEqual(F.sizeText(12), "12 B")
    assert.strictEqual(F.ago(now - 100, now), "just now"); assert.strictEqual(F.ago(now - 40 * 86400, now), "5 weeks ago")
})
test("a folder has the folder glyph even with a dot in its name, a file without an extension does not", () => {
    assert.strictEqual(F.glyph({ base: "v1.2", dir: true }), "folder")
    assert.strictEqual(F.glyph({ base: "Makefile", dir: false }), "description")
})
test("the opens kept stay at two hundred", () => {
    let u = {}
    for (let i = 0; i < 230; i++) u = F.remember(u, "/p/" + i)
    assert.strictEqual(Object.keys(u).length, 200)
})
