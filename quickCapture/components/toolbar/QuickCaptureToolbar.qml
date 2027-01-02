import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../.."
import "../background"
import "../core/Helpers.js" as Helpers
import "../core/Constants.js" as Constants

Rectangle {
    id: root

    property var pluginData: ({})
    CaptureConfig {
        id: config
        pluginData: root.pluginData
    }

    property string currentTool: "crop"
    property string activeToolType: currentTool
    property color currentColor: Theme.primary
    property int strokeWidth: 8
    property bool canUndo: false
    property bool canRedo: false
    property bool isVertical: false
    property bool showAnnotations: true
    property var floatingWindowControls: null
    readonly property bool showShortcutHints: root.pluginData["show_shortcut_hints"] ?? false

    property string backgroundMode: "none"
    property color backgroundSolidColor: Theme.primary
    property color backgroundGradientStart: Theme.primary
    property color backgroundGradientEnd: Theme.secondary
    property int backgroundGradientAngle: 45
    property int backgroundPadding: 40
    property int backgroundCornerRadius: 12
    property int backgroundShadowStrength: 0
    property string backgroundAspectRatio: "auto"

    property real customAspectRatio: 1.50
    property string backgroundAlignment: "center"
    property bool backgroundImageBlur: false
    property bool backgroundImageDim: false
    property int backgroundImageDimStrength: 28

    property string gradientActiveSlot: "start"
    property string backgroundColorPickingSlot: "none"
    readonly property bool hasBackground: root.backgroundMode !== "none"
    readonly property bool gradientLike: ["gradient", "radial", "conic"].includes(root.backgroundMode)

    signal changeBackgroundMode(string mode, var controlItem)
    signal changeBackgroundSolidColor(color col)
    signal changeBackgroundGradientStart(color col)
    signal changeBackgroundGradientEnd(color col)
    signal moreToolsClicked(var buttonItem)
    signal moreToolsButtonReady(var buttonItem)
    property var moreToolsButton: null
    signal backgroundControlHovered(string type, var controlItem)
    signal backgroundControlExited(string type)
    signal backgroundControlWheel(string type, int delta)
    signal autoColorBalanceRequested

    readonly property var toolbarPalette: {
        const isCustom = config.selectedPreset === "custom";
        const isAdaptive = config.selectedPreset === "adaptive";
        if (isCustom || isAdaptive) {
            const p1 = isAdaptive ? "primary" : (root.pluginData["toolbar_color_primary"] || "primary");
            const slot1 = p1 === "primary" ? Theme.primary : p1;
            return [slot1].concat(config.accentColors);
        }
        return [config.defaultAccentColors[0]].concat(config.accentColors);
    }

    signal toolSelected(string tool)
    signal colorSelected(var color, int index)
    signal customColorPickerRequested(var buttonItem)
    property int activeColorSlotIndex: 0
    signal strokeWidthSelected(int width)
    signal undoRequested
    signal redoRequested
    signal floatRequested
    signal saveRequested
    signal saveAsRequested

    MouseArea {
        anchors.fill: parent
        z: -1
        visible: root.floatingWindowControls !== null
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.SizeAllCursor
        onPressed: root.floatingWindowControls.tryStartMove()
    }
    signal copyRequested
    signal anonymousCopyRequested
    signal copyAndSaveRequested
    signal closeRequested
    signal annotationsToggled
    signal backgroundColorPickerRequested(color currentColor)
    signal backgroundEyedropperRequested(string slot)
    signal changeBackgroundImageBlur(bool enabled)
    signal changeBackgroundImageDim(bool enabled)

    readonly property color activeBackgroundColor: root.backgroundMode === "solid" ? root.backgroundSolidColor : (root.gradientActiveSlot === "start" ? root.backgroundGradientStart : root.backgroundGradientEnd)

    readonly property real maxAvailableWidth: parent ? Math.max(56, parent.width - Theme.spacingM * 2) : Number.MAX_VALUE
    readonly property real maxAvailableHeight: parent ? Math.max(56, parent.height - Theme.spacingM * 2) : Number.MAX_VALUE
    readonly property real desiredWidth: isVertical ? 56 : (contentLayout.width + Theme.spacingM * 2)
    readonly property real desiredHeight: isVertical ? (contentLayout.height + Theme.spacingM * 2) : 56

    width: isVertical ? 56 : Math.min(desiredWidth, maxAvailableWidth)
    height: isVertical ? Math.min(desiredHeight, maxAvailableHeight) : 56
    radius: Theme.cornerRadius

    readonly property bool showBorder: root.pluginData["showToolbarBorder"] ?? false

    color: Theme.withAlpha(Theme.surfaceContainer, 0.95)
    border.color: showBorder ? Theme.primary : Theme.withAlpha(Theme.outline, 0.15)
    border.width: showBorder ? 1.5 : 1

    component ColorPaletteGrid: Grid {
        id: paletteGrid
        property var paletteModel: root.toolbarPalette
        property color activeColor: "transparent"
        property int activeSlotIndex: -1
        property int swatchSize: Constants.swatchSize
        property int swatchRadius: Constants.swatchRadius
        property int cols: 4
        property int gridSpacingValue: Constants.gridSpacing
        signal colorSelected(color col, int index)
        columns: cols
        rows: cols === 2 ? 4 : 2
        flow: cols === 2 ? Grid.TopToBottom : Grid.LeftToRight
        spacing: gridSpacingValue
        Repeater {
            model: paletteGrid.paletteModel
            delegate: Rectangle {
                width: paletteGrid.swatchSize
                height: paletteGrid.swatchSize
                radius: paletteGrid.swatchRadius
                color: modelData
                readonly property bool isActive: (paletteGrid.activeSlotIndex === -1 || paletteGrid.activeSlotIndex === index) && Helpers.colorEquals(paletteGrid.activeColor, modelData, Qt)
                border.color: isActive ? Theme.primary : Theme.withAlpha(Theme.outline, 0.3)
                border.width: isActive ? 2 : 1
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: paletteGrid.colorSelected(modelData, index)
                }
            }
        }
    }

    DFlickable {
        id: toolbarFlickable
        anchors.fill: parent
        anchors.leftMargin: root.isVertical ? 0 : Theme.spacingM
        anchors.rightMargin: root.isVertical ? 0 : Theme.spacingM
        anchors.topMargin: root.isVertical ? Theme.spacingM : 0
        anchors.bottomMargin: root.isVertical ? Theme.spacingM : 0
        clip: true
        fadeEdges: false
        showScrollBar: false
        wheelEnabled: false
        interactive: root.isVertical ? contentHeight > height : contentWidth > width
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: root.isVertical ? Flickable.VerticalFlick : Flickable.HorizontalFlick
        contentWidth: root.isVertical ? width : Math.max(width, contentLayout.width)
        contentHeight: root.isVertical ? Math.max(height, contentLayout.height) : height

        function clampScroll() {
            if (!interactive) {
                contentX = 0;
                contentY = 0;
                return;
            }
            const maxX = Math.max(0, contentWidth - width);
            const maxY = Math.max(0, contentHeight - height);
            contentX = Math.max(0, Math.min(maxX, contentX));
            contentY = Math.max(0, Math.min(maxY, contentY));
        }

        onWidthChanged: clampScroll()
        onHeightChanged: clampScroll()
        onContentWidthChanged: clampScroll()
        onContentHeightChanged: clampScroll()
        onInteractiveChanged: {
            if (!interactive) {
                contentX = 0;
                contentY = 0;
            }
        }

        Connections {
            target: root
            function onIsVerticalChanged() {
                toolbarFlickable.clampScroll();
            }
        }

        WheelHandler {
            enabled: toolbarFlickable.interactive
            onWheel: event => {
                const pixelDelta = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.pixelDelta.x;
                const angleDelta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                const delta = pixelDelta !== 0 ? pixelDelta : angleDelta * 0.5;
                if (root.isVertical) {
                    const maxY = Math.max(0, toolbarFlickable.contentHeight - toolbarFlickable.height);
                    toolbarFlickable.contentY = Math.max(0, Math.min(maxY, toolbarFlickable.contentY - delta));
                } else {
                    const maxX = Math.max(0, toolbarFlickable.contentWidth - toolbarFlickable.width);
                    toolbarFlickable.contentX = Math.max(0, Math.min(maxX, toolbarFlickable.contentX - delta));
                }
                event.accepted = true;
            }
        }

        Item {
            id: contentLayout
            width: toolbarLoader.item ? toolbarLoader.item.width : 0
            height: toolbarLoader.item ? toolbarLoader.item.height : 0
            x: root.isVertical ? (toolbarFlickable.width - width) / 2 : (toolbarFlickable.contentWidth > toolbarFlickable.width ? 0 : (toolbarFlickable.width - width) / 2)
            y: root.isVertical ? (toolbarFlickable.contentHeight > toolbarFlickable.height ? 0 : (toolbarFlickable.height - height) / 2) : (toolbarFlickable.height - height) / 2

            Loader {
                id: toolbarLoader
                anchors.centerIn: parent
                sourceComponent: {
                    if (root.currentTool === "background" || (root.currentTool === "colorpicker" && root.backgroundColorPickingSlot !== "none"))
                        return backgroundLayout;
                    return annotationLayout;
                }
                onSourceComponentChanged: {
                    toolbarFlickable.contentX = 0;
                    toolbarFlickable.contentY = 0;
                }
            }
        }
    }

    component ToolbarGrid: Grid {
        property int gap: Theme.spacingL
        columns: root.isVertical ? 1 : 100
        spacing: gap
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
    }

    component Divider: ToolbarSeparator {
        vertical: !root.isVertical
    }

    component SplitActionButton: Item {
        property alias iconName: button.iconName
        property alias tooltipText: button.tooltipText

        signal leftClicked
        signal rightClicked

        width: Constants.btnSize
        height: Constants.btnSize

        DActionButton {
            id: button
            anchors.fill: parent
            buttonSize: Constants.btnSize
            iconSize: Constants.iconSize
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    rightClicked();
                else
                    leftClicked();
            }
        }
    }

    Component {
        id: annotationLayout

        ToolbarGrid {
            AnnotationControls {
                compact: root.isVertical
                currentTool: root.currentTool
                showAnnotations: root.showAnnotations
                onToolSelected: tool => root.toolSelected(tool)
                onAnnotationsToggled: root.annotationsToggled()
            }

            Divider {}

            ToolButtonsControl {
                id: toolButtonsControl
                compact: root.isVertical
                toolButtons: config.toolButtons
                currentTool: root.currentTool
                showShortcutHints: root.showShortcutHints
                Component.onCompleted: {
                    root.moreToolsButton = toolButtonsControl.moreToolsButton;
                    root.moreToolsButtonReady(toolButtonsControl.moreToolsButton);
                }
                onToolSelected: tool => root.toolSelected(tool)
                onMoreToolsClicked: controlItem => {
                    root.moreToolsButton = controlItem;
                    root.moreToolsClicked(controlItem);
                }
            }

            Divider {}

            ColorPaletteGrid {
                activeColor: root.currentColor
                activeSlotIndex: root.activeColorSlotIndex
                swatchSize: root.isVertical ? Constants.swatchSizeVert : Constants.swatchSize
                swatchRadius: root.isVertical ? Constants.swatchRadiusVert : Constants.swatchRadius
                cols: root.isVertical ? 2 : 4
                gridSpacingValue: root.isVertical ? Constants.gridSpacing + 2 : Constants.gridSpacing
                onColorSelected: (col, idx) => root.colorSelected(col, idx)
            }

            ColorPickerControl {
                currentTool: root.currentTool
                onCustomPickerRequested: controlItem => root.customColorPickerRequested(controlItem)
                onDrawPickerRequested: root.toolSelected("colorpicker-draw")
            }

            Divider {
                visible: !root.isVertical
            }

            Row {
                visible: !root.isVertical
                spacing: Theme.spacingS
                readonly property var toolMeta: Constants.getToolMeta(root.activeToolType)

                StyledText {
                    text: root.strokeWidth + parent.toolMeta.unit
                    width: Constants.btnSize
                    horizontalAlignment: Text.AlignRight
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }

                DSlider {
                    id: widthSlider
                    minimum: parent.toolMeta.min
                    maximum: parent.toolMeta.max
                    step: parent.toolMeta.step
                    width: Constants.sliderWidth
                    height: Constants.btnSize
                    showValue: false
                    onSliderValueChanged: newValue => root.strokeWidthSelected(newValue)
                    anchors.verticalCenter: parent.verticalCenter

                    Binding {
                        target: widthSlider
                        property: "value"
                        value: root.strokeWidth
                    }
                }
            }

            Divider {
                visible: !root.isVertical
            }

            Row {
                visible: !root.isVertical
                spacing: Theme.spacingXS

                DActionButton {
                    iconName: "undo"
                    buttonSize: Constants.btnSize
                    iconSize: Constants.iconSize
                    enabled: root.canUndo
                    opacity: enabled ? 1.0 : 0.4
                    tooltipText: I18n.trFor("quickCapture", "Undo") + " (Ctrl+Z)"
                    onClicked: root.undoRequested()
                }

                DActionButton {
                    iconName: "redo"
                    buttonSize: Constants.btnSize
                    iconSize: Constants.iconSize
                    enabled: root.canRedo
                    opacity: enabled ? 1.0 : 0.4
                    tooltipText: I18n.trFor("quickCapture", "Redo") + " (Ctrl+Y / Ctrl+Shift+Z)"
                    onClicked: root.redoRequested()
                }
            }

            Divider {
                visible: !root.isVertical
            }

            Row {
                visible: !root.isVertical
                spacing: Theme.spacingXS

                DActionButton {
                    iconName: "push_pin"
                    buttonSize: Constants.btnSize
                    iconSize: Constants.iconSize
                    tooltipText: I18n.trFor("quickCapture", "Float Window") + " (Ctrl+F)"
                    onClicked: root.floatRequested()
                }

                SplitActionButton {
                    iconName: "content_copy"
                    tooltipText: I18n.trFor("quickCapture", "Copy") + " (Ctrl+C) · " + I18n.trFor("quickCapture", "Anonymous Copy") + " (Ctrl+Shift+C)"
                    onLeftClicked: root.copyRequested()
                    onRightClicked: root.anonymousCopyRequested()
                }

                SplitActionButton {
                    iconName: "save"
                    tooltipText: I18n.trFor("quickCapture", "Save") + " (Ctrl+S) · " + I18n.trFor("quickCapture", "Save As") + " (Ctrl+Shift+S)"
                    onLeftClicked: root.saveRequested()
                    onRightClicked: root.saveAsRequested()
                }

                DActionButton {
                    iconName: "done_all"
                    buttonSize: Constants.btnSize
                    iconSize: Constants.iconSize
                    tooltipText: I18n.trFor("quickCapture", "Copy & Save") + " (Enter)"
                    iconColor: Theme.primary
                    onClicked: root.copyAndSaveRequested()
                }
            }

            Divider {
                visible: !root.isVertical
            }

            DActionButton {
                visible: !root.isVertical
                iconName: "close"
                buttonSize: Constants.btnSize
                iconSize: Constants.iconSize
                iconColor: Theme.error
                tooltipText: I18n.trFor("quickCapture", "Discard & Close") + " (Esc)"
                onClicked: root.closeRequested()
            }
        }
    }

    Component {
        id: backgroundLayout

        ToolbarGrid {
            DActionButton {
                iconName: "arrow_back"
                buttonSize: Constants.btnSize
                iconSize: Constants.iconSize
                tooltipText: I18n.trFor("quickCapture", "Back to Annotation") + " (B)"
                onClicked: root.toolSelected("back")
            }

            Divider {}

            BackgroundPresetsControl {
                onHovered: controlItem => root.backgroundControlHovered("presets", controlItem)
                onExited: root.backgroundControlExited("presets")
            }

            Divider {}

            BackgroundModeSelectors {
                backgroundMode: root.backgroundMode
                isVertical: root.isVertical
                onChangeBackgroundMode: (mode, controlItem) => root.changeBackgroundMode(mode, controlItem)
            }

            Divider {}

            ToolbarGrid {
                gap: root.isVertical ? Theme.spacingS : Theme.spacingM

                BackgroundMetricControl {
                    id: paddingMetricControl
                    compact: root.isVertical
                    iconName: "padding"
                    valueText: root.isVertical ? String(root.backgroundPadding) : (root.backgroundPadding + "px")
                    onHovered: root.backgroundControlHovered("padding", paddingMetricControl)
                    onExited: root.backgroundControlExited("padding")
                    onWheeled: delta => root.backgroundControlWheel("padding", delta)
                }

                BackgroundMetricControl {
                    id: radiusMetricControl
                    compact: root.isVertical
                    iconName: "rounded_corner"
                    valueText: root.isVertical ? String(root.backgroundCornerRadius) : (root.backgroundCornerRadius + "px")
                    onHovered: root.backgroundControlHovered("radius", radiusMetricControl)
                    onExited: root.backgroundControlExited("radius")
                    onWheeled: delta => root.backgroundControlWheel("radius", delta)
                }

                BackgroundMetricControl {
                    id: shadowMetricControl
                    compact: root.isVertical
                    iconName: "blur_on"
                    valueText: root.isVertical ? String(root.backgroundShadowStrength) : (root.backgroundShadowStrength + "%")
                    onHovered: root.backgroundControlHovered("shadow", shadowMetricControl)
                    onExited: root.backgroundControlExited("shadow")
                    onWheeled: delta => root.backgroundControlWheel("shadow", delta)
                }

                BackgroundMetricControl {
                    id: angleMetricControl
                    visible: root.backgroundMode === "gradient" || root.backgroundMode === "conic"
                    compact: root.isVertical
                    iconName: "rotate_right"
                    valueText: root.isVertical ? String(root.backgroundGradientAngle) : (root.backgroundGradientAngle + "°")
                    onHovered: root.backgroundControlHovered("angle", angleMetricControl)
                    onExited: root.backgroundControlExited("angle")
                    onWheeled: delta => root.backgroundControlWheel("angle", delta)
                }

                AspectRatioControl {
                    id: aspectControl
                    backgroundAspectRatio: root.backgroundAspectRatio
                    customAspectRatio: root.customAspectRatio
                    compact: root.isVertical
                    onHovered: root.backgroundControlHovered("aspectRatio", aspectControl)
                    onExited: root.backgroundControlExited("aspectRatio")
                    onWheeled: delta => root.backgroundControlWheel("aspectRatio", delta)
                }

                AlignmentControl {
                    id: alignControl
                    backgroundAlignment: root.backgroundAlignment
                    compact: root.isVertical
                    onHovered: root.backgroundControlHovered("alignment", alignControl)
                    onExited: root.backgroundControlExited("alignment")
                }
            }

            Divider {
                opacity: root.hasBackground ? 1 : 0
                enabled: root.hasBackground
            }

            ToolbarGrid {
                id: colorGroup
                gap: Theme.spacingS
                opacity: root.hasBackground ? 1 : 0
                enabled: root.hasBackground

                BackgroundColorSelectors {
                    isVertical: root.isVertical
                    backgroundMode: root.backgroundMode
                    backgroundSolidColor: root.backgroundSolidColor
                    backgroundGradientStart: root.backgroundGradientStart
                    backgroundGradientEnd: root.backgroundGradientEnd
                    gradientActiveSlot: root.gradientActiveSlot
                    imageBlurEnabled: root.backgroundImageBlur
                    imageDimEnabled: root.backgroundImageDim
                    imageDimStrength: root.backgroundImageDimStrength
                    itemSize: 24
                    iconSize: 18
                    onSetGradientActiveSlot: slot => root.gradientActiveSlot = slot
                    onAutoColorBalanceRequested: root.autoColorBalanceRequested()
                    onColorPickerRequested: currentColor => root.backgroundColorPickerRequested(currentColor)
                    onEyedropperRequested: slot => root.backgroundEyedropperRequested(slot)
                    onImageBlurToggled: enabled => root.changeBackgroundImageBlur(enabled)
                    onImageDimToggled: enabled => root.changeBackgroundImageDim(enabled)
                    onImageDimControlHovered: controlItem => root.backgroundControlHovered("imageDim", controlItem)
                    onImageDimControlExited: root.backgroundControlExited("imageDim")
                    onImageDimControlWheel: delta => root.backgroundControlWheel("imageDim", delta)
                }

                ColorPaletteGrid {
                    visible: root.backgroundMode !== "image"
                    activeColor: root.activeBackgroundColor
                    activeSlotIndex: -1
                    swatchSize: root.isVertical ? Constants.swatchSizeVert : Constants.swatchSize
                    swatchRadius: root.isVertical ? Constants.swatchRadiusVert : Constants.swatchRadius
                    cols: root.isVertical ? 2 : 4
                    onColorSelected: col => {
                        if (root.backgroundMode === "solid") {
                            root.changeBackgroundSolidColor(col);
                            return;
                        }
                        if (!root.gradientLike)
                            return;
                        if (root.gradientActiveSlot === "start")
                            root.changeBackgroundGradientStart(col);
                        else
                            root.changeBackgroundGradientEnd(col);
                    }
                }
            }
        }
    }
}
