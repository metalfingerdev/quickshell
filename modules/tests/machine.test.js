// Run: node modules/tests/machine.test.js
// Loads Machine.js (minus `.pragma library`) into a vm context and replays event sequences.
const fs = require("fs"), vm = require("vm"), path = require("path"), assert = require("assert")

const src = fs.readFileSync(path.join(__dirname, "../island/Machine.js"), "utf8")
                .replace(/^\.pragma library.*$/m, "")
const ctx = vm.createContext({}); vm.runInContext(src, ctx)
const M = ctx

// The Registry and the View enum come from the QML itself, so they can't drift from it.
const read = file => fs.readFileSync(path.join(__dirname, "../island", file), "utf8")
const names = read("Engine.qml").match(/enum View \{([^}]*)\}/)[1].match(/\w+/g)
const V = Object.fromEntries(names.map((n, i) => [n, i]))
const entries = read("Registry.qml").match(/entries: (\[[\s\S]*?\n    \])/)[1]
    .replace(/Qt\.resolvedUrl\([^)]*\)/g, '""').replace(/Engine\.View\./g, "V.")
const REG = Object.fromEntries(vm.runInNewContext(entries, { V }).map(e => [e.view, e]))
const cfg = {
    restView: V.Compact, peekView: V.Expanded, graceMs: 140, hoverMs: 140, hideMs: 700,
    known:    v => REG[v] !== undefined,
    priority: v => REG[v] ? REG[v].priority : -1,
    queues:   v => REG[v] ? !!REG[v].queue : false,
    timeout:  v => REG[v] ? REG[v].timeout : 0,
    follows:  () => true,                 // as Engine: any view opened with a click x
}
const run = (s, ...evs) => evs.reduce((st, e) => M.reduce(st, typeof e === "string" ? { type: e } : e, cfg), s)
const E = M.Event, P = M.Phase
const open  = (view, x) => ({ type: E.Open, view, x })
const alert = (view, priority) => ({ type: E.Alert, view, priority })
const CRIT = REG[V.Notifications].critical

let pass = 0, fail = 0
{   // Home: from a toast with a view stacked under it and one queued, all the way to rest
    const s = run(M.initial(V.Compact, false), open(V.Settings), alert(V.Notifications, CRIT), E.Home)
    assert.strictEqual(s.phase, P.Rest); assert.strictEqual(s.history.length, 0); assert.strictEqual(s.queued, -1)
}
function test(name, fn) {
    try { fn(); pass++; console.log("  ok   " + name) }
    catch (err) { fail++; console.log("  FAIL " + name + "\n         " + err.message.split("\n")[0]) }
}

console.log("timers")
test("rearm keeps the same timer object when nothing that holds it changed", () => {
    let s = run(M.initial(V.Compact, false), open(V.Network))
    const t = s.timer
    assert.ok(t && t.ms === 5000)
    assert.strictEqual(run(s, E.Leave).timer, t, "Leave while not hovered")
    assert.strictEqual(run(s, E.Retreat).timer, t, "Retreat while not at the edge")
})
test("hover drops the timer, leaving restarts it with a fresh object", () => {
    let s = run(M.initial(V.Compact, false), open(V.Network))
    const t = s.timer
    const held = run(s, E.Hover); assert.strictEqual(held.timer, null)
    const back = run(held, E.Leave); assert.ok(back.timer && back.timer !== t)
    assert.strictEqual(run(back, E.Leave).timer, back.timer, "second Leave keeps it")
})
test("same toast again restarts the countdown (new object)", () => {
    let s = run(M.initial(V.Compact, false), alert(V.Volume))
    const t = s.timer
    assert.ok(t)
    assert.notStrictEqual(run(s, alert(V.Volume)).timer, t)
})
test("re-opening a different view restarts the countdown even with equal ms", () => {
    let s = run(M.initial(V.Compact, false), open(V.Network))
    assert.notStrictEqual(run(s, open(V.Bluetooth)).timer, s.timer)   // both 5000
})
test("expire clears the stale timer", () => {
    let s = run(M.initial(V.Compact, false), open(V.Network))
    assert.strictEqual(run(s, E.Expire).phase, P.Rest)
    const rest = run(M.initial(V.Compact, true), E.Reach, E.Retreat)           // Rest, linger armed
    assert.ok(rest.timer)
    assert.strictEqual(run(rest, E.Expire).phase, P.Hidden)
    assert.strictEqual(run(rest, E.Expire).timer, null)
})
test("a timer of another kind is never reused for the linger", () => {
    const c = Object.assign({}, cfg, { hideMs: 140 })                          // same ms as hoverMs
    let s = M.reduce(M.initial(V.Compact, true), { type: E.Reach }, c)
    s = M.reduce(s, { type: E.Retreat }, c)                                    // linger {140}
    s = M.reduce(s, { type: E.Hover }, c)                                      // intent {140}
    const intent = s.timer
    s = M.reduce(s, { type: E.Leave }, c)                                      // linger again
    assert.notStrictEqual(s.timer, intent)
})

