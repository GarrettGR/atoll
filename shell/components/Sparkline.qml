import QtQuick
import qs

// Minimal area sparkline. `values` is an array of numbers (NaN gaps are
// skipped); the y-range is 0..max, where max is fixed or auto-scaled.
Canvas {
    id: root

    property var values: []
    property real max: NaN // NaN = auto
    property color color: Colors.m3primary

    onValuesChanged: requestPaint()
    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const v = (values ?? []).filter(x => !isNaN(x));
        if (v.length < 2)
            return;
        const top = isNaN(max) ? Math.max(...v) * 1.15 || 1 : max;
        const dx = width / (v.length - 1);
        const y = x => height - Math.max(0, Math.min(1, x / top)) * (height - 2) - 1;

        ctx.beginPath();
        ctx.moveTo(0, y(v[0]));
        for (let i = 1; i < v.length; i++)
            ctx.lineTo(i * dx, y(v[i]));
        ctx.lineWidth = 1.5;
        ctx.strokeStyle = root.color;
        ctx.stroke();

        ctx.lineTo(width, height);
        ctx.lineTo(0, height);
        ctx.closePath();
        const g = ctx.createLinearGradient(0, 0, 0, height);
        g.addColorStop(0, Qt.rgba(root.color.r, root.color.g, root.color.b, 0.35));
        g.addColorStop(1, Qt.rgba(root.color.r, root.color.g, root.color.b, 0));
        ctx.fillStyle = g;
        ctx.fill();
    }
}
