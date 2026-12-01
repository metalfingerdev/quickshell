// Run: node modules/tests/logind.test.js
const assert = require("assert")
const { load, test } = require("./harness")
const L = load("lock/Logind.js")

const run = lines => lines.reduce((r, l) => { const n = L.parse(r.state, l); return { state: n.state, events: r.events.concat(n.event) } }, { state: "", events: [] })
const head = m => "signal time=1.0 sender=:1.2 -> destination=(null destination) serial=9 path=/org/freedesktop/login1; interface=org.freedesktop.login1.Manager; member=" + m

test("sleep, then wake", () => assert.deepStrictEqual(run([head("PrepareForSleep"), "   boolean true", head("PrepareForSleep"), "   boolean false"]).events, ["", "sleep", "", "wake"]))
test("a Lock signal asks for the lock", () => assert.strictEqual(L.parse("", head("Lock")).event, "lock"))
test("another member does nothing, and a boolean after it is ignored", () => assert.deepStrictEqual(run([head("Unlock"), "   boolean true"]).events, ["", ""]))
test("a boolean with no header does nothing", () => assert.strictEqual(L.parse("", "   boolean true").event, ""))
test("a new header replaces the old state", () => assert.strictEqual(run([head("PrepareForSleep"), head("Lock")]).state, "Lock"))
