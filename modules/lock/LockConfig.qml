pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.components
import qs.modules.services

// "" means the default: the wallpaper showing (else the shipped picture), the shipped avatar (assets/), the
// full name in passwd, user@host. A theme sets its own pictures through Prefs (ThemeLink).
Singleton {
	id: root

	// Shown when you've set none or yours doesn't load: the wallpaper (on battery saver already its still),
	// or the island's own picture before there is one.
	readonly property string defaultImage: Wallpaper.current !== "" ? Wallpaper.current
		: Wallpaper.shipped + (saving ? "/lockscreen.webp" : "/lockscreen.gif")
	readonly property string defaultAvatar: Wallpaper.assets + "/avatar.gif"

	property string image: ""
	// On battery saver a GIF background shows its still, as the wallpaper does: the same name as .jpg, .png
	// or .webp beside it, wherever it is.
	readonly property bool saving: Toggles.profile === "power-saver"
	property string still: ""
	readonly property string chosen: saving && still !== "" ? still : image
	onImageChanged: lookForStill()
	Component.onCompleted: lookForStill()
	function lookForStill() {
		still = ""
		if (!/\.gif$/i.test(image)) return
		// set here, not bound: a binding on `image` may not have caught up when imageChanged runs this
		stillFinder.command = ["sh", "-c", Wallpaper.stillScript, "sh", image]
		stillFinder.running = false
		stillFinder.running = true
	}
	Process {
		id: stillFinder
		stdout: StdioCollector { onStreamFinished: root.still = text.trim() }
	}
	property string avatar: ""
	// The login screen's own background ("" = the shipped one). Your profile picture is the lock's `avatar`, one
	// picture for both. It runs as another user that can't read your home, so the pictures are copied to
	// greeterDir (see sync); it falls back to the shipped ones if a copy is missing or won't load.
	property string greeterImage: ""
	property string avatarShape: "circle"
	property string name: ""
	property string info: ""
	// how far the picture softens behind the sign-in: 0 not at all .. 1 (Settings' Lock)
	property real blur: 1

	property Store store: Store {
		category: "lock"
		property alias image: root.image
		property alias avatar: root.avatar
		property alias greeterImage: root.greeterImage
		property alias avatarShape: root.avatarShape
		property alias name: root.name
		property alias info: root.info
		property alias blur: root.blur
	}

	// Where the greeter reads from: made for you by features/greeter (tmpfiles), so no root is needed.
	readonly property string greeterDir: "/var/lib/greeter"
	property bool greeterAvailable: false
	Process {
		command: ["test", "-w", root.greeterDir]
		running: true
		onExited: code => root.greeterAvailable = code === 0
	}
	function ext(path) { return (path.split(".").pop().replace(/[^A-Za-z0-9]/g, "") || "img").toLowerCase() }
	// The files, then config.json saying which to show (and the name, shape and softness, which are the
	// lock's own). The names carry the extension so the greeter picks the decoder; stale ones go first.
	function sync() {
		if (!greeterAvailable) return
		const bg = greeterImage !== "" ? "background." + ext(greeterImage) : ""
		const av = avatar !== "" ? "avatar." + ext(avatar) : ""
		const json = JSON.stringify({ background: bg, avatar: av, shape: avatarShape, name: shownName, blur: blur })
		syncer.command = ["sh", "-c",
			// only a file (by what a link points at), and no more than 50 MB of it: a picture that is a link to /dev/zero
			// or a pipe would fill the greeter's folder or hang the copy (as Nihil-Shell found with its photos)
			'd=$1; shift; rm -f "$d"/background.* "$d"/avatar.*; '
			+ 'put() { [ -n "$1" ] && [ -f "$1" ] && [ "$(stat -Lc %s -- "$1")" -le 52428800 ] && head -c 52428800 -- "$1" > "$2"; }; '
			+ 'put "$3" "$d/$1"; put "$4" "$d/$2"; '
			+ 'printf %s "$5" > "$d/config.json.tmp" && mv -f "$d/config.json.tmp" "$d/config.json"; chmod a+r "$d"/* 2>/dev/null; true',
			"sh", greeterDir, bg, av, greeterImage, avatar, json]
		syncer.running = false
		syncer.running = true
	}
	Process { id: syncer }
	Timer { id: syncSoon; interval: 600; onTriggered: root.sync() }
	onGreeterImageChanged: syncSoon.restart()
	onAvatarChanged: syncSoon.restart()
	onAvatarShapeChanged: syncSoon.restart()
	onBlurChanged: syncSoon.restart()
	onNameChanged: syncSoon.restart()
	onGreeterAvailableChanged: if (greeterAvailable) syncSoon.restart()

	readonly property string user: Quickshell.env("USER") ?? ""
	property string fullName: ""
	property string host: ""
	readonly property string defaultInfo: host ? `${user}@${host}` : user
	readonly property string shownName: name || fullName || user
	readonly property string shownInfo: info || defaultInfo

	// Says what's wrong ("" = fine). A relative path can't work: neither IPC nor a text field has a
	// directory to resolve it against.
	function setPicture(key, path) {
		if (path !== "" && !path.startsWith("/")) return `not an absolute path: ${path}`;
		root[key] = path;
		return "";
	}

	// user:x:uid:gid:Full Name,office,...:home:shell
	Process {
		command: ["getent", "passwd", root.user]
		running: root.user !== ""
		stdout: StdioCollector {
			onStreamFinished: root.fullName = (text.split(":")[4] ?? "").split(",")[0];
		}
	}

	FileView {
		path: "/proc/sys/kernel/hostname"
		printErrors: false
		onLoaded: root.host = text().trim();
	}
}