console.log("the tray beside the island")
test("hovering the tray holds the island but never starts a peek", () => {
    const s = run(M.initial(V.Compact, false), { type: E.Hover, beside: true })
    assert.strictEqual(s.phase, P.Rest); assert.strictEqual(s.timer, null)
})
test("hovering the tray stops auto-hide's linger", () => {
    const s = run(M.initial(V.Compact, true), E.Reach, E.Retreat, { type: E.Hover, beside: true })
    assert.strictEqual(s.timer, null)
})
test("from the island to the tray, a peek survives the gap between them", () => {
    const s = run(M.initial(V.Compact, false), E.Hover, E.Expire, E.Leave, { type: E.Hover, beside: true })
    assert.strictEqual(s.phase, P.Peek); assert.strictEqual(s.timer, null)
})
test("the tray pauses a pinned view's countdown", () => {
    const s = run(M.initial(V.Compact, false), open(V.Network), { type: E.Hover, beside: true })
    assert.strictEqual(s.timer, null)
})

console.log("rest view")
test("open <restView> goes home instead of pinning with no timeout", () => {
    const s = run(M.initial(V.Compact, false), open(V.Network), open(V.Compact))
    assert.strictEqual(s.phase, P.Rest); assert.strictEqual(s.view, V.Compact)
})
test("open <restView> from Hidden shows Rest, not a stuck Pinned", () => {
    const s = run(M.initial(V.Compact, true), open(V.Compact))
    assert.strictEqual(s.phase, P.Rest)
})
test("alert <restView> is ignored", () => {
    const s0 = M.initial(V.Compact, false)
    assert.strictEqual(run(s0, alert(V.Compact)).phase, P.Rest)
    const pinned = run(s0, open(V.Network))
    assert.strictEqual(run(pinned, alert(V.Compact)).phase, P.Pinned)
})

test("opening from Expanded leaves no history entry: Back closes, it never pins Expanded", () => {
    let s = run(M.initial(V.Compact, false), E.Hover, E.Expire)                  // Expanded under the pointer
    s = run(s, open(V.Tabs))                                                     // a click on it
    assert.strictEqual(s.phase, P.Pinned); assert.strictEqual(s.history.length, 0)
    assert.strictEqual(run(s, E.Back).phase, P.Rest)
    s = run(M.initial(V.Compact, false), E.Hover, E.Expire, open(V.Expanded))    // pinning the view itself
    assert.strictEqual(s.phase, P.Pinned); assert.strictEqual(s.history.length, 0)
})

console.log("anchor")
test("Back restores the view's anchor x; the rest view always centres", () => {
    let s = run(M.initial(V.Compact, false), open(V.Tabs, 120), open(V.Network))
    assert.strictEqual(s.x, 120)         // opened without a click x (a key, a button inside): it stays where Tabs put the island
    s = run(s, E.Back); assert.strictEqual(s.view, V.Tabs); assert.strictEqual(s.x, 120)
    assert.strictEqual(run(s, E.Close).x, -1)
})

