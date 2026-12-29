import QtQuick
import Quickshell
import qs.Common
import qs.Modules.Plugins
import qs.Services
import qs.DCommon.Widgets
import "../core/Defaults.js" as Defaults
import "BarRecorderUtils.js" as BarRecorderUtils
import "../../shared"

PopoutComponent {
    id: root

    required property var widget
    readonly property var daemon: widget.daemon
    readonly property var recorder: widget.recorder
    readonly property var config: widget.config
    readonly property bool isRecording: widget.isRecording
    readonly property bool videoMode: widget.widgetMode === "video"
    readonly property string menuRightClickAction: Defaults.get(widget.pluginData, "menuRightClickAction")
    readonly property bool recordingIsGif: (recorder?.videoFormat ?? "mp4") === "gif"
    property bool outputExpanded: false

    readonly property string recordingTargetIcon: BarRecorderUtils.recordingTargetIcon(recorder)
    readonly property string recordingTargetText: BarRecorderUtils.recordingTargetText(recorder, widget.pluginData, Defaults, Quickshell, CompositorService, I18n)
    readonly property string recordingFormatText: BarRecorderUtils.recordingFormatText(recorder)

    width: widget.popoutWidth
    headerText: ""
    spacing: Theme.spacingS
    property var parentPopout: null
    closePopout: () => widget.closePopout()

    function refreshDevices() {
        if (root.videoMode && root.daemon)
            root.daemon.refreshAudioDevices();
    }

    Component.onCompleted: refreshDevices()
    onVideoModeChanged: refreshDevices()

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

    component ConnectedFooterButton: Rectangle {
        id: fBtn
        property string iconName: ""
        property string label: ""
        property bool isFirst: false
        property bool isLast: false
        signal clicked

        readonly property real pillR: height / 2
        readonly property real seamR: M3E.innerR
        readonly property real pressR: M3E.pressRadiusS

        width: (parent.width - parent.spacing) / 2
        height: 36
        clip: true
        color: btnMouse.containsMouse ? Theme.secondaryContainer : Theme.surfaceContainerHigh

        topLeftRadius: btnMouse.pressed ? pressR : (btnMouse.containsMouse || isFirst ? pillR : seamR)
        bottomLeftRadius: btnMouse.pressed ? pressR : (btnMouse.containsMouse || isFirst ? pillR : seamR)
        topRightRadius: btnMouse.pressed ? pressR : (btnMouse.containsMouse || isLast ? pillR : seamR)
        bottomRightRadius: btnMouse.pressed ? pressR : (btnMouse.containsMouse || isLast ? pillR : seamR)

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

        Row {
            anchors.centerIn: parent
            spacing: fBtn.label.length > 0 ? 6 : 0

            DIcon {
                name: fBtn.iconName
                size: Theme.iconSizeSmall
                color: btnMouse.containsMouse ? Theme.onSecondaryContainer : Theme.surfaceVariantText
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                visible: fBtn.label.length > 0
                width: Math.min(implicitWidth, Math.max(0, fBtn.width - Theme.iconSizeSmall - 22))
                text: fBtn.label
                font.pixelSize: Theme.fontSizeSmall
                font.weight: btnMouse.containsMouse ? Font.Bold : Font.Medium
                color: btnMouse.containsMouse ? Theme.onSecondaryContainer : Theme.surfaceText
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: fBtn.clicked()
        }
    }

    // M3E Connected Segmented Switcher
    CaptureModeSwitcher {
        width: parent.width
        widget: root.widget
        videoMode: root.videoMode
        isRecording: root.isRecording
    }

    // PHOTO MODE — M3E Grouped List Stacks
    Column {
        width: parent.width
        spacing: Theme.spacingS
        visible: !root.videoMode

        // Group 1: Primary Capture Modes (Region, Fullscreen, Window)
        Column {
            width: parent.width
            spacing: M3E.groupGap

            readonly property var items: root.config.modesFor(["region", "full", "window"])

            Repeater {
                model: parent.items

                delegate: CaptureMenuItem {
                    required property var modelData
                    required property int index
                    icon: modelData.icon
                    text: modelData.label
                    isFirst: index === 0
                    isLast: index === 2
                    rightClickAction: root.menuRightClickAction
                    onTriggered: action => root.run(modelData.value, action)
                }
            }
        }

        // Group 2: Advanced Capture Modes + Specific Output Accordion
        Column {
            width: parent.width
            spacing: M3E.groupGap

            readonly property var advItems: root.config.modesFor(["last", "scroll", "all"])

            Repeater {
                model: parent.advItems

                delegate: CaptureMenuItem {
                    required property var modelData
                    required property int index
                    icon: modelData.icon
                    text: modelData.label
                    isFirst: index === 0
                    isLast: false
                    rightClickAction: root.menuRightClickAction
                    onTriggered: action => root.run(modelData.value, action)
                }
            }

            // Specific Output Accordion Row
            Rectangle {
                id: outputHeader
                width: parent.width
                height: 40
                color: outputMouse.containsMouse ? Theme.secondaryContainer : Theme.surfaceContainerHigh

                readonly property bool isBottomItem: !root.outputExpanded
                topLeftRadius: outputMouse.pressed ? (Theme.cornerRadiusS ?? 8) : (outputMouse.containsMouse ? height / 2 : M3E.innerR)
                topRightRadius: outputMouse.pressed ? (Theme.cornerRadiusS ?? 8) : (outputMouse.containsMouse ? height / 2 : M3E.innerR)
                bottomLeftRadius: outputMouse.pressed ? (Theme.cornerRadiusS ?? 8) : (outputMouse.containsMouse ? height / 2 : (isBottomItem ? M3E.outerR : M3E.innerR))
                bottomRightRadius: outputMouse.pressed ? (Theme.cornerRadiusS ?? 8) : (outputMouse.containsMouse ? height / 2 : (isBottomItem ? M3E.outerR : M3E.innerR))

                Behavior on topLeftRadius {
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
                Behavior on bottomLeftRadius {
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
                        duration: M3E.effectsMs
                    }
                }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.right: parent.right
                    anchors.rightMargin: 36
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spacingS

                    Rectangle {
                        width: outputMouse.containsMouse || root.outputExpanded ? 34 : 28
                        height: 26
                        radius: outputMouse.pressed ? 6 : (outputMouse.containsMouse ? 10 : height / 2)
                        color: outputMouse.containsMouse || root.outputExpanded ? Theme.primary : Theme.surfaceContainerHighest
                        anchors.verticalCenter: parent.verticalCenter

                        Behavior on width {
                            NumberAnimation {
                                duration: M3E.spatialFastMs
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: M3E.curveFastSpatial
                            }
                        }

                        DIcon {
                            anchors.centerIn: parent
                            name: "display_settings"
                            size: Theme.iconSizeSmall
                            color: outputMouse.containsMouse || root.outputExpanded ? Theme.onPrimary : Theme.surfaceText
                        }
                    }

                    StyledText {
                        text: I18n.trFor("quickCapture", "Specific Output")
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: outputMouse.containsMouse || root.outputExpanded ? Font.Bold : Font.Medium
                        color: outputMouse.containsMouse ? Theme.onSecondaryContainer : Theme.surfaceText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                DIcon {
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.outputExpanded ? "expand_less" : "expand_more"
                    size: Theme.iconSizeSmall
                    color: outputMouse.containsMouse ? Theme.onSecondaryContainer : Theme.surfaceVariantText
                }

                MouseArea {
                    id: outputMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!root.daemon)
                            return;
                        root.outputExpanded = !root.outputExpanded;
                        if (root.outputExpanded)
                            root.daemon.refreshOutputs();
                    }
                }
            }

            Repeater {
                model: root.outputExpanded ? (root.daemon?.outputs ?? []) : []

                delegate: CaptureMenuItem {
                    required property var modelData
                    required property int index
                    height: 36
                    icon: "monitor"
                    text: modelData.name + "  (" + modelData.width + "×" + modelData.height + ")"
                    isFirst: false
                    isLast: index === (root.daemon?.outputs ?? []).length - 1
                    rightClickAction: root.menuRightClickAction
                    onTriggered: action => {
                        const targetOutput = modelData.name;
                        root.run("output", action, targetOutput);
                        root.outputExpanded = false;
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 36
                visible: root.outputExpanded && (root.daemon?.outputs ?? []).length === 0
                color: Theme.surfaceContainerHigh
                topLeftRadius: M3E.innerR
                topRightRadius: M3E.innerR
                bottomLeftRadius: M3E.outerR
                bottomRightRadius: M3E.outerR

                StyledText {
                    anchors.centerIn: parent
                    text: I18n.trFor("quickCapture", "No output available")
                    font.pixelSize: Theme.fontSizeSmall
                    font.italic: true
                    color: Theme.surfaceVariantText
                }
            }
        }

        // Group 3: Import Sources (Clipboard, Select File)
        Column {
            width: parent.width
            spacing: M3E.groupGap

            Repeater {
                model: root.config.modesFor(["clipboard", "selectFile"])

                delegate: CaptureMenuItem {
                    required property var modelData
                    required property int index
                    icon: modelData.icon
                    text: modelData.label
                    isFirst: index === 0
                    isLast: index === 1
                    rightClickAction: root.menuRightClickAction
                    onTriggered: action => root.run(modelData.value, action)
                }
            }
        }
    }

    // VIDEO MODE — M3E Grouped Card Stacks
    Column {
        width: parent.width
        spacing: Theme.spacingS
        visible: root.videoMode

        // ACTIVE RECORDING STATE
        ActiveRecordingStack {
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
        }

        // IDLE RECORDING STATE
        Column {
            width: parent.width
            spacing: Theme.spacingS
            visible: !root.isRecording

            // Record Mode Stack
            Column {
                width: parent.width
                spacing: M3E.groupGap

                Repeater {
                    model: root.config.recordModes

                    delegate: CaptureMenuItem {
                        required property var modelData
                        required property int index
                        icon: modelData.icon
                        text: modelData.label
                        isFirst: index === 0
                        isLast: index === 2
                        showPin: false
                        onTriggered: root.runRecording(modelData.value)
                    }
                }
            }

            // Audio & Format Stack
            Column {
                width: parent.width
                spacing: M3E.groupGap

                // Microphone Card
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

                // System Audio Card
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

                // Output Format Card
                Rectangle {
                    width: parent.width
                    height: 40
                    color: Theme.surfaceContainerHigh
                    topLeftRadius: M3E.innerR
                    topRightRadius: M3E.innerR
                    bottomLeftRadius: M3E.outerR
                    bottomRightRadius: M3E.outerR

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.spacingM
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingXS

                        DIcon {
                            name: "movie"
                            size: 15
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
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: fmtBadge.implicitWidth + Theme.spacingM * 2
                        height: 26
                        radius: height / 2
                        color: Theme.secondaryContainer

                        StyledText {
                            id: fmtBadge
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
    }

    // Bottom Connected Utility Footer (Folder, History & Settings)
    Row {
        width: parent.width
        height: 36
        spacing: M3E.groupGap

        ConnectedFooterButton {
            isFirst: true
            width: (parent.width - parent.spacing * 2 - settingsFooterBtn.width) / 2
            iconName: "folder"
            label: I18n.trFor("quickCapture", "Folder")
            onClicked: {
                root.widget.closePopout();
                root.daemon?.openFolder(root.videoMode ? "video" : "photo");
            }
        }

        ConnectedFooterButton {
            width: (parent.width - parent.spacing * 2 - settingsFooterBtn.width) / 2
            iconName: "history"
            label: I18n.trFor("quickCapture", "History")
            onClicked: {
                root.widget.closePopout();
                root.daemon?.showHistoryCarousel();
            }
        }

        ConnectedFooterButton {
            id: settingsFooterBtn
            isLast: true
            width: 40
            iconName: "settings"
            onClicked: {
                root.widget.closePopout();
                PopoutService.openSettingsWithTab("plugin:quickCapture");
            }
        }
    }
}
