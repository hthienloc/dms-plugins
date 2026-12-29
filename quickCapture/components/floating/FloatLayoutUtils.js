.pragma library

function screenEdgeInset(screen, side, ShellLayout, SettingsData, Theme) {
    if (!screen)
        return 0;
    let inset = 0;
    if (typeof ShellLayout !== "undefined" && ShellLayout && typeof ShellLayout.edge === "function") {
        void ShellLayout.layouts;
        const band = ShellLayout.edge(screen, side);
        if (band)
            inset = Math.max(band.reservation ?? 0, band.island ? (band.islandThickness ?? 0) : 0);
    } else {
        const posMap = {
            "top": 0,
            "bottom": 1,
            "left": 2,
            "right": 3
        };
        const pos = posMap[side];
        const bars = SettingsData.barConfigs || [];
        const hasBar = bars.some(b => (b.enabled ?? true) && (b.visible ?? true) && !b.autoHide && (b.position ?? 0) === pos);
        if (hasBar)
            inset = Theme.barHeight + Theme.spacingS;
    }
    if (typeof SettingsData.dockReservationForEdge === "function")
        inset = Math.max(inset, SettingsData.dockReservationForEdge(screen, side));
    return inset;
}
