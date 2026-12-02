import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.modules.components
import qs.modules.services
import qs.modules.parts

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

	// a shadow, not a backing: the words stay readable on a bright picture and cover none of it
	component Lifted: MultiEffect {
		shadowEnabled: true
		shadowColor: "#000000"
		shadowOpacity: 0.6
		shadowBlur: 0.6
		shadowVerticalOffset: 1
		shadowHorizontalOffset: 0
		blurMax: 24
	}

	// The island's own colour, solid: the lock comes in over the island that covered the screen, and
	// leaves back to it (Lock.qml). It stays for good if there is no picture.
	color: Config.surface

	SystemClock {
		id: clock
		precision: SystemClock.Minutes
	}

	// Under everything. Only a real move wakes it: Qt re-sends hover while something animates under a
	// still pointer, and the picture fading in would wake the sign-in by itself.
	MouseArea {
		anchors.fill: parent
		hoverEnabled: true
		property point from: Qt.point(-1, -1)
		onPositionChanged: mouse => {
			if (from.x < 0) { from = Qt.point(mouse.x, mouse.y); return; }
			if (Math.abs(mouse.x - from.x) + Math.abs(mouse.y - from.y) < 6) return;
			from = Qt.point(mouse.x, mouse.y);
			root.context.wake();
		}
		onPressed: root.context.wake();
	}

	Item {
		anchors.fill: parent
		opacity: root.context.leaving ? 0 : 1
		Behavior on opacity { NumberAnimation { duration: Config.motionMs } }

		AnimatedImage {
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
			fillMode: Image.PreserveAspectCrop
			asynchronous: true
			// as the avatar's below; no sourceSize, which would rescale every frame of a GIF on the CPU
			playing: root.animate && status === Image.Ready
			cache: false
			opacity: status === Image.Ready ? 1 : 0
			// not right away: a missing file errors while `source` is being set, from `path`'s own binding
			onStatusChanged: if (status === Image.Error) Qt.callLater(() => {
				if (path === LockConfig.chosen) broken = path;
				else if (path === LockConfig.defaultImage) brokenDefault = path;
			});
			Behavior on opacity { NumberAnimation { duration: Config.motionMs } }

			// awake, it softens and dims behind the sign-in; at rest no effect runs at all
			layer.enabled: root.veil > 0
			layer.effect: MultiEffect {
				blurEnabled: true
				blur: root.veil * LockConfig.blur
				blurMax: 64
				brightness: -0.18 * root.veil
			}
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
				color: Config.pictureInk
			}
			Row {
				visible: Energy.present
				spacing: Config.spaceXs
				Icon { name: Energy.glyph; size: 20; color: Config.pictureInk }
				Label {
					anchors.verticalCenter: parent.verticalCenter
					text: Energy.percent + " %"
					color: Config.pictureInk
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
					color: Config.pictureInk
					font.weight: Font.DemiBold
				}
				Label {
					width: Math.min(implicitWidth, 280)
					elide: Text.ElideRight
					text: Players.active?.trackArtist || Players.active?.identity || ""
					color: Config.pictureDim
				}
			}
			// the ring is the context's (focusKey): the password field keeps the keyboard
			Pill { icon: "skip_previous"; kind: "text"; activeFocusOnTab: false; enabled: Players.active?.canGoPrevious ?? false; keyboardSelected: root.context.focusKey === "prev"; onClicked: Players.previous() }
			Pill { icon: Players.playing ? "pause" : "play_arrow"; kind: "tonal"; activeFocusOnTab: false; enabled: Players.canToggle; keyboardSelected: root.context.focusKey === "play"; onClicked: Players.toggle() }
			Pill { icon: "skip_next"; kind: "text"; activeFocusOnTab: false; enabled: Players.active?.canGoNext ?? false; keyboardSelected: root.context.focusKey === "next"; onClicked: Players.next() }
		}

		Column {
			anchors {
				horizontalCenter: parent.horizontalCenter
				top: parent.top
				topMargin: parent.height * 0.08
			}
			layer.enabled: true
			layer.effect: Lifted {}

			Label {
				anchors.horizontalCenter: parent.horizontalCenter
				text: Qt.formatDateTime(clock.date, "dddd d MMMM")
				color: Config.pictureInk
				font.pixelSize: Config.title
				font.weight: Font.DemiBold
			}
			Label {
				anchors.horizontalCenter: parent.horizontalCenter
				text: Qt.formatDateTime(clock.date, Config.timeFormat)
				color: Config.pictureInk
				// Qt's default text renderer looks rough this big
				renderType: Text.NativeRendering
				font.pixelSize: Config.display * 2.5
				font.weight: Font.DemiBold
				font.features: { "tnum": 1 }
			}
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

			ClippingRectangle {
				anchors.horizontalCenter: parent.horizontalCenter
				width: 96
				height: 96
				radius: LockConfig.avatarShape === "square" ? Config.innerRadius : width / 2
				color: Config.raised

				AnimatedImage {
					id: avatar
					// your picture, else the shipped one when yours is empty or can't be loaded
					property string broken: ""
					readonly property string shown: LockConfig.avatar !== "" && LockConfig.avatar !== broken ? LockConfig.avatar : LockConfig.defaultAvatar
					onStatusChanged: if (status === Image.Error) Qt.callLater(() => {
						if (shown === LockConfig.avatar) broken = shown;
					});
					anchors.fill: parent
					source: shown ? Wallpaper.fileUrl(shown) : ""
					fillMode: Image.PreserveAspectCrop
					asynchronous: true
					// It turns itself off for a still picture and wouldn't start the next GIF: the status
					// makes this say it again after every load.
					playing: root.animate && root.awake && status === Image.Ready
					cache: false                 // a long GIF would keep every frame in memory
				}

				Icon {
					anchors.centerIn: parent
					visible: avatar.status !== Image.Ready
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
					color: Config.pictureInk
					font.pixelSize: Config.large
					font.weight: Font.DemiBold
				}
				Label {
					anchors.horizontalCenter: parent.horizontalCenter
					visible: text !== ""
					width: Math.min(implicitWidth, 480)
					elide: Text.ElideRight
					text: LockConfig.shownInfo
					color: Config.pictureDim
				}
			}

			SearchBar {
				id: passwordBox
				anchors.horizontalCenter: parent.horizontalCenter
				width: 320
				height: 48
				icon: root.context.capsLock ? "keyboard_capslock" : ""
				placeholder: root.context.capsLock ? "Caps Lock is on" : "Enter Password"
				fill: Qt.rgba(Config.pictureInk.r, Config.pictureInk.g, Config.pictureInk.b, 0.18)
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
				color: root.context.unlockInProgress ? Config.pictureDim : Config.bad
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

	SequentialAnimation {
		id: shake
		NumberAnimation { target: nudge; property: "x"; to: -12; duration: 50 }
		NumberAnimation { target: nudge; property: "x"; to: 10; duration: 70 }
		NumberAnimation { target: nudge; property: "x"; to: -6; duration: 60 }
		NumberAnimation { target: nudge; property: "x"; to: 0; duration: 50 }
	}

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
