pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The apps this person has, found and not written into the views: the terminal (what a command or a terminal
// app runs in) and the file manager. Nothing here is a setting; the answers are what the system says.
//
// Terminal: $TERMINAL, else xdg-terminal-exec (the freedesktop way to ask for the default one), else the first
// of the usual ones that is installed.
// Files: the default for folders (xdg-mime), if it is a file manager; the mime default is often something else
// (an editor that opened a folder once), so a desktop entry that is not in the FileManager category is not taken.
// Else the first file manager installed.
Singleton {
    id: root

    property string terminal: ""          // the program, "" until found or if there is none
    readonly property bool hasTerminal: terminal !== ""
    property string mimeFiles: ""         // what xdg-mime says opens a folder: "yazi.desktop"

    Process {
        running: true
        command: ["sh", "-c",
            'if [ -n "$TERMINAL" ] && command -v "$TERMINAL" >/dev/null 2>&1; then echo "$TERMINAL"; '
            + 'elif command -v xdg-terminal-exec >/dev/null 2>&1; then echo xdg-terminal-exec; '
            + 'else for c in kitty foot alacritty wezterm ghostty konsole gnome-terminal xterm; do command -v "$c" >/dev/null 2>&1 && { echo "$c"; break; }; done; fi']
        stdout: StdioCollector { onStreamFinished: root.terminal = text.trim().split("\n")[0] }
    }
    Process {
        running: true
        command: ["xdg-mime", "query", "default", "inode/directory"]
        stdout: StdioCollector { onStreamFinished: root.mimeFiles = text.trim() }
    }

    // How each terminal is told to run a program: after these arguments comes the program and its own.
    readonly property var runFlags: ({ kitty: ["-e"], alacritty: ["-e"], foot: [], ghostty: ["-e"], konsole: ["-e"],
                                       xterm: ["-e"], wezterm: ["start", "--"], "gnome-terminal": ["--"], "xdg-terminal-exec": [] })
    function flagsFor(program) { return runFlags[String(program).split("/").pop()] ?? ["-e"] }

    // the whole command that runs `argv` in a terminal, or [] if there is none. `hold`: the window waits for Enter
    // when it is done, so what it said can be read (done in the shell, as not every terminal has --hold)
    function inTerminal(argv, hold) {
        if (!hasTerminal) return []
        const inner = hold ? ["sh", "-c", argv.join(" ") + '; printf "\\n[Enter closes this] "; read _'] : argv
        return [terminal].concat(flagsFor(terminal), inner)
    }

    readonly property var fileManagers: Array.from(DesktopEntries.applications.values).filter(a => !a.noDisplay && (a.categories ?? []).includes("FileManager"))
    readonly property var filesEntry: fileManagers.find(a => mimeFiles === a.id + ".desktop" || mimeFiles === a.id) ?? fileManagers[0] ?? null
    readonly property string filesName: filesEntry?.name ?? "Files"
}
