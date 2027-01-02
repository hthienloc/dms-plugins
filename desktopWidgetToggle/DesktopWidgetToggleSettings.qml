import "./shared"
import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Modules.Settings.Widgets
import qs.Services

PluginSettings {
    id: root
    pluginId: "desktopWidgetToggle"

    readonly property string defaultDisplayMode: "all"
    readonly property string defaultConflictMode: "single"
    readonly property int defaultAutoDismissDuration: 0

    property string displayMode: defaultDisplayMode
    property string conflictMode: defaultConflictMode
    property int currentAutoDismissDuration: defaultAutoDismissDuration

    property var groups: {
        settingChanged;
        return loadValue("groups", [
            { "id": "g1", "name": "Group 1", "icon": "widgets", "widgets": [] }
        ]);
    }

    property int selectedGroupIndex: 0
    property int selectedGroupSubTabIndex: 0

    property var tabModel: {
        let list = [];
        for (let i = 0; i < groups.length; i++) {
            list.push({
                "text": groups[i].name || "Group " + (i + 1),
                "icon": groups[i].icon || "widgets",
                "isAction": false
            });
        }
        list.push({
            "text": "",
            "icon": "add",
            "isAction": true
        });
        return list;
    }

    property var subTabModel: [
        { "text": I18n.trFor("desktopWidgetToggle", "Group"), "icon": "settings", "isAction": false },
        { "text": I18n.trFor("desktopWidgetToggle", "Widgets"), "icon": "widgets", "isAction": false }
    ]

    function loadSettings() {
        if (!pluginService)
            return;
        displayMode = loadValue("displayMode", defaultDisplayMode);
        conflictMode = loadValue("conflictMode", defaultConflictMode);
        loadCurrentGroupAutoDismiss();
    }

    function loadCurrentGroupAutoDismiss() {
        if (!pluginService || !activeGroupDetails.currentGroup)
            return;
        currentAutoDismissDuration = loadValue("autoDismissDuration_" + activeGroupDetails.currentGroup.id, defaultAutoDismissDuration);
    }

    Component.onCompleted: loadSettings()
    onPluginServiceChanged: loadSettings()

    function saveGroups(newGroups) {
        saveValue("groups", newGroups);
    }

    function renameGroup(index, newName) {
        let updated = JSON.parse(JSON.stringify(groups));
        updated[index].name = newName;
        saveGroups(updated);
    }

    function changeGroupIcon(index, newIcon) {
        let updated = JSON.parse(JSON.stringify(groups));
        updated[index].icon = newIcon;
        saveGroups(updated);
    }

    function updateGroupControl(index, key, value) {
        let updated = JSON.parse(JSON.stringify(groups));
        updated[index][key] = value;
        saveGroups(updated);
    }

    function addGroup() {
        let updated = JSON.parse(JSON.stringify(groups));
        const newId = "g_" + Date.now() + "_" + Math.random().toString(36).slice(2, 11);
        updated.push({
            "id": newId,
            "name": "New Group",
            "icon": "widgets",
            "widgets": [],
            "overrideIndividual": false,
            "widgetOverrides": {}
        });
        saveGroups(updated);
        selectedGroupIndex = updated.length - 1;
    }

    function deleteGroup(index) {
        if (groups.length <= 1)
            return;
        let updated = JSON.parse(JSON.stringify(groups));
        const deletedId = updated[index].id;

        let activeIds = loadValue("activeGroupIds", []);
        if (activeIds.includes(deletedId)) {
            activeIds = activeIds.filter(id => id !== deletedId);
            saveValue("activeGroupIds", activeIds);
            saveValue("activeGroupId", activeIds.length > 0 ? activeIds[0] : "");
        }

        updated.splice(index, 1);
        saveGroups(updated);

        if (selectedGroupIndex >= updated.length) {
            selectedGroupIndex = updated.length - 1;
        }
    }

    function toggleWidgetInGroup(groupIndex, widgetId, isChecked) {
        let updated = JSON.parse(JSON.stringify(groups));
        let widgetList = updated[groupIndex].widgets || [];
        if (isChecked) {
            if (!widgetList.includes(widgetId)) {
                widgetList.push(widgetId);
            }
        } else {
            widgetList = widgetList.filter(id => id !== widgetId);
        }
        updated[groupIndex].widgets = widgetList;
        saveGroups(updated);
    }

    function selectAllWidgetsInGroup(groupIndex, selectAll) {
        let updated = JSON.parse(JSON.stringify(groups));
        if (selectAll) {
            let allIds = (SettingsData.desktopWidgetInstances || []).map(w => w.id);
            updated[groupIndex].widgets = allIds;
        } else {
            updated[groupIndex].widgets = [];
        }
        saveGroups(updated);
    }

    function updateWidgetOverride(groupIndex, widgetId, key, value) {
        let updated = JSON.parse(JSON.stringify(groups));
        if (!updated[groupIndex].widgetOverrides)
            updated[groupIndex].widgetOverrides = {};
        if (!updated[groupIndex].widgetOverrides[widgetId])
            updated[groupIndex].widgetOverrides[widgetId] = {};
        updated[groupIndex].widgetOverrides[widgetId][key] = value;
        saveGroups(updated);
    }

    Column {
        width: parent ? parent.width : 0
        spacing: 0

        SettingsSectionLabel {
            width: parent.width
            text: I18n.trFor("desktopWidgetToggle", "Widget Groups")
        }

        SettingsGroup {
            width: parent.width
            slotColor: SettingsMetrics.controlColor

            Column {
                width: parent.width
                spacing: Theme.spacingM

                DTabBar {
                    id: groupTabBar
                    width: parent.width
                    tabHeight: 48
                    model: root.tabModel
                    currentIndex: root.selectedGroupIndex
                    equalWidthTabs: false
                    showIcons: true

                    onTabClicked: index => {
                        root.selectedGroupIndex = index;
                    }

                    onActionTriggered: index => {
                        root.addGroup();
                    }
                }

                Column {
                    id: activeGroupDetails
                    width: parent.width
                    spacing: Theme.spacingM

                    readonly property var currentGroup: (root.groups && root.selectedGroupIndex >= 0 && root.selectedGroupIndex < root.groups.length) ? root.groups[root.selectedGroupIndex] : null

                    visible: currentGroup !== null
                    onCurrentGroupChanged: root.loadCurrentGroupAutoDismiss()

                    DTabBar {
                        width: parent.width
                        tabHeight: Theme.buttonHeightS
                        model: root.subTabModel
                        currentIndex: root.selectedGroupSubTabIndex
                        equalWidthTabs: true
                        showIcons: true
                        onTabClicked: index => {
                            root.selectedGroupSubTabIndex = index;
                        }
                    }

                    // ── Sub-Tab 1: Group Settings ────────────────────────────────────
                    Column {
                        width: parent.width
                        spacing: Theme.spacingM
                        visible: root.selectedGroupSubTabIndex === 0

                        Row {
                            width: parent.width
                            spacing: Theme.spacingM

                            Column {
                                width: parent.width - deleteBtn.width - 88 - Theme.spacingM * 2
                                spacing: Theme.spacingXS
                                anchors.bottom: parent.bottom

                                StyledText {
                                    text: I18n.trFor("desktopWidgetToggle", "Group Name")
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.surfaceVariantText
                                }

                                DTextField {
                                    width: parent.width
                                    height: Theme.buttonHeightS
                                    text: activeGroupDetails.currentGroup ? (activeGroupDetails.currentGroup.name || "") : ""
                                    placeholderText: I18n.trFor("desktopWidgetToggle", "e.g. Work Widgets")
                                    onEditingFinished: {
                                        if (activeGroupDetails.currentGroup) {
                                            root.renameGroup(root.selectedGroupIndex, text.trim());
                                        }
                                    }
                                }
                            }

                            Column {
                                width: 88
                                spacing: Theme.spacingXS
                                anchors.bottom: parent.bottom

                                StyledText {
                                    text: I18n.trFor("desktopWidgetToggle", "Icon")
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.surfaceVariantText
                                }

                                Row {
                                    width: parent.width
                                    spacing: Theme.spacingS

                                    DankIconPickerPlus {
                                        width: Theme.buttonHeightS
                                        height: Theme.buttonHeightS
                                        showText: false
                                        enabled: activeGroupDetails.currentGroup ? (activeGroupDetails.currentGroup.showIcon !== false) : true
                                        currentIcon: activeGroupDetails.currentGroup ? (activeGroupDetails.currentGroup.icon || "widgets") : "widgets"
                                        onIconSelected: (iconName, type) => {
                                            if (activeGroupDetails.currentGroup) {
                                                root.changeGroupIcon(root.selectedGroupIndex, iconName);
                                            }
                                        }
                                    }

                                    DActionButton {
                                        buttonSize: Theme.buttonHeightS
                                        circular: false
                                        iconName: (activeGroupDetails.currentGroup && activeGroupDetails.currentGroup.showIcon !== false) ? "visibility" : "visibility_off"
                                        backgroundColor: (activeGroupDetails.currentGroup && activeGroupDetails.currentGroup.showIcon !== false) ? Theme.primaryContainer : Theme.surfaceContainerHigh
                                        iconColor: (activeGroupDetails.currentGroup && activeGroupDetails.currentGroup.showIcon !== false) ? Theme.primary : Theme.surfaceVariantText
                                        onClicked: {
                                            if (activeGroupDetails.currentGroup) {
                                                const show = activeGroupDetails.currentGroup.showIcon !== false;
                                                root.updateGroupControl(root.selectedGroupIndex, "showIcon", !show);
                                            }
                                        }
                                    }
                                }
                            }

                            DButton {
                                id: deleteBtn
                                text: I18n.trFor("desktopWidgetToggle", "Delete")
                                iconName: "delete"
                                backgroundColor: Theme.error
                                textColor: Theme.onError
                                buttonHeight: Theme.buttonHeightS
                                enabled: root.groups.length > 1
                                anchors.bottom: parent.bottom
                                onClicked: {
                                    root.deleteGroup(root.selectedGroupIndex);
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 1
                            color: Theme.outline
                            opacity: 0.15
                        }

                        Column {
                            width: parent.width
                            spacing: Theme.spacingXS

                            StyledText {
                                text: I18n.trFor("desktopWidgetToggle", "Group Behavior")
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: Theme.surfaceText
                            }

                            DToggle {
                                width: parent.width
                                text: I18n.trFor("desktopWidgetToggle", "Show on Overlay")
                                checked: activeGroupDetails.currentGroup ? (activeGroupDetails.currentGroup.toggleOverlay !== false) : true
                                onToggled: isChecked => {
                                    if (activeGroupDetails.currentGroup) {
                                        root.updateGroupControl(root.selectedGroupIndex, "toggleOverlay", isChecked);
                                    }
                                }
                            }

                            DToggle {
                                visible: CompositorService.isNiri
                                width: parent.width
                                text: I18n.trFor("desktopWidgetToggle", "Show on Overview")
                                checked: activeGroupDetails.currentGroup ? !!activeGroupDetails.currentGroup.toggleOverview : false
                                onToggled: isChecked => {
                                    if (activeGroupDetails.currentGroup) {
                                        root.updateGroupControl(root.selectedGroupIndex, "toggleOverview", isChecked);
                                    }
                                }
                            }

                            DToggle {
                                visible: CompositorService.isNiri
                                width: parent.width
                                text: I18n.trFor("desktopWidgetToggle", "Show on Overview Only")
                                checked: activeGroupDetails.currentGroup ? !!activeGroupDetails.currentGroup.toggleOverviewOnly : false
                                onToggled: isChecked => {
                                    if (activeGroupDetails.currentGroup) {
                                        root.updateGroupControl(root.selectedGroupIndex, "toggleOverviewOnly", isChecked);
                                    }
                                }
                            }

                            DToggle {
                                width: parent.width
                                text: I18n.trFor("desktopWidgetToggle", "Click Through")
                                checked: activeGroupDetails.currentGroup ? !!activeGroupDetails.currentGroup.toggleClickThrough : false
                                onToggled: isChecked => {
                                    if (activeGroupDetails.currentGroup) {
                                        root.updateGroupControl(root.selectedGroupIndex, "toggleClickThrough", isChecked);
                                    }
                                }
                            }

                            DToggle {
                                width: parent.width
                                text: I18n.trFor("desktopWidgetToggle", "Hide when inactive")
                                checked: activeGroupDetails.currentGroup ? !!activeGroupDetails.currentGroup.hideWhenInactive : false
                                onToggled: isChecked => {
                                    if (activeGroupDetails.currentGroup) {
                                        root.updateGroupControl(root.selectedGroupIndex, "hideWhenInactive", isChecked);
                                    }
                                }
                            }

                            SettingsSliderRow {
                                text: I18n.trFor("desktopWidgetToggle", "Auto-dismiss Overlay")
                                description: I18n.trFor("desktopWidgetToggle", "0 = never.")
                                minimum: 0
                                maximum: 15
                                step: 1
                                unit: "s"
                                value: root.currentAutoDismissDuration
                                modified: root.currentAutoDismissDuration !== root.defaultAutoDismissDuration
                                resetByKeys: false
                                onResetRequested: {
                                    root.currentAutoDismissDuration = root.defaultAutoDismissDuration;
                                    if (activeGroupDetails.currentGroup) {
                                        root.saveValue("autoDismissDuration_" + activeGroupDetails.currentGroup.id, root.defaultAutoDismissDuration);
                                    }
                                }
                                onSliderDragFinished: finalValue => {
                                    root.currentAutoDismissDuration = finalValue;
                                    if (activeGroupDetails.currentGroup) {
                                        root.saveValue("autoDismissDuration_" + activeGroupDetails.currentGroup.id, finalValue);
                                    }
                                }
                            }
                        }
                    }

                    // ── Sub-Tab 2: Widget Settings ───────────────────────────────────
                    Column {
                        width: parent.width
                        spacing: Theme.spacingM
                        visible: root.selectedGroupSubTabIndex === 1

                        DToggle {
                            width: parent.width
                            text: I18n.trFor("desktopWidgetToggle", "Individual Widget Behavior")
                            checked: activeGroupDetails.currentGroup ? !!activeGroupDetails.currentGroup.overrideIndividual : false
                            onToggled: isChecked => {
                                if (activeGroupDetails.currentGroup) {
                                    root.updateGroupControl(root.selectedGroupIndex, "overrideIndividual", isChecked);
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 1
                            color: Theme.outline
                            opacity: 0.15
                        }

                        Column {
                            width: parent.width
                            spacing: Theme.spacingS

                            Item {
                                width: parent.width
                                height: Math.max(selectWidgetsTitle.implicitHeight, selectAllRow.implicitHeight)

                                StyledText {
                                    id: selectWidgetsTitle
                                    text: I18n.trFor("desktopWidgetToggle", "Select Widgets")
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Medium
                                    color: Theme.surfaceText
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Row {
                                    id: selectAllRow
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: Theme.spacingS
                                    visible: (SettingsData.desktopWidgetInstances || []).length > 0

                                    DButton {
                                        text: I18n.trFor("desktopWidgetToggle", "Select All")
                                        buttonHeight: Theme.buttonHeightXS
                                        horizontalPadding: Theme.spacingM
                                        backgroundColor: Theme.primaryContainer
                                        textColor: Theme.primary
                                        onClicked: root.selectAllWidgetsInGroup(root.selectedGroupIndex, true)
                                    }

                                    DButton {
                                        text: I18n.trFor("desktopWidgetToggle", "Deselect All")
                                        buttonHeight: Theme.buttonHeightXS
                                        horizontalPadding: Theme.spacingM
                                        backgroundColor: Theme.surfaceContainerHigh
                                        textColor: Theme.surfaceText
                                        onClicked: root.selectAllWidgetsInGroup(root.selectedGroupIndex, false)
                                    }
                                }
                            }

                            Repeater {
                                model: SettingsData.desktopWidgetInstances || []

                                delegate: Column {
                                    id: widgetItem
                                    required property var modelData
                                    width: parent.width
                                    spacing: Theme.spacingS

                                    readonly property bool isSelected: {
                                        if (!activeGroupDetails.currentGroup)
                                            return false;
                                        return (activeGroupDetails.currentGroup.widgets || []).includes(modelData.id);
                                    }

                                    DToggle {
                                        width: parent.width
                                        text: widgetItem.modelData.name || widgetItem.modelData.widgetType
                                        description: "ID: " + widgetItem.modelData.id
                                        checked: widgetItem.isSelected
                                        onToggled: isChecked => {
                                            root.toggleWidgetInGroup(root.selectedGroupIndex, widgetItem.modelData.id, isChecked);
                                        }
                                    }

                                    // ── Individual Overrides Selection Bar ───────────
                                    DButtonGroup {
                                        id: behaviorBar
                                        width: parent.width - Theme.spacingXL - Theme.spacingM
                                        x: Theme.spacingXL
                                        visible: widgetItem.isSelected && activeGroupDetails.currentGroup && !!activeGroupDetails.currentGroup.overrideIndividual
                                        selectionMode: "multi"
                                        size: "small"
                                        fillWidth: true
                                        checkEnabled: false
                                        spacing: Theme.spacingXS
                                        minButtonWidth: 0
                                        buttonPadding: Theme.spacingXS
                                        selectedColor: Theme.withAlpha(Theme.primary, 0.15)
                                        selectedContentColor: Theme.primary
                                        unselectedColor: Theme.surfaceContainerHigh
                                        unselectedContentColor: Theme.surfaceVariantText

                                        readonly property var activeModel: [
                                            { key: "toggleOverlay", label: I18n.trFor("desktopWidgetToggle", "Overlay") },
                                            { key: "toggleOverview", label: I18n.trFor("desktopWidgetToggle", "Overview"), visible: CompositorService.isNiri },
                                            { key: "toggleOverviewOnly", label: I18n.trFor("desktopWidgetToggle", "Overview Only"), visible: CompositorService.isNiri },
                                            { key: "toggleClickThrough", label: I18n.trFor("desktopWidgetToggle", "Click through") },
                                            { key: "hideWhenInactive", label: I18n.trFor("desktopWidgetToggle", "Hide inactive") }
                                        ].filter(m => m.visible !== false)

                                        readonly property var overrides: (activeGroupDetails.currentGroup && activeGroupDetails.currentGroup.widgetOverrides && activeGroupDetails.currentGroup.widgetOverrides[widgetItem.modelData.id]) || ({})
                                        readonly property var selectedLabels: activeModel.filter(m => m.key === "toggleOverlay" ? overrides.toggleOverlay !== false : !!overrides[m.key]).map(m => m.label)

                                        model: activeModel.map(m => m.label)
                                        currentSelection: selectedLabels

                                        onSelectionChanged: (index, selected) => {
                                            const item = behaviorBar.activeModel[index];
                                            if (item)
                                                root.updateWidgetOverride(root.selectedGroupIndex, widgetItem.modelData.id, item.key, selected);
                                            behaviorBar.currentSelection = Qt.binding(() => behaviorBar.selectedLabels);
                                        }
                                    }

                                    Item {
                                        width: 1
                                        height: Theme.spacingXS
                                        visible: widgetItem.isSelected && activeGroupDetails.currentGroup && !!activeGroupDetails.currentGroup.overrideIndividual
                                    }
                                }
                            }

                            StyledText {
                                text: I18n.trFor("desktopWidgetToggle", "No desktop widgets found.")
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                                visible: (SettingsData.desktopWidgetInstances || []).length === 0
                            }
                        }
                    }

                }
            }
        }
    }

    Column {
        width: parent ? parent.width : 0
        spacing: 0

        SettingsSectionLabel {
            width: parent.width
            text: I18n.trFor("desktopWidgetToggle", "Behavior")
        }

        SettingsGroup {
            width: parent.width
            slotColor: SettingsMetrics.controlColor

            SettingsButtonGroupRow {
                text: I18n.trFor("desktopWidgetToggle", "Bar Display Mode")
                model: [
                    I18n.trFor("desktopWidgetToggle", "Show All Groups"),
                    I18n.trFor("desktopWidgetToggle", "Minimal Popout")
                ]
                values: ["all", "minimal"]
                value: root.displayMode
                modified: root.displayMode !== root.defaultDisplayMode
                resetByKeys: false
                onResetRequested: {
                    root.displayMode = root.defaultDisplayMode;
                    root.saveValue("displayMode", root.defaultDisplayMode);
                }
                onValueSelected: val => {
                    root.displayMode = val;
                    root.saveValue("displayMode", val);
                }
            }

            SettingsDropdownRow {
                text: I18n.trFor("desktopWidgetToggle", "Toggle Mode")
                options: [
                    I18n.trFor("desktopWidgetToggle", "Single Active Group"),
                    I18n.trFor("desktopWidgetToggle", "Block Overlap"),
                    I18n.trFor("desktopWidgetToggle", "Allow All")
                ]
                optionValues: ["single", "overlap", "all"]
                currentValue: root.conflictMode
                modified: root.conflictMode !== root.defaultConflictMode
                resetByKeys: false
                onResetRequested: {
                    root.conflictMode = root.defaultConflictMode;
                    root.saveValue("conflictMode", root.defaultConflictMode);
                }
                onValueChanged: val => {
                    root.conflictMode = val;
                    root.saveValue("conflictMode", val);
                }
            }

            SettingsNoteRow {
                noteIconName: "info"
                tint: Theme.primary
                tintBackground: Theme.withAlpha(Theme.primary, 0.08)
                text: {
                    switch (root.conflictMode) {
                    case "single":
                        return I18n.trFor("desktopWidgetToggle", "Only one group can be active at a time.");
                    case "overlap":
                        return I18n.trFor("desktopWidgetToggle", "Allow multiple groups if they don't share widgets.");
                    case "all":
                        return I18n.trFor("desktopWidgetToggle", "No restrictions, multiple groups can be active.");
                    default:
                        return "";
                    }
                }
            }
        }
    }

    IpcCommandsSection {
        settingsRoot: root
        title: I18n.trFor("desktopWidgetToggle", "IPC Commands")
        defaultExpanded: false
        items: {
            const gid = (activeGroupDetails.currentGroup ? activeGroupDetails.currentGroup.id : "");
            return [
                { label: I18n.trFor("desktopWidgetToggle", "Toggle Selected Group"), text: "dms ipc call desktopWidgetToggle toggle \"" + gid + "\"" },
                { label: I18n.trFor("desktopWidgetToggle", "Activate Selected Group"), text: "dms ipc call desktopWidgetToggle activate \"" + gid + "\"" },
                { label: I18n.trFor("desktopWidgetToggle", "Deactivate Selected Group"), text: "dms ipc call desktopWidgetToggle deactivate \"" + gid + "\"" },
                { label: I18n.trFor("desktopWidgetToggle", "List Groups"), text: "dms ipc call desktopWidgetToggle list" }
            ];
        }
    }

    UsageGuideSection {
        settingsRoot: root
        title: I18n.trFor("desktopWidgetToggle", "How to Use")
        items: [
            {
                icon: "layers",
                title: I18n.trFor("desktopWidgetToggle", "Show Overlay"),
                subtitle: I18n.trFor("desktopWidgetToggle", "Click a group button on the bar to show its widgets above all windows.")
            },
            {
                icon: "wallpaper",
                title: I18n.trFor("desktopWidgetToggle", "Restore Layer"),
                subtitle: I18n.trFor("desktopWidgetToggle", "Click the group button again to return widgets to the desktop background.")
            }
        ]
    }
}
