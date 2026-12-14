import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.components
import qs.services

// Volume, mic and backlight sliders. The trailing buttons mute or open the
// mixer; device sliders hide when the hardware doesn't exist. Screen
// brightness is the screen the control center is open on.
ColumnLayout {
    Layout.fillWidth: true
    spacing: Config.gap.medium

    ScreenBrightness {
        id: screenBrightness

        screenName: UiState.panelScreen
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Config.gap.medium

        StyledSlider {
            Layout.fillWidth: true
            icon: Audio.icon
            tooltip: "Volume %v"
            value: Audio.volume
            activeColor: Audio.muted ? Colors.layerHighest : Colors.m3primary
            contentColor: Audio.muted ? Colors.m3onSurfaceVariant : Colors.m3onPrimary
            onMoved: Audio.setVolume(value)
        }
        IconButton {
            icon: Audio.muted ? "volume_off" : "volume_up"
            tooltip: Audio.muted ? "Unmute" : "Mute"
            toggled: Audio.muted
            toggledColor: Colors.m3errorContainer
            toggledIconColor: Colors.m3onErrorContainer
            baseColor: Colors.layerHigh
            onClicked: Audio.toggleMute()
        }
        IconButton {
            icon: "tune"
            tooltip: "Open the audio mixer"
            baseColor: Colors.layerHigh
            onClicked: {
                UiState.closePanel();
                Quickshell.execDetached(Config.commands.audioMixer);
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Config.gap.medium
        visible: Audio.source !== null

        StyledSlider {
            Layout.fillWidth: true
            icon: Audio.micIcon
            tooltip: "Microphone %v"
            value: Audio.micVolume
            activeColor: Audio.micMuted ? Colors.layerHighest : Colors.m3secondary
            contentColor: Audio.micMuted ? Colors.m3onSurfaceVariant : Colors.m3onSecondary
            onMoved: Audio.setMicVolume(value)
        }
        IconButton {
            icon: Audio.micMuted ? "mic_off" : "mic"
            tooltip: Audio.micMuted ? "Unmute microphone" : "Mute microphone"
            toggled: Audio.micMuted
            toggledColor: Colors.m3errorContainer
            toggledIconColor: Colors.m3onErrorContainer
            baseColor: Colors.layerHigh
            onClicked: Audio.toggleMicMute()
        }
    }

    StyledSlider {
        Layout.fillWidth: true
        visible: screenBrightness.available
        icon: "brightness_6"
        tooltip: screenBrightness.software ? "Screen brightness %v (dimmed by the compositor)" : "Screen brightness %v"
        value: screenBrightness.level
        activeColor: Colors.m3tertiary
        contentColor: Colors.m3onTertiary
        onMoved: screenBrightness.set(value)
    }

    StyledSlider {
        Layout.fillWidth: true
        visible: Brightness.keyboard.available
        icon: "keyboard"
        tooltip: "Keyboard backlight %v"
        value: Brightness.keyboard.level
        activeColor: Colors.m3tertiary
        contentColor: Colors.m3onTertiary
        onMoved: Brightness.keyboard.set(value)
    }
}
