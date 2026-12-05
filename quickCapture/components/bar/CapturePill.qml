import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets
import "../core/Defaults.js" as Defaults

Item {
    id: root

    required property var widget
    property bool vertical: false
    readonly property bool isRecording: widget.isRecording
    readonly property bool isPaused: widget.isPaused
    readonly property string statusLocation: Defaults.get(widget.pluginData, "recordingStatusLocation")
    readonly property bool showRecordingStatus: root.isRecording && (root.statusLocation !== "floating")
    readonly property bool showRecordingDot: Defaults.get(widget.pluginData, "showRecordingDot")
    readonly property bool showRecordingTimer: Defaults.get(widget.pluginData, "showRecordingTimer")
    readonly property bool showRecordingControls: Defaults.get(widget.pluginData, "showRecordingControls")
    readonly property int visibleStatusParts: (root.showRecordingDot ? 1 : 0) + (root.showRecordingTimer ? 1 : 0) + (root.showRecordingControls ? 1 : 0)
    readonly property bool showExpandedStatus: root.showRecordingStatus && root.visibleStatusParts > 0
    readonly property int effectiveIconSize: root.widget.iconSize > 0 ? root.widget.iconSize : Theme.iconSizeSmall
    property bool draggingOver: false
    property Item _hoveredButton: null
    property string _hoveredTooltipText: ""

    onVisibleChanged: if (!visible)
        hideButtonTooltip()
    onShowExpandedStatusChanged: if (!showExpandedStatus)
        hideButtonTooltip()

    function showButtonTooltip(button, text) {
        if (!button || !text || !root.visible || !root.widget.surfaceLive) {
            hideButtonTooltip();
            return;
        }
        const same = _hoveredButton === button;
        _hoveredButton = button;
        _hoveredTooltipText = text;
        if (same && buttonTooltip.shown)
            _presentButtonTooltip();
        else
            tooltipTimer.restart();
    }

    function hideButtonTooltip() {
        tooltipTimer.stop();
        _hoveredButton = null;
        _hoveredTooltipText = "";
        buttonTooltip.hide();
    }

    function _presentButtonTooltip() {
        const anchor = root.widget.pillAnchor();
        if (!anchor || !_hoveredButton || !_hoveredTooltipText || !_hoveredButton.visible || !root.visible || !root.widget.surfaceLive)
            return;
        buttonTooltip.text = _hoveredTooltipText;
        const edge = root.widget.axis?.edge ?? (root.vertical ? (root.widget.barConfig?.position === 3 ? "right" : "left") : (root.widget.barConfig?.position === 1 ? "bottom" : "top"));
        if (root.vertical) {
            const pos = _hoveredButton.mapToItem(null, _hoveredButton.width / 2, _hoveredButton.height / 2);
            const isLeft = edge === "left";
            buttonTooltip.show(_hoveredTooltipText, anchor.trigger.x, pos.y, anchor.screen, isLeft, !isLeft);
            return;
        }
        const pos = _hoveredButton.mapToItem(null, _hoveredButton.width / 2, 0);
        const y = edge === "bottom" ? (anchor.trigger.y - buttonTooltip.tooltipHeight) : anchor.trigger.y;
        buttonTooltip.show(_hoveredTooltipText, pos.x, y, anchor.screen, false, false);
    }

    width: implicitWidth
    height: implicitHeight
    implicitWidth: vertical ? Math.max(effectiveIconSize, layout.implicitWidth) : (showExpandedStatus ? layout.implicitWidth : effectiveIconSize)
    implicitHeight: vertical ? layout.implicitHeight : (root.widget.surfaceContext?.kind === "dock" ? root.effectiveIconSize : Theme.iconSize)
    anchors.verticalCenter: vertical ? undefined : parent.verticalCenter
    anchors.horizontalCenter: vertical ? parent.horizontalCenter : undefined

    Behavior on implicitWidth {
        enabled: !root.vertical
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveDefaultSpatial
        }
    }

    Grid {
        id: layout
        anchors.centerIn: parent
        columns: root.vertical ? 1 : (root.showExpandedStatus ? root.visibleStatusParts : 1)
        spacing: root.showExpandedStatus ? (root.vertical ? Theme.spacingXS : Theme.spacingS) : 0
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        scale: root.draggingOver ? 1.2 : 1.0
        Behavior on scale {
            NumberAnimation {
                duration: Theme.shortDuration
                easing.type: Easing.OutBack
            }
        }

        DIcon {
            visible: !root.showExpandedStatus
            width: visible ? root.effectiveIconSize : 0
            implicitWidth: visible ? root.effectiveIconSize : 0
            name: root.widget.isDownloading ? "download" : (root.widget.widgetMode === "video" || root.isRecording ? "videocam" : "screenshot_region")
            size: root.effectiveIconSize
            color: root.isRecording ? (root.isPaused ? Theme.warning : Theme.error) : (root.draggingOver || root.widget.isActive || root.widget.isDownloading ? Theme.primary : Theme.surfaceText)
        }

        RecordingDot {
            visible: root.showExpandedStatus && root.showRecordingDot
            paused: root.isPaused
            blink: root.widget.blinkRecordDot
        }

        StyledText {
            visible: root.showExpandedStatus && root.showRecordingTimer
            text: root.vertical ? root.widget.durationText.split(":").join("\n") : root.widget.durationText
            color: root.isPaused ? Theme.warning : Theme.widgetTextColor
            font.pixelSize: Theme.barTextSize(root.widget.barThickness, root.widget.barConfig?.fontScale, root.widget.barConfig?.maximizeWidgetText)
            font.weight: Font.Medium
            font.features: {
                "tnum": 1
            }
            horizontalAlignment: Text.AlignHCenter
        }

        RecordingTransport {
            visible: root.showExpandedStatus && root.showRecordingControls
            recorder: root.widget.recorder
            vertical: root.vertical
            buttonSize: 24
            iconSize: 14
            filled: true
            showCancel: false
            externalTooltip: true
            onButtonEntered: (button, text) => root.showButtonTooltip(button, text)
            onButtonExited: root.hideButtonTooltip()
        }
    }

    Timer {
        id: tooltipTimer
        interval: Theme.tooltipDelay
        onTriggered: root._presentButtonTooltip()
    }

    DTooltip {
        id: buttonTooltip
    }

    DropArea {
        anchors.fill: parent
        onEntered: root.draggingOver = true
        onExited: root.draggingOver = false
        onDropped: drop => {
            root.draggingOver = false;
            root.widget.daemon?.handleDrop(drop);
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        visible: !root.isRecording
        onClicked: root.widget.runDefaultAction("middleClickAction")
    }
}
