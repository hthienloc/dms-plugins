import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Modals.FileBrowser
import "./shared"

PluginComponent {
    id: pluginRoot

    popoutWidth: 780
    popoutHeight: 0 // auto from content

    readonly property int scanDebounceMs: 2000
    readonly property int svgRenderSizePx: 2000

    pillRightClickAction: () => {
        const showPopout = pluginData.showPopoutOnRightClick ?? true;
        if (showPopout) pluginRoot.triggerPopout();
        pluginRoot.scanFromClipboard();
    }

    property string resultText: ""
    property bool isScanning: false
    property bool isSaving: false
    property string sourceImage: ""
    property int imageTrigger: 0
    property int lastScanTime: 0
    property var activePopout: null

    property bool isTemporaryAction: false

    function closePopoutImmediately() {
        if (pluginRoot.attachedActive && pluginRoot.surfaceContext && typeof pluginRoot.surfaceContext.dismissExpansion === "function") {
            pluginRoot.surfaceContext.dismissExpansion();
        }
        if (pluginRoot.activePopout && typeof pluginRoot.activePopout.instantClose === "function") {
            pluginRoot.activePopout.instantClose();
        } else {
            pluginRoot.closePopout();
        }
    }

    function runAfterPopoutClosed(action) {
        pluginRoot.isTemporaryAction = true;
        closePopoutImmediately();
        Qt.callLater(action);
    }

    readonly property string cacheDir: {
        const base = Paths.xdgCache ? Paths.strip(Paths.xdgCache) : Paths.expandTilde("~/.cache");
        return base + "/dms-ocr";
    }

    Component.onCompleted: {
        Proc.runCommand("ocr-init-dir", ["mkdir", "-p", cacheDir], null, 0);
    }

    function scanFromClipboard() {
        if (isScanning) return;
        
        const now = Date.now();
        if (now - lastScanTime < pluginRoot.scanDebounceMs) return;
        lastScanTime = now;

        const tempImage = cacheDir + "/dms_ocr_input.png";

        Proc.runCommand(
            "get-clipboard-image",
            ["sh", "-c", 'mkdir -p "$1" && dms cl paste > "$2" 2>/dev/null', "_", cacheDir, tempImage],
            (stdout, exitCode) => {
                if (exitCode === 0) {
                    Proc.runCommand(
                        "check-image-type",
                        ["file", "--mime-type", "-b", tempImage],
                        (checkOut, checkCode) => {
                            if (checkCode === 0 && checkOut.trim().startsWith("image/")) {
                                isScanning = true;
                                runTesseract(tempImage, true);
                            } else {
                                ToastService.showError(I18n.trFor("ocrScanner", "No image found in clipboard!"));
                            }
                        },
                        0
                    );
                } else {
                    ToastService.showError(I18n.trFor("ocrScanner", "No image found in clipboard!"));
                }
            },
            0
        );
    }

    function scanFromScreenshot() {
        runAfterPopoutClosed(() => {
            isScanning = true;
            const tempPath = cacheDir + "/dms_ocr_screenshot.png";

            Proc.runCommand(
                "screenshot-ocr",
                ["dms", "screenshot", "region", "--no-confirm", "--no-notify", "--dir", cacheDir, "--filename", "dms_ocr_screenshot.png"],
                (stdout, exitCode) => {
                    pluginRoot.isTemporaryAction = false;
                    if (exitCode === 0) {
                        sourceImage = tempPath;
                        imageTrigger++;
                        runTesseract(tempPath);
                    } else {
                        isScanning = false;
                        ToastService.showError(I18n.trFor("ocrScanner", "Failed to take screenshot or selection cancelled."));
                    }
                    pluginRoot.triggerPopout();
                },
                0
            );
        });
    }

    function selectFileAndScan() {
        isTemporaryAction = true;
        pluginRoot.closePopout();
        fileBrowserModal.open();
    }

    function scanFromUrl(url) {
        if (!url || isScanning) return;
        
        const convertSvgToPng = function(inputPath, callback, cleanupInput) {
            const outputPath = cacheDir + "/dms_ocr_svg_" + Date.now() + ".png";
            Proc.runCommand(
                "svg-convert",
                ["rsvg-convert", "-w", String(pluginRoot.svgRenderSizePx), "-h", String(pluginRoot.svgRenderSizePx), "-f", "png", "-o", outputPath, inputPath],
                (stdout, exitCode) => {
                    if (exitCode === 0) {
                        callback(outputPath, cleanupInput ? [inputPath, outputPath] : [outputPath]);
                    } else {
                        Proc.runCommand(
                            "svg-convert-fallback",
                            ["magick", "-background", "white", "-alpha", "remove", inputPath, outputPath],
                            (stdout2, exitCode2) => {
                                if (exitCode2 === 0) {
                                    callback(outputPath, cleanupInput ? [inputPath, outputPath] : [outputPath]);
                                } else {
                                    if (cleanupInput) Proc.runCommand("ocr-clean", ["rm", "-f", inputPath], null, 0);
                                    callback(null, []);
                                }
                            },
                            0
                        );
                    }
                },
                0
            );
        };

        const processImage = function(path, isTemp) {
            if (path.toLowerCase().endsWith(".svg")) {
                convertSvgToPng(path, function(convertedPath, toClean) {
                    if (convertedPath) {
                        sourceImage = convertedPath;
                        imageTrigger++;
                        isScanning = true;
                        runTesseract(convertedPath, false, toClean);
                    } else {
                        ToastService.showError(I18n.trFor("ocrScanner", "Failed to convert SVG to PNG. Install rsvg-convert or imagemagick."));
                    }
                }, isTemp);
            } else {
                sourceImage = path;
                imageTrigger++;
                isScanning = true;
                runTesseract(path, false, isTemp ? [path] : []);
            }
        };

        if (url.startsWith("file://")) {
            processImage(url.substring(7), false);
        } else if (url.startsWith("http://") || url.startsWith("https://")) {
            const tempFile = cacheDir + "/dms_ocr_dl_" + Date.now();
            Proc.runCommand("download-image", ["dms", "dl", url, "-o", tempFile], (stdout, exitCode) => {
                if (exitCode === 0) {
                    processImage(tempFile, true);
                } else {
                    ToastService.showError(I18n.trFor("ocrScanner", "Failed to download image from URL."));
                }
            });
        } else if (url.startsWith("/")) {
            processImage(url, false);
        } else {
            ToastService.showError(I18n.trFor("ocrScanner", "Invalid image source."));
        }
    }

    function runTesseract(imagePath, skipAutoCopy, cleanupFiles) {
        if (imagePath.includes("dms_ocr_input.png")) {
            sourceImage = imagePath;
            imageTrigger++;
        }

        let lang = pluginService.loadPluginData(pluginRoot.pluginId, "ocrLanguage", "eng");
        if (!lang || lang === "") lang = "eng";

        Proc.runCommand(
            "run-tesseract",
            ["tesseract", imagePath, "-", "-l", lang],
            (stdout, exitCode) => {
                isScanning = false;
                if (Array.isArray(cleanupFiles) && cleanupFiles.length > 0) {
                    Proc.runCommand("ocr-cleanup", ["rm", "-f"].concat(cleanupFiles), null, 0);
                }
                if (exitCode === 0) {
                    const result = stdout.trim();
                    if (result === "") {
                        ToastService.showInfo(I18n.trFor("ocrScanner", "No text detected."));
                    } else {
                        resultText = result;
                        ToastService.showInfo(I18n.trFor("ocrScanner", "Scan complete!"));
                        if (!skipAutoCopy && (pluginData.autoCopy ?? true)) {
                            copyToClipboard(result);
                        }
                    }
                } else {
                    if (stdout && stdout.includes("Invalid")) {
                        ToastService.showError(I18n.trFor("ocrScanner", "Invalid or unsupported image format."));
                    } else if (stdout && stdout.includes("read")) {
                        ToastService.showError(I18n.trFor("ocrScanner", "Could not read the file. Make sure it's a valid image."));
                    } else {
                        ToastService.showError(I18n.trFor("ocrScanner", "Tesseract failed. Is it installed?"));
                    }
                }
            },
            0
        );
    }

    function copyToClipboard(text) {
        if (!text) return;
        DMSService.sendRequest("clipboard.copy", { "text": text }, function(response) {
            if (!response.error) {
                ToastService.showInfo(I18n.trFor("ocrScanner", "Copied to clipboard!"));
            }
        });
    }

    function saveResultToFile() {
        if (!resultText) return;
        isSaving = true;
        pluginRoot.closePopout();
        saveBrowserModal.open();
    }

    Component {
        id: barPillComponent

        Item {
            readonly property int effectiveIconSize: pluginRoot.iconSize > 0 ? pluginRoot.iconSize : Theme.iconSizeSmall
            readonly property bool isVertical: (pluginRoot.surfaceContext && pluginRoot.surfaceContext.isVertical) ? true : false
            readonly property bool isDock: (pluginRoot.surfaceContext && pluginRoot.surfaceContext.kind === "dock") ? true : false
            property bool draggingOver: false

            implicitWidth: effectiveIconSize
            implicitHeight: (isDock || isVertical) ? effectiveIconSize : Theme.iconSize
            anchors.verticalCenter: isVertical ? undefined : parent.verticalCenter
            anchors.horizontalCenter: isVertical ? parent.horizontalCenter : undefined

            DIcon {
                anchors.centerIn: parent
                name: "document_scanner"
                size: parent.effectiveIconSize
                color: parent.draggingOver || pluginRoot.isScanning ? Theme.primary : Theme.surfaceText
                scale: parent.draggingOver ? 1.2 : 1.0
                Behavior on scale { NumberAnimation { duration: Theme.shortDuration ?? 200; easing.type: Easing.OutBack } }
            }

            DropArea {
                anchors.fill: parent
                onEntered: parent.draggingOver = true
                onExited: parent.draggingOver = false
                onDropped: (drop) => {
                    parent.draggingOver = false;
                    let urls = [];
                    if (drop.hasUrls) {
                        urls = drop.urls.map(url => url.toString());
                    } else if (drop.hasText) {
                        urls = [drop.text];
                    }
                    pluginRoot.triggerPopout();
                    if (urls.length > 0) {
                        urls.forEach(url => pluginRoot.scanFromUrl(url));
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    if (mouse.button === Qt.MiddleButton) {
                        pluginRoot.scanFromScreenshot();
                    }
                }
            }
        }
    }

    horizontalBarPill: barPillComponent
    verticalBarPill: barPillComponent

    FileBrowserModal {
        id: fileBrowserModal
        browserTitle: "Select Image to Scan"
        fileExtensions: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.bmp"]
        onFileSelected: path => {
            pluginRoot.isScanning = true;
            pluginRoot.sourceImage = path;
            pluginRoot.imageTrigger++;
            pluginRoot.runTesseract(path);
            close();
        }
        onDialogClosed: {
            pluginRoot.isTemporaryAction = false;
            pluginRoot.triggerPopout();
        }
    }

    FileBrowserModal {
        id: saveBrowserModal
        browserTitle: "Save OCR Result"
        saveMode: true
        defaultFileName: "ocr_result.txt"
        fileExtensions: ["*.txt"]
        onFileSelected: filePath => {
            isSaving = true;
            
            let cleanPath = filePath;
            if (cleanPath.startsWith("file://")) {
                cleanPath = cleanPath.substring(7);
            } else if (cleanPath.startsWith("file: ")) {
                cleanPath = cleanPath.substring(6);
            }
            
            Proc.runCommand(
                "write-file",
                ["sh", "-c", "printf '%s' \"$1\" > \"$2\"", "sh", resultText, cleanPath],
                (stdout, exitCode) => {
                    isSaving = false;
                    if (exitCode === 0) {
                        ToastService.showInfo(I18n.trFor("ocrScanner", "Saved successfully!"));
                    } else {
                        ToastService.showError(I18n.trFor("ocrScanner", "Failed to save: %1").arg(exitCode));
                    }
                },
                0
            );
            close();
        }
        onDialogClosed: isSaving = false
    }

    popoutContent: Component {
        PopoutComponent {
            id: popout
            width: pluginRoot.popoutWidth
            headerText: ""
            focus: true

            onParentPopoutChanged: pluginRoot.activePopout = parentPopout
            Component.onCompleted: pluginRoot.activePopout = parentPopout

            Component.onDestruction: {
                if (!pluginRoot.isSaving && !pluginRoot.isTemporaryAction && pluginRoot.pluginData && !(pluginRoot.pluginData.keepResults ?? true)) {
                    pluginRoot.resultText = "";
                    pluginRoot.sourceImage = "";
                }
            }

            Column {
                id: contentColumn
                width: parent.width
                spacing: Theme.spacingM

                // ── Two Columns Workspace (Image & Text) ─────────────────────
                Row {
                    width: parent.width
                    spacing: Theme.spacingM

                    // Left Column: Source Image & Actions
                    Column {
                        width: (parent.width - Theme.spacingM) / 2
                        spacing: Theme.spacingM

                        DCard {
                            width: parent.width
                            height: 380
                            restRadius: Theme.cornerRadiusL
                            color: Theme.surfaceContainer
                            pad: 0
                            clipContent: true

                            Image {
                                id: sourceImg
                                anchors.fill: parent
                                anchors.margins: Theme.spacingM
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                source: pluginRoot.sourceImage ? "file://" + pluginRoot.sourceImage + "?t=" + pluginRoot.imageTrigger : ""

                                Column {
                                    anchors.centerIn: parent
                                    spacing: Theme.spacingS
                                    visible: sourceImg.status !== Image.Ready && !pluginRoot.isScanning

                                    DIcon {
                                        name: "image"
                                        size: Theme.iconSizeLarge
                                        color: Theme.outlineVariant
                                        anchors.horizontalCenter: parent.horizontalCenter
                                    }

                                    StyledText {
                                        text: I18n.trFor("ocrScanner", "No image scanned yet")
                                        color: Theme.outlineVariant
                                        font.pixelSize: Theme.fontSizeMedium
                                        anchors.horizontalCenter: parent.horizontalCenter
                                    }
                                }
                            }

                            DLoadingIndicator {
                                anchors.centerIn: parent
                                size: 48
                                color: Theme.primary
                                visible: pluginRoot.isScanning
                                running: pluginRoot.isScanning
                            }

                            // Clear Image Button inside Card
                            DActionButton {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: Theme.spacingS
                                buttonSize: Theme.buttonHeightXS
                                circular: true
                                iconName: "close"
                                tooltipText: I18n.trFor("ocrScanner", "Clear Image & Text")
                                onClicked: {
                                    pluginRoot.sourceImage = "";
                                    pluginRoot.resultText = "";
                                }
                                visible: (pluginRoot.sourceImage !== "" || pluginRoot.resultText !== "") && !pluginRoot.isScanning
                                backgroundColor: Theme.withAlpha(Theme.surfaceContainerHighest, 0.8)
                                iconColor: Theme.surfaceText
                            }
                        }

                        // Left Action Buttons (Scan Inputs)
                        Row {
                            width: parent.width
                            spacing: Theme.spacingS

                            readonly property real totalGaps: Theme.spacingS * 2
                            readonly property real availableW: parent.width - totalGaps

                            DButton {
                                text: I18n.trFor("ocrScanner", "Screenshot")
                                width: parent.availableW * 0.5
                                iconName: "crop_free"
                                onClicked: pluginRoot.scanFromScreenshot()
                                enabled: !pluginRoot.isScanning
                                backgroundColor: Theme.primaryContainer
                                textColor: Theme.primary
                            }

                            DButton {
                                width: parent.availableW * 0.25
                                iconName: "content_paste"
                                tooltipText: I18n.trFor("ocrScanner", "Scan Clipboard")
                                onClicked: pluginRoot.scanFromClipboard()
                                enabled: !pluginRoot.isScanning
                                backgroundColor: Theme.surfaceContainerHigh
                                textColor: Theme.surfaceText
                            }

                            DButton {
                                width: parent.availableW * 0.25
                                iconName: "folder"
                                tooltipText: I18n.trFor("ocrScanner", "Select File")
                                onClicked: pluginRoot.selectFileAndScan()
                                enabled: !pluginRoot.isScanning
                                backgroundColor: Theme.surfaceContainerHigh
                                textColor: Theme.surfaceText
                            }
                        }
                    }

                    // Right Column: Result Text & Output Actions
                    Column {
                        width: (parent.width - Theme.spacingM) / 2
                        spacing: Theme.spacingM

                        DTextEdit {
                            id: resultArea
                            width: parent.width
                            height: 380
                            cornerRadius: Theme.cornerRadiusL
                            backgroundColor: Theme.surfaceContainer
                            placeholderText: I18n.trFor("ocrScanner", "Text will appear here...")
                            text: pluginRoot.resultText
                            wrapMode: TextEdit.Wrap
                            onTextEdited: pluginRoot.resultText = text

                            Component.onCompleted: {
                                for (let i = 0; i < children.length; i++) {
                                    if (children[i].text !== undefined && children[i].wrapMode !== undefined) {
                                        children[i].verticalAlignment = Text.AlignTop;
                                    }
                                }
                            }
                        }

                        // Right Action Buttons (Copy / Save)
                        Row {
                            width: parent.width
                            spacing: Theme.spacingS

                            DButton {
                                text: I18n.trFor("ocrScanner", "Copy Text")
                                width: (parent.width - Theme.spacingS) / 2
                                iconName: "content_copy"
                                onClicked: pluginRoot.copyToClipboard(pluginRoot.resultText)
                                enabled: pluginRoot.resultText !== "" && !pluginRoot.isScanning
                                backgroundColor: Theme.primaryContainer
                                textColor: Theme.primary
                            }

                            DButton {
                                text: I18n.trFor("ocrScanner", "Save Text")
                                width: (parent.width - Theme.spacingS) / 2
                                iconName: "save"
                                onClicked: pluginRoot.saveResultToFile()
                                enabled: pluginRoot.resultText !== "" && !pluginRoot.isScanning
                                backgroundColor: Theme.surfaceContainerHigh
                                textColor: Theme.surfaceText
                            }
                        }
                    }
                }
            }
        }
    }

}
