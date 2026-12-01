.pragma library

// How fast a program may notify before its popups and sounds stop (they still arrive, in the center): a loop that sends a thousand would
// otherwise keep the island a toast, and the sound playing, until it ends. Pure, so node tests it.
//   take(rates, app, now, limit, windowMs) -> { ok, rates }: ok is false from the `limit`+1th within `windowMs`; every try counts, so a
//   program that carries on stays quiet until it has stopped for the whole window.
function take(rates, app, now, limit, windowMs) {
    const next = Object.assign({}, rates)
    for (const k of Object.keys(next)) {
        next[k] = next[k].filter(t => now - t < windowMs)
        if (next[k].length === 0) delete next[k]
    }
    const times = (next[app] ?? []).concat([now])
    next[app] = times
    return { ok: times.length <= limit, rates: next }
}
