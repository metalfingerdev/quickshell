// Run: node modules/tests/jobs.test.js
const assert = require("assert")
const { load, test } = require("./harness")
const J = load("services/Jobs.js")

test("a job has a label, and how far, or not known", () => {
    const a = J.put({}, "build", "Rebuilding", 0.4, false, 1000)
    assert.deepStrictEqual(a.build, { label: "Rebuilding", fraction: 0.4, own: false, at: 1000 })
    assert.strictEqual(J.put({}, "x", "x", NaN, false, 0).x.fraction, -1)
    assert.strictEqual(J.put({}, "x", "x", 7, false, 0).x.fraction, 1)
    assert.strictEqual(J.put({}, "x", "x", -3, false, 0).x.fraction, -1)
})
test("the label is one short line, or the id", () => {
    assert.strictEqual(J.put({}, "x", "a\n  b\tc", 0, false, 0).x.label, "a b c")
    assert.strictEqual(J.put({}, "x", "z".repeat(500), 0, false, 0).x.label.length, 120)
    assert.strictEqual(J.put({}, "id", "", 0, false, 0).id.label, "id")
})
test("an empty id is no job, and the twenty-first is not taken", () => {
    assert.deepStrictEqual(J.put({}, "", "x", 0, false, 0), {})
    let j = {}
    for (let i = 0; i < 25; i++) j = J.put(j, "j" + i, "x", 0, false, 0)
    assert.strictEqual(Object.keys(j).length, 20)
    assert.strictEqual(J.put(j, "j3", "again", 0.5, false, 5).j3.label, "again")        // one that is there can still change
})
test("progress keeps its own and is a touch", () => {
    const a = J.put({}, "x", "x", -1, true, 0)
    assert.strictEqual(J.put(a, "x", "x", 0.5, true, 9).x.at, 9)
})
test("a job nobody has touched for two hours is stale, a download or the shell's own never", () => {
    const now = 3 * 3600 * 1000
    const jobs = { old: { label: "o", fraction: -1, own: false, at: 0 }, fresh: { label: "f", fraction: -1, own: false, at: now - 1000 },
                   mine: { label: "m", fraction: -1, own: true, at: 0 }, downloads: { label: "d", fraction: -1, own: false, at: 0 } }
    assert.deepStrictEqual(J.stale(jobs, now), ["old"])
})
test("removing one that is not there changes nothing", () => { const j = { a: {} }; assert.strictEqual(J.remove(j, "b"), j); assert.deepStrictEqual(J.remove(j, "a"), {}) })
test("downloads are named by their files", () => {
    assert.strictEqual(J.downloadLabel([]), "Download")
    assert.strictEqual(J.downloadLabel(["report.pdf.part"]), "Download: report.pdf")
    assert.strictEqual(J.downloadLabel(["a.crdownload", "b.part"]), "2 downloads")
})
