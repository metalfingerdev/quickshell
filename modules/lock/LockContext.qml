import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

Scope {
	id: root
	signal unlocked()
	signal failed()

	// These properties are in the context and not individual lock surfaces
	// so all surfaces can share the same state.
	property string currentText: ""
	property bool unlockInProgress: false
	property bool showFailure: false
	// Apple's lock screen: only the picture and the time, until a key or the pointer wants in. Here, so
	// waking one screen wakes them all.
	property bool awake: false
	// unlocked, and fading to the island's black before the lock lets go (Lock.qml)
	property bool leaving: false

	onCurrentTextChanged: {
		showFailure = false;
		if (currentText !== "") { wake(); abandon.restart(); }
		else abandon.stop();
	}
	// A half-typed password someone walked away from doesn't stay on the screen: gone after a minute with no key.
	Timer {
		id: abandon
		interval: 60000
		onTriggered: if (!root.unlockInProgress) root.currentText = "";
	}

	// A while with nothing typed and the sign-in goes again; anything typed keeps it.
	function wake() {
		if (leaving) return;
		awake = true;
		rest.restart();
	}
	Timer {
		id: rest
		interval: 15000
		onTriggered: if (root.currentText === "" && !root.unlockInProgress) root.awake = false; else restart();
	}

	function reset() {
		currentText = "";
		showFailure = false;
		awake = false;
		focusKey = "";
		armedPower = "";
	}

	// The keyboard reaches the media and power buttons too (Tab, in LockSurface), while the password field keeps the keys:
	// which one it is on ("" the field), and which power button asks again, here so every screen shows the same.
	property string focusKey: ""
	property string armedPower: ""
	Timer {
		id: powerDisarm
		interval: 3000
		onTriggered: root.armedPower = "";
	}
	function arm(id) {
		armedPower = id;
		powerDisarm.restart();
	}

	// Caps Lock, as Hyprland says it (Quickshell has no keyboard state): asked while the sign-in is up.
	property bool capsLock: false
	Process {
		id: caps
		command: ["hyprctl", "devices", "-j"]
		stdout: StdioCollector {
			onStreamFinished: {
				try { root.capsLock = JSON.parse(text).keyboards.some(k => k.capsLock); }
				catch (e) { root.capsLock = false; }
			}
		}
	}
	Timer {
		interval: 700
		repeat: true
		running: root.awake
		triggeredOnStart: true
		onTriggered: if (!caps.running) caps.running = true;
	}

	function tryUnlock() {
		if (currentText === "" || unlockInProgress) return;

		root.unlockInProgress = true;
		pam.start();
	}

	PamContext {
		id: pam

		// A config of its own: the system one might not be what this interface expects, and break in some way.
		// It only supports passwords.
		configDirectory: "pam"
		config: "password.conf"

		onPamMessage: {
			if (this.responseRequired) {
				this.respond(root.currentText);
			}
		}

		// pam_unix won't send any important messages so all we need is the completion status.
		onCompleted: result => {
			if (result == PamResult.Success) {
				// Don't keep the password: the next lock would start with it already typed.
				root.currentText = "";
				root.unlocked();
			} else {
				root.currentText = "";
				root.showFailure = true;
			}

			root.unlockInProgress = false;
		}
	}
}