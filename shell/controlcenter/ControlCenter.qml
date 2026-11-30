import QtQuick
import QtQuick.Layouts
import qs

// Control center content; hosted by popout/Popout.qml. Scrolls when taller
// than the screen (e.g. with long device lists expanded).
Flickable {
    implicitWidth: 400
    implicitHeight: content.implicitHeight
    contentHeight: content.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    ColumnLayout {
        id: content

        width: parent.width
        spacing: Config.gap.large

        Header {}
        BatteryCard {}
        QuickToggles {}
        Sliders {}
        NotificationList {}
    }
}
