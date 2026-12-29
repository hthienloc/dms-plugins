import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import "../core" as Core
import "../core/Helpers.js" as Helpers

Item {
    id: root

    property var daemon: null
    readonly property var pluginData: daemon?.pluginData ?? ({})

    property bool isRecording: false
    property bool isPaused: false
    property bool isProcessing: false
    property int recordingSeconds: 0
    property string outputPath: ""
    property string targetGifPath: ""
    property string recordingState: "idle"
    property bool isCancelling: false
    property string activeRecordingMode: ""
    property bool portalCaptureActive: false
    property int operationToken: 0
    property string activeProcessingKind: ""
    property var activeProcessingFiles: []
    property int regionX: 0
    property int regionY: 0
    property int regionW: 0
    property int regionH: 0
    property string regionGeometry: ""
    property string regionMonitorName: ""
    property int regionMonitorX: 0
    property int regionMonitorY: 0
    property int regionMonitorW: 0
    property int regionMonitorH: 0
    property real regionMonitorScale: 1
    property string regionMonitorTransform: "Normal"
    property int recordedAudioCount: 0
    property string lastRecorderError: ""

    property bool binariesProbed: false
    property bool hasGsr: false
    property bool hasGsrFlatpak: false
    property bool isFlatpakActive: false

    property var audioInputsList: [
        {
            label: I18n.trFor("quickCapture", "Default Microphone"),
            value: "default_input"
        }
    ]
    property var audioOutputsList: [
        {
            label: I18n.trFor("quickCapture", "Default Output"),
            value: "default_output"
        }
    ]

    function setting(key) {
        return Core.CapturePaths.setting(root.pluginData, key);
    }

    readonly property string videoFormat: setting("recordingFormat")
    readonly property int framerate: parseInt(setting("recordingFramerate"), 10) || 60
    readonly property int gifFramerate: parseInt(setting("recordingGifFramerate"), 10) || 15
    readonly property bool recordAudio: setting("recordSystemAudio")
    readonly property bool recordMic: setting("recordMic")
    readonly property string systemAudioDevice: setting("systemAudioDevice")
    readonly property string micDevice: setting("micDevice")
    readonly property string recordingBackend: setting("recordingBackend")
    readonly property bool showRegionBorder: setting("showRegionBorder")

    function formatDuration(sec) {
        const m = Math.floor(sec / 60);
        const s = sec % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }

    function setRegion(x, y, w, h) {
        root.regionX = x;
        root.regionY = y;
        root.regionW = w;
        root.regionH = h;
        root.regionGeometry = `${w}x${h}+${x}+${y}`;
    }

    function clearRegion() {
        setRegion(0, 0, 0, 0);
        root.regionGeometry = "";
        root.regionMonitorName = "";
        root.regionMonitorX = 0;
        root.regionMonitorY = 0;
        root.regionMonitorW = 0;
        root.regionMonitorH = 0;
        root.regionMonitorScale = 1;
        root.regionMonitorTransform = "Normal";
    }

    function screenScaleFor(screen) {
        if (!screen)
            return 1;
        let scale = 1;
        if (typeof CompositorService.getScreenScale === "function") {
            const candidate = CompositorService.getScreenScale(screen);
            if (candidate > 0)
                scale = candidate;
        }
        if ((!scale || scale <= 0) && screen.devicePixelRatio > 0)
            scale = screen.devicePixelRatio;
        return scale > 0 ? scale : 1;
    }

    function normalizeTransformName(value) {
        if (value === undefined || value === null || value === "")
            return "";
        const names = ["Normal", "90", "180", "270", "Flipped", "Flipped90", "Flipped180", "Flipped270"];
        if (typeof value === "number")
            return names[value] ?? "";
        const key = String(value).replace(/[^A-Za-z0-9]/g, "").toLowerCase();
        switch (key) {
        case "normal":
            return "Normal";
        case "90":
            return "90";
        case "180":
            return "180";
        case "270":
            return "270";
        case "flipped":
            return "Flipped";
        case "flipped90":
            return "Flipped90";
        case "flipped180":
            return "Flipped180";
        case "flipped270":
            return "Flipped270";
        default:
            return "";
        }
    }

    function screenTransformFor(screen) {
        if (!screen)
            return "Normal";
        if (CompositorService.isNiri) {
            const output = NiriService.outputs?.[screen.name];
            const transform = root.normalizeTransformName(output?.logical?.transform);
            if (transform)
                return transform;
        }
        if (WlrOutputService.wlrOutputAvailable && typeof WlrOutputService.getOutput === "function") {
            const output = WlrOutputService.getOutput(screen.name);
            const transform = root.normalizeTransformName(output?.transform ?? output?.logical?.transform);
            if (transform)
                return transform;
        }
        if (screen.orientation === Qt.PortraitOrientation)
            return "90";
        if (screen.orientation === Qt.InvertedLandscapeOrientation)
            return "180";
        if (screen.orientation === Qt.InvertedPortraitOrientation)
            return "270";
        return "Normal";
    }

    function findMonitorForRegion(x, y, w, h) {
        const screens = Quickshell.screens || [];
        for (let i = 0; i < screens.length; i++) {
            const screen = screens[i];
            if (!screen)
                continue;
            const sx = screen.x ?? screen.geometry?.x ?? 0;
            const sy = screen.y ?? screen.geometry?.y ?? 0;
            const sw = screen.width ?? 0;
            const sh = screen.height ?? 0;
            if (sw <= 0 || sh <= 0)
                continue;
            if (x >= sx && y >= sy && x + w <= sx + sw && y + h <= sy + sh)
                return screen;
        }
        return null;
    }

    function setRegionFromGeometry(geomStr) {
        root.clearRegion();
        const trimmed = String(geomStr ?? "").trim();
        if (!trimmed)
            return false;
        let x = 0;
        let y = 0;
        let w = 0;
        let h = 0;
        let m = trimmed.match(/^(\d+)x(\d+)([+-]-?\d+)([+-]-?\d+)$/);
        if (m) {
            w = Number(m[1]);
            h = Number(m[2]);
            x = Number(m[3].replace(/^\+/, ""));
            y = Number(m[4].replace(/^\+/, ""));
        } else {
            m = trimmed.match(/^(-?\d+),(-?\d+)\s+(\d+)x(\d+)$/);
            if (!m)
                return false;
            x = Number(m[1]);
            y = Number(m[2]);
            w = Number(m[3]);
            h = Number(m[4]);
        }
        if (![x, y, w, h].every(Number.isFinite) || w <= 0 || h <= 0)
            return false;
        const screen = root.findMonitorForRegion(x, y, w, h);
        if (!screen)
            return false;
        setRegion(x, y, w, h);
        root.regionMonitorName = screen.name || "";
        root.regionMonitorX = screen.x ?? screen.geometry?.x ?? 0;
        root.regionMonitorY = screen.y ?? screen.geometry?.y ?? 0;
        root.regionMonitorW = screen.width ?? 0;
        root.regionMonitorH = screen.height ?? 0;
        root.regionMonitorScale = root.screenScaleFor(screen);
        root.regionMonitorTransform = root.screenTransformFor(screen);
        return true;
    }

    function captureRegionSnapshot() {
        if (!root.regionGeometry || !root.regionMonitorName || root.regionMonitorW <= 0 || root.regionMonitorH <= 0)
            return null;
        return {
            geometry: root.regionGeometry,
            monitorName: root.regionMonitorName,
            monitorX: root.regionMonitorX,
            monitorY: root.regionMonitorY,
            monitorW: root.regionMonitorW,
            monitorH: root.regionMonitorH,
            scale: root.regionMonitorScale,
            transform: root.regionMonitorTransform,
            localX: root.regionX - root.regionMonitorX,
            localY: root.regionY - root.regionMonitorY,
            width: root.regionW,
            height: root.regionH
        };
    }

    // Maps a desktop region into the portal capture's pixel space.
    // Uses the probed video dimensions, monitor-local offsets, output scale, and rotation.
    function mapRegionToVideo(region, videoW, videoH) {
        if (!region || videoW <= 0 || videoH <= 0)
            return null;
        const monitorW = region.monitorW;
        const monitorH = region.monitorH;
        const localX = region.localX;
        const localY = region.localY;
        const regionW = region.width;
        const regionH = region.height;
        if (monitorW <= 0 || monitorH <= 0 || regionW <= 0 || regionH <= 0 || region.scale <= 0)
            return null;
        if (localX < 0 || localY < 0 || localX + regionW > monitorW || localY + regionH > monitorH)
            return null;

        const transform = root.normalizeTransformName(region.transform) || "Normal";
        const expectedW = Math.round(monitorW * region.scale);
        const expectedH = Math.round(monitorH * region.scale);
        const matchesDisplayed = Math.abs(videoW - expectedW) <= 1 && Math.abs(videoH - expectedH) <= 1;
        const quarterTurn = ["90", "270", "Flipped90", "Flipped270"].includes(transform);
        const matchesNative = quarterTurn && Math.abs(videoW - expectedH) <= 1 && Math.abs(videoH - expectedW) <= 1;
        if (!matchesDisplayed && !matchesNative)
            return null;

        if (matchesDisplayed) {
            // Portal frames are already in displayed orientation (the common case on Wayland).
            const sx = videoW / monitorW;
            const sy = videoH / monitorH;
            return {
                x: localX * sx,
                y: localY * sy,
                width: regionW * sx,
                height: regionH * sy
            };
        }

        // Portal frames are in raw native orientation; undo the output transform into video space.
        const sx = videoW / monitorH;
        const sy = videoH / monitorW;
        let px = 0;
        let py = 0;
        let pw = 0;
        let ph = 0;
        switch (transform) {
        case "90":
            px = monitorH - localY - regionH;
            py = localX;
            pw = regionH;
            ph = regionW;
            break;
        case "270":
            px = localY;
            py = monitorW - localX - regionW;
            pw = regionH;
            ph = regionW;
            break;
        case "Flipped90":
            px = localY;
            py = localX;
            pw = regionH;
            ph = regionW;
            break;
        case "Flipped270":
            px = monitorH - localY - regionH;
            py = monitorW - localX - regionW;
            pw = regionH;
            ph = regionW;
            break;
        default:
            return null;
        }
        return {
            x: px * sx,
            y: py * sy,
            width: pw * sx,
            height: ph * sy
        };
    }

    // Portal ScreenCast does not report which compositor output was selected.
    // Detect when multiple connected screens share the captured output's dimensions.
    function hasAmbiguousMonitorDimensions(region) {
        if (!region || !region.monitorName || region.monitorW <= 0 || region.monitorH <= 0 || region.scale <= 0)
            return false;
        const expectedW = Math.round(region.monitorW * region.scale);
        const expectedH = Math.round(region.monitorH * region.scale);
        const screens = Quickshell.screens || [];
        let matchCount = 0;
        for (let i = 0; i < screens.length; i++) {
            const screen = screens[i];
            if (!screen)
                continue;
            const scale = root.screenScaleFor(screen);
            const sw = Math.round((screen.width ?? 0) * scale);
            const sh = Math.round((screen.height ?? 0) * scale);
            if ((Math.abs(sw - expectedW) <= 1 && Math.abs(sh - expectedH) <= 1)
                || (Math.abs(sw - expectedH) <= 1 && Math.abs(sh - expectedW) <= 1)) {
                matchCount++;
                if (matchCount > 1)
                    return true;
            }
        }
        return false;
    }

    function portalTokenDirectory() {
        return Paths.strip(Paths.cache) + "/quickCapture/portal-tokens";
    }

    function portalTokenFile(tokenKey) {
        const safeName = String(tokenKey || "portal").replace(/[^A-Za-z0-9._-]/g, "_") || "portal";
        return root.portalTokenDirectory() + "/" + safeName + ".token";
    }

    function portalTokenKey(activeMode, source) {
        if (activeMode === "region")
            return root.regionMonitorName ? "region-" + root.regionMonitorName : "region";
        if (activeMode === "screen") {
            const target = root.screenSource();
            return target ? "screen-" + target : "screen";
        }
        return activeMode || source || "portal";
    }

    function evenCropDimension(value) {
        return Math.max(2, Math.floor(value / 2) * 2);
    }

    function uncroppedRecoveryPath(videoPath) {
        const configuredDir = String(setting("recordingDirectory") || "").trim() || Core.CapturePaths.defaultRecordingDirectory;
        const dir = Paths.expandTilde(configuredDir).replace(/\/+$/, "");
        const filename = videoPath.split("/").pop() || "recording.mp4";
        const dotIdx = filename.lastIndexOf(".");
        const base = dotIdx > 0 ? filename.slice(0, dotIdx) : filename;
        const extension = dotIdx > 0 ? filename.slice(dotIdx + 1).toLowerCase() : "mp4";
        return dir + "/" + base + "_uncropped." + extension;
    }

    function beginProcessing(token, kind, files) {
        if (token !== root.operationToken)
            return false;
        root.activeProcessingKind = kind;
        root.activeProcessingFiles = (files || []).filter(Boolean);
        root.isProcessing = true;
        root.recordingState = "processing";
        return true;
    }

    function endProcessing(token) {
        if (token !== root.operationToken)
            return false;
        root.activeProcessingKind = "";
        root.activeProcessingFiles = [];
        root.isProcessing = false;
        root.recordingState = "idle";
        return true;
    }

    function cleanupStaleProcessing(id, files) {
        const existing = (files || []).filter(Boolean);
        if (existing.length === 0)
            return;
        Proc.runCommand("quickCapture." + id + "." + Date.now() + "." + Math.random(), ["rm", "-f", "--", ...existing]);
    }

    function probeBinaries(callback) {
        if (root.binariesProbed) {
            callback();
            return;
        }
        Proc.runCommand("quickCapture.probeRecorders", ["sh", "-c", "command -v gpu-screen-recorder >/dev/null 2>&1 && echo gsr; flatpak info com.dec05eba.gpu_screen_recorder >/dev/null 2>&1 && echo gsr-flatpak"], stdout => {
            const lines = (stdout || "").trim().split("\n");
            root.hasGsr = lines.includes("gsr");
            root.hasGsrFlatpak = lines.includes("gsr-flatpak");
            root.binariesProbed = true;
            callback();
        });
    }

    function effectiveBackend() {
        if (root.recordingBackend === "gpu-screen-recorder" || root.recordingBackend === "gpu-screen-recorder-flatpak")
            return root.recordingBackend;
        return "auto";
    }

    function resolveRecorderMode() {
        switch (effectiveBackend()) {
        case "gpu-screen-recorder":
            return root.hasGsr ? "native" : "";
        case "gpu-screen-recorder-flatpak":
            return root.hasGsrFlatpak ? "flatpak" : "";
        default:
            if (root.hasGsr)
                return "native";
            return root.hasGsrFlatpak ? "flatpak" : "";
        }
    }

    function missingRecorderName() {
        switch (effectiveBackend()) {
        case "gpu-screen-recorder-flatpak":
            return "gpu-screen-recorder (Flatpak)";
        default:
            return "gpu-screen-recorder";
        }
    }

    Timer {
        id: recordTimer
        interval: 1000
        repeat: true
        running: root.isRecording && !root.isPaused
        onTriggered: root.recordingSeconds += 1
    }

    Timer {
        id: fileCheckTimer
        interval: 250
        repeat: true
        running: root.recordingState === "starting"
        onTriggered: {
            if (root.outputPath === "")
                return;
            const checkToken = root.operationToken;
            Proc.runCommand("quickCapture.checkRecordingFile", ["sh", "-c", 'test -f "$1"', "_", root.outputPath], (stdout, exitCode) => {
                if (checkToken !== root.operationToken || exitCode !== 0 || root.recordingState !== "starting")
                    return;
                fileCheckTimer.stop();
                safetyTimer.stop();
                root.recordingState = "recording";
                root.isRecording = true;
                root.isPaused = false;
                root.recordingSeconds = 0;
            });
        }
    }

    Timer {
        id: safetyTimer
        interval: 20000
        onTriggered: {
            if (root.recordingState !== "starting" && root.recordingState !== "stopping")
                return;
            root.cancelRecording();
            root.sendNotification(I18n.trFor("quickCapture", "Screen recording timed out or was cancelled."), true);
        }
    }

    Process {
        id: recorderProcess
        running: false
        stderr: StdioCollector {
            id: recorderStderr
            onStreamFinished: {
                const msg = (text || "").trim();
                if (msg) {
                    root.lastRecorderError = msg.split("\n").filter(l => l.trim()).pop() || "";
                    console.warn("quickCapture: recorder stderr:", msg);
                }
            }
        }
        onStarted: {
            root.lastRecorderError = "";
            fileCheckTimer.restart();
        }
        onExited: exitCode => {
            fileCheckTimer.stop();
            safetyTimer.stop();

            // cancelRecording already reset state and scheduled cleanup for this process.
            if (root.isCancelling) {
                root.isCancelling = false;
                return;
            }

            const wasStarting = root.recordingState === "starting";
            const wasFlatpak = root.isFlatpakActive;
            const wasPortalCapture = root.portalCaptureActive;
            const finishedPath = root.outputPath;
            const gifTarget = root.targetGifPath;
            const prevMode = root.activeRecordingMode;
            const prevGeom = root.regionGeometry;
            const prevRegion = root.captureRegionSnapshot();
            const finishedOk = exitCode === 0 || exitCode === 130;

            root.isRecording = false;
            root.isPaused = false;
            root.recordingState = "idle";
            root.isProcessing = false;
            root.isCancelling = false;
            root.activeRecordingMode = "";
            root.portalCaptureActive = false;
            root.clearRegion();

            // Portal/window selection dialog was dismissed (GSR exit code 60).
            const isPortalMode = wasPortalCapture || prevMode === "portal" || prevMode === "window";
            if (isPortalMode && exitCode === 60) {
                if (finishedPath)
                    Proc.runCommand("quickCapture.cleanupRecording", ["rm", "-f", "--", finishedPath]);
                if (gifTarget)
                    Proc.runCommand("quickCapture.cleanupGif", ["rm", "-f", "--", gifTarget]);
                root.targetGifPath = "";
                return;
            }

            if (finishedOk) {
                root.finalizeRecording(finishedPath, gifTarget, prevMode, prevRegion);
                return;
            }

            const failedEarly = wasStarting || root.recordingSeconds < 2;
            const stderrText = (recorderStderr.text || "").trim();
            const lastErrLine = stderrText ? (stderrText.split("\n").filter(l => l.trim()).pop() || "") : root.lastRecorderError;

            // KMS capture can fail on hybrid GPUs or compositors without wlr-screencopy; retry via portal.
            const kmsFailure = exitCode === 54 || /kms|drm/i.test(stderrText);
            if (failedEarly && !wasPortalCapture && prevMode === "screen" && kmsFailure) {
                root.sendNotification(I18n.trFor("quickCapture", "Screen capture failed. Retrying with portal..."), false);
                if (finishedPath)
                    Proc.runCommand("quickCapture.cleanupRecording", ["rm", "-f", "--", finishedPath]);
                if (gifTarget) {
                    Proc.runCommand("quickCapture.cleanupGif", ["rm", "-f", "--", gifTarget]);
                    root.targetGifPath = "";
                }
                root.operationToken += 1;
                root.executeRecordingProcess(prevMode, prevGeom, true);
                return;
            }

            // In auto mode, retry with Flatpak gpu-screen-recorder if native fails on startup
            // (including cases where a 0-byte file was created before exiting)
            if (failedEarly && !wasFlatpak && root.effectiveBackend() === "auto" && root.hasGsrFlatpak) {
                root.sendNotification(I18n.trFor("quickCapture", "GPU encoder failed. Retrying with %1...").arg("gpu-screen-recorder (Flatpak)"), false);
                if (finishedPath)
                    Proc.runCommand("quickCapture.cleanupRecording", ["rm", "-f", "--", finishedPath]);
                if (prevMode === "region") {
                    if (!prevGeom || !root.setRegionFromGeometry(prevGeom)) {
                        root.sendNotification(I18n.trFor("quickCapture", "Invalid region selection geometry."), true);
                        return;
                    }
                }
                root.isFlatpakActive = true;
                root.operationToken += 1;
                root.executeRecordingProcess(prevMode, prevGeom, wasPortalCapture);
                return;
            }

            const errDetail = lastErrLine ? " (" + lastErrLine + ")" : "";
            root.sendNotification(I18n.trFor("quickCapture", "Recording ended with error code %1.").arg(exitCode) + errDetail, true);
            if (finishedPath)
                Proc.runCommand("quickCapture.cleanupRecording", ["rm", "-f", "--", finishedPath]);
            root.targetGifPath = "";
        }
    }

    function startRecording(mode, customGeometry) {
        if (root.isRecording || root.recordingState !== "idle" || recorderProcess.running)
            return;
        const targetMode = mode || "screen";
        if (targetMode === "region" && customGeometry) {
            if (!root.setRegionFromGeometry(customGeometry)) {
                root.sendNotification(I18n.trFor("quickCapture", "Invalid region selection geometry."), true);
                return;
            }
        } else {
            root.clearRegion();
        }
        root.isCancelling = false;
        root.isProcessing = false;
        root.activeProcessingKind = "";
        root.activeProcessingFiles = [];
        root.operationToken += 1;
        const token = root.operationToken;
        probeBinaries(() => {
            if (token !== root.operationToken || root.recordingState !== "idle")
                return;
            const modeChoice = resolveRecorderMode();
            if (!modeChoice) {
                root.sendNotification(I18n.trFor("quickCapture", "%1 is not installed").arg(missingRecorderName()), true);
                return;
            }
            root.isFlatpakActive = modeChoice === "flatpak";

            if (targetMode !== "region") {
                executeRecordingProcess(targetMode, customGeometry || "");
                return;
            }
            if (customGeometry) {
                if (!root.regionGeometry) {
                    root.sendNotification(I18n.trFor("quickCapture", "Invalid region selection geometry."), true);
                    return;
                }
                executeRecordingProcess("region", root.regionGeometry);
                return;
            }
            const geomArgs = [Proc.dmsBin, "screenshot", "-g"];
            if (setting("recordingSkipConfirm"))
                geomArgs.push("--no-confirm");
            const hudScale = setting("regionHudScale");
            if (hudScale && hudScale !== "auto")
                geomArgs.push("--hud", hudScale);
            Proc.runCommand("quickCapture.regionGeometry", geomArgs, (stdout, exitCode) => {
                if (token !== root.operationToken || root.recordingState !== "idle")
                    return;
                if (exitCode !== 0 || !stdout?.trim())
                    return;
                if (!root.setRegionFromGeometry(stdout)) {
                    root.sendNotification(I18n.trFor("quickCapture", "Invalid region selection geometry."), true);
                    return;
                }
                executeRecordingProcess("region", root.regionGeometry);
            });
        });
    }

    function screenSource() {
        const target = setting("recordingScreenTarget");
        if (target === "focused")
            return CompositorService.getFocusedScreen()?.name ?? "";
        return target === "screen" ? "" : target;
    }

    function resolveAudioCodec(format, codec) {
        if (format === "webm")
            return "opus";
        if (format === "flv" && (codec === "opus" || codec === "flac"))
            return "aac";
        return codec;
    }

    function resolveVideoCodec(format, codec) {
        if (codec === "auto")
            return "auto";
        if (format === "webm" && codec !== "vp8" && codec !== "vp9" && codec !== "av1")
            return "auto";
        if (format === "flv" && codec !== "h264")
            return "h264";
        return codec;
    }

    function gsrArgs(activeMode, geom, fps, isGif, usePortal) {
        let source = "screen";
        if (activeMode === "window" || activeMode === "portal" || activeMode === "region" || usePortal === true)
            source = "portal";
        else if (activeMode === "screen")
            source = screenSource() || "screen";

        // DMS may force the Mesa EGL vendor for its own UI; that breaks GSR KMS capture on hybrid GPUs.
        const prefix = root.isFlatpakActive
            ? ["flatpak", "run", "--filesystem=host", "--filesystem=/tmp", "--command=gpu-screen-recorder", "com.dec05eba.gpu_screen_recorder"]
            : ["env", "-u", "__EGL_VENDOR_LIBRARY_FILENAMES", "gpu-screen-recorder"];

        const args = [...prefix, "-w", source, "-fallback-cpu-encoding", "yes"];
        if (source === "portal") {
            args.push("-restore-portal-session", "yes");
            args.push("-portal-session-token-filepath", root.portalTokenFile(root.portalTokenKey(activeMode, source)));
        }
        args.push("-f", fps.toString(), "-o", root.outputPath, "-cursor", setting("recordCursor") ? "yes" : "no");

        const targetFormat = isGif ? "mp4" : root.videoFormat;
        let audioCount = 0;
        if (!isGif) {
            if (root.recordAudio) {
                args.push("-a", root.systemAudioDevice);
                audioCount++;
            }
            if (root.recordMic) {
                args.push("-a", root.micDevice);
                audioCount++;
            }
            if (audioCount > 0)
                args.push("-ac", resolveAudioCodec(targetFormat, setting("audioCodec")));
        }
        root.recordedAudioCount = audioCount;

        args.push("-q", setting("recordingQuality"));
        const codec = resolveVideoCodec(targetFormat, setting("recordingCodec"));
        if (codec !== "auto")
            args.push("-k", codec);
        return args;
    }

    function executeRecordingProcess(activeMode, geom, usePortal) {
        const usesPortal = activeMode === "window" || activeMode === "portal" || activeMode === "region" || usePortal === true;
        const resolvedDir = Paths.expandTilde(String(setting("recordingDirectory")));
        const token = root.operationToken;
        const launch = () => {
            if (token !== root.operationToken || root.recordingState !== "idle")
                return;
            const isGif = root.videoFormat === "gif";
            const baseName = resolvedDir + "/" + Helpers.expandDateTokens("recording_%Y-%m-%d_%H-%M-%S");
            if (isGif) {
                root.targetGifPath = baseName + ".gif";
                root.outputPath = "/tmp/dms_rec_tmp_" + Date.now() + ".mp4";
            } else {
                root.targetGifPath = "";
                root.outputPath = baseName + "." + root.videoFormat;
            }

            const fps = isGif ? Math.min(root.framerate, root.gifFramerate) : root.framerate;
            recorderProcess.command = gsrArgs(activeMode, geom, fps, isGif, usesPortal);
            recorderProcess.running = true;
            root.recordingState = "starting";
            root.activeRecordingMode = activeMode;
            root.portalCaptureActive = usesPortal;
            safetyTimer.interval = usesPortal ? 120000 : 20000;
            safetyTimer.restart();
        };
        Proc.runCommand("quickCapture.mkdirRecording", ["mkdir", "-p", "--", resolvedDir], () => {
            if (token !== root.operationToken || root.recordingState !== "idle")
                return;
            if (usesPortal) {
                Proc.runCommand("quickCapture.mkdirPortalTokens", ["sh", "-c", 'umask 077 && mkdir -p -- "$1" && chmod 700 -- "$1"', "sh", root.portalTokenDirectory()], (out, exitCode) => {
                    if (token !== root.operationToken || root.recordingState !== "idle")
                        return;
                    if (exitCode !== 0) {
                        console.warn("quickCapture: failed to prepare portal token directory (exit " + exitCode + ")");
                        root.sendNotification(I18n.trFor("quickCapture", "Failed to prepare secure portal token directory."), true);
                        return;
                    }
                    launch();
                });
                return;
            }
            launch();
        });
    }

    function pauseRecording() {
        if (!root.isRecording)
            return;
        root.isPaused = !root.isPaused;
        root.recordingState = root.isPaused ? "paused" : "recording";
        const token = root.operationToken;
        const desiredPaused = root.isPaused;
        const desiredState = root.recordingState;
        signalRecorder("USR2", success => {
            if (success || token !== root.operationToken || root.recordingState !== desiredState)
                return;
            root.isPaused = !desiredPaused;
            root.recordingState = root.isPaused ? "paused" : "recording";
        });
    }

    // bwrap doesn't forward signals into the Flatpak sandbox; select the sandboxed recorder by this recording's output path.
    // Native GSR is exec'd directly by env, so its PID is the recorder process itself.
    function signalRecorder(sig, callback) {
        if (!recorderProcess.running) {
            if (callback)
                callback(false);
            return;
        }
        const signalNumbers = {
            INT: 2,
            USR2: 12,
            KILL: 9
        };
        if (typeof sig === "number")
            sig = Object.keys(signalNumbers).find(name => signalNumbers[name] === sig) ?? "";
        else
            sig = String(sig).toUpperCase().replace(/^SIG/, "");
        if (!signalNumbers[sig]) {
            console.warn("quickCapture: unknown recorder signal " + sig);
            if (callback)
                callback(false);
            return;
        }

        const targetOutput = root.outputPath;
        const signalByOutputPath = () => {
            if (!targetOutput) {
                if (callback)
                    callback(false);
                return;
            }
            const escapedPath = Helpers.escapeRegex(targetOutput);
            Proc.runCommand("quickCapture.signalRecorderByPath", ["pkill", "-" + sig, "-f", "--", "^([^ ]*/)?gpu-screen-recorder .*-o " + escapedPath + "([[:space:]]|$)"], (stdout, exitCode) => {
                const success = exitCode === 0;
                if (!success)
                    console.warn("quickCapture: failed to signal recorder via scoped pkill (exit " + exitCode + ")");
                if (callback)
                    callback(success);
            });
        };

        if (root.isFlatpakActive) {
            signalByOutputPath();
            return;
        }
        const pid = Number(recorderProcess.processId);
        if (!Number.isFinite(pid) || pid <= 0) {
            signalByOutputPath();
            return;
        }
        Proc.runCommand("quickCapture.signalNativeRecorder", ["kill", "-" + sig, String(pid)], (stdout, exitCode) => {
            if (exitCode === 0) {
                if (callback)
                    callback(true);
                return;
            }
            signalByOutputPath();
        });
    }

    function stopRecording() {
        if (!root.isRecording && root.recordingState !== "starting")
            return;
        const token = root.operationToken;
        root.recordingState = "stopping";
        safetyTimer.restart();
        signalRecorder("INT", success => {
            if (token !== root.operationToken || root.recordingState !== "stopping")
                return;
            if (!success) {
                if (root.isFlatpakActive && recorderProcess.running) {
                    console.warn("quickCapture: Flatpak pkill failed; falling back to direct process signal");
                    safetyTimer.interval = 5000;
                    safetyTimer.restart();
                    recorderProcess.signal(2);
                } else {
                    safetyTimer.stop();
                    root.recordingState = root.isPaused ? "paused" : "recording";
                }
            }
        });
    }

    function cancelRecording() {
        if (root.recordingState === "idle") {
            root.operationToken += 1;
            return;
        }
        const recorderActive = recorderProcess.running || root.recordingState === "starting" || root.recordingState === "recording" || root.recordingState === "paused" || root.recordingState === "stopping";
        const cancelledFiles = (root.activeProcessingFiles || []).slice();
        const output = root.outputPath;
        const gifTarget = root.targetGifPath;

        root.operationToken += 1;
        const cancelToken = root.operationToken;
        root.activeProcessingKind = "";
        root.activeProcessingFiles = [];
        root.isProcessing = false;
        root.recordingState = "idle";
        root.isRecording = false;
        root.isPaused = false;
        root.activeRecordingMode = "";
        root.portalCaptureActive = false;
        root.clearRegion();

        if (!recorderActive) {
            // Post-processing has no recorder exit event; invalidate callbacks and remove only this operation's files.
            if (cancelledFiles.length > 0)
                Proc.runCommand("quickCapture.cleanupCancelledProcessing", ["rm", "-f", "--", ...cancelledFiles]);
            root.targetGifPath = "";
            return;
        }

        root.isCancelling = true;
        safetyTimer.stop();
        fileCheckTimer.stop();
        root.targetGifPath = "";
        if (gifTarget)
            Proc.runCommand("quickCapture.cleanupGif", ["rm", "-f", "--", gifTarget]);
        signalRecorder("KILL", success => {
            if (!success && cancelToken === root.operationToken && recorderProcess.running)
                recorderProcess.signal(9);
            if (output)
                Proc.runCommand("quickCapture.cleanupRecording", ["rm", "-f", "--", output]);
        });
    }

    function ffmpegAudioEncoder(format, codec) {
        const resolved = resolveAudioCodec(format, codec);
        switch (resolved) {
        case "opus":
            return "libopus";
        case "mp3":
            return "libmp3lame";
        case "flac":
            return "flac";
        default:
            return "aac";
        }
    }

    function mergeAudio(videoPath, callback, token) {
        if (token !== root.operationToken)
            return;
        const tempOut = videoPath + ".audio_merged." + token + "." + root.videoFormat;
        if (!root.beginProcessing(token, "mergeAudio", [videoPath, tempOut]))
            return;
        ToastService.showInfo(I18n.trFor("quickCapture", "Merging audio tracks..."));
        const mergeAudioCodec = ffmpegAudioEncoder(root.videoFormat, setting("audioCodec"));
        const ffmpegArgs = ["ffmpeg", "-y", "-i", videoPath, "-filter_complex", "[0:a:0]anull[a0];[0:a:1]anull[a1];[a0][a1]amix=inputs=2:duration=first:normalize=0[a]", "-map", "0:v", "-map", "[a]", "-c:v", "copy", "-c:a", mergeAudioCodec, "-b:a", "192k", tempOut];

        const finish = () => {
            if (!root.endProcessing(token))
                return;
            callback();
        };
        Proc.runCommand("quickCapture.mergeAudio", ffmpegArgs, (stdout, exitCode) => {
            if (token !== root.operationToken) {
                root.cleanupStaleProcessing("mergeCleanup", [tempOut]);
                return;
            }
            if (exitCode !== 0) {
                console.warn("quickCapture: failed to merge audio tracks (exit " + exitCode + ")");
                root.sendNotification(I18n.trFor("quickCapture", "Failed to merge audio tracks."), true);
                Proc.runCommand("quickCapture.cleanupMerge", ["rm", "-f", "--", tempOut]);
                finish();
                return;
            }
            Proc.runCommand("quickCapture.replaceMerged", ["mv", "-f", "--", tempOut, videoPath], (mvOut, mvCode) => {
                if (token !== root.operationToken) {
                    root.cleanupStaleProcessing("mergeMoveCleanup", [tempOut]);
                    return;
                }
                if (mvCode !== 0)
                    console.warn("quickCapture: failed to replace audio-merged recording (exit " + mvCode + ")");
                finish();
            });
        });
    }

    function preserveUncroppedSource(videoPath, token) {
        if (token !== root.operationToken)
            return;
        const recoveryPath = root.uncroppedRecoveryPath(videoPath);
        const recoveryDir = recoveryPath.slice(0, recoveryPath.lastIndexOf("/")) || "/";
        const recoveryFile = recoveryPath.slice(recoveryPath.lastIndexOf("/") + 1);
        const dotIdx = recoveryFile.lastIndexOf(".");
        const recoveryBase = dotIdx > 0 ? recoveryFile.slice(0, dotIdx) : recoveryFile;
        const recoveryExt = dotIdx > 0 ? recoveryFile.slice(dotIdx) : "";
        root.activeProcessingFiles = (root.activeProcessingFiles || []).concat([recoveryPath]);
        const script = 'umask 077; chmod_failed=0; chmod 600 -- "$1" || chmod_failed=1; mkdir -p -- "$2" || { [ "$chmod_failed" -ne 0 ] && exit 4; exit 2; }; dest="$2/$3$4"; if [ -e "$dest" ]; then i=1; while [ -e "$2/$3_$i$4" ]; do i=$((i + 1)); done; dest="$2/$3_$i$4"; fi; if mv -n -- "$1" "$dest" && [ -e "$dest" ] && [ ! -e "$1" ]; then chmod 600 -- "$dest" || chmod_failed=1; printf "%s" "$dest"; [ "$chmod_failed" -ne 0 ] && exit 3; exit 0; fi; [ "$chmod_failed" -ne 0 ] && exit 4; exit 1';
        Proc.runCommand("quickCapture.recoverUncropped." + token, ["sh", "-c", script, "sh", videoPath, recoveryDir, recoveryBase, recoveryExt], (out, code) => {
            const movedOk = code === 0 || code === 3;
            const chmodFailed = code === 3 || code === 4;
            const reportedDest = String(out || "").replace(/\n$/, "");
            const actualDest = movedOk && reportedDest ? reportedDest : recoveryPath;
            if (token !== root.operationToken) {
                if (movedOk)
                    Proc.runCommand("quickCapture.recoveryCleanup." + token, ["rm", "-f", "--", actualDest]);
                return;
            }
            const savedTo = movedOk ? actualDest : videoPath;
            if (root.endProcessing(token)) {
                root.outputPath = savedTo;
                if (chmodFailed) {
                    console.warn("quickCapture: failed to restrict permissions (chmod 600) on preserved recording " + savedTo);
                    root.sendNotification(I18n.trFor("quickCapture", "Failed to crop region recording. Full recording saved to %1, but permissions could not be restricted (chmod 600 failed).").arg(savedTo), true);
                } else {
                    root.sendNotification(I18n.trFor("quickCapture", "Failed to crop region recording. Full recording saved to %1").arg(savedTo), true);
                }
            }
        });
    }

    function finalizeRecording(videoPath, gifTarget, prevMode, prevRegion) {
        if (!videoPath)
            return;
        const durationSecs = root.recordingSeconds;
        root.recordingSeconds = 0;
        root.targetGifPath = "";
        const token = root.operationToken;

        const finish = path => {
            if (gifTarget !== "")
                root.convertVideoToGif(path, gifTarget, durationSecs, token);
            else
                root.finishSave(path, durationSecs, token);
        };

        if (prevMode !== "region") {
            finish(videoPath);
            return;
        }

        const dotIdx = videoPath.lastIndexOf(".");
        const extension = dotIdx > videoPath.lastIndexOf("/") ? videoPath.slice(dotIdx + 1).toLowerCase() : "mp4";
        const tmpPath = videoPath + ".crop." + token + "." + extension;
        if (!root.beginProcessing(token, "crop", [videoPath, tmpPath, gifTarget]))
            return;
        const failCrop = () => {
            if (token !== root.operationToken)
                return;
            Proc.runCommand("quickCapture.cleanupCrop." + token, ["rm", "-f", "--", tmpPath], () => {
                if (token !== root.operationToken)
                    return;
                root.preserveUncroppedSource(videoPath, token);
            });
        };

        const region = prevRegion;
        if (!region || !region.monitorName || region.monitorW <= 0 || region.monitorH <= 0 || region.width <= 0 || region.height <= 0 || region.scale <= 0) {
            failCrop();
            return;
        }

        Proc.runCommand("quickCapture.probeRegionVideo", ["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height", "-of", "csv=p=0:s=x", videoPath], (probeOut, probeCode) => {
            if (token !== root.operationToken) {
                root.cleanupStaleProcessing("cropProbeCleanup", [tmpPath]);
                return;
            }
            if (probeCode !== 0) {
                failCrop();
                return;
            }
            const sizeMatch = String(probeOut || "").trim().match(/^(\d+)x(\d+)$/);
            if (!sizeMatch) {
                failCrop();
                return;
            }
            const videoW = Number(sizeMatch[1]);
            const videoH = Number(sizeMatch[2]);
            const mapped = root.mapRegionToVideo(region, videoW, videoH);
            if (!mapped) {
                console.warn("quickCapture: portal capture " + videoW + "x" + videoH + " does not match " + region.monitorName + " (" + region.monitorW + "x" + region.monitorH + " scale " + region.scale + " transform " + region.transform + ")");
                failCrop();
                return;
            }
            // Do not reject same-size multi-monitor setups (e.g. dual 1080p) because portal output
            // identity cannot be verified solely from dimensions; rely on the per-monitor restore token.
            if (root.hasAmbiguousMonitorDimensions(region))
                console.warn("quickCapture: multiple monitors match " + videoW + "x" + videoH + "; cannot verify portal captured " + region.monitorName + " from dimensions alone");

            const cropX = Math.round(mapped.x);
            const cropY = Math.round(mapped.y);
            let cropW = root.evenCropDimension(mapped.width);
            let cropH = root.evenCropDimension(mapped.height);
            if (cropX < 0 || cropY < 0 || cropX >= videoW || cropY >= videoH) {
                failCrop();
                return;
            }
            if (cropW > videoW - cropX)
                cropW = root.evenCropDimension(videoW - cropX);
            if (cropH > videoH - cropY)
                cropH = root.evenCropDimension(videoH - cropY);
            if (cropW < 2 || cropH < 2 || cropX + cropW > videoW || cropY + cropH > videoH) {
                failCrop();
                return;
            }

            const codecArgs = extension === "webm"
                ? ["-c:v", "libvpx-vp9", "-b:v", "0", "-crf", "30", "-deadline", "realtime", "-cpu-used", "8", "-c:a", "copy"]
                : ["-c:v", "libx264", "-preset", "ultrafast", "-crf", "18", "-c:a", "copy"];
            const cropFilter = `crop=${cropW}:${cropH}:${cropX}:${cropY}`;
            Proc.runCommand("quickCapture.cropRegion", ["ffmpeg", "-y", "-i", videoPath, "-map", "0:v:0", "-map", "0:a?", "-vf", cropFilter, ...codecArgs, tmpPath], (cropOut, cropCode) => {
                if (token !== root.operationToken) {
                    root.cleanupStaleProcessing("cropCleanup", [tmpPath]);
                    return;
                }
                if (cropCode !== 0) {
                    failCrop();
                    return;
                }
                Proc.runCommand("quickCapture.replaceCropped", ["mv", "-f", "--", tmpPath, videoPath], (mvOut, mvCode) => {
                    if (token !== root.operationToken) {
                        root.cleanupStaleProcessing("cropMoveCleanup", [tmpPath]);
                        return;
                    }
                    if (mvCode !== 0) {
                        failCrop();
                        return;
                    }
                    if (!root.endProcessing(token))
                        return;
                    finish(videoPath);
                });
            });
        });
    }

    function convertVideoToGif(videoPath, gifTarget, durationSecs, token) {
        if (token !== root.operationToken)
            return;
        if (!root.beginProcessing(token, "gif", [videoPath, gifTarget]))
            return;
        ToastService.showInfo(I18n.trFor("quickCapture", "Converting recording to GIF..."));
        const gifFilter = `fps=${root.gifFramerate},split[s0][s1];[s0]palettegen=stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=5`;
        Proc.runCommand("quickCapture.convertGif", ["ffmpeg", "-y", "-i", videoPath, "-vf", gifFilter, gifTarget], (convOut, convCode) => {
            if (token !== root.operationToken) {
                root.cleanupStaleProcessing("gifCleanup", [gifTarget]);
                return;
            }
            Proc.runCommand("quickCapture.cleanupGifSource", ["rm", "-f", "--", videoPath], () => {
                if (token !== root.operationToken) {
                    root.cleanupStaleProcessing("gifCleanupAfter", [gifTarget]);
                    return;
                }
                if (!root.endProcessing(token))
                    return;
                if (convCode !== 0) {
                    root.sendNotification(I18n.trFor("quickCapture", "Failed to convert recording to GIF."), true);
                    return;
                }
                root.extractThumbnailAndNotify(gifTarget, durationSecs, token);
            });
        });
    }

    function finishSave(videoPath, durationSecs, token) {
        if (token !== root.operationToken)
            return;
        if (root.recordedAudioCount > 1) {
            root.mergeAudio(videoPath, () => {
                if (token !== root.operationToken)
                    return;
                root.recordedAudioCount = 1;
                root.extractThumbnailAndNotify(videoPath, durationSecs, token);
            }, token);
            return;
        }
        root.extractThumbnailAndNotify(videoPath, durationSecs, token);
    }

    function extractThumbnailAndNotify(targetPath, durationSecs, token) {
        const notifyToken = token !== undefined ? token : root.operationToken;
        if (notifyToken !== root.operationToken)
            return;
        const thumbPath = "/tmp/dms_recording_thumb_" + Date.now() + ".png";
        const ffmpegArgs = ["ffmpeg", "-y"];
        if (durationSecs >= 1)
            ffmpegArgs.push("-ss", "00:00:01");
        ffmpegArgs.push("-i", targetPath, "-vf", "crop='min(iw,ih)':'min(iw,ih)',scale='min(256,iw)':'min(256,ih)'", "-vframes", "1", thumbPath);
        Proc.runCommand("quickCapture.thumbnail", ffmpegArgs, (stdout, exitCode) => {
            if (notifyToken !== root.operationToken)
                return;
            const icon = exitCode === 0 ? thumbPath : "video-x-generic";
            const filename = targetPath.split("/").pop();
            root.sendNotification(I18n.trFor("quickCapture", "Saved %1 (%2)").arg(filename).arg(formatDuration(durationSecs)), false, icon, targetPath);
        });
    }

    function sendNotification(message, isError, iconPath, videoPath) {
        const mode = setting("postNotification");
        if (!message)
            return;
        if (mode === "none")
            return;
        if (isError) {
            ToastService.showError(message);
        } else if (mode === "toast" || mode === "both") {
            ToastService.showInfo(message);
        }
        if (mode !== "notification" && mode !== "both" && !isError)
            return;

        const title = isError ? I18n.trFor("quickCapture", "Screen Recording Error") : I18n.trFor("quickCapture", "Screen Recording Saved");
        const icon = iconPath || (isError ? "error" : "video-x-generic");
        const args = [Proc.dmsBin, "notify", "--app", "Quick Capture", "--icon", icon];
        if (!isError && videoPath)
            args.push("--file", videoPath);
        args.push("--timeout", "5000", title, message);
        Proc.runCommand("quickCapture.recordingNotify", args);
    }

    function parseAudioDevices(stdout) {
        const inputs = [
            {
                label: I18n.trFor("quickCapture", "Default Microphone"),
                value: "default_input"
            }
        ];
        const outputs = [
            {
                label: I18n.trFor("quickCapture", "Default Output"),
                value: "default_output"
            }
        ];
        for (const rawLine of (stdout || "").trim().split("\n")) {
            const parts = rawLine.trim().split("|");
            if (parts.length < 2)
                continue;
            const name = parts[0];
            const isOutput = name.includes(".monitor") || name.includes("output") || name === "default_output";
            if (name === "default_output" || name === "default_input")
                continue;
            (isOutput ? outputs : inputs).push({
                label: parts[1],
                value: name
            });
        }
        root.audioInputsList = inputs;
        root.audioOutputsList = outputs;
    }

    function refreshAudioDevices() {
        const queryFlatpak = () => {
            Proc.runCommand("quickCapture.listAudioDevicesFlatpak", ["flatpak", "run", "--command=gpu-screen-recorder", "com.dec05eba.gpu_screen_recorder", "--list-audio-devices"], (fpOut, fpExit) => {
                if (fpExit === 0 && fpOut?.trim()) {
                    parseAudioDevices(fpOut);
                    return;
                }
                Proc.runCommand("quickCapture.listAudioDevicesPactl", ["sh", "-c", "pactl list sources 2>/dev/null | awk '/Name: /{name=$2} /Description: /{desc=substr($0, index($0,$2)); print name \"|\" desc}'"], (pactlOut, pactlExit) => {
                    parseAudioDevices(pactlExit === 0 ? pactlOut : "");
                });
            });
        };

        Proc.runCommand("quickCapture.listAudioDevices", ["gpu-screen-recorder", "--list-audio-devices"], (stdout, exitCode) => {
            if (exitCode === 0 && stdout?.trim()) {
                parseAudioDevices(stdout);
                return;
            }
            queryFlatpak();
        });
    }
}