console.log("keyboard")
test("a keystroke restarts the pinned countdown", () => {
    const s = run(M.initial(V.Compact, false), open(V.Tabs))
    const k = run(s, E.Key)
    assert.strictEqual(k.phase, P.Pinned)
    assert.strictEqual(k.timer.ms, REG[V.Tabs].timeout)
    assert.notStrictEqual(k.timer, s.timer)                // a new object: the shell restarts its Timer
})
test("a keystroke while hovered keeps the countdown held", () => {
    const s = run(M.initial(V.Compact, false), open(V.Tabs), E.Hover, E.Key)
    assert.strictEqual(s.timer, null)
})
test("a keystroke in Peek changes nothing", () => {
    const s = run(M.initial(V.Compact, false), E.Hover, E.Expire)
    assert.strictEqual(run(s, E.Key).phase, P.Peek)
    assert.strictEqual(run(s, E.Key).timer, s.timer)
})

console.log("peek key (shows the rest view while held)")
test("peek reveals the rest view from Hidden, held: no linger", () => {
    const s = run(M.initial(V.Compact, true), E.Peek)
    assert.strictEqual(s.phase, P.Rest); assert.strictEqual(s.view, V.Compact)
    assert.strictEqual(s.peeking, true); assert.strictEqual(s.timer, null)
})
test("releasing the key hides at once (auto-hide)", () => {
    const s = run(M.initial(V.Compact, true), E.Peek, E.Unpeek)
    assert.strictEqual(s.phase, P.Hidden); assert.strictEqual(s.peeking, false)
})
test("the key holds a lingering Rest; releasing it hides", () => {
    let s = run(M.initial(V.Compact, true), E.Reach, E.Retreat)                 // Rest, linger armed
    s = run(s, E.Peek); assert.strictEqual(s.phase, P.Rest); assert.strictEqual(s.timer, null)
    assert.strictEqual(run(s, E.Unpeek).phase, P.Hidden)
})
test("the key never shows the peek view", () => {
    for (const s of [run(M.initial(V.Compact, true), E.Peek), run(M.initial(V.Compact, false), E.Peek)])
        assert.strictEqual(s.view, V.Compact)
})
test("the pointer leaving doesn't hide a held Rest", () => {
    const s = run(M.initial(V.Compact, true), E.Peek, E.Hover, E.Leave)
    assert.strictEqual(s.phase, P.Rest); assert.strictEqual(s.timer, null)
})
test("releasing while hovered keeps the island; leaving then starts the linger", () => {
    let s = run(M.initial(V.Compact, true), E.Peek, E.Hover, E.Unpeek)
    assert.strictEqual(s.phase, P.Rest); assert.strictEqual(s.timer.kind, "intent")   // hover intent still runs
    s = run(M.initial(V.Compact, true), E.Peek, E.Hover, E.Unpeek, E.Leave)
    assert.strictEqual(s.phase, P.Rest); assert.strictEqual(s.timer.kind, "hold"); assert.strictEqual(s.timer.ms, 700)
})
test("pressing the key while hovered keeps the hover intent", () => {
    const s = run(M.initial(V.Compact, true), E.Reach, E.Retreat, E.Hover)
    const t = s.timer
    assert.strictEqual(run(s, E.Peek).timer, t)
})
test("without auto-hide, the key changes nothing visible", () => {
    const s = run(M.initial(V.Compact, false), E.Peek, E.Unpeek)
    assert.strictEqual(s.phase, P.Rest); assert.strictEqual(s.timer, null)
})
test("the peek key never outlives its Rest", () => {
    const held = run(M.initial(V.Compact, true), E.Peek)
    for (const s of [run(held, open(V.Network)), run(held, alert(V.Volume)), run(held, E.Hover, E.Expire)]) {
        assert.strictEqual(s.peeking, false, s.phase)
    }
})
test("a release whose press was ignored doesn't cut the linger short", () => {
    let s = run(M.initial(V.Compact, true), open(V.Network), E.Peek, E.Expire)  // pressed while Pinned
    assert.strictEqual(s.phase, P.Rest); assert.ok(s.timer)
    assert.strictEqual(run(s, E.Unpeek).phase, P.Rest)
})
test("the peek key is ignored while a view is pinned, a toast is up, or a hover peek shows", () => {
    const pinned = run(M.initial(V.Compact, false), open(V.Network))
    const s = run(pinned, E.Peek)
    assert.strictEqual(s.phase, P.Pinned); assert.strictEqual(s.timer, pinned.timer); assert.strictEqual(s.peeking, false)
    assert.strictEqual(run(M.initial(V.Compact, false), alert(V.Volume), E.Peek).phase, P.Toast)
    const grace = run(M.initial(V.Compact, false), E.Hover, E.Expire, E.Leave)       // hover peek, grace running
    assert.strictEqual(run(grace, E.Peek).timer, grace.timer)
})
test("peekView -1 doesn't turn the key off", () => {
    const off = Object.assign({}, cfg, { peekView: -1 })
    const s = M.reduce(M.initial(V.Compact, true), { type: E.Peek }, off)
    assert.strictEqual(s.phase, P.Rest); assert.strictEqual(s.peeking, true)
})

