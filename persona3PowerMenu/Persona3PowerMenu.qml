pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Services
import qs.Modules.Plugins

PluginComponent {
    id: root

    pluginId: "persona3PowerMenu"
    pluginService: PluginService

    property bool overlayVisible: false
    property var targetScreen: null
    property string pendingAction: ""
    property int _pendingActionSeq: 0

    readonly property bool enableIntroSequence: root.pluginData?.enableIntroSequence ?? true
    readonly property bool enableBackgroundVideo: root.pluginData?.enableBackgroundVideo ?? true
    readonly property bool matchShellPalette: root.pluginData?.matchShellPalette ?? true
    readonly property bool transparentWater: root.pluginData?.transparentWater ?? true
    readonly property bool showKeyHints: root.pluginData?.showKeyHints ?? true
    readonly property bool showShortcutBadges: root.pluginData?.showShortcutBadges ?? true
    readonly property bool showUptime: root.pluginData?.showUptime ?? true

    function clearPendingAction() {
        root.pendingAction = "";
        root._pendingActionSeq++;
    }

    function openMenu() {
        const focused = CompositorService.getFocusedScreen() ?? (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null);
        if (!focused)
            return "no-screen";
        root.clearPendingAction();
        root.targetScreen = focused;
        root.overlayVisible = true;
        return "opened";
    }

    function closeMenu() {
        root.clearPendingAction();
        root.overlayVisible = false;
        return "closed";
    }

    function toggleMenu() {
        return root.overlayVisible ? root.closeMenu() : root.openMenu();
    }

    function executeAction(action) {
        if (!action)
            return;
        if (action === "lock") {
            IdleService.interactiveLockRequested();
            return;
        }
        if (action === "switchuser") {
            if (typeof PopoutService !== "undefined" && PopoutService.openSwitchUser) {
                PopoutService.openSwitchUser();
            }
            return;
        }
        SessionService.executePowerAction(action);
    }

    IpcHandler {
        target: "persona3PowerMenu"

        function open(): string {
            return root.openMenu();
        }

        function close(): string {
            return root.closeMenu();
        }

        function toggle(): string {
            return root.toggleMenu();
        }
    }

    LazyLoader {
        id: overlayLoader
        active: root.overlayVisible

        Persona3PowerOverlay {
            screen: root.targetScreen
            enableIntroSequence: root.enableIntroSequence
            enableBackgroundVideo: root.enableBackgroundVideo
            matchShellPalette: root.matchShellPalette
            transparentWater: root.transparentWater
            showKeyHints: root.showKeyHints
            showShortcutBadges: root.showShortcutBadges
            showUptime: root.showUptime
            onActionTriggered: action => {
                root.pendingAction = action;
                const seq = ++root._pendingActionSeq;
                root.overlayVisible = false;
                Qt.callLater(() => {
                    if (root._pendingActionSeq !== seq)
                        return;
                    const pending = root.pendingAction;
                    root.pendingAction = "";
                    if (pending)
                        root.executeAction(pending);
                });
            }
            onCloseRequested: {
                root.clearPendingAction();
                root.overlayVisible = false;
            }
        }
    }
}
