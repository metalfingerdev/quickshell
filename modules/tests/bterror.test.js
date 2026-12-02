// Run: node modules/tests/bterror.test.js
// The lines are as dbus-send prints BlueZ's answers ("Error <name>: <words>"); the busy and no-reply ones were seen on omen.
const assert = require("assert")
const { load, test } = require("./harness")
const E = load("services/BtError.js")

test("BlueZ's errors, by kind", () => {
    const cases = [
        ["Error org.bluez.Error.Failed: br-connection-key-missing", "keys"],
        ["Error org.bluez.Error.AuthenticationFailed: Authentication Failed", "keys"],
        ["Error org.bluez.Error.AuthenticationCanceled: Authentication Canceled", "code"],
        ["Error org.bluez.Error.Failed: br-connection-page-timeout", "away"],
        ["Error org.freedesktop.DBus.Error.NoReply: Did not receive a reply.", "away"],
        ["Error org.bluez.Error.Failed: br-connection-refused", "refused"],
        ["Error org.bluez.Error.Failed: br-connection-profile-unavailable", "profile"],
        ["Error org.bluez.Error.NotReady: Resource Not Ready", "off"],
        ["Error org.bluez.Error.InProgress: br-connection-busy", "busy"],
        ["Error org.bluez.Error.InProgress: In Progress", "busy"],
        ["Error org.bluez.Error.AlreadyConnected: Already Connected", "connected"],
        ["Error org.bluez.Error.Failed: something new", "other"],
        ["", "other"]
    ]
    for (const [line, k] of cases) assert.strictEqual(E.kind(line), k, line)
})
test("what BlueZ said, for the rest", () => {
    assert.strictEqual(E.said("Error org.bluez.Error.Failed: something new\n"), "something new")
    assert.strictEqual(E.sentence("other", "Buds", "something new"), "Buds: couldn't connect (something new).")
    assert.ok(E.sentence("keys", "Buds").startsWith("Buds no longer has"))
})
