import QtQuick
import qs.Common
import qs.DCommon.Widgets

Item {
    id: root

    required property string keyText
    required property string actionText
    property bool isHeader: false

    width: parent.width
    height: 32

    Rectangle {
        anchors.fill: parent
        color: root.isHeader ? Theme.withAlpha(Theme.primary, 0.08) : "transparent"
        radius: Theme.cornerRadius
    }

    Row {
        anchors.fill: parent
        anchors.leftMargin: Theme.spacingM
        anchors.rightMargin: Theme.spacingM
        spacing: Theme.spacingM

        Item {
            width: 110
            height: parent.height

            StyledText {
                anchors.centerIn: parent
                text: root.keyText
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Bold
                isMonospace: true
                color: Theme.primary
                visible: root.isHeader && root.keyText !== ""
            }

            DKeycap {
                anchors.centerIn: parent
                text: root.keyText
                visible: !root.isHeader && root.keyText !== ""
            }
        }

        StyledText {
            text: root.actionText
            font.pixelSize: Theme.fontSizeMedium
            font.weight: root.isHeader ? Font.Bold : Font.Normal
            color: root.isHeader ? Theme.primary : Theme.surfaceText
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            width: parent.width - 130
        }
    }
}
