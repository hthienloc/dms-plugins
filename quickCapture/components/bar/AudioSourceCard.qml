import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../../shared"

Rectangle {
    id: root

    property bool active: false
    property string iconOn: "mic"
    property string iconOff: "mic_off"
    property var options: []
    property string currentValue: ""
    property string offLabel: ""
    readonly property string currentLabel: sourceRow.currentLabel

    signal toggled
    signal valueSelected(string value)

    width: parent.width
    height: 52
    color: Theme.surfaceContainerHigh

    Item {
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 6

        AudioSourceRow {
            id: sourceRow
            anchors.verticalCenter: parent.verticalCenter
            active: root.active
            iconOn: root.iconOn
            iconOff: root.iconOff
            options: root.options
            currentValue: root.currentValue
            onToggled: root.toggled()
            onValueSelected: value => root.valueSelected(value)
        }

        Rectangle {
            visible: !sourceRow.active
            anchors.left: parent.left
            anchors.leftMargin: 40 + Theme.spacingS
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 40
            radius: Theme.cornerRadiusM ?? 12
            color: offArea.containsMouse ? Theme.surfaceContainerHighest : "transparent"

            StyledText {
                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                text: root.offLabel
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.surfaceVariantText
            }

            MouseArea {
                id: offArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggled()
            }
        }
    }
}
