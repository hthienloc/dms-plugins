import QtQuick
import qs.DCommon.Widgets
import qs.Modules.Settings.Widgets

Column {
    id: section

    width: parent ? parent.width : 0
    spacing: 0

    property var settingsRoot: null
    required property string title
    required property var items
    property string expandedKey: "creditsExpanded"
    property bool defaultExpanded: true
    property bool expanded: defaultExpanded
    property color slotColor: SettingsMetrics.controlColor

    function reload() {
        if (settingsRoot && settingsRoot.pluginService && expandedKey)
            expanded = settingsRoot.loadValue(expandedKey, defaultExpanded);
    }

    Component.onCompleted: reload()

    Connections {
        target: section.settingsRoot
        function onPluginServiceChanged() {
            section.reload();
        }
    }

    SettingsSectionLabel {
        width: parent.width
        text: section.title
        collapsible: true
        expanded: section.expanded
        onToggleRequested: {
            section.expanded = !section.expanded;
            if (section.settingsRoot && section.settingsRoot.pluginService && section.expandedKey)
                section.settingsRoot.saveValue(section.expandedKey, section.expanded);
        }
    }

    SettingsGroup {
        width: parent.width
        slotColor: section.slotColor
        visible: section.expanded

        Repeater {
            model: section.items

            delegate: SettingsRow {
                required property var modelData
                title: modelData.author
                subtitle: modelData.role
                iconName: modelData.icon
                iconBox: true
                clickable: true
                showChevron: true
                onClicked: Qt.openUrlExternally(modelData.url)
            }
        }
    }
}
