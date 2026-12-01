// Run: node modules/tests/themedraft.test.js
const assert = require("assert")
const { load, test } = require("./harness")
const D = load("services/ThemeDraft.js")

const live = { source: "accent", name: "teal", accent: { r: 1, g: 0, b: 0, a: 1 }, wallpaperSaturation: 0.8, wallpaperTone: 0.72,
               surfaceHue: 0.1, tint: 0, surfaceFollows: false, perMode: false, accentLight: { r: 1, g: 0, b: 0, a: 1 },
               accentDark: { r: 1, g: 0, b: 0, a: 1 }, surfaceHueLight: 0.1, surfaceHueDark: 0.1, tintLight: 0, tintDark: 0 }
const text = c => "#" + [c.a, c.r, c.g, c.b].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("")
const take = state => D.take(f => state[f], text)

test("a snapshot holds colours as text", () => assert.strictEqual(take(live).accent, "#ffff0000"))
test("the same state has no changes", () => assert.deepStrictEqual(D.changed(take(live), take(live)), []))
test("a different source and colour are named", () => {
    const b = take(Object.assign({}, live, { source: "preset", accent: { r: 0, g: 1, b: 0, a: 1 } }))
    assert.deepStrictEqual(D.changed(take(live), b), ["source", "accent"])
})
test("a number that only rounds differently is not a change", () => {
    assert.deepStrictEqual(D.changed(take(live), take(Object.assign({}, live, { tint: 0.0002 }))), [])
    assert.deepStrictEqual(D.changed(take(live), take(Object.assign({}, live, { tint: 0.01 }))), ["tint"])
})
test("the per-mode values are part of it", () => {
    const b = take(Object.assign({}, live, { perMode: true, tintDark: 0.4 }))
    assert.deepStrictEqual(D.changed(take(live), b), ["perMode", "tintDark"])
})
