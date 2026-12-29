pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.Modules.Settings.Widgets
import "./shared"

PluginSettings {
    id: root

    pluginId: "persona3PowerMenu"

    readonly property bool defaultEnableIntroSequence: true
    readonly property bool defaultEnableBackgroundVideo: true
    readonly property bool defaultMatchShellPalette: true
    readonly property bool defaultTransparentWater: true
    readonly property bool defaultShowKeyHints: true
    readonly property bool defaultShowShortcutBadges: true
    readonly property bool defaultShowUptime: true

    property bool enableIntroSequence: defaultEnableIntroSequence
    property bool enableBackgroundVideo: defaultEnableBackgroundVideo
    property bool matchShellPalette: defaultMatchShellPalette
    property bool transparentWater: defaultTransparentWater
    property bool showKeyHints: defaultShowKeyHints
    property bool showShortcutBadges: defaultShowShortcutBadges
    property bool showUptime: defaultShowUptime

    function loadSettings() {
        if (!pluginService)
            return;
        enableIntroSequence = loadValue("enableIntroSequence", defaultEnableIntroSequence);
        enableBackgroundVideo = loadValue("enableBackgroundVideo", defaultEnableBackgroundVideo);
        matchShellPalette = loadValue("matchShellPalette", defaultMatchShellPalette);
        transparentWater = loadValue("transparentWater", defaultTransparentWater);
        showKeyHints = loadValue("showKeyHints", defaultShowKeyHints);
        showShortcutBadges = loadValue("showShortcutBadges", defaultShowShortcutBadges);
        showUptime = loadValue("showUptime", defaultShowUptime);
    }

    Component.onCompleted: loadSettings()
    onPluginServiceChanged: loadSettings()

    Column {
        width: parent ? parent.width : 0
        spacing: 0

        SettingsSectionLabel {
            width: parent.width
            text: I18n.trFor("persona3PowerMenu", "Appearance & Media")
        }

        SettingsGroup {
            width: parent.width
            slotColor: SettingsMetrics.controlColor

            SettingsToggleRow {
                text: I18n.trFor("persona3PowerMenu", "Intro Frame Sequence")
                checked: root.enableIntroSequence
                onToggled: checked => {
                    root.enableIntroSequence = checked;
                    root.saveValue("enableIntroSequence", checked);
                }
            }

            SettingsToggleRow {
                text: I18n.trFor("persona3PowerMenu", "Background Video")
                checked: root.enableBackgroundVideo
                onToggled: checked => {
                    root.enableBackgroundVideo = checked;
                    root.saveValue("enableBackgroundVideo", checked);
                }
            }

            SettingsToggleRow {
                text: I18n.trFor("persona3PowerMenu", "Match Shell Palette")
                checked: root.matchShellPalette
                onToggled: checked => {
                    root.matchShellPalette = checked;
                    root.saveValue("matchShellPalette", checked);
                }
            }

            SettingsToggleRow {
                text: I18n.trFor("persona3PowerMenu", "Transparent Water")
                checked: root.transparentWater
                onToggled: checked => {
                    root.transparentWater = checked;
                    root.saveValue("transparentWater", checked);
                }
            }
        }

        SettingsSectionLabel {
            width: parent.width
            text: I18n.trFor("persona3PowerMenu", "Behavior")
        }

        SettingsGroup {
            width: parent.width
            slotColor: SettingsMetrics.controlColor

            SettingsToggleRow {
                text: I18n.trFor("persona3PowerMenu", "Show Shortcut Badges")
                checked: root.showShortcutBadges
                onToggled: checked => {
                    root.showShortcutBadges = checked;
                    root.saveValue("showShortcutBadges", checked);
                }
            }

            SettingsToggleRow {
                text: I18n.trFor("persona3PowerMenu", "Show Key Hints")
                checked: root.showKeyHints
                onToggled: checked => {
                    root.showKeyHints = checked;
                    root.saveValue("showKeyHints", checked);
                }
            }

            SettingsToggleRow {
                text: I18n.trFor("persona3PowerMenu", "Show Uptime")
                checked: root.showUptime
                onToggled: checked => {
                    root.showUptime = checked;
                    root.saveValue("showUptime", checked);
                }
            }
        }

        IpcCommandsSection {
            settingsRoot: root
            title: I18n.trFor("persona3PowerMenu", "IPC Commands")
            items: [
                {
                    label: I18n.trFor("persona3PowerMenu", "Toggle Menu"),
                    text: "dms ipc call persona3PowerMenu toggle"
                },
                {
                    label: I18n.trFor("persona3PowerMenu", "Open Menu"),
                    text: "dms ipc call persona3PowerMenu open"
                },
                {
                    label: I18n.trFor("persona3PowerMenu", "Close Menu"),
                    text: "dms ipc call persona3PowerMenu close"
                }
            ]
        }

        CreditsSection {
            settingsRoot: root
            title: I18n.trFor("persona3PowerMenu", "Credits")
            items: [
                {
                    author: "ATLUS / SEGA",
                    url: "https://atlus.com",
                    role: I18n.trFor("persona3PowerMenu", "Persona 3 Reload IP, UI design, and visual assets (©ATLUS. ©SEGA.)"),
                    icon: "info"
                },
                {
                    author: "Yujonpradhananga",
                    url: "https://github.com/Yujonpradhananga/Persona-Quickshell",
                    role: I18n.trFor("persona3PowerMenu", "Original Quickshell layout and optimized transition/loop video assets"),
                    icon: "code"
                }
            ]
        }
    }
}
