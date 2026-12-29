import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Widgets

Rectangle {
    id: root

    property string currentRatio: "" // "" = Free, "1:1", "4:3", "16:9", "3:2"
    readonly property var ratioOptions: [
        {
            label: I18n.trFor("quickCapture", "Free"),
            value: ""
        },
        {
            label: "1:1",
            value: "1:1"
        },
        {
            label: "4:3",
            value: "4:3"
        },
        {
            label: "16:9",
            value: "16:9"
        },
        {
            label: "3:2",
            value: "3:2"
        }
    ]

    signal ratioSelected(string ratio)
    signal resetRequested
    signal cancelRequested
    signal doneRequested

    implicitHeight: 44
    implicitWidth: mainRow.implicitWidth + 24
    radius: 22
    color: Qt.rgba(Theme.surfaceContainerHigh.r, Theme.surfaceContainerHigh.g, Theme.surfaceContainerHigh.b, 0.95)
    border.color: Qt.rgba(Theme.outlineVariant.r, Theme.outlineVariant.g, Theme.outlineVariant.b, 0.35)
    border.width: 1

    // Prevent clicks from falling through to canvas
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: {}
    }

    RowLayout {
        id: mainRow
        anchors.centerIn: parent
        spacing: 6

        // Aspect ratio pill group
        DButtonGroup {
            id: ratioGroup
            size: "small"
            buttonHeight: 30
            minButtonWidth: 40
            checkEnabled: false
            selectionMode: "single"
            model: root.ratioOptions.map(opt => opt.label)
            currentIndex: {
                const idx = root.ratioOptions.findIndex(opt => opt.value === root.currentRatio);
                return idx >= 0 ? idx : 0;
            }
            onSelectionChanged: (index, selected) => {
                if (selected && index >= 0 && index < root.ratioOptions.length) {
                    const nextRatio = root.ratioOptions[index].value;
                    if (nextRatio !== root.currentRatio)
                        root.ratioSelected(nextRatio);
                }
            }
        }

        // Divider
        ToolbarSeparator {
            Layout.leftMargin: 2
            Layout.rightMargin: 2
            vertical: true
        }

        // Reset button
        DButton {
            iconName: "refresh"
            iconSize: 16
            text: I18n.trFor("quickCapture", "Reset")
            buttonHeight: 30
            horizontalPadding: 10
            minimumWidth: 0
            backgroundColor: "transparent"
            textColor: Theme.surfaceText
            onClicked: root.resetRequested()
        }

        // Divider
        ToolbarSeparator {
            Layout.leftMargin: 2
            Layout.rightMargin: 2
            vertical: true
        }

        // Cancel button
        DButton {
            text: I18n.trFor("quickCapture", "Cancel")
            buttonHeight: 30
            horizontalPadding: 10
            minimumWidth: 0
            backgroundColor: "transparent"
            textColor: Theme.surfaceVariantText
            onClicked: root.cancelRequested()
        }

        // Done button
        DButton {
            iconName: "check"
            iconSize: 16
            text: I18n.trFor("quickCapture", "Done")
            buttonHeight: 30
            horizontalPadding: 10
            minimumWidth: 0
            backgroundColor: Theme.primary
            textColor: Theme.onPrimary
            onClicked: root.doneRequested()
        }
    }
}
