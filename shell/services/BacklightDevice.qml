import QtQuick
import Quickshell
import Quickshell.Io
import qs

// One sysfs brightness device. `glob` picks the first match, e.g.
// "/sys/class/backlight/*" or "/sys/class/leds/*kbd_backlight*".
// Reads sysfs directly; writes go through brightnessctl (udev permissions).
Item {
    id: root

    required property string glob
    property string path: ""
    property int current: 0
    property int max: 0
    readonly property bool available: path !== "" && max > 0
    readonly property real level: max > 0 ? current / max : 0
    readonly property string device: path.split("/").pop()

    // Emitted when brightness changes from anywhere (keys, other tools).
    signal changed

    function set(v: real) {
        const pct = Math.round(Math.max(0.01, Math.min(1, v)) * 100);
        current = Math.round(pct / 100 * max); // optimistic
        Quickshell.execDetached([Config.commands.brightnessctl, "-d", device, "set", pct + "%"]);
    }

    Process {
        running: true
        command: ["sh", "-c", `for p in ${root.glob}; do [ -e "$p/brightness" ] && echo "$p" && break; done`]
        stdout: StdioCollector {
            onStreamFinished: root.path = text.trim()
        }
    }

    FileView {
        path: root.path ? root.path + "/max_brightness" : ""
        onLoaded: root.max = parseInt(text())
    }

    FileView {
        id: cur

        path: root.path ? root.path + "/brightness" : ""
        onLoaded: {
            const v = parseInt(text());
            if (v !== root.current) {
                root.current = v;
                root.changed();
            }
        }
    }

    // sysfs attributes don't emit inotify events, so poll. Reading a few
    // bytes 4×/s is negligible and keeps the OSD responsive to the
    // brightness keys without coupling the keybinds to the shell.
    Timer {
        running: root.available
        interval: 250
        repeat: true
        onTriggered: cur.reload()
    }
}
