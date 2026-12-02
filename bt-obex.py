#!/usr/bin/env python3
"""bt-obex: files over Bluetooth for the island, in Blueman's place, through obexd (org.bluez.obex on the session bus).

  bt-obex agent              receive: registers as obexd's agent; each file offered is asked about on stdout as a JSON
                             line {"ask": id, "device": address, "name": ..., "size": bytes}, and answered on stdin with
                             "yes <id>" or "no <id>". A file taken is moved, once whole, to ~/Downloads/Bluetooth:
                             {"received": path} (or {"failed": name}). {"cancel": id}: the device gave up.
  bt-obex send ADDR FILE     send a file (Object Push): {"progress": bytes, "size": bytes} as it goes, then {"done": true}
                             or {"error": what}.

Every answer is one JSON line on stdout. A path and an address come as arguments or on stdin, never into a shell.
"""
import json
import os
import shutil
import sys

import dbus
import dbus.mainloop.glib  # type: ignore[reportMissingImports]
import dbus.service
from gi.repository import GLib

OBEX = "org.bluez.obex"
PROPS = "org.freedesktop.DBus.Properties"


def out(**kw):
    print(json.dumps(kw), flush=True)


def free_name(folder, name):
    """name in folder, with " (2)", " (3)" ... before its extension while one of that name is already there"""
    base, ext = os.path.splitext(name)
    path, n = os.path.join(folder, name), 2
    while os.path.exists(path):
        path = os.path.join(folder, f"{base} ({n}){ext}")
        n += 1
    return path


class Agent(dbus.service.Object):
    def __init__(self, bus, path, folder):
        super().__init__(bus, path)
        self.bus, self.folder = bus, folder
        self.pending, self.n = {}, 0

    def props(self, path, iface):
        return dbus.Interface(self.bus.get_object(OBEX, path), PROPS).GetAll(iface)

    @dbus.service.method("org.bluez.obex.Agent1", in_signature="o", out_signature="s", async_callbacks=("ok", "err"))
    def AuthorizePush(self, transfer, ok, err):
        t = self.props(transfer, "org.bluez.obex.Transfer1")
        name = os.path.basename(str(t.get("Name", "") or "file"))
        device = ""
        try:
            device = str(self.props(t["Session"], "org.bluez.obex.Session1").get("Destination", ""))
        except Exception:
            pass
        self.n += 1
        ask = str(self.n)
        self.pending[ask] = (ok, err, transfer, name)
        out(ask=ask, device=device, name=name, size=int(t.get("Size", 0)))

    @dbus.service.method("org.bluez.obex.Agent1", in_signature="", out_signature="")
    def Cancel(self):
        for ask, (_, err, _, _) in list(self.pending.items()):
            err(dbus.DBusException("Canceled", name="org.bluez.obex.Error.Canceled"))
            out(cancel=ask)
        self.pending.clear()

    @dbus.service.method("org.bluez.obex.Agent1", in_signature="", out_signature="")
    def Release(self):
        pass

    def answer(self, line):
        word, _, ask = line.strip().partition(" ")
        if ask not in self.pending:
            return
        ok, err, transfer, name = self.pending.pop(ask)
        if word != "yes":
            err(dbus.DBusException("Rejected", name="org.bluez.obex.Error.Rejected"))
            return
        # obexd's own folder ("" = its default), moved to the downloads once whole: obexd keeps to its root
        self.bus.add_signal_receiver(lambda iface, changed, _gone, t=transfer, n=name: self.changed(t, n, changed),
                                     signal_name="PropertiesChanged", dbus_interface=PROPS, path=transfer)
        ok("")

    def changed(self, transfer, name, changed):
        status = str(changed.get("Status", ""))
        if status == "complete":
            try:
                where = str(self.props(transfer, "org.bluez.obex.Transfer1").get("Filename", ""))
            except Exception:
                where = ""
            if where and os.path.isfile(where):
                os.makedirs(self.folder, exist_ok=True)
                to = free_name(self.folder, name)
                shutil.move(where, to)          # a rename where it can, a copy across file systems
                out(received=to)
            else:
                out(failed=name)
        elif status == "error":
            out(failed=name)


def agent(bus):
    folder = os.path.join(os.path.expanduser("~"), "Downloads", "Bluetooth")
    a = Agent(bus, "/island/obex/agent", folder)
    loop = GLib.MainLoop()

    # Another agent (Blueman's applet) or no obexd yet: wait and ask again, rather than end and be started again at once
    def register():
        try:
            dbus.Interface(bus.get_object(OBEX, "/org/bluez/obex"), "org.bluez.obex.AgentManager1").RegisterAgent("/island/obex/agent")
            out(ready=True)
            return False
        except dbus.DBusException as e:
            out(waiting=e.get_dbus_message() or e.get_dbus_name())
            return True

    if register():
        GLib.timeout_add_seconds(10, register)

    def read(source, _cond):
        line = source.readline()
        if line == "":
            loop.quit()
            return False
        a.answer(line)
        return True

    GLib.io_add_watch(sys.stdin, GLib.IO_IN | GLib.IO_HUP, read)
    loop.run()


def send(bus, address, path):
    path = os.path.abspath(path)
    if not os.path.isfile(path):
        out(error="not a file: " + path)
        return 1
    client = dbus.Interface(bus.get_object(OBEX, "/org/bluez/obex"), "org.bluez.obex.Client1")
    try:
        session = client.CreateSession(address, {"Target": "opp"})
    except dbus.DBusException as e:
        out(error=e.get_dbus_message() or e.get_dbus_name())
        return 1
    loop, result = GLib.MainLoop(), [1]
    try:
        transfer, props = dbus.Interface(bus.get_object(OBEX, session), "org.bluez.obex.ObjectPush1").SendFile(path)
        size = int(props.get("Size", os.path.getsize(path)))

        def changed(_iface, c, _gone):
            if "Transferred" in c:
                out(progress=int(c["Transferred"]), size=size)
            status = str(c.get("Status", ""))
            if status == "complete":
                out(done=True)
                result[0] = 0
                loop.quit()
            elif status == "error":
                out(error="the transfer stopped (refused, or out of range)")
                loop.quit()

        bus.add_signal_receiver(changed, signal_name="PropertiesChanged", dbus_interface=PROPS, path=transfer)
        loop.run()
    except dbus.DBusException as e:
        out(error=e.get_dbus_message() or e.get_dbus_name())
    finally:
        try:
            client.RemoveSession(session)
        except dbus.DBusException:
            pass
    return result[0]


def main(argv):
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    if len(argv) == 2 and argv[1] == "agent":
        agent(bus)
        return 0
    if len(argv) == 4 and argv[1] == "send":
        return send(bus, argv[2], argv[3])
    print(__doc__.strip(), file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
