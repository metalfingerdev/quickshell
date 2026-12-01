// Run: node modules/tests/dates.test.js
const assert = require("assert")
const { load, test } = require("./harness")
const D = load("services/Dates.js")
const d = (y, m, day) => new Date(y, m - 1, day)
const iso = date => date.getFullYear() + "-" + String(date.getMonth() + 1).padStart(2, "0") + "-" + String(date.getDate()).padStart(2, "0")

test("ISO weeks, at the edges of the year", () => {
    assert.strictEqual(D.isoWeek(d(2021, 1, 1)), 53)        // still 2020's
    assert.strictEqual(D.isoWeek(d(2025, 12, 29)), 1)       // already 2026's
    assert.strictEqual(D.isoWeek(d(2026, 1, 1)), 1)
    assert.strictEqual(D.isoWeek(d(2024, 12, 30)), 1)
    assert.strictEqual(D.isoWeek(d(2026, 6, 15)), 25)
    assert.strictEqual(D.isoWeek(d(2026, 12, 31)), 53)
})
test("a day on, over a month's end", () => assert.strictEqual(iso(D.addDays(d(2026, 1, 31), 1)), "2026-02-01"))
test("a month on keeps the day, or the last of a shorter one", () => {
    assert.strictEqual(iso(D.addMonths(d(2026, 1, 31), 1)), "2026-02-28")
    assert.strictEqual(iso(D.addMonths(d(2028, 1, 31), 1)), "2028-02-29")
    assert.strictEqual(iso(D.addMonths(d(2026, 3, 15), -3)), "2025-12-15")
})
test("keys move the day", () => {
    const x = d(2026, 5, 10)
    assert.strictEqual(iso(D.move(x, "left")), "2026-05-09"); assert.strictEqual(iso(D.move(x, "down")), "2026-05-17")
    assert.strictEqual(iso(D.move(x, "home")), "2026-05-01"); assert.strictEqual(iso(D.move(x, "end")), "2026-05-31")
    assert.strictEqual(D.move(x, "enter"), null)
})
test("how far a day is from the month shown", () => {
    assert.strictEqual(D.monthsFrom(d(2026, 6, 1), 2026, 4), 1)        // month is 0-based: May shown, June day
    assert.strictEqual(D.monthsFrom(d(2025, 12, 31), 2026, 0), -1)
    assert.strictEqual(D.monthsFrom(d(2026, 5, 20), 2026, 4), 0)
})
