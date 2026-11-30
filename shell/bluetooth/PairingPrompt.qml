pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// Bluetooth pairing dialog, shown whenever the agent needs the user:
// confirm a code, type a PIN, or read a passkey to type on a keyboard.
// It's its own surface (not part of the control center) because BlueZ can
// ask at any time, e.g. when a device initiates pairing.
PanelWindow {
    id: win

    readonly property var req: BtAgent.request
    readonly property string type: req?.type ?? ""
    readonly property bool needsInput: type === "pin-request" || type === "passkey-request"
    readonly property bool displayOnly: type.startsWith("display")

    anchors.top: true
    anchors.right: true
    margins.top: Config.gap.medium
    margins.right: Config.gap.edge
    implicitWidth: 380
    implicitHeight: card.implicitHeight
    color: "transparent"
    visible: req !== null
    WlrLayershell.namespace: "quickshell-bt-pairing"
    WlrLayershell.layer: WlrLayer.Overlay
    // Exclusive while typing a PIN so keystrokes land here.
    WlrLayershell.keyboardFocus: needsInput ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

    onReqChanged: input.text = ""

    Rectangle {
        id: card

        width: parent.width
        implicitHeight: col.implicitHeight + 40
        radius: Config.radius.large
        color: Colors.alpha(Colors.m3surfaceContainerHigh, Config.panelOpacity)
        border.color: Colors.alpha(Colors.m3outlineVariant, 0.5)
        border.width: 1

        ColumnLayout {
            id: col

            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            RowLayout {
                spacing: 12

                Rectangle {
                    implicitWidth: 40
                    implicitHeight: 40
                    radius: 20
                    color: Colors.m3secondaryContainer

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "bluetooth"
                        fill: 1
                        color: Colors.m3onSecondaryContainer
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: win.type.startsWith("authorize") ? "Allow connection?" : "Pair with " + (win.req?.device ?? "device")
                        font.pixelSize: Config.font.title
                        font.weight: Font.Medium
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: win.req?.address ?? ""
                        font.pixelSize: Config.font.small
                        color: Colors.m3onSurfaceVariant
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Colors.m3onSurfaceVariant
                text: ({
                        "confirm": "Make sure this code is shown on " + win.req?.device + ".",
                        "display-passkey": "Type this code on " + win.req?.device + ", then press Enter.",
                        "display-pin": "Enter this PIN on " + win.req?.device + ".",
                        "pin-request": "Enter the PIN for " + win.req?.device + " (often 0000 or 1234).",
                        "passkey-request": "Enter the 6-digit passkey shown on " + win.req?.device + ".",
                        "authorize": win.req?.device + " wants to pair with this computer.",
                        "authorize-service": win.req?.device + " wants to use a service on this computer."
                    })[win.type] ?? ""
            }

            // The code, digit by digit; for display-passkey the digits
            // already typed on the keyboard light up.
            Row {
                Layout.alignment: Qt.AlignHCenter
                visible: (win.req?.passkey ?? "") !== ""
                spacing: 6

                Repeater {
                    model: (win.req?.passkey ?? "").split("")

                    delegate: Rectangle {
                        id: digit

                        required property string modelData
                        required property int index
                        readonly property bool typed: win.type === "display-passkey" && index < (win.req?.entered ?? 0)

                        width: 38
                        height: 48
                        radius: Config.radius.small
                        color: typed ? Colors.m3primary : Colors.layerHighest

                        Behavior on color {
                            CAnim {}
                        }

                        StyledText {
                            anchors.centerIn: parent
                            text: digit.modelData
                            font.family: Config.fontMono
                            font.pixelSize: Config.font.headline
                            color: digit.typed ? Colors.m3onPrimary : Colors.m3onSurface
                        }
                    }
                }
            }

            TextField {
                id: input

                Layout.fillWidth: true
                visible: win.needsInput
                placeholderText: win.type === "passkey-request" ? "000000" : "PIN"
                inputMethodHints: win.type === "passkey-request" ? Qt.ImhDigitsOnly : Qt.ImhNone
                maximumLength: win.type === "passkey-request" ? 6 : 16
                color: Colors.m3onSurface
                placeholderTextColor: Colors.m3onSurfaceVariant
                font.family: Config.fontMono
                font.pixelSize: Config.font.title
                horizontalAlignment: TextInput.AlignHCenter
                background: Rectangle {
                    radius: Config.radius.small
                    color: Colors.layerHighest
                    border.color: input.activeFocus ? Colors.m3primary : "transparent"
                }
                onVisibleChanged: if (visible) forceActiveFocus()
                onAccepted: if (text !== "") BtAgent.accept(text)
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Item {
                    Layout.fillWidth: true
                }
                PromptButton {
                    label: win.displayOnly ? "Cancel" : win.type.startsWith("authorize") ? "Deny" : "Cancel"
                    tooltip: win.displayOnly ? "Cancel pairing" : win.type.startsWith("authorize") ? "Refuse this device" : "Don't pair"
                    onClicked: BtAgent.reject()
                }
                PromptButton {
                    visible: !win.displayOnly
                    primary: true
                    label: win.type.startsWith("authorize") ? "Allow" : "Pair"
                    tooltip: win.type === "confirm" ? "The code matches; pair" : win.type.startsWith("authorize") ? "Allow this device" : "Send the code and pair"
                    onClicked: BtAgent.accept(input.text)
                }
            }
        }
    }

    component PromptButton: Rectangle {
        id: btn

        property string label
        property string tooltip: ""
        property bool primary: false

        signal clicked

        implicitWidth: lbl.implicitWidth + 32
        implicitHeight: 38
        radius: height / 2
        color: primary ? Colors.m3primary : "transparent"
        border.color: primary ? "transparent" : Colors.m3outline
        border.width: 1

        StyledText {
            id: lbl

            anchors.centerIn: parent
            text: btn.label
            font.weight: Font.Medium
            color: btn.primary ? Colors.m3onPrimary : Colors.m3primary
        }
        StateLayer {
            color: btn.primary ? Colors.m3onPrimary : Colors.m3primary
            tooltip: btn.tooltip
            onClicked: btn.clicked()
        }
    }
}
