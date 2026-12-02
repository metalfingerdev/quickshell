// Run: node modules/tests/btprofiles.test.js
// A pw-dump in the shape PipeWire gives (a Device with EnumProfile and Profile params), made up: none was connected here.
const assert = require("assert")
const { load, test } = require("./harness")
const B = load("services/BtProfiles.js")

const dump = JSON.stringify([
    { id: 40, type: "PipeWire:Interface:Node", info: { props: { "node.name": "bluez_output.61_10_00_00_0F_0C.1" } } },
    { id: 52, type: "PipeWire:Interface:Device", info: { props: { "device.name": "bluez_card.61_10_00_00_0F_0C" }, params: {
        EnumProfile: [
            { index: 0, name: "off", description: "Off", available: "yes" },
            { index: 1, name: "a2dp-sink", description: "High Fidelity Playback (A2DP Sink, codec AAC)", available: "yes" },
            { index: 2, name: "headset-head-unit", description: "Headset Head Unit (HSP/HFP, codec mSBC)", available: "yes" },
            { index: 3, name: "a2dp-sink-sbc", description: "High Fidelity Playback (A2DP Sink, codec SBC)", available: "no" }
        ],
        Profile: [{ index: 1, name: "a2dp-sink" }]
    } } }
])

test("the device's profiles, in words, the off and unavailable ones left out", () => {
    const r = B.read(dump, "61:10:00:00:0f:0c")
    assert.strictEqual(r.id, 52)
    assert.strictEqual(r.current, 1)
    assert.deepStrictEqual(r.profiles.map(p => [p.index, p.label]), [[1, "High quality (AAC)"], [2, "Headset, with the microphone (mSBC)"]])
})
test("no audio device, or no JSON", () => {
    assert.strictEqual(B.read(dump, "AA:BB:CC:DD:EE:FF"), null)
    assert.strictEqual(B.read("not json", "61:10:00:00:0F:0C"), null)
})