console.log("existing behaviour (regression)")
test("hover intent then Expanded, never Tabs", () => {
    let s = run(M.initial(V.Compact, false), E.Hover)
    assert.deepStrictEqual(s.timer && s.timer.ms, 140)
    s = run(s, E.Expire); assert.strictEqual(s.phase, P.Peek); assert.strictEqual(s.view, V.Expanded)
})
test("the top edge reveals and holds the island but doesn't expand it", () => {
    let s = run(M.initial(V.Compact, true), E.Reach)
    assert.strictEqual(s.phase, P.Rest); assert.strictEqual(s.timer, null)
    s = run(s, E.Hover); assert.strictEqual(s.timer.kind, "intent")              // only now, on the surface
    assert.strictEqual(run(s, E.Expire).view, V.Expanded)
})
test("coming down from the top edge onto the surface expands, whichever event arrives first", () => {
    for (const evs of [[E.Hover, E.Retreat], [E.Retreat, E.Hover]]) {
        const s = run(M.initial(V.Compact, true), E.Reach, ...evs)
        assert.strictEqual(s.timer.kind, "intent")
        assert.strictEqual(run(s, E.Expire).view, V.Expanded)
    }
})
test("peek grace then Rest", () => {
    let s = run(M.initial(V.Compact, false), E.Hover, E.Expire, E.Leave)
    assert.strictEqual(s.timer.ms, 140)
    assert.strictEqual(run(s, E.Expire).phase, P.Rest)
})
test("auto-hide: reveal, linger, hide", () => {
    let s = run(M.initial(V.Compact, true), E.Reach)
    assert.strictEqual(s.phase, P.Rest); assert.strictEqual(s.timer, null)
    s = run(s, E.Retreat); assert.strictEqual(s.timer.ms, 700)
    assert.strictEqual(run(s, E.Expire).phase, P.Hidden)
})
test("toast over pinned: higher priority interrupts and Back returns", () => {
    let s = run(M.initial(V.Compact, false), open(V.Tabs), alert(V.Notifications, CRIT))
    assert.strictEqual(s.phase, P.Toast)
    s = run(s, E.Expire); assert.strictEqual(s.phase, P.Pinned); assert.strictEqual(s.view, V.Tabs)
})
test("toast over pinned: equal/lower priority waits or is dropped", () => {
    let s = run(M.initial(V.Compact, false), open(V.Network), alert(V.Notifications))
    assert.strictEqual(s.phase, P.Pinned); assert.strictEqual(s.queued, V.Notifications)   // parked
    s = run(M.initial(V.Compact, false), open(V.Network), alert(V.Volume))
    assert.strictEqual(s.queued, -1)                                                // volume dropped
})
test("no interruption while hovered", () => {
    const s = run(M.initial(V.Compact, false), open(V.Tabs), E.Hover, alert(V.Notifications, CRIT))
    assert.strictEqual(s.phase, P.Pinned)
})
test("queued alert is delivered when going home", () => {
    let s = run(M.initial(V.Compact, false), open(V.Network), alert(V.Notifications), E.Close)
    assert.strictEqual(s.phase, P.Toast); assert.strictEqual(s.view, V.Notifications)
})
test("toast replacement parks queueable toast", () => {
    let s = run(M.initial(V.Compact, false), alert(V.Volume), alert(V.Notifications))
    assert.strictEqual(s.view, V.Notifications); assert.strictEqual(s.queued, -1)   // volume: queue false
    s = run(M.initial(V.Compact, false), alert(V.Notifications), alert(V.Network, 2))
    assert.strictEqual(s.view, V.Network); assert.strictEqual(s.queued, V.Notifications)
    s = run(s, E.Expire); assert.strictEqual(s.view, V.Notifications)
})

