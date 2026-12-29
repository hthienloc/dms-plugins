import QtQuick
import qs.Common
import qs.DCommon.Widgets

Rectangle {
    id: root

    property string iconName: ""
    property string title: ""
    property string subtitle: ""
    property bool active: false
    property color activeColor: Theme.primary
    property color activeContentColor: Theme.primaryText
    property color borderColor: "transparent"
    property real borderWidth: 0
    property color textColor: Theme.surfaceText
    property real titleFontSize: Theme.fontSizeSmall
    property real volumeProgress: 0.0 // from 0.0 to 1.0
    property real arcSize: 44
    property real iconSize: 22
    property real tileRadius: 16

    signal clicked()
    signal pressAndHold()
    signal scrollUp()
    signal scrollDown()

    radius: root.tileRadius
    color: root.active
        ? root.activeColor
        : (tileMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)
    border.color: borderColor
    border.width: borderWidth

    Behavior on color { ColorAnimation { duration: 150 } }

    Column {
        anchors.centerIn: parent
        spacing: Theme.spacingXS

        DRingGauge {
            id: arcContainer
            width: root.arcSize
            height: root.arcSize
            anchors.horizontalCenter: parent.horizontalCenter
            value: Math.max(0.0, Math.min(1.0, root.volumeProgress))
            startAngle: 135
            spanAngle: 270
            strokeWidth: Math.max(2.5, root.arcSize * 0.075)
            ringColor: root.active
                ? root.activeContentColor
                : Theme.withAlpha(Theme.surfaceVariantText, 0.75)
            trackColor: root.active
                ? Theme.withAlpha(root.activeContentColor, 0.25)
                : Theme.withAlpha(Theme.surfaceVariantText, 0.22)

            DIcon {
                name: root.iconName
                size: root.iconSize
                anchors.centerIn: parent
                color: root.active ? root.activeContentColor : Theme.surfaceVariantText
            }
        }

        StyledText {
            text: root.title
            font.pixelSize: root.titleFontSize
            font.weight: Font.Medium
            color: root.active ? root.activeContentColor : Theme.surfaceVariantText
            anchors.horizontalCenter: parent.horizontalCenter
            elide: Text.ElideRight
            width: root.width - Theme.spacingS
            horizontalAlignment: Text.AlignHCenter
        }
    }

    MouseArea {
        id: tileMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
        onPressAndHold: root.pressAndHold()
        onWheel: (wheel) => {
            if (wheel.angleDelta.y > 0) root.scrollUp();
            else root.scrollDown();
        }
    }
}
