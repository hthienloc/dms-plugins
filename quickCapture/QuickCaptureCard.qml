import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Modules.DDash
import "./components/bar"

DashCardComponent {
    id: root

    readonly property var daemon: PluginService.pluginDaemonInstances[root.pluginId] ?? null
    readonly property var recorder: daemon?.recordingController ?? null
    readonly property bool isRecording: daemon?.isRecording ?? false
    readonly property bool isPaused: recorder?.isPaused ?? false
    readonly property string durationText: recorder ? recorder.formatDuration(recorder.recordingSeconds) : "00:00"

    readonly property bool tall: height >= DashMetrics.gridRowUnit * 2

    // Responsive button count based on available content width
    readonly property int buttonCount: {
        const avail = width - pad * 2;
        if (avail < 160)
            return 2;
        if (avail < 260)
            return 4;
        if (avail < 340)
            return 5;
        return 6;
    }

    readonly property var compactIdleActions: [
        { icon: "crop_free", variant: "filled", accent: true, tooltip: I18n.trFor("quickCapture", "Capture Region"), minCount: 0, run: () => root.daemon?.capture("region", "edit", "", false) },
        { icon: "crop_square", variant: "tonal", accent: false, tooltip: I18n.trFor("quickCapture", "Capture Window"), minCount: 3, run: () => root.daemon?.capture("window", "edit", "", false) },
        { icon: "fullscreen", variant: "tonal", accent: false, tooltip: I18n.trFor("quickCapture", "Capture Fullscreen"), minCount: 4, run: () => root.daemon?.capture("full", "edit", "", false) },
        { icon: "restart_alt", variant: "tonal", accent: false, tooltip: I18n.trFor("quickCapture", "Last Region"), minCount: 5, run: () => root.daemon?.capture("last", "edit", "", false) },
        { icon: "videocam", variant: "tonal", accent: false, tooltip: I18n.trFor("quickCapture", "Record Region"), minCount: 0, run: () => root.daemon?.record("region", "", false) },
        { icon: "more_horiz", variant: "standard", accent: false, tooltip: I18n.trFor("quickCapture", "More Options"), minCount: 6, run: () => root.daemon?.openMenu() }
    ]

    readonly property var tallIdleRow1Actions: [
        { icon: "crop_free", variant: "filled", accent: true, tooltip: I18n.trFor("quickCapture", "Capture Region"), run: () => root.daemon?.capture("region", "edit", "", false) },
        { icon: "crop_square", variant: "tonal", accent: false, tooltip: I18n.trFor("quickCapture", "Capture Window"), run: () => root.daemon?.capture("window", "edit", "", false) },
        { icon: "fullscreen", variant: "tonal", accent: false, tooltip: I18n.trFor("quickCapture", "Capture Fullscreen"), run: () => root.daemon?.capture("full", "edit", "", false) },
        { icon: "restart_alt", variant: "tonal", accent: false, tooltip: I18n.trFor("quickCapture", "Last Region"), run: () => root.daemon?.capture("last", "edit", "", false) }
    ]

    readonly property var tallIdleRow2Actions: [
        { icon: "videocam", variant: "tonal", accent: false, tooltip: I18n.trFor("quickCapture", "Record Region"), run: () => root.daemon?.record("region", "", false) },
        { icon: "desktop_windows", variant: "tonal", accent: false, tooltip: I18n.trFor("quickCapture", "Record Screen"), run: () => root.daemon?.record("screen", "", false) },
        { icon: "content_paste", variant: "tonal", accent: false, tooltip: I18n.trFor("quickCapture", "From Clipboard"), run: () => root.daemon?.fromClipboard("edit") },
        { icon: "more_horiz", variant: "standard", accent: false, tooltip: I18n.trFor("quickCapture", "More Options"), run: () => root.daemon?.openMenu() }
    ]

    opensTab: false
    clickable: false
    focusTarget: idleRowRepeater.count > 0 ? idleRowRepeater.itemAt(0) : null
    tone: options.tone ?? (root.isRecording ? "error" : "")
    title: ""

    function runAfterDashClosed(action) {
        const dash = PopoutService.dankDashPopout;
        if (!dash || (!dash.dashVisible && !dash.shouldBeVisible && !dash.isClosing)) {
            action();
            return;
        }
        dash.dashVisible = false;
        if (typeof dash.instantClose === "function") {
            dash.instantClose();
        } else {
            PopoutService.closeDankDash();
        }
        Qt.callLater(action);
    }

    // Active Recording View
    Item {
        anchors.fill: parent
        visible: root.isRecording

        Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingS

            RecordingDot {
                dotSize: 14
                paused: root.isPaused
                blink: root.isRecording && root.live
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                text: root.durationText
                font.pixelSize: Theme.fontSizeXLarge
                font.weight: Theme.fontWeightBold
                font.family: Theme.monoFontFamily
                color: root.contentColor
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        RecordingTransport {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            recorder: root.recorder
            buttonSize: Math.min(parent.height, 48)
            iconSize: 24
            filled: true
            showCancel: true
        }
    }

    // Idle Mode: Standard 1-Row View (Auto-scales to fill available card space)
    Item {
        anchors.fill: parent
        visible: !root.isRecording && !root.tall

        Row {
            id: buttonRow
            anchors.fill: parent
            spacing: Theme.spacingS

            readonly property int count: root.buttonCount
            readonly property real btnWidth: Math.floor((width - spacing * (count - 1)) / count)
            readonly property real btnHeight: Math.min(height, 56)

            Repeater {
                id: idleRowRepeater
                model: root.compactIdleActions

                delegate: DIconButton {
                    required property var modelData
                    visible: buttonRow.count >= modelData.minCount
                    iconName: modelData.icon
                    size: "m"
                    variant: modelData.variant
                    containerColor: modelData.accent ? root.accentColor : Theme.secondaryContainer
                    contentColor: modelData.accent ? root.onAccentColor : Theme.onSecondaryContainer
                    width: buttonRow.btnWidth
                    height: buttonRow.btnHeight
                    buttonSize: buttonRow.btnHeight
                    iconSize: 24
                    anchors.verticalCenter: parent.verticalCenter
                    tooltipText: modelData.tooltip
                    onClicked: root.runAfterDashClosed(modelData.run)
                }
            }
        }
    }

    // Idle Mode: Multi-Row View (Tall mode: h >= 2)
    Column {
        id: tallCol
        anchors.fill: parent
        visible: !root.isRecording && root.tall
        spacing: Theme.spacingS

        readonly property real rowHeight: Math.floor((height - spacing) / 2)
        readonly property real btnHeight: Math.min(rowHeight, 64)

        Repeater {
            model: [root.tallIdleRow1Actions, root.tallIdleRow2Actions]

            delegate: Row {
                id: tallRow
                required property var modelData
                width: tallCol.width
                height: tallCol.rowHeight
                spacing: Theme.spacingS

                readonly property real btnWidth: Math.floor((width - spacing * 3) / 4)

                Repeater {
                    model: tallRow.modelData

                    delegate: DIconButton {
                        required property var modelData
                        iconName: modelData.icon
                        size: "m"
                        variant: modelData.variant
                        containerColor: modelData.accent ? root.accentColor : Theme.secondaryContainer
                        contentColor: modelData.accent ? root.onAccentColor : Theme.onSecondaryContainer
                        width: tallRow.btnWidth
                        height: tallCol.btnHeight
                        buttonSize: tallCol.btnHeight
                        iconSize: 26
                        anchors.verticalCenter: parent.verticalCenter
                        tooltipText: modelData.tooltip
                        onClicked: root.runAfterDashClosed(modelData.run)
                    }
                }
            }
        }
    }
}
