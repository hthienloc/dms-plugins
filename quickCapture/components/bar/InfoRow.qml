import QtQuick
import qs.Common
import qs.DCommon.Widgets

Item {
    id: infoRow

    property string icon: ""
    property string label: ""
    property string value: ""
    property bool accent: false

    width: parent ? parent.width : 0
    implicitHeight: 20

    Row {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXS

        DIcon {
            name: infoRow.icon
            size: 14
            color: infoRow.accent ? Theme.primary : Theme.surfaceVariantText
            anchors.verticalCenter: parent.verticalCenter
        }

        StyledText {
            text: infoRow.label
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    StyledText {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, parent.width - 105)
        text: infoRow.value
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.Medium
        color: infoRow.accent ? Theme.surfaceText : Theme.surfaceVariantText
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
    }
}
