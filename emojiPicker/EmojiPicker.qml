pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.Common
import qs.Modals.Common
import qs.Modules.Plugins
import qs.Services
import qs.DCommon.Widgets
import "emoji-data.js" as EmojiData

PluginComponent {
    id: root

    pluginId: "emojiPicker"
    pluginService: PluginService

    readonly property int pickerSize: {
        const configured = Number(root.pluginData?.pickerSize ?? 560);
        return [500, 560, 620].includes(configured) ? configured : 560;
    }
    readonly property int pickerWidth: pickerSize
    readonly property int pickerHeight: pickerSize
    readonly property string emojiFontFamily: "Noto Color Emoji"
    readonly property int pasteDelayMs: 150
    readonly property int holdThresholdMs: 220
    readonly property int holdDurationMs: 300
    readonly property int focusBorderWidth: 2
    readonly property int popupBorderWidth: 1
    readonly property int scrimZ: 99
    readonly property int popupZ: 100
    readonly property int recentLimit: {
        const configured = Number(root.pluginData?.recentLimit ?? 30);
        return Number.isFinite(configured) ? Math.max(5, Math.min(100, configured)) : 30;
    }
    readonly property int emojisPerRow: {
        const configured = Number(root.pluginData?.emojisPerRow ?? 8);
        return Math.max(4, Math.min(16, configured));
    }
    readonly property bool pasteByDefault: (root.pluginData?.defaultAction ?? "copy") === "paste"
    readonly property bool showCopyToast: root.pluginData?.showCopyToast ?? true
    readonly property string searchLanguage: String(root.pluginData?.searchLanguage ?? "auto")
    readonly property var supportedSearchLocales: EmojiData.getSearchLocales().map(item => item.code)
    property var localeKeywordCache: ({})
    property string activeSearchLocalesKey: ""

    onSearchLanguageChanged: {
        if (root.allEntries.length > 0 && pickerModal.shouldBeVisible)
            root.applySearchKeywords();
    }

    FileView {
        id: i18nFileView
        path: ""
        watchChanges: false
        blockLoading: true
        printErrors: false
    }

    function getStoredSkinTone() {
        const stored = String(root.pluginData?.defaultSkinTone ?? "default");
        return stored === "0" ? "default" : stored;
    }

    property string activeSkinTone: root.getStoredSkinTone()

    property var allEntries: []
    property var entriesByCategory: ({})
    property var entryByEmoji: ({})
    property var recentEmojis: []
    property string query: ""
    property string selectedCategory: "recent"
    property int selectedIndex: 0
    property var queuedEmojis: []

    readonly property string queuedText: queuedEmojis.join("")



    readonly property var categoryNames: EmojiData.getCategories()
    readonly property var categoryOrder: [
        "recent", "smileys-people", "animals-nature", "food-drink",
        "activities", "travel-places", "objects", "symbols", "flags"
    ]
    readonly property var categoryIcons: ({
        "recent": "history",
        "smileys-people": "mood",
        "animals-nature": "pets",
        "food-drink": "restaurant",
        "activities": "sports_soccer",
        "travel-places": "travel_explore",
        "objects": "category",
        "symbols": "emoji_symbols",
        "flags": "flag"
    })

    readonly property var skinToneOptions: ["✋", "✋🏻", "✋🏼", "✋🏽", "✋🏾", "✋🏿"]
    readonly property var skinToneValues: ["default", "1", "2", "3", "4", "5"]

    function skinToneIcon(tone) {
        const idx = root.skinToneValues.indexOf(tone);
        return idx >= 0 ? root.skinToneOptions[idx] : "✋";
    }

    function optionToSkinTone(option) {
        const idx = root.skinToneOptions.indexOf(option);
        return idx >= 0 ? root.skinToneValues[idx] : "default";
    }

    function stripSkinTone(emoji) {
        if (!emoji)
            return "";
        return emoji.replace(/[\u{1F3FB}-\u{1F3FF}]/gu, "");
    }

    function findEntry(emoji) {
        if (!emoji)
            return null;
        const stripped = root.stripSkinTone(emoji);
        return root.entryByEmoji[emoji] || root.entryByEmoji[stripped] || null;
    }

    function setSkinTone(tone) {
        root.activeSkinTone = String(tone);
    }

    function effectiveEmoji(entry) {
        if (!entry)
            return "";
        if (root.activeSkinTone === "default" || !entry.variants)
            return entry.emoji;
        const toneIdx = Number(root.activeSkinTone) - 1;
        return (toneIdx >= 0 && toneIdx < entry.variants.length) ? (entry.variants[toneIdx] || entry.emoji) : entry.emoji;
    }

    readonly property var visibleEntries: {
        void root.activeSearchLocalesKey;
        const q = root.query.trim().toLowerCase();
        let source = root.allEntries;
        if (!q && root.selectedCategory === "recent") {
            source = root.recentEmojis.map(emoji => root.findEntry(emoji)).filter(Boolean);
        } else if (!q) {
            source = root.entriesByCategory[root.selectedCategory] || [];
        }
        if (!q)
            return source;
        const searchSource = root.selectedCategory === "recent"
            ? root.allEntries
            : (root.entriesByCategory[root.selectedCategory] || []);
        return searchSource.filter(entry => {
            return entry.searchText.includes(q) || root.effectiveEmoji(entry).toLowerCase().includes(q);
        });
    }

    Timer {
        id: pasteTimer
        interval: root.pasteDelayMs
        repeat: false
        onTriggered: ClipboardService.sendPasteKeystroke()
    }

    // Noto Color Emoji ligates ZWJ sequences without U+FE0F, but Qt's shaper doesn't
    // skip the selector, so they render split. Display-only; the copied value is unchanged.
    function displayEmoji(emoji) {
        return emoji.indexOf("\u200D") >= 0 ? emoji.replace(/\uFE0F/g, "") : emoji;
    }

    function resolveSearchLocales() {
        const mode = root.searchLanguage;
        if (mode === "en")
            return [];
        if (mode === "all")
            return root.supportedSearchLocales;
        if (mode !== "auto")
            return root.supportedSearchLocales.includes(mode) ? [mode] : [];

        const raw = ((typeof SessionData !== "undefined" && SessionData.locale) ? SessionData.locale : Qt.locale().name) || "";
        const cleaned = raw.split(/[.@]/)[0].replace(/-/g, "_");
        if (!cleaned)
            return [];
        const lower = cleaned.toLowerCase();
        if (lower === "zh" || lower.startsWith("zh_hans") || lower === "zh_sg" || lower === "zh_cn")
            return ["zh_CN"];
        if (lower.startsWith("zh_hant") || lower === "zh_hk" || lower === "zh_mo" || lower === "zh_tw")
            return ["zh_TW"];

        for (const candidate of root.supportedSearchLocales) {
            if (candidate.toLowerCase() === lower)
                return [candidate];
        }
        const base = lower.split("_")[0];
        if (root.supportedSearchLocales.includes(base))
            return [base];
        return [];
    }

    function loadLocaleKeywords(locale) {
        if (Object.prototype.hasOwnProperty.call(root.localeKeywordCache, locale))
            return root.localeKeywordCache[locale];
        const filePath = decodeURIComponent(
            Qt.resolvedUrl("i18n/" + locale + ".json").toString().replace(/^file:\/\//, "")
        );
        i18nFileView.path = filePath;
        const raw = i18nFileView.text();
        i18nFileView.path = "";
        if (!raw) {
            root.localeKeywordCache[locale] = {};
            return {};
        }
        try {
            const parsed = JSON.parse(raw);
            if (parsed && typeof parsed === "object") {
                root.localeKeywordCache[locale] = parsed;
                return parsed;
            }
        } catch (e) {
            console.warn("EmojiPicker: Failed to parse i18n keywords for", locale, e);
        }
        root.localeKeywordCache[locale] = {};
        return {};
    }

    function applySearchKeywords() {
        if (root.allEntries.length === 0)
            return;
        const locales = root.resolveSearchLocales();
        const key = locales.join(",");
        if (root.activeSearchLocalesKey === key)
            return;

        // Evict cached locales no longer selected so switching away from "all" frees memory.
        for (const cachedLocale of Object.keys(root.localeKeywordCache)) {
            if (!locales.includes(cachedLocale))
                delete root.localeKeywordCache[cachedLocale];
        }

        const maps = locales.map(locale => root.loadLocaleKeywords(locale));
        for (const entry of root.allEntries) {
            if (maps.length === 0) {
                entry.searchText = entry.baseSearchText;
                continue;
            }
            const extra = [];
            for (const map of maps) {
                const words = map[entry.emoji];
                if (words)
                    extra.push(words);
            }
            entry.searchText = extra.length > 0 ? (entry.baseSearchText + " " + extra.join(" ")) : entry.baseSearchText;
        }
        root.activeSearchLocalesKey = key;
    }

    function loadData() {
        if (root.allEntries.length === 0) {
            const entries = EmojiData.getEntries();
            const byCategory = {};
            const byEmoji = {};

            for (const entry of entries) {
                entry.baseSearchText = [entry.name, entry.emoji].concat(entry.keywords || []).join(" ").toLowerCase();
                entry.searchText = entry.baseSearchText;
                if (!byCategory[entry.category])
                    byCategory[entry.category] = [];
                byCategory[entry.category].push(entry);

                byEmoji[entry.emoji] = entry;
                byEmoji[root.stripSkinTone(entry.emoji)] = entry;
                for (const variant of entry.variants || []) {
                    byEmoji[variant] = entry;
                    byEmoji[root.stripSkinTone(variant)] = entry;
                }
            }

            root.allEntries = entries;
            root.entriesByCategory = byCategory;
            root.entryByEmoji = byEmoji;
        }
        const saved = PluginService.loadPluginState(root.pluginId, "recent", []);
        root.recentEmojis = Array.isArray(saved) ? saved.slice(0, root.recentLimit) : [];
    }

    function initialCategory() {
        const configured = root.pluginData?.defaultCategory ?? "auto";
        if (configured === "auto")
            return root.recentEmojis.length > 0 ? "recent" : "smileys-people";
        return root.categoryOrder.includes(configured) ? configured : "smileys-people";
    }

    function openPicker() {
        const screen = CompositorService.getFocusedScreen();
        if (!screen)
            return "No active screen";
        root.loadData();
        root.applySearchKeywords();
        root.activeSkinTone = root.getStoredSkinTone();
        root.clearQueue();
        pickerModal.targetScreen = screen;
        root.query = "";
        root.selectedCategory = root.initialCategory();
        root.selectedIndex = 0;
        pickerModal.open();
        return "opened";
    }

    function closePicker() {
        root.clearQueue();
        pickerModal.close();
    }

    function saveRecentSequence(emojis) {
        let next = root.recentEmojis.slice();
        for (const emoji of emojis) {
            const base = root.stripSkinTone(emoji);
            next = next.filter(item => item !== base && item !== emoji);
            next.unshift(base);
        }
        next = next.slice(0, root.recentLimit);
        root.recentEmojis = next;
        PluginService.savePluginState(root.pluginId, "recent", next);
    }

    function clearRecentHistory() {
        root.recentEmojis = [];
        PluginService.savePluginState(root.pluginId, "recent", []);
        root.selectedIndex = 0;
    }

    function clearQueue() {
        root.queuedEmojis = [];
    }

    function appendEmoji(emoji) {
        if (!emoji)
            return false;
        root.queuedEmojis = root.queuedEmojis.concat([emoji]);
        return true;
    }

    function appendCurrent() {
        const entry = root.visibleEntries[root.selectedIndex];
        return entry ? root.appendEmoji(root.effectiveEmoji(entry)) : false;
    }

    function removeLastQueued() {
        if (root.queuedEmojis.length === 0)
            return false;
        root.queuedEmojis = root.queuedEmojis.slice(0, -1);
        return true;
    }

    function commitEmojis(emojis, paste) {
        const text = emojis.join("");
        if (!text)
            return;
        if (!DMSService.isConnected) {
            ToastService.showError(I18n.trFor("emojiPicker", "Failed to copy emoji"));
            return;
        }

        DMSService.sendRequest("clipboard.copy", { "text": text }, response => {
            if (response.error) {
                ToastService.showError(I18n.trFor("emojiPicker", "Failed to copy emoji"));
                return;
            }
            if (!paste && root.showCopyToast)
                ToastService.showInfo(I18n.trFor("emojiPicker", "Copied %1 to clipboard").arg(text));
            root.saveRecentSequence(emojis);
            root.closePicker();
            if (paste)
                pasteTimer.restart();
        });
    }

    function commitSingleEmoji(emoji, paste) {
        if (emoji)
            root.commitEmojis([emoji], paste);
    }

    function commitCurrent(paste) {
        if (root.queuedEmojis.length > 0) {
            root.commitEmojis(root.queuedEmojis.slice(), paste);
            return;
        }
        const entry = root.visibleEntries[root.selectedIndex];
        if (entry)
            root.commitSingleEmoji(root.effectiveEmoji(entry), paste);
    }

    function handleEnter(event) {
        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter)
            return false;

        if (event.modifiers & Qt.ShiftModifier)
            root.appendCurrent();
        else
            root.commitCurrent(((event.modifiers & Qt.ControlModifier) !== 0) !== root.pasteByDefault);
        event.accepted = true;
        return true;
    }

    function handleQueueBackspace(event, canRemove) {
        if (event.key !== Qt.Key_Backspace || !canRemove || root.queuedEmojis.length === 0)
            return false;
        root.removeLastQueued();
        event.accepted = true;
        return true;
    }

    function handleEscape(event) {
        if (root.queuedEmojis.length > 0) {
            root.clearQueue();
        } else {
            root.closePicker();
        }
        event.accepted = true;
    }

    Component.onCompleted: root.loadData()
    Component.onDestruction: root.clearQueue()

    IpcHandler {
        target: "emojiPicker"

        function open(): string { return root.openPicker(); }
        function close(): string { root.closePicker(); return "closed"; }
        function clearRecent(): string { root.clearRecentHistory(); return "cleared"; }
        function toggle(): string {
            if (pickerModal.shouldBeVisible) {
                root.closePicker();
                return "closed";
            }
            return root.openPicker();
        }
    }

    DModal {
        id: pickerModal
        layerNamespace: "dms:plugins:emojiPicker"
        modalWidth: root.pickerWidth
        modalHeight: root.pickerHeight
        positioning: "center"
        showBackground: true
        useOverlayLayer: true
        enableShadow: true
        cornerRadius: Theme.cornerRadiusLarge
        shouldBeVisible: false
        content: pickerContent
        onBackgroundClicked: root.closePicker()
        onDialogClosed: root.clearQueue()
    }

    Component {
        id: pickerContent

        FocusScope {
            id: pickerView
            width: pickerModal.modalWidth
            implicitHeight: root.pickerHeight
            height: pickerModal.modalHeight
            focus: true

            property bool variantPopupVisible: false
            property var variantEntry: null
            property var variantPopupOptions: []
            property int variantSelectedIndex: 0
            property Item variantAnchorItem: null
            property real variantPopupX: 0
            property real variantPopupY: 0
            property string variantPopupPlacement: "below"
            property real variantArrowOffsetX: 0

            readonly property int variantArrowOffset: 10

            function variantPopupWidth() {
                return variantPopup.width > 0
                    ? variantPopup.width
                    : (variantPopupOptions.length * (Theme.buttonHeightS + Theme.spacingXS) + Theme.spacingS * 2);
            }

            function updateVariantPopupPosition() {
                if (!variantPopupVisible || !variantAnchorItem)
                    return;
                const mapped = variantAnchorItem.mapToItem(pickerView, 0, 0);
                const gridMapped = emojiGrid.mapToItem(pickerView, 0, 0);
                const itemTop = mapped.y;
                const itemBottom = mapped.y + variantAnchorItem.height;
                const gridTop = gridMapped.y;
                const gridBottom = gridMapped.y + emojiGrid.height;

                // If the anchored emoji item is scrolled out of the visible grid viewport, hide popup
                if (itemBottom <= gridTop || itemTop >= gridBottom) {
                    hideVariantPopup();
                    return;
                }

                const popupWidth = variantPopupWidth();
                const popupHeight = variantPopup.height > 0 ? variantPopup.height : (Theme.buttonHeightS + Theme.spacingS * 2);
                const arrowOffset = variantArrowOffset;

                let px = mapped.x + (variantAnchorItem.width - popupWidth) / 2;
                px = Math.max(Theme.spacingM, Math.min(px, pickerView.width - popupWidth - Theme.spacingM));

                // Always prefer orienting toward the vertical center of the emoji area (emojiGrid)
                const gridCenterY = gridTop + emojiGrid.height / 2;
                const itemCenterY = mapped.y + variantAnchorItem.height / 2;

                let placement = itemCenterY < gridCenterY ? "below" : "above";
                let py = placement === "below"
                    ? mapped.y + variantAnchorItem.height + arrowOffset
                    : mapped.y - popupHeight - arrowOffset;

                // Boundary guard checks
                if (py < Theme.spacingM) {
                    placement = "below";
                    py = mapped.y + variantAnchorItem.height + arrowOffset;
                } else if (py + popupHeight > pickerView.height - Theme.spacingM) {
                    placement = "above";
                    py = mapped.y - popupHeight - arrowOffset;
                }

                const anchorCenterX = mapped.x + variantAnchorItem.width / 2;
                const safeMargin = Math.min(popupWidth / 2, (Theme.cornerRadius ?? 8) + 9);

                variantPopupX = px;
                variantPopupY = py;
                variantPopupPlacement = placement;
                variantArrowOffsetX = Math.max(safeMargin, Math.min(anchorCenterX - px, popupWidth - safeMargin));
            }

            function showVariantPopup(entry, item) {
                if (!entry || !entry.variants || entry.variants.length === 0 || !item)
                    return;
                variantEntry = entry;
                const variants = (entry.variants || []).filter(Boolean);
                variantPopupOptions = [entry.emoji].concat(variants);
                variantSelectedIndex = 0;
                variantAnchorItem = item;
                variantPopupVisible = true;
                updateVariantPopupPosition();
                variantPopup.forceActiveFocus();
            }

            function hideVariantPopup() {
                const restoreFocus = variantPopup.activeFocus;
                variantPopupVisible = false;
                variantEntry = null;
                variantAnchorItem = null;
                variantPopupOptions = [];
                variantSelectedIndex = 0;
                if (restoreFocus)
                    emojiGrid.forceActiveFocus();
            }

            function commitVariantWithPaste(index, paste) {
                if (index < 0 || index >= variantPopupOptions.length)
                    return;
                const emojiToCommit = variantPopupOptions[index];
                hideVariantPopup();
                root.commitSingleEmoji(emojiToCommit, paste);
            }

            function commitVariantOption(index, modifiers, toggleRightClick) {
                if (index < 0 || index >= variantPopupOptions.length)
                    return;
                if (!toggleRightClick && (modifiers & Qt.ShiftModifier)) {
                    const emojiToCommit = variantPopupOptions[index];
                    hideVariantPopup();
                    root.appendEmoji(emojiToCommit);
                    return;
                }
                const togglePaste = Boolean(toggleRightClick) || Boolean(modifiers & Qt.ControlModifier);
                commitVariantWithPaste(index, togglePaste !== root.pasteByDefault);
            }

            function focusCategory(index) {
                const button = categoryRepeater.itemAt(index);
                if (button)
                    button.forceActiveFocus(Qt.TabFocusReason);
            }

            function focusSelectedCategory() {
                pickerView.focusCategory(Math.max(0, root.categoryOrder.indexOf(root.selectedCategory)));
            }

            function setGridIndex(index) {
                const clamped = root.visibleEntries.length > 0
                    ? Math.max(0, Math.min(root.visibleEntries.length - 1, index))
                    : 0;
                root.selectedIndex = clamped;
                if (emojiGrid.currentIndex !== clamped)
                    emojiGrid.currentIndex = clamped;
            }

            function focusFirstEmoji() {
                if (root.visibleEntries.length === 0)
                    return;
                pickerView.setGridIndex(0);
                emojiGrid.forceActiveFocus();
                emojiGrid.positionViewAtIndex(0, GridView.Beginning);
            }

            function focusedCategoryIndex() {
                for (let index = 0; index < categoryRepeater.count; index++) {
                    const button = categoryRepeater.itemAt(index);
                    if (button && button.activeFocus)
                        return index;
                }
                return -1;
            }

            function handleVimNavigation(event) {
                if (!(event.modifiers & Qt.ControlModifier)
                        || (event.modifiers & (Qt.ShiftModifier | Qt.AltModifier | Qt.MetaModifier)))
                    return false;

                if (emojiGrid.activeFocus) {
                    let targetIndex = emojiGrid.currentIndex;
                    let movedToSearch = false;
                    switch (event.key) {
                    case Qt.Key_H:
                        if (targetIndex % emojiGrid.columnCount > 0)
                            targetIndex--;
                        break;
                    case Qt.Key_J:
                        if (targetIndex + emojiGrid.columnCount < root.visibleEntries.length)
                            targetIndex += emojiGrid.columnCount;
                        break;
                    case Qt.Key_K:
                        if (targetIndex >= emojiGrid.columnCount) {
                            targetIndex -= emojiGrid.columnCount;
                        } else {
                            pickerView.focusSelectedCategory();
                            movedToSearch = true;
                        }
                        break;
                    case Qt.Key_L:
                        if (targetIndex % emojiGrid.columnCount < emojiGrid.columnCount - 1
                                && targetIndex + 1 < root.visibleEntries.length)
                            targetIndex++;
                        break;
                    default:
                        return false;
                    }

                    if (!movedToSearch) {
                        pickerView.setGridIndex(targetIndex);
                        emojiGrid.forceActiveFocus();
                    }
                    event.accepted = true;
                    return true;
                }

                const categoryIndex = pickerView.focusedCategoryIndex();
                if (categoryIndex >= 0) {
                    switch (event.key) {
                    case Qt.Key_H:
                        pickerView.focusCategory(Math.max(0, categoryIndex - 1));
                        break;
                    case Qt.Key_J:
                        pickerView.focusFirstEmoji();
                        break;
                    case Qt.Key_K:
                        searchField.forceActiveFocus();
                        break;
                    case Qt.Key_L:
                        pickerView.focusCategory(Math.min(root.categoryOrder.length - 1, categoryIndex + 1));
                        break;
                    default:
                        return false;
                    }
                    event.accepted = true;
                    return true;
                }

                if (searchField.getActiveFocus() && event.key === Qt.Key_J) {
                    pickerView.focusSelectedCategory();
                    event.accepted = true;
                    return true;
                }

                if (searchField.getActiveFocus() && event.key === Qt.Key_K) {
                    event.accepted = true;
                    return true;
                }

                return false;
            }

            function handleSearchTyping(event) {
                if (searchField.getActiveFocus() || event.text.length === 0 || event.text.trim().length === 0
                        || (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
                    return false;

                searchField.forceActiveFocus();
                searchField.cursorPosition = searchField.text.length;
                searchField.insertText(event.text);
                event.accepted = true;
                return true;
            }

            function handleGridSearchReset(event) {
                if (root.queuedEmojis.length > 0
                        || (event.key !== Qt.Key_Backspace && event.key !== Qt.Key_Delete))
                    return false;

                root.query = "";
                searchField.clear();
                root.selectedIndex = 0;
                searchField.forceActiveFocus();
                event.accepted = true;
                return true;
            }

            function selectCategory(category) {
                pickerView.hideVariantPopup();
                const restoreGridFocus = emojiGrid.activeFocus;
                const restoreSearchFocus = searchField.getActiveFocus();
                root.selectedCategory = category;
                root.query = "";
                searchField.text = "";
                root.selectedIndex = 0;
                Qt.callLater(() => {
                    pickerView.setGridIndex(0);
                    if (root.visibleEntries.length > 0)
                        emojiGrid.positionViewAtIndex(0, GridView.Beginning);
                    if (restoreGridFocus)
                        emojiGrid.forceActiveFocus();
                    else if (restoreSearchFocus)
                        searchField.forceActiveFocus();
                });
            }

            function cycleCategory(direction) {
                const currentIndex = root.categoryOrder.indexOf(root.selectedCategory);
                const categoryCount = root.categoryOrder.length;
                const nextIndex = (currentIndex + direction + categoryCount) % categoryCount;
                pickerView.selectCategory(root.categoryOrder[nextIndex]);
            }

            function categoryForShortcut(event) {
                if (!(event.modifiers & Qt.ControlModifier))
                    return "";
                switch (event.key) {
                case Qt.Key_QuoteLeft: return "recent";
                case Qt.Key_1: return "smileys-people";
                case Qt.Key_2: return "animals-nature";
                case Qt.Key_3: return "food-drink";
                case Qt.Key_4: return "activities";
                case Qt.Key_Q: return "travel-places";
                case Qt.Key_W: return "objects";
                case Qt.Key_E: return "symbols";
                case Qt.Key_R: return "flags";
                default: return "";
                }
            }

            function handleCommonShortcuts(event) {
                if (!(event.modifiers & Qt.ControlModifier) || (event.modifiers & (Qt.AltModifier | Qt.MetaModifier)))
                    return false;

                if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                    const reverse = event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier);
                    pickerView.cycleCategory(reverse ? -1 : 1);
                    event.accepted = true;
                    return true;
                }

                if (event.modifiers & Qt.ShiftModifier)
                    return false;

                if (event.key === Qt.Key_F) {
                    pickerView.hideVariantPopup();
                    searchField.forceActiveFocus();
                    searchField.selectAll();
                    event.accepted = true;
                    return true;
                }
                if (event.key === Qt.Key_C) {
                    if (pickerView.variantPopupVisible)
                        pickerView.commitVariantWithPaste(pickerView.variantSelectedIndex, false);
                    else
                        root.commitCurrent(false);
                    event.accepted = true;
                    return true;
                }
                if (event.key === Qt.Key_V) {
                    if (pickerView.variantPopupVisible)
                        pickerView.commitVariantWithPaste(pickerView.variantSelectedIndex, true);
                    else
                        root.commitCurrent(true);
                    event.accepted = true;
                    return true;
                }
                return false;
            }

            Keys.onPressed: event => {
                if (pickerView.handleCommonShortcuts(event))
                    return;
                if (pickerView.handleVimNavigation(event))
                    return;
                const category = pickerView.categoryForShortcut(event);
                if (category) {
                    pickerView.selectCategory(category);
                    event.accepted = true;
                    return;
                }
                if (event.key === Qt.Key_Down && (searchField.getActiveFocus() || skinToneBtn.activeFocus)) {
                    pickerView.focusSelectedCategory();
                    event.accepted = true;
                    return;
                }
                if (event.key === Qt.Key_Down && !emojiGrid.activeFocus && pickerView.focusedCategoryIndex() < 0) {
                    searchField.forceActiveFocus();
                    event.accepted = true;
                    return;
                }
                pickerView.handleSearchTyping(event);
            }
            Keys.onEscapePressed: event => {
                if (pickerView.variantPopupVisible) {
                    pickerView.hideVariantPopup();
                    event.accepted = true;
                    return;
                }
                root.handleEscape(event);
            }

            Connections {
                target: root
                function onSelectedIndexChanged() {
                    if (emojiGrid.currentIndex !== root.selectedIndex)
                        emojiGrid.currentIndex = root.selectedIndex;
                }
            }

            Connections {
                target: pickerModal
                function onOpened() {
                    Qt.callLater(() => {
                        searchField.forceActiveFocus();
                        searchField.selectAll();
                    });
                }
                function onClosed() {
                    pickerView.hideVariantPopup();
                    skinToneDropdown.closeDropdownMenu();
                }
            }

            DDropdown {
                id: skinToneDropdown
                showTrigger: false
                popupAnchorItem: skinToneBtn
                popupWidth: Theme.buttonHeightS + Theme.spacingM * 2
                alignPopupRight: true
                options: root.skinToneOptions
                currentValue: root.skinToneIcon(root.activeSkinTone)
                onValueChanged: value => {
                    root.setSkinTone(root.optionToSkinTone(value));
                    searchField.forceActiveFocus();
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spacingM
                spacing: Theme.spacingS

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: Theme.spacingXS
                    Layout.rightMargin: Theme.spacingXS
                    spacing: Theme.spacingS

                    DSearchField {
                        id: searchField
                        Layout.fillWidth: true
                        placeholderText: root.selectedCategory === "recent" || !root.categoryNames[root.selectedCategory]
                            ? I18n.trFor("emojiPicker", "Search emoji")
                            : I18n.trFor("emojiPicker", "Search in %1").arg(I18n.trFor("emojiPicker", root.categoryNames[root.selectedCategory]))
                        text: root.query
                        onTextChanged: {
                            pickerView.hideVariantPopup();
                            root.query = text;
                            pickerView.setGridIndex(0);
                        }
                        ignoreUpDownKeys: true
                        keyForwardTargets: [pickerView]
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Down) {
                                pickerView.focusSelectedCategory();
                                event.accepted = true;
                                return;
                            }
                            if (root.handleEnter(event))
                                return;
                            root.handleQueueBackspace(event, searchField.text.length === 0);
                        }
                        Keys.onTabPressed: {
                            pickerView.focusSelectedCategory();
                        }
                    }

                    DActionButton {
                        id: skinToneBtn
                        readonly property int btnDim: Math.max(searchField.implicitHeight, searchField.height)
                        Layout.preferredWidth: btnDim
                        Layout.preferredHeight: btnDim
                        buttonSize: btnDim
                        circular: true
                        iconName: ""
                        backgroundColor: skinToneDropdown.menuVisible ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                        tooltipText: I18n.trFor("emojiPicker", "Skin Tone")
                        Accessible.name: I18n.trFor("emojiPicker", "Skin Tone")
                        onClicked: skinToneDropdown.openDropdownMenu()

                        StyledText {
                            anchors.centerIn: parent
                            text: root.skinToneIcon(root.activeSkinTone)
                            font.family: root.emojiFontFamily
                            font.pixelSize: Math.round(skinToneBtn.btnDim * 0.5)
                            color: Theme.surfaceText
                        }
                    }
                }

                Item {
                    id: categoryStrip
                    Layout.fillWidth: true
                    Layout.leftMargin: Theme.spacingXS
                    Layout.rightMargin: Theme.spacingXS
                    readonly property int count: Math.max(1, root.categoryOrder.length)
                    readonly property int buttonSize: Math.max(Theme.buttonHeightXXS, Math.floor((width - (count - 1) * Theme.spacingXS) / count))
                    Layout.preferredHeight: buttonSize

                    RowLayout {
                        id: categoryRow
                        anchors.fill: parent
                        spacing: Theme.spacingXS

                        Repeater {
                            id: categoryRepeater
                            model: root.categoryOrder

                            DActionButton {
                                required property string modelData
                                required property int index
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.alignment: Qt.AlignVCenter
                                iconName: root.categoryIcons[modelData] || "category"
                                iconSize: Theme.iconSizeMedium
                                tooltipText: I18n.trFor("emojiPicker", root.categoryNames[modelData] || "")
                                buttonSize: categoryStrip.buttonSize
                                focusPolicy: Qt.TabFocus
                                backgroundColor: root.selectedCategory === modelData ? Theme.primary : Theme.surfaceContainerHigh
                                iconColor: root.selectedCategory === modelData ? Theme.onPrimary : Theme.surfaceText
                                onClicked: pickerView.selectCategory(modelData)
                                Keys.onLeftPressed: pickerView.focusCategory(Math.max(0, index - 1))
                                Keys.onRightPressed: pickerView.focusCategory(Math.min(root.categoryOrder.length - 1, index + 1))
                                Keys.onUpPressed: searchField.forceActiveFocus()
                                Keys.onDownPressed: pickerView.focusFirstEmoji()
                                Keys.onPressed: event => {
                                    if (pickerView.handleCommonShortcuts(event))
                                        return;
                                    if (pickerView.handleVimNavigation(event))
                                        return;
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: Theme.spacingXS
                    Layout.rightMargin: Theme.spacingXS
                    Layout.preferredHeight: Theme.buttonHeightXXS
                    spacing: Theme.spacingS

                    StyledText {
                        text: root.query
                            ? I18n.trFor("emojiPicker", "Search results")
                            : I18n.trFor("emojiPicker", root.categoryNames[root.selectedCategory] || "")
                        color: Theme.surfaceVariantText
                        font.pixelSize: Theme.fontSizeSmall
                        verticalAlignment: Text.AlignVCenter
                    }

                    StyledText {
                        readonly property var highlightedEntry: pickerView.variantPopupVisible ? pickerView.variantEntry : (emojiGrid.hoveredIndex >= 0 ? root.visibleEntries[emojiGrid.hoveredIndex] : (emojiGrid.activeFocus ? root.visibleEntries[root.selectedIndex] : null))
                        Layout.fillWidth: true
                        text: highlightedEntry ? "· " + highlightedEntry.name : ""
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }

                    DButton {
                        visible: !root.query && root.selectedCategory === "recent" && root.recentEmojis.length > 0
                        text: I18n.trFor("emojiPicker", "Clear All")
                        iconName: "delete_sweep"
                        buttonHeight: Theme.buttonHeightXXS
                        textColor: Theme.error
                        backgroundColor: Theme.withAlpha(Theme.error, 0.12)
                        onClicked: root.clearRecentHistory()
                    }
                }

                DGridView {
                    id: emojiGrid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    readonly property int columnCount: root.emojisPerRow
                    readonly property real cellSize: width / root.emojisPerRow
                    cellWidth: cellSize
                    cellHeight: cellSize
                    clip: true
                    model: root.visibleEntries
                    focus: false
                    keyNavigationEnabled: true
                    highlightFollowsCurrentItem: true
                    highlightMoveDuration: 0
                    highlight: null

                    property int hoveredIndex: -1

                    Component.onCompleted: emojiGrid.currentIndex = root.selectedIndex

                    onCurrentIndexChanged: {
                        if (currentIndex >= 0)
                            root.selectedIndex = currentIndex;
                    }
                    onModelChanged: {
                        hoveredIndex = -1;
                        pickerView.hideVariantPopup();
                    }
                    onContentYChanged: pickerView.updateVariantPopupPosition()
                    onContentXChanged: pickerView.updateVariantPopupPosition()

                    delegate: Item {
                        id: delegateItem
                        required property var modelData
                        required property int index
                        readonly property bool isCurrent: GridView.isCurrentItem
                        width: emojiGrid.cellWidth
                        height: emojiGrid.cellHeight

                        StyledRect {
                            id: emojiBox
                            anchors.fill: parent
                            anchors.margins: Theme.spacingXS
                            radius: Theme.cornerRadius
                            clip: true
                            color: delegateItem.isCurrent && emojiGrid.activeFocus ? Theme.withAlpha(Theme.primary, 0.16) : (emojiMouse.containsMouse ? Theme.surfaceContainerHigh : "transparent")
                            border.width: delegateItem.isCurrent && emojiGrid.activeFocus ? root.focusBorderWidth : 0
                            border.color: Theme.primary

                            readonly property bool hasVariants: Boolean(delegateItem.modelData?.variants && delegateItem.modelData.variants.length > 0)

                            Loader {
                                active: emojiBox.hasVariants
                                anchors.fill: parent
                                sourceComponent: Item {
                                    Timer {
                                        id: holdThresholdTimer
                                        interval: root.holdThresholdMs
                                        repeat: false
                                        onTriggered: {
                                            if (emojiMouse.pressed) {
                                                emojiMouse.holdThresholdPassed = true;
                                                holdProgressFill.startProgress();
                                                holdTimer.restart();
                                            }
                                        }
                                    }

                                    StyledRect {
                                        id: holdProgressFill
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: 0
                                        radius: emojiBox.radius
                                        color: Theme.withAlpha(Theme.primary, 0.35)
                                        visible: width > 0

                                        PropertyAnimation {
                                            id: fillAnim
                                            target: holdProgressFill
                                            property: "width"
                                            from: 0
                                            to: emojiBox.width
                                            duration: root.holdDurationMs
                                            easing.type: Easing.Linear
                                        }

                                        function startProgress() {
                                            fillAnim.stop();
                                            holdProgressFill.width = 0;
                                            fillAnim.start();
                                        }

                                        function resetProgress() {
                                            fillAnim.stop();
                                            holdProgressFill.width = 0;
                                        }
                                    }

                                    Timer {
                                        id: holdTimer
                                        interval: root.holdDurationMs
                                        repeat: false
                                        onTriggered: {
                                            emojiMouse.heldTriggered = true;
                                            holdProgressFill.resetProgress();
                                            pickerView.showVariantPopup(delegateItem.modelData, delegateItem);
                                        }
                                    }

                                    Connections {
                                        target: emojiMouse
                                        function onHoldStartRequested() {
                                            holdThresholdTimer.restart();
                                        }
                                        function onHoldCancelRequested() {
                                            holdThresholdTimer.stop();
                                            holdTimer.stop();
                                            holdProgressFill.resetProgress();
                                        }
                                    }
                                }
                            }

                            StyledText {
                                anchors.centerIn: parent
                                text: root.displayEmoji(root.effectiveEmoji(delegateItem.modelData))
                                font.family: root.emojiFontFamily
                                font.pixelSize: Math.max(Theme.fontSizeSmall, Math.min(Theme.iconSizeLarge, Math.round(Math.min(emojiBox.width, emojiBox.height) * 0.6)))
                                color: Theme.surfaceText
                            }

                            MouseArea {
                                id: emojiMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                property bool heldTriggered: false
                                property bool holdThresholdPassed: false

                                signal holdStartRequested
                                signal holdCancelRequested

                                function cancelHold() {
                                    holdCancelRequested();
                                }

                                onPressed: mouse => {
                                    heldTriggered = false;
                                    holdThresholdPassed = false;
                                    const hasModifiers = Boolean(mouse.modifiers & (Qt.ShiftModifier | Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier));
                                    if (mouse.button === Qt.LeftButton && !hasModifiers && emojiBox.hasVariants) {
                                        holdStartRequested();
                                    }
                                }

                                onReleased: cancelHold()
                                onCanceled: cancelHold()

                                onContainsMouseChanged: {
                                    if (containsMouse) {
                                        emojiGrid.hoveredIndex = delegateItem.index;
                                    } else {
                                        if (emojiGrid.hoveredIndex === delegateItem.index)
                                            emojiGrid.hoveredIndex = -1;
                                        cancelHold();
                                    }
                                }

                                onClicked: mouse => {
                                    cancelHold();
                                    if (heldTriggered || holdThresholdPassed) {
                                        heldTriggered = false;
                                        holdThresholdPassed = false;
                                        return;
                                    }
                                    pickerView.hideVariantPopup();
                                    const emojiToCommit = root.effectiveEmoji(delegateItem.modelData);
                                    if (mouse.button === Qt.LeftButton && (mouse.modifiers & Qt.ShiftModifier)) {
                                        root.appendEmoji(emojiToCommit);
                                        return;
                                    }
                                    const togglePaste = (mouse.button === Qt.RightButton) || Boolean(mouse.modifiers & Qt.ControlModifier);
                                    root.commitSingleEmoji(emojiToCommit, togglePaste !== root.pasteByDefault);
                                }
                            }
                        }
                    }

                    StyledText {
                        anchors.centerIn: parent
                        visible: root.visibleEntries.length === 0
                        text: !root.query && root.selectedCategory === "recent"
                            ? I18n.trFor("emojiPicker", "No recent emojis yet")
                            : I18n.trFor("emojiPicker", "No emoji found")
                        color: Theme.surfaceVariantText
                        font.pixelSize: Theme.fontSizeMedium
                    }

                    Keys.priority: Keys.BeforeItem
                    Keys.onPressed: event => {
                        if (pickerView.handleCommonShortcuts(event))
                            return;
                        if (event.key === Qt.Key_Space && !(event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                            if (event.isAutoRepeat) {
                                event.accepted = true;
                                return;
                            }
                            if (pickerView.variantPopupVisible) {
                                pickerView.hideVariantPopup();
                                event.accepted = true;
                                return;
                            }
                            const entry = root.visibleEntries[emojiGrid.currentIndex];
                            if (entry && entry.variants && entry.variants.length > 0 && emojiGrid.currentItem) {
                                pickerView.showVariantPopup(entry, emojiGrid.currentItem);
                                event.accepted = true;
                                return;
                            }
                        }
                        if (pickerView.handleVimNavigation(event))
                            return;
                        if (pickerView.variantPopupVisible && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                            pickerView.commitVariantOption(pickerView.variantSelectedIndex, event.modifiers, false);
                            event.accepted = true;
                            return;
                        }
                        if (root.handleEnter(event))
                            return;
                        if (root.handleQueueBackspace(event, true))
                            return;
                        if (pickerView.handleGridSearchReset(event))
                            return;
                        if (pickerView.handleSearchTyping(event))
                            return;
                        if (event.key === Qt.Key_Up) {
                            if (emojiGrid.currentIndex < emojiGrid.columnCount) {
                                pickerView.focusSelectedCategory();
                                event.accepted = true;
                            }
                        }
                    }
                    Keys.onEscapePressed: event => {
                        if (pickerView.variantPopupVisible) {
                            pickerView.hideVariantPopup();
                            event.accepted = true;
                            return;
                        }
                        root.handleEscape(event);
                    }
                }

                EmojiQueuePreview {
                    Layout.fillWidth: true
                    Layout.leftMargin: Theme.spacingXS
                    Layout.rightMargin: Theme.spacingXS
                    visible: root.queuedEmojis.length > 0
                    sequence: root.queuedText
                    onCopyRequested: root.commitCurrent(false)
                    onPasteRequested: root.commitCurrent(true)
                }
            }

            // Scrim overlay: catches all clicks and hover events outside the popup to dismiss it cleanly without propagating to items beneath
            MouseArea {
                anchors.fill: parent
                visible: pickerView.variantPopupVisible
                z: root.scrimZ
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    pickerView.hideVariantPopup();
                    mouse.accepted = true;
                }
            }

            // Skin tone variant selector popup
            StyledRect {
                id: variantPopup
                visible: pickerView.variantPopupVisible
                focus: pickerView.variantPopupVisible
                z: root.popupZ
                x: pickerView.variantPopupX
                y: pickerView.variantPopupY
                width: variantRow.width + Theme.spacingS * 2
                height: variantRow.height + Theme.spacingS * 2
                onWidthChanged: pickerView.updateVariantPopupPosition()
                radius: Theme.cornerRadius
                color: Theme.surfaceContainerHigh
                border.width: root.popupBorderWidth
                border.color: Theme.outlineVariant

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                }

                Keys.onPressed: event => {
                    const count = pickerView.variantPopupOptions.length;
                    if (!pickerView.variantPopupVisible || count === 0)
                        return;

                    if (event.key === Qt.Key_Escape || event.key === Qt.Key_Space) {
                        if (!event.isAutoRepeat)
                            pickerView.hideVariantPopup();
                        event.accepted = true;
                        return;
                    }

                    if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                        event.accepted = true;
                        return;
                    }

                    const isCtrlOnly = Boolean(event.modifiers & Qt.ControlModifier)
                        && !(event.modifiers & (Qt.ShiftModifier | Qt.AltModifier | Qt.MetaModifier));

                    if (event.key === Qt.Key_Left || (event.key === Qt.Key_H && isCtrlOnly)) {
                        pickerView.variantSelectedIndex = Math.max(0, pickerView.variantSelectedIndex - 1);
                        event.accepted = true;
                        return;
                    }

                    if (event.key === Qt.Key_Right || (event.key === Qt.Key_L && isCtrlOnly)) {
                        pickerView.variantSelectedIndex = Math.min(count - 1, pickerView.variantSelectedIndex + 1);
                        event.accepted = true;
                        return;
                    }

                    if (event.key === Qt.Key_Home) {
                        pickerView.variantSelectedIndex = 0;
                        event.accepted = true;
                        return;
                    }

                    if (event.key === Qt.Key_End) {
                        pickerView.variantSelectedIndex = count - 1;
                        event.accepted = true;
                        return;
                    }

                    if (event.key >= Qt.Key_1 && event.key <= Qt.Key_6 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                        const targetIndex = event.key - Qt.Key_1;
                        if (targetIndex < count) {
                            pickerView.variantSelectedIndex = targetIndex;
                            event.accepted = true;
                            return;
                        }
                    }

                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (!event.isAutoRepeat)
                            pickerView.commitVariantOption(pickerView.variantSelectedIndex, event.modifiers, false);
                        event.accepted = true;
                    }
                }

                Canvas {
                    id: variantArrowCanvas
                    width: Theme.iconSizeSmall
                    height: Theme.spacingS
                    x: Math.round(pickerView.variantArrowOffsetX - width / 2)
                    y: pickerView.variantPopupPlacement === "below" ? -height + 1 : parent.height - 1

                    readonly property color fillColor: Theme.surfaceContainerHigh
                    readonly property color strokeColor: Theme.outlineVariant
                    readonly property string placement: pickerView.variantPopupPlacement

                    onFillColorChanged: requestPaint()
                    onStrokeColorChanged: requestPaint()
                    onPlacementChanged: requestPaint()
                    onVisibleChanged: {
                        if (visible)
                            requestPaint();
                    }

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);

                        const pointingUp = placement === "below";
                        const baseY = pointingUp ? height : 0;
                        const strokeBaseY = pointingUp ? height - 0.5 : 0.5;
                        const tipY = pointingUp ? 1 : height - 1;

                        ctx.beginPath();
                        ctx.moveTo(1, baseY);
                        ctx.lineTo(width / 2, tipY);
                        ctx.lineTo(width - 1, baseY);
                        ctx.closePath();
                        ctx.fillStyle = fillColor;
                        ctx.fill();

                        ctx.beginPath();
                        ctx.moveTo(1, strokeBaseY);
                        ctx.lineTo(width / 2, tipY);
                        ctx.lineTo(width - 1, strokeBaseY);
                        ctx.strokeStyle = strokeColor;
                        ctx.lineWidth = 1;
                        ctx.lineJoin = "round";
                        ctx.stroke();
                    }
                }

                Row {
                    id: variantRow
                    anchors.centerIn: parent
                    spacing: Theme.spacingXS

                    Repeater {
                        model: pickerView.variantPopupOptions

                        StyledRect {
                            id: variantItem
                            required property string modelData
                            required property int index
                            readonly property bool isSelected: variantItem.index === pickerView.variantSelectedIndex
                            width: Theme.buttonHeightS
                            height: Theme.buttonHeightS
                            radius: Theme.cornerRadiusSmall
                            color: variantMouse.containsMouse
                                ? Theme.surfaceContainerHighest
                                : (isSelected ? Theme.withAlpha(Theme.primary, 0.16) : "transparent")
                            border.width: isSelected ? root.focusBorderWidth : 0
                            border.color: Theme.primary

                            StyledText {
                                anchors.centerIn: parent
                                text: root.displayEmoji(variantItem.modelData)
                                font.family: root.emojiFontFamily
                                font.pixelSize: Math.round(variantItem.height * 0.6)
                                color: Theme.surfaceText
                            }

                            MouseArea {
                                id: variantMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: mouse => {
                                    pickerView.commitVariantOption(variantItem.index, mouse.modifiers, mouse.button === Qt.RightButton);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