console.log("alert priority (travels with the event)")
test("no priority on the event = the view's", () => {
    const s = run(M.initial(V.Compact, false), alert(V.Notifications))
    assert.strictEqual(s.prio, 2)
})
test("a critical alert interrupts an equal-priority pinned view; a normal one waits", () => {
    const pinned = run(M.initial(V.Compact, false), open(V.Network))                // priority 2
    assert.strictEqual(run(pinned, alert(V.Notifications)).phase, P.Pinned)
    const s = run(pinned, alert(V.Notifications, CRIT))
    assert.strictEqual(s.phase, P.Toast); assert.strictEqual(s.prio, CRIT)
    const back = run(s, E.Close)
    assert.strictEqual(back.view, V.Network); assert.strictEqual(back.prio, 2)      // Back restores its priority
})
test("refreshing the same toast keeps the higher priority", () => {
    let s = run(M.initial(V.Compact, false), alert(V.Notifications, CRIT), alert(V.Notifications))
    assert.strictEqual(s.prio, CRIT)
    s = run(s, alert(V.Network, 2))                                                 // lower: parked, and network does not queue
    assert.strictEqual(s.view, V.Notifications)
})
test("a critical toast is not replaced by an equal-priority view", () => {
    const s = run(M.initial(V.Compact, false), alert(V.Notifications, CRIT), alert(V.Launcher))
    assert.strictEqual(s.view, V.Notifications)
})
test("a parked alert keeps its priority until delivered", () => {
    let s = run(M.initial(V.Compact, false), open(V.Tabs), E.Hover, alert(V.Notifications, CRIT))
    assert.strictEqual(s.phase, P.Pinned); assert.strictEqual(s.queuedPrio, CRIT)  // hovered: waits
    s = run(s, alert(V.Notifications)); assert.strictEqual(s.queuedPrio, CRIT)       // same view: stays urgent
    s = run(s, E.Close)
    assert.strictEqual(s.phase, P.Toast); assert.strictEqual(s.prio, CRIT); assert.strictEqual(s.queued, -1)
})
test("pinning the toast's view (popups -> center) uses the view's own priority", () => {
    const s = run(M.initial(V.Compact, false), alert(V.Notifications, CRIT), open(V.Notifications))
    assert.strictEqual(s.phase, P.Pinned); assert.strictEqual(s.prio, 2)
})
test("toggle: opening the open view closes it", () => {
    const s = run(M.initial(V.Compact, false), open(V.Network), open(V.Network))
    assert.strictEqual(s.phase, P.Rest)
})
test("unknown views are ignored", () => {
    const s0 = M.initial(V.Compact, false)
    assert.strictEqual(run(s0, open(99)).phase, P.Rest)
    assert.strictEqual(run(s0, alert(99)).phase, P.Rest)
    assert.strictEqual(run(s0, alert(undefined)).phase, P.Rest)
})
test("auto-hide: toast end goes straight to Hidden", () => {
    const s = run(M.initial(V.Compact, true), alert(V.Volume), E.Expire)
    assert.strictEqual(s.phase, P.Hidden)
})

