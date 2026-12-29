pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Common
import qs.Services
import qs.DCommon.Widgets

PanelWindow {
    id: win

    property bool enableIntroSequence: true
    property bool enableBackgroundVideo: true
    property bool matchShellPalette: true
    property bool transparentWater: true
    property bool showKeyHints: true
    property bool showShortcutBadges: true
    property bool showUptime: true
    property string uptimeText: "--"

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
        win.stopMedia();
        win.closeRequested();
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

    function formatUptime(rawText) {
        const secs = parseFloat(String(rawText || "").trim().split(/\s+/)[0]);
        if (!Number.isFinite(secs) || secs < 0)
            return "--";
        const totalMins = Math.floor(secs / 60);
        const days = Math.floor(totalMins / 1440);
        const hours = Math.floor((totalMins % 1440) / 60);
        const mins = totalMins % 60;
        const pad = n => String(n).padStart(2, "0");
        return days > 0 ? (days + "d " + pad(hours) + "h " + pad(mins) + "m") : (pad(hours) + "h " + pad(mins) + "m");
    }

    FileView {
        id: uptimeFile
        path: win.showUptime ? "/proc/uptime" : ""
        watchChanges: false
        printErrors: false
        onLoaded: win.uptimeText = win.formatUptime(uptimeFile.text())
    }

    Timer {
        id: uptimeTimer
        interval: 60000
        repeat: true
        running: win.showUptime && !win.closing
        onTriggered: uptimeFile.reload()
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

        // Fallback themed backdrop when video is disabled or unavailable (keeps translucent water clear)
        Rectangle {
            anchors.fill: parent
            visible: !win.enableBackgroundVideo || (!pngSequence.visible && !part2Video.visible && !part3Video.visible)
            color: Theme.withAlpha(Theme.surfaceContainerLowest, 0.88)
            z: 0
        }

        Item {
            id: mediaLayer
            anchors.fill: parent
            z: 1
            layer.enabled: (win.matchShellPalette || win.transparentWater) && (win.enableBackgroundVideo || win.enableIntroSequence)
            layer.effect: ShaderEffect {
                property real recolorAmount: win.matchShellPalette ? 1.0 : 0.0
                property real transparentWater: win.transparentWater ? 1.0 : 0.0
                property color primaryColor: Theme.primary
                property color darkColor: Theme.surfaceContainerLowest
                property color lightColor: Theme.onPrimaryContainer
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
                    x: curveBaseX + (isArmed ? 16 : (isSelected ? 8 : 0))
                    y: Math.round(actionsStage.startY + index * actionsStage.stepY - actionsStage.itemHeight * 0.5)
                    z: isSelected ? 20 : index
                    rotation: curveRotation
                    scale: isArmed ? 1.34 : (isSelected ? 1.28 : 1.0)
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

                    // Diagonal Persona 3 Reload shard wedge behind selected item
                    Canvas {
                        id: slashWedge
                        visible: cardRoot.isSelected
                        readonly property real shadowPad: 32
                        x: labelRow.x + labelBox.tipLeftX - shadowPad * 0.5
                        y: labelRow.y + labelBox.y - labelBox.padV - shadowPad * 0.5
                        width: labelBox.width + labelBox.padL + labelBox.padR + shadowPad * 1.5
                        height: labelBox.height + labelBox.padV * 2 + shadowPad
                        property real pulse: 0
                        property color wedgeColor: cardRoot.isArmed ? Theme.surfaceContainerLowest : Theme.surfaceText
                        property color accentColor: cardRoot.isArmed ? Theme.warning : Theme.primary
                        onPulseChanged: if (visible) requestPaint()
                        onWedgeColorChanged: if (visible) requestPaint()
                        onAccentColorChanged: if (visible) requestPaint()
                        onWidthChanged: if (visible) requestPaint()
                        onHeightChanged: if (visible) requestPaint()
                        onVisibleChanged: {
                            if (visible) {
                                requestPaint();
                            } else {
                                pulse = 0;
                            }
                        }

                        // Punchy P3R-style bouncing pulse on the outer accent shard
                        SequentialAnimation on pulse {
                            running: cardRoot.isSelected && win.stage >= 1 && !win.closing
                            loops: Animation.Infinite
                            NumberAnimation { from: 0.0; to: 1.0; duration: 130; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
                            NumberAnimation { from: 1.0; to: -0.18; duration: 180; easing.type: Easing.InOutQuad }
                            NumberAnimation { from: -0.18; to: 0.0; duration: 140; easing.type: Easing.OutQuad }
                            PauseAnimation { duration: 900 }
                        }

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);

                            const halfPad = shadowPad * 0.5;
                            const x0 = halfPad;
                            const y0 = halfPad + labelBox.padV + labelBox.tipLeftY;
                            const x1 = halfPad + labelBox.padL + labelBox.tipRightX;
                            const y1 = halfPad + labelBox.padV + labelBox.tipRightY;
                            const x2 = halfPad + labelBox.padL + labelBox.width + labelBox.padR * 0.08;
                            const y2 = halfPad + labelBox.padV + labelBox.height * 0.92;
                            // Base resting accent shard tucked closely behind the white wedge
                            const ax0 = x0 - 6;
                            const ay0 = y0 + 2;
                            const ax1 = x1 + 5;
                            const ay1 = y1 - 2;
                            const ax2 = x2 + 4;
                            const ay2 = y2 - 4;

                            // Expand symmetrically outward from the shard centroid
                            const cx = (ax0 + ax1 + ax2) / 3;
                            const cy = (ay0 + ay1 + ay2) / 3;
                            const s = 1.0 + pulse * 0.085;

                            ctx.beginPath();
                            ctx.moveTo(cx + (ax0 - cx) * s, cy + (ay0 - cy) * s);
                            ctx.lineTo(cx + (ax1 - cx) * s, cy + (ay1 - cy) * s);
                            ctx.lineTo(cx + (ax2 - cx) * s, cy + (ay2 - cy) * s);
                            ctx.closePath();
                            ctx.fillStyle = accentColor;
                            ctx.fill();

                            // Crisp main wedge shard
                            ctx.beginPath();
                            ctx.moveTo(x0, y0);
                            ctx.lineTo(x1, y1);
                            ctx.lineTo(x2, y2);
                            ctx.closePath();
                            ctx.fillStyle = wedgeColor;
                            ctx.fill();
                        }
                    }

                    // Drop shadow for unselected items only
                    StyledText {
                        visible: !cardRoot.isSelected
                        x: labelRow.x + 4
                        y: labelRow.y + 4
                        text: cardRoot.displayText
                        color: Theme.withAlpha(Theme.surfaceContainerLowest, 0.55)
                        font.pixelSize: actionsStage.baseFontSize
                        font.weight: Font.Black
                        font.italic: true
                        font.letterSpacing: 1.5
                    }

                    Row {
                        id: labelRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingM

                        Item {
                            id: labelBox
                            width: actionLabel.implicitWidth
                            height: actionLabel.implicitHeight
                            anchors.verticalCenter: parent.verticalCenter

                            // Single source of truth for slash wedge and diagonal text clip geometry
                            readonly property real padL: Math.max(40, width * 0.14)
                            readonly property real padR: Math.max(36, width * 0.12)
                            readonly property real padV: height * 0.26
                            readonly property real tipLeftX: -padL
                            readonly property real tipLeftY: height * 0.80
                            readonly property real tipRightX: width + padR
                            readonly property real tipRightY: -height * 0.04
                            readonly property real slashDeg: Math.atan2(tipRightY - tipLeftY, tipRightX - tipLeftX) * 180 / Math.PI
                            readonly property real slashLen: Math.hypot(tipRightX - tipLeftX, tipRightY - tipLeftY)

                            // Base text (unselected: primary, selected upper half above slash: dark ink)
                            StyledText {
                                id: actionLabel
                                text: cardRoot.displayText
                                color: cardRoot.isArmed
                                    ? Theme.warning
                                    : (cardRoot.isSelected
                                        ? Theme.surfaceContainerLowest
                                        : (cardRoot.index % 2 === 0
                                            ? Theme.onPrimaryContainer
                                            : Theme.primary))
                                font.pixelSize: actionsStage.baseFontSize
                                font.weight: Font.Black
                                font.italic: true
                                font.letterSpacing: 1.5
                            }

                            // Lower half clipped strictly along the diagonal slash edge
                            Item {
                                visible: cardRoot.isSelected
                                x: labelBox.tipLeftX
                                y: labelBox.tipLeftY
                                width: labelBox.slashLen
                                height: labelBox.height * 2.2
                                transformOrigin: Item.TopLeft
                                rotation: labelBox.slashDeg
                                clip: true

                                Item {
                                    readonly property real invRad: -labelBox.slashDeg * Math.PI / 180
                                    x: Math.cos(invRad) * (-labelBox.tipLeftX) - Math.sin(invRad) * (-labelBox.tipLeftY)
                                    y: Math.sin(invRad) * (-labelBox.tipLeftX) + Math.cos(invRad) * (-labelBox.tipLeftY)
                                    transformOrigin: Item.TopLeft
                                    rotation: -labelBox.slashDeg

                                    StyledText {
                                        text: cardRoot.displayText
                                        color: cardRoot.isArmed ? Theme.surfaceText : Theme.errorContainer
                                        font.pixelSize: actionsStage.baseFontSize
                                        font.weight: Font.Black
                                        font.italic: true
                                        font.letterSpacing: 1.5
                                    }
                                }
                            }
                        }
                    }

                    // Shortcut key badge placed right outside the top-right tip of the diagonal slash
                    P3rKeyHint {
                        visible: win.showShortcutBadges && Boolean(cardRoot.actionData.key) && cardRoot.isSelected
                        x: labelRow.x + labelBox.tipRightX + Theme.spacingS
                        y: labelRow.y + labelBox.y + labelBox.tipRightY + Math.round((labelBox.height * 0.25) - (height * 0.5))
                        text: cardRoot.actionData.key || ""
                        accented: true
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

            // Top-left slanted P3R uptime readout (horizontal, indented parallel to the accent bar)
            Row {
                visible: win.showUptime
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.leftMargin: Math.round(win.width * 0.035)
                anchors.topMargin: Math.round(win.height * 0.045)
                spacing: Theme.spacingM

                Rectangle {
                    width: 6
                    height: uptimeCol.implicitHeight
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.primary
                    transform: Matrix4x4 {
                        matrix: Qt.matrix4x4(
                            1, -0.22, 0, 0,
                            0, 1,     0, 0,
                            0, 0,     1, 0,
                            0, 0,     0, 1
                        )
                    }
                }

                Column {
                    id: uptimeCol
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: -4

                    StyledText {
                        id: uptimeLabel
                        x: Math.round(uptimeValue.implicitHeight * 0.22)
                        text: I18n.trFor("persona3PowerMenu", "UPTIME")
                        color: Theme.primary
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Black
                        font.italic: true
                        font.letterSpacing: 1.6
                    }

                    StyledText {
                        id: uptimeValue
                        x: 0
                        text: win.uptimeText
                        color: Theme.surfaceContainerLowest
                        font.pixelSize: Math.max(30, Math.round(win.height * 0.036))
                        font.weight: Font.Black
                        font.italic: true
                        font.letterSpacing: 0.8
                    }
                }
            }

            Row {
                visible: win.showKeyHints
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: Math.round(win.width * 0.035)
                anchors.bottomMargin: Math.round(win.height * 0.04)
                spacing: Theme.spacingL

                Repeater {
                    model: [
                        { key: "↑↓", label: I18n.trFor("persona3PowerMenu", "Navigate") },
                        { key: "Enter", label: I18n.trFor("persona3PowerMenu", "Confirm") },
                        { key: "Esc", label: I18n.trFor("persona3PowerMenu", "Close") }
                    ]

                    delegate: Row {
                        required property var modelData
                        spacing: 6

                        P3rKeyHint {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.key
                        }

                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: hintDesc.implicitWidth
                            height: hintDesc.implicitHeight

                            StyledText {
                                x: 2
                                y: 2
                                text: hintDesc.text
                                color: Theme.withAlpha(Theme.surfaceContainerLowest, 0.72)
                                font.pixelSize: Theme.fontSizeXLarge
                                font.weight: Font.Bold
                                font.italic: true
                            }

                            StyledText {
                                id: hintDesc
                                text: modelData.label
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeXLarge
                                font.weight: Font.Bold
                                font.italic: true
                            }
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

        readonly property int pillHeight: accented ? 36 : 32
        readonly property bool isSingleChar: text.length <= 1

        implicitWidth: isSingleChar ? pillHeight : Math.max(pillHeight, hintLabel.implicitWidth + 18)
        implicitHeight: pillHeight
        width: implicitWidth
        height: implicitHeight

        // Outer subtle translucent ring matching Persona 3 Reload's button glyphs
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: "transparent"
            border.width: 1.5
            border.color: Theme.withAlpha(Theme.surfaceText, 0.35)
        }

        // Main dark-filled circular/pill button with crisp ring border
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1.5
            radius: height / 2
            color: hintRoot.accented
                ? Theme.withAlpha(Theme.primaryContainer, 0.88)
                : Theme.withAlpha(Theme.surfaceContainerLowest, 0.78)
            border.width: 2
            border.color: hintRoot.accented ? Theme.primary : Theme.surfaceText
        }

        StyledText {
            id: hintLabel
            anchors.centerIn: parent
            text: hintRoot.text.toUpperCase()
            color: hintRoot.accented ? Theme.onPrimaryContainer : Theme.surfaceText
            font.pixelSize: hintRoot.accented ? Theme.fontSizeMedium : Theme.fontSizeSmall
            font.weight: Font.Black
            font.italic: hintRoot.accented
            font.letterSpacing: 0.4
        }
    }
}
