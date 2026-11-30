pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs
import qs.components

// Who's logged in (avatar, user, host) on the left; session actions pushed
// to the right. Destructive actions (log out, restart, power off) need a
// second click within 3 s; the prompt replaces the host line meanwhile.
// The time and date live in the calendar drop-down.
RowLayout {
    id: root

    property string pending: ""

    function run(action: string, destructive: bool) {
        if (destructive && pending !== action) {
            pending = action;
            confirmTimer.restart();
            return;
        }
        pending = "";
        UiState.closePanel();
        Quickshell.execDetached(Config.commands[action]);
    }

    Layout.fillWidth: true
    spacing: Config.gap.medium

    readonly property string user: Quickshell.env("USER") ?? ""

    FileView {
        id: hostname

        path: "/etc/hostname"
    }
    // Probed first so a missing ~/.face doesn't log an error on every open.
    property bool hasFace: false
    readonly property string facePath: Quickshell.env("HOME") + "/.face"

    FileView {
        path: root.facePath
        printErrors: false
        watchChanges: true
        onLoaded: root.hasFace = true
        onLoadFailed: root.hasFace = false
        onFileChanged: reload()
    }

    Timer {
        id: confirmTimer

        interval: 3000
        onTriggered: root.pending = ""
    }

    // ~/.face if there is one (the freedesktop avatar), else an initial.
    ClippingRectangle {
        Layout.preferredWidth: 40
        Layout.preferredHeight: 40
        radius: width / 2
        color: Colors.m3primaryContainer

        StyledText {
            anchors.centerIn: parent
            visible: face.status !== Image.Ready
            text: root.user.charAt(0).toUpperCase()
            font.pixelSize: Config.font.title
            font.weight: Font.Medium
            color: Colors.m3onPrimaryContainer
        }
        Image {
            id: face

            anchors.fill: parent
            source: root.hasFace ? "file://" + root.facePath : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(80, 80)
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 0

        StyledText {
            Layout.fillWidth: true
            text: root.user
            font.pixelSize: Config.font.title
            font.weight: Font.Medium
        }
        StyledText {
            Layout.fillWidth: true
            text: root.pending ? "Click again to confirm" : hostname.text().trim()
            color: root.pending ? Colors.m3error : Colors.m3onSurfaceVariant
        }
    }

    Repeater {
        model: [
            {
                action: "lock",
                label: "Lock",
                icon: "lock",
                destructive: false
            },
            {
                action: "suspend",
                label: "Suspend",
                icon: "bedtime",
                destructive: false
            },
            {
                action: "logout",
                label: "Log out",
                icon: "logout",
                destructive: true
            },
            {
                action: "reboot",
                label: "Restart",
                icon: "restart_alt",
                destructive: true
            },
            {
                action: "poweroff",
                label: "Power off",
                icon: "power_settings_new",
                destructive: true
            }
        ]

        delegate: IconButton {
            required property var modelData

            icon: modelData.icon
            tooltip: root.pending === modelData.action ? "Click again to " + modelData.label.toLowerCase() : modelData.label
            size: 34
            baseColor: Colors.layerHigh
            toggled: root.pending === modelData.action
            toggledColor: Colors.m3error
            toggledIconColor: Colors.m3onError
            onClicked: root.run(modelData.action, modelData.destructive)
        }
    }
}
