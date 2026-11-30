pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Widgets
import qs
import qs.components
import qs.services

// Media drop-down (from the bar's media chip): source app, a player
// switcher when more than one is open, artwork, track info, seek bar and
// transport controls (shuffle / repeat where the player supports them).
//
// Fixed width: a ColumnLayout's implicitWidth comes from its children (a
// long title widened the whole panel), so the column sits in a plain Item
// that is exactly `panelWidth` wide and the texts elide within it.
Item {
    id: root

    readonly property MprisPlayer player: Media.player
    readonly property int panelWidth: 340

    implicitWidth: panelWidth
    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column

        width: root.panelWidth
        spacing: Config.gap.medium

        // Source app, plus "open" to bring its window forward.
        RowLayout {
            Layout.fillWidth: true
            spacing: Config.gap.medium

            IconImage {
                readonly property string iconName: Media.appIcon(root.player)
                Layout.preferredWidth: Config.icon.body
                Layout.preferredHeight: Config.icon.body
                visible: iconName !== ""
                source: iconName ? Quickshell.iconPath(iconName, "multimedia-player") : ""
                asynchronous: true
            }
            StyledText {
                Layout.fillWidth: true
                text: root.player ? Media.appName(root.player) : "Media"
                font.weight: Font.Medium
                color: Colors.m3onSurfaceVariant
            }
            IconButton {
                size: 30
                icon: "open_in_new"
                // Raise and/or focus its window; either is enough to be useful.
                visible: (root.player?.canRaise ?? false) || Media.windowFor(root.player) !== null
                tooltip: "Open " + Media.appName(root.player)
                onClicked: {
                    Media.focus(root.player);
                    UiState.closePanel();
                }
            }
        }

        // Player switcher, only with more than one player.
        Reveal {
            vertical: true
            shown: Media.players.length > 1
            Layout.fillWidth: true

            Flow {
                spacing: Config.gap.small

                Repeater {
                    model: Media.players

                    delegate: Rectangle {
                        id: chip

                        required property MprisPlayer modelData
                        readonly property bool selected: modelData === root.player

                        implicitWidth: chipRow.implicitWidth + 20
                        implicitHeight: 30
                        radius: height / 2
                        color: selected ? Colors.m3secondaryContainer : "transparent"
                        border.width: selected ? 0 : 1
                        border.color: Colors.m3outlineVariant

                        Behavior on color {
                            CAnim {}
                        }

                        RowLayout {
                            id: chipRow

                            anchors.centerIn: parent
                            spacing: 6

                            MaterialIcon {
                                text: chip.modelData.isPlaying ? "graphic_eq" : "pause"
                                size: 16
                                color: chip.selected ? Colors.m3onSecondaryContainer : Colors.m3onSurfaceVariant
                            }
                            StyledText {
                                text: Media.appName(chip.modelData)
                                font.pixelSize: Config.font.small
                                color: chip.selected ? Colors.m3onSecondaryContainer : Colors.m3onSurfaceVariant
                            }
                        }

                        StateLayer {
                            color: chip.selected ? Colors.m3onSecondaryContainer : Colors.m3onSurface
                            tooltip: chip.selected ? "" : "Show " + Media.appName(chip.modelData) + (chip.modelData.trackTitle ? ": " + chip.modelData.trackTitle : "")
                            onClicked: Media.pin(chip.modelData)
                        }
                    }
                }
            }
        }

        // Artwork frame that follows the art's shape within bounds: from
        // square (album covers, audiobooks, and the default before art
        // loads) down to 16:9 (video), animating between them. Art outside
        // that range (wider than 16:9, or taller than square) is shown
        // whole, letterboxed over a blurred, dimmed copy of itself.
        ClippingRectangle {
            id: artFrame

            // Two images with fixed fill modes (changing an Image's fillMode
            // re-decodes it, which loops with a status-based binding): `cover`
            // always crops to the frame, and is blurred into a backdrop when
            // the art doesn't match it; the second fits the art, shown only
            // then.
            readonly property bool ready: cover.status === Image.Ready && cover.implicitWidth > 0
            // Height / width of the current art. Kept while the next track's
            // art loads, so a video playlist doesn't bounce to square and
            // back on every track; back to square only when there's no art.
            property real artRatio: 1
            readonly property string source: root.player?.trackArtUrl ?? ""

            function measure() {
                if (ready && cover.implicitHeight > 0)
                    artRatio = cover.implicitHeight / cover.implicitWidth;
            }
            onReadyChanged: measure()
            onSourceChanged: if (source === "") artRatio = 1
            readonly property real frameRatio: Math.max(9 / 16, Math.min(1, artRatio))
            // Within ~2%: fill the frame; a sliver of crop isn't noticeable.
            readonly property bool fills: Math.abs(artRatio - frameRatio) / frameRatio < 0.02

            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(width * frameRatio)

            Behavior on Layout.preferredHeight {
                Anim {
                    easing.bezierCurve: Config.anim.emphasized
                }
            }

            radius: Config.radius.large
            color: Colors.layerHighest

            Image {
                id: cover

                anchors.fill: parent
                source: artFrame.source
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                // A cached image can swap without a status change.
                onImplicitWidthChanged: artFrame.measure()
                onImplicitHeightChanged: artFrame.measure()
                opacity: artFrame.ready ? 1 : 0
                // Hidden when it's only the source of the blurred backdrop.
                visible: artFrame.fills

                Behavior on opacity {
                    Anim {}
                }
            }
            MultiEffect {
                anchors.fill: parent
                visible: artFrame.ready && !artFrame.fills
                source: cover
                blurEnabled: true
                blur: 1
                blurMax: 48
                brightness: -0.25
                opacity: cover.opacity
            }
            Image {
                anchors.fill: parent
                visible: artFrame.ready && !artFrame.fills
                source: cover.source
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }
            MaterialIcon {
                anchors.centerIn: parent
                visible: !artFrame.ready
                text: "music_note"
                size: 56
                color: Colors.m3onSurfaceVariant
            }
        }

        // Track info, at a fixed height: one-line title (full text in the
        // tooltip), artist, album (its line is kept even when empty).
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            StyledText {
                id: titleText

                Layout.fillWidth: true
                text: root.player?.trackTitle || "Nothing playing"
                font.pixelSize: Config.font.title
                font.weight: Font.Medium
                color: Colors.m3onSurface

                Tooltip {
                    text: titleText.truncated ? titleText.text : ""
                }
            }
            StyledText {
                Layout.fillWidth: true
                text: root.player?.trackArtist || " "
                color: Colors.m3onSurfaceVariant
            }
            StyledText {
                Layout.fillWidth: true
                text: root.player?.trackAlbum || " "
                font.pixelSize: Config.font.small
                color: Colors.alpha(Colors.m3onSurfaceVariant, 0.75)
            }
        }

        // Seek bar and times.
        ColumnLayout {
            Layout.fillWidth: true
            // Keeps its space when the player reports no length (fixed panel size).
            opacity: (root.player?.lengthSupported ?? false) ? 1 : 0
            spacing: 2

            Slider {
                id: seek

                Layout.fillWidth: true
                implicitHeight: 16
                padding: 0
                from: 0
                to: Math.max(1, root.player?.length ?? 1)
                value: root.player?.position ?? 0
                enabled: root.player?.canSeek ?? false
                onMoved: root.player.position = value

                Tooltip {
                    text: seek.enabled ? "Drag to seek" : ""
                }

                background: Rectangle {
                    y: (seek.height - height) / 2
                    width: seek.availableWidth
                    height: 4
                    radius: 2
                    color: Colors.alpha(Colors.m3onSurface, 0.15)

                    Rectangle {
                        width: seek.visualPosition * parent.width
                        height: parent.height
                        radius: 2
                        color: Colors.m3primary
                    }
                }
                handle: Rectangle {
                    x: seek.visualPosition * (seek.availableWidth - width)
                    y: (seek.height - height) / 2
                    width: 4
                    height: 16
                    radius: 2
                    color: Colors.m3primary
                }
            }
            RowLayout {
                Layout.fillWidth: true

                StyledText {
                    Layout.fillWidth: true
                    text: Media.formatTime(root.player?.position ?? 0)
                    font.pixelSize: Config.font.small
                    font.features: ({
                            tnum: 1
                        })
                    color: Colors.m3onSurfaceVariant
                }
                StyledText {
                    text: Media.formatTime(root.player?.length ?? 0)
                    font.pixelSize: Config.font.small
                    font.features: ({
                            tnum: 1
                        })
                    color: Colors.m3onSurfaceVariant
                }
            }
        }

        // Transport. Shuffle / repeat keep their slots (dimmed) when the player
        // doesn't support them, so the middle buttons don't move.
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Config.gap.medium

            IconButton {
                readonly property bool supported: (root.player?.shuffleSupported ?? false) && (root.player?.canControl ?? false)
                size: 36
                icon: "shuffle"
                // Stays hoverable when unsupported, so the tooltip can say why.
                opacity: supported ? 1 : 0.35
                toggled: supported && root.player.shuffle
                tooltip: !supported ? "Shuffle isn't supported by " + Media.appName(root.player) : root.player.shuffle ? "Shuffle: on" : "Shuffle: off"
                onClicked: if (supported)
                    root.player.shuffle = !root.player.shuffle
            }
            IconButton {
                size: 40
                icon: "skip_previous"
                iconColor: Colors.m3onSurface
                enabled: root.player?.canGoPrevious ?? false
                opacity: enabled ? 1 : 0.35
                tooltip: "Previous"
                onClicked: root.player.previous()
            }
            IconButton {
                size: 52
                iconSize: 30
                icon: root.player?.isPlaying ? "pause" : "play_arrow"
                toggled: true
                enabled: root.player?.canTogglePlaying ?? false
                tooltip: root.player?.isPlaying ? "Pause" : "Play"
                onClicked: root.player.togglePlaying()
            }
            IconButton {
                size: 40
                icon: "skip_next"
                iconColor: Colors.m3onSurface
                enabled: root.player?.canGoNext ?? false
                opacity: enabled ? 1 : 0.35
                tooltip: "Next"
                onClicked: root.player.next()
            }
            IconButton {
                readonly property bool supported: (root.player?.loopSupported ?? false) && (root.player?.canControl ?? false)
                readonly property int loop: root.player?.loopState ?? MprisLoopState.None
                size: 36
                icon: loop === MprisLoopState.Track ? "repeat_one" : "repeat"
                opacity: supported ? 1 : 0.35
                toggled: supported && loop !== MprisLoopState.None
                tooltip: !supported ? "Repeat isn't supported by " + Media.appName(root.player) : loop === MprisLoopState.Track ? "Repeat: this track" : loop === MprisLoopState.Playlist ? "Repeat: all" : "Repeat: off"
                // off -> all -> one -> off
                onClicked: if (supported)
                    root.player.loopState = loop === MprisLoopState.None ? MprisLoopState.Playlist : loop === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
            }
        }
    }
}
