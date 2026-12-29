import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../../shared"

Column {
    id: root

    required property var widget
    required property var recorder
    property bool isRecording: false
    property bool recordingIsGif: false
    property string targetIcon: "fullscreen"
    property string targetText: ""
    property string micLabel: ""
    property string audioLabel: ""
    property string formatText: ""
    property real outerR: M3E.outerR
    property real innerR: M3E.innerR
    property real heroHeight: 0
    property real telemetryHeight: 0
    property int durationFontSize: Theme.fontSizeLarge
    property int transportButtonSize: 34
    property real telemetrySpacing: Theme.spacingXS

    width: parent.width
    spacing: M3E.groupGap

    // Top Hero Card
    Rectangle {
        width: parent.width
        height: root.heroHeight > 0 ? root.heroHeight : (activeHeroColumn.implicitHeight + Theme.spacingM * 2)
        color: root.widget.isPaused ? Theme.withAlpha(Theme.warning, 0.14) : Theme.errorContainer
        topLeftRadius: root.outerR
        topRightRadius: root.outerR
        bottomLeftRadius: root.innerR
        bottomRightRadius: root.innerR

        Column {
            id: activeHeroColumn
            anchors.centerIn: root.heroHeight > 0 ? parent : undefined
            anchors.left: root.heroHeight > 0 ? undefined : parent.left
            anchors.right: root.heroHeight > 0 ? undefined : parent.right
            anchors.top: root.heroHeight > 0 ? undefined : parent.top
            anchors.margins: root.heroHeight > 0 ? 0 : Theme.spacingM
            spacing: Theme.spacingS

            Row {
                spacing: Theme.spacingS
                anchors.horizontalCenter: parent.horizontalCenter

                RecordingDot {
                    dotSize: 10
                    paused: root.widget.isPaused
                    blink: root.isRecording && root.widget.blinkRecordDot
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    text: (root.widget.isPaused ? I18n.trFor("quickCapture", "Paused") : I18n.trFor("quickCapture", "Recording")).toUpperCase()
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Bold
                    color: root.widget.isPaused ? Theme.warning : Theme.error
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    text: root.widget.durationText
                    font.pixelSize: root.durationFontSize
                    font.weight: Font.Bold
                    font.features: {
                        "tnum": 1
                    }
                    color: Theme.surfaceText
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            RecordingTransport {
                anchors.horizontalCenter: parent.horizontalCenter
                recorder: root.recorder
                buttonSize: root.transportButtonSize
                iconSize: Theme.iconSize
                filled: true
                onActionTriggered: action => {
                    if (action !== "pause")
                        root.widget.closePopout();
                }
            }
        }
    }

    // Bottom Telemetry Card
    Rectangle {
        width: parent.width
        height: root.telemetryHeight > 0 ? root.telemetryHeight : (activeTelemetryColumn.implicitHeight + Theme.spacingM * 2)
        color: Theme.surfaceContainerHigh
        topLeftRadius: root.innerR
        topRightRadius: root.innerR
        bottomLeftRadius: root.outerR
        bottomRightRadius: root.outerR

        Column {
            id: activeTelemetryColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: root.telemetrySpacing

            InfoRow {
                icon: root.targetIcon
                label: I18n.trFor("quickCapture", "Display")
                value: root.targetText
                accent: true
            }

            InfoRow {
                readonly property bool on: !root.recordingIsGif && (root.recorder?.recordMic ?? false)
                icon: on ? "mic" : "mic_off"
                label: I18n.trFor("quickCapture", "Microphone")
                value: on ? root.micLabel : I18n.trFor("quickCapture", "Off")
                accent: on
            }

            InfoRow {
                readonly property bool on: !root.recordingIsGif && (root.recorder?.recordAudio ?? false)
                icon: on ? "volume_up" : "volume_off"
                label: I18n.trFor("quickCapture", "Audio")
                value: on ? root.audioLabel : I18n.trFor("quickCapture", "Off")
                accent: on
            }

            InfoRow {
                icon: "movie"
                label: I18n.trFor("quickCapture", "Output Format")
                value: root.formatText
                accent: true
            }
        }
    }
}
