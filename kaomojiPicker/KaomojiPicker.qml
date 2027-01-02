import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services

QtObject {
    id: root

    property var pluginService: null
    property string trigger: "kj"

    // Database state
    property var database: ({})
    property bool dbLoaded: false
    property bool dbLoading: false
    
    // History state
    property var history: []
    
    // Pinned state
    property var pinned: []

    // Config state
    property int resultLimit: 50
    property bool enableHistory: true
    property int historyLimit: 15
    property bool pasteOnSelect: true

    signal itemsChanged

    readonly property int pasteDelayMs: 150
    readonly property string dbPath: Qt.resolvedUrl("database.json").toString().replace("file://", "")

    function updateConfigs() {
        if (!pluginService) return;
        trigger = pluginService.loadPluginData("kaomojiPicker", "trigger", "kj");
        resultLimit = pluginService.loadPluginData("kaomojiPicker", "resultLimit", 50);
        enableHistory = pluginService.loadPluginData("kaomojiPicker", "enableHistory", true);
        historyLimit = pluginService.loadPluginData("kaomojiPicker", "historyLimit", 15);
        pasteOnSelect = pluginService.loadPluginData("kaomojiPicker", "pasteOnSelect", true);
    }

    property Timer pasteTimer: Timer {
        interval: root.pasteDelayMs
        repeat: false
        onTriggered: ClipboardService.sendPasteKeystroke()
    }

    function copyKaomoji(kaomoji, shouldPaste, closeLauncher) {
        if (!kaomoji) return;
        if (typeof DMSService === "undefined" || !DMSService.isConnected) {
            ToastService?.showError(I18n.trFor("kaomojiPicker", "Failed to copy kaomoji"));
            return;
        }
        DMSService.sendRequest("clipboard.copy", { "text": kaomoji }, response => {
            if (response && response.error) {
                ToastService?.showError(I18n.trFor("kaomojiPicker", "Failed to copy kaomoji"));
                return;
            }
            if (!shouldPaste) {
                ToastService?.showInfo(I18n.trFor("kaomojiPicker", "Copied to clipboard: %1").arg(kaomoji));
            } else {
                pasteTimer.restart();
            }
            if (closeLauncher) {
                Quickshell.execDetached(["dms", "ipc", "launcher", "close"]);
            }
        });
    }

    function matchesQuery(key, entry, lowerQuery) {
        if (lowerQuery === "" || key.toLowerCase().includes(lowerQuery))
            return true;
        if (!entry)
            return false;
        const tags = (Array.isArray(entry.new_tags) ? entry.new_tags : [])
                     .concat(Array.isArray(entry.original_tags) ? entry.original_tags : [])
                     .join(", ").toLowerCase();
        return tags.includes(lowerQuery);
    }

    property Connections pluginServiceConnections: Connections {
        target: pluginService
        function onPluginDataChanged(id) {
            if (id === "kaomojiPicker") updateConfigs();
        }
        function onPluginStateChanged(id) {
            if (id === "kaomojiPicker") {
                loadHistory();
                loadPinned();
            }
        }
    }

    property FileView loader: FileView {
        path: ""
        watchChanges: false
        blockLoading: true
    }

    function initPicker() {
        if (!pluginService) return;
        updateConfigs();
        loadHistory();
        loadPinned();
        init();
    }

    Component.onCompleted: initPicker()
    onPluginServiceChanged: initPicker()

    function init() {
        if (dbLoading || dbLoaded) return;
        dbLoading = true;
        loader.path = dbPath;

        const rawText = loader.text();
        if (!rawText || rawText.length < 2) {
            console.error("KaomojiPicker: File empty or not found at: " + dbPath);
            dbLoading = false;
            return;
        }

        try {
            database = JSON.parse(rawText);
            dbLoaded = true;
            dbLoading = false;
            itemsChanged();
        } catch (e) {
            console.error("KaomojiPicker: JSON parse failed: " + e);
            dbLoading = false;
        }
    }

    function loadHistory() {
        if (!pluginService) return;
        const loaded = pluginService.loadPluginState("kaomojiPicker", "history", []);
        history = Array.isArray(loaded) ? loaded : [];
        itemsChanged();
    }

    function loadPinned() {
        if (!pluginService) return;
        const loaded = pluginService.loadPluginState("kaomojiPicker", "pinned", []);
        pinned = Array.isArray(loaded) ? loaded : [];
        itemsChanged();
    }

    function togglePin(kaomoji) {
        if (!pluginService) return;
        
        let list = pinned.slice();
        let idx = list.indexOf(kaomoji);
        if (idx >= 0) {
            list.splice(idx, 1);
            ToastService?.showInfo(I18n.trFor("kaomojiPicker", "Unpinned: %1").arg(kaomoji));
        } else {
            list.push(kaomoji);
            ToastService?.showInfo(I18n.trFor("kaomojiPicker", "Pinned: %1").arg(kaomoji));
        }
        pinned = list;
        pluginService.savePluginState("kaomojiPicker", "pinned", list);
        itemsChanged();
    }

    function removeFromHistory(kaomoji) {
        if (!pluginService) return;
        
        let list = history.slice();
        let idx = list.indexOf(kaomoji);
        if (idx >= 0) {
            list.splice(idx, 1);
            history = list;
            pluginService.savePluginState("kaomojiPicker", "history", list);
            ToastService?.showInfo(I18n.trFor("kaomojiPicker", "Removed from history: %1").arg(kaomoji));
            itemsChanged();
        }
    }

    function getContextMenuActions(item) {
        if (!item || !item._kaomoji) return [];
        const kaomoji = item._kaomoji;
        const isPinned = pinned.includes(kaomoji);
        const isInHistory = history.includes(kaomoji);
        
        const actions = [
            {
                icon: isPinned ? "keep_off" : "push_pin",
                text: isPinned ? I18n.trFor("kaomojiPicker", "Unpin Kaomoji") : I18n.trFor("kaomojiPicker", "Pin Kaomoji"),
                action: function() { togglePin(kaomoji); },
                closeLauncher: false
            }
        ];
        
        if (isInHistory) {
            actions.push({
                icon: "delete",
                text: I18n.trFor("kaomojiPicker", "Remove from History"),
                action: function() { removeFromHistory(kaomoji); },
                closeLauncher: false
            });
        }
        
        return actions;
    }

    function saveToHistory(kaomoji) {
        if (!pluginService || !enableHistory) return;
        
        let list = history.slice();
        let idx = list.indexOf(kaomoji);
        if (idx >= 0) list.splice(idx, 1);
        list.unshift(kaomoji);
        if (list.length > historyLimit) list = list.slice(0, historyLimit);
        
        history = list;
        pluginService.savePluginState("kaomojiPicker", "history", list);
        itemsChanged(); // Force immediate UI refresh
    }

    function getItems(query) {
        if (dbLoading) {
            return [{
                name: I18n.trFor("kaomojiPicker", "Loading database..."),
                comment: I18n.trFor("kaomojiPicker", "Please wait, parsing ~10MB of kaomoji"),
                icon: "material:sync",
                executable: false
            }];
        }

        if (!dbLoaded) {
            if (pluginService) init();
            return [{
                name: I18n.trFor("kaomojiPicker", "Initializing..."),
                comment: I18n.trFor("kaomojiPicker", "Kaomoji database is starting up"),
                icon: "material:hourglass_empty",
                executable: false
            }];
        }

        let items = [];
        const lowerQuery = query.toLowerCase().trim();

        // 1. Process Pinned Items (Highest Priority)
        let matchingPinned = [];
        if (pinned.length > 0) {
            pinned.forEach((k, index) => {
                if (matchesQuery(k, database[k], lowerQuery)) {
                    matchingPinned.push({
                        name: k,
                        icon: "material:push_pin",
                        executable: true,
                        _kaomoji: k,
                        _preScored: 3000 - index // Extremely high score
                    });
                }
            });
        }

        // 2. Process History (Prioritized below Pinned)
        let matchingHistory = [];
        if (enableHistory && history.length > 0) {
            history.forEach((k, index) => {
                // Skip if already in pinned matches list to avoid duplication
                if (matchingPinned.some(p => p._kaomoji === k)) return;

                if (matchesQuery(k, database[k], lowerQuery)) {
                    matchingHistory.push({
                        name: k,
                        icon: "material:history",
                        executable: true,
                        _kaomoji: k,
                        _preScored: 2000 - index // Preserves history order
                    });
                }
            });
        }

        if (lowerQuery === "") {
            return matchingPinned.concat(matchingHistory);
        }

        // Combine Pinned and History first
        items = matchingPinned.concat(matchingHistory);

        // 3. Search Database for remaining results
        const limit = root.resultLimit;
        let dbMatchCount = 0;

        for (const key in database) {
            if (items.length >= limit) break;

            // Skip if already in items (pinned or history) to avoid duplicates
            if (items.some(i => i._kaomoji === key)) continue;

            const entry = database[key];
            if (matchesQuery(key, entry, lowerQuery)) {
                const tags = (Array.isArray(entry.new_tags) ? entry.new_tags : [])
                             .concat(Array.isArray(entry.original_tags) ? entry.original_tags : [])
                             .join(", ");
                items.push({
                    name: key,
                    comment: tags,
                    icon: "unicode:\u2800",
                    executable: true,
                    _kaomoji: key,
                    _preScored: 1000 - dbMatchCount
                });
                dbMatchCount++;
            }
        }

        return items;
    }

    function executeItem(item) {
        if (!item || !item._kaomoji) return;

        const kaomoji = item._kaomoji;
        saveToHistory(kaomoji);
        copyKaomoji(kaomoji, pasteOnSelect, false);
    }

    function getPasteText(item) {
        return item?._kaomoji || null;
    }

    function getPasteArgs(item) {
        const kaomoji = getPasteText(item);
        if (!kaomoji) return null;

        saveToHistory(kaomoji);
        // When pasteOnSelect is true, Shift+Enter copies only and closes launcher.
        // When false, Shift+Enter copies and triggers native paste keystroke.
        copyKaomoji(kaomoji, !pasteOnSelect, pasteOnSelect);
        return null;
    }
}
