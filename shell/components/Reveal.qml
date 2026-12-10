import QtQuick
import qs

// Shows/hides one child by animating its size (plus a fade) instead of
// toggling `visible`. In a layout this makes neighbours slide over smoothly,
// rather than everything snapping and a container's own size animation
// squeezing the content while it settles. Size changes of the child itself
// (a longer title, a list gaining rows) animate the same way.
//
// Horizontal (default) animates width, for rows; `vertical: true` animates
// height and stretches the child to the Reveal's width, for columns.
//
// The gap to a neighbour is part of the animated size (`leading` /
// `trailing`), so use these in a layout with `spacing: 0`; a layout gap
// would otherwise pop in and out at the ends of the animation.
//
//   Reveal { shown: UiState.dnd; trailing: 8; MaterialIcon { … } }
//   Reveal { vertical: true; shown: open; leading: 8; Layout.fillWidth: true; WifiList {} }
Item {
    id: root

    property bool shown: true
    property bool vertical: false
    property real leading: 0
    property real trailing: 0
    default property Item item

    readonly property real fullSize: !item ? 0 : (vertical ? item.implicitHeight : item.implicitWidth) + leading + trailing

    // Horizontal: let the layout narrow the child below its natural width
    // (it should then elide, e.g. a window title), instead of clipping it.
    property bool squeeze: false

    implicitWidth: vertical ? (item?.implicitWidth ?? 0) : (shown ? fullSize : 0)
    implicitHeight: vertical ? (shown ? fullSize : 0) : (item?.implicitHeight ?? 0)
    // Out of the layout entirely once fully collapsed.
    visible: (vertical ? implicitHeight : implicitWidth) > 0.5

    // Clip only along the animated axis. The clip area extends past the
    // Reveal on the other axis, so content that overflows its chip
    // vertically (a 22 px ring in an 18 px bar row) isn't cut off.
    Item {
        id: clipper

        readonly property real overflow: 64

        x: root.vertical ? -overflow : 0
        y: root.vertical ? 0 : -overflow
        width: root.width + (root.vertical ? overflow * 2 : 0)
        height: root.height + (root.vertical ? 0 : overflow * 2)
        clip: true
    }

    // Bound once the Reveal (and with it a child declared inline) is fully
    // created. `item` is assigned mid-creation, before the child's own
    // bindings have run, so binding its width straight away read an
    // implicitWidth that was still being worked out; it changed during the
    // read and Qt reported a binding loop at startup.
    property bool completed: false
    Component.onCompleted: {
        completed = true;
        bindItem();
    }
    onItemChanged: {
        if (item)
            item.parent = clipper;
        if (completed)
            bindItem();
    }

    function bindItem() {
        if (!item)
            return;
        const it = item;
        const o = clipper.overflow;
        it.x = Qt.binding(() => root.vertical ? o : root.leading);
        it.y = Qt.binding(() => root.vertical ? root.leading : o + (root.height - it.height) / 2);
        it.width = Qt.binding(() => root.vertical ? root.width : root.squeeze ? Math.max(0, Math.min(it.implicitWidth, root.width - root.leading - root.trailing)) : it.implicitWidth);
        // Horizontal: take the Reveal's height (only differs from the child's
        // own when the layout stretches the Reveal, e.g. pill-shaped chips
        // that fill a bar island's height).
        // Never squash it below its own height, though: a child taller than
        // the bar row (the media chip's ring) stays centred and overflows
        // evenly, instead of its layout pinning content to the top.
        it.height = Qt.binding(() => root.vertical ? it.implicitHeight : Math.max(root.height, it.implicitHeight));
    }

    Behavior on implicitWidth {
        enabled: !root.vertical

        Anim {
            easing.bezierCurve: Config.anim.emphasized
        }
    }
    Behavior on implicitHeight {
        enabled: root.vertical

        Anim {
            easing.bezierCurve: Config.anim.emphasized
        }
    }

    // The child keeps its full size and is revealed by the clip, fading in
    // as it opens and out as it closes.
    opacity: shown ? 1 : 0

    Behavior on opacity {
        Anim {}
    }
}
