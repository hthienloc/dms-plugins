import QtQuick
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Widgets
import qs.Modules.Plugins
import "SoundsCatalog.js" as SoundsCatalog

PluginComponent {
    id: root

    // Plugin directory (for sound files)
    readonly property string pluginDir: {
        var url = Paths.strip(Qt.resolvedUrl("."));
        return url.endsWith("/") ? url.substring(0, url.length - 1) : url;
    }

    function hashString(value) {
        return Qt.md5(String(value));
    }

    function soundId(sound) {
        return sound.id || sound.name;
    }

    function getIpcSocket(id) {
        var safeId = String(id).replace(/[^A-Za-z0-9_.-]/g, "_").substring(0, 24);
        return "/tmp/dms-ambient-" + safeId + "-" + hashString(id) + ".sock";
    }

    function getSound(id) {
        if (id === "acoustic-guitar") id = "guitar";
        for (var i = 0; i < sounds.length; i++) {
            if (root.soundId(sounds[i]) === id || sounds[i].name === id) return sounds[i];
        }
        return null;
    }

    function commandId(prefix, sound) {
        return prefix + "-" + hashString(sound);
    }

    // Sound definitions
    readonly property var bundledSounds: SoundsCatalog.BUNDLED_SOUNDS
    readonly property var customSounds: SoundsCatalog.mapCustomSounds(pluginData.customSounds)
    readonly property var sounds: bundledSounds.concat(customSounds)
    readonly property var visibleSounds: sounds.filter(s => s.custom || (pluginData.hiddenSounds || []).indexOf(s.name) < 0)

    // Sleep timer state
    readonly property var sleepPresets: SoundsCatalog.SLEEP_PRESETS
    readonly property bool sleepTimerRunning: sleepTimer.running
    readonly property int sleepTimerRemainingTime: sleepTimer.remainingTime

    // When Done options
    property var whenDoneActions: (pluginData.whenDoneActions && pluginData.whenDoneActions.length > 0) ? pluginData.whenDoneActions : ["stopAll"]

    function toggleWhenDoneAction(value) {
        var idx = whenDoneActions.indexOf(value);
        var newActions = whenDoneActions.slice();

        if (value === "stopAll" || value === "mute") {
            newActions = newActions.filter(a => a !== "stopAll" && a !== "mute");
            if (idx < 0) newActions.push(value);
        } else if (value === "lock" || value === "suspend" || value === "powerOff") {
            newActions = newActions.filter(a => a !== "lock" && a !== "suspend" && a !== "powerOff");
            if (idx < 0) newActions.push(value);
        }

        whenDoneActions = newActions;
        pluginService.savePluginData(root.pluginId, "whenDoneActions", newActions);
    }

    // Audio state
    property var playingSounds: []
    // Sessions retain their resolved paths even if a custom sound is removed from settings.
    property var activeSessions: ({})
    property var stopCallbacks: []
    property string playerBackend: ""
    property bool playerProbeComplete: false
    property var soundVolumes: pluginData.soundVolumes || ({})
    property int masterVolume: pluginData.defaultVolume !== undefined ? parseInt(pluginData.defaultVolume) : 100
    property bool isMuted: false

    PluginGlobalVar {
        id: dashAction
        varName: "ambientSoundDashAction"
        defaultValue: ""
    }

    PluginGlobalVar {
        id: timerRemainingVar
        varName: "ambientSoundTimerRemaining"
        defaultValue: 0
    }

    PluginGlobalVar {
        id: timerTargetDurationVar
        varName: "ambientSoundTimerTargetDuration"
        defaultValue: 0
    }

    function getEffectiveVolume(sound) {
        var individual = soundVolumes[sound] !== undefined ? soundVolumes[sound] : 100;
        return (individual / 100) * (root.isMuted ? 0 : root.masterVolume);
    }

    function persistRuntimeState() {
        if (pluginService) {
            pluginService.savePluginData(root.pluginId, "playingSounds", playingSounds.slice());
            pluginService.savePluginData(root.pluginId, "masterVolume", root.masterVolume);
            pluginService.savePluginData(root.pluginId, "isMuted", root.isMuted);
            pluginService.savePluginData(root.pluginId, "selectedPreset", root.activePresetName);
        }
    }

    function setSoundVolume(sound, vol) {
        var clamped = Math.max(0, Math.min(100, vol));
        var volumes = Object.assign({}, soundVolumes);
        volumes[sound] = clamped;
        soundVolumes = volumes;
        pluginService.savePluginData(root.pluginId, "soundVolumes", soundVolumes);
        var session = activeSessions[sound];
        if (session) session.applyVolume(getEffectiveVolume(sound));
        persistRuntimeState();
    }

    function setMasterVolume(vol) {
        var newVol = Math.max(0, Math.min(100, Number(vol) || 0));
        if (newVol !== root.masterVolume) {
            root.masterVolume = newVol;
            if (newVol > 0 && root.isMuted) root.isMuted = false;
            updateAllVolumes();
            persistRuntimeState();
        }
    }

    function adjustVolume(delta) {
        setMasterVolume(root.masterVolume + delta);
    }

    // Preset state
    property var presets: pluginData.presets || []
    property int selectedPresetIndex: -1
    property string activePresetName: (selectedPresetIndex >= 0 && selectedPresetIndex < presets.length) ? presets[selectedPresetIndex].name : ""
    property var lastPlayingSounds: []

    function findPresetIndex(name, caseInsensitive) {
        if (!name) return -1;
        var needle = caseInsensitive ? name.toLowerCase() : name;
        for (var i = 0; i < presets.length; i++) {
            var candidate = caseInsensitive ? presets[i].name.toLowerCase() : presets[i].name;
            if (candidate === needle) return i;
        }
        return -1;
    }

    function upsertPreset(name, soundsList, volume, overwriteIndex) {
        var newPresets = presets.slice();
        var entry = { name: name, sounds: soundsList, volume: volume };
        var idx = overwriteIndex >= 0 ? overwriteIndex : newPresets.length;
        if (overwriteIndex >= 0) {
            newPresets[overwriteIndex] = entry;
        } else {
            newPresets.push(entry);
        }
        presets = newPresets;
        pluginService.savePluginData(root.pluginId, "presets", newPresets);
        selectedPresetIndex = idx;
        activePresetName = name;
        persistRuntimeState();
    }

    function selectPreset(index) {
        if (index >= 0 && index < presets.length) {
            selectedPresetIndex = index;
            loadPreset(presets[index]);
        }
    }

    function togglePlayPause() {
        if (root.playingSounds.length > 0) {
            root.lastPlayingSounds = root.playingSounds.slice();
            root.stopAll();
        } else {
            if (root.lastPlayingSounds.length > 0) {
                var toPlay = root.lastPlayingSounds.slice();
                var started = [];
                for (var i = 0; i < toPlay.length; i++) {
                    if (root.startSound(toPlay[i])) started.push(toPlay[i]);
                }
                root.playingSounds = started;
                root.persistRuntimeState();
            } else if (root.selectedPresetIndex >= 0 && root.selectedPresetIndex < root.presets.length) {
                root.loadPreset(root.presets[root.selectedPresetIndex]);
            } else if (root.presets.length > 0) {
                root.loadPreset(root.presets[0]);
                root.selectedPresetIndex = 0;
            } else if (root.visibleSounds.length > 0) {
                var firstSoundId = root.soundId(root.visibleSounds[0]);
                root.toggleSound(firstSoundId);
            }
        }
    }

    function savePreset() {
        if (playingSounds.length === 0) {
            ToastService.showError(I18n.trFor("ambientSound", "Play some sounds first to save as preset!"));
            return;
        }
        var presetName = "Preset " + (presets.length + 1);
        upsertPreset(presetName, playingSounds.slice(), root.masterVolume, -1);
        ToastService.showInfo(I18n.trFor("ambientSound", "Saved %1").arg(presetName));
    }

    function loadPreset(preset) {
        activePresetName = preset.name;
        root.isMuted = false;
        root.masterVolume = preset.volume;

        var targetSounds = preset.sounds || [];
        var toStop = [];
        var toStart = [];

        for (var i = 0; i < root.playingSounds.length; i++) {
            var cur = root.playingSounds[i];
            if (targetSounds.indexOf(cur) < 0) toStop.push(cur);
        }

        for (var j = 0; j < targetSounds.length; j++) {
            var tgt = targetSounds[j];
            if (root.playingSounds.indexOf(tgt) < 0) toStart.push(tgt);
        }

        for (var s = 0; s < toStop.length; s++) {
            root.stopSound(toStop[s]);
        }

        var startedSounds = [];
        for (var k = 0; k < root.playingSounds.length; k++) {
            var existingSound = root.playingSounds[k];
            if (targetSounds.indexOf(existingSound) >= 0) startedSounds.push(existingSound);
        }
        for (var a = 0; a < toStart.length; a++) {
            if (root.startSound(toStart[a])) startedSounds.push(toStart[a]);
        }

        root.playingSounds = startedSounds;
        root.updateAllVolumes();
        root.persistRuntimeState();
    }

    function togglePresetByName(presetName) {
        var foundIdx = findPresetIndex(presetName, false);
        if (foundIdx < 0) return;
        var foundPreset = presets[foundIdx];

        var active = true;
        if (root.playingSounds.length !== foundPreset.sounds.length) {
            active = false;
        } else {
            for (var j = 0; j < foundPreset.sounds.length; j++) {
                if (root.playingSounds.indexOf(foundPreset.sounds[j]) < 0) {
                    active = false;
                    break;
                }
            }
        }

        if (active) {
            root.stopAll();
        } else {
            root.loadPreset(foundPreset);
        }
    }

    function deletePreset(index) {
        if (index < 0 || index >= presets.length) return;
        var newPresets = presets.slice();
        newPresets.splice(index, 1);
        presets = newPresets;
        pluginService.savePluginData(root.pluginId, "presets", newPresets);
        selectedPresetIndex = -1;
        activePresetName = "";
        persistRuntimeState();
    }

    function renamePreset(index, newName) {
        if (index >= 0 && index < presets.length && newName && newName.trim() !== "") {
            var trimmed = newName.trim();
            var newPresets = presets.slice();
            var existingIdx = -1;
            for (var i = 0; i < newPresets.length; i++) {
                if (i !== index && newPresets[i].name.toLowerCase() === trimmed.toLowerCase()) {
                    existingIdx = i;
                    break;
                }
            }

            if (existingIdx >= 0) {
                newPresets[existingIdx] = {
                    name: trimmed,
                    sounds: (root.playingSounds.length > 0) ? root.playingSounds.slice() : newPresets[index].sounds.slice(),
                    volume: root.masterVolume
                };
                newPresets.splice(index, 1);
                selectedPresetIndex = existingIdx > index ? existingIdx - 1 : existingIdx;
                presets = newPresets;
                pluginService.savePluginData(root.pluginId, "presets", newPresets);
                activePresetName = trimmed;
                persistRuntimeState();
                ToastService.showInfo(I18n.trFor("ambientSound", "Preset overwritten: %1").arg(trimmed));
            } else {
                var isSameName = (newPresets[index].name.toLowerCase() === trimmed.toLowerCase());
                var soundsCopy = (root.playingSounds.length > 0) ? root.playingSounds.slice() : newPresets[index].sounds.slice();
                upsertPreset(trimmed, soundsCopy, root.masterVolume, index);
                if (isSameName) {
                    ToastService.showInfo(I18n.trFor("ambientSound", "Preset overwritten: %1").arg(trimmed));
                } else {
                    ToastService.showInfo(I18n.trFor("ambientSound", "Preset renamed to %1").arg(trimmed));
                }
            }
        }
    }

    function soundPath(soundData) {
        return soundData.path || (pluginDir + "/sounds/" + soundData.name + ".ogg");
    }

    function startSound(sound) {
        if (!playerProbeComplete) {
            ToastService.showWarning(I18n.trFor("ambientSound", "Audio player check is still running."));
            return false;
        }
        if (!playerBackend) {
            ToastService.showError(I18n.trFor("ambientSound", "Install mpv or ffplay for playback."));
            return false;
        }
        var existingSession = activeSessions[sound];
        if (existingSession) {
            if (!existingSession.stopping) return true;
            existingSession.destroy();
            delete activeSessions[sound];
        }

        var soundData = getSound(sound);
        if (!soundData) {
            ToastService.showWarning(I18n.trFor("ambientSound", "A sound in this preset is no longer available."));
            return false;
        }

        var session = audioSessionComponent.createObject(root, {
            sessionId: sound,
            backend: playerBackend,
            sourcePath: soundPath(soundData),
            socketPath: getIpcSocket(sound),
            effectiveVolume: getEffectiveVolume(sound)
        });
        if (!session) return false;

        activeSessions[sound] = session;
        session.start();
        return true;
    }

    function stopSound(sound) {
        var session = activeSessions[sound];
        if (session) session.stop();
    }

    function sendIpcVolume(sound, socket, volume) {
        var command = JSON.stringify({ "command": ["set_property", "volume", volume] });
        Proc.runCommand(commandId("ipc", sound), [
            "sh", "-c",
            "printf '%s\\n' \"$1\" | socat - \"UNIX-CONNECT:$2\"",
            "sh", command, socket
        ], null, 0);
    }

    function handleSessionFinished(sound, session, exitCode) {
        if (activeSessions[sound] !== session) return;

        delete activeSessions[sound];
        Proc.runCommand(commandId("cleanup", sound), ["rm", "-f", session.socketPath], null, 0);

        var idx = playingSounds.indexOf(sound);
        if (idx >= 0) {
            var list = playingSounds.slice();
            list.splice(idx, 1);
            playingSounds = list;
            persistRuntimeState();
        }

        if (!session.stopping && exitCode !== 0) {
            var snd = getSound(sound);
            ToastService.showError(I18n.trFor("ambientSound", "Failed to play %1.").arg(snd ? snd.name : I18n.trFor("ambientSound", "sound")));
        }
        Qt.callLater(() => session.destroy());
        finishStopCallbacks();
    }

    function finishStopCallbacks() {
        if (Object.keys(activeSessions).length > 0 || stopCallbacks.length === 0) return;
        var callbacks = stopCallbacks.slice();
        stopCallbacks = [];
        for (var i = 0; i < callbacks.length; i++) callbacks[i]();
    }

    function updateAllVolumes() {
        for (var i = 0; i < playingSounds.length; i++) {
            var sound = playingSounds[i];
            var session = activeSessions[sound];
            if (session) session.applyVolume(getEffectiveVolume(sound));
        }
    }

    function toggleMute() {
        isMuted = !isMuted;
        updateAllVolumes();
        persistRuntimeState();
    }

    function toggleSound(sound) {
        var idx = playingSounds.indexOf(sound);
        var list = playingSounds.slice();

        if (idx >= 0) {
            list.splice(idx, 1);
            playingSounds = list;
            stopSound(sound);
            if (list.length === 0) root.isMuted = false;
        } else {
            if (startSound(sound)) {
                list.push(sound);
                playingSounds = list;
            }
        }
        persistRuntimeState();
    }

    function stopAll(callback) {
        playingSounds = [];
        isMuted = false;
        persistRuntimeState();
        if (callback) stopCallbacks = stopCallbacks.concat([callback]);

        var sessionIds = Object.keys(activeSessions);
        for (var i = 0; i < sessionIds.length; i++) activeSessions[sessionIds[i]].stop();
        finishStopCallbacks();
    }

    function destroyAllSessions() {
        var sessionIds = Object.keys(activeSessions);
        for (var i = 0; i < sessionIds.length; i++) activeSessions[sessionIds[i]].destroy();
        activeSessions = {};
    }

    function startSleepTimer(minutes) {
        var mins = Number(minutes) || 30;
        if (mins <= 0) return;
        sleepTimer.interval = mins * 60 * 1000;
        sleepTimer.remainingTime = sleepTimer.interval;
        timerRemainingVar.set(sleepTimer.remainingTime);
        timerTargetDurationVar.set(mins);
        sleepTimer.start();
    }

    function cancelSleepTimer() {
        sleepTimer.stop();
        sleepTimer.remainingTime = 0;
        timerRemainingVar.set(0);
        timerTargetDurationVar.set(0);
    }

    Process {
        id: playerProbe
        running: true
        command: ["sh", "-c", "if command -v mpv >/dev/null 2>&1; then printf mpv; elif command -v ffplay >/dev/null 2>&1; then printf ffplay; fi"]
        stdout: StdioCollector { id: playerProbeOutput }
        stderr: StdioCollector {}
        onExited: exitCode => {
            root.playerBackend = exitCode === 0 ? playerProbeOutput.text.trim() : "";
            root.playerProbeComplete = true;
        }
    }

    Component {
        id: audioSessionComponent
        AudioSession {
            id: audioSession
            onVolumeCommandRequested: (socketPath, volume) => root.sendIpcVolume(sessionId, socketPath, volume)
            onFinished: exitCode => root.handleSessionFinished(sessionId, audioSession, exitCode)
        }
    }

    function processDashAction(payload) {
        if (!payload) return;
        switch (payload.type) {
        case "toggleSound":
            root.toggleSound(payload.sound);
            break;
        case "adjustSoundVolume":
            if (payload.sound) {
                var current = root.soundVolumes[payload.sound] !== undefined ? root.soundVolumes[payload.sound] : 100;
                root.setSoundVolume(payload.sound, current + (payload.delta || 0));
            }
            break;
        case "setMasterVolume":
            root.setMasterVolume(payload.value);
            break;
        case "toggleMute":
            root.toggleMute();
            break;
        case "togglePlayPause":
            root.togglePlayPause();
            break;
        case "stopAll":
            root.stopAll();
            break;
        case "loadPreset":
            var presetIdx = root.findPresetIndex(payload.name, false);
            if (presetIdx >= 0) root.selectPreset(presetIdx);
            break;
        case "saveNewPreset":
            if (root.playingSounds.length === 0) {
                ToastService.showError(I18n.trFor("ambientSound", "Play some sounds first to save as preset!"));
                break;
            }
            if (payload.name && payload.name.trim() !== "") {
                var trimmed = payload.name.trim();
                if (root.findPresetIndex(trimmed, true) >= 0) {
                    ToastService.showWarning(I18n.trFor("ambientSound", "A preset named \"%1\" already exists.").arg(trimmed));
                    break;
                }
                root.upsertPreset(trimmed, root.playingSounds.slice(), root.masterVolume, -1);
                ToastService.showInfo(I18n.trFor("ambientSound", "Preset saved: %1").arg(trimmed));
            } else {
                root.savePreset();
            }
            break;
        case "renamePreset":
            var oldName = payload.oldName || root.activePresetName;
            var newName = payload.newName;
            var rIdx = root.findPresetIndex(oldName, false);
            if (rIdx >= 0 && newName && newName.trim() !== "") {
                root.renamePreset(rIdx, newName.trim());
            } else if (root.selectedPresetIndex >= 0 && newName && newName.trim() !== "") {
                root.renamePreset(root.selectedPresetIndex, newName.trim());
            }
            break;
        case "overwritePreset":
            var targetName = payload.name || root.activePresetName;
            var targetIdx = root.findPresetIndex(targetName, false);
            if (targetIdx >= 0) {
                root.upsertPreset(targetName, root.playingSounds.slice(), root.masterVolume, targetIdx);
                ToastService.showInfo(I18n.trFor("ambientSound", "Preset overwritten: %1").arg(targetName));
            } else {
                ToastService.showWarning(I18n.trFor("ambientSound", "No preset selected to overwrite."));
            }
            break;
        case "deletePreset":
            var delName = payload.name || root.activePresetName;
            var delIdx = root.findPresetIndex(delName, false);
            if (delIdx >= 0) {
                root.deletePreset(delIdx);
                ToastService.showInfo(I18n.trFor("ambientSound", "Preset deleted: %1").arg(delName));
            }
            break;
        case "timerStart":
            root.startSleepTimer(payload.minutes || 30);
            break;
        case "timerCancel":
            root.cancelSleepTimer();
            break;
        case "toggleWhenDone":
            root.toggleWhenDoneAction(payload.value);
            break;
        }
    }

    Connections {
        target: dashAction
        function onValueChanged() {
            var raw = dashAction.value;
            if (!raw) return;
            try {
                var payload = JSON.parse(raw);
                root.processDashAction(payload);
            } catch (e) {
                console.warn("[ambientSound] Invalid dash action:", raw, e);
            }
            dashAction.set("");
        }
    }

    function autoStartKey(soundName) {
        return SoundsCatalog.autoStartKey(soundName);
    }

    Timer {
        id: autoStartTimer
        interval: 2000
        onTriggered: {
            var mode = pluginData.autoStartMode || "preset";
            if (mode === "preset") {
                var presetName = pluginData.autoStartPreset || "";
                if (presetName !== "") root.togglePresetByName(presetName);
            } else {
                for (var i = 0; i < root.sounds.length; i++) {
                    var key = autoStartKey(root.sounds[i].name);
                    if (pluginData[key]) root.toggleSound(root.sounds[i].name);
                }
            }
            if (pluginData.enableSleepTimer ?? true) {
                var minutes = parseInt(pluginData.defaultTimer ?? "30") || 30;
                if (minutes > 0) root.startSleepTimer(minutes);
            }
        }
    }

    Timer {
        id: sleepTimer
        property int remainingTime: 0
        onRemainingTimeChanged: timerRemainingVar.set(remainingTime)
        onTriggered: {
            executeWhenDone();
            remainingTime = 0;
            timerRemainingVar.set(0);
            timerTargetDurationVar.set(0);
        }
    }

    function executeWhenDone() {
        for (var i = 0; i < whenDoneActions.length; i++) {
            var action = whenDoneActions[i];
            if (action === "stopAll") {
                root.stopAll();
            } else if (action === "mute") {
                root.isMuted = true;
                root.updateAllVolumes();
                root.persistRuntimeState();
            } else if (action === "lock") {
                Proc.runCommand("lock-screen", ["loginctl", "lock-session"], null, 0);
            } else if (action === "suspend") {
                Proc.runCommand("suspend", ["systemctl", "suspend"], null, 0);
            } else if (action === "powerOff") {
                Proc.runCommand("power-off", ["systemctl", "poweroff"], null, 0);
            }
        }
    }

    Timer {
        id: sleepCountdown
        interval: 1000
        repeat: true
        running: sleepTimer.running
        onTriggered: sleepTimer.remainingTime = Math.max(0, sleepTimer.remainingTime - 1000);
    }

    onPluginIdChanged: {
        if (pluginId && !sleepTimer.running) {
            timerRemainingVar.set(0);
            timerTargetDurationVar.set(0);
        }
    }

    Component.onCompleted: {
        persistRuntimeState();
        if (root.pluginId) {
            timerRemainingVar.set(0);
            timerTargetDurationVar.set(0);
        }

        autoStartTimer.start();
        if (pluginData.hasInitializedPresets === undefined) {
            var defaultPresets = [
                {
                    name: "Relaxing Rain",
                    sounds: ["rain", "birds", "wind"],
                    volume: 75
                }
            ];
            if (pluginService) {
                pluginService.savePluginData(root.pluginId, "presets", defaultPresets);
                pluginService.savePluginData(root.pluginId, "hasInitializedPresets", true);
            }
        }
    }

    Component.onDestruction: destroyAllSessions()
}
