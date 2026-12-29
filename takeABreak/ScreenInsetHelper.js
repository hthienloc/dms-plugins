.pragma library

function getOffset(edge, screen, settingsData, theme) {
    if (!settingsData || !screen)
        return 0;
    let offset = 0;

    if (settingsData.barConfigs) {
        settingsData.barConfigs.forEach(cfg => {
            if (!cfg.enabled || !cfg.visible)
                return;

            const onThisScreen = (!cfg.screenPreferences || cfg.screenPreferences.includes("all"))
                ? true
                : cfg.screenPreferences.includes(screen.name);
            if (!onThisScreen)
                return;

            // Position: 0=Top, 1=Bottom, 2=Left, 3=Right
            const edgeMatch = (edge === "top" && cfg.position === 0)
                || (edge === "bottom" && cfg.position === 1)
                || (edge === "left" && cfg.position === 2)
                || (edge === "right" && cfg.position === 3);

            if (edgeMatch) {
                const innerPadding = cfg.innerPadding ?? 4;
                const spacing = cfg.spacing ?? 4;
                const bottomGap = (theme && theme.isConnectedEffect) ? 0 : (cfg.bottomGap ?? 0);
                let thickness = 0;
                if (settingsData.frameEnabled) {
                    thickness = settingsData.frameBarSize;
                } else {
                    const widgetThickness = Math.max(20, 26 + innerPadding * 0.6);
                    const barHeight = theme ? theme.barHeight : 48;
                    const effectiveBarThickness = Math.max(widgetThickness + innerPadding + 4, barHeight - 4 - (8 - innerPadding));
                    thickness = effectiveBarThickness + spacing + bottomGap;
                }
                offset = Math.max(offset, thickness);
            }
        });
    }

    if (settingsData.dockEnabled && settingsData.dockPosition !== undefined && screen.name !== undefined) {
        // Dock Position: 0=Top, 1=Bottom, 2=Left, 3=Right
        const edgeMatch = (edge === "top" && settingsData.dockPosition === 0)
            || (edge === "bottom" && settingsData.dockPosition === 1)
            || (edge === "left" && settingsData.dockPosition === 2)
            || (edge === "right" && settingsData.dockPosition === 3);

        if (edgeMatch) {
            const iconSize = settingsData.dockIconSize ?? 40;
            const spacing = settingsData.dockSpacing ?? 4;
            const borderThickness = settingsData.dockBorderEnabled ? (settingsData.dockBorderThickness ?? 1) : 0;
            const bodyThickness = iconSize + spacing * 2 + borderThickness * 2;
            const reserveOffset = settingsData.dockBottomGap ?? 0;
            const effectiveMargin = (theme && theme.isConnectedEffect) ? 0 : (settingsData.dockMargin ?? 0);
            const dockThickness = bodyThickness + reserveOffset + effectiveMargin + 8;
            offset = Math.max(offset, dockThickness);
        }
    }

    return offset;
}
