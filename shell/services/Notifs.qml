pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs

// The notification daemon (replaces dunst). Every notification is tracked
// so it stays in the control center history until dismissed; `popups` is the
// subset currently shown as toasts.
Singleton {
    id: root

    readonly property var history: server.trackedNotifications.values.slice().reverse()
    property list<Notification> popups: []

    function removePopup(n: Notification) {
        popups = popups.filter(p => p !== n);
    }
    function clearAll() {
        for (const n of server.trackedNotifications.values.slice())
            n.dismiss();
    }

    NotificationServer {
        id: server

        keepOnReload: true
        actionsSupported: true
        actionIconsSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            n.tracked = true;
            if (!UiState.dnd || n.urgency === NotificationUrgency.Critical)
                root.popups = [...root.popups, n];
            n.closed.connect(() => root.removePopup(n));
        }
    }
}
