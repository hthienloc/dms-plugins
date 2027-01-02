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
    readonly property int rowHeight: 60
    property int selectedIndex: 0
    property int optionCount: NiriDS.displays ? NiriDS.displays.length : 0
    property rect parentBounds: Qt.rect(0, 0, 0, 0)
    readonly property bool hasExternal: NiriDS.hasExternal
    readonly property var defaultProfileOrder: ["external_only", "extend", "mirror", "internal_only"]
    property var profileOrder: defaultProfileOrder
    readonly property var allProfileItems: ({
        "external_only": { iconName: "tv", label: I18n.trFor("niriDS", "External Only"), profile: "external_only", needsExternal: true },
        "extend": { iconName: "grid_view", label: I18n.trFor("niriDS", "Extended"), profile: "extend", needsExternal: true },
        "mirror": { iconName: "screen_share", label: I18n.trFor("niriDS", "Mirror"), profile: "mirror", needsExternal: true },
        "internal_only": { iconName: "computer", label: I18n.trFor("niriDS", "Internal Only"), profile: "internal_only", needsExternal: false }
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

    function loadProfileOrder() {
        const raw = PluginService ? PluginService.loadPluginData("niriDS", "profileOrder", defaultProfileOrder) : defaultProfileOrder;
        profileOrder = normalizeProfileOrder(raw);
    }

    function applyProfileBySlot(slotIndex) {
        const item = orderedProfileItems[slotIndex];
        if (!item)
            return;
        if (item.needsExternal && !hasExternal)
            return;
        NiriDS.apply(item.profile);
        root.close();
    }

    Component.onCompleted: loadProfileOrder()

    function isOnlyEnabled(item) {
        if (!item || item.disabled)
            return false;
        const displays = NiriDS ? NiriDS.displays : [];
        return displays.filter(d => !d.disabled).length === 1;
    }

    function openCentered() {
        parentBounds = Qt.rect(0, 0, 0, 0);
        loadProfileOrder();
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
                root.applyProfileBySlot(0);
                event.accepted = true;
                break;
            case Qt.Key_2:
                root.applyProfileBySlot(1);
                event.accepted = true;
                break;
            case Qt.Key_3:
                root.applyProfileBySlot(2);
                event.accepted = true;
                break;
            case Qt.Key_4:
                root.applyProfileBySlot(3);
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
                        color: Theme.surfaceVariantText
                        font.weight: Font.Medium
                        bottomPadding: Theme.spacingS
                    }

                    Repeater {
                        model: root.orderedProfileItems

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
                        color: Theme.surfaceVariantText
                        font.weight: Font.Medium
                        topPadding: Theme.spacingM
                        bottomPadding: Theme.spacingS
                    }

                    DListView {
                        width: parent.width
                        spacing: Theme.spacingS
                        height: root.optionCount > 0 ? (root.optionCount * root.rowHeight + (root.optionCount - 1) * Theme.spacingS) : 0

                        model: ScriptModel {
                            id: dispModel
                            values: NiriDS.displays
                        }

                        delegate: DListItem {
                            id: outputRow
                            required property var modelData
                            required property int index

                            readonly property bool isOnlyEnabled: root.isOnlyEnabled(modelData)

                            width: ListView.view ? ListView.view.width : parent.width
                            implicitHeight: root.rowHeight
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
                                text: outputRow.modelData ? (outputRow.modelData.friendlyName || I18n.trFor("niriDS", "Unknown")) : I18n.trFor("niriDS", "Unknown")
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
                        color: Theme.surfaceVariantText
                        visible: root.optionCount === 0
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                }
            }
        }
    }
}
