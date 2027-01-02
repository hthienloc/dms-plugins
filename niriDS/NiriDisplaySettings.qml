import "./shared"
import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Modules.Settings.Widgets

PluginSettings {
    id: root
    pluginId: "niriDS"

    readonly property string defaultConnectionAction: "show_menu"
    readonly property bool defaultEnableFallback: true
    readonly property string defaultFallbackDisplay: ""
    readonly property var defaultProfileOrder: ["external_only", "extend", "mirror", "internal_only"]

    property string connectionAction: defaultConnectionAction
    property bool enableFallback: defaultEnableFallback
    property string fallbackDisplay: defaultFallbackDisplay
    property var profileOrder: defaultProfileOrder

    readonly property var allProfileItems: ({
        "external_only": { iconName: "tv", label: I18n.trFor("niriDS", "External Only"), profile: "external_only" },
        "extend": { iconName: "grid_view", label: I18n.trFor("niriDS", "Extended"), profile: "extend" },
        "mirror": { iconName: "screen_share", label: I18n.trFor("niriDS", "Mirror"), profile: "mirror" },
        "internal_only": { iconName: "computer", label: I18n.trFor("niriDS", "Internal Only"), profile: "internal_only" }
    })

    readonly property var orderedProfileItems: {
        const result = [];
        for (let i = 0; i < profileOrder.length; i++) {
            const base = allProfileItems[profileOrder[i]];
            if (base)
                result.push(Object.assign({}, base, { shortcut: String(result.length + 1) }));
        }
        return result;
    }

    function normalizeProfileOrder(raw) {
        const seen = {};
        const next = [];
        if (Array.isArray(raw)) {
            for (let i = 0; i < raw.length; i++) {
                const key = raw[i];
                if (allProfileItems[key] && !seen[key]) {
                    seen[key] = true;
                    next.push(key);
                }
            }
        }
        for (let i = 0; i < defaultProfileOrder.length; i++) {
            const key = defaultProfileOrder[i];
            if (!seen[key])
                next.push(key);
        }
        return next;
    }

    function setSetting(key, value) {
        root[key] = value;
        root.saveValue(key, value);
    }

    function loadSettings() {
        if (!pluginService)
            return;
        connectionAction = loadValue("connectionAction", defaultConnectionAction);
        enableFallback = loadValue("enableFallback", defaultEnableFallback);
        fallbackDisplay = loadValue("fallbackDisplay", defaultFallbackDisplay);
        profileOrder = normalizeProfileOrder(loadValue("profileOrder", defaultProfileOrder));
    }

    Component.onCompleted: loadSettings()
    onPluginServiceChanged: loadSettings()

    Column {
        width: parent ? parent.width : 0
        spacing: 0

        SettingsSectionLabel {
            width: parent.width
            text: I18n.trFor("niriDS", "Display Behavior")
        }

        SettingsGroup {
            width: parent.width
            slotColor: SettingsMetrics.controlColor

            SettingsDropdownRow {
                text: I18n.trFor("niriDS", "When monitor is connected")
                options: [
                    I18n.trFor("niriDS", "Show Menu"),
                    I18n.trFor("niriDS", "External Only"),
                    I18n.trFor("niriDS", "Extended"),
                    I18n.trFor("niriDS", "Internal Only"),
                    I18n.trFor("niriDS", "Mirror"),
                    I18n.trFor("niriDS", "Do Nothing")
                ]
                optionValues: ["show_menu", "external_only", "extend", "internal_only", "mirror", "none"]
                currentValue: root.connectionAction
                modified: root.connectionAction !== root.defaultConnectionAction
                resetByKeys: false
                onResetRequested: root.setSetting("connectionAction", root.defaultConnectionAction)
                onValueChanged: val => root.setSetting("connectionAction", val)
            }

            SettingsToggleRow {
                text: I18n.trFor("niriDS", "Enable safety fallback")
                description: I18n.trFor("niriDS", "Re-enable laptop screen when all external monitors disconnect.")
                checked: root.enableFallback
                modified: root.enableFallback !== root.defaultEnableFallback
                resetByKeys: false
                onResetRequested: root.setSetting("enableFallback", root.defaultEnableFallback)
                onToggled: isChecked => root.setSetting("enableFallback", isChecked)
            }

            SettingsTextFieldRow {
                id: fallbackDisplayField
                text: I18n.trFor("niriDS", "Preferred internal display")
                description: I18n.trFor("niriDS", "e.g. eDP-1. Empty = auto-detect.")
                placeholderText: "eDP-1"
                value: root.fallbackDisplay
                modified: root.fallbackDisplay !== root.defaultFallbackDisplay
                onResetRequested: {
                    root.setSetting("fallbackDisplay", root.defaultFallbackDisplay);
                    fallbackDisplayField.value = root.defaultFallbackDisplay;
                }
                onValueEdited: newValue => root.setSetting("fallbackDisplay", newValue)
            }
        }
    }

    Column {
        width: parent ? parent.width : 0
        spacing: 0

        SettingsSectionLabel {
            width: parent.width
            text: I18n.trFor("niriDS", "Project Order")
        }

        SettingsGroup {
            width: parent.width
            slotColor: SettingsMetrics.controlColor

            SettingsReorderList {
                id: orderList
                width: parent.width
                model: root.orderedProfileItems
                onReordered: indices => {
                    const next = root.normalizeProfileOrder(indices.map(i => root.orderedProfileItems[i]?.profile).filter(Boolean));
                    root.setSetting("profileOrder", next);
                }

                delegate: SettingsReorderRow {
                    id: orderRow
                    required property var modelData
                    reorderList: orderList
                    iconName: orderRow.modelData.iconName
                    title: orderRow.modelData.label

                    DKeycap {
                        anchors.verticalCenter: parent.verticalCenter
                        text: orderRow.modelData.shortcut
                        color: Theme.blend(orderRow.rowColor, Theme.onSurface, Theme.stateLayerHover)
                    }
                }
            }
        }
    }

    IpcCommandsSection {
        settingsRoot: root
        title: I18n.trFor("niriDS", "IPC Commands")
        defaultExpanded: false
        items: [
            { label: I18n.trFor("niriDS", "Toggle Modal"), text: "dms ipc call niriDS toggle" },
            { label: I18n.trFor("niriDS", "Open Modal"), text: "dms ipc call niriDS open" },
            { label: I18n.trFor("niriDS", "Close Modal"), text: "dms ipc call niriDS close" },
            { label: I18n.trFor("niriDS", "Apply: Internal Only"), text: "dms ipc call niriDS apply internal_only" },
            { label: I18n.trFor("niriDS", "Apply: External Only"), text: "dms ipc call niriDS apply external_only" },
            { label: I18n.trFor("niriDS", "Apply: Extend Displays"), text: "dms ipc call niriDS apply extend" },
            { label: I18n.trFor("niriDS", "Apply: Mirror Displays"), text: "dms ipc call niriDS apply mirror" },
            { label: I18n.trFor("niriDS", "Niri Binding Configuration"), text: "Mod+P { spawn \"dms\" \"ipc\" \"call\" \"niriDS\" \"toggle\"; }" }
        ]
    }

    UsageGuideSection {
        settingsRoot: root
        title: I18n.trFor("niriDS", "How to Use")
        items: [
            {
                icon: "monitor",
                title: I18n.trFor("niriDS", "Display Selector"),
                subtitle: I18n.trFor("niriDS", "Open the display selector from the Control Center or configured keybindings.")
            },
            {
                icon: "tune",
                title: I18n.trFor("niriDS", "Manual Control"),
                subtitle: I18n.trFor("niriDS", "Manual Control toggles are session-only; use DMS Settings → Displays for persistent settings.")
            }
        ]
    }
}
