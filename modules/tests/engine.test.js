// Run: node modules/tests/engine.test.js
// The shell's JavaScript runs in Qt's engine, which has ECMAScript up to about 2017: what node runs in the other tests may
// still be a TypeError or a SyntaxError in the shell (Lyrics.js used String.matchAll, so synced lyrics never parsed there).
// After Nihil-Shell's engine.test.js (MIT: nixos-dotfiles, modules/features/nilo-agent/LICENSE).
const fs = require("fs"), path = require("path"), assert = require("assert")
const { test } = require("./harness")
const repo = path.join(__dirname, "..", "..")
const roots = ["modules", "greeter"]

const missing = [
    [/\.flatMap\(/, "Array.prototype.flatMap"],
    [/\.flat\(/, "Array.prototype.flat"],
    [/Object\.fromEntries\b/, "Object.fromEntries"],
    [/Object\.hasOwn\b/, "Object.hasOwn"],
    [/\.trim(Start|End)\(/, "String.prototype.trimStart/trimEnd"],
    [/\.replaceAll\(/, "String.prototype.replaceAll"],
    [/\.matchAll\(/, "String.prototype.matchAll"],
    [/[\w\])]\.at\(/, "Array.prototype.at"],
    [/\.findLast(Index)?\(/, "Array.prototype.findLast"],
    [/(\?\?|\|\||&&)=/, "logical assignment"],
    [/catch\s*\{/, "catch without a binding"],
    [/\(\?<[=!A-Za-z]/, "lookbehind or a named group in a regular expression"]
]
// `{ ...b }`: spread in an object literal (spread in an array or a call is fine)
const objectSpread = line => {
    for (let i = line.indexOf("..."); i >= 0; i = line.indexOf("...", i + 3)) {
        let j = i - 1
        while (j >= 0 && /\s/.test(line[j])) j--
        if (line[j] === "{" || (line[j] === "," && /\{[^[\]]*$/.test(line.slice(0, j)))) return true
    }
    return false
}
const files = dir => fs.readdirSync(dir, { withFileTypes: true }).flatMap(e => {
    const p = path.join(dir, e.name)
    if (e.isDirectory()) return e.name === "tests" ? [] : files(p)
    return /\.(qml|js)$/.test(e.name) ? [p] : []
})

test("nothing Qt's engine can't run", () => {
    const found = []
    for (const root of roots) {
        for (const file of files(path.join(repo, root))) {
            fs.readFileSync(file, "utf8").split("\n").forEach((line, i) => {
                const code = line.replace(/(^|[^:"'])\/\/.*$/, "$1")
                for (const [pattern, what] of missing) if (pattern.test(code)) found.push(`${path.relative(repo, file)}:${i + 1}: ${what}`)
                if (objectSpread(code)) found.push(`${path.relative(repo, file)}:${i + 1}: spread in an object`)
            })
        }
    }
    assert.deepStrictEqual(found, [])
})

test("and the scan sees them", () => {
    for (const [line, what] of [["xs.flatMap(x => x)", true], ["const a = { ...b };", true], ["f({ a: 1, ...b })", true],
                                ["[...a, ...b]", false], ["f(...args)", false], ["a ??= 1", true], ["/(?<=a)b/", true]]) {
        assert.strictEqual(missing.some(([pattern]) => pattern.test(line)) || objectSpread(line), what, line)
    }
})
