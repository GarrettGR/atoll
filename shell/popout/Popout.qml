pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.calendar
import qs.components
import qs.controlcenter
import qs.media
import qs.metrics

// The drop-down surface for the bar's panels (control center, calendar,
// metrics, media):
// a card that slides out from the top-right, below the bar.
//
// The window covers the whole screen (minus the bar's exclusive zone) with a
// transparent click-catcher, so clicking anywhere outside the card closes
// it. That's portable (no compositor focus-grab protocol needed) and leaves
// the bar clickable, since the window sits below the bar's reserved strip.
PanelWindow {
    id: win

    // Passed in rather than read from `screen`, which re-evaluates as the
    // window maps/unmaps and would make `shown` loop on itself.
    required property string screenName
    readonly property bool shown: UiState.panel !== "" && UiState.panelScreen === screenName
    // Keep rendering the last panel while the card animates out.
    property string current: "controlCenter"
    // True briefly after switching panels: only then does the card animate
    // its own size (morphing between panels). Otherwise it follows its
    // content, which animates itself (components/Reveal.qml); animating
    // both would make the card lag and squeeze the content.

    Connections {
        target: UiState

        function onPanelChanged() {
            if (win.shown && win.current !== UiState.panel) {
                card.morphing = true;
                morphTimer.restart();
                win.current = UiState.panel;
            }
        }
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    visible: shown || card.opacity > 0
    WlrLayershell.namespace: "quickshell-popout"
    WlrLayershell.layer: WlrLayer.Top
    // OnDemand so Esc and the Wi-Fi password field work.
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        onClicked: UiState.closePanel()
    }

    Rectangle {
        id: card

        property bool morphing: false

        readonly property Item content: ({
                calendar: calendar,
                metrics: metrics,
                media: media
            })[win.current] ?? controlCenter

        anchors.right: parent.right
        anchors.rightMargin: Config.gap.edge
        y: win.shown ? Config.gap.medium : -Config.gap.large * 2
        width: content.implicitWidth + Config.gap.panel * 2
        height: Math.min(content.implicitHeight + Config.gap.panel * 2, win.height - Config.gap.medium * 2)
        radius: Config.radius.large
        color: Colors.alpha(Colors.m3surfaceContainerLow, Config.panelOpacity)
        border.color: Colors.alpha(Colors.m3outlineVariant, 0.5)
        border.width: 1
        opacity: win.shown ? 1 : 0
        focus: win.shown
        clip: true

        Keys.onEscapePressed: UiState.closePanel()

        Behavior on y {
            Anim {
                duration: Config.anim.slow
                easing.bezierCurve: win.shown ? Config.anim.emphasized : Config.anim.exit
            }
        }
        Behavior on opacity {
            Anim {}
        }
        // Morph between panels when switching while open.
        Behavior on width {
            enabled: card.morphing

            Anim {
                easing.bezierCurve: Config.anim.emphasized
            }
        }
        Behavior on height {
            enabled: card.morphing

            Anim {
                easing.bezierCurve: Config.anim.emphasized
            }
        }

        Timer {
            id: morphTimer

            interval: Config.anim.normal + 50
            onTriggered: card.morphing = false
        }
        Behavior on color {
            CAnim {}
        }

        // Swallow clicks so they don't reach the close-catcher.
        MouseArea {
            anchors.fill: parent
        }

        ControlCenter {
            id: controlCenter

            x: Config.gap.panel
            y: Config.gap.panel
            width: implicitWidth
            height: Math.min(implicitHeight, card.height - Config.gap.panel * 2)
            visible: win.current === "controlCenter"
        }
        MetricsPanel {
            id: metrics

            x: Config.gap.panel
            y: Config.gap.panel
            width: implicitWidth
            visible: win.current === "metrics"
        }
        MediaPanel {
            id: media

            x: Config.gap.panel
            y: Config.gap.panel
            width: implicitWidth
            visible: win.current === "media"
        }
        Calendar {
            id: calendar

            x: Config.gap.panel
            y: Config.gap.panel
            width: implicitWidth
            visible: win.current === "calendar"
        }
    }
}
