import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.DCommon.Widgets
import "ScreenInsetHelper.js" as ScreenInsetHelper

PanelWindow {
    id: root

    property var pluginRoot

    width: 320
    height: 140
    color: "transparent"

    screen: Quickshell.primaryScreen

    property string alignment: pluginRoot.pluginData.preWarningAlignment ?? "bottom-right"

    anchors {
        top: alignment.includes("top")
        bottom: alignment.includes("bottom")
        left: alignment.includes("left")
        right: alignment.includes("right")
    }

    property int _refreshTrigger: 0

    WlrLayershell.margins {
        top: {
            root._refreshTrigger;
            let m = alignment.includes("top") ? Theme.spacingL : 0;
            if (alignment.includes("top")) m += getOffset("top");
            return m;
        }
        bottom: {
            root._refreshTrigger;
            let m = alignment.includes("bottom") ? Theme.spacingL : 0;
            if (alignment.includes("bottom")) m += getOffset("bottom");
            return m;
        }
        left: {
            root._refreshTrigger;
            let m = alignment.includes("left") ? Theme.spacingL : 0;
            if (alignment.includes("left")) m += getOffset("left");
            return m;
        }
        right: {
            root._refreshTrigger;
            let m = alignment.includes("right") ? Theme.spacingL : 0;
            if (alignment.includes("right")) m += getOffset("right");
            return m;
        }
    }

    function getOffset(edge) {
        const isPrimary = root.screen === Quickshell.screens[0];
        const sd = (typeof SettingsData !== "undefined") ? SettingsData : null;
        const sdForDock = (sd && !isPrimary) ? Object.assign({}, sd, { dockEnabled: false }) : sd;
        return ScreenInsetHelper.getOffset(edge, root.screen, sdForDock, (typeof Theme !== "undefined") ? Theme : null);
    }

    Connections {
        target: (typeof SettingsData !== "undefined") ? SettingsData : null
        ignoreUnknownSignals: true
        function onBarConfigsChanged() { root._refreshTrigger++; }
        function onDockEnabledChanged() { root._refreshTrigger++; }
        function onDockPositionChanged() { root._refreshTrigger++; }
    }

    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore

    StyledRect {
        anchors.fill: parent
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHighest
        opacity: pluginRoot.preWarningOpacity
        border.color: Theme.outline
        border.width: 1

        Column {
            anchors.fill: parent
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingS

            Row {
                spacing: Theme.spacingS
                DIcon {
                    name: "hourglass_empty"
                    size: 24
                    color: Theme.primary
                }
                StyledText {
                    text: I18n.trFor("takeABreak", "Take a Break")
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Bold
                    color: Theme.surfaceText
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            StyledText {
                text: I18n.trFor("takeABreak", "Your ") + (pluginRoot.nextBreakType === 1 ? I18n.trFor("takeABreak", "short") : I18n.trFor("takeABreak", "long")) + I18n.trFor("takeABreak", " break starts in ") + pluginRoot.timeToNextBreak + "s."
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceVariantText
                wrapMode: Text.WordWrap
                width: parent.width
            }

            Item { width: 1; height: Theme.spacingXS }

            Row {
                width: parent.width
                spacing: Theme.spacingS

                DButton {
                    text: I18n.trFor("takeABreak", "Snooze (5m)")
                    iconName: "snooze"
                    backgroundColor: Theme.primaryContainer
                    textColor: Theme.primary
                    width: parent.width - skipBtn.width - parent.spacing
                    buttonHeight: 36
                    onClicked: pluginRoot.snoozeBreak()
                }

                DButton {
                    id: skipBtn
                    text: I18n.trFor("takeABreak", "Skip")
                    backgroundColor: "transparent"
                    textColor: Theme.surfaceVariantText
                    buttonHeight: 36
                    minimumWidth: 60
                    opacity: hovered ? 1.0 : 0.6
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                    onClicked: pluginRoot.skipBreak()
                }
            }
        }
    }
}
