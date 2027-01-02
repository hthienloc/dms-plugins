import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins
import "SoundsCatalog.js" as SoundsCatalog

PluginComponent {
    id: root

    readonly property var daemon: PluginService.pluginDaemonInstances[root.pluginId] ?? null

    // Layout constants
    readonly property real cellWidth: Math.floor((root.popoutWidth - (Theme.spacingM * 2) - (root.gridSpacing * 3)) / 4)
    readonly property real cellHeight: 96
    readonly property real iconSize: Theme.iconSize
    readonly property real fontSize: Theme.fontSizeSmall
    readonly property real gridSpacing: 8
    readonly property real actionButtonSize: Theme.buttonHeightS

    // Delegated state from daemon
    readonly property var playingSounds: daemon?.playingSounds ?? []
    readonly property var soundVolumes: daemon?.soundVolumes ?? ({})
    readonly property int masterVolume: daemon?.masterVolume ?? 100
    readonly property bool isMuted: daemon?.isMuted ?? false
    readonly property var presets: daemon?.presets ?? []
    readonly property int selectedPresetIndex: daemon?.selectedPresetIndex ?? -1
    readonly property string activePresetName: daemon?.activePresetName ?? ""
    readonly property var whenDoneActions: daemon?.whenDoneActions ?? ["stopAll"]
    readonly property var visibleSounds: daemon?.visibleSounds ?? SoundsCatalog.BUNDLED_SOUNDS
    readonly property bool sleepTimerRunning: daemon?.sleepTimerRunning ?? false
    readonly property int sleepTimerRemainingTime: daemon?.sleepTimerRemainingTime ?? 0
    readonly property var sleepPresets: SoundsCatalog.SLEEP_PRESETS

    // UI-only state
    property bool showVolumeIndicator: false
    property bool timerDropdownOpen: false
    property bool renamingPreset: false

    // When Done options
    readonly property var whenDoneAudioOptions: [
        { label: I18n.trFor("ambientSound", "Stop"), icon: "stop", value: "stopAll" },
        { label: I18n.trFor("ambientSound", "Mute"), icon: "volume_off", value: "mute" }
    ]
    readonly property var whenDoneSystemOptions: [
        { label: I18n.trFor("ambientSound", "Lock"), icon: "lock", value: "lock" },
        { label: I18n.trFor("ambientSound", "Suspend"), icon: "bedtime", value: "suspend" },
        { label: I18n.trFor("ambientSound", "Power"), icon: "power_settings_new", value: "powerOff" }
    ]

    function soundId(sound) {
        return sound.id || sound.name;
    }

    function cancelRename() {
        renamingPreset = false;
    }

    function adjustVolume(delta) {
        root.showVolumeIndicator = true;
        volumeIndicatorTimer.restart();
        root.daemon?.adjustVolume(delta);
    }

    Timer {
        id: volumeIndicatorTimer
        interval: 1200
        repeat: false
        onTriggered: root.showVolumeIndicator = false
    }

    pillRightClickAction: () => root.daemon?.toggleMute()

    // ── Pill (horizontal & vertical) ──
    horizontalBarPill: Component {
        Item {
            implicitWidth: pillRow.implicitWidth
            implicitHeight: pillRow.implicitHeight

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) {
                        root.daemon?.toggleMute();
                    } else if (mouse.button === Qt.MiddleButton) {
                        var preset = pluginData.middleClickAction || "";
                        if (preset !== "") root.daemon?.togglePresetByName(preset);
                    } else {
                        root.triggerPopout();
                    }
                }
                onWheel: (wheel) => {
                    var delta = wheel.angleDelta.y > 0 ? 5 : -5;
                    root.adjustVolume(delta);
                }
            }

            Row {
                id: pillRow
                anchors.centerIn: parent
                spacing: Theme.spacingXS

                Item {
                    id: iconOrVolumeContainer
                    implicitWidth: root.showVolumeIndicator ? volumeText.reservedWidth : dankIcon.implicitWidth
                    implicitHeight: Math.max(dankIcon.implicitHeight, volumeText.implicitHeight)
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true

                    Behavior on implicitWidth {
                        NumberAnimation { duration: Theme.shortDuration; easing.type: Easing.OutCubic }
                    }

                    DIcon {
                        id: dankIcon
                        anchors.centerIn: parent
                        opacity: root.showVolumeIndicator ? 0.0 : 1.0
                        scale: root.showVolumeIndicator ? 0.8 : 1.0
                        name: root.isMuted ? "volume_off" : (root.playingSounds.length > 0 ? "equalizer" : "music_note")
                        size: Theme.chipIconSize
                        color: root.isMuted ? Theme.error : (root.playingSounds.length > 0 ? Theme.primary : Theme.surfaceVariantText)

                        Behavior on opacity {
                            NumberAnimation { duration: Theme.shortDuration; easing.type: Easing.OutCubic }
                        }
                        Behavior on scale {
                            NumberAnimation { duration: Theme.shortDuration; easing.type: Easing.OutCubic }
                        }
                    }

                    NumericText {
                        id: volumeText
                        anchors.centerIn: parent
                        opacity: root.showVolumeIndicator ? 1.0 : 0.0
                        scale: root.showVolumeIndicator ? 1.0 : 0.8
                        text: root.masterVolume + "%"
                        reserveText: "100%"
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.DemiBold
                        color: root.isMuted ? Theme.error : Theme.primary

                        Behavior on opacity {
                            NumberAnimation { duration: Theme.shortDuration; easing.type: Easing.OutCubic }
                        }
                        Behavior on scale {
                            NumberAnimation { duration: Theme.shortDuration; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }
        }
    }

    verticalBarPill: horizontalBarPill

    // Popout dimensions
    popoutWidth: 480
    popoutHeight: {
        let gridRows = Math.ceil(root.visibleSounds.length / 4);
        let gridHeight = gridRows * root.cellHeight + Math.max(0, gridRows - 1) * root.gridSpacing;
        let baseH = root.actionButtonSize + Theme.buttonHeightM + (Theme.spacingM * 3);
        return Math.min(760, baseH + gridHeight);
    }

    // Popout content
    popoutContent: Component {
        PopoutComponent {
            width: root.popoutWidth
            headerText: ""
            detailsText: ""

            Item {
                width: parent.width
                implicitHeight: mainContentColumn.implicitHeight + (Theme.spacingM * 2)

                Column {
                    id: mainContentColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theme.spacingM
                    spacing: Theme.spacingM

                    // Top Preset Row
                    Row {
                        id: presetRow
                        width: parent.width
                        height: root.actionButtonSize
                        spacing: Theme.spacingS

                        Item {
                            id: presetSelectorContainer
                            readonly property int visibleButtonCount: root.renamingPreset ? 3 : 2
                            width: parent.width - (root.actionButtonSize + Theme.spacingS) * visibleButtonCount
                            height: root.actionButtonSize

                            DDropdown {
                                id: presetDropdown
                                anchors.fill: parent
                                visible: !root.renamingPreset
                                compactMode: true
                                dropdownWidth: width
                                emptyText: I18n.trFor("ambientSound", "Select preset…")
                                options: root.presets.map(function(p) { return p.name; })
                                currentValue: root.activePresetName

                                Connections {
                                    target: root
                                    function onActivePresetNameChanged() {
                                        presetDropdown.currentValue = root.activePresetName;
                                    }
                                }
                                onValueChanged: (newValue) => {
                                    for (var i = 0; i < root.presets.length; i++) {
                                        if (root.presets[i].name === newValue) {
                                            root.daemon?.selectPreset(i);
                                            break;
                                        }
                                    }
                                }
                            }

                            DTextField {
                                id: renameField
                                anchors.fill: parent
                                anchors.margins: 2
                                visible: root.renamingPreset
                                text: root.activePresetName
                                onAccepted: {
                                    root.daemon?.renamePreset(root.selectedPresetIndex, text);
                                    root.renamingPreset = false;
                                }
                                Keys.onEscapePressed: root.cancelRename()
                                Component.onCompleted: {
                                    if (visible) forceActiveFocus();
                                }
                            }
                        }

                        DActionButton {
                            buttonSize: root.actionButtonSize
                            circular: true
                            iconName: root.renamingPreset ? "check" : "add"
                            iconSize: Theme.iconSizeSmall + 2
                            iconColor: root.renamingPreset ? Theme.primary : Theme.surfaceText
                            backgroundColor: root.renamingPreset ? Theme.withAlpha(Theme.primary, 0.18) : Theme.surfaceContainerHigh
                            tooltipText: root.renamingPreset ? I18n.trFor("ambientSound", "Confirm") : I18n.trFor("ambientSound", "Save Preset")
                            onClicked: {
                                if (root.renamingPreset) {
                                    root.daemon?.renamePreset(root.selectedPresetIndex, renameField.text);
                                    root.renamingPreset = false;
                                } else {
                                    root.daemon?.savePreset();
                                }
                            }
                        }

                        DActionButton {
                            readonly property bool canDelete: root.selectedPresetIndex >= 0 && root.selectedPresetIndex < root.presets.length
                            visible: root.renamingPreset
                            buttonSize: root.actionButtonSize
                            circular: true
                            enabled: canDelete
                            opacity: canDelete ? 1.0 : 0.35
                            iconName: "delete"
                            iconSize: Theme.iconSizeSmall
                            iconColor: Theme.error
                            backgroundColor: Theme.surfaceContainerHigh
                            tooltipText: I18n.trFor("ambientSound", "Delete Preset")
                            onClicked: {
                                root.daemon?.deletePreset(root.selectedPresetIndex);
                                root.renamingPreset = false;
                            }
                        }

                        DActionButton {
                            readonly property bool canEdit: root.selectedPresetIndex >= 0 && root.selectedPresetIndex < root.presets.length
                            buttonSize: root.actionButtonSize
                            circular: true
                            enabled: root.renamingPreset || canEdit
                            opacity: (root.renamingPreset || canEdit) ? 1.0 : 0.35
                            iconName: root.renamingPreset ? "close" : "edit"
                            iconSize: Theme.iconSizeSmall
                            iconColor: root.renamingPreset ? Theme.error : Theme.surfaceText
                            backgroundColor: root.renamingPreset ? Theme.withAlpha(Theme.error, 0.15) : Theme.surfaceContainerHigh
                            tooltipText: root.renamingPreset ? I18n.trFor("ambientSound", "Cancel") : I18n.trFor("ambientSound", "Rename Preset")
                            onClicked: {
                                if (root.renamingPreset) {
                                    root.cancelRename();
                                } else {
                                    root.renamingPreset = true;
                                    renameField.text = root.activePresetName;
                                    renameField.forceActiveFocus();
                                    renameField.selectAll();
                                }
                            }
                        }
                    }

                    // Sound Grid
                    Flickable {
                        id: gridFlickable
                        width: parent.width
                        height: Math.min(soundGrid.implicitHeight, root.popoutHeight - (root.actionButtonSize + Theme.buttonHeightM + (Theme.spacingM * 3)))
                        contentWidth: width
                        contentHeight: soundGrid.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Grid {
                            id: soundGrid
                            width: parent.width
                            columns: 4
                            spacing: root.gridSpacing

                            Repeater {
                                model: root.visibleSounds
                                delegate: SoundTile {
                                    readonly property string itemId: root.soundId(modelData)
                                    width: Math.floor((soundGrid.width - (root.gridSpacing * 3)) / 4)
                                    height: root.cellHeight
                                    iconName: modelData.icon
                                    title: modelData.name.replace("-", " ")
                                    titleFontSize: Theme.fontSizeSmall
                                    volumeProgress: {
                                        var vol = root.soundVolumes[itemId] !== undefined ? root.soundVolumes[itemId] : 100;
                                        return vol / 100.0;
                                    }
                                    active: root.playingSounds.indexOf(itemId) >= 0

                                    onClicked: root.daemon?.toggleSound(itemId)
                                    onScrollUp: {
                                        var current = root.soundVolumes[itemId] !== undefined ? root.soundVolumes[itemId] : 100;
                                        root.daemon?.setSoundVolume(itemId, Math.min(100, current + 5));
                                    }
                                    onScrollDown: {
                                        var current = root.soundVolumes[itemId] !== undefined ? root.soundVolumes[itemId] : 100;
                                        root.daemon?.setSoundVolume(itemId, Math.max(0, current - 5));
                                    }
                                }
                            }
                        }
                    }

                    // Bottom Control Bar
                    Item {
                        id: bottomBar
                        width: parent.width
                        height: Theme.buttonHeightM

                        Row {
                            anchors.fill: parent
                            spacing: Theme.spacingS

                            DActionButton {
                                id: muteBtn
                                buttonSize: root.actionButtonSize
                                circular: true
                                anchors.verticalCenter: parent.verticalCenter
                                backgroundColor: Theme.surfaceContainerHigh
                                iconName: root.isMuted ? "volume_off" : (root.masterVolume > 50 ? "volume_up" : (root.masterVolume > 0 ? "volume_down" : "volume_mute"))
                                iconSize: Theme.iconSizeMedium
                                iconColor: root.isMuted ? Theme.error : Theme.surfaceText
                                tooltipText: root.isMuted ? I18n.trFor("ambientSound", "Unmute") : I18n.trFor("ambientSound", "Mute")
                                onClicked: root.daemon?.toggleMute()
                            }

                            DSlider {
                                id: masterSlider
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - (root.actionButtonSize * 3) - (Theme.spacingS * 3)
                                minimum: 0
                                maximum: 100
                                step: 5
                                value: root.masterVolume
                                showValue: true
                                unit: "%"
                                wheelEnabled: true
                                onSliderValueChanged: (v) => root.daemon?.setMasterVolume(v)

                                Connections {
                                    target: root
                                    function onMasterVolumeChanged() {
                                        if (masterSlider.value !== root.masterVolume) {
                                            masterSlider.value = root.masterVolume;
                                        }
                                    }
                                }
                            }

                            DActionButton {
                                id: timerBtn
                                buttonSize: root.actionButtonSize
                                circular: true
                                anchors.verticalCenter: parent.verticalCenter
                                backgroundColor: root.sleepTimerRunning
                                    ? Theme.primary
                                    : (root.timerDropdownOpen ? Theme.withAlpha(Theme.primary, 0.18) : Theme.surfaceContainerHigh)
                                iconName: "timer"
                                iconSize: Theme.iconSizeMedium
                                iconColor: root.sleepTimerRunning ? Theme.onPrimary : (root.timerDropdownOpen ? Theme.primary : Theme.surfaceText)
                                tooltipText: I18n.trFor("ambientSound", "Sleep Timer")
                                onClicked: root.timerDropdownOpen = !root.timerDropdownOpen

                                DBadge {
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: -2
                                    visible: root.sleepTimerRunning && !root.timerDropdownOpen
                                    text: Math.ceil(root.sleepTimerRemainingTime / 60000) + "m"
                                    color: Theme.primary
                                    textColor: Theme.onPrimary
                                }
                            }

                            DActionButton {
                                id: playPauseBtn
                                buttonSize: root.actionButtonSize
                                circular: true
                                anchors.verticalCenter: parent.verticalCenter
                                backgroundColor: Theme.primary
                                iconName: root.playingSounds.length > 0 ? "pause" : "play_arrow"
                                iconSize: Theme.iconSize
                                iconColor: Theme.onPrimary
                                tooltipText: root.playingSounds.length > 0 ? I18n.trFor("ambientSound", "Pause") : I18n.trFor("ambientSound", "Resume")
                                onClicked: root.daemon?.togglePlayPause()
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    z: 99
                    visible: root.timerDropdownOpen
                    onClicked: {
                        root.timerDropdownOpen = false;
                        root.renamingPreset = false;
                    }
                }

                Rectangle {
                    id: timerDropdownCard
                    z: 100
                    visible: opacity > 0
                    opacity: root.timerDropdownOpen ? 1.0 : 0.0
                    scale: root.timerDropdownOpen ? 1.0 : 0.95
                    transformOrigin: Item.BottomRight

                    anchors.bottom: mainContentColumn.bottom
                    anchors.bottomMargin: 64
                    anchors.right: mainContentColumn.right
                    width: Math.min(parent.width - (Theme.spacingM * 2), 380)

                    height: timerDropdownContent.implicitHeight + (Theme.spacingS * 2)
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainer
                    border.width: 1
                    border.color: Theme.outlineVariant

                    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }

                    Column {
                        id: timerDropdownContent
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Theme.spacingS
                        spacing: Theme.spacingS

                        Row {
                            width: parent.width
                            spacing: Theme.spacingXS
                            visible: !root.sleepTimerRunning

                            Repeater {
                                model: root.sleepPresets
                                delegate: DButton {
                                    text: modelData.label
                                    width: (parent.width - (parent.spacing * (root.sleepPresets.length - 1))) / root.sleepPresets.length
                                    height: Theme.buttonHeightXS
                                    onClicked: {
                                        root.daemon?.startSleepTimer(modelData.minutes);
                                        root.timerDropdownOpen = false;
                                    }
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: Theme.spacingS
                            visible: root.sleepTimerRunning

                            DIcon {
                                name: "hourglass_top"
                                size: Theme.iconSizeMedium
                                color: Theme.primary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            StyledText {
                                text: I18n.trFor("ambientSound", "Sleep timer: ") + Math.ceil(root.sleepTimerRemainingTime / 60000) + I18n.trFor("ambientSound", " minutes left")
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.primary
                                font.weight: Font.Medium
                                font.features: ({ "tnum": 1 })
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 80 - parent.spacing * 2 - Theme.iconSizeMedium
                            }

                            DButton {
                                text: I18n.trFor("ambientSound", "Cancel")
                                width: 80
                                height: Theme.buttonHeightXS
                                backgroundColor: Theme.surfaceContainerHighest
                                textColor: Theme.surfaceText
                                onClicked: root.daemon?.cancelSleepTimer()
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: Theme.spacingXS

                            StyledText {
                                text: I18n.trFor("ambientSound", "When done:")
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Bold
                                color: Theme.surfaceVariantText
                            }

                            Row {
                                width: parent.width
                                spacing: Theme.spacingXS

                                DFilterChips {
                                    width: Math.floor((parent.width - 1 - parent.spacing * 2) * 2 / 5)
                                    multiSelect: true
                                    showCheck: false
                                    showCounts: false
                                    chipHeight: Theme.buttonHeightXS
                                    chipPadding: Theme.spacingS
                                    chipRadius: Theme.cornerRadius
                                    spacing: Theme.spacingXS
                                    model: root.whenDoneAudioOptions
                                    selectedValues: root.whenDoneActions
                                    onSelectionToggled: (index, _selected) => {
                                        root.daemon?.toggleWhenDoneAction(root.whenDoneAudioOptions[index].value);
                                    }
                                }

                                Rectangle {
                                    width: 1
                                    height: 18
                                    color: Theme.outlineVariant
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                DFilterChips {
                                    width: parent.width - 1 - parent.spacing * 2 - Math.floor((parent.width - 1 - parent.spacing * 2) * 2 / 5)
                                    multiSelect: true
                                    showCheck: false
                                    showCounts: false
                                    chipHeight: Theme.buttonHeightXS
                                    chipPadding: Theme.spacingS
                                    chipRadius: Theme.cornerRadius
                                    spacing: Theme.spacingXS
                                    model: root.whenDoneSystemOptions
                                    selectedValues: root.whenDoneActions
                                    onSelectionToggled: (index, _selected) => {
                                        root.daemon?.toggleWhenDoneAction(root.whenDoneSystemOptions[index].value);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
