import QtQuick
import qs.services

// One screen's brightness: from lumen when it's running (see Brightness),
// otherwise the sysfs backlight, shared by every screen as before.
QtObject {
    id: root

    required property string screenName

    readonly property var entry: Brightness.outputs[screenName] ?? null
    readonly property bool viaLumen: Brightness.lumenRunning && entry !== null && entry.method !== "none"
    readonly property bool viaSysfs: !Brightness.lumenRunning && Brightness.screen.available
    readonly property bool available: viaLumen || viaSysfs
    readonly property real level: viaLumen ? entry.level : Brightness.screen.level
    // "backlight", "ddc", "ctm", "gamma" or "none".
    readonly property string method: viaLumen ? entry.method : viaSysfs ? "backlight" : "none"
    // Pixel values are scaled rather than the backlight dimmed.
    readonly property bool software: method === "ctm" || method === "gamma"

    function set(v: real) {
        if (viaLumen)
            Brightness.setLevel(screenName, v);
        else if (viaSysfs)
            Brightness.screen.set(v);
    }
}
