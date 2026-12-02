{
  # Quickshell plus what the island calls: the WebP/Qt image plugins nixpkgs' quickshell lacks, the
  # clipboard history, the colour picker, typing, night light and screen record, screenshots (grimblast), curl (the weather and
  # lyrics), notify-send (what a finished recording or a refused shutdown says), fuser (the camera light), brightnessctl (the
  # brightness slider and the idle dim) and xdg-user-dir (the downloads folder, wherever it is), the sound theme and
  # Unicode's emoji list (both found through XDG_DATA_DIRS), and `calendar` (calendars.py). Optional:
  # without Nix, install the same by hand. The config is still ~/.config/quickshell.
  description = "Quickshell with the programs the island calls";

  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      mkPackage = pkgs:
        let
          tools = with pkgs; [ hyprsunset wf-recorder cliphist wl-clipboard hyprpicker wtype curl libnotify psmisc grimblast brightnessctl xdg-user-dirs ];
          data = [ pkgs.sound-theme-freedesktop pkgs.unicode-emoji ];
          # What's next in the calendars (services/Calendar.qml): iCal subscriptions, read with the Python
          # that understands their repeats and time zones. An address is a secret, so it's added in a
          # terminal: `calendar add`, then paste it.
          # Files over Bluetooth, in Blueman's place (bt-obex.py): obexd's agent, which asks the island before taking a file,
          # and the sending. dbus-python for the agent's D-Bus object, GLib's loop through pygobject.
          btObex = pkgs.writeShellScriptBin "bt-obex" ''
            export GI_TYPELIB_PATH=${pkgs.lib.makeSearchPath "lib/girepository-1.0" [ pkgs.glib.out pkgs.gobject-introspection ]}
            exec ${pkgs.python3.withPackages (ps: [ ps.dbus-python ps.pygobject3 ])}/bin/python3 -I ${self}/bt-obex.py "$@"
          '';
          calendar = pkgs.writeShellScriptBin "calendar" ''
            exec ${pkgs.python3.withPackages (ps: [ ps.icalendar ps.recurring-ical-events ])}/bin/python3 -I ${self}/calendars.py "$@"
          '';
        in
        pkgs.symlinkJoin {
          name = "quickshell-island";
          paths = [ pkgs.quickshell calendar btObex ] ++ tools;
          nativeBuildInputs = [ pkgs.makeWrapper ];
          # a wrapper, not an override: that would rebuild quickshell from source on every nixpkgs update
          postBuild = ''
            for bin in quickshell qs; do
              wrapProgram $out/bin/$bin \
                --prefix QT_PLUGIN_PATH : ${pkgs.qt6.qtimageformats}/${pkgs.qt6.qtbase.qtPluginPrefix} \
                --suffix PATH : ${pkgs.lib.makeBinPath (tools ++ [ calendar btObex ])} \
                --suffix XDG_DATA_DIRS : ${pkgs.lib.makeSearchPath "share" data}
            done
          '';
          meta.mainProgram = "quickshell";
        };
    in
    {
      lib.mkPackage = mkPackage;
      packages = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ]
        (system: { default = mkPackage nixpkgs.legacyPackages.${system}; });
    };
}
