pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.components
import qs.services

// Ethernet adapters (shown when there's more than one): click one to
// connect or disconnect it; the one carrying traffic is marked.
Rectangle {
    id: root

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + 16
    radius: Config.radius.medium
    color: Colors.layer

    ColumnLayout {
        id: col

        anchors.fill: parent
        anchors.margins: 8
        spacing: 2

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 8

            StyledText {
                Layout.fillWidth: true
                text: "Ethernet adapters"
                font.weight: Font.Medium
                color: Colors.m3onSurfaceVariant
            }
            IconButton {
                size: 30
                icon: "settings"
                tooltip: "Network settings"
                onClicked: {
                    UiState.closePanel();
                    Quickshell.execDetached(Config.commands.networkEditor);
                }
            }
        }

        Repeater {
            model: Net.ethernetDevices

            delegate: Rectangle {
                id: entry

                required property var modelData
                readonly property bool on: modelData.connected
                readonly property bool usable: on || modelData.hasLink
                readonly property bool inUse: modelData === Net.primary

                Layout.fillWidth: true
                implicitHeight: 44
                radius: Config.radius.small + 4
                color: on ? Colors.m3secondaryContainer : "transparent"

                StateLayer {
                    disabled: !entry.usable
                    tooltip: entry.on ? "Disconnect " + Net.deviceLabel(entry.modelData) : entry.usable ? "Connect " + Net.deviceLabel(entry.modelData) : "No cable plugged in"
                    onClicked: Net.setDeviceConnected(entry.modelData, !entry.on)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: Config.gap.medium

                    MaterialIcon {
                        text: "lan"
                        fill: entry.on ? 1 : 0
                        color: entry.on ? Colors.m3onSecondaryContainer : Colors.m3onSurfaceVariant
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            Layout.fillWidth: true
                            text: Net.deviceLabel(entry.modelData)
                            color: entry.on ? Colors.m3onSecondaryContainer : Colors.m3onSurface
                        }
                        StyledText {
                            Layout.fillWidth: true
                            // The interface only when the title is a profile name.
                            text: [Net.deviceLabel(entry.modelData) !== entry.modelData.name ? entry.modelData.name : "", Net.deviceStatus(entry.modelData), entry.inUse ? "in use" : ""].filter(x => x).join("  ·  ")
                            font.pixelSize: Config.font.small
                            color: entry.on ? Colors.alpha(Colors.m3onSecondaryContainer, 0.8) : Colors.m3onSurfaceVariant
                        }
                    }
                }
            }
        }
    }
}
