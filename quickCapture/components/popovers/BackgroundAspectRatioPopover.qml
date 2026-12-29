import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Constants.js" as Constants

PopoverSurface {
    id: popoverRoot

    property string backgroundAspectRatio: "auto"
    property real customAspectRatio: 1.50
    property real customRatioMin: 0.50
    property real customRatioMax: 2.50
    property var presets: []
    signal changeBackgroundAspectRatio(string ratio)
    signal changeCustomAspectRatio(real ratio)

    readonly property bool customActive: backgroundAspectRatio === "custom"
    readonly property int _sliderMin: Math.round(customRatioMin * 100)
    readonly property int _sliderMax: Math.round(customRatioMax * 100)

    width: 220
    height: customActive ? Constants.customRatioPopoverHeight : Constants.popoverHeight
    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        onEntered: popoverRoot.open()
        onExited: popoverRoot.startCloseTimer()

        onWheel: (wheel) => {
            if (popoverRoot.customActive) {
                let step = wheel.angleDelta.y > 0 ? 5 : -5;
                let scaled = Math.round(popoverRoot.customAspectRatio * 100) + step;
                let newVal = Math.max(popoverRoot._sliderMin, Math.min(popoverRoot._sliderMax, scaled)) / 100.0;
                popoverRoot.changeCustomAspectRatio(newVal);
            }
        }

        Column {
            anchors.centerIn: parent
            spacing: Theme.spacingS
            width: parent.width - Theme.spacingS * 2

            Grid {
                columns: 4
                rows: 2
                spacing: Constants.gridSpacing
                anchors.horizontalCenter: parent.horizontalCenter

                Repeater {
                    model: popoverRoot.presets
                    delegate: DButton {
                        required property var modelData
                        readonly property bool isSelected: popoverRoot.backgroundAspectRatio === modelData.value
                        width: Constants.presetBtnWidth
                        minimumWidth: Constants.presetBtnWidth
                        buttonHeight: Constants.presetBtnHeight
                        horizontalPadding: 4
                        shape: "square"
                        text: modelData.label
                        backgroundColor: isSelected ? Theme.primary : Theme.withAlpha(Theme.surfaceVariant, 0.4)
                        textColor: isSelected ? Theme.onPrimary : Theme.surfaceVariantText
                        onClicked: popoverRoot.changeBackgroundAspectRatio(modelData.value)
                    }
                }
            }


            // Slider section (Visible only when custom is active)
            Item {
                id: sliderSection
                visible: popoverRoot.customActive
                width: parent.width
                height: Math.max(ratioText.implicitHeight, slider.implicitHeight, valueText.implicitHeight)

                StyledText {
                    id: ratioText
                    text: I18n.trFor("quickCapture", "Ratio")
                    font.pixelSize: Constants.fontSizeCompact
                    color: Theme.surfaceVariantText
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    id: valueText
                    text: popoverRoot.customAspectRatio.toFixed(2)
                    font.pixelSize: Constants.fontSizeCompact
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                }

                DSlider {
                    id: slider
                    minimum: popoverRoot._sliderMin
                    maximum: popoverRoot._sliderMax
                    step: 5
                    anchors.left: ratioText.right
                    anchors.right: valueText.left
                    anchors.leftMargin: Theme.spacingS
                    anchors.rightMargin: Theme.spacingS
                    showValue: false
                    onSliderValueChanged: val => popoverRoot.changeCustomAspectRatio(val / 100.0)
                    anchors.verticalCenter: parent.verticalCenter

                    Binding {
                        target: slider
                        property: "value"
                        value: Math.round(popoverRoot.customAspectRatio * 100)
                    }
                }
            }
        }
    }
}
