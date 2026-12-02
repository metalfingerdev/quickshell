.pragma library

// What BlueZ said when a connection or a pairing failed, in words, and what can be done about it. BlueZ answers Connect and
// Pair over D-Bus with an error, its name and its words: dbus-send prints "Error org.bluez.Error.InProgress: br-connection-busy"
// (seen here). Quickshell's own connect() drops it, so services/Bluez.qml calls them itself. Pure, so node tests it.
//
// kind: "keys" (the pairing went stale: pair again), "away" (off, asleep or out of range), "refused" (busy with another
// device, or its list of pairings is full), "profile" (nothing this computer can use), "off" (the adapter is off),
// "busy" (already under way: not an error), "connected" (it is: not an error), "code" (a code wasn't answered or was
// wrong: pair again), "other".
var kinds = [
    [/key-missing|AuthenticationFailed/i, "keys"],
    [/AuthenticationTimeout|AuthenticationCanceled|AuthenticationRejected/i, "code"],
    [/page-timeout|Host is down|le-connection-abort|ConnectionAttemptFailed|not available|does not exist|timed out|NoReply|DoesNotExist/i, "away"],
    [/refused|Rejected/i, "refused"],
    [/profile-unavailable|NotAvailable|NotSupported/i, "profile"],
    [/NotReady|not powered|adapter-not-powered/i, "off"],
    [/InProgress|In Progress|busy|canceled|cancelled/i, "busy"],
    [/AlreadyConnected|AlreadyExists|Already Connected/i, "connected"]
]
function kind(text) {
    const t = String(text ?? "")
    for (const k of kinds) if (k[0].test(t)) return k[1]
    return "other"
}
// The sentence for a kind, about the device by its name. `said`: BlueZ's own words, for "other".
function sentence(k, name, said) {
    const n = name || "The device"
    switch (k) {
    case "keys": return n + " no longer has this computer's pairing: it was paired again elsewhere (Windows, a phone). Pair it again, or use Windows' pairings."
    case "code": return "The pairing code wasn't confirmed on " + n + ". Pair it again, and confirm the code on both."
    case "away": return n + " didn't answer. Is it on, awake and in range?"
    case "refused": return n + " refused. It may be connected to another device (a phone): disconnect it there first."
    case "profile": return n + " has nothing this computer can use right now. For headphones, check the sound is running."
    case "off": return "Bluetooth is off."
    default: return n + ": couldn't connect" + (said ? " (" + said + ")" : "") + "."
    }
}
// BlueZ's own words, for "other": what follows the error's name ("Error org.bluez.Error.Failed: <words>")
function said(text) {
    const lines = String(text ?? "").trim().split("\n").filter(l => l.trim() !== "")
    return lines.length ? lines[lines.length - 1].replace(/^Error\s+[\w.]+:\s*/, "").trim() : ""
}
