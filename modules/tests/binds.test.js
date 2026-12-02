// Run: node modules/tests/binds.test.js
// The island's keybinds (hypr's binds.lua, a sibling folder of this one in the dotfiles) against what the island answers to: every
// `quickshell ipc call` names a target, a function and a view that exist, and each is in the shortcuts list (views/Shortcuts.qml),
// which is written by hand. Skipped where hypr's config is not next to this one.
const fs = require("fs"), path = require("path"), assert = require("assert")
const { test } = require("./harness")
const root = path.join(__dirname, "..")
const binds = path.join(root, "..", "..", "hypr", "modules", "binds.lua")
if (!fs.existsSync(binds)) { console.log("  skip  no hypr/modules/binds.lua beside this folder"); process.exit(0) }

const walk = (d, out = []) => { for (const f of fs.readdirSync(d)) { const p = path.join(d, f); if (fs.statSync(p).isDirectory()) { if (f !== "tests") walk(p, out) } else if (f.endsWith(".qml")) out.push(p) } return out }
const sources = walk(root).map(p => fs.readFileSync(p, "utf8"))

// IpcHandler targets and their functions
const handlers = {}
for (const src of sources) {
    for (const m of src.matchAll(/IpcHandler\s*\{\s*target:\s*"(\w+)"([\s\S]*?)\n\s*\}\s*(?:\n\}|$)/g)) {
        handlers[m[1]] = (handlers[m[1]] ?? new Set())
        for (const f of m[2].matchAll(/function\s+(\w+)\(/g)) handlers[m[1]].add(f[1])
    }
}
// Ipc.qml's handler is the island's; its nested braces defeat the lazy match above, so read its functions on their own
const ipc = fs.readFileSync(path.join(root, "island", "Ipc.qml"), "utf8")
handlers.island = new Set([...ipc.matchAll(/^\s*function\s+(\w+)\(/gm)].map(m => m[1]))

// view names and aliases from the Registry
const registry = fs.readFileSync(path.join(root, "island", "Registry.qml"), "utf8")
const views = new Set()
for (const m of registry.matchAll(/\{\s*name:\s*"([\w-]+)"(?:,\s*aliases:\s*\[([^\]]*)\])?/g)) {
    views.add(m[1]); for (const a of (m[2] ?? "").matchAll(/"([\w-]+)"/g)) views.add(a[1])
}
const launchFilters = ["all", "apps", "files", "actions", "clipboard", "emoji"]

const lua = fs.readFileSync(binds, "utf8")
const calls = [...lua.matchAll(/(?:"|&& )(?:quickshell|qs) ipc call (\w+) (\w+)([^"]*)"/g)].map(m => ({ target: m[1], fn: m[2], args: m[3].trim().split(/\s+/).filter(Boolean) }))
const vars = [...lua.matchAll(/local (\w+)\s*=\s*"(?:quickshell|qs) ipc call (\w+) (\w+)([^"]*)"/g)].map(m => ({ target: m[2], fn: m[3], args: m[4].trim().split(/\s+/).filter(Boolean) }))

test("there are binds to check", () => assert.ok(calls.length + vars.length > 20))
test("every ipc bind names a target and a function that exist", () => {
    const bad = [...calls, ...vars].filter(c => !handlers[c.target]?.has(c.fn)).map(c => c.target + " " + c.fn)
    assert.deepStrictEqual(bad, [])
})
test("every opened, cycled or alerted view exists", () => {
    const bad = [...calls, ...vars].filter(c => c.target === "island" && ["open", "cycle", "alert"].includes(c.fn) && !views.has(c.args[0])).map(c => c.fn + " " + c.args[0])
    assert.deepStrictEqual(bad, [])
})
test("every launch filter exists", () => {
    const bad = [...calls].filter(c => c.target === "island" && c.fn === "launch" && !launchFilters.includes(c.args[0])).map(c => c.args[0])
    assert.deepStrictEqual(bad, [])
})

// "mainMod + SHIFT + slash" -> "super shift /"
const names = { slash: "/", period: ".", tab: "tab", escape: "esc", return: "return", space: "space", comma: "," }
const combo = s => s.split("+").map(x => x.trim()).map(x => x === "mainMod" ? "super" : (names[x.toLowerCase()] ?? x.toLowerCase())).join(" ")
const shortcuts = fs.readFileSync(path.join(root, "island", "views", "Shortcuts.qml"), "utf8").toLowerCase()
test("each island bind is in the shortcuts list", () => {
    const missing = []
    for (const m of lua.matchAll(/hl\.bind\(([^,]+),\s*hl\.dsp\.exec_cmd\("(?:quickshell|qs) ipc call[^"]*"\)/g)) {
        const c = combo(m[1].replace(/mainMod\s*\.\.\s*"\s*\+?\s*/, "mainMod + ").replace(/"\s*$/, "").replace(/\s*\.\.\s*/g, " + ").replace(/"/g, ""))
        if (!shortcuts.includes('"' + c) && !shortcuts.includes(c + '"') && !shortcuts.includes(c + " /") && !shortcuts.includes("/ " + c)) missing.push(c)
    }
    assert.deepStrictEqual(missing, [])
})
