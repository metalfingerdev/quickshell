// Run: node modules/tests/motion.test.js
// An animation that never ends must be one Reduce motion can stop: with it on, the durations are zero, and a loop of
// zero-length animations is a busy loop. Every `Animation.Infinite` needs `reduceMotion` in the lines just before it.
const fs = require("fs"), path = require("path"), assert = require("assert")
const { test } = require("./harness")
const files = []
const walk = d => { for (const f of fs.readdirSync(d)) { const p = path.join(d, f); if (fs.statSync(p).isDirectory()) { if (f !== "tests") walk(p) } else if (f.endsWith(".qml")) files.push(p) } }
walk(path.join(__dirname, ".."))

test("every endless animation can be stopped by Reduce motion", () => {
    const bad = []
    for (const f of files) {
        const lines = fs.readFileSync(f, "utf8").split("\n")
        lines.forEach((l, i) => {
            if (!l.includes("Animation.Infinite")) return
            if (!lines.slice(Math.max(0, i - 6), i + 1).some(x => x.includes("reduceMotion"))) bad.push(path.relative(path.join(__dirname, ".."), f) + ":" + (i + 1))
        })
    }
    assert.deepStrictEqual(bad, [])
})
