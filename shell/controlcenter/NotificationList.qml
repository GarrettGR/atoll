pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs
import qs.components
import qs.notifications
import qs.services

// Notification history (everything not yet dismissed), newest first.
ColumnLayout {
    Layout.fillWidth: true
    spacing: Config.gap.medium

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 4

        StyledText {
            Layout.fillWidth: true
            text: "Notifications"
            font.pixelSize: Config.font.title
            font.weight: Font.Medium
        }
        Rectangle {
            visible: Notifs.history.length > 0
            implicitWidth: clearLabel.implicitWidth + 24
            implicitHeight: 30
            radius: height / 2
            color: Colors.layerHigh

            StyledText {
                id: clearLabel

                anchors.centerIn: parent
                text: "Clear all"
                font.pixelSize: Config.font.small
                color: Colors.m3onSurfaceVariant
            }
            StateLayer {
                tooltip: "Dismiss all notifications"
                onClicked: Notifs.clearAll()
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.topMargin: 12
        Layout.bottomMargin: 12
        visible: Notifs.history.length === 0
        spacing: 4

        MaterialIcon {
            Layout.alignment: Qt.AlignHCenter
            text: UiState.dnd ? "notifications_off" : "notifications"
            size: 32
            color: Colors.m3outline
        }
        // Fills the width (a nested layout only grows as far as a child
        // that fills), so the bell and text centre in the whole card.
        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: "You're all caught up"
            color: Colors.m3outline
        }
    }

    Repeater {
        model: Notifs.history

        delegate: NotificationCard {
            required property var modelData

            Layout.fillWidth: true
            notification: modelData
            color: Colors.layer
        }
    }
}
