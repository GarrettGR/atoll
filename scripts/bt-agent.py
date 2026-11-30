"""BlueZ pairing agent bridged to the shell over stdin/stdout.

Quickshell's Bluetooth module can pair/connect but can't export D-Bus
objects, so it can't act as a BlueZ agent. Without an agent, devices that
need a passkey or confirmation (keyboards) can't pair. The shell runs this
as a child process; each agent request becomes one JSON line on stdout,
and the shell answers with one JSON line on stdin:

  -> {"id": 3, "type": "confirm", "device": "Corne", "address": "AA:..", "passkey": "012345"}
  <- {"id": 3, "ok": true}
  <- {"id": 4, "ok": true, "value": "0000"}   # for pin/passkey requests

Display-only requests (display-passkey, display-pin) need no answer; the
shell dismisses them on "done"/"cancel". Lifetime is tied to the shell: it
exits on stdin EOF.
"""

import json
import sys

import dbus
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib

AGENT_PATH = "/org/atoll/agent"
CAPABILITY = "KeyboardDisplay"

pending = {}  # id -> (reply, error, kind)
next_id = 0


def emit(msg):
    sys.stdout.write(json.dumps(msg) + "\n")
    sys.stdout.flush()


def device_info(bus, path):
    try:
        props = dbus.Interface(bus.get_object("org.bluez", path), "org.freedesktop.DBus.Properties")
        return str(props.Get("org.bluez.Device1", "Alias")), str(props.Get("org.bluez.Device1", "Address"))
    except dbus.DBusException:
        return str(path).rsplit("/", 1)[-1], ""


class Rejected(dbus.DBusException):
    _dbus_error_name = "org.bluez.Error.Rejected"


class Canceled(dbus.DBusException):
    _dbus_error_name = "org.bluez.Error.Canceled"


class Agent(dbus.service.Object):
    def __init__(self, bus):
        super().__init__(bus, AGENT_PATH)
        self.bus = bus

    def ask(self, kind, device, reply, error, **extra):
        global next_id
        next_id += 1
        name, address = device_info(self.bus, device)
        pending[next_id] = (reply, error, kind)
        emit({"id": next_id, "type": kind, "device": name, "address": address, **extra})

    def show(self, kind, device, **extra):
        name, address = device_info(self.bus, device)
        emit({"id": 0, "type": kind, "device": name, "address": address, **extra})

    @dbus.service.method("org.bluez.Agent1", in_signature="", out_signature="")
    def Release(self):
        emit({"id": 0, "type": "released"})

    @dbus.service.method("org.bluez.Agent1", in_signature="o", out_signature="s", async_callbacks=("reply", "error"))
    def RequestPinCode(self, device, reply, error):
        self.ask("pin-request", device, reply, error)

    @dbus.service.method("org.bluez.Agent1", in_signature="os", out_signature="")
    def DisplayPinCode(self, device, pincode):
        self.show("display-pin", device, passkey=str(pincode))

    @dbus.service.method("org.bluez.Agent1", in_signature="o", out_signature="u", async_callbacks=("reply", "error"))
    def RequestPasskey(self, device, reply, error):
        self.ask("passkey-request", device, reply, error)

    @dbus.service.method("org.bluez.Agent1", in_signature="ouq", out_signature="")
    def DisplayPasskey(self, device, passkey, entered):
        self.show("display-passkey", device, passkey=f"{int(passkey):06d}", entered=int(entered))

    @dbus.service.method("org.bluez.Agent1", in_signature="ou", out_signature="", async_callbacks=("reply", "error"))
    def RequestConfirmation(self, device, passkey, reply, error):
        self.ask("confirm", device, reply, error, passkey=f"{int(passkey):06d}")

    @dbus.service.method("org.bluez.Agent1", in_signature="o", out_signature="", async_callbacks=("reply", "error"))
    def RequestAuthorization(self, device, reply, error):
        self.ask("authorize", device, reply, error)

    @dbus.service.method("org.bluez.Agent1", in_signature="os", out_signature="", async_callbacks=("reply", "error"))
    def AuthorizeService(self, device, uuid, reply, error):
        self.ask("authorize-service", device, reply, error, uuid=str(uuid))

    @dbus.service.method("org.bluez.Agent1", in_signature="", out_signature="")
    def Cancel(self):
        for reply, error, _ in pending.values():
            error(Canceled("Canceled"))
        pending.clear()
        emit({"id": 0, "type": "cancel"})


def on_stdin(source, _cond):
    line = source.readline()
    if not line:
        GLib.MainLoop().quit()
        sys.exit(0)
    try:
        msg = json.loads(line)
        reply, error, kind = pending.pop(msg["id"])
    except (ValueError, KeyError):
        return True
    if not msg.get("ok"):
        error(Rejected("Rejected by user"))
    elif kind == "pin-request":
        reply(dbus.String(msg.get("value", "")))
    elif kind == "passkey-request":
        try:
            reply(dbus.UInt32(int(msg.get("value", ""))))
        except ValueError:
            error(Rejected("Invalid passkey"))
    else:
        reply()
    return True


def main():
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SystemBus()
    Agent(bus)
    manager = dbus.Interface(bus.get_object("org.bluez", "/org/bluez"), "org.bluez.AgentManager1")
    try:
        manager.RegisterAgent(AGENT_PATH, CAPABILITY)
        manager.RequestDefaultAgent(AGENT_PATH)
    except dbus.DBusException as e:
        emit({"id": 0, "type": "error", "message": str(e)})
        sys.exit(1)
    emit({"id": 0, "type": "ready"})
    GLib.io_add_watch(sys.stdin, GLib.IO_IN | GLib.IO_HUP, on_stdin)
    GLib.MainLoop().run()


if __name__ == "__main__":
    main()
