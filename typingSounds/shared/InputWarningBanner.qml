import QtQuick
import qs.Common
import qs.DCommon.Widgets

Rectangle {
    id: banner

    required property string text
    property bool active: false

    width: parent ? parent.width : 0
    height: warningRow.implicitHeight + Theme.spacingM * 2
    radius: Theme.cornerRadius
    color: Theme.withAlpha(Theme.warning, 0.12)
    border.color: Theme.withAlpha(Theme.warning, 0.3)
    border.width: 1
    visible: active

    Row {
        id: warningRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Theme.spacingM
        spacing: Theme.spacingM

        DIcon {
            name: "warning"
            size: Theme.iconSizeSmall
            color: Theme.warning
            anchors.verticalCenter: parent.verticalCenter
        }

        StyledText {
            width: parent.width - Theme.iconSizeSmall - Theme.spacingM
            text: banner.text
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.warning
            wrapMode: Text.WordWrap
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
