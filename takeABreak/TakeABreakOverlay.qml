import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.DCommon.Widgets
import "ScreenInsetHelper.js" as ScreenInsetHelper

Item {
    id: rootOverlay
    property var pluginRoot

    property var tips: [
        I18n.trFor("takeABreak", "Look at something 20 feet away for 20 seconds."),
        I18n.trFor("takeABreak", "Blink 10-20 times quickly to moisten your eyes."),
        I18n.trFor("takeABreak", "Close your eyes tightly for 2 seconds, then open them."),
        I18n.trFor("takeABreak", "Roll your eyes clockwise, then counter-clockwise."),
        I18n.trFor("takeABreak", "Stretch your arms and neck."),
        I18n.trFor("takeABreak", "Drink a glass of water."),
        I18n.trFor("takeABreak", "Look out a window to relax your eye muscles.")
    ]

    property string currentTip: tips[0]

    Component.onCompleted: {
        currentTip = tips[Math.floor(Math.random() * tips.length)];
    }

    Repeater {
        model: Quickshell.screens

        delegate: PanelWindow {
            required property var modelData
            screen: modelData
            visible: rootOverlay.visible

            anchors {
                top: true; bottom: true; left: true; right: true
            }

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore

            color: Theme.withAlpha(Theme.surface, (pluginRoot.pluginData.overlayOpacity ?? 100) / 100) // Dim background strongly

            Item {
                id: safeArea
                property int _refreshTrigger: 0
                anchors.fill: parent
                anchors.topMargin: { safeArea._refreshTrigger; return getOffset("top"); }
                anchors.bottomMargin: { safeArea._refreshTrigger; return getOffset("bottom"); }
                anchors.leftMargin: { safeArea._refreshTrigger; return getOffset("left"); }
                anchors.rightMargin: { safeArea._refreshTrigger; return getOffset("right"); }

                Column {
                    anchors.centerIn: parent
                    spacing: Theme.spacingL

                    DIcon {
                        name: "self_improvement"
                        size: Math.round(Theme.iconSizeLarge * 2.5)
                        color: Theme.primary
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    StyledText {
                        text: pluginRoot.nextBreakType === 1 ? I18n.trFor("takeABreak", "Short Break") : I18n.trFor("takeABreak", "Long Break")
                        font.pixelSize: Theme.fontSizeExtraLarge * 2
                        font.weight: Font.Bold
                        color: Theme.surfaceText
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    StyledText {
                        text: {
                            let m = Math.floor(pluginRoot.breakTimeRemaining / 60);
                            let s = pluginRoot.breakTimeRemaining % 60;
                            return (m > 0 ? m + ":" : "") + (s < 10 && m > 0 ? "0" : "") + s;
                        }
                        font.pixelSize: Math.round(Theme.fontSizeDisplayLarge * 2.1)
                        font.weight: Font.Bold
                        isMonospace: true
                        color: Theme.primary
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    StyledText {
                        text: rootOverlay.currentTip
                        font.pixelSize: Theme.fontSizeLarge
                        color: Theme.surfaceVariantText
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                }

                // Subtle skip button at bottom of safe area
                DButton {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottomMargin: Theme.spacingXL
                    text: I18n.trFor("takeABreak", "Skip this break")
                    backgroundColor: "transparent"
                    textColor: Theme.surfaceVariantText
                    buttonHeight: Theme.buttonHeightXS
                    opacity: hovered ? 0.6 : 0.25
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                    onClicked: pluginRoot.skipBreak()
                }
            }

            function getOffset(edge) {
                const isPrimary = modelData === Quickshell.screens[0];
                const sd = (typeof SettingsData !== "undefined") ? SettingsData : null;
                const sdForDock = (sd && !isPrimary) ? Object.assign({}, sd, { dockEnabled: false }) : sd;
                return ScreenInsetHelper.getOffset(edge, modelData, sdForDock, (typeof Theme !== "undefined") ? Theme : null);
            }

            Connections {
                target: (typeof SettingsData !== "undefined") ? SettingsData : null
                ignoreUnknownSignals: true
                function onBarConfigsChanged() { safeArea._refreshTrigger++; }
                function onDockEnabledChanged() { safeArea._refreshTrigger++; }
                function onDockPositionChanged() { safeArea._refreshTrigger++; }
            }
        }
    }
}
