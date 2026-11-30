pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland

// The "current" MPRIS player: one picked in the media panel's switcher
// (until a different player starts playing), else the one playing, else
// the last one that was, else the first available.
Singleton {
    id: root

    readonly property var players: Mpris.players.values
    property MprisPlayer lastActive: null
    // Chosen in the media panel's switcher.
    property MprisPlayer pinned: null
    readonly property MprisPlayer player: (players.includes(pinned) ? pinned : null) ?? players.find(p => p.isPlaying) ?? (players.includes(lastActive) ? lastActive : null) ?? players[0] ?? null

    onPlayerChanged: if (player?.isPlaying) lastActive = player

    // A player that starts playing takes over from a pinned one: you just
    // started something else, so show that.
    property var wasPlaying: []
    readonly property var playing: players.filter(p => p.isPlaying)
    onPlayingChanged: {
        if (pinned && playing.some(p => p !== pinned && !wasPlaying.includes(p)))
            pinned = null;
        wasPlaying = playing;
    }

    function pin(p: MprisPlayer) {
        pinned = p;
        lastActive = p;
    }

    // MPRIS doesn't push position updates; poke the property while playing
    // so bound progress bars move.
    Timer {
        running: root.player?.isPlaying ?? false
        interval: 1000
        repeat: true
        onTriggered: root.player.positionChanged()
    }

    function formatTime(sec: real): string {
        if (!isFinite(sec) || sec < 0)
            return "0:00";
        const s = Math.floor(sec % 60);
        return Math.floor(sec / 60) + ":" + (s < 10 ? "0" : "") + s;
    }

    // For the bar: drop the bracketed noise YouTube and streaming titles
    // carry. "Song (Official Music Video)", "Song [Lyrics]", "Song
    // (Remastered 2011)" -> "Song"; "Song (feat. X) (Audio)" -> "Song
    // (feat. X)".
    readonly property var noise: /\s*[(\[][^()\[\]]*\b(official|lyrics?|audio|video|visuali[sz]er|remaster(ed)?|hd|hq|4k|mv|m\/v|explicit)\b[^()\[\]]*[)\]]/gi

    function shortTitle(title: string): string {
        const t = (title ?? "").replace(noise, "").replace(/\s+/g, " ").replace(/[\s|\-–—:]+$/, "").trim();
        return t || title || "";
    }

    // Bring a player's window forward. MPRIS Raise() only makes the app show
    // what's playing (a browser switches to the tab), and apps rarely ask
    // the compositor for focus themselves; so then find the app's window
    // and activate it via foreign-toplevel, which (in Hyprland, niri, sway)
    // focuses it and switches to its workspace. Done after a short delay so
    // the browser's window title has followed the newly selected tab.
    function focus(p: MprisPlayer) {
        if (p.canRaise)
            p.raise();
        focusTarget = p;
        focusTimer.restart();
    }
    property MprisPlayer focusTarget: null

    Timer {
        id: focusTimer

        interval: 300
        onTriggered: {
            root.windowFor(root.focusTarget)?.activate();
            root.focusTarget = null;
        }
    }

    // The player's window: toplevels whose app id matches its desktop entry
    // (directly, or both resolving to the same entry); with several (more
    // than one browser window), the one titled with the track, else the
    // focused one, else the first.
    function windowFor(p: MprisPlayer): var {
        if (!p)
            return null;
        const entry = p.desktopEntry ? DesktopEntries.heuristicLookup(p.desktopEntry) : null;
        const ids = [p.desktopEntry, entry?.id, entry?.startupClass].filter(x => x).map(x => x.toLowerCase().replace(/\.desktop$/, ""));
        const wins = ToplevelManager.toplevels.values.filter(t => {
            const app = (t.appId ?? "").toLowerCase();
            if (!app)
                return false;
            if (ids.includes(app))
                return true;
            const e = entry ? DesktopEntries.heuristicLookup(t.appId) : null;
            return e !== null && e.id === entry.id;
        });
        const title = (p.trackTitle ?? "").toLowerCase();
        return wins.find(t => title !== "" && (t.title ?? "").toLowerCase().includes(title)) ?? wins.find(t => t.activated) ?? wins[0] ?? null;
    }

    // App name for a player: its desktop entry's name, else MPRIS identity.
    function appName(p: MprisPlayer): string {
        if (!p)
            return "";
        const entry = p.desktopEntry ? DesktopEntries.heuristicLookup(p.desktopEntry) : null;
        return entry?.name || p.identity || "Media";
    }
    function appIcon(p: MprisPlayer): string {
        const entry = p?.desktopEntry ? DesktopEntries.heuristicLookup(p.desktopEntry) : null;
        return entry?.icon || p?.desktopEntry || "";
    }
}
