pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.WindowManager
import qs
import qs.components

// Workspace pills via ext-workspace-v1 (Quickshell.WindowManager), so
// switching and state are compositor-agnostic. The active pill stretches and
// fills with primary. Click to switch; scroll to cycle.
//
// Multiple screens: every bar lists every workspace, but "active" means
// shown on *this* bar's screen. ext-workspace marks the visible workspace of
// each output active, so with two screens two are active at once; the one
// on another screen gets a quieter tint instead.
//
// Order: Hyprland's ext-workspace sends no ids or coordinates (only names,
// in creation order), so pills are sorted by Hyprland's own workspace id
// when running under Hyprland, else by coordinates, else numeric name.
//
// Motion, and why it's hand-laid-out rather than a RowLayout of pills that
// each animate their own width:
//  - Pills live in a ListModel patched in place (insert / move / remove).
//    A Repeater over a freshly derived array recreated every pill whenever
//    a workspace appeared or vanished, snapping widths with no animation.
//  - Switching is one animation, `t`, shared by the outgoing and incoming
//    pill: one gets `extra * (1 - t)`, the other `extra * t`. Two separate
//    width animations don't sum to a constant every frame (and the two
//    `active` updates can land in different frames), so the row's total
//    width — and with it the window title and island edge — wobbled.
//  - Positions are rounded cumulatively (each pill spans round(start) to
//    round(end)), so pills sit on whole pixels without the total drifting;
//    rounding each pill separately made everything to the right shimmy.
// New pills grow in from zero width; vanished ones (e.g. the empty
// workspace you just left) shrink out before they're removed.
Item {
    id: root

    // Pill height, passed in by the island. Deriving it from the layout's
    // own height feeds back into implicitWidth and collapses the pills once
    // the island has a fixed width.
    required property real size
    // The bar's screen; null treats every workspace as being on this one.
    property ShellScreen screen: null
    readonly property real gap: Config.gap.small
    // How much wider the active pill is than the others.
    readonly property real extra: Math.round(size * 0.9)

    // name -> Windowset, for the displayed ones.
    readonly property var byName: {
        const m = {};
        for (const w of WindowManager.windowsets)
            if (w.shouldDisplay)
                m[w.name] = w;
        return m;
    }
    // name -> Hyprland workspace id (empty map elsewhere).
    readonly property var hyprIds: {
        const m = {};
        for (const w of Hyprland.workspaces.values)
            m[w.name] = w.id;
        return m;
    }
    // Sort keys of workspaces seen so far, so a pill that is shrinking out
    // (its workspace already gone) keeps its place.
    property var knownOrder: ({})

    function orderKey(name) {
        let k = hyprIds[name];
        if (k === undefined)
            k = byName[name]?.coordinates[0];
        if (k === undefined && /^-?\d+$/.test(name))
            k = Number(name);
        if (k !== undefined) {
            knownOrder[name] = k;
            return k;
        }
        return knownOrder[name] ?? 1e6;
    }
    function compare(a, b) {
        return orderKey(a) - orderKey(b) || a.localeCompare(b);
    }

    // Displayed names in order, as a string so the sync below only runs
    // when the set or order actually changes (not on every active switch).
    readonly property string wanted: Object.keys(byName).sort(compare).join("\n")
    onWantedChanged: Qt.callLater(sync)

    // Only animate pills in after the first fill, not at startup.
    property bool ready: false

    function sync() {
        const want = wanted === "" ? [] : wanted.split("\n");
        // Keep leaving pills in place so they can shrink out.
        const target = want.slice();
        for (let i = 0; i < pills.count; i++) {
            const e = pills.get(i);
            if (!want.includes(e.key) && !target.includes(e.key))
                target.push(e.key);
        }
        target.sort(compare);
        // Pills that left and came back (or are unsorted) are fixed up here.
        for (let i = 0; i < target.length; i++) {
            let j = -1;
            for (let k = i; k < pills.count; k++)
                if (pills.get(k).key === target[i]) {
                    j = k;
                    break;
                }
            if (j === -1)
                pills.insert(i, {
                    key: target[i],
                    leaving: false
                });
            else if (j !== i)
                pills.move(j, i, 1);
            pills.setProperty(i, "leaving", !want.includes(target[i]));
        }
        while (pills.count > target.length)
            pills.remove(pills.count - 1);
        ready = true;
    }
    function finishLeave(key) {
        for (let i = 0; i < pills.count; i++)
            if (pills.get(i).key === key && pills.get(i).leaving) {
                pills.remove(i);
                return;
            }
    }

    // Whether a workspace is on this bar's screen. Workspaces the compositor
    // puts in no group (no projection) count as on every screen.
    function onScreen(w): bool {
        const screens = w?.projection?.screens;
        if (!screen || !screens)
            return true;
        return screens.some(s => s.name === screen.name);
    }

    // --- Active-pill transition -------------------------------------------

    // The active workspace's name; only ever moves to another workspace (a
    // moment with none active, between protocol events, is ignored).
    readonly property string currentActive: {
        for (const w of WindowManager.windowsets)
            if (w.active && w.shouldDisplay && onScreen(w))
                return w.name;
        return "";
    }
    property string fromKey: ""
    property string toKey: ""
    property real t: 1

    onCurrentActiveChanged: {
        if (currentActive === "" || currentActive === toKey)
            return;
        if (!ready || toKey === "") {
            fromKey = toKey = currentActive;
            t = 1;
            return;
        }
        // Interrupted mid-switch: start from whichever pill is wider now.
        fromKey = t >= 0.5 ? toKey : fromKey;
        toKey = currentActive;
        switchAnim.restart();
    }
    Component.onCompleted: {
        sync();
        fromKey = toKey = currentActive;
    }

    NumberAnimation {
        id: switchAnim

        target: root
        property: "t"
        from: 0
        to: 1
        duration: Config.anim.normal
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Config.anim.emphasized
    }

    function emphasis(key) {
        if (key === toKey)
            return fromKey === toKey ? 1 : t;
        return key === fromKey ? 1 - t : 0;
    }

    // --- Layout -------------------------------------------------------------

    // Unrounded start of pill `i` (sum of the slots before it).
    function startOf(i) {
        let s = 0;
        for (let k = 0; k < i; k++)
            s += repeater.itemAt(k)?.rawWidth ?? 0;
        return s;
    }
    // Bumped once the repeater has settled after a pill is added, removed or
    // moved. A pill's index changes *before* the repeater's item list does,
    // so the sum it takes at that moment can include a pill that's going or
    // miss one that's arriving; and if the total comes out the same, nothing
    // re-evaluates it. Pills then sat a slot off (overlapping a neighbour,
    // with a gap at the end) after a temporary workspace came and went.
    // Widths animating still update positions immediately via `total`.
    property int layoutRev: 0
    function relayout() {
        Qt.callLater(() => root.layoutRev++);
    }
    readonly property real total: {
        repeater.count; // re-evaluate when pills are added / removed
        layoutRev;
        return startOf(repeater.count);
    }

    // Each slot carries its gap on the right; drop the last one.
    implicitWidth: Math.max(0, Math.round(total) - gap)
    implicitHeight: size
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: size
    Layout.alignment: Qt.AlignVCenter

    ListModel {
        id: pills
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const sets = root.wanted.split("\n").map(n => root.byName[n]);
            const i = sets.findIndex(w => w?.active && root.onScreen(w));
            const next = sets[i + (event.angleDelta.y < 0 ? 1 : -1)];
            if (next?.canActivate)
                next.activate();
        }
    }

    Repeater {
        id: repeater

        model: pills
        onItemAdded: root.relayout()
        onItemRemoved: root.relayout()

        delegate: Item {
            id: slot

            required property int index
            required property string key
            required property bool leaving

            // Gone (null) once a leaving pill's workspace is destroyed.
            readonly property Windowset ws: root.byName[key] ?? null
            readonly property bool active: key === root.toKey
            // Shown on another screen right now.
            readonly property bool elsewhere: !active && (ws?.active ?? false) && !root.onScreen(ws)
            readonly property string elsewhereOn: elsewhere ? ws.projection.screens.map(s => s.name).join(", ") : ""
            readonly property string iconName: Config.workspaceIcons[key] ?? ""
            readonly property string label: /^-?\d+$/.test(key) ? key : String(root.hyprIds[key] ?? ws?.coordinates[0] ?? key)

            // 0..1: grows in when added after startup, shrinks out when leaving.
            property real presence: 1
            property bool animatePresence: false
            readonly property real rawWidth: presence * (root.size + root.gap + root.extra * root.emphasis(key))

            readonly property real rawX: {
                root.total; // re-evaluate as earlier pills change width
                root.layoutRev; // and once the repeater has settled
                return root.startOf(index);
            }
            onIndexChanged: root.relayout()
            x: Math.round(rawX)
            width: Math.round(rawX + rawWidth) - x
            height: root.size
            clip: true
            opacity: presence

            Component.onCompleted: {
                if (root.ready) {
                    presence = 0;
                    Qt.callLater(() => slot.presence = 1);
                }
                animatePresence = true;
            }
            onLeavingChanged: {
                presence = leaving ? 0 : 1;
                if (leaving)
                    leaveTimer.restart();
                else
                    leaveTimer.stop();
            }

            Behavior on presence {
                enabled: slot.animatePresence

                Anim {
                    easing.bezierCurve: Config.anim.emphasized
                }
            }

            Timer {
                id: leaveTimer

                interval: Config.anim.normal + 50
                onTriggered: root.finishLeave(slot.key)
            }

            Rectangle {
                id: pill

                width: Math.max(0, slot.width - Math.round(root.gap * slot.presence))
                height: root.size
                radius: height / 2
                color: slot.active ? Colors.m3primary : slot.ws?.urgent ? Colors.m3errorContainer : slot.elsewhere ? Colors.m3secondaryContainer : Colors.layerHighest

                Behavior on color {
                    CAnim {}
                }

                // Centred on whole pixels so glyphs don't shimmer while the
                // pill's width animates.
                MaterialIcon {
                    x: Math.round((pill.width - width) / 2)
                    y: Math.round((pill.height - height) / 2)
                    visible: slot.iconName !== ""
                    text: slot.iconName
                    size: Math.round(pill.height * 0.62)
                    fill: slot.active ? 1 : 0
                    color: slot.active ? Colors.m3onPrimary : slot.elsewhere ? Colors.m3onSecondaryContainer : Colors.m3onSurfaceVariant
                }
                StyledText {
                    x: Math.round((pill.width - width) / 2)
                    y: Math.round((pill.height - height) / 2)
                    visible: slot.iconName === ""
                    // Named workspaces without an icon show their number.
                    text: slot.label
                    font.pixelSize: Math.round(pill.height * 0.52)
                    font.weight: slot.active ? Font.DemiBold : Font.Normal
                    color: slot.active ? Colors.m3onPrimary : slot.elsewhere ? Colors.m3onSecondaryContainer : Colors.m3onSurfaceVariant
                }

                StateLayer {
                    color: slot.active ? Colors.m3onPrimary : Colors.m3onSurface
                    tooltip: {
                        const label = /^-?\d+$/.test(slot.key) ? "Workspace " + slot.key : slot.key.charAt(0).toUpperCase() + slot.key.slice(1) + (slot.label !== slot.key ? ` (workspace ${slot.label})` : "");
                        if (slot.active)
                            return label + "  ·  current";
                        return label + (slot.elsewhere ? "  ·  on " + slot.elsewhereOn : "") + "\nClick to switch · scroll to cycle";
                    }
                    onClicked: if (slot.ws?.canActivate) slot.ws.activate()
                }
            }
        }
    }
}
