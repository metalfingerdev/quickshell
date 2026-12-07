import QtQuick
import qs.modules.components
import qs.modules.services
import qs.modules.parts
import qs.greeter.face

// After Apple's: the picture and the time, nothing else, until a key or the pointer wants in; then the
// picture softens and the sign-in comes up. What it shows comes from LockConfig and what's typed from
// the LockContext, so every screen matches.
Rectangle {
	id: root
	required property LockContext context
	// an animated background or avatar plays while this is on (Lock.qml: not while the screens are off)
	property bool animate: true

	readonly property bool awake: context.awake
	property real veil: awake ? 1 : 0

	// Sleep, restart, shut down, as the Mac's login window has them. The last two ask for a second press (context.armedPower).
	readonly property var powers: [
		{ id: "suspend",  icon: "bedtime",            label: "Sleep",     confirm: false },
		{ id: "reboot",   icon: "restart_alt",        label: "Restart",   confirm: true },
		{ id: "poweroff", icon: "power_settings_new", label: "Shut down", confirm: true }
	]
	// What Tab walks, in the order it is on the screen: the media buttons that work now, then the power buttons
	readonly property var controls: (Players.hasTrack
			? [].concat(Players.active?.canGoPrevious ? ["prev"] : [], Players.canToggle ? ["play"] : [], Players.active?.canGoNext ? ["next"] : [])
			: []).concat(powers.map(p => p.id))
	function moveFocus(d) {
		const all = [""].concat(controls);
		context.focusKey = all[(Math.max(0, all.indexOf(context.focusKey)) + d + all.length) % all.length];
		context.wake();
	}
	function press(id) {
		if (id === "prev") { Players.previous(); return; }
		if (id === "play") { Players.toggle(); return; }
		if (id === "next") { Players.next(); return; }
		const p = powers.find(x => x.id === id);
		if (!p) return;
		if (p.confirm && context.armedPower !== p.id) { context.arm(p.id); return; }
		context.armedPower = "";
		Session.run(p.id);
	}
	Behavior on veil { NumberAnimation { duration: Config.motionMs } }

	// What the sign-in sits on: the theme's lock material (nixos-dotfiles' tokens.surfaces.lock, through
	// ThemeLink; docs/theming-contract.md there), stock (a frost) without it. Solid: matte panels in the
	// palette's colours; otherwise words on the picture, which softens as much as the material blurs.
	readonly property var mat: ThemeLink.spec?.tokens?.surfaces?.lock ?? ({ kind: "blur", blur: 1, opacity: 0.9, tint: "#18181b", tintAlpha: 0 })
	readonly property bool solid: mat.kind === "solid"
	readonly property real softness: mat.kind === "blur" ? mat.blur : 0
	readonly property color ink: solid ? Config.text : Config.pictureInk
	readonly property color dimInk: solid ? Config.dim : Config.pictureDim
	readonly property color fill: solid ? Config.container
		: mat.tintAlpha > 0 ? Qt.rgba(Qt.darker(mat.tint, 1).r, Qt.darker(mat.tint, 1).g, Qt.darker(mat.tint, 1).b, mat.tintAlpha)
		: Qt.rgba(Config.pictureInk.r, Config.pictureInk.g, Config.pictureInk.b, 0.18)

	// The island's own colour, solid: the lock comes in over the island that covered the screen, and
	// leaves back to it (Lock.qml). It stays for good if there is no picture.
	color: Config.surface

	WakeArea { onWoke: root.context.wake() }

	Item {
		anchors.fill: parent
		opacity: root.context.leaving ? 0 : 1
		Behavior on opacity { NumberAnimation { duration: Config.motionMs } }

		Veiled {
			id: background
			// your lock image, else the shipped default, else the wallpaper: each is skipped when it
			// can't be loaded (it moved, say)
			property string broken: ""
			property string brokenDefault: ""
			readonly property string path: LockConfig.chosen !== "" && LockConfig.chosen !== broken ? LockConfig.chosen
				: LockConfig.defaultImage !== "" && LockConfig.defaultImage !== brokenDefault ? LockConfig.defaultImage
				: Wallpaper.current

			anchors.fill: parent
			source: path ? Wallpaper.fileUrl(path) : ""
			playing: root.animate && status === Image.Ready
			veil: root.veil
			softness: root.softness
			opacity: status === Image.Ready ? 1 : 0
			// not right away: a missing file errors while `source` is being set, from `path`'s own binding
			onStatusChanged: if (status === Image.Error) Qt.callLater(() => {
				if (path === LockConfig.chosen) broken = path;
				else if (path === LockConfig.defaultImage) brokenDefault = path;
			});
			Behavior on opacity { NumberAnimation { duration: Config.motionMs } }
		}

		// Whatever is listening or watching stays in view, awake or at rest: the lock must not hide a recording.
		PrivacyLights {
			anchors { top: parent.top; right: parent.right; topMargin: Config.spaceL; rightMargin: Config.spaceL }
			icons: true
			layer.enabled: visible
			layer.effect: Lifted {}
		}

		// What a laptop's lock screen says about itself: the network and the battery.
		Row {
			anchors { top: parent.top; left: parent.left; topMargin: Config.spaceL; leftMargin: Config.spaceL }
			spacing: Config.spaceM
			layer.enabled: true
			layer.effect: Lifted {}

			Icon {
				name: Net.ethernet ? "lan" : Net.current ? "wifi" : "wifi_off"
				size: 20
				color: root.ink
			}
			Row {
				visible: Energy.present
				spacing: Config.spaceXs
				Icon { name: Energy.glyph; size: 20; color: root.ink }
				Label {
					anchors.verticalCenter: parent.verticalCenter
					text: Energy.percent + " %"
					color: root.ink
				}
			}
		}

		// Now playing, with the three controls.
		Row {
			visible: Players.hasTrack
			anchors { bottom: parent.bottom; left: parent.left; bottomMargin: Config.spaceL; leftMargin: Config.spaceL }
			spacing: Config.spaceS

			Column {
				anchors.verticalCenter: parent.verticalCenter
				layer.enabled: true
				layer.effect: Lifted {}
				Label {
					width: Math.min(implicitWidth, 280)
					elide: Text.ElideRight
					text: Players.active?.trackTitle ?? ""
					color: root.ink
					font.weight: Font.DemiBold
				}
				Label {
					width: Math.min(implicitWidth, 280)
					elide: Text.ElideRight
					text: Players.active?.trackArtist || Players.active?.identity || ""
					color: root.dimInk
				}
			}
			// the ring is the context's (focusKey): the password field keeps the keyboard
			Pill { icon: "skip_previous"; kind: "text"; activeFocusOnTab: false; enabled: Players.active?.canGoPrevious ?? false; keyboardSelected: root.context.focusKey === "prev"; onClicked: Players.previous() }
			Pill { icon: Players.playing ? "pause" : "play_arrow"; kind: "tonal"; activeFocusOnTab: false; enabled: Players.canToggle; keyboardSelected: root.context.focusKey === "play"; onClicked: Players.toggle() }
			Pill { icon: "skip_next"; kind: "text"; activeFocusOnTab: false; enabled: Players.active?.canGoNext ?? false; keyboardSelected: root.context.focusKey === "next"; onClicked: Players.next() }
		}

		Clock {
			anchors {
				horizontalCenter: parent.horizontalCenter
				top: parent.top
				topMargin: parent.height * 0.08
			}
			color: root.ink
			family: Config.font
			timeFormat: Config.timeFormat
		}

		// Never hidden, only see-through: an invisible field can't hold the focus, and the first key
		// typed at rest should already be the password's.
		Column {
			anchors {
				horizontalCenter: parent.horizontalCenter
				bottom: parent.bottom
				bottomMargin: parent.height * 0.1
			}
			spacing: Config.spaceM
			opacity: root.veil
			transform: Translate { y: (1 - root.veil) * Config.spaceXl }

			// your picture, else the shipped one
			Avatar {
				id: avatar
				anchors.horizontalCenter: parent.horizontalCenter
				radius: LockConfig.avatarShape === "square" ? Config.innerRadius : width / 2
				color: Config.raised
				picture: LockConfig.avatar ? Wallpaper.fileUrl(LockConfig.avatar) : ""
				fallback: LockConfig.defaultAvatar ? Wallpaper.fileUrl(LockConfig.defaultAvatar) : ""
				playing: root.animate && root.awake

				Icon {
					anchors.centerIn: parent
					visible: !avatar.ready
					name: "person"
					size: 56
					filled: true
					color: Config.dim
					// Qt's default renderer garbles a filled Material Symbol this big
					renderType: Text.NativeRendering
				}
			}

			Column {
				anchors.horizontalCenter: parent.horizontalCenter
				layer.enabled: true
				layer.effect: Lifted {}

				Label {
					anchors.horizontalCenter: parent.horizontalCenter
					width: Math.min(implicitWidth, 480)
					elide: Text.ElideRight
					text: LockConfig.shownName
					color: root.ink
					font.pixelSize: Config.large
					font.weight: Font.DemiBold
				}
				Label {
					anchors.horizontalCenter: parent.horizontalCenter
					visible: text !== ""
					width: Math.min(implicitWidth, 480)
					elide: Text.ElideRight
					text: LockConfig.shownInfo
					color: root.dimInk
				}
			}

			SearchBar {
				id: passwordBox
				anchors.horizontalCenter: parent.horizontalCenter
				width: 320
				height: 48
				icon: root.context.capsLock ? "keyboard_capslock" : ""
				placeholder: root.context.capsLock ? "Caps Lock is on" : "Enter Password"
				fill: root.fill
				focus: true
				enabled: !root.context.unlockInProgress
				field.echoMode: TextInput.Password
				field.inputMethodHints: Qt.ImhSensitiveData
				transform: Translate { id: nudge }

				onKey: root.context.wake();
				// typing goes to the password, wherever the ring was
				onTextChanged: { root.context.currentText = text; root.context.focusKey = ""; }
				// Tab walks the media and power buttons (the ring), Enter presses the one it is on, else unlocks
				takesTab: true
				onTab: backward => root.moveFocus(backward ? -1 : 1);
				onAccepted: { if (root.context.focusKey !== "") root.press(root.context.focusKey); else root.context.tryUnlock(); }
				// Escape leaves the ring first, then lets the screen rest, as Apple's does
				onEscaped: {
					if (root.context.focusKey !== "") { root.context.focusKey = ""; return; }
					root.context.currentText = "";
					root.context.awake = false;
				}

				Pill {
					visible: root.context.currentText !== ""
					implicitHeight: 36
					icon: "arrow_forward"
					kind: "filled"
					activeFocusOnTab: false
					onClicked: root.context.tryUnlock();
				}
			}

			// always takes its place, so nothing above jumps when it shows
			Label {
				anchors.horizontalCenter: parent.horizontalCenter
				text: root.context.unlockInProgress ? "Checking…" : "Incorrect password"
				opacity: root.context.unlockInProgress || root.context.showFailure ? 1 : 0
				color: root.context.unlockInProgress ? root.dimInk : Config.bad
				font.weight: Font.Medium
				layer.enabled: true
				layer.effect: Lifted {}
			}

			// the power buttons (powers, above)
			Row {
				id: powerRow
				anchors.horizontalCenter: parent.horizontalCenter
				spacing: Config.spaceS
				Repeater {
					model: root.powers
					Pill {
						required property var modelData
						readonly property bool armed: root.context.armedPower === modelData.id
						icon: modelData.icon
						text: armed ? "Again to " + modelData.label.toLowerCase() : ""
						kind: armed ? "filled" : "text"
						activeFocusOnTab: false
						keyboardSelected: root.context.focusKey === modelData.id
						Accessible.name: modelData.label
						onClicked: root.press(modelData.id)
					}
				}
			}
		}
	}

	Shake { id: shake; nudge: nudge }

	Connections {
		target: LockConfig

		function onImageChanged() {
			background.broken = "";
		}
	}

	Connections {
		target: root.context

		// Update the text in the box to match the text in the context.
		// This makes sure multiple monitors have the same text.
		function onCurrentTextChanged() {
			passwordBox.text = root.context.currentText;
		}

		function onShowFailureChanged() {
			// Reduce motion: no shake, the red line says it
			if (root.context.showFailure && !Config.reduceMotion) shake.restart();
		}
	}
}
