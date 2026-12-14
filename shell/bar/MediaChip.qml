import QtQuick
import QtQuick.Layouts
import qs
import qs.components
import qs.services

// Compact now-playing: progress ring with play/pause glyph + short title.
// Click opens the media panel; the ring toggles playback (middle-click
// anywhere does too); scroll skips. Hovering a cut-off title scrolls it
// (looping, at a constant speed).
//
// The title is the first thing in the right island to give way when space
// runs out (the bar wraps this in a squeezing Reveal): it elides, then
// hides, leaving just the ring. Then the whole chip opens the panel, since
// a ring that only played/paused would leave no way to open it.
Rectangle {
    id: root

    required property string screenName
    readonly property var player: Media.player
    readonly property bool open: UiState.panel === "media" && UiState.panelScreen === screenName

    // Whether there's anything to show; the bar reveals/hides the chip.
    readonly property bool active: player !== null && player.trackTitle !== ""
    // Narrowest the chip gets: just the ring.
    readonly property real minimumWidth: ring.size + 8
    // Squeezed down to the ring: too narrow to read any of the title.
    // Least room worth showing the title in: 32 px, or the whole title if
    // it's shorter than that (a four-letter title is ~30 px and fits).
    readonly property real titleMinimum: Math.min(32, Math.floor(title.implicitWidth))
    readonly property bool collapsed: titleBox.width < titleMinimum

    implicitWidth: row.implicitWidth + 4 + 12
    implicitHeight: ring.size
    radius: height / 2
    color: open ? Colors.m3secondaryContainer : "transparent"

    Behavior on color {
        CAnim {}
    }

    HoverHandler {
        id: hover
    }

    StateLayer {
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        tooltip: root.open || !root.player ? "" : [root.player.trackTitle, root.player.trackArtist].filter(x => x).join("\n") + "\n" + Media.appName(root.player) + "\nClick for controls · middle-click to " + (root.player.isPlaying ? "pause" : "play") + " · scroll to skip"
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton)
                root.player?.togglePlaying();
            else
                UiState.togglePanel("media", root.screenName);
        }
        onWheel: wheel => wheel.angleDelta.y < 0 ? root.player?.next() : root.player?.previous()
    }

    RowLayout {
        id: row

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 4
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: Config.gap.small

        Item {
            implicitWidth: ring.size
            implicitHeight: ring.size

            CircularProgress {
                id: ring

                size: Config.icon.large
                value: root.player?.lengthSupported ? root.player.position / Math.max(1, root.player.length) : 0
                icon: root.player?.isPlaying ? "pause" : "play_arrow"
                iconColor: Colors.m3primary
                fillColor: Colors.m3primary
            }

            // Out of the way when collapsed, so clicks reach the chip's own
            // layer and open the panel.
            StateLayer {
                radius: width / 2
                disabled: root.collapsed
                visible: !root.collapsed
                tooltip: root.player?.isPlaying ? "Pause" : "Play"
                onClicked: root.player?.togglePlaying()
            }
        }

        // The title, eliding to fit. On hover, if it's cut off, it scrolls
        // left at a constant speed and loops: a second copy follows the
        // first a gap behind, so when the strip has moved one copy's length
        // it's back where it started and the jump back is invisible.
        Item {
            id: titleBox

            readonly property bool scrolling: hover.hovered && title.implicitWidth > width + 1 && !root.collapsed
            // One copy plus the gap: the distance of one loop.
            readonly property real period: title.implicitWidth + 32

            Layout.fillWidth: true
            Layout.maximumWidth: 250
            implicitWidth: title.implicitWidth
            implicitHeight: title.implicitHeight
            clip: true
            opacity: root.collapsed ? 0 : 1

            onScrollingChanged: if (!scrolling) {
                marquee.stop();
                strip.x = 0;
            }

            Item {
                id: strip

                height: parent.height

                StyledText {
                    id: title

                    width: titleBox.scrolling ? implicitWidth : titleBox.width
                    elide: titleBox.scrolling ? Text.ElideNone : Text.ElideRight
                    text: Media.shortTitle(root.player?.trackTitle ?? "")
                    color: root.open ? Colors.m3onSecondaryContainer : Colors.m3onSurfaceVariant
                }
                StyledText {
                    x: titleBox.period
                    visible: titleBox.scrolling
                    text: title.text
                    color: title.color
                }
            }

            // A short pause so it doesn't lurch the moment you hover, then
            // a steady 40 px/s, looping until the pointer leaves.
            SequentialAnimation {
                id: marquee

                running: titleBox.scrolling

                PauseAnimation {
                    duration: 600
                }
                NumberAnimation {
                    target: strip
                    property: "x"
                    from: 0
                    to: -titleBox.period
                    duration: titleBox.period / 40 * 1000
                    loops: Animation.Infinite
                }
            }
        }
    }
}
