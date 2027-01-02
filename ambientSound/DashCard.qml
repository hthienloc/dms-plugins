import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Modules.DDash
import "SoundsCatalog.js" as SoundsCatalog

DashCardComponent {
    id: root

    readonly property var playingSounds: root.pluginData?.playingSounds || []
    readonly property int playingCount: playingSounds.length
    readonly property bool isPlayingActive: playingCount > 0
    readonly property bool isMuted: root.pluginData?.isMuted ?? false
    readonly property int masterVolume: Number(root.pluginData?.masterVolume ?? 100)
    readonly property string selectedPresetName: root.pluginData?.selectedPreset || ""
    readonly property var presets: root.pluginData?.presets || []

    readonly property var ambientVars: PluginService.globalVars[root.pluginId || "ambientSound"]
    readonly property int timerRemainingMs: Number(ambientVars?.ambientSoundTimerRemaining) || 0
    readonly property int timerTargetMinutes: Number(ambientVars?.ambientSoundTimerTargetDuration) || 0
    readonly property bool isTimerActive: timerRemainingMs > 0

    function sendAction(actionObj) {
        actionObj._seq = Date.now() + Math.random();
        PluginService.setGlobalVar(root.pluginId || "ambientSound", "ambientSoundDashAction", JSON.stringify(actionObj));
    }

    function togglePlayPause() {
        sendAction({ type: "togglePlayPause" });
    }

    function setPreset(name) {
        sendAction({ type: "loadPreset", name: name });
    }

    function adjustMasterVolume(delta) {
        var current = root.masterVolume;
        var next = Math.max(0, Math.min(100, current + delta));
        if (next !== current) {
            sendAction({ type: "setMasterVolume", value: next });
        }
    }

    function cycleSleepTimer() {
        // Toggle through 30m -> 60m -> cancel based on target duration
        if (!root.isTimerActive || root.timerTargetMinutes <= 0) {
            sendAction({ type: "timerStart", minutes: 30 });
        } else if (root.timerTargetMinutes <= 30) {
            sendAction({ type: "timerStart", minutes: 60 });
        } else {
            sendAction({ type: "timerCancel" });
        }
    }

    opensTab: true
    clickable: false
    focusTarget: playArcBtn
    pad: Theme.spacingM
    title: ""

    // Centered single row minimal layout
    Row {
        anchors.centerIn: parent
        width: parent.width
        height: Math.min(parent.height, 56)
        spacing: Theme.spacingM

        // 1. Play / Pause Button wrapped with Arc Volume Ring (Scroll to adjust volume)
        Item {
            id: playArcBtn
            width: 48
            height: 48
            anchors.verticalCenter: parent.verticalCenter

            DRingGauge {
                anchors.fill: parent
                value: root.isMuted ? 0 : Math.max(0.0, Math.min(1.0, root.masterVolume / 100.0))
                startAngle: 135
                spanAngle: 270
                strokeWidth: 3.2
                ringColor: root.isPlayingActive ? Theme.primary : Theme.withAlpha(Theme.surfaceVariantText, 0.75)
                trackColor: Theme.withAlpha(Theme.surfaceVariantText, 0.22)

                // Central Play / Pause Button
                DIconButton {
                    width: 32
                    height: 32
                    buttonSize: 32
                    anchors.centerIn: parent
                    round: true
                    variant: root.isPlayingActive ? "filled" : "tonal"
                    containerColor: root.isPlayingActive ? Theme.primary : (playMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)
                    contentColor: root.isPlayingActive ? Theme.primaryText : Theme.surfaceText
                    iconName: root.isPlayingActive ? "pause" : "play_arrow"
                    iconSize: 18
                    iconFilled: root.isPlayingActive
                }
            }

            // Mouse interaction: Click = Play/Pause, Wheel = Volume
            MouseArea {
                id: playMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.togglePlayPause()
                onWheel: (wheel) => {
                    var delta = wheel.angleDelta.y > 0 ? 5 : -5;
                    root.adjustMasterVolume(delta);
                }
            }
        }

        // 2. Preset Selector Dropdown (Fills available space)
        Item {
            height: Theme.buttonHeightS
            width: parent.width - playArcBtn.width - timerBtnContainer.width - parent.spacing * 2
            anchors.verticalCenter: parent.verticalCenter

            DDropdown {
                id: presetDropdown
                anchors.fill: parent
                compactMode: true
                dropdownWidth: Math.max(width, 180)
                emptyText: I18n.trFor("ambientSound", "Select preset…")
                options: root.presets.map(function(p) { return p.name; })
                currentValue: root.selectedPresetName

                Connections {
                    target: root
                    function onSelectedPresetNameChanged() {
                        presetDropdown.currentValue = root.selectedPresetName;
                    }
                }

                onValueChanged: (newValue) => {
                    if (newValue && newValue !== root.selectedPresetName) {
                        root.setPreset(newValue);
                    }
                }
            }
        }

        // 3. Sleep Timer Button with Countdown badge
        Item {
            id: timerBtnContainer
            width: root.isTimerActive ? timerBadgePill.implicitWidth : Theme.buttonHeightS
            height: Theme.buttonHeightS
            anchors.verticalCenter: parent.verticalCenter

            Behavior on width {
                NumberAnimation { duration: Theme.mediumDuration; easing.type: Easing.OutCubic }
            }

            // Inactive Timer Icon Button
            DIconButton {
                anchors.fill: parent
                visible: !root.isTimerActive
                size: "s"
                variant: "filledTonal"
                iconName: "timer"
                tooltipText: I18n.trFor("ambientSound", "Set Sleep Timer (30m)")
                onClicked: root.cycleSleepTimer()
            }

            // Active Timer Pill (Shows MM:SS countdown, click to cycle/cancel)
            Rectangle {
                id: timerBadgePill
                visible: root.isTimerActive
                anchors.fill: parent
                radius: height / 2
                color: Theme.withAlpha(Theme.primary, 0.18)
                border.width: Theme.layerOutlineWidth
                border.color: Theme.withAlpha(Theme.primary, 0.4)
                implicitWidth: timerBadgeRow.implicitWidth + Theme.spacingM * 2

                Row {
                    id: timerBadgeRow
                    anchors.centerIn: parent
                    spacing: Theme.spacingXS

                    DIcon {
                        name: "timer"
                        size: 13
                        color: Theme.primary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    NumericText {
                        text: SoundsCatalog.formatTimer(root.timerRemainingMs)
                        reserveText: "00:00"
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Bold
                        font.features: ({ "tnum": 1 })
                        color: Theme.primary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: root.cycleSleepTimer()
                }
            }
        }
    }
}
