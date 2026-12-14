//@ pragma UseQApplication
// UseQApplication is required for tray menus (QsMenuAnchor uses platform menus).

import QtQuick
import Quickshell
import qs.bar
import qs.bluetooth
import qs.popout
import qs.notifications
import qs.osd

ShellRoot {
    // Per-output surfaces; Variants creates/destroys them on hotplug.
    Variants {
        model: Quickshell.screens

        Scope {
            id: perScreen

            required property ShellScreen modelData

            Bar {
                screen: perScreen.modelData
            }
            Popout {
                screen: perScreen.modelData
                screenName: perScreen.modelData.name
            }
            Osd {
                screen: perScreen.modelData
                screenName: perScreen.modelData.name
            }
        }
    }

    // Single-instance surfaces live on the primary (notched) screen.
    NotificationPopups {
        screen: Config.primaryScreen
    }
    PairingPrompt {
        screen: Config.primaryScreen
    }
}
