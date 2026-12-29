import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../../shared"

Rectangle {
    id: tile

    required property var modelData
    property int columns: 4
    property real tileHeight: 74
    property bool highlighted: false
    property bool showPin: true
    property string rightClickAction: "copy"
    property color baseColor: Theme.surfaceContainerHigh
    property real contentSpacing: 4
    property real pillWidth: M3E.tileIconPillWidth
    property real pillActiveWidth: M3E.tileIconPillActiveWidth
    property real pillHeight: M3E.tileIconPillHeight
    property int iconSize: Theme.iconSize - 4
    property int pinSize: 22
    property int pinIconSize: 12
    property int pinMargin: 4

    signal triggered(string action)

    readonly property bool canShowPin: showPin && rightClickAction !== "float"
    readonly property bool hovered: tileArea.containsMouse || pinMouse.containsMouse
    readonly property bool pressed: tileArea.pressed

    width: (parent.width - parent.spacing * (columns - 1)) / columns
    height: tileHeight
    radius: M3E.tileRadius(pressed, hovered, highlighted)
    color: highlighted
        ? (hovered ? Theme.blend(Theme.primaryContainer, Theme.primary, M3E.activeBlendFactor) : Theme.primaryContainer)
        : (hovered ? Theme.secondaryContainer : baseColor)
    border.width: highlighted || hovered ? 1 : 0
    border.color: highlighted
        ? Theme.withAlpha(Theme.primary, hovered ? 0.55 : 0.28)
        : Theme.withAlpha(Theme.primary, 0.35)
    scale: pressed ? M3E.tilePressScale : 1.0

    Behavior on radius {
        NumberAnimation {
            duration: M3E.spatialFastMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: M3E.curveFastSpatial
        }
    }
    Behavior on scale {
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

    Column {
        anchors.centerIn: parent
        width: parent.width - Theme.spacingS * 2
        spacing: tile.contentSpacing

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: tile.hovered || tile.highlighted ? tile.pillActiveWidth : tile.pillWidth
            height: tile.pillHeight
            radius: M3E.iconPillRadius(tile.pressed, tile.hovered, height)
            color: tile.highlighted || tile.hovered ? Theme.primary : Theme.surfaceContainerHighest

            Behavior on width {
                NumberAnimation {
                    duration: M3E.spatialFastMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: M3E.curveFastSpatial
                }
            }
            Behavior on radius {
                NumberAnimation {
                    duration: M3E.spatialFastMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: M3E.curveFastSpatial
                }
            }
            Behavior on color {
                ColorAnimation {
                    duration: M3E.effectsFastMs
                }
            }

            DIcon {
                anchors.centerIn: parent
                name: tile.modelData.icon
                size: tile.iconSize
                color: tile.highlighted || tile.hovered ? Theme.onPrimary : Theme.surfaceText
                Behavior on color {
                    ColorAnimation {
                        duration: M3E.effectsFastMs
                    }
                }
            }
        }

        StyledText {
            text: tile.modelData.label
            font.pixelSize: Theme.fontSizeSmall
            font.weight: tile.hovered || tile.highlighted ? Font.Bold : Font.Medium
            color: tile.highlighted
                ? Theme.onPrimaryContainer
                : (tile.hovered ? Theme.onSecondaryContainer : Theme.surfaceText)
            width: parent.width
            anchors.horizontalCenter: parent.horizontalCenter
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
    }

    DRipple {
        id: tileRipple
        anchors.fill: parent
        rippleColor: tile.highlighted ? Theme.onPrimaryContainer : Theme.primary
        cornerRadius: tile.radius
        clip: true
    }

    MouseArea {
        id: tileArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => tileRipple.trigger(mouse.x, mouse.y)
        onClicked: mouse => tile.triggered(mouse.button === Qt.RightButton ? tile.rightClickAction : "edit")
    }

    Rectangle {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: tile.pinMargin
        width: tile.pinSize
        height: tile.pinSize
        radius: pinMouse.pressed ? M3E.pressRadiusXS : height / 2
        color: pinMouse.containsMouse ? Theme.tertiaryContainer : Theme.withAlpha(Theme.surfaceContainerHighest, 0.92)
        opacity: tile.canShowPin && tile.hovered ? 1 : 0
        scale: tile.canShowPin && tile.hovered ? (pinMouse.containsMouse ? M3E.pinHoverScale : 1.0) : M3E.pinHiddenScale
        visible: opacity > 0.01
        z: 2

        Behavior on opacity {
            NumberAnimation {
                duration: M3E.effectsFastMs
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: M3E.spatialFastMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: M3E.curveFastSpatial
            }
        }
        Behavior on radius {
            NumberAnimation {
                duration: M3E.spatialFastMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: M3E.curveFastSpatial
            }
        }

        DIcon {
            anchors.centerIn: parent
            name: "keep"
            size: tile.pinIconSize
            color: pinMouse.containsMouse ? Theme.onTertiaryContainer : Theme.surfaceVariantText
        }

        MouseArea {
            id: pinMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.triggered("float")
        }
    }
}
