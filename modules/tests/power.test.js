// Run: node modules/tests/power.test.js
const assert = require("assert")
const { load, test } = require("./harness")
const P = load("services/Power.js")

test("a uevent becomes an object", () => assert.deepStrictEqual(P.parse("POWER_SUPPLY_NAME=BAT0\nPOWER_SUPPLY_CAPACITY=81\njunk\n"), { NAME: "BAT0", CAPACITY: "81" }))
test("energy, or charge times voltage", () => {
    assert.strictEqual(P.wh({ ENERGY_NOW: "40000000" }, "NOW"), 40)
    assert.strictEqual(P.wh({ CHARGE_NOW: "4000000", VOLTAGE_NOW: "11000000" }, "NOW"), 44)
    assert.strictEqual(P.wh({}, "NOW"), 0)
})
test("power, from the draw or from current and voltage", () => {
    assert.strictEqual(P.watts({ POWER_NOW: "12500000" }), 12.5)
    assert.strictEqual(P.watts({ CURRENT_NOW: "-1000000", VOLTAGE_NOW: "12000000" }), 12)
    assert.strictEqual(P.watts({}), 0)
})
test("the average moves slowly and starts from the first reading", () => {
    assert.strictEqual(P.ema(0, 10, 0.1), 10)
    assert.ok(Math.abs(P.ema(10, 20, 0.1) - 11) < 1e-9)
    assert.strictEqual(P.ema(10, 0, 0.1), 0)
})
test("time left, and to full", () => {
    assert.strictEqual(P.minutes(10, 30, 50, false, true), 180)
    assert.strictEqual(P.minutes(10, 30, 50, true, false), 120)
    assert.strictEqual(P.minutes(0, 30, 50, false, true), -1)
    assert.strictEqual(P.minutes(10, 30, 50, false, false), -1)
})
test("durations read plainly", () => { assert.strictEqual(P.duration(65), "1 h 05 min"); assert.strictEqual(P.duration(9), "9 min"); assert.strictEqual(P.duration(-1), "") })
test("the limit command only goes to a battery's own file, with the values as arguments", () => {
    const ok = P.limitCommand("/sys/class/power_supply/BAT0/charge_control_end_threshold", 80)
    assert.deepStrictEqual(ok.slice(-3), ["sh", "80", "/sys/class/power_supply/BAT0/charge_control_end_threshold"])
    assert.ok(!ok[3].includes("BAT0") && !ok[3].includes("80"))                       // the script itself holds neither
    for (const bad of ["/sys/class/power_supply/BAT0; rm -rf /x/charge_control_end_threshold", "/etc/passwd", "/sys/class/power_supply/../../x/charge_control_end_threshold",
                       "/sys/class/power_supply/BAT0/other", ""])
        assert.strictEqual(P.limitCommand(bad, 80), null, bad)
})
test("the percentage is a whole number from 20 to 100", () => {
    const f = "/sys/class/power_supply/BAT0/charge_control_end_threshold"
    assert.strictEqual(P.limitCommand(f, 5)[5], "20"); assert.strictEqual(P.limitCommand(f, 500)[5], "100"); assert.strictEqual(P.limitCommand(f, "x"), null)
})
