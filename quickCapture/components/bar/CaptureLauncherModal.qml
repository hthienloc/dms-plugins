import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import "../core/Defaults.js" as Defaults
import "BarRecorderUtils.js" as BarRecorderUtils
import "../../shared"

Item {
    id: root

    required property var widget
    readonly property var daemon: widget.daemon
    readonly property var recorder: widget.recorder
    readonly property var config: widget.config
    readonly property bool isRecording: widget.isRecording
    readonly property bool videoMode: widget.widgetMode === "video"
    readonly property string menuRightClickAction: Defaults.get(widget.pluginData, "menuRightClickAction")
    readonly property bool recordingIsGif: (recorder?.videoFormat ?? "mp4") === "gif"

    readonly property real contentWidth: 432
    readonly property real contentHeight: 304
    implicitWidth: contentWidth + Theme.spacingM * 2
    implicitHeight: contentHeight + Theme.spacingM * 2

    readonly property string recordingTargetIcon: BarRecorderUtils.recordingTargetIcon(recorder)
    readonly property string recordingTargetText: BarRecorderUtils.recordingTargetText(recorder, widget.pluginData, Defaults, Quickshell, CompositorService, I18n)
    readonly property string recordingFormatText: BarRecorderUtils.recordingFormatText(recorder)

    function refreshState() {
        if (!root.daemon)
            return;
        root.daemon.refreshOutputs();
        if (root.videoMode)
            root.daemon.refreshAudioDevices();
    }

    Component.onCompleted: refreshState()
    onVideoModeChanged: {
        if (root.videoMode && root.daemon)
            root.daemon.refreshAudioDevices();
    }

    function run(mode, action, outputName) {
        if (!root.daemon)
            return;
        root.daemon.captureFromMenu(mode, action, outputName, root.widget);
    }

    function runRecording(mode) {
        if (!root.daemon)
            return;
        root.daemon.recordFromMenu(mode, root.widget);
    }

    Column {
        x: Theme.spacingM
        y: Theme.spacingM
        width: root.contentWidth
        height: root.contentHeight
        spacing: Theme.spacingM

        // Top Bar (38px): segmented mode switcher with a sliding selection pill
        Rectangle {
            id: modeSwitcher
            width: parent.width
            height: 38
            radius: height / 2
            color: Theme.surfaceContainerHigh

            readonly property real inset: Theme.spacingXXS ?? 2
            readonly property real segmentW: (width - inset * 2) / 2
            property real activeFrac: root.videoMode ? 1.0 : 0.0
            Behavior on activeFrac {
                NumberAnimation {
                    duration: M3E.spatialFastMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: M3E.curveEffects
                }
            }

            Rectangle {
                x: modeSwitcher.inset + modeSwitcher.segmentW * Math.max(0, Math.min(1, modeSwitcher.activeFrac))
                y: modeSwitcher.inset
                width: modeSwitcher.segmentW
                height: modeSwitcher.height - modeSwitcher.inset * 2
                radius: height / 2
                color: root.videoMode && root.isRecording ? Theme.error : Theme.primary

                Behavior on color {
                    ColorAnimation {
                        duration: M3E.effectsMs
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: M3E.curveEffects
                    }
                }
            }

            Row {
                anchors.fill: parent
                anchors.margins: modeSwitcher.inset

                Repeater {
                    model: [
                        {
                            mode: "photo",
                            icon: "photo_camera",
                            label: I18n.trFor("quickCapture", "Screenshot")
                        },
                        {
                            mode: "video",
                            icon: "videocam",
                            label: root.isRecording
                                ? I18n.trFor("quickCapture", "Recording...")
                                : I18n.trFor("quickCapture", "Screen Recording")
                        }
                    ]

                    delegate: Item {
                        id: seg
                        required property var modelData
                        readonly property bool selected: root.widget.widgetMode === modelData.mode
                        readonly property bool activeRec: modelData.mode === "video" && root.isRecording
                        readonly property color activeFg: activeRec ? (Theme.onError ?? Theme.background) : Theme.onPrimary
                        property color fg: selected ? activeFg : (segMouse.containsMouse ? Theme.surfaceText : Theme.surfaceVariantText)

                        width: modeSwitcher.segmentW
                        height: parent.height

                        Behavior on fg {
                            ColorAnimation {
                                duration: M3E.effectsMs
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: M3E.curveEffects
                            }
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            DIcon {
                                name: seg.modelData.icon
                                size: Theme.iconSizeSmall
                                color: seg.fg
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            StyledText {
                                width: Math.min(implicitWidth, Math.max(0, seg.width - Theme.iconSizeSmall - 24))
                                text: seg.modelData.label
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: seg.selected ? Font.Bold : Font.Medium
                                color: seg.fg
                                elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: segMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.widget.setWidgetMode(seg.modelData.mode)
                        }
                    }
                }
            }
        }

        // Fixed-Height Body Container (254px) with M3E Spatial Crossfade & Slide
        Item {
            width: parent.width
            height: 254

            // PHOTO VIEW
            Column {
                id: photoPage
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
                            tileHeight: 92
                            contentSpacing: 6
                            pillWidth: 38
                            pillActiveWidth: 46
                            pillHeight: 32
                            iconSize: Theme.iconSize - 2
                            pinSize: 24
                            pinIconSize: 13
                            pinMargin: 5
                            rightClickAction: root.menuRightClickAction
                            onTriggered: action => root.run(modelData.value, action)
                        }
                    }
                }

                // Output Strip (54px) — M3E Pill Bar
                OutputChipStrip {
                    outputs: root.daemon?.outputs ?? []
                    rightClickAction: root.menuRightClickAction
                    stripHeight: 54
                    chipHeight: 36
                    chipIconSize: 14
                    chipSpacing: 6
                    showLabelIconBg: true
                    showEmptyText: true
                    onOutputTriggered: (action, outputName) => root.run("output", action, outputName)
                }
            }

            // VIDEO VIEW (Idle & Recording)
            Item {
                id: videoPage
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
                                tileHeight: 96
                                contentSpacing: 6
                                pillWidth: 38
                                pillActiveWidth: 46
                                pillHeight: 32
                                iconSize: Theme.iconSize - 2
                                showPin: false
                                onTriggered: root.runRecording(modelData.value)
                            }
                        }
                    }

                    // M3E Grouped Card Stack for Audio & Output Format (150px)
                    Column {
                        width: parent.width
                        spacing: M3E.groupGap

                        // Group Item 1: Microphone (52px)
                        AudioSourceCard {
                            id: micRow
                            topLeftRadius: M3E.outerR
                            topRightRadius: M3E.outerR
                            bottomLeftRadius: M3E.innerR
                            bottomRightRadius: M3E.innerR
                            active: root.recorder?.recordMic ?? false
                            iconOn: "mic"
                            iconOff: "mic_off"
                            options: root.recorder?.audioInputsList ?? []
                            currentValue: root.recorder?.micDevice ?? ""
                            offLabel: I18n.trFor("quickCapture", "Microphone") + " · " + I18n.trFor("quickCapture", "Off")
                            onToggled: root.daemon?.savePluginData("recordMic", !active)
                            onValueSelected: value => root.daemon?.savePluginData("micDevice", value)
                        }

                        // Group Item 2: System Audio (52px)
                        AudioSourceCard {
                            id: audioRow
                            radius: M3E.innerR
                            active: root.recorder?.recordAudio ?? false
                            iconOn: "volume_up"
                            iconOff: "volume_off"
                            options: root.recorder?.audioOutputsList ?? []
                            currentValue: root.recorder?.systemAudioDevice ?? ""
                            offLabel: I18n.trFor("quickCapture", "Audio") + " · " + I18n.trFor("quickCapture", "Off")
                            onToggled: root.daemon?.savePluginData("recordSystemAudio", !active)
                            onValueSelected: value => root.daemon?.savePluginData("systemAudioDevice", value)
                        }

                        // Group Item 3: Output Format Footer (42px)
                        Rectangle {
                            width: parent.width
                            height: 42
                            color: Theme.surfaceContainerHigh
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
                                    size: 16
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
                                width: fmtLabel.implicitWidth + Theme.spacingM * 2
                                height: 26
                                radius: height / 2
                                color: Theme.secondaryContainer

                                StyledText {
                                    id: fmtLabel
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

                // ACTIVE RECORDING STATE (M3E Grouped Hero + Telemetry Card)
                ActiveRecordingStack {
                    anchors.fill: parent
                    visible: root.isRecording
                    widget: root.widget
                    recorder: root.recorder
                    isRecording: root.isRecording
                    recordingIsGif: root.recordingIsGif
                    targetIcon: root.recordingTargetIcon
                    targetText: root.recordingTargetText
                    micLabel: micRow.currentLabel
                    audioLabel: audioRow.currentLabel
                    formatText: root.recordingFormatText
                    outerR: Theme.groupedListOuterRadius ?? (Theme.cornerRadiusXL ?? 24)
                    innerR: Theme.groupedListInnerRadius ?? (Theme.cornerRadiusXS ?? 6)
                    heroHeight: 128
                    telemetryHeight: 124
                    durationFontSize: Theme.fontSizeXLarge
                    transportButtonSize: 36
                    telemetrySpacing: 6
                }
            }
        }
    }
}
