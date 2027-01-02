import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets

Row {
    id: row

    required property string label
    required property real labelWidth
    property string value: ""
    property color valueColor: Theme.surfaceText
    property bool valueBold: false
    property bool copyable: false
    property string copyTaskId: "copy-ip"
    property string copyTooltip: ""
    property bool showPlaceholder: false
    property string placeholderText: "----"

    readonly property bool showCopyValue: copyable && !showPlaceholder && value !== ""

    width: parent ? parent.width : 0

    StyledText {
        text: row.label
        font.pixelSize: Theme.fontSizeMedium
        color: Theme.surfaceVariantText
        width: row.labelWidth
        anchors.verticalCenter: parent.verticalCenter
    }

    Row {
        spacing: Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter
        visible: row.showCopyValue

        StyledText {
            text: row.value
            font.pixelSize: Theme.fontSizeMedium
            color: row.valueColor
            font.bold: row.valueBold
            width: Math.min(implicitWidth, Math.max(0, row.width - row.labelWidth - Theme.iconSize - Theme.spacingS))
            elide: Text.ElideRight
            anchors.verticalCenter: parent.verticalCenter
        }

        DActionButton {
            iconName: "content_copy"
            iconSize: Theme.iconSizeSmall - 2
            iconColor: Theme.primary
            buttonSize: Theme.buttonHeightXXS
            anchors.verticalCenter: parent.verticalCenter
            tooltipText: row.copyTooltip
            onClicked: {
                Proc.runCommand(row.copyTaskId, ["dms", "cl", "copy", row.value], function() {
                    if (typeof ToastService !== "undefined" && ToastService)
                        ToastService.showInfo(I18n.trFor("ipIndicator", "Copied to clipboard"));
                });
            }
        }
    }

    StyledText {
        text: row.showPlaceholder ? row.placeholderText : row.value
        font.pixelSize: Theme.fontSizeMedium
        color: row.valueColor
        font.bold: row.valueBold && !row.showPlaceholder
        width: Math.max(0, row.width - row.labelWidth)
        elide: Text.ElideRight
        visible: !row.showCopyValue
        anchors.verticalCenter: parent.verticalCenter
    }
}
