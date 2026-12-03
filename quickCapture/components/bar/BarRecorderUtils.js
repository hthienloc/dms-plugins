.pragma library

function recordingTargetIcon(recorder) {
    switch (recorder?.activeRecordingMode) {
    case "region":
        return "crop_square";
    case "portal":
        return "window";
    default:
        return "fullscreen";
    }
}

function recordingTargetText(recorder, pluginData, Defaults, Quickshell, CompositorService, I18n) {
    if (!recorder)
        return "";
    if (recorder.activeRecordingMode === "region")
        return recorder.regionW > 0 ? recorder.regionW + " × " + recorder.regionH : I18n.trFor("quickCapture", "Region");
    if (recorder.activeRecordingMode === "portal")
        return I18n.trFor("quickCapture", "Window");
    const target = Defaults.get(pluginData, "recordingScreenTarget");
    let scr = Quickshell.screens.find(function(s) { return s.name === target; }) ?? null;
    if (!scr)
        scr = CompositorService.getFocusedScreen() ?? Quickshell.screens[0] ?? null;
    if (!scr)
        return I18n.trFor("quickCapture", "Fullscreen");
    return scr.name + " (" + scr.width + " × " + scr.height + ")";
}

function recordingFormatText(recorder) {
    if (!recorder)
        return "";
    const fmt = (recorder.videoFormat || "mp4").toUpperCase();
    const fps = fmt === "GIF" ? (recorder.gifFramerate || 15) : (recorder.framerate || 60);
    return fmt + " · " + fps + " FPS";
}
