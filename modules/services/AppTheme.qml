pragma Singleton

import QtQuick
import Quickshell
import qs.modules.components

// The island's palette for every other app: whatever Config resolves (a preset, the accent, the wallpaper's
// colours, light or dark) goes to nixos-dotfiles' `theme apply -`, which recolours kitty, Hyprland, nvim,
// GTK, Qt, VS Code and the login screen. Debounced, so dragging a slider doesn't rebuild every app per
// pixel, and only when it changed. Without the `theme` command (no Nix), nothing happens.
Singleton {
    id: root

    readonly property var roles: ["surface", "container", "high", "highest", "primary", "onPrimary", "secondary",
        "onSecondary", "text", "dim", "outline", "good", "warn", "bad"]
    readonly property string json: {
        const c = Config.current
        const out = { dark: c.dark }
        for (const r of roles) out[r] = Config.hex(Qt.color(c[r]))
        // which theme this is (palette contract v1, nixos-dotfiles docs/adr/0003), so per-theme tweaks apply;
        // a generated palette (accent, wallpaper) has no name
        out.source = Config.source
        out.name = Config.source === "preset" ? Config.name : ""
        return JSON.stringify(out)
    }
    property string sent: ""

    onJsonChanged: later.restart()
    Component.onCompleted: later.restart()
    Timer {
        id: later
        interval: 800
        onTriggered: {
            if (root.json === root.sent) return
            root.sent = root.json
            Quickshell.execDetached(["sh", "-c", 'command -v theme > /dev/null || exit 0; printf "%s" "$1" | theme apply -',
                "sh", root.json])
        }
    }
}