console.log("the hub (Tabs) and the workspace switcher")
test("Back goes to whatever was open before, and past the first view it closes", () => {
    let s = run(M.initial(V.Compact, false), E.Hover, E.Expire)            // hover intent -> Expanded
    s = run(s, open(V.Tabs), open(V.Network), open(V.Mixer))
    s = run(s, E.Back); assert.strictEqual(s.view, V.Network); assert.strictEqual(s.phase, P.Pinned)
    s = run(s, E.Back); assert.strictEqual(s.view, V.Tabs); assert.strictEqual(s.phase, P.Pinned)
    s = run(s, E.Back); assert.strictEqual(s.phase, P.Rest)
})
test("Close (Escape) goes home from anywhere, history and all", () => {
    const s = run(M.initial(V.Compact, false), open(V.Tabs), open(V.Network), open(V.Bluetooth), E.Close)
    assert.strictEqual(s.phase, P.Rest); assert.strictEqual(s.history.length, 0)
})
test("a pinned view's countdown goes home, not back", () => {
    assert.strictEqual(run(M.initial(V.Compact, false), open(V.Tabs), open(V.Media), E.Expire).phase, P.Rest)
})
test("a workspace switch never interrupts an open view, and isn't kept for later", () => {
    let s = run(M.initial(V.Compact, false), open(V.Tabs), alert(V.Switcher))
    assert.strictEqual(s.view, V.Tabs)
    assert.strictEqual(s.queued, -1)
})
test("a workspace switch at rest is a short toast; auto-hide hides after it", () => {
    let s = run(M.initial(V.Compact, true), alert(V.Switcher))
    assert.strictEqual(s.phase, P.Toast); assert.strictEqual(s.timer.ms, 1200)
    s = run(s, E.Expire)
    assert.strictEqual(s.phase, P.Hidden)
})
test("switching again while the switcher shows refreshes its countdown", () => {
    let s = run(M.initial(V.Compact, false), alert(V.Switcher))
    const t = s.timer
    s = run(s, alert(V.Switcher))
    assert.strictEqual(s.view, V.Switcher); assert.ok(s.timer && s.timer !== t)
})
test("a notification replaces the switcher; the switcher isn't parked", () => {
    let s = run(M.initial(V.Compact, false), alert(V.Switcher), alert(V.Notifications))
    assert.strictEqual(s.view, V.Notifications); assert.strictEqual(s.queued, -1)
})

console.log("alerts already on screen, and what a toast interrupted")
test("an alert shown while it also waits in the queue isn't shown again later", () => {
    let s = run(M.initial(V.Compact, false), open(V.Dashboard), alert(V.Battery), alert(V.Battery, 3))
    assert.strictEqual(s.view, V.Battery); assert.strictEqual(s.queued, -1)
    s = run(s, E.Expire, E.Close)
    assert.strictEqual(s.phase, P.Rest)
})
test("opening a view that waits in the queue takes it out of the queue", () => {
    const s = run(M.initial(V.Compact, false), open(V.Dashboard), alert(V.Notifications), open(V.Notifications))
    assert.strictEqual(s.queued, -1)
    assert.strictEqual(run(s, E.Close).phase, P.Rest)
})
test("pinning a toast keeps what it interrupted: Back returns there", () => {
    const s = run(M.initial(V.Compact, false), open(V.Dashboard), alert(V.Notifications, CRIT), open(V.Notifications), E.Back)
    assert.strictEqual(s.phase, P.Pinned); assert.strictEqual(s.view, V.Dashboard)
})
test("the hover intent survives the edge or the mode changing while hovered", () => {
    const s = run(M.initial(V.Compact, false), E.Hover)
    for (const e of [E.Reach, E.Retreat, { type: E.Mode, on: true }])
        assert.strictEqual(run(s, e).timer, s.timer, JSON.stringify(e))
})

