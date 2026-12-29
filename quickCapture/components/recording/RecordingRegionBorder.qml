import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common

Variants {
    id: root

    required property var recordingController

    model: Quickshell.screens
    delegate: PanelWindow {
        id: overlayWin
        required property var modelData
        screen: modelData

        visible: root.recordingController
                 && (root.recordingController.isRecording || root.recordingController.recordingState === "starting")
                 && root.recordingController.showRegionBorder
                 && root.recordingController.activeRecordingMode === "region"
                 && root.recordingController.regionW > 0
                 && root.recordingController.regionH > 0
        color: "transparent"

        WlrLayershell.namespace: "dms:quick-capture-region-overlay"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusiveZone: -1
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        // Use an off-screen 1x1 input mask because an empty Region {} may be ignored by some compositors.
        mask: Region { x: -10; y: -10; width: 1; height: 1 }

        anchors {
            left: true
            right: true
            top: true
            bottom: true
        }

        readonly property real screenOriginX: modelData?.x ?? modelData?.geometry?.x ?? 0
        readonly property real screenOriginY: modelData?.y ?? modelData?.geometry?.y ?? 0

        Rectangle {
            id: borderRect
            readonly property int padding: 4

            // Position relative to current screen, padded outward by 4px so border isn't recorded
            x: (root.recordingController ? root.recordingController.regionX : 0) - padding - overlayWin.screenOriginX
            y: (root.recordingController ? root.recordingController.regionY : 0) - padding - overlayWin.screenOriginY
            width: (root.recordingController ? root.recordingController.regionW : 0) + (padding * 2)
            height: (root.recordingController ? root.recordingController.regionH : 0) + (padding * 2)
            color: "transparent"

            visible: (x + width > 0) && (x < modelData.width) && (y + height > 0) && (y < modelData.height)

            DashedRegionCanvas {
                id: borderCanvas

                Connections {
                    target: root.recordingController
                    function onRegionGeometryChanged() { borderCanvas.requestPaint(); }
                }
            }

            readonly property bool isPaused: root.recordingController ? root.recordingController.isPaused : false

            opacity: isPaused ? 0.15 : pulseValue

            Behavior on opacity {
                enabled: borderRect.isPaused
                NumberAnimation { duration: Theme.mediumDuration; easing.type: Easing.OutQuad }
            }

            property real pulseValue: 0.15

            SequentialAnimation on pulseValue {
                running: overlayWin.visible && !borderRect.isPaused
                loops: Animation.Infinite
                NumberAnimation { from: 0.15; to: 0.6; duration: 1500; easing.type: Easing.InOutQuad }
                NumberAnimation { from: 0.6; to: 0.15; duration: 1500; easing.type: Easing.InOutQuad }
            }
        }
    }
}
