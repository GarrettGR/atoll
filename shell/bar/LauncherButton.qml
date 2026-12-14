import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.components

// App launcher button at the start of the bar. It runs the command from
// `programs.atoll.launcher`, and the bar hides it when none is set.
Item {
    id: root

    // Row height, passed in by the island.
    required property real size

    Layout.alignment: Qt.AlignVCenter
    implicitWidth: size
    implicitHeight: size

    MaterialIcon {
        anchors.centerIn: parent
        text: "apps"
        color: Colors.m3onSurfaceVariant
    }

    StateLayer {
        radius: width / 2
        color: Colors.m3onSurfaceVariant
        tooltip: "Applications"
        onClicked: Quickshell.execDetached(Config.commands.launcher)
    }
}
