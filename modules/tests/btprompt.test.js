// Run: node modules/tests/btprompt.test.js
// The prompts are bluetoothctl's (BlueZ client/agent.c), wrapped as it prints them: colours, carriage returns, no line break.
const assert = require("assert")
const { load, test } = require("./harness")
const P = load("services/BtPrompt.js")

const wrap = s => "\x1b[0;94m[Sonic]> \x1b[0m\r                    \r\x1b[0;93m[agent]\x1b[0m " + s

test("a code to compare", () => {
    assert.deepStrictEqual(P.read(wrap("Confirm passkey 004821 (yes/no): ")).asks, [{ kind: "confirm", code: "004821" }])
})
test("the others", () => {
    assert.deepStrictEqual(P.read(wrap("Accept pairing (yes/no): ")).asks, [{ kind: "authorize" }])
    assert.deepStrictEqual(P.read(wrap("Authorize service 0000110d-0000-1000-8000-00805f9b34fb (yes/no): ")).asks,
                           [{ kind: "service", code: "0000110d-0000-1000-8000-00805f9b34fb" }])
    assert.deepStrictEqual(P.read(wrap("Enter PIN code: ")).asks, [{ kind: "pin" }])
    assert.deepStrictEqual(P.read(wrap("Enter passkey (number in 0-999999): ")).asks, [{ kind: "passkey" }])
    assert.deepStrictEqual(P.read("[agent] Passkey: 123456\n").asks, [{ kind: "show", code: "123456" }])
    assert.deepStrictEqual(P.read("Request canceled\n").asks, [{ kind: "cancel" }])
})
test("a prompt cut in two arrives whole", () => {
    const a = P.read(wrap("Confirm pass"))
    assert.deepStrictEqual(a.asks, [])
    assert.deepStrictEqual(P.read(a.rest + "key 111111 (yes/no): ").asks, [{ kind: "confirm", code: "111111" }])
})
test("ordinary output asks nothing", () => {
    assert.deepStrictEqual(P.read("Agent registered\n[NEW] Device AA:BB Phone\n").asks, [])
})
