pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// One full-width layer surface per screen. It reserves the strip and draws
// three islands on a transparent background:
//
//   ( launcher · workspaces · app ……… )  ▀▀ notch ▀▀ ( tray )   ( media · metrics · status · clock )
//
// A single surface keeps exactly one exclusive zone per output and lets the
// islands be laid out relative to the notch. Without a notch the tray island
// is centred instead, and the islands either side stop short of it.
PanelWindow {
    id: bar

    readonly property var notch: Config.notchFor(screen?.name ?? "")
    // On a notched panel the bar is exactly the strip beside the notch, so
    // windows start flush below it.
    readonly property int barHeight: notch ? notch.height : Config.barHeight
    // Horizontal extent of the notch; collapses to the centre line on
    // screens without one.
    readonly property real notchLeft: (width - (notch?.width ?? 0)) / 2
    readonly property real notchRight: (width + (notch?.width ?? 0)) / 2
    // How far right the left island may reach: the notch (same gap to it as
    // to the screen edge); without one, the centred tray, or with no tray
    // the centre line.
    readonly property real leftLimit: notch ? notchLeft - Config.gap.edge : trayIsland.visible ? trayIsland.x - Config.gap.notch : width / 2 - Config.gap.edge

    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: barHeight
    exclusiveZone: barHeight
    color: "transparent"
    WlrLayershell.namespace: "quickshell-bar"

    // "Caffeine" toggle: an idle inhibitor needs a surface to hang off.
    IdleInhibitor {
        window: bar
        enabled: UiState.caffeine && bar.screen === Config.primaryScreen
    }

    // Left of the notch (or the centred tray).
    Island {
        id: left

        anchors.left: parent.left
        anchors.leftMargin: Config.gap.edge
        // Grows with its content up to `leftLimit`; past that the title
        // elides.
        width: Math.max(0, Math.min(implicitWidth, bar.leftLimit - Config.gap.edge))

        LauncherButton {
            visible: Config.hasLauncher
            size: left.height - left.pad * 2
        }
        Workspaces {
            size: left.height - left.pad * 2
            screen: bar.screen
        }
        // Animates its width when the title changes (e.g. on a workspace
        // switch) so the island resizes smoothly; `squeeze` lets the title
        // elide when the island hits its maximum width.
        Reveal {
            shown: activeWindow.active
            squeeze: true
            Layout.fillWidth: true
            Layout.fillHeight: true

            ActiveWindow {
                id: activeWindow
            }
        }
    }

    // Immediately right of the notch; centred on screens without one.
    Island {
        id: trayIsland

        x: bar.notch ? bar.notchRight + Config.gap.notch : Math.round((bar.width - width) / 2)
        visible: tray.count > 0

        Tray {
            id: tray

            size: trayIsland.height - trayIsland.pad * 2
        }
    }

    // Far-right corner.
    Island {
        id: right

        // Running out of room, things give way in this order: the
        // brightness ring (shown only with room to spare) goes; the media
        // title elides, then hides (leaving the ring); the clock drops its
        // date; and the metrics chip drops its power reading. The media
        // chip itself never hides: compacting is preferred to hiding.
        //
        // Decided from full, non-animated widths (each chip reports its
        // own and what compacting saves), so a decision can't change the
        // widths it was based on and flip back mid-animation.
        readonly property real fullWidth: (Metrics.enabled ? metrics.fullWidth + Config.gap.medium : 0) + status.baseWidth + clock.fullWidth + clock.Layout.leftMargin + pad * 2
        readonly property real mediaMinimum: media.active ? media.minimumWidth + Config.gap.medium : 0
        // How far everything at full size, with the media chip as just its
        // ring, overshoots the room there is.
        readonly property real shortfall: Math.max(0, fullWidth + mediaMinimum - maxWidth)
        readonly property bool compactClock: shortfall > 0
        readonly property bool compactMetrics: shortfall > clock.dateWidth
        // Room left for the media title once the others are as compact as
        // they'll get. Too little to show any of it: the chip is just its
        // ring, and takes no more than that, so the spare room sits outside
        // the island instead of as a gap beside the ring.
        readonly property real othersWidth: fullWidth - (compactClock ? clock.dateWidth : 0) - (compactMetrics && Metrics.enabled ? metrics.compactSaving : 0)
        readonly property bool mediaRingOnly: maxWidth - othersWidth - mediaMinimum < media.titleMinimum + Config.gap.small
        // Only when everything else fits at full size, title included.
        readonly property bool showBrightness: fullWidth + (media.active ? media.implicitWidth + Config.gap.medium : 0) + status.brightnessWidth <= maxWidth
        // Its chips (and their open highlights) are as tall as their rings,
        // taller than the default padding leaves: shrink the vertical
        // padding so the row fits them and they stay centred.
        vpad: Math.max(0, Math.floor((height - Config.icon.large) / 2))
        anchors.right: parent.right
        anchors.rightMargin: Config.gap.edge
        // Never reach past the tray island (or the notch, with no tray):
        // when space runs out the media title elides, rather than the
        // island growing leftwards over the tray or pushing the clock off
        // the screen's edge.
        maxWidth: bar.width - Config.gap.edge - (trayIsland.visible ? trayIsland.x + trayIsland.width : bar.notchRight) - Config.gap.notch
        // Gaps live in the Reveals / margins so chips appearing or
        // disappearing slide the rest over smoothly (components/Reveal.qml).
        spacing: 0

        // Takes whatever room is left: the layout narrows it down to just
        // the ring (the title elides on the way).
        Reveal {
            shown: media.active
            trailing: Config.gap.medium
            squeeze: true
            Layout.fillWidth: true
            Layout.minimumWidth: shown ? media.minimumWidth + trailing : 0
            Layout.preferredWidth: shown && right.mediaRingOnly ? media.minimumWidth + trailing : -1
            Layout.maximumWidth: shown && right.mediaRingOnly ? media.minimumWidth + trailing : Number.POSITIVE_INFINITY
            Layout.fillHeight: true

            MediaChip {
                id: media

                screenName: bar.screen?.name ?? ""
            }
        }
        Reveal {
            id: metricsReveal

            shown: Metrics.enabled
            trailing: Config.gap.medium
            Layout.fillHeight: true

            MetricsChip {
                id: metrics

                compact: right.compactMetrics
                screenName: bar.screen?.name ?? ""
            }
        }
        StatusIcons {
            id: status

            showBrightness: right.showBrightness
            screenName: bar.screen?.name ?? ""
        }
        ClockChip {
            id: clock

            Layout.leftMargin: Config.gap.medium
            compact: right.compactClock
            screenName: bar.screen?.name ?? ""
        }
    }
}
