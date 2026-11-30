pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs
import qs.components
import qs.services

// NetworkManager VPN / WireGuard profiles; click to connect or disconnect.
// Sign-in dialogs (SAML/Duo) come from nm-applet as before.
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
                text: Vpn.available ? "VPN connections" : "No VPN profiles"
                font.weight: Font.Medium
                color: Colors.m3onSurfaceVariant
            }
            IconButton {
                size: 30
                icon: "settings"
                tooltip: "Edit VPN profiles"
                onClicked: {
                    UiState.closePanel();
                    Quickshell.execDetached(Config.commands.networkEditor);
                }
            }
        }

        Repeater {
            model: Vpn.connections

            delegate: Rectangle {
                id: entry

                required property var modelData
                readonly property bool on: modelData.state === "activated"
                readonly property bool busy: modelData.state === "activating" || modelData.state === "deactivating" || Vpn.pendingUuid === modelData.uuid

                Layout.fillWidth: true
                implicitHeight: 44
                radius: Config.radius.small + 4
                color: on ? Colors.m3secondaryContainer : "transparent"

                StateLayer {
                    tooltip: entry.on || entry.modelData.state === "activating" ? "Disconnect " + entry.modelData.name : "Connect " + entry.modelData.name + "\nSign-in opens in a separate window"
                    onClicked: Vpn.toggle(entry.modelData)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: Config.gap.medium

                    MaterialIcon {
                        text: entry.on ? "vpn_lock" : "vpn_key"
                        fill: entry.on ? 1 : 0
                        color: entry.on ? Colors.m3onSecondaryContainer : Colors.m3onSurfaceVariant
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            Layout.fillWidth: true
                            text: entry.modelData.name
                            color: entry.on ? Colors.m3onSecondaryContainer : Colors.m3onSurface
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: entry.modelData.state === "activating" ? "Waiting for sign-in…" : entry.modelData.state === "deactivating" ? "Disconnecting…" : entry.on ? "Connected" : entry.modelData.type === "wireguard" ? "WireGuard" : "VPN"
                            font.pixelSize: Config.font.small
                            color: entry.on ? Colors.alpha(Colors.m3onSecondaryContainer, 0.75) : Colors.m3onSurfaceVariant
                        }
                    }
                    BusyIndicator {
                        visible: entry.busy
                        running: visible
                        implicitWidth: 18
                        implicitHeight: 18
                    }
                }
            }
        }

        // Last failure, e.g. the sign-in was cancelled ("no secrets").
        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            Layout.topMargin: 4
            visible: Vpn.lastError !== ""
            text: Vpn.lastError
            wrapMode: Text.Wrap
            maximumLineCount: 3
            font.pixelSize: Config.font.small
            color: Colors.m3error
        }
    }
}
