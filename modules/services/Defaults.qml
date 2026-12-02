pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The apps this person has, found and not written into the views: the terminal (what a command or a terminal
// app runs in) and the file manager, and what each launcher of the island starts. The answers are what the system
// says until the person picks one (settings.json: apps.*; Settings > Apps).
//
// Terminal: $TERMINAL, else xdg-terminal-exec (the freedesktop way to ask for the default one), else the first
// of the usual ones that is installed.
// Files: the default for folders (xdg-mime), if it is a file manager; the mime default is often something else
// (an editor that opened a folder once), so a desktop entry that is not in the FileManager category is not taken.
// Else the first file manager installed.
Singleton {
    id: root

    property string detected: ""          // the terminal found on the system, "" until found or if there is none
    readonly property string terminal: (appFor.terminal ?? "") !== "" ? programOf(appFor.terminal) : detected
    readonly property bool hasTerminal: terminal !== ""

    // What each launcher starts: "" is automatic, else a desktop entry's id or a command line. A command is run
    // in a terminal when inTerminalFor says so (an entry knows by itself). Both are written by Prefs.
    property var appFor: ({ files: "", terminal: "", bluetooth: "", network: "", agent: "", mixer: "" })
    property var inTerminalFor: ({ bluetooth: true, network: true, agent: true, mixer: true })
    // what automatic means for the launchers that are a terminal program
    readonly property var builtin: ({ bluetooth: "bluetuith", network: "nmtui", agent: "crush", mixer: "wiremix" })

    function entryFor(id) { return id ? (DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id)) : null }
    function programOf(v) { const e = entryFor(v); return e ? e.command[0] : v.trim().split(/\s+/)[0] }

    // false when there is nothing to start: the tool is not installed, or it needs a terminal and there is none
    function usable(which) {
        const v = appFor[which] ?? ""
        if (v === "") return which === "files" || (Toggles.has(builtin[which]) && hasTerminal)
        const e = entryFor(v)
        return (e ? e.runInTerminal : inTerminalFor[which] === true) ? hasTerminal : true
    }
    function label(which) {
        const v = appFor[which] ?? ""
        if (v === "") return which === "files" ? filesName : which === "terminal" ? (detected !== "" ? detected.split("/").pop() : "None found") : builtin[which]
        return entryFor(v)?.name ?? v
    }
    function run(which) {
        const v = appFor[which] ?? ""
        const e = v === "" ? (which === "files" ? filesEntry : null) : entryFor(v)
        if (e) Pins.run(e)
        else if (v === "") { if (which === "files") Toggles.open(Quickshell.env("HOME")); else if (which === "terminal") Toggles.launch([terminal]); else Toggles.launch(inTerminal([builtin[which]])) }
        else {
            const argv = v.trim().split(/\s+/)
            Toggles.launch(inTerminalFor[which] === true && which !== "terminal" ? inTerminal(argv) : argv)
        }
    }

    // what xdg-mime says opens each kind of thing, as the system has it (read-only here: Nix sets them)
    property var systemRaw: ({})
    readonly property string mimeFiles: systemRaw["inode/directory"] ?? ""     // "yazi.desktop"
    readonly property var kinds: [["Folders", "inode/directory"], ["Web links", "x-scheme-handler/https"], ["Mail", "x-scheme-handler/mailto"],
        ["PDF", "application/pdf"], ["Text", "text/plain"], ["Images", "image/png"], ["Video", "video/mp4"], ["Music", "audio/mpeg"], ["Archives", "application/zip"]]
    readonly property var systemDefaults: kinds.map(k => {
        const id = systemRaw[k[1]] ?? ""
        return { kind: k[0], id: id, name: id === "" ? "None" : (entryFor(id.replace(/\.desktop$/, ""))?.name ?? id) }
    })

    Process {
        running: true
        command: ["sh", "-c",
            'if [ -n "$TERMINAL" ] && command -v "$TERMINAL" >/dev/null 2>&1; then echo "$TERMINAL"; '
            + 'elif command -v xdg-terminal-exec >/dev/null 2>&1; then echo xdg-terminal-exec; '
            + 'else for c in kitty foot alacritty wezterm ghostty konsole gnome-terminal xterm; do command -v "$c" >/dev/null 2>&1 && { echo "$c"; break; }; done; fi']
        stdout: StdioCollector { onStreamFinished: root.detected = text.trim().split("\n")[0] }
    }
    Process {
        running: true
        command: ["sh", "-c", 'for m in "$@"; do printf "%s=%s\\n" "$m" "$(xdg-mime query default "$m")"; done', "sh"].concat(root.kinds.map(k => k[1]))
        stdout: StdioCollector {
            onStreamFinished: {
                const o = {}
                text.trim().split("\n").forEach(l => { const i = l.indexOf("="); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1) })
                root.systemRaw = o
            }
        }
    }

    // How each terminal is told to run a program: after these arguments comes the program and its own.
    readonly property var runFlags: ({ kitty: ["-e"], alacritty: ["-e"], foot: [], ghostty: ["-e"], konsole: ["-e"],
                                       xterm: ["-e"], wezterm: ["start", "--"], "gnome-terminal": ["--"], "xdg-terminal-exec": [] })
    function flagsFor(program) { return runFlags[String(program).split("/").pop()] ?? ["-e"] }

    // the whole command that runs `argv` in a terminal, or [] if there is none. `hold`: the window waits for Enter
    // when it is done, so what it said can be read (done in the shell, as not every terminal has --hold)
    function inTerminal(argv, hold) {
        if (!hasTerminal) return []
        // the arguments as arguments, never joined into the script: a space or a quote in one stays in it
        const inner = hold ? ["sh", "-c", '"$@"; printf "\\n[Enter closes this] "; read _', "sh"].concat(argv) : argv
        return [terminal].concat(flagsFor(terminal), inner)
    }

    readonly property var fileManagers: Array.from(DesktopEntries.applications.values).filter(a => !a.noDisplay && (a.categories ?? []).includes("FileManager"))
    readonly property var filesEntry: fileManagers.find(a => mimeFiles === a.id + ".desktop" || mimeFiles === a.id) ?? fileManagers[0] ?? null
    readonly property string filesName: filesEntry?.name ?? "Files"
}
