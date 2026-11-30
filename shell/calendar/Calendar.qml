pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs
import qs.components

// Month calendar: big date header, month navigation (buttons, scroll, or
// click the title to jump back to today), ISO week numbers, today in a
// primary circle. Uses the locale's first day of week.
ColumnLayout {
    id: root

    property int month: clock.date.getMonth()
    property int year: clock.date.getFullYear()
    readonly property bool showingToday: month === clock.date.getMonth() && year === clock.date.getFullYear()

    function shift(delta: int) {
        const d = new Date(year, month + delta, 1);
        month = d.getMonth();
        year = d.getFullYear();
    }
    function resetToToday() {
        month = clock.date.getMonth();
        year = clock.date.getFullYear();
    }
    // ISO-8601 week number (Monday-based, week with Jan 4th is week 1).
    function isoWeek(date: date): int {
        const d = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
        const day = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - day);
        const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil(((d - yearStart) / 86400000 + 1) / 7);
    }
    function dayOfYear(date: date): int {
        return Math.round((new Date(date.getFullYear(), date.getMonth(), date.getDate()) - new Date(date.getFullYear(), 0, 1)) / 86400000) + 1;
    }

    spacing: Config.gap.large

    // Return to the current month each time the panel opens.
    onVisibleChanged: if (visible) resetToToday()

    SystemClock {
        id: clock

        // Seconds for the big clock, ticking only while the calendar shows
        // (it stays loaded when hidden).
        enabled: root.visible
        precision: SystemClock.Seconds
    }

    // Header: weekday + full date (week/day-of-year underneath), time on
    // the right.
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        Layout.rightMargin: 4

        ColumnLayout {
            spacing: 0

            StyledText {
                text: Qt.formatDateTime(clock.date, "dddd")
                font.pixelSize: Config.font.headline + 6
                font.weight: Font.Medium
                color: Colors.m3primary
            }
            StyledText {
                text: Qt.formatDateTime(clock.date, "MMMM d, yyyy")
                font.pixelSize: Config.font.title
            }
            StyledText {
                Layout.topMargin: 2
                text: "Week " + root.isoWeek(clock.date) + "  ·  Day " + root.dayOfYear(clock.date)
                font.pixelSize: Config.font.small
                color: Colors.m3onSurfaceVariant
            }
        }

        Item {
            Layout.fillWidth: true
        }
        StyledText {
            Layout.alignment: Qt.AlignTop
            text: Qt.formatDateTime(clock.date, Config.timeFormatSeconds)
            font.pixelSize: Config.font.headline + 18
            font.weight: Font.Light
            font.features: ({
                    tnum: 1
                })
        }
    }

    Rectangle {
        // MonthGrid reports a tiny implicit size, so the panel width is set
        // here; the ColumnLayout derives its own implicitWidth from it.
        Layout.preferredWidth: 340
        Layout.fillWidth: true
        implicitHeight: grid.implicitHeight + 24
        radius: Config.radius.medium + 4
        color: Colors.layer

        ColumnLayout {
            id: grid

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 6

            // Month navigation.
            RowLayout {
                Layout.fillWidth: true

                Rectangle {
                    implicitWidth: monthLabel.implicitWidth + 20
                    implicitHeight: 32
                    radius: height / 2
                    color: "transparent"

                    StyledText {
                        id: monthLabel

                        anchors.centerIn: parent
                        text: Qt.locale().standaloneMonthName(root.month) + " " + root.year
                        font.pixelSize: Config.font.title
                        font.weight: Font.Medium
                    }
                    StateLayer {
                        disabled: root.showingToday
                        tooltip: "Back to this month"
                        onClicked: root.resetToToday()
                    }
                }
                Item {
                    Layout.fillWidth: true
                }
                IconButton {
                    size: 32
                    icon: "today"
                    tooltip: "Back to this month"
                    visible: !root.showingToday
                    onClicked: root.resetToToday()
                }
                IconButton {
                    size: 32
                    icon: "chevron_left"
                    tooltip: "Previous month (or scroll)"
                    onClicked: root.shift(-1)
                }
                IconButton {
                    size: 32
                    icon: "chevron_right"
                    tooltip: "Next month (or scroll)"
                    onClicked: root.shift(1)
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 4
                rowSpacing: 4

                Item {
                    implicitWidth: 1
                }
                DayOfWeekRow {
                    Layout.fillWidth: true
                    locale: monthGrid.locale
                    delegate: StyledText {
                        required property string shortName

                        text: shortName.slice(0, 2)
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Config.font.small
                        font.weight: Font.Medium
                        color: Colors.m3onSurfaceVariant
                    }
                }

                WeekNumberColumn {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 26
                    month: root.month
                    year: root.year
                    locale: monthGrid.locale
                    delegate: StyledText {
                        required property int weekNumber

                        text: weekNumber
                        elide: Text.ElideNone
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Config.font.small - 1
                        color: Colors.m3outline
                    }
                }

                MonthGrid {
                    id: monthGrid

                    Layout.fillWidth: true
                    month: root.month
                    year: root.year
                    locale: Qt.locale()
                    spacing: 2

                    delegate: Item {
                        id: cell

                        required property var model
                        readonly property bool inMonth: model.month === root.month
                        readonly property bool isToday: model.today

                        implicitWidth: 36
                        implicitHeight: 36

                        Rectangle {
                            anchors.centerIn: parent
                            width: 34
                            height: 34
                            radius: 17
                            color: cell.isToday ? Colors.m3primary : "transparent"
                        }
                        StyledText {
                            anchors.centerIn: parent
                            text: cell.model.day
                            font.weight: cell.isToday ? Font.DemiBold : Font.Normal
                            color: cell.isToday ? Colors.m3onPrimary : cell.inMonth ? Colors.m3onSurface : Colors.alpha(Colors.m3onSurfaceVariant, 0.45)
                        }
                    }

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: event => root.shift(event.angleDelta.y > 0 ? -1 : 1)
                    }
                }
            }
        }
    }
}
