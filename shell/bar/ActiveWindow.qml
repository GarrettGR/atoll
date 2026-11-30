import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs
import qs.components

// App icon + title of the focused window, via wlr-foreign-toplevel
// (ToplevelManager), which niri and sway also implement.
RowLayout {
    id: root

    readonly property var toplevel: ToplevelManager.activeToplevel
    readonly property var entry: toplevel ? DesktopEntries.heuristicLookup(toplevel.appId) : null

    spacing: Config.gap.medium
    // Shown by the Reveal around it in Bar.qml.
    readonly property bool active: toplevel !== null && toplevel.title !== ""

    IconImage {
        Layout.preferredWidth: Config.icon.body
        Layout.preferredHeight: Config.icon.body
        readonly property string iconName: root.entry?.icon || root.toplevel?.appId || ""
        source: iconName ? Quickshell.iconPath(iconName, "application-x-executable") : ""
        visible: iconName !== ""
        asynchronous: true
    }

    StyledText {
        Layout.fillWidth: true
        Layout.rightMargin: Config.gap.small
        text: root.toplevel?.title ?? ""

        // Full title (the bar may elide it) and the app it belongs to.
        Tooltip {
            text: root.toplevel ? root.toplevel.title + "\n" + (root.entry?.name || root.toplevel.appId) : ""
        }
        color: Colors.m3onSurfaceVariant
    }
}
