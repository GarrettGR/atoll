pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets
import qs
import qs.components

// One notification: icon/image, app · time, summary, body, actions.
// Clicking the card invokes the "default" action if the app provided one.
Rectangle {
    id: root

    required property Notification notification
    readonly property bool critical: notification?.urgency === NotificationUrgency.Critical
    readonly property var defaultAction: notification?.actions.find(a => a.identifier === "default") ?? null
    readonly property var buttons: notification?.actions.filter(a => a.identifier !== "default") ?? []
    readonly property date received: new Date()
    readonly property alias hovered: hover.containsMouse

    implicitHeight: col.implicitHeight + 24
    radius: Config.radius.medium + 4
    color: critical ? Colors.m3errorContainer : Colors.layerHigh

    Behavior on color {
        CAnim {}
    }

    StateLayer {
        id: hover

        cursorShape: root.defaultAction ? Qt.PointingHandCursor : Qt.ArrowCursor
        tooltip: root.defaultAction ? "Click to open" : ""
        onClicked: {
            if (root.defaultAction) {
                root.defaultAction.invoke();
                root.notification.dismiss();
            }
        }
    }

    ColumnLayout {
        id: col

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            // Image > app icon > generic glyph.
            ClippingRectangle {
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                radius: 20
                color: root.critical ? Colors.m3error : Colors.m3secondaryContainer

                // Theme icons arrive as image://icon/<name> URLs; the icon
                // provider "succeeds" with a checkerboard for missing names,
                // so resolve those through iconPath(…, true), which returns
                // "" when the theme has no such icon.
                Image {
                    id: img

                    readonly property string raw: root.notification?.image ?? ""
                    readonly property bool themed: raw.startsWith("image://icon/")

                    anchors.fill: parent
                    source: themed ? "" : raw
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: source != "" && status === Image.Ready
                }
                IconImage {
                    id: appIcon

                    readonly property string name: img.themed ? img.raw.slice("image://icon/".length).split("?")[0] : root.notification?.appIcon ?? ""

                    anchors.centerIn: parent
                    implicitSize: 24
                    source: name ? Quickshell.iconPath(name, true) : ""
                    visible: !img.visible && source != ""
                }
                MaterialIcon {
                    anchors.centerIn: parent
                    visible: !img.visible && !appIcon.visible
                    text: root.critical ? "priority_high" : "notifications"
                    fill: 1
                    color: root.critical ? Colors.m3onError : Colors.m3onSecondaryContainer
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        Layout.fillWidth: true
                        text: (root.notification?.appName || "Notification") + "  ·  " + Qt.formatDateTime(root.received, Config.timeFormat)
                        font.pixelSize: Config.font.small
                        color: root.critical ? Colors.m3onErrorContainer : Colors.m3onSurfaceVariant
                    }
                    IconButton {
                        size: 24
                        iconSize: Config.icon.small
                        icon: "close"
                        tooltip: "Dismiss"
                        iconColor: root.critical ? Colors.m3onErrorContainer : Colors.m3onSurfaceVariant
                        onClicked: root.notification.dismiss()
                    }
                }
                StyledText {
                    Layout.fillWidth: true
                    text: root.notification?.summary ?? ""
                    font.weight: Font.Medium
                    color: root.critical ? Colors.m3onErrorContainer : Colors.m3onSurface
                }
                StyledText {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: root.notification?.body ?? ""
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    color: root.critical ? Colors.m3onErrorContainer : Colors.m3onSurfaceVariant
                    onLinkActivated: link => Qt.openUrlExternally(link)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 52
            visible: root.buttons.length > 0
            spacing: 6

            Repeater {
                model: root.buttons

                delegate: Rectangle {
                    id: btn

                    required property NotificationAction modelData

                    Layout.fillWidth: true
                    implicitHeight: 32
                    radius: height / 2
                    color: root.critical ? Colors.m3error : Colors.m3secondaryContainer

                    StyledText {
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - 16)
                        text: btn.modelData.text
                        font.pixelSize: Config.font.small
                        font.weight: Font.Medium
                        color: root.critical ? Colors.m3onError : Colors.m3onSecondaryContainer
                    }
                    StateLayer {
                        tooltip: btn.modelData.text
                        onClicked: {
                            btn.modelData.invoke();
                            if (!root.notification.resident)
                                root.notification.dismiss();
                        }
                    }
                }
            }
        }
    }
}