console.log("alerts held back by the pointer")
test("Peek under the pointer: an alert waits, the hub stays, and it shows once the pointer has gone", () => {
    let s = run(M.initial(V.Compact, false), E.Hover, E.Expire)
    assert.strictEqual(s.phase, P.Peek)
    s = run(s, alert(V.Notifications, CRIT))
    assert.strictEqual(s.phase, P.Peek); assert.strictEqual(s.view, V.Expanded); assert.strictEqual(s.queued, V.Notifications)
    s = run(s, E.Leave, E.Expire)                                // the grace ends: home, and the alert is delivered
    assert.strictEqual(s.phase, P.Toast); assert.strictEqual(s.view, V.Notifications); assert.strictEqual(s.prio, CRIT)
})
test("Peek under the pointer: an alert that may not queue is dropped, not shown over it", () => {
    const s = run(M.initial(V.Compact, false), E.Hover, E.Expire, alert(V.Volume))
    assert.strictEqual(s.view, V.Expanded); assert.strictEqual(s.queued, -1)
})
test("Peek with the pointer gone: a higher alert shows at once", () => {
    const s = run(M.initial(V.Compact, false), E.Hover, E.Expire, E.Leave, alert(V.Notifications, CRIT))
    assert.strictEqual(s.phase, P.Toast); assert.strictEqual(s.view, V.Notifications)
})
test("a parked critical alert shows when the pointer leaves the pinned view, and Back returns to it", () => {
    let s = run(M.initial(V.Compact, false), open(V.Tabs), E.Hover, alert(V.Notifications, CRIT))
    assert.strictEqual(s.phase, P.Pinned); assert.strictEqual(s.queued, V.Notifications)
    s = run(s, E.Leave)
    assert.strictEqual(s.phase, P.Toast); assert.strictEqual(s.view, V.Notifications); assert.strictEqual(s.prio, CRIT)
    assert.strictEqual(s.queued, -1)
    s = run(s, E.Expire)
    assert.strictEqual(s.phase, P.Pinned); assert.strictEqual(s.view, V.Tabs)
})
test("the same when the pointer was at the edge, not on the island", () => {
    let s = run(M.initial(V.Compact, false), open(V.Tabs), E.Reach, alert(V.Notifications, CRIT))
    assert.strictEqual(s.phase, P.Pinned)
    assert.strictEqual(run(s, E.Retreat).phase, P.Toast)
})
test("leaving one holding fact while another still holds shows nothing", () => {
    const s = run(M.initial(V.Compact, false), open(V.Tabs), E.Hover, E.Reach, alert(V.Notifications, CRIT), E.Leave)
    assert.strictEqual(s.phase, P.Pinned); assert.strictEqual(s.queued, V.Notifications)
})
test("an alert no higher than the pinned view stays parked when the pointer leaves", () => {
    const s = run(M.initial(V.Compact, false), open(V.Tabs), E.Hover, alert(V.Notifications), E.Leave)
    assert.strictEqual(s.phase, P.Pinned); assert.strictEqual(s.queued, V.Notifications)
    assert.ok(s.timer && s.timer.kind === "hold")
})
test("a forced alert shows under the pointer; an unforced one waits", () => {
    const held = run(M.initial(V.Compact, false), open(V.Tabs), E.Hover)
    assert.strictEqual(run(held, alert(V.Auth, 3)).view, V.Tabs)
    const forced = run(held, { type: E.Alert, view: V.Auth, priority: 3, force: true })
    assert.strictEqual(forced.phase, P.Toast); assert.strictEqual(forced.view, V.Auth)
})

console.log("where the island is centred")
test("a view opened with a click x opens there, and what is opened after without one keeps it", () => {
    const tabs = run(M.initial(V.Compact, false), open(V.Tabs, 300))
    assert.strictEqual(tabs.x, 300)
    const dash = run(tabs, open(V.Dashboard))
    assert.strictEqual(dash.x, 300)
    assert.strictEqual(run(dash, open(V.Settings)).x, 300)
    assert.strictEqual(run(tabs, open(V.Dashboard, 700)).x, 700)     // a click in Tabs follows the pointer
})
test("going back never moves it", () => {
    const s = run(M.initial(V.Compact, false), open(V.Tabs, 300), open(V.Dashboard), open(V.Settings), E.Back)
    assert.strictEqual(s.view, V.Dashboard); assert.strictEqual(s.x, 300)
    assert.strictEqual(run(s, E.Back).x, 300)
})
test("a view opened without a click x, with nothing open, is centred", () => {
    assert.strictEqual(run(M.initial(V.Compact, false), open(V.Dashboard)).x, -1)
})
test("returning to rest forgets the position", () => {
    const s = run(M.initial(V.Compact, false), open(V.Tabs, 300), E.Close, open(V.Dashboard))
    assert.strictEqual(s.x, -1)
})
test("a toast is centred, and Back from it restores what it interrupted", () => {
    const s = run(M.initial(V.Compact, false), open(V.Tabs, 300), alert(V.Notifications, CRIT))
    assert.strictEqual(s.x, -1)
    assert.strictEqual(run(s, E.Back).x, 300)
})
test("with follow off everything is centred", () => {
    const off = Object.assign({}, cfg, { follows: () => false })
    const s = [open(V.Tabs, 300), open(V.Dashboard, 700)].reduce((st, e) => M.reduce(st, e, off), M.initial(V.Compact, false))
    assert.strictEqual(s.x, -1)
})

