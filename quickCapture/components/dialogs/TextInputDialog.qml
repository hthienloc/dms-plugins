import QtQuick
import QtQuick.Controls
import qs.Common
import qs.DCommon.Widgets

Popup {
    id: textInputDialog
    width: 420
    height: Math.min(contentColumn.implicitHeight + Theme.spacingM * 2, 400)
    padding: 0
    modal: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    anchors.centerIn: parent

    required property var window
    required property var modalFocusScope

    background: Rectangle {
        color: "transparent"
    }

    onOpened: {
        Qt.callLater(() => {
            if (window) {
                textInputField.text = window.currentTypingText;
            }
            textInputField.forceActiveFocus();
            textInputField.cursorPosition = textInputField.length;
        });
    }

    onClosed: {
        if (window && window.isTyping) {
            window.isTyping = false;
            window.currentTypingText = "";
            window.typingHasTargetCoords = false;
            window.typingTargetCoords = Qt.point(0, 0);
            if (window.editingStroke) {
                delete window.editingStroke._editCoords;
                delete window.editingStroke._editTargetCoords;
            }
            window.editingStroke = null;
            if (window.requestAnnotationPaintAll)
                window.requestAnnotationPaintAll();
            else if (window.activeCanvas)
                window.activeCanvas.requestPaint();
        }
        if (modalFocusScope) {
            modalFocusScope.forceActiveFocus();
        }
    }

    contentItem: Rectangle {
        color: Theme.surfaceContainer
        radius: Theme.cornerRadius
        border.color: Theme.withAlpha(Theme.outline, 0.15)
        border.width: 1

        Column {
            id: contentColumn
            width: parent.width - Theme.spacingM * 2
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Theme.spacingM
            spacing: Theme.spacingM

            StyledText {
                text: window && window.editingStroke ? I18n.trFor("quickCapture", "Edit Text Note") : I18n.trFor("quickCapture", "Add Text Note")
                font.bold: true
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceText
            }

            Rectangle {
                id: inputBackground
                width: parent.width
                height: Math.min(Math.max(textInputField.implicitHeight, 72), 240)
                radius: Theme.cornerRadius / 2
                color: textInputField.activeFocus ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                border.color: textInputField.activeFocus ? Theme.primary : Theme.outlineVariant
                border.width: textInputField.activeFocus ? 2 : 1
                clip: true

                TextArea {
                    id: textInputField
                    anchors.fill: parent
                    anchors.margins: 1
                    placeholderText: I18n.trFor("quickCapture", "Type note...")
                    wrapMode: TextEdit.Wrap
                    focus: true
                    font.pixelSize: Theme.fontSizeMedium
                    font.family: Theme.fontFamily
                    color: Theme.surfaceText
                    selectionColor: Theme.primaryContainer
                    selectedTextColor: Theme.primary
                    background: null
                    topPadding: Theme.spacingS
                    leftPadding: Theme.spacingS
                    rightPadding: Theme.spacingS
                    bottomPadding: Theme.spacingS

                    Keys.onPressed: event => {
                        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                            if (window) {
                                window.currentTypingText = textInputField.text;
                                window.commitTypingText();
                            }
                            textInputDialog.close();
                            event.accepted = true;
                        }
                    }
                }
            }

            Item {
                width: parent.width
                height: 32

                Row {
                    anchors.centerIn: parent
                    spacing: Theme.spacingXS

                    Repeater {
                        model: [
                            {
                                icon: "format_bold",
                                active: window && window.textBold,
                                key: "textBold"
                            },
                            {
                                icon: "format_italic",
                                active: window && window.textItalic,
                                key: "textItalic"
                            },
                            {
                                icon: "format_underlined",
                                active: window && window.textUnderline,
                                key: "textUnderline"
                            },
                            {
                                icon: "layers",
                                active: window && window.textBackground,
                                key: "textBackground"
                            },
                            {
                                icon: "chat_bubble",
                                active: window && window.typingIsSpeechBubble,
                                key: ""
                            }
                        ]

                        delegate: DActionButton {
                            required property var modelData
                            buttonSize: 28
                            circular: false
                            radius: Theme.cornerRadius / 2
                            iconName: modelData.icon
                            iconSize: 18
                            iconColor: modelData.active ? Theme.primary : Theme.surfaceText
                            stateColor: modelData.active ? Theme.primary : Theme.surfaceText
                            backgroundColor: modelData.active ? Theme.withAlpha(Theme.primary, 0.15) : "transparent"
                            border.color: modelData.active ? Theme.primary : "transparent"
                            border.width: 1
                            onClicked: {
                                if (!window)
                                    return;
                                window.currentTypingText = textInputField.text;
                                window.typingCursorIndex = textInputField.cursorPosition;
                                if (modelData.key === "") {
                                    window.toggleTypingSpeechBubble();
                                    return;
                                }
                                window[modelData.key] = !window[modelData.key];
                            }
                        }
                    }
                }

                DButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: window && window.editingStroke ? I18n.trFor("quickCapture", "Save") : I18n.trFor("quickCapture", "Add")
                    backgroundColor: Theme.primary
                    textColor: Theme.primaryText
                    onClicked: {
                        if (window) {
                            window.currentTypingText = textInputField.text;
                            window.commitTypingText();
                        }
                        textInputDialog.close();
                    }
                }
            }
        }
    }
}
