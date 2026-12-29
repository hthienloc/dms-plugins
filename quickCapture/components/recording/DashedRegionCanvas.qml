import QtQuick
import QtQuick.Shapes
import qs.Common

Shape {
    id: root

    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer

    readonly property real strokeWidth: 2.5
    readonly property real inset: strokeWidth / 2
    readonly property real bw: Math.max(0, width - strokeWidth)
    readonly property real bh: Math.max(0, height - strokeWidth)
    readonly property real r: Math.max(0, Math.min(8, Math.min(bw, bh) / 2))

    ShapePath {
        strokeColor: Theme.primary
        strokeWidth: root.strokeWidth
        fillColor: "transparent"
        strokeStyle: ShapePath.DashLine
        dashPattern: [6 / root.strokeWidth, 5 / root.strokeWidth]
        capStyle: ShapePath.FlatCap

        startX: root.inset + root.r
        startY: root.inset

        PathLine { x: root.inset + root.bw - root.r; y: root.inset }
        PathQuad { x: root.inset + root.bw; y: root.inset + root.r; controlX: root.inset + root.bw; controlY: root.inset }
        PathLine { x: root.inset + root.bw; y: root.inset + root.bh - root.r }
        PathQuad { x: root.inset + root.bw - root.r; y: root.inset + root.bh; controlX: root.inset + root.bw; controlY: root.inset + root.bh }
        PathLine { x: root.inset + root.r; y: root.inset + root.bh }
        PathQuad { x: root.inset; y: root.inset + root.bh - root.r; controlX: root.inset; controlY: root.inset + root.bh }
        PathLine { x: root.inset; y: root.inset + root.r }
        PathQuad { x: root.inset + root.r; y: root.inset; controlX: root.inset; controlY: root.inset }
    }
}
