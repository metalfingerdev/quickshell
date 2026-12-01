// Run: node modules/tests/all.js
// Every check that needs only node: each *.test.js, and the view lint. (tst_keyboard.qml needs Qt: qmltestrunner.)
const fs = require("fs"), path = require("path"), { spawnSync } = require("child_process")
const files = fs.readdirSync(__dirname).filter(f => f.endsWith(".test.js") || f === "lint-views.js").sort()
let failed = 0
for (const f of files) {
    const r = spawnSync(process.execPath, [path.join(__dirname, f)], { encoding: "utf8" })
    const last = (r.stdout.trim().split("\n").pop() || "").trim()
    console.log((r.status === 0 ? "  ok   " : "  FAIL ") + f.padEnd(26) + last)
    if (r.status !== 0) { failed++; console.log(r.stdout.split("\n").filter(l => /FAIL/.test(l)).join("\n"), r.stderr.split("\n").slice(0, 3).join("\n")) }
}
console.log(`\n${files.length - failed} of ${files.length} pass`)
process.exit(failed ? 1 : 0)
