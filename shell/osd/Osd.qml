import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// Volume/brightness OSD that drops out from under the notch. It reacts to
// the underlying state changing from anywhere (media keys, wpctl, other
// apps), so keybinds don't need to know the shell exists. Click-through.
//
// One per screen: screen brightness shows on the screen it changed on
// (per-output with lumen; see services/Brightness), volume and keyboard
// backlight on the primary screen.
PanelWindow {
    id: win

    required property string screenName
    readonly property bool primary: Config.primaryScreen?.name === screenName

    property string kind: "volume" // "volume" | "brightness" | "keyboard"
    property bool shown: false
    property bool armed: false // ignore the initial values loading at startup

    readonly property real value: kind === "volume" ? (Audio.muted ? 0 : Audio.volume) : kind === "brightness" ? screenBrightness.level : Brightness.keyboard.level
    readonly property string icon: kind === "volume" ? Audio.icon : kind === "brightness" ? "brightness_6" : "keyboard"

    function show(k: string) {
        // The control center already shows these as sliders.
        if (!armed || (UiState.controlCenterOpen && UiState.panelScreen === screenName))
            return;
        if (k !== "brightness" && !primary)
            return;
        kind = k;
        shown = true;
        hideTimer.restart();
    }

    anchors.top: true
    margins.top: Config.gap.medium
    implicitWidth: 280
    implicitHeight: 52
    color: "transparent"
    visible: shown || pill.opacity > 0
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.namespace: "quickshell-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region {}

    Timer {
        running: true
        interval: 1500
        onTriggered: win.armed = true
    }
    Timer {
        id: hideTimer

        interval: 1400
        onTriggered: win.shown = false
    }

    Connections {
        target: Audio

        function onVolumeChanged() {
            win.show("volume");
        }
        function onMutedChanged() {
            win.show("volume");
        }
    }
    ScreenBrightness {
        id: screenBrightness

        screenName: win.screenName
    }
    Connections {
        target: Brightness.screen

        // Without lumen, the one backlight level shows on the primary screen.
        function onChanged() {
            if (!Brightness.lumenRunning && win.primary)
                win.show("brightness");
        }
    }
    Connections {
        target: Brightness

        function onOutputChanged(name: string) {
            if (name === win.screenName)
                win.show("brightness");
        }
    }
    Connections {
        target: Brightness.keyboard

        function onChanged() {
            win.show("keyboard");
        }
    }

    Rectangle {
        id: pill

        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width
        height: parent.height
        y: win.shown ? 0 : -height
        radius: height / 2
        color: Colors.alpha(Colors.m3surfaceContainer, Config.panelOpacity)
        border.color: Colors.alpha(Colors.m3outlineVariant, 0.5)
        border.width: 1
        opacity: win.shown ? 1 : 0

        Behavior on y {
            Anim {
                duration: Config.anim.slow
                easing.bezierCurve: win.shown ? Config.anim.emphasized : Config.anim.exit
            }
        }
        Behavior on opacity {
            Anim {}
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 18
            spacing: 12

            MaterialIcon {
                text: win.icon
                size: Config.icon.large
                fill: 1
                color: win.kind === "volume" && Audio.muted ? Colors.m3error : Colors.m3primary
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
                color: Colors.layerHighest

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, win.value))
                    height: parent.height
                    radius: parent.radius
                    color: win.kind === "volume" && Audio.muted ? Colors.m3outline : Colors.m3primary

                    Behavior on width {
                        Anim {
                            duration: Config.anim.fast
                        }
                    }
                }
            }
            StyledText {
                Layout.preferredWidth: 32
                horizontalAlignment: Text.AlignRight
                text: Math.round(win.value * 100)
                font.weight: Font.Medium
            }
        }
    }
}
