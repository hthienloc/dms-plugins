import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Modules.Plugins
import "./shared"
import "./services"

DesktopPluginComponent {
    id: root
    pluginId: "bongoCat"
    pluginService: PluginService

    minWidth: 100
    minHeight: 80

    // Settings: use getData() so when a new desktop widget is created,
    // it seamlessly inherits the current global settings from the bar widget / popout
    // until explicitly overridden in the widget editor.
    readonly property real backgroundOpacity: (getData("desktopBackgroundOpacity", 0)) / 100.0
    readonly property bool showMetrics: getData("desktopShowMetrics", false)
    readonly property int metricsWindowSec: getData("metricsWindowSec", 60)

    readonly property string catSkin: getData("catSkin", "classic")
    readonly property string pixelSkinColor: getData("pixelSkinColor", "white")
    readonly property string catColorMode: getData("catColorMode", getData("activeColor", false) === true ? "primary" : "classic")
    readonly property string catCustomColor: {
        const c = getData("catCustomColor", "primary");
        if (!c) return "primary";
        if (typeof c === "string") return c;
        if (typeof c === "object" && c.hex) return String(c.hex);
        return "primary";
    }
    readonly property bool enableBlinking: getData("enableBlinking", true)
    readonly property bool mouseEnabled: getData("mouseEnabled", false)
    readonly property bool soundEnabled: getData("soundEnabled", false)
    readonly property bool soundOnMouse: getData("soundOnMouse", false)
    readonly property int soundVolume: getData("soundVolume", 60)
    readonly property string soundProfile: getData("soundProfile", "bongo")
    readonly property real _soundVol: Math.max(0, Math.min(1, soundVolume / 100))
    readonly property string selectedDevicePath: getData("selectedDevicePath", "all")
    readonly property int waitingTimeout: (getData("waitingTimeout", 5)) * 1000
    readonly property int pawHoldTime: getData("pawHoldTime", 0)
    readonly property bool doubleSlam: getData("doubleSlam", true)
    readonly property bool classicIdle: getData("classicIdle", false)

    BongoCatController {
        id: catCtrl
        selectedDevicePath: root.selectedDevicePath
        mouseEnabled: root.mouseEnabled
        waitingTimeout: root.waitingTimeout
        pawHoldTime: root.pawHoldTime
        doubleSlam: root.doubleSlam
        classicIdle: root.classicIdle
        enableBlinking: root.enableBlinking
        catSkin: root.catSkin
        pixelSkinColor: root.pixelSkinColor
        catColorMode: root.catColorMode
        catCustomColor: root.catCustomColor
        soundEnabled: root.soundEnabled
        soundOnMouse: root.soundOnMouse
        soundProfile: root.soundProfile
        soundVolume: root._soundVol
        showMetrics: root.showMetrics
        metricsWindowSec: root.metricsWindowSec
    }

    FontLoader {
        id: bongoFont
        source: "./assets/bongocat-Regular.otf"
    }

    readonly property real catGlyphPixelSize: Math.max(24, Math.min(desktopCatContainer.width * 0.75, desktopCatContainer.height * (root.showMetrics ? 0.7 : 0.85)))

    // UI Content
    StyledRect {
        id: backgroundRect
        anchors.fill: parent
        radius: Theme.cornerRadius
        color: Theme.withAlpha(Theme.surface, root.backgroundOpacity)
        border.color: Theme.withAlpha(Theme.outline, root.backgroundOpacity > 0 ? 0.2 : 0)
        border.width: 1
    }

    Item {
        anchors.fill: parent
        anchors.margins: root.backgroundOpacity > 0 ? Theme.spacingS : 0

        ColumnLayout {
            anchors.fill: parent
            spacing: Theme.spacingXS

            Item {
                id: desktopCatContainer
                Layout.fillWidth: true
                Layout.fillHeight: true

                BongoCatView {
                    anchors.centerIn: parent
                    skin: root.catSkin
                    glyphText: catCtrl.currentCatGlyph
                    fontFamily: bongoFont.name
                    targetPixelSize: root.catGlyphPixelSize
                    catColor: catCtrl.resolvedCatColor
                    catOpacity: catCtrl.forceSleep ? 0.5 : 1.0
                    spriteSource: catCtrl.activeSpriteSource
                }
            }

            // Optional metrics readout
            StyledText {
                visible: root.showMetrics
                Layout.alignment: Qt.AlignHCenter
                text: catCtrl.liveWpm + " WPM · " + catCtrl.cleanPercent + "%"
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.DemiBold
                color: Theme.surfaceText
                opacity: catCtrl.forceSleep ? 0.5 : 0.9
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    catCtrl.forceSleep = !catCtrl.forceSleep;
                }
            }
        }
    }
}
