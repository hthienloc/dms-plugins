import QtQuick
import Quickshell
import qs.Common
import qs.Modals.Common
import qs.Services
import qs.DCommon.Widgets
import "./shared"

DModal {
    id: root

    layerNamespace: "dms:plugins:niriDS"
    keepPopoutsOpen: true
    useOverlayLayer: true
    property int selectedIndex: 0
    property int optionCount: NiriDS.displays ? NiriDS.displays.length : 0
    property rect parentBounds: Qt.rect(0, 0, 0, 0)
    readonly property bool hasExternal: NiriDS.hasExternal
    readonly property var profileItems: [
        { iconName: "tv", label: I18n.trFor("niriDS", "External Only"), shortcut: "1", profile: "external_only", needsExternal: true },
        { iconName: "grid_view", label: I18n.trFor("niriDS", "Extended"), shortcut: "2", profile: "extend", needsExternal: true },
        { iconName: "screen_share", label: I18n.trFor("niriDS", "Mirror"), shortcut: "3", profile: "mirror", needsExternal: true },
        { iconName: "computer", label: I18n.trFor("niriDS", "Internal Only"), shortcut: "4", profile: "internal_only", needsExternal: false }
    ]

    function isOnlyEnabled(item) {
        if (!item || item.disabled)
            return false;
        const displays = NiriDS ? NiriDS.displays : [];
        return displays.filter(d => !d.disabled).length === 1;
    }

    function openCentered() {
        parentBounds = Qt.rect(0, 0, 0, 0);
        const bgOpacity = PluginService ? PluginService.loadPluginData("niriDS", "bgOpacity", 50) : 50;
        backgroundOpacity = bgOpacity / 100.0;
        open();
    }

    shouldBeVisible: false
    modalWidth: 400
    modalHeight: (typeof contentLoader !== 'undefined' && contentLoader && contentLoader.item) ? contentLoader.item.implicitHeight : 450
    enableShadow: true
    positioning: parentBounds.width > 0 ? "custom" : "center"

    customPosition: {
        if (parentBounds.width > 0) {
            const centerX = parentBounds.x + (parentBounds.width - modalWidth) / 2;
            const centerY = parentBounds.y + (parentBounds.height - modalHeight) / 2;
            return Qt.point(centerX, centerY);
        }
        return Qt.point(0, 0);
    }

    onBackgroundClicked: () => close()
    onOpened: () => {
        const displays = NiriDS ? NiriDS.displays : [];
        let firstSelectable = 0;
        for (let i = 0; i < displays.length; i++) {
            if (!root.isOnlyEnabled(displays[i])) {
                firstSelectable = i;
                break;
            }
        }
        selectedIndex = firstSelectable;
        Qt.callLater(() => {
            if (modalFocusScope) modalFocusScope.forceActiveFocus();
        });
    }

    modalFocusScope.Keys.onPressed: event => {
        function getNextEnabledIndex(current, direction) {
            const displays = NiriDS ? NiriDS.displays : [];
            let count = 0;
            let index = current;

            while (count < optionCount) {
                index = (index + direction + optionCount) % optionCount;
                if (!root.isOnlyEnabled(displays[index]))
                    return index;
                count++;
            }
            return current;
        }

        switch (event.key) {
            case Qt.Key_Up:
            case Qt.Key_Backtab:
                selectedIndex = getNextEnabledIndex(selectedIndex, -1);
                event.accepted = true;
                break;
            case Qt.Key_Down:
            case Qt.Key_Tab:
                selectedIndex = getNextEnabledIndex(selectedIndex, 1);
                event.accepted = true;
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
                if (optionCount > 0) {
                    const item = (NiriDS && NiriDS.displays) ? NiriDS.displays[selectedIndex] : null;
                    if (!root.isOnlyEnabled(item))
                        NiriDS.toggleDisable(item);
                }
                event.accepted = true;
                break;
            case Qt.Key_1:
                if (hasExternal) { NiriDS.apply("external_only"); root.close(); }
                event.accepted = true;
                break;
            case Qt.Key_2:
                if (hasExternal) { NiriDS.apply("extend"); root.close(); }
                event.accepted = true;
                break;
            case Qt.Key_3:
                if (hasExternal) { NiriDS.apply("mirror"); root.close(); }
                event.accepted = true;
                break;
            case Qt.Key_4:
                NiriDS.apply("internal_only");
                root.close();
                event.accepted = true;
                break;
        }
    }

    content: Component {
        Item {
            implicitHeight: mainColumn.implicitHeight + Theme.spacingL * 2
            width: root.modalWidth

            Column {
                id: mainColumn
                anchors.fill: parent
                anchors.margins: Theme.spacingL
                spacing: Theme.spacingL

                // Section 1: Display Profiles
                Column {
                    id: profileSection
                    width: parent.width
                    spacing: Theme.spacingS

                    StyledText {
                        text: I18n.trFor("niriDS", "Project")
                        font.pixelSize: Theme.fontSizeMedium
                        color: Theme.surfaceText
                        font.weight: Font.Medium
                        opacity: 0.6
                        bottomPadding: Theme.spacingS
                    }

                    Repeater {
                        model: root.profileItems

                        delegate: ShortcutCard {
                            required property var modelData
                            iconName: modelData.iconName
                            label: modelData.label
                            shortcut: modelData.shortcut
                            disabled: modelData.needsExternal && !root.hasExternal
                            onClicked: {
                                NiriDS.apply(modelData.profile);
                                root.close();
                            }
                        }
                    }
                }

                // Section 2: Manual Output Toggles
                Column {
                    width: parent.width
                    spacing: Theme.spacingS

                    StyledText {
                        text: I18n.trFor("niriDS", "Manual Control")
                        font.pixelSize: Theme.fontSizeMedium
                        color: Theme.surfaceText
                        font.weight: Font.Medium
                        opacity: 0.6
                        topPadding: Theme.spacingM
                        bottomPadding: Theme.spacingS
                    }

                    DListView {
                        width: parent.width
                        spacing: Theme.spacingS
                        height: (60 * root.optionCount) + Theme.spacingS

                        model: ScriptModel {
                            id: dispModel
                            values: NiriDS.displays
                        }

                        Connections {
                            target: NiriDS
                            function onDisplaysChanged() {
                                dispModel.values = [...NiriDS.displays];
                            }
                        }

                        delegate: DListItem {
                            id: outputRow
                            required property var modelData
                            required property int index

                            readonly property bool isOnlyEnabled: root.isOnlyEnabled(modelData)

                            width: ListView.view ? ListView.view.width : parent.width
                            implicitHeight: 60
                            isSelected: root.selectedIndex === index
                            firstInGroup: index === 0
                            lastInGroup: index === root.optionCount - 1
                            enabled: !isOnlyEnabled
                            onClicked: {
                                if (!outputRow.isOnlyEnabled)
                                    NiriDS.toggleDisable(outputRow.modelData);
                            }

                            DIcon {
                                id: iIcon
                                name: (outputRow.modelData && outputRow.modelData.name && NiriDS.isInternalName(outputRow.modelData.name)) ? "computer" : "tv"
                                size: Theme.iconSize
                                color: outputRow.contentColor
                                anchors.left: parent.left
                                anchors.leftMargin: Theme.spacingL
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            StyledText {
                                text: outputRow.modelData ? (outputRow.modelData.friendlyName || "Unknown") : "Unknown"
                                font.pixelSize: Theme.fontSizeMedium
                                color: outputRow.contentColor
                                font.weight: Font.Medium
                                anchors.left: iIcon.right
                                anchors.leftMargin: Theme.spacingL
                                anchors.right: statusDot.left
                                anchors.rightMargin: Theme.spacingM
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                            }

                            StatusDot {
                                id: statusDot
                                active: !(outputRow.modelData && outputRow.modelData.disabled)
                                anchors.right: parent.right
                                anchors.rightMargin: Theme.spacingL
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    StyledText {
                        text: I18n.trFor("niriDS", "No displays detected...")
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceText
                        opacity: 0.4
                        visible: root.optionCount === 0
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                }
            }
        }
    }
}
