.pragma library

// What bluetoothctl's pairing agent asks, out of the text it prints: services/BtAgent.qml runs it as BlueZ's default agent and
// answers on its standard input. The prompts are BlueZ's own (client/agent.c); they end without a line break, after colours
// and carriage returns, so the text is read as it comes and cleaned. Pure, so node tests it.

// colours, carriage returns and the line-clearing bluetoothctl draws around its prompt
function clean(text) {
    return String(text ?? "").replace(/\x1b\[[0-9;]*[A-Za-z]/g, "").replace(/[\r\x08]/g, "\n")
}

// -> { asks: [{ kind, code? }], rest }: what is asked in `buffer`, and what is left of it to read with the next text.
// kind: "confirm" (does this code match the device's?), "authorize" (may it pair?), "service" (may it use a service?),
// "pin" (type a PIN), "passkey" (type a 6-digit number), "show" (type this code on the device), "cancel" (the device
// or BlueZ gave up: the question is gone)
var patterns = [
    [/Confirm passkey (\d+) \(yes\/no\):/, m => ({ kind: "confirm", code: m[1] })],
    [/Accept pairing \(yes\/no\):/, () => ({ kind: "authorize" })],
    [/Authorize service ([0-9a-fA-F-]+) \(yes\/no\):/, m => ({ kind: "service", code: m[1] })],
    [/Enter PIN code:/, () => ({ kind: "pin" })],
    [/Enter passkey \(number in 0-999999\):/, () => ({ kind: "passkey" })],
    [/\[agent\] (?:Passkey|PinCode): (\S+)/, m => ({ kind: "show", code: m[1] })],
    [/Request canceled/, () => ({ kind: "cancel" })]
]
function read(buffer) {
    let text = clean(buffer)
    const asks = []
    for (;;) {
        let first = null
        for (const p of patterns) {
            const m = p[0].exec(text)
            if (m && (first === null || m.index < first.m.index)) first = { m: m, make: p[1] }
        }
        if (first === null) break
        asks.push(first.make(first.m))
        text = text.slice(first.m.index + first.m[0].length)
    }
    // keep only what could still be the start of a prompt: the last line, and not past 400 characters
    const last = text.lastIndexOf("\n")
    return { asks: asks, rest: (last >= 0 ? text.slice(last + 1) : text).slice(-400) }
}
