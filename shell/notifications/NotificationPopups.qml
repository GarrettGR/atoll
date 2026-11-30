pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// Toasts in the top-right, under the bar. Each slides in, times out (paused
// while hovered) and drops back into the control center history; critical
// notifications stay until dismissed. Hidden while the control center is
// open, since it shows the same list.
PanelWindow {
    id: win

    anchors {
        top: true
        right: true
    }
    margins {
        top: Config.gap.medium
        right: Config.gap.edge
    }
    implicitWidth: 380
    implicitHeight: Math.max(1, col.implicitHeight)
    color: "transparent"
    visible: Notifs.popups.length > 0 && !UiState.controlCenterOpen
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.namespace: "quickshell-notifications"
    WlrLayershell.layer: WlrLayer.Overlay

    ColumnLayout {
        id: col

        width: parent.width
        spacing: Config.gap.medium

        Repeater {
            model: Notifs.popups

            delegate: NotificationCard {
                id: card

                required property Notification modelData

                Layout.fillWidth: true
                notification: modelData
                color: Colors.alpha(modelData.urgency === NotificationUrgency.Critical ? Colors.m3errorContainer : Colors.m3surfaceContainer, Config.panelOpacity)
                border.color: Colors.alpha(Colors.m3outlineVariant, 0.5)
                border.width: 1

                // Slide in from the right.
                transform: Translate {
                    id: slide

                    x: 400
                }
                Component.onCompleted: enter.start()

                Anim {
                    id: enter

                    target: slide
                    property: "x"
                    to: 0
                    duration: Config.anim.slow
                    easing.bezierCurve: Config.anim.emphasized
                }

                Timer {
                    // expireTimeout is the raw D-Bus value in milliseconds
                    // (Quickshell's docs say seconds, but the server passes
                    // it through unconverted); <= 0 means "server default".
                    interval: card.modelData.expireTimeout > 0 ? card.modelData.expireTimeout : 5000
                    running: card.modelData.urgency !== NotificationUrgency.Critical && !card.hovered
                    onTriggered: Notifs.removePopup(card.modelData)
                }
            }
        }
    }
}
