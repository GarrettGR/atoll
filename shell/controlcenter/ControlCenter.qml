import QtQuick
import QtQuick.Layouts
import qs

// Control center content; hosted by popout/Popout.qml, which caps its
// height at the screen's. The controls sit above the notifications, and the
// two scroll separately: scrolling over the notifications moves only them.
//
// When everything doesn't fit, the notification list gives up height first,
// down to `notificationsMinimum`; only past that do the controls shrink and
// scroll too (e.g. with long device lists expanded on a short screen).
Item {
    id: root

    // Notification list height kept visible before the controls give way:
    // its header plus about two cards.
    readonly property real notificationsMinimum: Math.min(notifications.implicitHeight, notifications.headerHeight + 200)
    readonly property real controlsHeight: Math.max(0, Math.min(controls.contentHeight, height - Config.gap.large - notificationsMinimum))

    implicitWidth: 400
    implicitHeight: controls.contentHeight + Config.gap.large + notifications.implicitHeight

    Flickable {
        id: controls

        width: parent.width
        height: root.controlsHeight
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        ColumnLayout {
            id: column

            width: parent.width
            spacing: Config.gap.large

            Header {}
            BatteryCard {}
            QuickToggles {}
            Sliders {}
        }
    }

    NotificationList {
        id: notifications

        y: controls.height + Config.gap.large
        width: parent.width
        height: root.height - y
    }
}
