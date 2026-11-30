pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking

// NetworkManager state (Quickshell.Networking), flattened for the UI.
Singleton {
    id: root

    readonly property var devices: Networking.devices.values
    readonly property var wifiDevice: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var activeWifi: wifiDevice?.networks.values.find(n => n.connected) ?? null
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool connected: wired !== null || activeWifi !== null
    // Airplane mode = Wi-Fi and Bluetooth both off (no separate rfkill state).
    readonly property bool airplane: !wifiEnabled && !(Bluetooth.defaultAdapter?.enabled ?? false)

    // Visible networks, strongest first, deduplicated by SSID.
    readonly property var networks: {
        const seen = new Set();
        return (wifiDevice?.networks.values ?? []).slice().sort((a, b) => b.connected - a.connected || b.signalStrength - a.signalStrength).filter(n => {
            if (!n.name || seen.has(n.name))
                return false;
            seen.add(n.name);
            return true;
        });
    }

    readonly property string name: wired ? "Ethernet" : activeWifi?.name ?? (wifiEnabled ? "Not connected" : "Wi-Fi off")
    readonly property string icon: {
        if (wired)
            return "lan";
        if (!wifiEnabled)
            return "signal_wifi_off";
        if (!activeWifi)
            return "signal_wifi_statusbar_not_connected";
        return signalIcon(activeWifi.signalStrength);
    }

    function signalIcon(s: real): string {
        return s > 0.75 ? "network_wifi" : s > 0.5 ? "network_wifi_3_bar" : s > 0.25 ? "network_wifi_2_bar" : "network_wifi_1_bar";
    }

    function setWifiEnabled(on: bool) {
        Networking.wifiEnabled = on;
    }
    function setAirplane(on: bool) {
        Networking.wifiEnabled = !on;
        if (Bluetooth.defaultAdapter)
            Bluetooth.defaultAdapter.enabled = !on;
    }

    // Scan only while someone is looking at the list.
    function setScanning(on: bool) {
        if (wifiDevice)
            wifiDevice.scannerEnabled = on;
    }
}
