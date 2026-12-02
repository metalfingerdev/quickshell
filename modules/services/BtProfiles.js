.pragma library

// A Bluetooth audio device's profiles, as PipeWire has them: pw-dump's JSON, where the device is "bluez_card.<address with _>"
// and its params list EnumProfile (each { index, name, description, available }) and Profile (the one in use). The one picked
// is set with `wpctl set-profile <id> <index>`. Pure, so node tests it.

function cardName(address) { return "bluez_card." + String(address ?? "").toUpperCase().replace(/:/g, "_") }

// -> { id, current, profiles: [{ index, name, label }] } or null when PipeWire has no audio device for it
function read(json, address) {
    let all
    try { all = JSON.parse(json) } catch (e) { return null }
    if (!Array.isArray(all)) return null
    const want = cardName(address)
    const dev = all.find(o => String(o?.type ?? "").endsWith("Device") && o?.info?.props?.["device.name"] === want)
    if (!dev) return null
    const params = dev.info.params ?? {}
    const profiles = (params.EnumProfile ?? [])
        .filter(p => p && p.name !== "off" && p.available !== "no")
        .map(p => ({ index: p.index, name: p.name, label: label(p) }))
    const current = (params.Profile ?? [])[0]?.index ?? -1
    return { id: dev.id, current: current, profiles: profiles }
}
// In words: high quality (A2DP) or a headset with its microphone (HSP/HFP), as PipeWire describes them
function label(p) {
    const n = String(p.name ?? "")
    if (/a2dp/i.test(n)) return "High quality" + (p.description ? " (" + codec(p.description) + ")" : "")
    if (/headset|hfp|hsp/i.test(n)) return "Headset, with the microphone" + (p.description ? " (" + codec(p.description) + ")" : "")
    return String(p.description || n)
}
function codec(description) { const m = /codec ([\w.\- ]+)\)/i.exec(description); return m ? m[1].trim() : description }
