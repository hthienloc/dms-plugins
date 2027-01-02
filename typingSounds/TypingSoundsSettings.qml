import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Modules.Settings.Widgets
import "./shared"
import "SoundpackUtils.js" as SoundpackUtils

PluginSettings {
    id: root

    pluginId: "typingSounds"

    readonly property bool defaultSoundEnabled: true
    readonly property int defaultVolume: 100
    readonly property bool defaultMouseEnabled: false
    readonly property string defaultSelectedPackPath: root.pluginDir + "/soundpacks/nk-cream"
    readonly property string defaultSelectedDevicePath: "all"

    property bool soundEnabled: defaultSoundEnabled
    property int volume: defaultVolume
    property bool mouseEnabled: defaultMouseEnabled
    property string selectedPackPath: defaultSelectedPackPath
    property string selectedDevicePath: defaultSelectedDevicePath

    readonly property string pluginDir: SoundpackUtils.resolvePluginDir(root.pluginService, root.pluginId, Paths)

    // Soundpack discovery lists
    property var packLabels: []
    property var packValues: []
    // Keyboard devices
    property var deviceLabels: [I18n.trFor("typingSounds", "All Keyboards (Auto)")]
    property var deviceValues: ["all"]

    function loadSettings() {
        if (!pluginService)
            return;
        soundEnabled = loadValue("soundEnabled", defaultSoundEnabled);
        volume = loadValue("volume", defaultVolume);
        mouseEnabled = loadValue("mouseEnabled", defaultMouseEnabled);
        const savedPack = loadValue("selectedPackPath", "");
        selectedPackPath = savedPack || defaultSelectedPackPath;
        selectedDevicePath = loadValue("selectedDevicePath", defaultSelectedDevicePath);
    }

    Component.onCompleted: {
        loadSettings();
        scanSoundpacks();
        scanDevices();
    }

    onPluginServiceChanged: {
        loadSettings();
        scanSoundpacks();
    }

    function scanSoundpacks() {
        SoundpackUtils.scanSoundpacks(Proc, Paths, root.pluginDir, "typingSounds.scanSoundpacks", (res) => {
            root.packLabels = res.labels;
            root.packValues = res.values;
        }, root);
    }

    function scanDevices() {
        InputDeviceScanner.scanKeyboardOptions("typingSounds.scanDevices", I18n.trFor("typingSounds", "All Keyboards (Auto)"), (res) => {
            root.deviceLabels = res.labels;
            root.deviceValues = res.values;
        }, root);
    }

    Column {
        width: parent ? parent.width : 0
        spacing: 0

        SettingsSectionLabel {
            width: parent.width
            text: I18n.trFor("typingSounds", "Playback")
        }

        SettingsGroup {
            width: parent.width
            slotColor: SettingsMetrics.controlColor

            SettingsToggleRow {
                text: I18n.trFor("typingSounds", "Enable Typing Sounds")
                checked: root.soundEnabled
                modified: root.soundEnabled !== root.defaultSoundEnabled
                resetByKeys: false
                onResetRequested: {
                    root.soundEnabled = root.defaultSoundEnabled;
                    root.saveValue("soundEnabled", root.defaultSoundEnabled);
                }
                onToggled: isChecked => {
                    root.soundEnabled = isChecked;
                    root.saveValue("soundEnabled", isChecked);
                }
            }

            SettingsSliderRow {
                text: I18n.trFor("typingSounds", "Sound Volume")
                minimum: 0
                maximum: 200
                step: 5
                unit: "%"
                value: root.volume
                modified: root.volume !== root.defaultVolume
                resetByKeys: false
                onResetRequested: {
                    root.volume = root.defaultVolume;
                    root.saveValue("volume", root.defaultVolume);
                }
                onSliderDragFinished: finalValue => {
                    root.volume = finalValue;
                    root.saveValue("volume", finalValue);
                }
            }

            SettingsToggleRow {
                text: I18n.trFor("typingSounds", "Mouse Interaction")
                checked: root.mouseEnabled
                modified: root.mouseEnabled !== root.defaultMouseEnabled
                resetByKeys: false
                onResetRequested: {
                    root.mouseEnabled = root.defaultMouseEnabled;
                    root.saveValue("mouseEnabled", root.defaultMouseEnabled);
                }
                onToggled: isChecked => {
                    root.mouseEnabled = isChecked;
                    root.saveValue("mouseEnabled", isChecked);
                }
            }
        }
    }

    Column {
        width: parent ? parent.width : 0
        spacing: 0

        SettingsSectionLabel {
            width: parent.width
            text: I18n.trFor("typingSounds", "Device & Sounds")
        }

        SettingsGroup {
            width: parent.width
            slotColor: SettingsMetrics.controlColor

            SettingsDropdownRow {
                text: I18n.trFor("typingSounds", "Sound Pack")
                options: root.packLabels
                optionValues: root.packValues
                currentValue: root.selectedPackPath
                modified: root.selectedPackPath !== root.defaultSelectedPackPath
                resetByKeys: false
                onResetRequested: {
                    root.selectedPackPath = root.defaultSelectedPackPath;
                    root.saveValue("selectedPackPath", root.defaultSelectedPackPath);
                }
                onValueChanged: val => {
                    root.selectedPackPath = val;
                    root.saveValue("selectedPackPath", val);
                }
            }

            SettingsDropdownRow {
                text: I18n.trFor("typingSounds", "Keyboard Device")
                options: root.deviceLabels
                optionValues: root.deviceValues
                currentValue: root.selectedDevicePath
                modified: root.selectedDevicePath !== root.defaultSelectedDevicePath
                resetByKeys: false
                onResetRequested: {
                    root.selectedDevicePath = root.defaultSelectedDevicePath;
                    root.saveValue("selectedDevicePath", root.defaultSelectedDevicePath);
                }
                onValueChanged: val => {
                    root.selectedDevicePath = val;
                    root.saveValue("selectedDevicePath", val);
                }
            }
        }
    }

    IpcCommandsSection {
        settingsRoot: root
        title: I18n.trFor("typingSounds", "IPC Commands")
        items: [
            { text: "dms ipc typingSounds toggle", label: I18n.trFor("typingSounds", "Toggle typing sounds") },
            { text: "dms ipc typingSounds enable", label: I18n.trFor("typingSounds", "Enable typing sounds") },
            { text: "dms ipc typingSounds disable", label: I18n.trFor("typingSounds", "Disable typing sounds") }
        ]
    }

    UsageGuideSection {
        settingsRoot: root
        title: I18n.trFor("typingSounds", "How to Use")
        items: [
            {
                icon: "admin_panel_settings",
                title: I18n.trFor("typingSounds", "Input Group"),
                subtitle: I18n.trFor("typingSounds", "Your user must belong to the input group to read keyboard events without root.")
            }
        ]
    }

    CreditsSection {
        settingsRoot: root
        title: I18n.trFor("typingSounds", "Credits")
        items: [
            {
                author: "Mechvibes",
                url: "https://github.com/hainguyents13/mechvibes",
                role: I18n.trFor("typingSounds", "Bundled mechanical keyboard sound packs."),
                icon: "keyboard"
            }
        ]
    }
}
