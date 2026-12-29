import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.Services
import qs.DCommon.Widgets

PluginSettings {
    id: root

    pluginId: "quickCapture"

    readonly property var liveData: SettingsData.pluginSettings[pluginId] ?? ({})
    readonly property var daemon: PluginService.pluginDaemonInstances[pluginId] ?? null

    readonly property var tabs: [
        {
            label: I18n.trFor("quickCapture", "Capture"),
            icon: "camera",
            source: "components/settings/CaptureTab.qml"
        },
        {
            label: I18n.trFor("quickCapture", "Recording"),
            icon: "videocam",
            source: "components/settings/RecordingTab.qml"
        },
        {
            label: I18n.trFor("quickCapture", "Save"),
            icon: "save",
            source: "components/settings/SaveTab.qml"
        },
        {
            label: I18n.trFor("quickCapture", "Toolbar"),
            icon: "dock",
            source: "components/settings/ToolbarTab.qml"
        },
        {
            label: I18n.trFor("quickCapture", "Color Palette"),
            icon: "palette",
            source: "components/settings/PaletteTab.qml"
        },
        {
            label: I18n.trFor("quickCapture", "Editor"),
            icon: "aspect_ratio",
            source: "components/settings/EditorTab.qml"
        },
        {
            label: I18n.trFor("quickCapture", "Tools"),
            icon: "tune",
            source: "components/settings/ToolsTab.qml"
        },
        {
            label: I18n.trFor("quickCapture", "Background"),
            icon: "wallpaper",
            source: "components/settings/BackgroundTab.qml"
        },
        {
            label: I18n.trFor("quickCapture", "Watermark"),
            icon: "branding_watermark",
            source: "components/settings/WatermarkTab.qml"
        },
        {
            label: I18n.trFor("quickCapture", "Float Window"),
            icon: "open_in_new",
            source: "components/settings/FloatWindowTab.qml"
        },
        {
            label: I18n.trFor("quickCapture", "Radial Menu"),
            icon: "mouse",
            source: "components/settings/RadialMenuTab.qml"
        },
        {
            label: I18n.trFor("quickCapture", "Help"),
            icon: "menu_book",
            source: "components/settings/HelpTab.qml"
        }
    ]

    property int currentTab: 0

    CaptureConfig {
        id: captureConfig
        pluginData: root.liveData
    }

    DFilterChips {
        width: parent.width
        model: root.tabs
        currentIndex: root.currentTab
        showCheck: false
        chipHeight: 32
        chipRadius: 16
        onSelectionChanged: index => root.currentTab = index
    }

    Loader {
        id: tabLoader
        width: parent.width
        source: Qt.resolvedUrl(root.tabs[root.currentTab].source)
        onLoaded: {
            item.config = captureConfig;
            if (item.settings !== undefined)
                item.settings = root;
            if (item.daemon !== undefined)
                item.daemon = root.daemon;
        }

        function loadValue() {
            if (item && typeof item.loadValue === "function")
                item.loadValue();
        }
    }
}
