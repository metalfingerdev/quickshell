// Run: node modules/tests/notifyrate.test.js
const assert = require("assert")
const { load, test } = require("./harness")
const R = load("services/NotifyRate.js")
const run = (times, limit = 3, win = 10000) => times.reduce((s, t) => { const r = R.take(s.rates, "app", t, limit, win); return { rates: r.rates, ok: s.ok.concat([r.ok]) } }, { rates: {}, ok: [] }).ok

test("the first few are let through, the rest quiet", () => assert.deepStrictEqual(run([0, 1, 2, 3, 4]), [true, true, true, false, false]))
test("it is quiet while more than the limit came within the window, and every try counts", () => {
    assert.deepStrictEqual(run([0, 1, 2, 3, 9000, 15000]), [true, true, true, false, false, true])   // at 15000 only 9000 is in the last ten seconds
    assert.deepStrictEqual(run([0, 1, 2, 3, 30000]), [true, true, true, false, true])
    assert.deepStrictEqual(run([0, 4000, 8000, 12000, 16000, 20000]), [true, true, true, true, true, true])   // slow enough is never quiet
})
test("apps do not count against each other", () => {
    let s = { rates: {} }
    for (const t of [0, 1, 2]) s = R.take(s.rates, "a", t, 3, 10000)
    assert.strictEqual(R.take(s.rates, "b", 3, 3, 10000).ok, true)
    assert.strictEqual(R.take(s.rates, "a", 3, 3, 10000).ok, false)
})
test("what is old is forgotten, so the table does not grow", () => {
    const s = R.take(R.take({}, "a", 0, 3, 10000).rates, "b", 50000, 3, 10000)
    assert.deepStrictEqual(Object.keys(s.rates), ["b"])
})
