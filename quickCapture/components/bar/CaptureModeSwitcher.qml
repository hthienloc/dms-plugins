import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../../shared"

Row {
    id: modeSwitcher

    required property var widget
    property bool videoMode: false
    property bool isRecording: false
    property color unselectedColor: Theme.surfaceContainerHigh

    height: 36
    spacing: M3E.groupGap

    property real activeFrac: videoMode ? 1.0 : 0.0
    Behavior on activeFrac {
        NumberAnimation {
            duration: M3E.spatialFastMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: M3E.curveFastSpatial
        }
    }

    readonly property real availW: Math.max(0, width - spacing)
    readonly property real leftW: Math.round(availW * (0.68 - 0.36 * activeFrac))
    readonly property real rightW: Math.max(0, availW - leftW)

    Repeater {
        model: [
            {
                mode: "photo",
                icon: "photo_camera",
                label: I18n.trFor("quickCapture", "Screenshot"),
                isFirst: true
            },
            {
                mode: "video",
                icon: "videocam",
                label: modeSwitcher.isRecording
                    ? I18n.trFor("quickCapture", "Recording...")
                    : I18n.trFor("quickCapture", "Screen Recording"),
                isFirst: false
            }
        ]

        delegate: Rectangle {
            id: segment
            required property var modelData
            readonly property bool selected: modeSwitcher.widget.widgetMode === modelData.mode
            readonly property bool activeRec: modelData.mode === "video" && modeSwitcher.isRecording
            readonly property color activeBg: activeRec ? Theme.error : Theme.primary
            readonly property color activeFg: activeRec ? (Theme.onError ?? Theme.background) : Theme.onPrimary
            readonly property real pillR: height / 2
            readonly property real seamR: M3E.innerR
            readonly property real pressR: M3E.pressRadiusS

            width: modelData.isFirst ? modeSwitcher.leftW : modeSwitcher.rightW
            height: modeSwitcher.height
            clip: true
            color: selected
                ? activeBg
                : (segmentArea.containsMouse ? Theme.secondaryContainer : modeSwitcher.unselectedColor)

            topLeftRadius: segmentArea.pressed ? pressR : (selected || modelData.isFirst ? pillR : seamR)
            bottomLeftRadius: segmentArea.pressed ? pressR : (selected || modelData.isFirst ? pillR : seamR)
            topRightRadius: segmentArea.pressed ? pressR : (selected || !modelData.isFirst ? pillR : seamR)
            bottomRightRadius: segmentArea.pressed ? pressR : (selected || !modelData.isFirst ? pillR : seamR)

            Behavior on topLeftRadius {
                NumberAnimation {
                    duration: M3E.spatialFastMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: M3E.curveFastSpatial
                }
            }
            Behavior on bottomLeftRadius {
                NumberAnimation {
                    duration: M3E.spatialFastMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: M3E.curveFastSpatial
                }
            }
            Behavior on topRightRadius {
                NumberAnimation {
                    duration: M3E.spatialFastMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: M3E.curveFastSpatial
                }
            }
            Behavior on bottomRightRadius {
                NumberAnimation {
                    duration: M3E.spatialFastMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: M3E.curveFastSpatial
                }
            }
            Behavior on color {
                ColorAnimation {
                    duration: M3E.effectsMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: M3E.curveEffects
                }
            }

            Row {
                anchors.centerIn: parent
                spacing: 6

                DIcon {
                    name: segment.modelData.icon
                    size: Theme.iconSizeSmall
                    color: segment.selected ? segment.activeFg : (segmentArea.containsMouse ? Theme.onSecondaryContainer : Theme.surfaceVariantText)
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    visible: segment.selected
                    width: Math.min(implicitWidth, Math.max(0, segment.width - Theme.iconSizeSmall - 24))
                    text: segment.modelData.label
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Bold
                    color: segment.activeFg
                    elide: Text.ElideRight
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: segmentArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: modeSwitcher.widget.setWidgetMode(segment.modelData.mode)
            }
        }
    }
}
