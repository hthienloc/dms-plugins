import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modules.Plugins
import "./shared"
import "SoundpackUtils.js" as SoundpackUtils

PluginComponent {
    id: root

    pluginId: "typingSounds"
    pluginService: PluginService

    // Settings
    readonly property int volume: root.pluginData.volume ?? 100
    // Keep the feature toggle separate from DMS's plugin lifecycle setting.
    // The "enabled" plugin setting is reserved by PluginService to decide
    // whether this plugin should be loaded after a restart.
    readonly property bool soundEnabled: root.pluginData.soundEnabled ?? root.pluginData.enabled ?? true
    readonly property bool mouseEnabled: root.pluginData.mouseEnabled ?? false
    readonly property string pluginDir: SoundpackUtils.resolvePluginDir(root.pluginService, root.pluginId, Paths)
    readonly property string defaultPackPath: root.pluginDir + "/soundpacks/nk-cream"
    readonly property string selectedPackPath: root.pluginData.selectedPackPath || root.defaultPackPath
    readonly property string selectedDevicePath: root.pluginData.selectedDevicePath ?? "all"
    property string cacheFormatVersion: ""
    property bool cacheFormatReady: false

    // Runtime state
    property var currentDefines: ({})
    property var _pendingDefines: ({})
    property string currentPackId: ""
    property string cachePath: ""
    property var soundMap: ({})
    property bool isPreparing: false

    readonly property bool inputToolMissing: inputListener.inputToolMissing
    readonly property bool mouseToolMissing: inputListener.mouseToolMissing
    readonly property bool notInInputGroup: inputListener.notInInputGroup
    readonly property string requiredTool: inputListener.requiredTool

    function usableDefines(defines) {
        const result = {};
        for (const keycode of Object.keys(defines || {})) {
            const define = defines[keycode];
            // Mechvibes uses null entries for unsupported keycodes. Do not
            // instantiate QSoundEffect for those entries.
            if (define !== null && define !== undefined && define !== "") {
                result[keycode] = define;
            }
        }
        return result;
    }

    IpcHandler {
        target: "typingSounds"

        function toggle(): string {
            const newState = !root.soundEnabled;
            root.saveSetting("soundEnabled", newState);
            return newState ? "Typing sounds enabled" : "Typing sounds disabled";
        }

        function enable(): string {
            root.saveSetting("soundEnabled", true);
            return "Typing sounds enabled";
        }

        function disable(): string {
            root.saveSetting("soundEnabled", false);
            return "Typing sounds disabled";
        }
    }

    Component.onCompleted: {
        // Self-register in PluginService
        if (!pluginService.pluginInstances[pluginId]) {
            const newInstances = Object.assign({}, pluginService.pluginInstances);
            newInstances[pluginId] = root;
            pluginService.pluginInstances = newInstances;
        }
        
        checkTools();
        cacheVersionReader.path = root.pluginDir + "/cache_format.json";
    }

    function cleanup() {
        inputProc.running = false;
        mouseProc.running = false;
        sliceProc.running = false;
        currentDefines = {};
        soundMap = {};
    }

    Component.onDestruction: {
        cleanup();
        if (pluginService.pluginInstances[pluginId] === root) {
            const newInstances = Object.assign({}, pluginService.pluginInstances);
            delete newInstances[pluginId];
            pluginService.pluginInstances = newInstances;
        }
    }

    onSelectedPackPathChanged: {
        verifyAndLoadPack();
    }



    function checkTools() {
        inputListener.checkPermissionsAndTools();
    }

    FileView {
        id: cacheVersionReader
        printErrors: false
        onLoaded: {
            try {
                root.cacheFormatVersion = JSON.parse(text()).version.toString();
                root.cacheFormatReady = true;
                root.verifyAndLoadPack();
            } catch(e) {
                console.error("[TypingSounds] Failed to read cache format version:", e);
            }
        }
        onLoadFailed: console.error("[TypingSounds] Missing cache_format.json:", path)
    }

    FileView {
        id: configFileReader
        printErrors: false
        onLoaded: {
            try {
                const config = JSON.parse(text());
                if (!config) return;
                
                // Use unique folder name as packId to avoid collision across soundpacks
                const trimmedPath = root.selectedPackPath.replace(/\/+$/, "");
                const folderName = trimmedPath.substring(trimmedPath.lastIndexOf("/") + 1);
                const packId = folderName || config.id || "default_pack";
                const homeCache = Paths.expandTilde("~/.cache/dms-typing-sounds") + "/" + packId;
                
                root.currentPackId = packId;
                root.cachePath = homeCache;
                root._pendingDefines = config.defines || {};
                cacheMarkerReader.path = homeCache + "/.complete";
            } catch(e) {
                console.warn("[TypingSounds] Failed to parse config.json:", e);
            }
        }
        onLoadFailed: {
            console.warn("[TypingSounds] Failed to read config.json:", path);
        }
    }

    FileView {
        id: cacheMarkerReader
        printErrors: false
        onLoaded: {
            if (text().trim() === root.cacheFormatVersion) {
                console.log("[TypingSounds] Sound pack cache is complete for:", root.currentPackId);
                root.currentDefines = root.usableDefines(root._pendingDefines);
                root.isPreparing = false;
            } else {
                console.log("[TypingSounds] Sound pack cache format is outdated. Rebuilding:", root.currentPackId);
                sliceProc.command = [
                    "python3",
                    root.pluginDir + "/slice_audio.py",
                    "--pack-dir", root.selectedPackPath,
                    "--cache-dir", root.cachePath
                ];
                root.isPreparing = true;
                sliceProc.running = true;
            }
        }
        onLoadFailed: {
            console.log("[TypingSounds] Sound pack cache is incomplete. Slicing:", root.currentPackId);
            root.isPreparing = true;
            sliceProc.command = [
                "python3",
                root.pluginDir + "/slice_audio.py",
                "--pack-dir", root.selectedPackPath,
                "--cache-dir", root.cachePath
            ];
            sliceProc.running = true;
        }
    }

    function verifyAndLoadPack() {
        // Tear down effects from the previous pack before changing the cache
        // path. Otherwise their bound sources briefly point at the new,
        // incomplete cache and QSoundEffect logs decode warnings.
        currentDefines = {};
        soundMap = {};
        isPreparing = true;

        if (!cacheFormatReady) return;

        if (!selectedPackPath) {
            currentPackId = "";
            cachePath = "";
            isPreparing = false;
            return;
        }

        if (sliceProc.running) {
            sliceProc.running = false;
        }
        configFileReader.path = selectedPackPath + "/config.json";
    }

    Process {
        id: sliceProc
        running: false
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim()) {
                    console.error("[TypingSounds] Slicing details:", text.trim());
                }
            }
        }
        onExited: (exitCode) => {
            root.isPreparing = false;
            if (exitCode === 0) {
                console.log("[TypingSounds] Sound pack sliced successfully.");
                root.currentDefines = root.usableDefines(root._pendingDefines);
            } else {
                console.error("[TypingSounds] Slicing failed with exit code:", exitCode);
            }
        }
    }

    function preSlicePack(packPath) {
        if (!packPath) return;
        if (preSliceQueue.indexOf(packPath) !== -1) return;
        preSliceQueue = preSliceQueue.concat([packPath]);
        const script = `
import os, json, sys, subprocess
pack_dir = sys.argv[1]
cache_base = sys.argv[2]
slice_script = sys.argv[3]
sys.path.insert(0, os.path.dirname(slice_script))
try:
    folder_name = os.path.basename(os.path.normpath(pack_dir))
    with open(os.path.join(pack_dir, 'config.json')) as f:
        cfg = json.load(f)
        pack_id = folder_name or cfg.get('id', 'pack')
except:
    sys.exit(0)
cache_dir = os.path.join(cache_base, pack_id)
marker = os.path.join(cache_dir, '.complete')
try:
    from slice_audio import CACHE_FORMAT_VERSION
    cache_is_valid = open(marker).read().strip() == CACHE_FORMAT_VERSION
except OSError:
    cache_is_valid = False
if not cache_is_valid:
    os.makedirs(cache_dir, exist_ok=True)
    subprocess.run(['python3', slice_script, '--pack-dir', pack_dir, '--cache-dir', cache_dir])
`;
        Proc.runCommand("typingSounds.preSlice", [
            "python3", "-c", script,
            packPath,
            Paths.expandTilde("~/.cache/dms-typing-sounds"),
            root.pluginDir + "/slice_audio.py"
        ]);
    }

    property var preSliceQueue: []

    // Dynamically load sound effects
    Instantiator {
        model: Object.keys(root.currentDefines)
        delegate: SoundEffectWrapper {
            keycode: modelData
            sourcePath: "file://" + root.cachePath + "/" + modelData + ".wav"
            volumeValue: Math.min(root.volume / 200.0, 1.0)

            Component.onCompleted: {
                root.soundMap[keycode] = this;
            }
            Component.onDestruction: {
                delete root.soundMap[keycode];
            }
        }
    }

    function triggerKeySound(keycode) {
        if (!root.soundEnabled || root.isPreparing) return;
        const effect = root.soundMap[keycode.toString()];
        if (effect) {
            effect.play();
        } else {
            // Fallback to general space/enter if specific key is missing
            // standard fallback keycode is space (57) or enter (28)
            const fallback = root.soundMap["57"];
            if (fallback) fallback.play();
        }
    }

    function triggerMouseSound() {
        root.triggerKeySound("30");
    }

    // Input monitoring listener
    InputEventListener {
        id: inputListener
        enabled: root.soundEnabled
        selectedDevicePath: root.selectedDevicePath
        monitorMouse: root.mouseEnabled

        onKeyPressed: (keyName, keyCode) => {
            root.triggerKeySound(keyCode);
        }
        onMousePressed: (btnName, btnCode) => {
            root.triggerMouseSound();
        }
    }

    function saveSetting(key, value) {
        try {
            pluginService.savePluginData(pluginId, key, value);
            if (pluginData) pluginData[key] = value;
        } catch(e) {
            console.warn("[TypingSounds] Failed to save setting:", key, e);
        }
    }
}
