import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Modules.Plugins
import "./shared"
import "./services"
import "BongoOptions.js" as BongoOptions


PluginComponent {
    id: root
    pluginId: "bongoCat"
    pluginService: PluginService

    readonly property bool isDock: root.surfaceContext?.kind === "dock"
    readonly property int effectiveIconSize: isDock ? Math.max(root.iconSize, Math.round(root.widgetThickness * 0.65)) : (root.iconSize > 0 ? Math.max(root.iconSize, 24) : 24)
    readonly property int effectiveTextSize: root.textSize > 0 ? root.textSize : Theme.fontSizeSmall

    BongoCatController {
        id: catCtrl
        selectedDevicePath: root.selectedDevicePath
        mouseEnabled: root.mouseEnabled
        waitingTimeout: root.waitingTimeout
        pawHoldTime: root.pawHoldTime
        doubleSlam: root.doubleSlam
        classicIdle: root.classicIdle
        enableBlinking: root.enableBlinking
        live: root.surfaceLive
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

    readonly property alias catState: catCtrl.catState
    readonly property alias isBlinking: catCtrl.isBlinking
    readonly property alias isWaiting: catCtrl.isWaiting
    property alias forceSleep: catCtrl.forceSleep
    readonly property alias liveWpm: catCtrl.liveWpm
    readonly property alias cleanPercent: catCtrl.cleanPercent

    property var deviceOptions: ["All Keyboards (Auto)"]
    property var deviceMap: ({ "All Keyboards (Auto)": "all" })
    readonly property string selectedDevicePath: (pluginData && pluginData.selectedDevicePath !== undefined ? pluginData.selectedDevicePath : "all")

    // Surface silent input-monitor failures (missing CLI tool / missing
    // input group) instead of leaving the cat motionless without a hint.
    readonly property alias inputToolMissing: catCtrl.inputToolMissing
    readonly property alias notInInputGroup: catCtrl.notInInputGroup
    readonly property alias inputBroken: catCtrl.inputBroken
    readonly property bool mouseBroken: mouseEnabled && selectedDevicePath !== "all" && mouseToolMissing
    readonly property alias mouseToolMissing: catCtrl.mouseToolMissing

    onSelectedDevicePathChanged: {
        console.log("[BongoCat] Device selection changed to:", selectedDevicePath);
    }

    readonly property string selectedDeviceName: {
        for (let name in deviceMap) {
            if (deviceMap[name] === selectedDevicePath) return name;
        }
        return "All Keyboards (Auto)";
    }

    readonly property real catSize: ((pluginData && pluginData.catSizePercent !== undefined ? pluginData.catSizePercent : 100)) / 100.0
    readonly property int catYOffset: (pluginData && pluginData.catYOffset !== undefined ? pluginData.catYOffset : 0)
    readonly property bool enableBlinking: (pluginData && pluginData.enableBlinking !== undefined ? pluginData.enableBlinking : true)
    readonly property bool mouseEnabled: (pluginData && pluginData.mouseEnabled !== undefined ? pluginData.mouseEnabled : false)

    // --- Mouse interaction (roadmap item) ---
    // Keyboard, mouse buttons and scrolling each track their own paw state;
    // resolveCatState() merges them so no input source can clobber another
    // (e.g. releasing a key while a mouse button is still held).
    readonly property int waitingTimeout: ((pluginData && pluginData.waitingTimeout !== undefined ? pluginData.waitingTimeout : 5)) * 1000

    readonly property int pawHoldTime: (pluginData && pluginData.pawHoldTime !== undefined ? pluginData.pawHoldTime : 0)
    readonly property bool doubleSlam: (pluginData && pluginData.doubleSlam !== undefined ? pluginData.doubleSlam : true)
    readonly property bool classicIdle: (pluginData && pluginData.classicIdle !== undefined ? pluginData.classicIdle : false)
    // --- Cat color (roadmap: cat variants) ---
    // Permanent recolor of the cat. "classic" keeps the theme's default
    // black/white look, "primary" follows the system accent, "custom" uses a
    // user-picked hex. Migrated from the legacy boolean "activeColor".
    readonly property string catColorMode: {
        if (pluginData && pluginData.catColorMode !== undefined)
            return pluginData.catColorMode;
        // Legacy: the old on/off "Use Primary Color" toggle maps to primary.
        if (pluginData && pluginData.activeColor === true)
            return "primary";
        return "classic";
    }
    readonly property string catCustomColor: {
        const c = pluginData?.catCustomColor;
        if (!c) return "primary";
        if (typeof c === "string") return c;
        if (typeof c === "object" && c.hex) return String(c.hex);
        return "primary";
    }
    readonly property alias resolvedCatColor: catCtrl.resolvedCatColor

    function tr(key) {
        return I18n.trFor("bongoCat", key);
    }

    // Label/value mapping for the popout dropdown (DDropdown is label-based).
    readonly property var colorModeOptions: BongoOptions.labels(BongoOptions.COLOR_MODES, root.tr)
    function colorModeToLabel(m) { return BongoOptions.valueToLabel(BongoOptions.COLOR_MODES, m, root.tr); }
    function labelToColorMode(l) { return BongoOptions.labelToValue(BongoOptions.COLOR_MODES, l, root.tr); }

    // --- Typing metrics (roadmap item) ---
    // Optional WPM + correction-rate overlay. Only keystroke *timing* is counted;
    // no key contents are ever stored or logged. Numbers are computed over a
    // sliding 60s window so they reflect recent typing, not the whole session.
    readonly property bool showMetrics: (pluginData && pluginData.showMetrics !== undefined ? pluginData.showMetrics : false)
    readonly property bool metricsInBar: (pluginData && pluginData.metricsInBar !== undefined ? pluginData.metricsInBar : false)
    readonly property int metricsWindowSec: (pluginData && pluginData.metricsWindowSec !== undefined ? pluginData.metricsWindowSec : 60)

    function resetMetrics() {
        catCtrl.resetMetrics();
    }

    function saveSetting(key, value) {
        try {
            pluginService.savePluginData(pluginId, key, value);
            if (pluginData) pluginData[key] = value;
        } catch(e) {
            console.warn("[BongoCat] Failed to save setting:", key, e);
        }
    }

    FontLoader {
        id: bongoFont
        source: "./assets/bongocat-Regular.otf"
        onStatusChanged: {
            if (status === FontLoader.Error) {
                console.warn("[BongoCat] Failed to load font");
            }
        }
    }

    // --- Audio feedback (roadmap item): optional bongo-hit sounds ---
    // Playback lives in the BongoSoundService singleton so that on multi-monitor
    // setups (one widget instance per bar) a keypress plays a single click, not
    // one per monitor. Fired once per real key press — auto-repeat goes through
    // onKeyRepeat, so a held key clicks just once, like a real keyboard.
    readonly property bool soundEnabled: (pluginData && pluginData.soundEnabled !== undefined ? pluginData.soundEnabled : false)
    readonly property int soundVolume: (pluginData && pluginData.soundVolume !== undefined ? pluginData.soundVolume : 60)
    readonly property bool soundOnMouse: (pluginData && pluginData.soundOnMouse !== undefined ? pluginData.soundOnMouse : false)
    readonly property string soundProfile: (pluginData && pluginData.soundProfile !== undefined ? pluginData.soundProfile : "bongo")
    readonly property real _soundVol: Math.max(0, Math.min(1, soundVolume / 100))

    readonly property string catSkin: (pluginData && pluginData.catSkin !== undefined ? pluginData.catSkin : "classic")
    readonly property var skinOptions: BongoOptions.labels(BongoOptions.SKINS, root.tr)
    function skinToLabel(s) { return BongoOptions.valueToLabel(BongoOptions.SKINS, s, root.tr); }
    function labelToSkin(l) { return BongoOptions.labelToValue(BongoOptions.SKINS, l, root.tr); }

    readonly property string pixelSkinColor: (pluginData && pluginData.pixelSkinColor !== undefined ? pluginData.pixelSkinColor : "white")
    readonly property var pixelColorOptions: BongoOptions.labels(BongoOptions.PIXEL_COLORS, root.tr)
    function pixelColorToLabel(c) { return BongoOptions.valueToLabel(BongoOptions.PIXEL_COLORS, c, root.tr); }
    function labelToPixelColor(l) { return BongoOptions.labelToValue(BongoOptions.PIXEL_COLORS, l, root.tr); }

    readonly property alias activeSpriteSource: catCtrl.activeSpriteSource

    readonly property alias glyphMap: catCtrl.glyphMap
    readonly property alias currentCatGlyph: catCtrl.currentCatGlyph
    readonly property real catGlyphPixelSize: Math.round(root.effectiveIconSize * root.catSize)
    readonly property alias blinkGlyph: catCtrl.blinkGlyph
    readonly property alias sleepGlyph: catCtrl.sleepGlyph

    function fetchDevices() {
        InputDeviceScanner.scanKeyboardOptions("bongoCat.fetchDevices", "All Keyboards (Auto)", (res) => {
            let options = ["All Keyboards (Auto)"];
            let map = { "All Keyboards (Auto)": "all" };
            let seenPaths = new Set();
            seenPaths.add("all");

            for (let i = 1; i < res.options.length; i++) {
                const name = res.options[i].label;
                const path = res.options[i].value;
                if (seenPaths.has(path)) continue;
                seenPaths.add(path);

                let uniqueName = name;
                let counter = 2;
                while (options.includes(uniqueName)) {
                    uniqueName = name + " (" + counter + ")";
                    counter++;
                }
                options.push(uniqueName);
                map[uniqueName] = path;
            }
            root.deviceOptions = options;
            root.deviceMap = map;
        }, root);
    }

    // pluginData may still be empty when Component.onCompleted runs, so also
    // migrate whenever it (re)loads. migrateColorSetting() is idempotent.
    onPluginDataChanged: migrateColorSetting()
    Component.onCompleted: {
        fetchDevices();
        migrateColorSetting();
        // Instantiate the sound singleton up front so the WAVs are preloaded
        // and the first click isn't dropped while still loading.
        BongoSoundService.volume = _soundVol;
        BongoSoundService.soundProfile = soundProfile;
    }

    // One-time migration of the legacy boolean so the settings page and the
    // widget agree on the new tri-state color value.
    function migrateColorSetting() {
        if (pluginData && pluginData.catColorMode === undefined && pluginData.activeColor === true) {
            saveSetting("catColorMode", "primary");
        }
    }

    // Refresh devices when popout is triggered
    function triggerPopoutWithRefresh() {
        fetchDevices();
        root.triggerPopout();
    }

    horizontalBarPill: Component {
        Item {
            implicitWidth: root.isDock && !(root.showMetrics && root.metricsInBar)
                ? root.effectiveIconSize
                : Math.max(root.effectiveIconSize, pillContent.implicitWidth)
            implicitHeight: Math.max(root.effectiveIconSize, pillContent.implicitHeight)

            MouseArea {
                id: clickArea
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        root.forceSleep = !root.forceSleep;
                        console.log("[BongoCat] Right click - forceSleep:", root.forceSleep);
                        if (root.forceSleep) root.isWaiting = true;
                    } else {
                        root.triggerPopoutWithRefresh();
                    }
                }
                onPressAndHold: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        root.forceSleep = !root.forceSleep;
                        if (root.forceSleep) root.isWaiting = true;
                    }
                }
            }

            // Cat glyph plus an optional metrics readout. Grid switches between
            // side-by-side (horizontal bar) and stacked (vertical bar) so the
            // pill stays compact in either orientation.
            Grid {
                id: pillContent
                anchors.centerIn: parent
                columns: root.isVertical ? 1 : 2
                columnSpacing: Theme.spacingXS
                rowSpacing: 0
                horizontalItemAlignment: Grid.AlignHCenter
                verticalItemAlignment: Grid.AlignVCenter

                BongoCatView {
                    id: catContainer
                    skin: root.catSkin
                    glyphText: root.currentCatGlyph
                    fontFamily: bongoFont.name
                    targetPixelSize: root.catGlyphPixelSize
                    catColor: root.resolvedCatColor
                    catOpacity: root.forceSleep ? 0.5 : 1.0
                    spriteSource: root.activeSpriteSource
                    yOffset: root.catYOffset
                }

                StyledText {
                    visible: root.showMetrics && root.metricsInBar
                    text: root.liveWpm + " · " + root.cleanPercent + "%"
                    font.pixelSize: root.effectiveTextSize
                    color: root.forceSleep ? Theme.surfaceVariantText : Theme.surfaceText
                    opacity: root.forceSleep ? 0.5 : 1.0
                }
            }

            DIcon {
                visible: root.inputBroken
                name: "warning"
                size: Math.max(12, Math.round(root.effectiveIconSize * 0.6))
                color: Theme.error
                anchors.top: parent.top
                anchors.right: parent.right
            }
        }
    }

    verticalBarPill: horizontalBarPill

    popoutWidth: 320
    popoutHeight: 0 // auto from content

    popoutContent: Component {
        PopoutComponent {
            id: popout
            width: root.popoutWidth
            headerText: ""

            readonly property bool isActive: !root.isWaiting && !root.forceSleep
            readonly property var quickToggleModel: [
                { key: "enableBlinking", icon: "visibility", text: I18n.trFor("bongoCat", "Blink") },
                { key: "soundEnabled", icon: "volume_up", text: I18n.trFor("bongoCat", "Sound") },
                { key: "showMetrics", icon: "speed", text: I18n.trFor("bongoCat", "Stats") }
            ]

            function syncQuickToggles() {
                const selected = [];
                if (root.enableBlinking)
                    selected.push(quickToggleModel[0]);
                if (root.soundEnabled)
                    selected.push(quickToggleModel[1]);
                if (root.showMetrics)
                    selected.push(quickToggleModel[2]);
                quickToggleGroup.currentSelection = selected;
            }

            Component.onCompleted: syncQuickToggles()

            Connections {
                target: root
                function onEnableBlinkingChanged() { popout.syncQuickToggles(); }
                function onSoundEnabledChanged() { popout.syncQuickToggles(); }
                function onShowMetricsChanged() { popout.syncQuickToggles(); }
            }

            component DropdownCard: DCard {
                id: cardRoot
                property string iconName: ""
                property var options: []
                property string currentValue: ""
                property Item trailingItem: null
                signal optionSelected(string value)

                width: parent ? parent.width : 0
                height: 48
                pad: 0
                topLeftRadius: Theme.groupedListInnerRadius
                topRightRadius: Theme.groupedListInnerRadius
                bottomLeftRadius: Theme.groupedListInnerRadius
                bottomRightRadius: Theme.groupedListInnerRadius
                color: Theme.surfaceContainerHigh

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.spacingM
                    anchors.rightMargin: Theme.spacingM
                    spacing: Theme.spacingS

                    DIcon {
                        name: cardRoot.iconName
                        size: Theme.iconSizeSmall
                        color: Theme.primary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    DDropdown {
                        width: parent.width - Theme.iconSizeSmall - Theme.spacingS - (cardRoot.trailingItem && cardRoot.trailingItem.visible ? cardRoot.trailingItem.width + Theme.spacingS : 0)
                        options: cardRoot.options
                        currentValue: cardRoot.currentValue
                        maxPopupHeight: 200
                        compactMode: true
                        anchors.verticalCenter: parent.verticalCenter
                        onValueChanged: v => cardRoot.optionSelected(v)
                    }
                }
            }

            component SliderControlRow: Row {
                id: sRow
                property string iconName: ""
                property string labelText: ""
                property real value: 0
                property real minimum: 0
                property real maximum: 100
                property real defaultValue: 0
                property string unit: ""
                signal sliderEdited(real val)

                width: parent ? parent.width : 0
                height: 36
                spacing: Theme.spacingS

                DIcon {
                    name: sRow.iconName
                    size: Theme.iconSizeSmall
                    color: Theme.primary
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    text: sRow.labelText
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceText
                    width: 44
                    anchors.verticalCenter: parent.verticalCenter
                }

                DSlider {
                    id: innerSlider
                    width: parent.width - 44 - Theme.iconSizeSmall - 24 - Theme.spacingS * 3
                    value: sRow.value
                    minimum: sRow.minimum
                    maximum: sRow.maximum
                    centerMinimum: false
                    unit: sRow.unit
                    showValue: true
                    onSliderValueChanged: v => sRow.sliderEdited(v)
                    anchors.verticalCenter: parent.verticalCenter
                }

                DActionButton {
                    buttonSize: 24
                    iconName: "restore"
                    iconSize: 16
                    iconColor: Theme.primary
                    enabled: sRow.value !== sRow.defaultValue
                    opacity: enabled ? 0.9 : 0.25
                    tooltipText: I18n.trFor("bongoCat", "Reset")
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: {
                        sRow.sliderEdited(sRow.defaultValue);
                        innerSlider.value = sRow.defaultValue;
                    }
                }
            }

            Column {
                id: contentCol
                width: parent.width
                spacing: Theme.spacingM

                // Warning banners (if input/tool broken)
                InputWarningBanner {
                    active: root.inputToolMissing
                    text: root.selectedDevicePath === "all"
                        ? I18n.trFor("bongoCat", "The 'libinput' CLI was not found, so Auto mode can't see your keyboard. Install it (Arch: libinput-tools, Debian/Ubuntu: libinput-tools, Fedora: libinput-utils) or pick a specific keyboard below.")
                        : I18n.trFor("bongoCat", "'evtest' was not found — install it to monitor a specific keyboard, or switch to Auto mode.")
                }

                InputWarningBanner {
                    active: root.notInInputGroup
                    text: I18n.trFor("bongoCat", "Your user is not in the 'input' group, so keyboard events can't be read. Run: sudo usermod -aG input $USER — then log out and back in.")
                }

                InputWarningBanner {
                    active: root.mouseBroken
                    text: I18n.trFor("bongoCat", "Mouse interaction needs the 'libinput' CLI — install it (Arch: libinput-tools, Debian/Ubuntu: libinput-tools, Fedora: libinput-utils) or switch the keyboard to Auto mode.")
                }

                // M3E Hero Card: Cat Display Stage
                DCard {
                    id: catHeroStage
                    width: parent.width
                    height: 140
                    restRadius: Theme.cornerRadiusL
                    pad: 0
                    clipContent: true
                    color: (popout.isActive && root.catColorMode === "classic")
                        ? Theme.primaryContainer
                        : Theme.surfaceContainerHigh

                    Behavior on color {
                        ColorAnimation {
                            duration: M3E.effectsMs
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: M3E.curveEffects
                        }
                    }

                    // Gradient ambient depth
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 1.0; color: Theme.withAlpha(Theme.shadowColor ?? "#000000", 0.12) }
                        }
                    }

                    // The Big Cat (reuses shared BongoCatView)
                    BongoCatView {
                        anchors.centerIn: parent
                        skin: root.catSkin
                        glyphText: root.forceSleep
                            ? root.sleepGlyph
                            : (!popout.isActive ? root.sleepGlyph : (root.isBlinking && root.catState === 0 ? root.blinkGlyph : root.glyphMap[root.catState]))
                        fontFamily: bongoFont.name
                        targetPixelSize: root.catSkin === "pixel" ? 110 : Theme.fontSizeXLarge * 4
                        catColor: root.catColorMode === "classic"
                            ? (popout.isActive ? Theme.onPrimaryContainer : Theme.surfaceText)
                            : root.resolvedCatColor
                        spriteSource: root.activeSpriteSource
                        scale: popout.isActive ? 1.0 : 0.94

                        Behavior on scale {
                            NumberAnimation {
                                duration: M3E.spatialFastMs
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: M3E.curveFastSpatial
                            }
                        }
                    }

                    // Interactive sleep toggle chip on hero top-right
                    DButton {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: Theme.spacingS
                        buttonHeight: 28
                        iconName: root.forceSleep ? "bedtime" : "wb_sunny"
                        iconSize: 14
                        text: root.forceSleep ? I18n.trFor("bongoCat", "Asleep") : I18n.trFor("bongoCat", "Awake")
                        backgroundColor: root.forceSleep ? Theme.primary : Theme.withAlpha(Theme.surface, 0.45)
                        textColor: root.forceSleep ? Theme.onPrimary : Theme.surfaceText
                        onClicked: root.forceSleep = !root.forceSleep
                    }
                }

                // M3E Metric Tiles (WPM & Cleanliness)
                Row {
                    width: parent.width
                    visible: root.showMetrics
                    spacing: Theme.groupedListGap

                    DCard {
                        id: wpmTile
                        width: (parent.width - Theme.groupedListGap) / 2
                        height: 60
                        pad: 0
                        topLeftRadius: Theme.groupedListOuterRadius
                        bottomLeftRadius: Theme.groupedListOuterRadius
                        topRightRadius: Theme.groupedListInnerRadius
                        bottomRightRadius: Theme.groupedListInnerRadius
                        color: Theme.surfaceContainerHigh

                        Column {
                            anchors.centerIn: parent
                            spacing: 1
                            NumericText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: String(root.liveWpm)
                                font.pixelSize: Theme.fontSizeLarge
                                font.weight: Font.Bold
                                color: Theme.primary
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "WPM"
                                font.pixelSize: Theme.fontSizeExtraSmall
                                font.weight: Font.Medium
                                color: Theme.surfaceVariantText
                            }
                        }
                    }

                    DCard {
                        id: cleanTile
                        width: (parent.width - Theme.groupedListGap) / 2
                        height: 60
                        pad: 0
                        topLeftRadius: Theme.groupedListInnerRadius
                        bottomLeftRadius: Theme.groupedListInnerRadius
                        topRightRadius: Theme.groupedListOuterRadius
                        bottomRightRadius: Theme.groupedListOuterRadius
                        color: Theme.surfaceContainerHigh

                        Column {
                            anchors.centerIn: parent
                            spacing: 1
                            NumericText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.cleanPercent + "%"
                                font.pixelSize: Theme.fontSizeLarge
                                font.weight: Font.Bold
                                color: Theme.primary
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "Clean"
                                font.pixelSize: Theme.fontSizeExtraSmall
                                font.weight: Font.Medium
                                color: Theme.surfaceVariantText
                            }
                        }
                    }
                }

                // M3E Connected Settings Card Stack
                Column {
                    width: parent.width
                    spacing: Theme.groupedListGap

                    DropdownCard {
                        topLeftRadius: Theme.groupedListOuterRadius
                        topRightRadius: Theme.groupedListOuterRadius
                        iconName: "keyboard"
                        options: root.deviceOptions
                        currentValue: root.selectedDeviceName
                        onOptionSelected: v => root.saveSetting("selectedDevicePath", root.deviceMap[v])
                    }

                    DropdownCard {
                        iconName: "pets"
                        options: root.skinOptions
                        currentValue: root.skinToLabel(root.catSkin)
                        onOptionSelected: v => root.saveSetting("catSkin", root.labelToSkin(v))
                    }

                    DCard {
                        width: parent.width
                        height: 48
                        pad: 0
                        visible: root.catSkin !== "pixel"
                        topLeftRadius: Theme.groupedListInnerRadius
                        topRightRadius: Theme.groupedListInnerRadius
                        bottomLeftRadius: Theme.groupedListInnerRadius
                        bottomRightRadius: Theme.groupedListInnerRadius
                        color: Theme.surfaceContainerHigh

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.spacingM
                            anchors.rightMargin: Theme.spacingM
                            spacing: Theme.spacingS

                            DIcon {
                                name: "palette"
                                size: Theme.iconSizeSmall
                                color: Theme.primary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            DDropdown {
                                id: colorModeDropdown
                                width: parent.width - Theme.iconSizeSmall - Theme.spacingS - (customSwatch.visible ? customSwatch.width + Theme.spacingS : 0)
                                options: root.colorModeOptions
                                currentValue: root.colorModeToLabel(root.catColorMode)
                                maxPopupHeight: 200
                                compactMode: true
                                anchors.verticalCenter: parent.verticalCenter
                                onValueChanged: v => root.saveSetting("catColorMode", root.labelToColorMode(v))
                            }

                            DColorButton {
                                id: customSwatch
                                visible: root.catColorMode === "custom"
                                width: 32
                                height: 32
                                anchors.verticalCenter: parent.verticalCenter
                                swatchColor: root.catCustomColor === "primary" ? Theme.primary : Qt.color(root.catCustomColor)
                                tooltipText: I18n.trFor("bongoCat", "Cat Color")
                                onClicked: {
                                    if (typeof PopoutService !== "undefined" && PopoutService && PopoutService.colorPickerModal) {
                                        const widget = root;
                                        PopoutService.colorPickerModal.selectedColor = root.catCustomColor === "primary" ? Theme.primary : Qt.color(root.catCustomColor);
                                        PopoutService.colorPickerModal.pickerTitle = I18n.trFor("bongoCat", "Cat Color");
                                        PopoutService.colorPickerModal.onColorSelectedCallback = function(selectedColor) {
                                            widget.saveSetting("catCustomColor", selectedColor.toString());
                                        };
                                        PopoutService.colorPickerModal.show();
                                    }
                                }
                            }
                        }
                    }

                    DropdownCard {
                        visible: root.catSkin === "pixel"
                        iconName: "palette"
                        options: root.pixelColorOptions
                        currentValue: root.pixelColorToLabel(root.pixelSkinColor)
                        onOptionSelected: v => root.saveSetting("pixelSkinColor", root.labelToPixelColor(v))
                    }

                    // Sliders Group Card (Cat Size, Sleep Timeout, Paw Hold)
                    DCard {
                        width: parent.width
                        implicitHeight: sliderRowsCol.implicitHeight + Theme.spacingM * 2
                        pad: 0
                        topLeftRadius: Theme.groupedListInnerRadius
                        topRightRadius: Theme.groupedListInnerRadius
                        bottomLeftRadius: Theme.groupedListOuterRadius
                        bottomRightRadius: Theme.groupedListOuterRadius
                        color: Theme.surfaceContainerHigh

                        Column {
                            id: sliderRowsCol
                            anchors.fill: parent
                            anchors.margins: Theme.spacingM
                            spacing: Theme.spacingM

                            SliderControlRow {
                                iconName: "aspect_ratio"
                                labelText: I18n.trFor("bongoCat", "Size")
                                value: root.catSize * 100
                                minimum: 50
                                maximum: 200
                                defaultValue: 100
                                unit: "%"
                                onSliderEdited: v => root.saveSetting("catSizePercent", v)
                            }

                            SliderControlRow {
                                iconName: "bedtime"
                                labelText: I18n.trFor("bongoCat", "Sleep")
                                value: root.waitingTimeout / 1000
                                minimum: 1
                                maximum: 10
                                defaultValue: 5
                                unit: "s"
                                onSliderEdited: v => root.saveSetting("waitingTimeout", v)
                            }

                            SliderControlRow {
                                iconName: "timer"
                                labelText: I18n.trFor("bongoCat", "Paw")
                                value: root.pawHoldTime
                                minimum: 0
                                maximum: 100
                                defaultValue: 0
                                unit: "ms"
                                onSliderEdited: v => root.saveSetting("pawHoldTime", v)
                            }
                        }
                    }
                }

                // M3E Segmented Pill Action Strip for Quick Toggles
                DButtonGroup {
                    id: quickToggleGroup
                    width: parent.width
                    selectionMode: "multi"
                    fillWidth: true
                    checkEnabled: false
                    size: "small"
                    buttonHeight: 38
                    model: popout.quickToggleModel
                    onSelectionChanged: (index, selected) => {
                        const item = popout.quickToggleModel[index];
                        if (item)
                            root.saveSetting(item.key, selected);
                    }
                }
            }
        }
    }
}
