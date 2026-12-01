.pragma library

// nmcli's terse output (-t): fields split by ":", and a colon inside a value written "\:" (a backslash inside it "\\").
function fields(line) {
    const out = [""]
    for (let i = 0; i < line.length; i++) {
        const c = line[i]
        if (c === "\\" && i + 1 < line.length) { out[out.length - 1] += line[++i]; continue }
        if (c === ":") out.push(""); else out[out.length - 1] += c
    }
    return out
}
// `connection show` as NAME,TYPE,ACTIVE: the VPNs (OpenVPN and the like are "vpn") and WireGuards
function vpns(text) {
    return String(text).split("\n").filter(l => l !== "").map(fields)
        .filter(f => f.length >= 3 && (f[1] === "vpn" || f[1] === "wireguard"))
        .map(f => ({ name: f[0], type: f[1], active: f[2] === "yes" }))
}
