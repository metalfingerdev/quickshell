// Run: node modules/tests/power.test.js
const assert = require("assert")
const { load, test } = require("./harness")
const P = load("services/Power.js")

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
