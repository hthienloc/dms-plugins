pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services
import qs.DCommon.Widgets

PanelWindow {
    id: win

    property bool enableIntroSequence: true
    property bool enableBackgroundVideo: true
    property bool matchShellPalette: true
    property bool showKeyHints: true
    property bool showShortcutBadges: true

    signal actionTriggered(string action)
    signal closeRequested()

    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "dms:persona3-power-menu"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    property int stage: 0
    property bool closing: false
    property bool part3Ready: false
    property int selectedIndex: -1
    property string armedAction: ""
    property var visibleActions: []

    function refreshActions() {
        const configured = SettingsData.powerMenuActions || ["reboot", "logout", "poweroff", "lock", "suspend", "restart"];
        const supported = configured.filter(action => SessionService.isPowerActionSupported(action));
        const extra = SessionService.extraPowerActions || [];
        win.visibleActions = supported.concat(extra);
        win.armedAction = "";

        const defaultAction = SettingsData.powerMenuDefaultAction || "logout";
        const idx = win.visibleActions.indexOf(defaultAction);
        win.selectedIndex = idx >= 0 ? idx : 0;
    }

    function getActionData(action) {
        return SessionService.getPowerActionData(action);
    }

    function getActionAtIndex(index) {
        if (index < 0 || index >= win.visibleActions.length)
            return "";
        return win.visibleActions[index];
    }

    function actionNeedsConfirm(action) {
        return action === "reboot"
            || action === "softreboot"
            || action === "firmwaresetup"
            || action.startsWith("bootnext:")
            || action === "logout"
            || action === "poweroff";
    }

    function handleActionPress(action) {
        if (win.closing || !action)
            return;
        if (!win.actionNeedsConfirm(action) || win.armedAction === action) {
            win.triggerAction(action);
            return;
        }
        win.armedAction = action;
    }

    function triggerAction(action) {
        if (win.closing || !action)
            return;
        win.armedAction = "";
        stopMedia();
        win.actionTriggered(action);
    }

    function stopMedia() {
        frameTimer.stop();
        part3PrewarmTimer.stop();
        part2Video.stop();
        part3Video.stop();
    }

    function dismiss() {
        if (win.closing)
            return;
        win.armedAction = "";
        win.closing = true;
        hideAnimation.start();
    }

    function cancelDismiss() {
        if (!win.closing)
            return;
        hideAnimation.stop();
        win.closing = false;
        overlay.opacity = 1;
        focusScope.forceActiveFocus();
    }

    function prewarmVideo(video) {
        video.play();
        video.pause();
        video.seek(0);
    }

    function advanceFromIntro() {
        if (win.enableBackgroundVideo) {
            win.stage = 1;
            part2Video.visible = true;
            part2Video.play();
            part3PrewarmTimer.restart();
        } else {
            pngSequence.visible = false;
            win.stage = 2;
        }
    }

    function advanceToLoopVideo() {
        if (win.stage >= 2)
            return;
        part3PrewarmTimer.stop();
        if (win.enableBackgroundVideo) {
            win.part3Ready = true;
            part3Video.visible = true;
            part3Video.play();
        }
        win.stage = 2;
    }

    Timer {
        id: part3PrewarmTimer
        interval: 500
        repeat: false
        onTriggered: {
            if (!win.closing && win.enableBackgroundVideo && win.stage === 1) {
                win.part3Ready = true;
                win.prewarmVideo(part3Video);
            }
        }
    }

    function beginStageFlow() {
        win.stage = 0;
        win.part3Ready = false;
        if (win.enableBackgroundVideo) {
            // Only pre-warm part2Video up front; part3Video warms 500ms later to avoid open stutter
            win.prewarmVideo(part2Video);
        }
        if (win.enableIntroSequence) {
            pngSequence.currentFrame = 0;
            pngSequence.visible = true;
            frameTimer.start();
        } else {
            pngSequence.visible = false;
            win.advanceFromIntro();
        }
    }

    function isEnterKey(event) {
        return event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space;
    }

    function actionForKey(event) {
        if ((event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) || event.key > Qt.Key_Z)
            return "";
        const key = String.fromCharCode(event.key);
        if (!/^[A-Z0-9]$/.test(key))
            return "";
        return win.visibleActions.find(action => win.getActionData(action).key === key) ?? "";
    }

    Component.onCompleted: {
        win.refreshActions();
        win.beginStageFlow();
        focusScope.forceActiveFocus();
    }

    Component.onDestruction: {
        win.stopMedia();
    }

    Item {
        id: overlay
        anchors.fill: parent
        opacity: 1

        NumberAnimation {
            id: hideAnimation
            target: overlay
            property: "opacity"
            from: 1
            to: 0
            duration: 240
            easing.type: Easing.InCubic
            onFinished: {
                win.stopMedia();
                win.closeRequested();
            }
        }

        // Fallback themed backdrop when video is disabled or still fading in
        Rectangle {
            anchors.fill: parent
            color: Theme.withAlpha(Theme.surfaceContainerLowest, win.enableBackgroundVideo ? 0.65 : 0.88)
            z: 0
        }

        Item {
            id: mediaLayer
            anchors.fill: parent
            z: 1
            layer.enabled: win.matchShellPalette
            layer.effect: ShaderEffect {
                property color primaryColor: Theme.primary
                property color darkColor: Theme.surfaceContainerLowest
                fragmentShader: Qt.resolvedUrl("assets/shaders/p3r_recolor.frag.qsb")
            }

            Image {
                id: pngSequence
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                visible: false
                cache: false
                asynchronous: false
                z: 3
                property int currentFrame: 0
                readonly property int totalFrames: 12
                readonly property int frameRate: 60
                source: Qt.resolvedUrl("assets/png/pngseq" + String(currentFrame).padStart(2, "0") + ".png")

                Timer {
                    id: frameTimer
                    interval: Math.round(1000 / pngSequence.frameRate)
                    repeat: true
                    running: false
                    onTriggered: {
                        if (pngSequence.currentFrame < pngSequence.totalFrames - 1) {
                            pngSequence.currentFrame++;
                        } else {
                            stop();
                            win.advanceFromIntro();
                        }
                    }
                }
            }

            // Stays above part3Video until handoff completes
            Video {
                id: part2Video
                anchors.fill: parent
                source: win.enableBackgroundVideo ? Qt.resolvedUrl("assets/part2_optimized.mp4") : ""
                fillMode: VideoOutput.PreserveAspectCrop
                volume: 0
                visible: false
                z: 2
                onErrorOccurred: (error, errorString) => {
                    console.warn("[persona3PowerMenu] part2Video error:", error, errorString);
                    frameTimer.stop();
                    pngSequence.visible = false;
                    visible = false;
                    win.advanceToLoopVideo();
                }
                onPositionChanged: {
                    if (win.stage === 1 && position > 0 && pngSequence.visible) {
                        pngSequence.visible = false;
                    }
                    if (duration > 0 && position >= duration - 80 && win.stage === 1) {
                        win.advanceToLoopVideo();
                    }
                }
                onPlaybackStateChanged: {
                    if (playbackState === MediaPlayer.StoppedState && win.stage === 1 && !win.closing) {
                        win.advanceToLoopVideo();
                    }
                }
            }

            // Stays mounted beneath part2Video for gapless handoff
            Video {
                id: part3Video
                anchors.fill: parent
                source: (win.enableBackgroundVideo && win.part3Ready) ? Qt.resolvedUrl("assets/part3_optimized.mp4") : ""
                fillMode: VideoOutput.PreserveAspectCrop
                loops: MediaPlayer.Infinite
                volume: 0
                visible: win.enableBackgroundVideo && win.stage >= 1
                z: 1
                onErrorOccurred: (error, errorString) => {
                    console.warn("[persona3PowerMenu] part3Video error:", error, errorString);
                    frameTimer.stop();
                    pngSequence.visible = false;
                    part2Video.visible = false;
                    visible = false;
                    win.stage = 2;
                }
                onPositionChanged: {
                    if (win.stage === 2 && position > 0 && part2Video.visible) {
                        part2Video.visible = false;
                        part2Video.stop();
                    }
                }
            }
        }

        // Subtle Dux Shell theme tint over the video when matching shell palette
        Rectangle {
            anchors.fill: parent
            visible: win.matchShellPalette && win.enableBackgroundVideo && win.stage >= 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0.0
                    color: Theme.withAlpha(Theme.primaryContainer, 0.28)
                }
                GradientStop {
                    position: 0.55
                    color: Theme.withAlpha(Theme.surfaceContainerLowest, 0.42)
                }
                GradientStop {
                    position: 1.0
                    color: Theme.withAlpha(Theme.surfaceContainerLowest, 0.18)
                }
            }
            z: 3
        }

        Item {
            id: actionsStage
            anchors.fill: parent
            property bool layoutReady: false
            // Wait for Wayland configure (100x100 -> real size) and intro handoff
            visible: win.width > 100 && win.height > 100 && win.stage >= 1 && !pngSequence.visible
            onVisibleChanged: {
                if (visible && !layoutReady)
                    Qt.callLater(() => actionsStage.layoutReady = true);
            }
            z: 10

            readonly property int count: win.visibleActions.length
            readonly property real maxRotationStart: 2.5
            readonly property real maxRotationEnd: -6.5
            readonly property real baseFontSize: {
                if (count <= 3)
                    return Math.round(win.height * 0.088);
                if (count <= 4)
                    return Math.round(win.height * 0.072);
                if (count <= 5)
                    return Math.round(win.height * 0.062);
                return Math.max(32, Math.round(win.height * 0.052));
            }
            readonly property real itemHeight: Math.round(baseFontSize * 1.24)
            readonly property real targetSpan: Math.min(win.height * 0.60, Math.max(0, count - 1) * itemHeight * 1.52)
            readonly property real stepY: count > 1 ? targetSpan / (count - 1) : 0
            readonly property real centerY: win.height * 0.52
            readonly property real startY: centerY - targetSpan * 0.5

            Repeater {
                model: win.visibleActions

                delegate: Item {
                    id: cardRoot
                    required property string modelData
                    required property int index

                    readonly property var actionData: win.getActionData(modelData)
                    readonly property bool isSelected: index === win.selectedIndex
                    readonly property bool isArmed: win.armedAction === modelData
                    readonly property string displayText: (actionData.label || modelData).toUpperCase() + (isArmed ? "?" : "")
                    readonly property real t: actionsStage.count > 1 ? index / (actionsStage.count - 1) : 0.5
                    readonly property real u: (t - 0.5) * 2.0
                    // Smooth symmetric concave arc hugging the white/blue silhouette edge
                    readonly property real curveBaseX: Math.round(win.width * (0.405 + 0.036 * u * u))
                    readonly property real curveRotation: actionsStage.maxRotationStart + (actionsStage.maxRotationEnd - actionsStage.maxRotationStart) * t

                    width: labelRow.implicitWidth + Theme.spacingXL
                    height: actionsStage.itemHeight
                    x: curveBaseX + (isArmed ? 22 : (isSelected ? 14 : 0))
                    y: Math.round(actionsStage.startY + index * actionsStage.stepY - actionsStage.itemHeight * 0.5)
                    rotation: curveRotation
                    scale: isArmed ? 1.10 : (isSelected ? 1.07 : 1.0)
                    transformOrigin: Item.Left

                    Behavior on scale {
                        enabled: actionsStage.layoutReady
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on x {
                        enabled: actionsStage.layoutReady
                        NumberAnimation {
                            duration: 160
                            easing.type: Easing.OutCubic
                        }
                    }

                    StyledText {
                        x: labelRow.x + 4
                        y: labelRow.y + 4
                        text: cardRoot.displayText
                        color: Theme.withAlpha(Theme.surfaceContainerLowest, cardRoot.isSelected ? 0.55 : 0.30)
                        font.pixelSize: actionsStage.baseFontSize
                        font.weight: Font.Black
                        font.italic: true
                        font.letterSpacing: 1.5
                    }

                    Row {
                        id: labelRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingM

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: cardRoot.displayText
                            color: cardRoot.isArmed
                                ? Theme.warning
                                : (cardRoot.isSelected
                                    ? Theme.surfaceText
                                    : Theme.withAlpha(Theme.primary, 0.85))
                            font.pixelSize: actionsStage.baseFontSize
                            font.weight: Font.Black
                            font.italic: true
                            font.letterSpacing: 1.5

                            Behavior on color {
                                enabled: actionsStage.layoutReady
                                ColorAnimation {
                                    duration: 160
                                }
                            }
                        }

                        P3rKeyHint {
                            visible: win.showShortcutBadges && Boolean(cardRoot.actionData.key) && cardRoot.isSelected
                            anchors.verticalCenter: parent.verticalCenter
                            text: cardRoot.actionData.key || ""
                            accented: true
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            if (win.selectedIndex !== cardRoot.index) {
                                win.armedAction = "";
                                win.selectedIndex = cardRoot.index;
                            }
                        }
                        onClicked: {
                            win.selectedIndex = cardRoot.index;
                            win.handleActionPress(cardRoot.modelData);
                        }
                    }
                }
            }

            Row {
                visible: win.showKeyHints
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: Math.round(win.width * 0.04)
                anchors.bottomMargin: Math.round(win.height * 0.045)
                spacing: Theme.spacingM

                Repeater {
                    model: [
                        { key: "↑↓", label: I18n.trFor("persona3PowerMenu", "Navigate") },
                        { key: "Enter", label: I18n.trFor("persona3PowerMenu", "Confirm") },
                        { key: "Esc", label: I18n.trFor("persona3PowerMenu", "Close") }
                    ]

                    delegate: Row {
                        required property var modelData
                        spacing: Theme.spacingS

                        P3rKeyHint {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.key
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label.toUpperCase()
                            color: Theme.withAlpha(Theme.surfaceText, 0.90)
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Bold
                            font.italic: true
                            font.letterSpacing: 0.8
                        }
                    }
                }
            }
        }

        FocusScope {
            id: focusScope
            anchors.fill: parent
            focus: true
            z: 5

            MouseArea {
                anchors.fill: parent
                onClicked: win.dismiss()
            }

            Keys.onPressed: event => {
                if (event.isAutoRepeat || win.closing) {
                    event.accepted = true;
                    return;
                }
                if (event.key === Qt.Key_Escape) {
                    if (win.armedAction !== "") {
                        win.armedAction = "";
                    } else {
                        win.dismiss();
                    }
                    event.accepted = true;
                    return;
                }
                if (win.visibleActions.length === 0)
                    return;

                if (win.isEnterKey(event)) {
                    win.handleActionPress(win.getActionAtIndex(win.selectedIndex));
                    event.accepted = true;
                    return;
                }

                const shortcutAction = win.actionForKey(event);
                if (shortcutAction !== "") {
                    win.selectedIndex = win.visibleActions.indexOf(shortcutAction);
                    win.handleActionPress(shortcutAction);
                    event.accepted = true;
                    return;
                }

                if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Backtab) {
                    win.armedAction = "";
                    win.selectedIndex = (win.selectedIndex - 1 + win.visibleActions.length) % win.visibleActions.length;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab) {
                    win.armedAction = "";
                    win.selectedIndex = (win.selectedIndex + 1) % win.visibleActions.length;
                    event.accepted = true;
                }
            }
        }
    }

    component P3rKeyHint: Item {
        id: hintRoot
        required property string text
        property bool accented: false

        implicitWidth: Math.max(26, hintLabel.implicitWidth + Theme.spacingM)
        implicitHeight: hintLabel.implicitHeight + 6
        width: implicitWidth
        height: implicitHeight

        Item {
            anchors.fill: parent
            transform: Matrix4x4 {
                matrix: Qt.matrix4x4(
                    1, -0.24, 0, 0,
                    0, 1,     0, 0,
                    0, 0,     1, 0,
                    0, 0,     0, 1
                )
            }

            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: 3
                anchors.topMargin: 3
                color: hintRoot.accented
                    ? Theme.withAlpha(Theme.surfaceContainerLowest, 0.72)
                    : Theme.withAlpha(Theme.primary, 0.45)
            }

            Rectangle {
                anchors.fill: parent
                color: hintRoot.accented ? Theme.primary : Theme.surfaceText
            }
        }

        StyledText {
            id: hintLabel
            anchors.centerIn: parent
            text: hintRoot.text.toUpperCase()
            color: hintRoot.accented ? Theme.onPrimary : Theme.surfaceContainerLowest
            font.pixelSize: Theme.fontSizeSmall - 1
            font.weight: Font.Black
            font.italic: true
            font.letterSpacing: 0.6
        }
    }
}
