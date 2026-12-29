import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Constants.js" as Constants

PopoverSurface {
    id: popoverRoot

    property var presetsList: []
    property bool editMode: false
    onClosed: popoverRoot.editMode = false

    signal presetSelected(var preset)
    signal saveCurrentAsPreset()
    signal deletePreset(string presetId)
    signal updatePresetWithCurrent(string presetId)
    signal renamePreset(string presetId, string newName)

    width: 260
    height: Math.min(320, contentColumn.implicitHeight + Theme.spacingS * 2)
    HoverHandler {
        id: popoverHoverHandler
        onHoveredChanged: {
            if (hovered) {
                popoverRoot.stopCloseTimer();
            } else {
                popoverRoot.startCloseTimer();
            }
        }
    }

    Column {
        id: contentColumn
        width: parent.width - Theme.spacingS * 2
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Theme.spacingS
        spacing: Theme.spacingS

        // Header Row
        Item {
            width: parent.width
            height: 24

            StyledText {
                text: I18n.trFor("quickCapture", "Background Presets")
                font.pixelSize: Theme.fontSizeSmall
                font.bold: true
                color: Theme.surfaceText
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Constants.spacingCompact

                // Edit Mode Toggle Button
                DActionButton {
                    iconName: "edit"
                    buttonSize: 24
                    iconSize: 14
                    circular: false
                    backgroundColor: popoverRoot.editMode ? Theme.withAlpha(Theme.error, 0.25) : "transparent"
                    iconColor: popoverRoot.editMode ? Theme.error : Theme.surfaceText
                    tooltipText: I18n.trFor("quickCapture", "Edit")
                    onClicked: popoverRoot.editMode = !popoverRoot.editMode
                }

                // Save Current Preset Button
                DButton {
                    iconName: "add"
                    iconSize: 12
                    text: I18n.trFor("quickCapture", "Save")
                    buttonHeight: 22
                    horizontalPadding: 8
                    minimumWidth: 0
                    backgroundColor: Theme.withAlpha(Theme.primary, 0.14)
                    textColor: Theme.primary
                    onClicked: popoverRoot.saveCurrentAsPreset()
                }
            }
        }

        // Scrollable list of preset cards
        DFlickable {
            id: presetsScrollView
            width: parent.width
            height: Math.min(240, presetsColumn.implicitHeight)
            contentHeight: presetsColumn.implicitHeight
            clip: true
            fadeEdges: false

            Column {
                id: presetsColumn
                width: presetsScrollView.width
                spacing: Constants.spacingCompact

                Repeater {
                    model: popoverRoot.presetsList
                    delegate: Rectangle {
                        width: presetsColumn.width
                        height: 38
                        radius: Theme.cornerRadius - 2
                        color: popoverRoot.editMode 
                            ? Theme.withAlpha(Theme.error, 0.08) 
                            : (cardMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.12) : Theme.withAlpha(Theme.surfaceText, 0.04))
                        border.color: popoverRoot.editMode ? Theme.error : (cardMouse.containsMouse ? Theme.primary : "transparent")
                        border.width: popoverRoot.editMode ? 1.5 : 1

                        Item {
                            anchors.fill: parent
                            anchors.margins: 6

                            // Dual Swatches (2 Color Circles)
                            Item {
                                id: swatchesItem
                                width: 30
                                height: 20
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter

                                // Color Slot 1 (Primary / Start / Solid)
                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    x: 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: modelData.mode === "solid" ? (modelData.solidColor || Theme.primary) : (modelData.gradientStart || Theme.primary)
                                    border.color: Theme.withAlpha(Theme.outline, 0.3)
                                    border.width: 1
                                    z: 1
                                }

                                // Color Slot 2 (Secondary / End / Empty for Solid)
                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    x: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: (modelData.mode === "gradient" || modelData.mode === "radial" || modelData.mode === "conic")
                                           ? (modelData.gradientEnd || Theme.secondary)
                                           : "transparent"
                                    border.color: Theme.withAlpha(Theme.outline, 0.3)
                                    border.width: 1
                                    z: 0

                                    DIcon {
                                        name: "close"
                                        size: 10
                                        color: Theme.withAlpha(Theme.surfaceText, 0.25)
                                        anchors.centerIn: parent
                                        visible: modelData.mode === "solid"
                                    }
                                }
                            }

                            // Preset Name & Info
                            Column {
                                id: textColumn
                                anchors.left: swatchesItem.right
                                anchors.leftMargin: Theme.spacingS
                                anchors.right: popoverRoot.editMode ? editActionsRow.left : parent.right
                                anchors.rightMargin: Theme.spacingS
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1

                                TextInput {
                                    visible: popoverRoot.editMode
                                    width: parent.width
                                    text: modelData.name || "Preset"
                                    font.pixelSize: Theme.fontSizeSmall - 1
                                    font.bold: true
                                    color: Theme.error
                                    selectByMouse: true
                                    clip: true
                                    onEditingFinished: {
                                        popoverRoot.renamePreset(modelData.id, text);
                                    }
                                }

                                StyledText {
                                    visible: !popoverRoot.editMode
                                    width: parent.width
                                    text: modelData.name || "Preset"
                                    font.pixelSize: Theme.fontSizeSmall - 1
                                    font.bold: true
                                    color: Theme.surfaceText
                                    elide: Text.ElideRight
                                }

                                StyledText {
                                    width: parent.width
                                    text: (modelData.mode || "solid").toUpperCase() + " • " + (modelData.aspectRatio || "auto").toUpperCase()
                                    font.pixelSize: Theme.fontSizeSmall - 3
                                    color: Theme.withAlpha(Theme.surfaceText, 0.6)
                                    elide: Text.ElideRight
                                }
                            }

                            // Edit Actions Row (visible in Edit Mode)
                            Row {
                                id: editActionsRow
                                visible: popoverRoot.editMode === true
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4
                                z: 10

                                // Overwrite / Update Button
                                DActionButton {
                                    iconName: "refresh"
                                    buttonSize: 22
                                    iconSize: 14
                                    circular: false
                                    backgroundColor: Theme.withAlpha(Theme.primary, 0.2)
                                    iconColor: Theme.primary
                                    onClicked: popoverRoot.updatePresetWithCurrent(modelData.id)
                                }

                                // Delete Button
                                DActionButton {
                                    iconName: "delete"
                                    buttonSize: 22
                                    iconSize: 14
                                    circular: false
                                    backgroundColor: Theme.withAlpha(Theme.error, 0.2)
                                    iconColor: Theme.error
                                    onClicked: popoverRoot.deletePreset(modelData.id)
                                }
                            }
                        }

                        MouseArea {
                            id: cardMouse
                            anchors.fill: parent
                            enabled: !popoverRoot.editMode
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                popoverRoot.presetSelected(modelData);
                                popoverRoot.close();
                            }
                        }
                    }
                }
            }
        }
    }
}
