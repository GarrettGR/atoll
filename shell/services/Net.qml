pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import qs

// NetworkManager state (Quickshell.Networking), flattened for the UI.
Singleton {
    id: root

    readonly property var devices: Networking.devices.values
    readonly property var wifiDevices: devices.filter(d => d.type === DeviceType.Wifi)
    readonly property var ethernetDevices: devices.filter(d => d.type === DeviceType.Wired)

    // ---- Which connection carries traffic --------------------------------
    // Quickshell doesn't expose NetworkManager's primary connection, so ask
    // the routing table: of the default routes on a Wi-Fi or Ethernet
    // device, the lowest metric wins (that's the one traffic takes; a VPN's
    // tun/wg route is skipped, it rides on top of one of these).
    property string primaryName: ""
    readonly property var primary: devices.find(d => d.name === primaryName && d.connected && (d.type === DeviceType.Wifi || d.type === DeviceType.Wired)) ?? null

    function refreshRoutes() {
        routes.exec([Config.commands.ip ?? "ip", "-j", "route", "show", "default"]);
    }
    Process {
        id: routes

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const known = root.devices.map(d => d.name);
                    const best = JSON.parse(text).filter(r => known.includes(r.dev)).sort((a, b) => (a.metric ?? 0) - (b.metric ?? 0))[0];
                    root.primaryName = best?.dev ?? "";
                } catch (e) {
                    root.primaryName = "";
                }
            }
        }
    }
    // Re-check when any device connects or disconnects, and now and then
    // for metric changes that don't touch device state.
    readonly property string linkState: devices.map(d => d.name + ":" + d.connected).join(",")
    onLinkStateChanged: Qt.callLater(refreshRoutes)
    Timer {
        running: true
        repeat: true
        triggeredOnStart: true
        interval: 10000
        onTriggered: root.refreshRoutes()
    }

    // ---- Wi-Fi -------------------------------------------------------------
    // The adapter carrying traffic, else a connected one, else the first
    // (a second, e.g. USB, adapter only matters once it's in use).
    readonly property var wifiDevice: (primary?.type === DeviceType.Wifi ? primary : null) ?? wifiDevices.find(d => d.connected) ?? wifiDevices[0] ?? null
    readonly property var activeWifi: wifiDevice?.networks.values.find(n => n.connected) ?? null
    readonly property bool wifiEnabled: Networking.wifiEnabled

    // ---- Ethernet ----------------------------------------------------------
    readonly property var ethernetConnected: ethernetDevices.filter(d => d.connected)
    // The adapter carrying traffic, else a connected one, else the first.
    readonly property var ethernet: (primary?.type === DeviceType.Wired ? primary : null) ?? ethernetConnected[0] ?? ethernetDevices[0] ?? null
    readonly property var wired: ethernetConnected.length ? ethernet : null

    // NetworkManager connects a device with its best profile, or disconnects
    // it (and doesn't auto-reconnect it until asked). Works the same for a
    // USB adapter or a phone tethering over USB.
    function setDeviceConnected(dev: var, on: bool) {
        if (dev)
            Quickshell.execDetached([Config.commands.nmcli ?? "nmcli", "device", on ? "connect" : "disconnect", dev.name]);
    }
    // A readable name for an adapter: a phone tethering over USB by its
    // driver; else its active profile's name, unless that's NetworkManager's
    // generic "Wired connection 2"; else vendor + product, shortened; else
    // the interface name.
    function deviceLabel(dev: var): string {
        if (!dev)
            return "";
        const raw = hardware[dev.name] ?? {};
        // Product strings sometimes use underscores ("SAMSUNG_Android").
        const hw = Object.assign({}, raw, { product: (raw.product ?? "").replace(/_/g, " ") });
        if (hw.driver === "ipheth")
            return "iPhone (USB tethering)";
        if (hw.driver === "rndis_host")
            return (hw.product && !/rndis/i.test(hw.product) ? hw.product : "Phone") + " (USB tethering)";
        const profile = dev.network?.name ?? "";
        if (profile && !/^(Wired|Ethernet) connection( \d+)?$/i.test(profile))
            return profile;
        // "Realtek Semiconductor Corp." -> "Realtek", "Broadcom Inc. and
        // subsidiaries" -> "Broadcom".
        const vendor = (hw.vendor ?? "").replace(/,?\s+(and subsidiaries|inc|corp|corporation|co|ltd|semiconductor|technology|electronics)\.?(?=[\s,]|$)/gi, "").trim();
        const product = (hw.product ?? "").replace(/\s*\([^)]*\)/g, "").trim();
        const name = !product ? vendor : vendor && !product.toLowerCase().startsWith(vendor.toLowerCase().split(" ")[0]) ? vendor + " " + product : product;
        return name || dev.name;
    }

    // Vendor / product / driver per interface, from NetworkManager (udev's
    // hardware database); Quickshell doesn't expose them. Refreshed when
    // devices come and go.
    property var hardware: ({})
    function refreshHardware() {
        hwQuery.exec([Config.commands.nmcli ?? "nmcli", "-t", "-f", "GENERAL.DEVICE,GENERAL.VENDOR,GENERAL.PRODUCT,GENERAL.DRIVER", "device", "show"]);
    }
    Process {
        id: hwQuery

        stdout: StdioCollector {
            onStreamFinished: {
                const map = {};
                let cur = null;
                for (const line of text.split("\n")) {
                    const i = line.indexOf(":");
                    if (i < 0)
                        continue;
                    const key = line.slice(0, i);
                    const value = line.slice(i + 1).replace(/\\:/g, ":").trim();
                    if (key === "GENERAL.DEVICE")
                        map[value] = cur = {};
                    else if (cur)
                        cur[key.slice(8).toLowerCase()] = value;
                }
                root.hardware = map;
            }
        }
    }
    readonly property string deviceNames: devices.map(d => d.name).join(",")
    onDeviceNamesChanged: Qt.callLater(refreshHardware)
    function deviceStatus(dev: var): string {
        return !dev ? "" : dev.connected ? "Connected" : dev.hasLink ? "Disconnected" : "Cable unplugged";
    }

    // ---- Summary for the bar -------------------------------------------------
    readonly property bool connected: primary !== null || wired !== null || activeWifi !== null
    // What the bar shows: the connection carrying traffic; without route
    // info, Ethernet if connected, else Wi-Fi.
    readonly property bool showingWired: primary ? primary.type === DeviceType.Wired : wired !== null
    readonly property string name: showingWired ? "Ethernet" : activeWifi?.name ?? (wifiEnabled ? "Not connected" : "Wi-Fi off")
    readonly property string icon: showingWired ? "lan" : wifiIcon
    // The tooltip's network line: what's in use, and what else is up.
    readonly property string summary: {
        const main = showingWired ? `Ethernet: ${deviceLabel(wired)}` : activeWifi ? `Wi-Fi: ${activeWifi.name} (${Math.round(activeWifi.signalStrength * 100)}%)` : name;
        const also = [];
        if (showingWired && activeWifi)
            also.push(`Wi-Fi: ${activeWifi.name}`);
        for (const d of ethernetConnected)
            if (!(showingWired && d === wired))
                also.push(`Ethernet: ${deviceLabel(d)}`);
        return also.length ? main + "\nAlso connected: " + also.join(", ") : main;
    }

    readonly property string wifiIcon: !wifiEnabled ? "signal_wifi_off" : activeWifi ? signalIcon(activeWifi.signalStrength) : "signal_wifi_statusbar_not_connected"
    readonly property string wifiStatus: !wifiEnabled ? "Off" : activeWifi?.name ?? "Not connected"

    function signalIcon(s: real): string {
        return s > 0.75 ? "network_wifi" : s > 0.5 ? "network_wifi_3_bar" : s > 0.25 ? "network_wifi_2_bar" : "network_wifi_1_bar";
    }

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

    function setWifiEnabled(on: bool) {
        Networking.wifiEnabled = on;
    }

    // ---- Airplane mode ---------------------------------------------------------
    // Only on when chosen: Wi-Fi and Bluetooth both being off isn't airplane
    // mode by itself. Turning it on remembers each radio's state; turning it
    // off restores exactly that (Bluetooth that was already off stays off).
    // Turning a radio back on by hand ends airplane mode, leaving the other
    // as it is. Only a radio switching *on* counts: turning airplane mode on
    // switches them off one at a time (asynchronously), and "one still on"
    // mid-way mustn't end it. Persisted (with the saved radio states) so it
    // survives a shell restart; if a radio came back on meanwhile (a
    // reboot), it's dropped.
    readonly property var bt: Bluetooth.defaultAdapter
    readonly property bool btEnabled: bt?.enabled ?? false
    readonly property bool airplane: state.airplane

    function setAirplane(on: bool) {
        if (on === state.airplane)
            return;
        if (on) {
            state.wifiBefore = wifiEnabled;
            state.btBefore = btEnabled;
            state.airplane = true;
            Networking.wifiEnabled = false;
            if (bt)
                bt.enabled = false;
        } else {
            state.airplane = false;
            Networking.wifiEnabled = state.wifiBefore;
            if (bt)
                bt.enabled = state.btBefore;
        }
        stateFile.writeAdapter();
    }
    function endAirplane() {
        if (state.airplane) {
            state.airplane = false;
            stateFile.writeAdapter();
        }
    }
    onWifiEnabledChanged: if (wifiEnabled) endAirplane()
    onBtEnabledChanged: if (btEnabled) endAirplane()
    // After loading a saved "on": drop it if a radio is on by now. Delayed
    // so NetworkManager and BlueZ have reported their real state.
    Timer {
        id: reconcile

        interval: 3000
        onTriggered: if (root.wifiEnabled || root.btEnabled) root.endAirplane()
    }

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/atoll"

    FileView {
        id: stateFile

        path: root.stateDir + "/airplane.json"
        printErrors: false
        onLoaded: if (state.airplane) reconcile.start()

        JsonAdapter {
            id: state

            property bool airplane: false
            property bool wifiBefore: true
            property bool btBefore: true
        }
    }
    // FileView doesn't create directories.
    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", stateDir])

    // Scan only while someone is looking at the list.
    function setScanning(on: bool) {
        if (wifiDevice)
            wifiDevice.scannerEnabled = on;
    }
}
