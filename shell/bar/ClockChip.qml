import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.components

// Time on a tonal chip, date beside it. Click opens the calendar.
// `compact` (set by the bar when space is short) drops the date; it's still
// in the tooltip.
Rectangle {
    id: root

    required property string screenName
    property bool compact: false
    readonly property bool open: UiState.panel === "calendar" && UiState.panelScreen === screenName

    // Full width and what compacting saves. Not the animated widths, so the
    // bar can decide when to compact without feeding back into it.
    readonly property real dateWidth: dateReveal.fullSize
    readonly property real fullWidth: time.implicitWidth + dateWidth + 20

    implicitWidth: row.implicitWidth + 20
    // Same height as the other chips in the island (the ring size).
    implicitHeight: Config.icon.large
    radius: height / 2
    color: open ? Colors.m3primary : Colors.m3primaryContainer

    Behavior on color {
        CAnim {}
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    RowLayout {
        id: row

        anchors.centerIn: parent
        spacing: 0

        StyledText {
            id: time

            text: Qt.formatDateTime(clock.date, Config.timeFormat)
            font.weight: Font.DemiBold
            color: root.open ? Colors.m3onPrimary : Colors.m3onPrimaryContainer
        }
        Reveal {
            id: dateReveal

            shown: !root.compact
            leading: Config.gap.medium

            StyledText {
                text: Qt.formatDateTime(clock.date, "ddd d")
                color: Colors.alpha(root.open ? Colors.m3onPrimary : Colors.m3onPrimaryContainer, 0.75)
            }
        }
    }

    StateLayer {
        color: Colors.m3onPrimaryContainer
        tooltip: root.open ? "" : Qt.formatDateTime(clock.date, "dddd, MMMM d, yyyy") + "\nClick for calendar"
        onClicked: UiState.togglePanel("calendar", root.screenName)
    }
}
