// Run: node modules/tests/notifyroute.test.js
const assert = require("assert")
const { load, test } = require("./harness")
const R = load("services/NotifyRoute.js")

test("the island's own notifications have a view", () => {
    assert.strictEqual(R.viewForApp("Screen recorder"), "record")
    assert.strictEqual(R.viewForApp("Power"), "power")
})
test("another app has none", () => assert.strictEqual(R.viewForApp("Firefox"), ""))
test("system services with a view: any of the names", () => {
    assert.strictEqual(R.viewFor(["blueman"]), "bluetooth")
    assert.strictEqual(R.viewFor(["org.blueman.applet", "applet", "blueman-applet"]), "bluetooth")
    assert.strictEqual(R.viewFor(["networkmanager"]), "network")
    assert.strictEqual(R.viewFor(["firefox", "org.mozilla.firefox"]), "")
    assert.strictEqual(R.viewFor(undefined), "")
})
test("jobs: known and unknown", () => {
    assert.strictEqual(R.viewForJob("cleanup"), "generations")
    assert.strictEqual(R.viewForJob("rebuild"), "")
})
