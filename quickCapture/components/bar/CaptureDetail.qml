import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.ControlCenter
import qs.Modules.ControlCenter.Widgets
import "../core/Defaults.js" as Defaults
import "BarRecorderUtils.js" as BarRecorderUtils
import "../../shared"

Item {
    id: root

    required property var widget
    readonly property var daemon: widget.daemon
    readonly property var recorder: widget.recorder
    readonly property var config: widget.config
    readonly property bool videoMode: widget.widgetMode === "video"
    readonly property bool isRecording: widget.isRecording
    readonly property string menuRightClickAction: Defaults.get(widget.pluginData, "menuRightClickAction")

    readonly property string recordingFormatText: BarRecorderUtils.recordingFormatText(recorder)

    readonly property string title: I18n.trFor("quickCapture", "Quick Capture")
    implicitHeight: contentColumn.height

    Component.onCompleted: {
        if (root.daemon) {
            root.daemon.refreshOutputs();
            if (root.videoMode)
                root.daemon.refreshAudioDevices();
        }
    }

    onVideoModeChanged: {
        if (root.videoMode && root.daemon)
            root.daemon.refreshAudioDevices();
    }

    component AudioToggleTile: Rectangle {
        id: aTile
        property bool on: false
        property string iconOn: "mic"
        property string iconOff: "mic_off"
        property string label: ""
        signal toggled

        width: parent.halfW
        height: parent.height
        color: on ? Theme.primaryContainer : (aTileArea.containsMouse ? Theme.secondaryContainer : CcMetrics.rowColor)

        Row {
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingM
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingS

            Rectangle {
                width: 34
                height: 34
                radius: aTile.on ? (Theme.cornerRadiusM ?? 10) : height / 2
                color: aTile.on ? Theme.primary : Theme.surfaceContainerHighest
                anchors.verticalCenter: parent.verticalCenter

                DIcon {
                    anchors.centerIn: parent
                    name: aTile.on ? aTile.iconOn : aTile.iconOff
                    size: Theme.iconSizeSmall
                    color: aTile.on ? Theme.onPrimary : Theme.surfaceVariantText
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                StyledText {
                    text: aTile.label
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Bold
                    color: aTile.on ? Theme.onPrimaryContainer : Theme.surfaceText
                }

                StyledText {
                    text: aTile.on ? I18n.trFor("quickCapture", "On") : I18n.trFor("quickCapture", "Off")
                    font.pixelSize: Theme.fontSizeSmall
                    color: aTile.on ? Theme.onPrimaryContainer : Theme.surfaceVariantText
                }
            }
        }

        MouseArea {
            id: aTileArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: aTile.toggled()
        }
    }

    component ConnectedIconButton: Rectangle {
        id: cBtn
        property string iconName: ""
        property bool active: false
        property bool isFirst: false
        property bool isLast: false
        signal clicked

        readonly property real pillR: height / 2
        readonly property real seamR: M3E.innerR
        readonly property real pressR: M3E.pressRadiusXXS

        width: 34
        height: 36
        scale: btnMouse.pressed ? M3E.iconBtnPressScale : 1.0
        color: active
            ? Theme.primaryContainer
            : (btnMouse.containsMouse ? Theme.secondaryContainer : CcMetrics.rowColor)

        topLeftRadius: btnMouse.pressed ? pressR : (btnMouse.containsMouse || active || isFirst ? pillR : seamR)
        bottomLeftRadius: btnMouse.pressed ? pressR : (btnMouse.containsMouse || active || isFirst ? pillR : seamR)
        topRightRadius: btnMouse.pressed ? pressR : (btnMouse.containsMouse || active || isLast ? pillR : seamR)
        bottomRightRadius: btnMouse.pressed ? pressR : (btnMouse.containsMouse || active || isLast ? pillR : seamR)

        Behavior on scale {
            NumberAnimation {
                duration: M3E.spatialFastMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: M3E.curveFastSpatial
            }
        }
        Behavior on topLeftRadius {
            NumberAnimation {
                duration: M3E.spatialFastMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: M3E.curveFastSpatial
            }
        }
        Behavior on bottomLeftRadius {
            NumberAnimation {
                duration: M3E.spatialFastMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: M3E.curveFastSpatial
            }
        }
        Behavior on topRightRadius {
            NumberAnimation {
                duration: M3E.spatialFastMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: M3E.curveFastSpatial
            }
        }
        Behavior on bottomRightRadius {
            NumberAnimation {
                duration: M3E.spatialFastMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: M3E.curveFastSpatial
            }
        }
        Behavior on color {
            ColorAnimation {
                duration: M3E.effectsFastMs
            }
        }

        DIcon {
            anchors.centerIn: parent
            name: cBtn.iconName
            size: Theme.iconSizeSmall
            color: cBtn.active
                ? Theme.onPrimaryContainer
                : (btnMouse.containsMouse ? Theme.onSecondaryContainer : Theme.surfaceVariantText)
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: cBtn.clicked()
        }
    }

    DFlickable {
        anchors.fill: parent
        contentHeight: contentColumn.height
        clip: true

        Column {
            id: contentColumn
            width: parent.width
            spacing: CcMetrics.detailContentGap

        // Top Bar (36px): Connected Segmented Switcher + Connected Utility Group
        Item {
            width: parent.width
            height: 36

            CaptureModeSwitcher {
                anchors.left: parent.left
                anchors.right: utilityGroup.left
                anchors.rightMargin: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                widget: root.widget
                videoMode: root.videoMode
                isRecording: root.isRecording
                unselectedColor: CcMetrics.rowColor
            }

            Row {
                id: utilityGroup
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: M3E.groupGap

                ConnectedIconButton {
                    isFirst: true
                    iconName: "open_in_new"
                    onClicked: {
                        root.daemon?.closeControlCenter();
                        root.daemon?.openFolder(root.videoMode ? "video" : "photo");
                    }
                }

                ConnectedIconButton {
                    iconName: "history"
                    onClicked: root.daemon?.showHistoryCarousel()
                }

                ConnectedIconButton {
                    readonly property bool hiding: root.daemon ? root.daemon.hideControlCenter : true
                    iconName: hiding ? "visibility_off" : "visibility"
                    active: !hiding
                    onClicked: root.daemon?.toggleHideControlCenter()
                }

                ConnectedIconButton {
                    isLast: true
                    iconName: "settings"
                    onClicked: PopoutService.openSettingsWithTab("plugin:quickCapture")
                }
            }
        }

        // Fixed-Height Body Container (204px) with M3E Spatial Crossfade & Slide
        Item {
            width: parent.width
            height: 204

            // PHOTO VIEW
            Column {
                width: parent.width
                height: parent.height
                spacing: Theme.spacingS
                x: !root.videoMode ? 0 : -24
                opacity: !root.videoMode ? 1.0 : 0.0
                scale: !root.videoMode ? 1.0 : 0.96
                visible: opacity > 0.01
                enabled: !root.videoMode

                Behavior on x {
                    NumberAnimation {
                        duration: M3E.spatialFastMs
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: M3E.curveDefaultSpatial
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: M3E.effectsMs
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: M3E.curveEffects
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: M3E.spatialFastMs
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: M3E.curveDefaultSpatial
                    }
                }

                Grid {
                    width: parent.width
                    columns: 4
                    spacing: Theme.spacingS

                    Repeater {
                        model: root.config.modesFor(["region", "window", "full", "last", "scroll", "all", "clipboard", "selectFile"])

                        delegate: ExpressiveTile {
                            columns: 4
                            tileHeight: 72
                            baseColor: CcMetrics.rowColor
                            rightClickAction: root.menuRightClickAction
                            onTriggered: action => {
                                if (root.daemon)
                                    root.daemon.capture(modelData.value, action, "", true);
                            }
                        }
                    }
                }

                // Output Pill Strip (44px)
                OutputChipStrip {
                    outputs: root.daemon?.outputs ?? []
                    baseColor: CcMetrics.rowColor
                    rightClickAction: root.menuRightClickAction
                    onOutputTriggered: (action, outputName) => {
                        if (root.daemon)
                            root.daemon.capture("output", action, outputName, true);
                    }
                }
            }

            // VIDEO VIEW
            Item {
                width: parent.width
                height: parent.height
                x: root.videoMode ? 0 : 24
                opacity: root.videoMode ? 1.0 : 0.0
                scale: root.videoMode ? 1.0 : 0.96
                visible: opacity > 0.01
                enabled: root.videoMode

                Behavior on x {
                    NumberAnimation {
                        duration: M3E.spatialFastMs
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: M3E.curveDefaultSpatial
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: M3E.effectsMs
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: M3E.curveEffects
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: M3E.spatialFastMs
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: M3E.curveDefaultSpatial
                    }
                }

                // IDLE VIDEO STATE
                Column {
                    anchors.fill: parent
                    spacing: Theme.spacingS
                    visible: !root.isRecording

                    Grid {
                        width: parent.width
                        columns: 3
                        spacing: Theme.spacingS

                        Repeater {
                            model: root.config.recordModes

                            delegate: ExpressiveTile {
                                columns: 3
                                tileHeight: 80
                                baseColor: CcMetrics.rowColor
                                showPin: false
                                onTriggered: {
                                    if (root.daemon)
                                        root.daemon.record(modelData.value, "", true);
                                }
                            }
                        }
                    }

                    // M3E Grouped Stack: Side-by-Side Audio Row + Format Footer
                    Column {
                        width: parent.width
                        spacing: M3E.groupGap

                        // Top Connected Row: Mic + System Audio (68px)
                        Row {
                            width: parent.width
                            height: 68
                            spacing: M3E.groupGap

                            readonly property real halfW: (width - spacing) / 2

                            AudioToggleTile {
                                on: root.recorder?.recordMic ?? false
                                iconOn: "mic"
                                iconOff: "mic_off"
                                label: I18n.trFor("quickCapture", "Microphone")
                                topLeftRadius: M3E.outerR
                                topRightRadius: M3E.innerR
                                bottomLeftRadius: M3E.innerR
                                bottomRightRadius: M3E.innerR
                                onToggled: root.daemon?.savePluginData("recordMic", !on)
                            }

                            AudioToggleTile {
                                on: root.recorder?.recordAudio ?? false
                                iconOn: "volume_up"
                                iconOff: "volume_off"
                                label: I18n.trFor("quickCapture", "Audio")
                                topLeftRadius: M3E.innerR
                                topRightRadius: M3E.outerR
                                bottomLeftRadius: M3E.innerR
                                bottomRightRadius: M3E.innerR
                                onToggled: root.daemon?.savePluginData("recordSystemAudio", !on)
                            }
                        }

                        // Bottom Format Strip (44px)
                        Rectangle {
                            width: parent.width
                            height: 44
                            color: CcMetrics.rowColor
                            topLeftRadius: M3E.innerR
                            topRightRadius: M3E.innerR
                            bottomLeftRadius: M3E.outerR
                            bottomRightRadius: M3E.outerR

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: Theme.spacingM
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.spacingS

                                DIcon {
                                    name: "movie"
                                    size: Theme.iconSizeSmall
                                    color: Theme.primary
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                StyledText {
                                    text: I18n.trFor("quickCapture", "Output Format")
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Medium
                                    color: Theme.surfaceVariantText
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Rectangle {
                                anchors.right: parent.right
                                anchors.rightMargin: Theme.spacingS
                                anchors.verticalCenter: parent.verticalCenter
                                width: ccFmtText.implicitWidth + Theme.spacingM * 2
                                height: 26
                                radius: height / 2
                                color: Theme.secondaryContainer

                                StyledText {
                                    id: ccFmtText
                                    anchors.centerIn: parent
                                    text: root.recordingFormatText
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Bold
                                    color: Theme.onSecondaryContainer
                                }
                            }
                        }
                    }
                }

                // ACTIVE RECORDING STATE (204px M3E Hero Card)
                Rectangle {
                    anchors.fill: parent
                    radius: M3E.outerR
                    color: root.widget.isPaused
                        ? Theme.withAlpha(Theme.warning, 0.14)
                        : Theme.errorContainer
                    visible: root.isRecording

                    Column {
                        anchors.centerIn: parent
                        spacing: Theme.spacingM

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: Theme.spacingS

                            RecordingDot {
                                dotSize: 10
                                paused: root.widget.isPaused
                                blink: root.isRecording && root.widget.blinkRecordDot
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            StyledText {
                                text: root.widget.isPaused
                                    ? I18n.trFor("quickCapture", "Recording Paused")
                                    : I18n.trFor("quickCapture", "Recording...")
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Bold
                                color: root.widget.isPaused ? Theme.warning : Theme.error
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Rectangle {
                                height: 22
                                width: activeFmtBadge.implicitWidth + Theme.spacingM * 2
                                radius: height / 2
                                color: Theme.surfaceContainerHighest
                                anchors.verticalCenter: parent.verticalCenter

                                StyledText {
                                    id: activeFmtBadge
                                    anchors.centerIn: parent
                                    text: root.recordingFormatText
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Bold
                                    color: Theme.surfaceText
                                }
                            }
                        }

                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.widget.durationText
                            font.pixelSize: 36
                            font.weight: Font.Bold
                            font.features: {
                                "tnum": 1
                            }
                            color: root.widget.isPaused ? Theme.warning : Theme.error
                        }

                        RecordingTransport {
                            anchors.horizontalCenter: parent.horizontalCenter
                            recorder: root.widget.recorder
                            buttonSize: 38
                            iconSize: Theme.iconSize
                            filled: true
                        }
                    }
                }
            }
        }
        }
    }
}
