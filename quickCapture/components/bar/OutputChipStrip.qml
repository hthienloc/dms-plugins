import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../../shared"

Rectangle {
    id: root

    property var outputs: []
    property string rightClickAction: "copy"
    property color baseColor: Theme.surfaceContainerHigh
    property real stripHeight: 44
    property real chipHeight: 30
    property int chipIconSize: 13
    property int chipSpacing: 5
    property bool showLabelIconBg: false
    property bool showEmptyText: false

    signal outputTriggered(string action, string outputName)

    width: parent.width
    height: stripHeight
    radius: showLabelIconBg ? (Theme.cornerRadiusXL ?? 24) : height / 2
    color: baseColor

    Row {
        id: labelRow
        anchors.left: parent.left
        anchors.leftMargin: Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXS

        Rectangle {
            visible: root.showLabelIconBg
            width: 28
            height: 28
            radius: height / 2
            color: Theme.secondaryContainer
            anchors.verticalCenter: parent.verticalCenter

            DIcon {
                anchors.centerIn: parent
                name: "display_settings"
                size: 15
                color: Theme.onSecondaryContainer
            }
        }

        DIcon {
            visible: !root.showLabelIconBg
            name: "display_settings"
            size: 15
            color: Theme.primary
            anchors.verticalCenter: parent.verticalCenter
        }

        StyledText {
            text: I18n.trFor("quickCapture", "Specific Output")
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Bold
            color: Theme.surfaceText
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    DFlickable {
        anchors.left: labelRow.right
        anchors.leftMargin: Theme.spacingS
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingS
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        contentWidth: chipsRow.implicitWidth
        clip: true
        fadeEdges: false
        showScrollBar: false
        wheelEnabled: false
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds

        Row {
            id: chipsRow
            height: parent.height
            spacing: 6

            Repeater {
                model: root.outputs

                delegate: Rectangle {
                    id: outChip
                    required property var modelData
                    anchors.verticalCenter: parent.verticalCenter
                    width: chipRow.implicitWidth + Theme.spacingM * 2
                    height: root.chipHeight
                    radius: chipMouse.pressed
                        ? (root.showLabelIconBg ? (Theme.cornerRadiusS ?? 8) : (Theme.cornerRadiusXS ?? 6))
                        : (chipMouse.containsMouse ? (Theme.cornerRadiusM ?? 10) : height / 2)
                    color: chipMouse.containsMouse ? Theme.primaryContainer : Theme.surfaceContainerHighest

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

                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: root.chipSpacing

                        DIcon {
                            name: "monitor"
                            size: root.chipIconSize
                            color: chipMouse.containsMouse ? Theme.onPrimaryContainer : Theme.primary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        StyledText {
                            text: outChip.modelData.name + " · " + outChip.modelData.width + "×" + outChip.modelData.height
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: chipMouse.containsMouse ? Theme.onPrimaryContainer : Theme.surfaceText
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: chipMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => root.outputTriggered(mouse.button === Qt.RightButton ? root.rightClickAction : "edit", outChip.modelData.name)
                    }
                }
            }

            StyledText {
                visible: root.showEmptyText && root.outputs.length === 0
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.trFor("quickCapture", "No output available")
                font.pixelSize: Theme.fontSizeSmall
                font.italic: true
                color: Theme.surfaceVariantText
            }
        }
    }
}