console.log("invariants under random events")
// A seeded walk through every event with every view: whatever happens, the state stays one the island can show.
test("random event sequences keep the state valid", () => {
    let seed = 12345
    const rnd = n => { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed % n }
    const types = Object.values(E), views = Object.values(V)
    for (let run_ = 0; run_ < 300; run_++) {
        let s = M.initial(V.Compact, rnd(2) === 0)
        const log = []
        for (let i = 0; i < 60; i++) {
            const e = { type: types[rnd(types.length)], view: views[rnd(views.length)], x: rnd(3) === 0 ? undefined : rnd(800), on: rnd(2) === 0, beside: rnd(4) === 0 }
            if (rnd(4) === 0) e.priority = rnd(4)
            log.push(e.type + (e.type === E.Open || e.type === E.Alert ? ":" + e.view : ""))
            s = M.reduce(s, e, cfg)
            const where = " after " + log.slice(-8).join(", ") + " (phase " + s.phase + ")"
            assert.ok(Object.values(P).includes(s.phase), "unknown phase" + where)
            assert.ok(REG[s.view] !== undefined, "a view nothing can show" + where)
            if (s.phase === P.Rest || s.phase === P.Hidden) assert.strictEqual(s.view, V.Compact, "rest shows the resting view" + where)
            if (s.phase === P.Hidden) assert.strictEqual(s.timer, null, "a timer while hidden" + where)
            if (!s.autoHide) assert.notStrictEqual(s.phase, P.Hidden, "hidden without auto-hide" + where)
            assert.ok(!s.history.some(h => h.view === V.Compact), "the resting view in history" + where)
            if (s.queued >= 0) assert.ok(REG[s.queued].queue, "a view that never queues is queued" + where)
            assert.ok(s.queued !== s.view, "the shown view is also queued" + where)
            if (s.phase === P.Pinned) assert.ok(!s.history.some(h => h.view === s.view), "a pinned view under itself" + where)
        }
    }
})

test("a loop between views is condensed: A > B > A > B leaves [A] under B, with the latest x", () => {
    let s = run(M.initial(V.Compact, false), open(V.Tabs, 100), open(V.Network, 200))
    assert.strictEqual(s.history.map(h => h.view).join(), [V.Tabs].join())
    s = run(s, open(V.Tabs, 300), open(V.Network, 400))
    assert.strictEqual(s.history.map(h => h.view).join(), [V.Tabs].join())
    assert.strictEqual(s.history[0].x, 300)
    s = run(s, open(V.Settings), open(V.Network))
    assert.strictEqual(s.history.map(h => h.view).join(), [V.Tabs].join())
})
test("going back to a view in the trail leaves nothing above it: A > B > A is A alone", () => {
    const s = run(M.initial(V.Compact, false), open(V.Tabs, 100), open(V.Network), open(V.Tabs, 100))
    assert.strictEqual(s.view, V.Tabs)
    assert.strictEqual(s.history.length, 0)
    assert.strictEqual(run(s, E.Back).phase, P.Rest)
})

console.log(`\n${pass} passed, ${fail} failed`)
process.exit(fail ? 1 : 0)