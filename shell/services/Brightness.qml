pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Screen and keyboard brightness.
//
// Per-output screen brightness comes from lumen (github:GarrettGR/lumen)
// when it's configured (Config.commands.lumen) and running: it drives each
// output by whatever that output supports (backlight, DDC/CI, or the
// compositor's colour matrix). `lumen watch` streams its outputs as JSON
// lines; writes go through `lumen -o NAME set PCT`. Use ScreenBrightness for
// one screen's view of this; it falls back to the sysfs backlight below
// (the same level on every screen) when lumen isn't there.
Singleton {
    id: root

    readonly property BacklightDevice screen: BacklightDevice {
        glob: "/sys/class/backlight/*"
    }
    readonly property BacklightDevice keyboard: BacklightDevice {
        glob: "/sys/class/leds/*kbd_backlight*"
    }

    readonly property string lumenCommand: Config.commands.lumen ?? ""
    property bool lumenRunning: false
    // Output name → { name, description, method, level (0..1) }.
    property var outputs: ({})

    // A lumen output's level changed (from anywhere but this shell's own
    // controls, which already show it).
    signal outputChanged(string name)

    function setLevel(name: string, v: real) {
        const o = outputs[name];
        if (!o)
            return;
        const level = Math.max(0, Math.min(1, v));
        // Optimistic, so sliders don't jump back while lumen catches up;
        // the next `watch` line carries the real (clamped) value.
        const next = Object.assign({}, outputs);
        next[name] = Object.assign({}, o, {
            level: level
        });
        outputs = next;
        Quickshell.execDetached([lumenCommand, "-o", name, "set", (level * 100).toFixed(1)]);
    }

    function apply(msg) {
        const prev = outputs;
        const next = {};
        for (const o of msg.outputs ?? [])
            next[o.name] = o;
        outputs = next;
        lumenRunning = msg.running === true;
        for (const name in next) {
            if (prev[name] && Math.abs(prev[name].level - next[name].level) > 0.001)
                outputChanged(name);
        }
    }

    // Started by hand rather than bound: at startup the command is still the
    // built-in default ("") until settings.json loads, and a failed start
    // never retries by itself. The watchdog covers `watch` exiting or failing
    // to start (lumen not installed yet, the bus going away); `watch` itself
    // outlives daemon restarts.
    onLumenCommandChanged: {
        if (watch.running)
            watch.running = false; // the watchdog starts the new command
        else
            startWatch();
    }
    Component.onCompleted: startWatch()

    function startWatch() {
        if (lumenCommand === "" || watch.running)
            return;
        watch.command = [lumenCommand, "watch"];
        watch.running = true;
    }

    Process {
        id: watch

        stdout: SplitParser {
            onRead: line => {
                try {
                    root.apply(JSON.parse(line));
                } catch (e) {
                    console.warn("lumen watch:", e);
                }
            }
        }
        onRunningChanged: {
            if (!running)
                root.lumenRunning = false;
        }
    }

    Timer {
        running: root.lumenCommand !== ""
        interval: 5000
        repeat: true
        onTriggered: root.startWatch()
    }
}
