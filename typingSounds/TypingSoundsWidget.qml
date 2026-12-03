pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Modules.ControlCenter
import qs.Modules.ControlCenter.Widgets
import qs.Modules.Plugins
import qs.Modules.Settings.Widgets
import "./shared"
import "SoundpackUtils.js" as SoundpackUtils

PluginComponent {
    id: root

    pluginId: "typingSounds"
    pluginService: PluginService

    readonly property var daemon: PluginService.pluginInstances["typingSounds"]

    readonly property string pluginDir: SoundpackUtils.resolvePluginDir(root.pluginService, root.pluginId, Paths)

    property var packOptions: []
    property var deviceOptions: []
    property bool _packInit: false
    property bool _devInit: false

    readonly property string currentPackLabel: {
        var cur = root.daemon ? root.daemon.selectedPackPath : "";
        for (var i = 0; i < root.packOptions.length; i++) {
            if (root.packOptions[i].value === cur)
                return root.packOptions[i].label;
        }
        return root._packInit && root.packOptions.length > 0 ? root.packOptions[0].label : I18n.trFor("typingSounds", "Default Pack");
    }

    readonly property string currentDeviceLabel: {
        var cur = root.daemon ? root.daemon.selectedDevicePath : "all";
        for (var i = 0; i < root.deviceOptions.length; i++) {
            if (root.deviceOptions[i].value === cur)
                return root.deviceOptions[i].label;
        }
        return I18n.trFor("typingSounds", "All Keyboards (Auto)");
    }

    readonly property string volumeIcon: {
        const vol = root.daemon ? root.daemon.volume : 100;
        if (!root.daemon || !root.daemon.soundEnabled || vol === 0) return "volume_off";
        if (vol < 50) return "volume_down";
        return "volume_up";
    }

    function scanSoundpacks() {
        SoundpackUtils.scanSoundpacks(Proc, Paths, root.pluginDir, "typingSounds.scanPacks", (res) => {
            if (root.daemon) {
                for (let i = 0; i < res.options.length; i++)
                    root.daemon.preSlicePack(res.options[i].value);
            }
            root.packOptions = res.options;
            root._packInit = true;
        }, root);
    }

    function scanDevices() {
        InputDeviceScanner.scanKeyboardOptions("typingSounds.scanDevices", I18n.trFor("typingSounds", "All Keyboards (Auto)"), (res) => {
            root.deviceOptions = res.options;
            root._devInit = true;
        }, root);
    }

    Component.onCompleted: {
        scanSoundpacks();
        scanDevices();
    }

    ccWidgetIcon: "volume_up"
    ccWidgetPrimaryText: I18n.trFor("typingSounds", "Typing Sounds")
    ccWidgetSecondaryText: daemon && daemon.soundEnabled ? I18n.trFor("typingSounds", "Active") : I18n.trFor("typingSounds", "Disabled")
    ccWidgetIsActive: daemon ? daemon.soundEnabled : false
    ccDetailHeight: {
        const hasWarning = !!(root.daemon && (root.daemon.inputToolMissing || root.daemon.notInInputGroup));
        return hasWarning ? 390 : 330;
    }

    onCcWidgetToggled: {
        if (daemon) {
            var newState = !daemon.soundEnabled;
            daemon.saveSetting("soundEnabled", newState);
        }
    }

    ccDetailContent: Component {
        Item {
            id: detailRoot
            implicitHeight: detailColumn.height

            readonly property string title: I18n.trFor("typingSounds", "Typing Sounds")

            DFlickable {
                anchors.fill: parent
                contentHeight: detailColumn.height
                clip: true

                Column {
                    id: detailColumn
                    width: parent.width
                    spacing: CcMetrics.detailContentGap

                    // ── Warning Banner ───────────────────────────────────────
                    InputWarningBanner {
                        active: !!(root.daemon && (root.daemon.inputToolMissing || root.daemon.notInInputGroup))
                        text: root.daemon?.notInInputGroup
                            ? I18n.trFor("typingSounds", "User not in 'input' group (run: sudo usermod -aG input $USER)")
                            : I18n.trFor("typingSounds", "Missing tool: %1").arg(root.daemon?.requiredTool ?? "libinput")
                    }

                    CcGroup {
                        SettingsSliderRow {
                            text: I18n.trFor("typingSounds", "Volume")
                            value: root.daemon ? root.daemon.volume : 100
                            minimum: 0
                            maximum: 200
                            step: 1
                            unit: "%"
                            onSliderValueChanged: newValue => {
                                if (root.daemon && newValue !== root.daemon.volume)
                                    root.daemon.saveSetting("volume", newValue);
                            }
                        }

                        CcToggleRow {
                            iconName: "mouse"
                            text: I18n.trFor("typingSounds", "Mouse Click Sounds")
                            checked: root.daemon ? root.daemon.mouseEnabled : false
                            onToggled: checked => root.daemon?.saveSetting("mouseEnabled", checked)
                        }
                    }

                    CcGroup {
                        SettingsDropdownRow {
                            text: I18n.trFor("typingSounds", "Sound Pack")
                            options: root.packOptions.map(function(o) { return o.label; })
                            optionValues: root.packOptions.map(function(o) { return o.value; })
                            currentValue: root.daemon?.selectedPackPath ?? ""
                            onValueChanged: val => root.daemon?.saveSetting("selectedPackPath", val)
                        }

                        SettingsDropdownRow {
                            text: I18n.trFor("typingSounds", "Keyboard Device")
                            options: root.deviceOptions.map(function(o) { return o.label; })
                            optionValues: root.deviceOptions.map(function(o) { return o.value; })
                            currentValue: root.daemon?.selectedDevicePath ?? "auto"
                            onValueChanged: val => root.daemon?.saveSetting("selectedDevicePath", val)
                        }

                        CcListRow {
                            iconName: "play_arrow"
                            title: I18n.trFor("typingSounds", "Test Sound")
                            clickable: true
                            onClicked: root.daemon?.triggerKeySound(57)
                        }
                    }
                }
            }
        }
    }
}
