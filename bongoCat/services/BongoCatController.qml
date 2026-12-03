import QtQuick
import qs.Common
import "../shared"

Item {
    id: ctrl

    // Configuration inputs (bound from pluginData by parent widget)
    property string selectedDevicePath: "all"
    property bool mouseEnabled: false
    property int waitingTimeout: 5000
    property int pawHoldTime: 0
    property bool doubleSlam: true
    property bool classicIdle: false
    property bool enableBlinking: true
    property bool live: true

    // Color & skin
    property string catSkin: "classic"
    property string pixelSkinColor: "white"
    property string catColorMode: "classic"
    property string catCustomColor: "primary"

    // Sound
    property bool soundEnabled: false
    property bool soundOnMouse: false
    property string soundProfile: "click"
    property real soundVolume: 0.6

    // Metrics
    property bool showMetrics: false
    property int metricsWindowSec: 60
    readonly property int metricsWindowMs: metricsWindowSec * 1000

    // Outputs
    property int catState: 0
    property bool leftWasLast: false
    property bool isBlinking: false
    property bool isWaiting: true
    property bool forceSleep: false
    property int liveWpm: 0
    property int cleanPercent: 100

    // Internal paw / mouse / scroll state
    property int kbState: 0
    property int mouseState: 0
    property int scrollState: 0
    property bool scrollLeftWasLast: false
    property bool mouseLeftDown: false
    property bool mouseRightDown: false
    property bool mouseOtherDown: false

    // Metrics buffers
    property var _charStamps: []
    property var _correctionStamps: []

    // Input diagnostics
    readonly property bool inputToolMissing: inputListener.inputToolMissing
    readonly property bool notInInputGroup: inputListener.notInInputGroup
    readonly property bool inputBroken: inputListener.inputBroken
    readonly property string requiredTool: inputListener.requiredTool
    readonly property bool mouseToolMissing: inputListener.mouseToolMissing

    // Visual outputs
    readonly property color resolvedCatColor: {
        if (ctrl.classicIdle && ctrl.isWaiting)
            return Theme.surfaceText;
        if (catColorMode === "primary")
            return Theme.primary;
        if (catColorMode === "custom")
            return catCustomColor === "primary" ? Theme.primary : Qt.color(catCustomColor);
        return Theme.surfaceText;
    }

    readonly property string pixelSkinFolder: pixelSkinColor === "white" ? "pixel" : ("pixel_" + pixelSkinColor)
    readonly property var pixelSpriteMap: [
        Qt.resolvedUrl("../assets/skins/" + pixelSkinFolder + "/idle@4x.png"),
        Qt.resolvedUrl("../assets/skins/" + pixelSkinFolder + "/left@4x.png"),
        Qt.resolvedUrl("../assets/skins/" + pixelSkinFolder + "/right@4x.png"),
        Qt.resolvedUrl("../assets/skins/" + pixelSkinFolder + "/both@4x.png")
    ]
    readonly property string pixelBlinkSprite: Qt.resolvedUrl("../assets/skins/" + pixelSkinFolder + "/blink@4x.png")
    readonly property string pixelSleepSprite: Qt.resolvedUrl("../assets/skins/" + pixelSkinFolder + "/sleep@4x.png")
    readonly property string activeSpriteSource: {
        if (ctrl.forceSleep || ctrl.isWaiting) return pixelSleepSprite;
        if (ctrl.isBlinking && ctrl.catState === 0) return pixelBlinkSprite;
        return pixelSpriteMap[ctrl.catState] || pixelSpriteMap[0];
    }

    readonly property var glyphMap: ["bc", "dc", "ba", "da"]
    readonly property string blinkGlyph: "gh"
    readonly property string sleepGlyph: "ef"
    readonly property string currentCatGlyph: ctrl.forceSleep ? ctrl.sleepGlyph : (ctrl.isWaiting ? ctrl.sleepGlyph : (ctrl.isBlinking && ctrl.catState === 0 ? ctrl.blinkGlyph : ctrl.glyphMap[ctrl.catState]))

    onForceSleepChanged: {
        if (forceSleep)
            isWaiting = true;
    }
    onMouseEnabledChanged: clearMouseState()
    onSelectedDevicePathChanged: resetMetrics()
    onShowMetricsChanged: {
        if (!showMetrics)
            resetMetrics();
    }
    onMetricsWindowSecChanged: _pruneAndCompute(Date.now())

    readonly property var _nonCharKeys: ({
        "KEY_LEFTSHIFT": 1, "KEY_RIGHTSHIFT": 1, "KEY_LEFTCTRL": 1, "KEY_RIGHTCTRL": 1,
        "KEY_LEFTALT": 1, "KEY_RIGHTALT": 1, "KEY_LEFTMETA": 1, "KEY_RIGHTMETA": 1,
        "KEY_CAPSLOCK": 1, "KEY_NUMLOCK": 1, "KEY_SCROLLLOCK": 1,
        "KEY_ESC": 1, "KEY_ENTER": 1, "KEY_KPENTER": 1, "KEY_TAB": 1,
        "KEY_LEFT": 1, "KEY_RIGHT": 1, "KEY_UP": 1, "KEY_DOWN": 1,
        "KEY_HOME": 1, "KEY_END": 1, "KEY_PAGEUP": 1, "KEY_PAGEDOWN": 1, "KEY_INSERT": 1,
        "KEY_COMPOSE": 1, "KEY_MENU": 1, "KEY_SYSRQ": 1, "KEY_PRINT": 1, "KEY_PAUSE": 1
    })

    function classifyKey(name) {
        if (!name) return "ignore";
        if (name === "KEY_BACKSPACE" || name === "KEY_DELETE") return "correction";
        if (_nonCharKeys[name] || /^KEY_F\d+$/.test(name)) return "ignore";
        return "char";
    }

    function recordKeystroke(keyName) {
        if (!showMetrics || !keyName)
            return;
        const kind = classifyKey(keyName);
        if (kind === "ignore")
            return;
        const now = Date.now();
        if (kind === "char")
            _charStamps.push(now);
        else
            _correctionStamps.push(now);
        _pruneAndCompute(now);
    }

    function _pruneAndCompute(now) {
        const cutoff = now - metricsWindowMs;
        while (_charStamps.length > 0 && _charStamps[0] < cutoff)
            _charStamps.shift();
        while (_correctionStamps.length > 0 && _correctionStamps[0] < cutoff)
            _correctionStamps.shift();

        const chars = _charStamps.length;
        const corrections = _correctionStamps.length;
        const minutes = Math.max(0.01, metricsWindowSec / 60.0);
        liveWpm = Math.round((chars / 5.0) / minutes);

        const total = chars + corrections;
        cleanPercent = total === 0 ? 100 : Math.max(0, Math.min(100, Math.round((chars / total) * 100)));
    }

    function resetMetrics() {
        _charStamps = [];
        _correctionStamps = [];
        liveWpm = 0;
        cleanPercent = 100;
    }

    function playClick(isBigHit) {
        if (!soundEnabled || forceSleep)
            return;
        BongoSoundService.volume = soundVolume;
        BongoSoundService.soundProfile = soundProfile;
        BongoSoundService.play(isBigHit);
    }

    function resolveCatState() {
        const states = [kbState, mouseState, scrollState].filter(s => s !== 0);
        if (states.length === 0) {
            catState = 0;
        } else if (states.indexOf(3) !== -1 || (states.indexOf(1) !== -1 && states.indexOf(2) !== -1)) {
            catState = 3;
        } else {
            catState = states[0];
        }
    }

    function updateMousePaws() {
        isWaiting = false;
        if ((mouseLeftDown && mouseRightDown) || mouseOtherDown) {
            mouseState = 3;
        } else if (mouseLeftDown) {
            mouseState = 1;
        } else if (mouseRightDown) {
            mouseState = 2;
        } else {
            mouseState = 0;
        }
        resolveCatState();
        waitingTimer.restart();
    }

    function clearMouseState() {
        mouseLeftDown = false;
        mouseRightDown = false;
        mouseOtherDown = false;
        mouseState = 0;
        scrollState = 0;
        scrollReleaseTimer.stop();
        resolveCatState();
    }

    function onMouseButton(buttonName, pressed) {
        if (pressed && soundOnMouse)
            playClick(false);
        if (buttonName === "BTN_LEFT")
            mouseLeftDown = pressed;
        else if (buttonName === "BTN_RIGHT")
            mouseRightDown = pressed;
        else
            mouseOtherDown = pressed;
        updateMousePaws();
    }

    function onScrollTick() {
        isWaiting = false;
        scrollReleaseTimer.restart();
        waitingTimer.restart();
        if (scrollThrottle.running)
            return;
        scrollThrottle.restart();
        scrollLeftWasLast = !scrollLeftWasLast;
        scrollState = scrollLeftWasLast ? 1 : 2;
        resolveCatState();
    }

    function handlePointerLine(data) {
        if (data.includes("POINTER_BUTTON")) {
            const match = data.match(/(BTN_[A-Z0-9_]+)/);
            const name = match ? match[1] : "BTN_OTHER";
            if (data.includes("pressed"))
                onMouseButton(name, true);
            else if (data.includes("released"))
                onMouseButton(name, false);
        } else if (data.includes("POINTER_SCROLL")) {
            const vert = data.match(/vert\s+(-?\d+(?:\.\d+)?)/);
            const horiz = data.match(/horiz\s+(-?\d+(?:\.\d+)?)/);
            if (vert && horiz && parseFloat(vert[1]) === 0 && parseFloat(horiz[1]) === 0)
                return;
            onScrollTick();
        }
    }

    function onKeyPress(isBigHit) {
        isWaiting = false;
        playClick(isBigHit);
        let targetState;
        if (isBigHit) {
            targetState = 3;
        } else if (kbState !== 0) {
            targetState = 3;
        } else {
            leftWasLast = !leftWasLast;
            targetState = leftWasLast ? 1 : 2;
        }
        kbState = targetState;
        resolveCatState();
        waitingTimer.restart();
    }

    function onKeyRelease(isBigHit) {
        let targetState;
        if (isBigHit) {
            targetState = 0;
        } else if (kbState === 3) {
            targetState = leftWasLast ? 1 : 2;
        } else {
            targetState = 0;
        }
        if (pawHoldTime > 0) {
            pawHoldTimer.interval = pawHoldTime;
            pawHoldTimer.restart();
        } else {
            kbState = targetState;
            resolveCatState();
        }
    }

    function onKeyRepeat(isBigHit) {
        isWaiting = false;
        let targetState;
        if (kbState !== 0) {
            targetState = kbState;
        } else if (isBigHit) {
            targetState = 3;
        } else {
            targetState = leftWasLast ? 1 : 2;
        }
        kbState = targetState;
        resolveCatState();
        waitingTimer.restart();
    }

    Timer {
        id: metricsTicker
        interval: 1000
        repeat: true
        running: ctrl.showMetrics && ctrl.live && (ctrl._charStamps.length > 0 || ctrl._correctionStamps.length > 0)
        onTriggered: ctrl._pruneAndCompute(Date.now())
    }

    Timer {
        id: scrollThrottle
        interval: 75
        repeat: false
    }

    Timer {
        id: scrollReleaseTimer
        interval: 150
        repeat: false
        onTriggered: {
            ctrl.scrollState = 0;
            ctrl.resolveCatState();
        }
    }

    Timer {
        id: waitingTimer
        interval: ctrl.waitingTimeout
        onTriggered: {
            if (ctrl.mouseLeftDown || ctrl.mouseRightDown || ctrl.mouseOtherDown) {
                restart();
                return;
            }
            ctrl.isWaiting = true;
        }
    }

    Timer {
        id: pawHoldTimer
        onTriggered: {
            if (ctrl.kbState !== 0) {
                ctrl.kbState = 0;
                ctrl.resolveCatState();
            }
        }
    }

    Timer {
        id: blinkIntervalTimer
        interval: 6000 + Math.random() * 8000
        repeat: true
        running: ctrl.enableBlinking && !ctrl.isWaiting && !ctrl.forceSleep && ctrl.live
        onTriggered: {
            interval = 6000 + Math.random() * 8000;
            ctrl.isBlinking = true;
            blinkDurationTimer.start();
        }
    }

    Timer {
        id: blinkDurationTimer
        interval: 300
        onTriggered: ctrl.isBlinking = false
    }

    InputEventListener {
        id: inputListener
        enabled: true
        selectedDevicePath: ctrl.selectedDevicePath
        monitorMouse: ctrl.mouseEnabled

        onKeyPressed: (keyName, keyCode) => {
            const isBigHit = ctrl.doubleSlam && (keyName === "KEY_SPACE" || keyName === "KEY_ENTER" || keyName === "KEY_KPENTER");
            ctrl.recordKeystroke(keyName);
            ctrl.onKeyPress(isBigHit);
        }
        onKeyReleased: (keyName, keyCode) => {
            const isBigHit = ctrl.doubleSlam && (keyName === "KEY_SPACE" || keyName === "KEY_ENTER" || keyName === "KEY_KPENTER");
            ctrl.onKeyRelease(isBigHit);
        }
        onKeyRepeated: (keyName, keyCode) => {
            const isBigHit = ctrl.doubleSlam && (keyName === "KEY_SPACE" || keyName === "KEY_ENTER" || keyName === "KEY_KPENTER");
            ctrl.onKeyRepeat(isBigHit);
        }
        onRawLineReceived: line => {
            if (ctrl.mouseEnabled && (line.includes("POINTER_BUTTON") || line.includes("POINTER_SCROLL")))
                ctrl.handlePointerLine(line);
        }
    }
}
