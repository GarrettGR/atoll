import QtQuick
import Quickshell
import qs

// Hover tooltip for its parent (fills it). Shown after a short delay as an
// xdg popup anchored below the parent, so it can extend outside the bar's
// 32 px surface. Click-through, M3 "plain tooltip" styling. An empty `text`
// disables it; `\n` makes multiple lines.
//
//   Tooltip { text: "Lock" }            // inside any Item
//   StateLayer { tooltip: "Lock" }      // StateLayer/IconButton/Tile wrap it
Item {
    id: root

    property string text: ""
    property int delay: 450
    property bool shown: false

    function hide() {
        delayTimer.stop();
        shown = false;
    }

    anchors.fill: parent

    HoverHandler {
        id: hover

        onHoveredChanged: hovered ? delayTimer.restart() : root.hide()
    }

    Timer {
        id: delayTimer

        interval: root.delay
        onTriggered: root.shown = root.text !== ""
    }

    // Text can change while shown (live values); hide if it empties.
    onTextChanged: if (text === "") hide()

    LazyLoader {
        active: root.shown

        PopupWindow {
            // Anchor to the parent's bottom edge plus a small gap.
            anchor.item: root
            anchor.rect.x: 0
            anchor.rect.y: 0
            anchor.rect.width: root.width
            anchor.rect.height: root.height + 6
            anchor.edges: Edges.Bottom
            anchor.gravity: Edges.Bottom
            implicitWidth: label.implicitWidth + 20
            implicitHeight: label.implicitHeight + 12
            color: "transparent"
            visible: true
            // Never steal the pointer from what's underneath.
            mask: Region {}

            Rectangle {
                anchors.fill: parent
                radius: Config.radius.small
                color: Colors.m3inverseSurface

                StyledText {
                    id: label

                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, 360)
                    text: root.text
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    font.pixelSize: Config.font.small
                    color: Colors.m3inverseOnSurface
                }
            }
        }
    }
}
