import QtQuick
import qs.Common
import qs.DCommon.Widgets

Grid {
    id: root

    property var recorder: null
    property bool vertical: false
    property int buttonSize: 34
    property int iconSize: 18
    property bool filled: false
    property bool showCancel: true
    property bool externalTooltip: false
    readonly property bool paused: recorder?.isPaused ?? false

    signal actionTriggered(string action)
    signal buttonEntered(Item button, string text)
    signal buttonExited

    readonly property bool pauseSupported: (root.recorder && root.recorder.isPauseSupported !== undefined) ? root.recorder.isPauseSupported : true
    readonly property int visibleButtonCount: Math.max(1, (pauseSupported ? 1 : 0) + 1 + (showCancel ? 1 : 0))

    columns: vertical ? 1 : visibleButtonCount
    spacing: filled ? Theme.spacingXS : Theme.spacingM
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter

    component TransportButton: DActionButton {
        id: btn

        property string label: ""

        buttonSize: root.buttonSize
        iconSize: root.iconSize
        tooltipText: root.externalTooltip ? null : label
        Accessible.name: label
        onEntered: if (root.externalTooltip)
            root.buttonEntered(btn, label)
        onExited: if (root.externalTooltip)
            root.buttonExited()
        onLabelChanged: if (root.externalTooltip && hovered)
            root.buttonEntered(btn, label)
    }

    TransportButton {
        visible: root.pauseSupported
        width: visible ? root.buttonSize : 0
        implicitWidth: visible ? root.buttonSize : 0
        iconName: root.paused ? "play_arrow" : "pause"
        backgroundColor: root.filled ? (root.paused ? Theme.withAlpha(Theme.primary, 0.1) : Theme.primary) : "transparent"
        iconColor: root.filled && !root.paused ? Theme.background : Theme.primary
        label: root.paused ? I18n.trFor("quickCapture", "Resume") : I18n.trFor("quickCapture", "Pause")
        onClicked: {
            root.actionTriggered("pause");
            root.recorder?.pauseRecording();
        }
    }

    TransportButton {
        iconName: "stop"
        backgroundColor: root.filled ? Theme.error : "transparent"
        iconColor: root.filled ? Theme.background : Theme.error
        label: I18n.trFor("quickCapture", "Stop & Save")
        onClicked: {
            root.actionTriggered("stop");
            root.recorder?.stopRecording();
        }
    }

    TransportButton {
        visible: root.showCancel
        width: visible ? root.buttonSize : 0
        implicitWidth: visible ? root.buttonSize : 0
        iconName: "close"
        backgroundColor: root.filled ? Theme.withAlpha(Theme.surfaceVariantText, 0.16) : "transparent"
        iconColor: Theme.surfaceVariantText
        label: I18n.trFor("quickCapture", "Cancel")
        onClicked: {
            root.actionTriggered("cancel");
            root.recorder?.cancelRecording();
        }
    }
}
