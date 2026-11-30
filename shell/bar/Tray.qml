pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs
import qs.components

// StatusNotifierItem tray. Left: activate (menu if menu-only), middle:
// secondary activate, right: menu, scroll: forwarded to the item.
RowLayout {
    id: root

    // Row height, passed in by the island (icons are sized from it).
    required property real size

    readonly property var items: SystemTray.items.values.filter(i => !Config.trayHidden.includes(i.id))
    readonly property int count: items.length

    spacing: Config.gap.small

    Repeater {
        model: root.items

        delegate: Item {
            id: entry

            required property SystemTrayItem modelData

            Layout.alignment: Qt.AlignVCenter
            implicitWidth: root.size
            implicitHeight: root.size

            IconImage {
                anchors.centerIn: parent
                implicitSize: Math.round(root.size * 0.85)
                source: entry.modelData.icon
                asynchronous: true
            }

            StateLayer {
                radius: width / 2
                tooltip: {
                    const m = entry.modelData;
                    const name = m.tooltipTitle || m.title || m.id;
                    return m.tooltipDescription ? name + "\n" + m.tooltipDescription.replace(/<[^>]*>/g, "") : name;
                }
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.LeftButton && !entry.modelData.onlyMenu)
                        entry.modelData.activate();
                    else if (mouse.button === Qt.MiddleButton)
                        entry.modelData.secondaryActivate();
                    else if (entry.modelData.hasMenu)
                        menu.open();
                }
                onWheel: wheel => entry.modelData.scroll(wheel.angleDelta.y / 120, false)
            }

            QsMenuAnchor {
                id: menu

                menu: entry.modelData.menu
                anchor.item: entry
                anchor.edges: Edges.Bottom
                anchor.gravity: Edges.Bottom
            }
        }
    }
}
