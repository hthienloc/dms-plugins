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

    readonly property bool enableIntroSequence: root.pluginData?.enableIntroSequence ?? true
    readonly property bool enableBackgroundVideo: root.pluginData?.enableBackgroundVideo ?? true
    readonly property bool matchShellPalette: root.pluginData?.matchShellPalette ?? true
    readonly property bool showKeyHints: root.pluginData?.showKeyHints ?? true
    readonly property bool showShortcutBadges: root.pluginData?.showShortcutBadges ?? true

    function clearPendingAction() {
        root.pendingAction = "";
        pendingActionTimer.stop();
    }

    function openMenu() {
        const focused = CompositorService.getFocusedScreen() ?? (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null);
        if (!focused)
            return "no-screen";
        root.clearPendingAction();
        root.targetScreen = focused;
        if (root.overlayVisible && overlayLoader.item) {
            overlayLoader.item.cancelDismiss();
            return "opened";
        }
        root.overlayVisible = true;
        return "opened";
    }

    function closeMenu() {
        root.clearPendingAction();
        if (!root.overlayVisible)
            return "closed";
        if (overlayLoader.item) {
            overlayLoader.item.dismiss();
        } else {
            root.overlayVisible = false;
        }
        return "closed";
    }

    function toggleMenu() {
        if (root.overlayVisible && !overlayLoader.item?.closing)
            return root.closeMenu();
        return root.openMenu();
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

    Timer {
        id: pendingActionTimer
        interval: 0
        repeat: false
        onTriggered: {
            const action = root.pendingAction;
            root.pendingAction = "";
            if (action)
                root.executeAction(action);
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
            showKeyHints: root.showKeyHints
            showShortcutBadges: root.showShortcutBadges
            onActionTriggered: action => {
                root.pendingAction = action;
                root.overlayVisible = false;
                pendingActionTimer.restart();
            }
            onCloseRequested: {
                root.clearPendingAction();
                root.overlayVisible = false;
            }
        }
    }
}
