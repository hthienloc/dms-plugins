import QtQuick
import qs.Common

Canvas {
    id: canvas

    anchors.fill: parent

    onPaint: {
        var ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        ctx.strokeStyle = Theme.primary;
        ctx.lineWidth = 2.5;
        ctx.setLineDash([6, 5]);

        var strokeOffset = 1.25;
        var bx = strokeOffset;
        var by = strokeOffset;
        var bw = width - (strokeOffset * 2);
        var bh = height - (strokeOffset * 2);
        var r = 8;

        if (bw < r * 2 || bh < r * 2) {
            r = Math.max(0, Math.min(bw, bh) / 2);
        }

        ctx.beginPath();
        ctx.moveTo(bx + r, by);
        ctx.lineTo(bx + bw - r, by);
        ctx.quadraticCurveTo(bx + bw, by, bx + bw, by + r);
        ctx.lineTo(bx + bw, by + bh - r);
        ctx.quadraticCurveTo(bx + bw, by + bh, bx + bw - r, by + bh);
        ctx.lineTo(bx + r, by + bh);
        ctx.quadraticCurveTo(bx, by + bh, bx, by + bh - r);
        ctx.lineTo(bx, by + r);
        ctx.quadraticCurveTo(bx, by, bx + r, by);
        ctx.closePath();
        ctx.stroke();
    }

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onVisibleChanged: {
        if (visible)
            requestPaint();
    }

    Connections {
        target: Theme
        function onPrimaryChanged() {
            canvas.requestPaint();
        }
    }
}
