pragma Singleton

import QtQuick
import Quickshell

Singleton {
    readonly property BacklightDevice screen: BacklightDevice {
        glob: "/sys/class/backlight/*"
    }
    readonly property BacklightDevice keyboard: BacklightDevice {
        glob: "/sys/class/leds/*kbd_backlight*"
    }
}
