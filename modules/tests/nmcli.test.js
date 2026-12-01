// Run: node modules/tests/nmcli.test.js
const assert = require("assert")
const { load, test } = require("./harness")
const N = load("services/Nmcli.js")

test("fields split on colons", () => assert.deepStrictEqual(N.fields("a:b:c"), ["a", "b", "c"]))
test("an escaped colon stays in the value", () => assert.deepStrictEqual(N.fields("home\\:office:vpn:yes"), ["home:office", "vpn", "yes"]))
test("an escaped backslash is one", () => assert.deepStrictEqual(N.fields("a\\\\b:c"), ["a\\b", "c"]))
test("only VPNs and WireGuards, and whether they are on", () => {
    const text = "iPhone:802-11-wireless:yes\nlo:loopback:yes\nwork vpn:vpn:no\nwg0:wireguard:yes\n"
    assert.deepStrictEqual(N.vpns(text), [{ name: "work vpn", type: "vpn", active: false }, { name: "wg0", type: "wireguard", active: true }])
})
test("nothing is no VPNs", () => assert.deepStrictEqual(N.vpns(""), []))
