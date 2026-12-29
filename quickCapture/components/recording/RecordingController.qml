import QtQuick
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
    property int regionX: 0
    property int regionY: 0
    property int regionW: 0
    property int regionH: 0
    property string regionGeometry: ""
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

    function setRegionFromGeometry(geomStr) {
        const trimmed = (geomStr || "").trim();
        let m = trimmed.match(/^(\d+)x(\d+)\+(-?\d+)\+(-?\d+)/);
        if (m) {
            setRegion(parseInt(m[3], 10) || 0, parseInt(m[4], 10) || 0, parseInt(m[1], 10) || 0, parseInt(m[2], 10) || 0);
            return;
        }
        m = trimmed.match(/^(-?\d+),(-?\d+)\s+(\d+)x(\d+)/);
        if (m)
            setRegion(parseInt(m[1], 10) || 0, parseInt(m[2], 10) || 0, parseInt(m[3], 10) || 0, parseInt(m[4], 10) || 0);
    }

    function clearRegion() {
        setRegion(0, 0, 0, 0);
        root.regionGeometry = "";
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
            Proc.runCommand("quickCapture.checkRecordingFile", ["sh", "-c", 'test -f "$1"', "_", root.outputPath], (stdout, exitCode) => {
                if (exitCode !== 0 || root.recordingState !== "starting")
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

            const wasStarting = root.recordingState === "starting";
            const wasCancelling = root.isCancelling;
            const wasFlatpak = root.isFlatpakActive;
            const wasPortalCapture = root.portalCaptureActive;
            const finishedPath = root.outputPath;
            const gifTarget = root.targetGifPath;
            const prevMode = root.activeRecordingMode;
            const prevGeom = root.regionGeometry;
            const finishedOk = exitCode === 0 || exitCode === 130;

            root.isRecording = false;
            root.isPaused = false;
            root.recordingState = (gifTarget && !wasCancelling && finishedOk) ? "processing" : "idle";
            root.isProcessing = root.recordingState === "processing";
            root.isCancelling = false;
            root.activeRecordingMode = "";
            root.portalCaptureActive = false;
            root.clearRegion();

            // User cancelled recording or portal/window selection dialog (GSR exit code 60)
            const isPortalMode = wasPortalCapture || prevMode === "portal" || prevMode === "window";
            if (wasCancelling || (isPortalMode && exitCode === 60)) {
                if (finishedPath)
                    Proc.runCommand("quickCapture.cleanupRecording", ["rm", "-f", "--", finishedPath]);
                if (gifTarget)
                    Proc.runCommand("quickCapture.cleanupGif", ["rm", "-f", "--", gifTarget]);
                root.targetGifPath = "";
                return;
            }

            if (finishedOk) {
                root.finalizeRecording(finishedPath, gifTarget, prevMode, prevGeom);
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
                root.executeRecordingProcess(prevMode, prevGeom, true);
                return;
            }

            // In auto mode, retry with Flatpak gpu-screen-recorder if native fails on startup
            // (including cases where a 0-byte file was created before exiting)
            if (failedEarly && !wasFlatpak && root.effectiveBackend() === "auto" && root.hasGsrFlatpak) {
                root.sendNotification(I18n.trFor("quickCapture", "GPU encoder failed. Retrying with %1...").arg("gpu-screen-recorder (Flatpak)"), false);
                if (finishedPath)
                    Proc.runCommand("quickCapture.cleanupRecording", ["rm", "-f", "--", finishedPath]);
                if (prevMode === "region" && prevGeom)
                    root.setRegionFromGeometry(prevGeom);
                root.isFlatpakActive = true;
                root.executeRecordingProcess(prevMode, prevGeom);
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
        if (root.isRecording || root.recordingState !== "idle")
            return;
        probeBinaries(() => {
            const modeChoice = resolveRecorderMode();
            if (!modeChoice) {
                root.sendNotification(I18n.trFor("quickCapture", "%1 is not installed").arg(missingRecorderName()), true);
                return;
            }
            root.isFlatpakActive = modeChoice === "flatpak";
            const targetMode = mode || "screen";

            if (targetMode !== "region") {
                executeRecordingProcess(targetMode, customGeometry || "");
                return;
            }
            if (customGeometry) {
                setRegionFromGeometry(customGeometry);
                executeRecordingProcess("region", root.regionGeometry || customGeometry);
                return;
            }
            const geomArgs = [Proc.dmsBin, "screenshot", "-g"];
            if (setting("recordingSkipConfirm"))
                geomArgs.push("--no-confirm");
            const hudScale = setting("regionHudScale");
            if (hudScale && hudScale !== "auto")
                geomArgs.push("--hud", hudScale);
            Proc.runCommand("quickCapture.regionGeometry", geomArgs, (stdout, exitCode) => {
                if (exitCode !== 0 || !stdout?.trim())
                    return;
                setRegionFromGeometry(stdout);
                if (root.regionGeometry)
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
        if (source === "portal")
            args.push("-restore-portal-session", "yes");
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
        Proc.runCommand("quickCapture.mkdirRecording", ["mkdir", "-p", resolvedDir], () => {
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
        });
    }

    function pauseRecording() {
        if (!root.isRecording)
            return;
        root.isPaused = !root.isPaused;
        root.recordingState = root.isPaused ? "paused" : "recording";
        signalRecorder("USR2", success => {
            if (!root.isRecording)
                return;
            if (!success) {
                root.isPaused = !root.isPaused;
                root.recordingState = root.isPaused ? "paused" : "recording";
            }
        });
    }

    // Process.signal expects numeric signal IDs, while pkill uses names such as INT/USR2/KILL.
    // bwrap doesn't forward signals into the Flatpak sandbox, so target the sandboxed recorder directly.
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
        const sigNum = signalNumbers[sig];
        if (!sigNum) {
            console.warn("quickCapture: unknown recorder signal " + sig);
            if (callback)
                callback(false);
            return;
        }
        if (!root.isFlatpakActive) {
            // pkill matches the 15-character /proc/<pid>/comm name and reaches native child processes.
            // Only use Process.signal if pkill cannot deliver the signal, so pause (USR2) is not toggled twice.
            Proc.runCommand("quickCapture.signalNativeRecorder", ["pkill", "-" + sig, "gpu-screen-reco"], (stdout, exitCode) => {
                if (exitCode !== 0 && recorderProcess.running)
                    recorderProcess.signal(sigNum);
                if (callback)
                    callback(true);
            });
            return;
        }
        const escapedPath = Helpers.escapeRegex(root.outputPath);
        Proc.runCommand("quickCapture.signalFlatpakRecorder", ["pkill", "-" + sig, "-f", "--", "^gpu-screen-recorder .*-o " + escapedPath + "(\\s|$)"], (stdout, exitCode) => {
            const success = exitCode === 0;
            if (!success) {
                console.warn("quickCapture: failed to signal Flatpak recorder via pkill (exit " + exitCode + ")");
            }
            if (callback) {
                callback(success);
            }
        });
    }

    function stopRecording() {
        if (!root.isRecording && root.recordingState !== "starting")
            return;
        root.recordingState = "stopping";
        safetyTimer.restart();
        signalRecorder("INT", success => {
            if (root.recordingState !== "stopping")
                return;
            if (!success) {
                safetyTimer.stop();
                if (root.isFlatpakActive && recorderProcess.running) {
                    console.warn("quickCapture: Flatpak pkill failed; falling back to direct process signal");
                    recorderProcess.signal(2);
                } else {
                    root.recordingState = root.isPaused ? "paused" : "recording";
                }
            }
        });
    }

    function cancelRecording() {
        if (root.recordingState === "idle")
            return;
        root.isCancelling = true;
        safetyTimer.stop();
        fileCheckTimer.stop();
        root.recordingState = "idle";
        root.isRecording = false;
        root.isPaused = false;
        root.isProcessing = false;
        root.activeRecordingMode = "";
        root.portalCaptureActive = false;
        root.clearRegion();
        if (root.targetGifPath) {
            Proc.runCommand("quickCapture.cleanupGif", ["rm", "-f", "--", root.targetGifPath]);
            root.targetGifPath = "";
        }
        signalRecorder("KILL", success => {
            if (!success && root.isFlatpakActive && recorderProcess.running) {
                recorderProcess.signal(9);
            }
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

    function mergeAudio(videoPath, callback) {
        root.isProcessing = true;
        root.recordingState = "processing";
        ToastService.showInfo(I18n.trFor("quickCapture", "Merging audio tracks..."));
        const tempOut = videoPath + ".audio_merged." + root.videoFormat;
        const mergeAudioCodec = ffmpegAudioEncoder(root.videoFormat, setting("audioCodec"));
        const ffmpegArgs = ["ffmpeg", "-y", "-i", videoPath, "-filter_complex", "[0:a:0]anull[a0];[0:a:1]anull[a1];[a0][a1]amix=inputs=2:duration=first:normalize=0[a]", "-map", "0:v", "-map", "[a]", "-c:v", "copy", "-c:a", mergeAudioCodec, "-b:a", "192k", tempOut];

        const finish = () => {
            root.isProcessing = false;
            root.recordingState = "idle";
            callback();
        };
        Proc.runCommand("quickCapture.mergeAudio", ffmpegArgs, (stdout, exitCode) => {
            if (exitCode !== 0) {
                console.warn("quickCapture: failed to merge audio tracks (exit " + exitCode + ")");
                root.sendNotification(I18n.trFor("quickCapture", "Failed to merge audio tracks."), true);
                Proc.runCommand("quickCapture.cleanupMerge", ["rm", "-f", "--", tempOut]);
                finish();
                return;
            }
            Proc.runCommand("quickCapture.replaceMerged", ["mv", "-f", "--", tempOut, videoPath], finish);
        });
    }

    function finalizeRecording(videoPath, gifTarget, prevMode, prevGeom) {
        if (!videoPath)
            return;
        const durationSecs = root.recordingSeconds;
        root.recordingSeconds = 0;
        root.targetGifPath = "";

        const finish = path => {
            if (gifTarget !== "")
                root.convertVideoToGif(path, gifTarget, durationSecs);
            else
                root.finishSave(path, durationSecs);
        };

        // Region capture uses the portal, which records the full monitor; crop back to the selected region.
        if (prevMode === "region" && prevGeom) {
            const [whStr, cxStr, cyStr] = prevGeom.split("+");
            if (whStr && cxStr !== undefined && cyStr !== undefined) {
                const [cwStr, chStr] = whStr.split("x");
                const regionW = parseInt(cwStr, 10);
                const regionH = parseInt(chStr, 10);
                const regionX = parseInt(cxStr, 10);
                const regionY = parseInt(cyStr, 10);
                if (![regionW, regionH, regionX, regionY].some(v => isNaN(v)) && regionW > 0 && regionH > 0) {
                    const cw = Math.max(2, Math.floor(regionW / 2) * 2);
                    const ch = Math.max(2, Math.floor(regionH / 2) * 2);
                    const dotIdx = videoPath.lastIndexOf(".");
                    const extension = dotIdx > videoPath.lastIndexOf("/") ? videoPath.slice(dotIdx + 1).toLowerCase() : "mp4";
                    const tmpPath = videoPath + ".crop." + extension;
                    const codecArgs = extension === "webm"
                        ? ["-c:v", "libvpx-vp9", "-b:v", "0", "-crf", "30", "-deadline", "realtime", "-cpu-used", "8", "-c:a", "copy"]
                        : ["-c:v", "libx264", "-preset", "ultrafast", "-crf", "18", "-c:a", "copy"];
                    const cropFilter = `crop=${cw}:${ch}:${regionX}:${regionY}`;
                    root.isProcessing = true;
                    root.recordingState = "processing";

                    const failCrop = () => {
                        const cleanupArgs = ["rm", "-f", "--", tmpPath, videoPath];
                        if (gifTarget !== "")
                            cleanupArgs.push(gifTarget);
                        Proc.runCommand("quickCapture.cleanupCrop", cleanupArgs);
                        root.isProcessing = false;
                        root.recordingState = "idle";
                        root.sendNotification(I18n.trFor("quickCapture", "Failed to crop region recording."), true);
                    };

                    Proc.runCommand("quickCapture.cropRegion", ["ffmpeg", "-y", "-i", videoPath, "-vf", cropFilter, ...codecArgs, tmpPath], (cropOut, cropCode) => {
                        if (cropCode !== 0) {
                            failCrop();
                            return;
                        }
                        Proc.runCommand("quickCapture.replaceCropped", ["mv", "-f", "--", tmpPath, videoPath], (mvOut, mvCode) => {
                            if (mvCode !== 0) {
                                failCrop();
                                return;
                            }
                            root.isProcessing = false;
                            root.recordingState = "idle";
                            finish(videoPath);
                        });
                    });
                    return;
                }
            }
        }
        finish(videoPath);
    }

    function convertVideoToGif(videoPath, gifTarget, durationSecs) {
        root.isProcessing = true;
        root.recordingState = "processing";
        ToastService.showInfo(I18n.trFor("quickCapture", "Converting recording to GIF..."));
        const gifFilter = `fps=${root.gifFramerate},split[s0][s1];[s0]palettegen=stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=5`;
        Proc.runCommand("quickCapture.convertGif", ["ffmpeg", "-y", "-i", videoPath, "-vf", gifFilter, gifTarget], (convOut, convCode) => {
            Proc.runCommand("quickCapture.cleanupGifSource", ["rm", "-f", "--", videoPath]);
            root.isProcessing = false;
            root.recordingState = "idle";
            if (convCode !== 0) {
                root.sendNotification(I18n.trFor("quickCapture", "Failed to convert recording to GIF."), true);
                return;
            }
            root.extractThumbnailAndNotify(gifTarget, durationSecs);
        });
    }

    function finishSave(videoPath, durationSecs) {
        if (root.recordedAudioCount > 1) {
            root.mergeAudio(videoPath, () => {
                root.recordedAudioCount = 1;
                root.extractThumbnailAndNotify(videoPath, durationSecs);
            });
            return;
        }
        root.extractThumbnailAndNotify(videoPath, durationSecs);
    }

    function extractThumbnailAndNotify(targetPath, durationSecs) {
        const thumbPath = "/tmp/dms_recording_thumb_" + Date.now() + ".png";
        const ffmpegArgs = ["ffmpeg", "-y"];
        if (durationSecs >= 1)
            ffmpegArgs.push("-ss", "00:00:01");
        ffmpegArgs.push("-i", targetPath, "-vf", "crop='min(iw,ih)':'min(iw,ih)',scale='min(256,iw)':'min(256,ih)'", "-vframes", "1", thumbPath);
        Proc.runCommand("quickCapture.thumbnail", ffmpegArgs, (stdout, exitCode) => {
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
