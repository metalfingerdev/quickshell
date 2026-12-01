.pragma library

// What logind's signals mean, from `dbus-monitor` text. One signal is two lines: a header ending in
// `member=<Name>`, then (for PrepareForSleep) `   boolean true|false`. Pure, so tests/logind.test.js can run it.
// parse(state, line) -> { state, event }; keep `state` for the next line. event: "lock", "sleep", "wake" or "".
function parse(state, line) {
    const header = line.match(/member=(\w+)$/)
    if (header) return { state: header[1], event: header[1] === "Lock" ? "lock" : "" }
    if (state === "PrepareForSleep" && line.includes("boolean"))
        return { state: state, event: line.includes("true") ? "sleep" : "wake" }
    return { state: state, event: "" }
}
