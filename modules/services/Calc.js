.pragma library

// The launcher's calculator: a sum typed anywhere shows its answer first; "=" before it is the calculator alone, and
// there Math's functions and constants work by name too (sqrt, sin, log, ln, pi, e...). Only these names, digits and
// operators get through, so nothing else can run: the text is turned into JavaScript and evaluated, so every name
// must be one of `names` (own properties only: "constructor" and "toString" are not names).
var names = { sqrt: "Math.sqrt", cbrt: "Math.cbrt", abs: "Math.abs", round: "Math.round",
    floor: "Math.floor", ceil: "Math.ceil", sin: "Math.sin", cos: "Math.cos", tan: "Math.tan", asin: "Math.asin",
    acos: "Math.acos", atan: "Math.atan", ln: "Math.log", log: "Math.log10", log2: "Math.log2", exp: "Math.exp",
    pow: "Math.pow", min: "Math.min", max: "Math.max", hypot: "Math.hypot", pi: "Math.PI", e: "Math.E", tau: "(2*Math.PI)" }

// null when it is not a sum; else { value: "42", expr: "6*7" }
function evaluate(text) {
    const t = String(text).trim()
    const alone = t.startsWith("=")
    const q = alone ? t.slice(1).trim() : t
    if (q === "" || !/^[\d\s+\-*/%^().,a-z]+$/i.test(q)) return null
    const named = /[a-z]/i.test(q)
    if (!alone && (named || !/\d/.test(q) || !/[+\-*/%^]/.test(q))) return null
    let unknown = false
    // a letter after a digit is an exponent (1e3), not a name
    const js = q.replace(/\^/g, "**").replace(/[a-z][a-z0-9]*/gi, (w, at, s) => {
        if (/[\d.]/.test(s[at - 1] ?? "") && /^e\d*$/i.test(w)) return w
        const key = w.toLowerCase()
        if (Object.prototype.hasOwnProperty.call(names, key)) return names[key]
        unknown = true
        return w
    })
    if (unknown) return null
    try {
        const v = Function('"use strict"; return (' + (named ? js : js.replace(/,/g, ".")) + ")")()
        if (typeof v !== "number" || !isFinite(v)) return null
        return { value: String(Math.round(v * 1e10) / 1e10), expr: q }
    } catch (e) { return null }
}
