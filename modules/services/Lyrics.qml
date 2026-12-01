pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.components
import "Lyrics.js" as Lyrics

// The lyrics of what is playing, from lrclib.net, when the Media view has them switched on (Config.lyrics, off to begin with:
// it tells that site the artist and title of what you listen to). One search a track, kept in memory; nothing else is sent.
Singleton {
    id: root

    readonly property bool enabled: Config.lyrics
    property var lines: []
    property bool synced: false
    property string status: "off"          // off, loading, found, none, error
    // the line being sung, for synced lyrics
    readonly property int index: synced ? Lyrics.indexAt(lines, Players.position) : -1

    readonly property string artist: Players.active?.trackArtist ?? ""
    readonly property string title: Players.active?.trackTitle ?? ""
    readonly property string wanted: enabled && title !== "" ? artist + "\u0000" + title : ""
    property var cache: ({})
    property string asked: ""

    onWantedChanged: {
        lines = []
        synced = false
        if (wanted === "") { status = "off"; settle.stop(); return }
        status = "loading"
        settle.restart()                      // the length of a new track arrives a moment after its name
    }
    Timer { id: settle; interval: 700; onTriggered: root.fetch() }

    function fetch() {
        const key = wanted
        if (key === "") return
        if (key in cache) { apply(cache[key]); return }
        if (finder.running) { settle.restart(); return }
        asked = key
        finder.command = ["curl", "-sS", "--max-time", "15", "--proto", "=https", "-A", "quickshell-island", "-w", "\n%{http_code}",
                          Lyrics.searchUrl(artist, title)]
        finder.running = true
    }
    function apply(found) {
        if (found) { lines = found.lines; synced = found.synced; status = "found" }
        else { lines = []; synced = false; status = "none" }
    }
    Process {
        id: finder
        stdout: StdioCollector {
            onStreamFinished: {
                const cut = text.lastIndexOf("\n")
                const code = text.slice(cut + 1).trim(), body = text.slice(0, cut)
                if (root.asked !== root.wanted) { settle.restart(); return }             // another song by now
                if (code !== "200") { root.status = "error"; return }
                const found = Lyrics.pick(body, Players.length)
                const next = Object.assign({}, root.cache)
                if (Object.keys(next).length > 40) delete next[Object.keys(next)[0]]
                next[root.asked] = found
                root.cache = next
                root.apply(found)
            }
        }
    }
}
