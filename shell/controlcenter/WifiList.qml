pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import qs
import qs.components
import qs.services

// Visible Wi-Fi networks. Known/open networks connect on click; secured
// unknown ones expand a password field. Scans only while shown.
Rectangle {
    id: root

    property string passwordFor: ""

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + 16
    radius: Config.radius.medium
    color: Colors.layer

    onVisibleChanged: {
        Net.setScanning(visible);
        passwordFor = "";
    }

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
                text: Net.wifiEnabled ? "Networks" : "Wi-Fi is off"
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
            model: Net.wifiEnabled ? Net.networks.slice(0, 8) : []

            delegate: ColumnLayout {
                id: entry

                required property var modelData
                readonly property bool secured: modelData.security !== WifiSecurityType.Open && modelData.security !== WifiSecurityType.Unknown

                Layout.fillWidth: true
                spacing: 4

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 40
                    radius: Config.radius.small + 4
                    color: entry.modelData.connected ? Colors.m3secondaryContainer : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: Config.gap.medium

                        MaterialIcon {
                            text: Net.signalIcon(entry.modelData.signalStrength)
                            fill: 1
                            color: entry.modelData.connected ? Colors.m3onSecondaryContainer : Colors.m3onSurfaceVariant
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: entry.modelData.name
                            color: entry.modelData.connected ? Colors.m3onSecondaryContainer : Colors.m3onSurface
                        }
                        MaterialIcon {
                            visible: entry.secured
                            text: "lock"
                            size: Config.icon.small
                            color: Colors.m3onSurfaceVariant
                        }
                        BusyIndicator {
                            visible: entry.modelData.stateChanging
                            running: visible
                            implicitWidth: 18
                            implicitHeight: 18
                        }
                    }

                    StateLayer {
                        tooltip: {
                            const n = entry.modelData;
                            const sig = `Signal ${Math.round(n.signalStrength * 100)}%` + (entry.secured ? " · secured" : " · open");
                            return (n.connected ? "Click to disconnect" : n.known || !entry.secured ? "Click to connect" : "Click to enter the password") + "\n" + sig;
                        }
                        onClicked: {
                            const n = entry.modelData;
                            if (n.connected)
                                n.disconnect();
                            else if (n.known || !entry.secured)
                                n.connect();
                            else
                                root.passwordFor = root.passwordFor === n.name ? "" : n.name;
                        }
                    }
                }

                // Password prompt for a secured network we have no profile for.
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 10
                    Layout.rightMargin: 4
                    visible: root.passwordFor === entry.modelData.name

                    TextField {
                        id: psk

                        Layout.fillWidth: true
                        placeholderText: "Password"
                        echoMode: TextInput.Password
                        color: Colors.m3onSurface
                        placeholderTextColor: Colors.m3onSurfaceVariant
                        font.family: Config.fontSans
                        background: Rectangle {
                            radius: Config.radius.small
                            color: Colors.layerHighest
                            border.color: psk.activeFocus ? Colors.m3primary : "transparent"
                        }
                        onVisibleChanged: if (visible) forceActiveFocus()
                        onAccepted: {
                            entry.modelData.connectWithPsk(text);
                            text = "";
                            root.passwordFor = "";
                        }
                    }
                    IconButton {
                        size: 34
                        icon: "arrow_forward"
                        tooltip: "Connect"
                        toggled: true
                        onClicked: psk.accepted()
                    }
                }
            }
        }
    }
}
