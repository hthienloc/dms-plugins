import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.Services
import qs.DCommon.Widgets
import "./IpProviderLogic.js" as IpLogic

PluginComponent {
    id: root

    // Public IP state
    property string publicIP: ""
    property string publicIPv4: ""
    property string publicIPv6: ""
    property string ispName: ""
    property string countryCode: ""
    property string countryName: ""
    property string regionName: ""
    property string cityName: ""
    property string statusMessage: "..."
    // Settings
    property bool privacyMode: (pluginData.privacyDefault || false)
    property bool pillShowLocal: (pluginData.pillShowLocal || false)
    property bool autoRefresh: (pluginData.autoRefresh ?? true)
    readonly property bool showIPv4: (pluginData.showIPv4 ?? true)
    readonly property bool showIPv6: (pluginData.showIPv6 ?? true)
    readonly property bool showISP: (pluginData.showISP ?? true)
    readonly property bool showLocation: (pluginData.showLocation ?? true)
    readonly property bool showLocalIP: (pluginData.showLocalIP ?? true)
    readonly property bool showLocalGateway: (pluginData.showLocalGateway ?? true)
    readonly property bool showLocalInterface: (pluginData.showLocalInterface ?? true)
    readonly property bool showLatency: (pluginData.showLatency ?? true)
    readonly property bool useFlagIcon: (pluginData.useFlagIcon ?? true)
    readonly property string displayMode: (pluginData.displayMode || "country")
    readonly property bool notifyOnIPChange: (pluginData.notifyOnIPChange ?? false)
    readonly property int refreshIntervalMin: (pluginData.refreshInterval ?? 30)
    // Fetching state
    property bool isFetching: false
    // VPN detection via NetworkService
    readonly property bool vpnActive: Boolean(NetworkService.vpnConnected || (NetworkService.vpnActive && NetworkService.vpnActive.length > 0))
    readonly property string vpnInterfaceName: {
        const active = NetworkService.vpnActive;
        if (active && active.length > 0)
            return active[0].device || active[0].name || NetworkService.vpnActiveName || "";
        return NetworkService.vpnActiveName || "";
    }
    // Latency
    property string latencyMs: ""
    property string latencyError: ""
    // Local Network (IP & interface via NetworkService; gateway via ip route)
    readonly property string localIP: {
        if (NetworkService.ethernetConnected && NetworkService.ethernetIP)
            return NetworkService.ethernetIP;
        if (NetworkService.wifiConnected && NetworkService.wifiIP)
            return NetworkService.wifiIP;
        if (NetworkService.cellularConnected && NetworkService.cellularIP)
            return NetworkService.cellularIP;
        return NetworkService.ethernetIP || NetworkService.wifiIP || NetworkService.cellularIP || "N/A";
    }
    readonly property string localInterface: {
        if (NetworkService.ethernetConnected && NetworkService.ethernetInterface)
            return NetworkService.ethernetInterface;
        if (NetworkService.wifiConnected && NetworkService.wifiInterface)
            return NetworkService.wifiInterface;
        if (NetworkService.cellularConnected && NetworkService.cellularInterface)
            return NetworkService.cellularInterface;
        return NetworkService.ethernetInterface || NetworkService.wifiInterface || NetworkService.cellularInterface || "N/A";
    }
    property string localGateway: ""
    // IP change tracking
    property string lastKnownIP: ""

    readonly property color pillColor: {
        if (isFetching)
            return Theme.surfaceText;
        if (privacyMode)
            return Theme.warning;
        if (vpnActive)
            return Theme.success;
        if (pillShowLocal)
            return (localIP && localIP !== "N/A") ? Theme.primary : Theme.surfaceText;
        if (root.publicIP)
            return Theme.primary;
        return Theme.surfaceText;
    }

    function _fetchLocalGateway() {
        Proc.runCommand("local-gw", ["sh", "-c", "ip route | awk '/default/ {print $3; exit}'"], function(output, exitCode) {
            localGateway = (exitCode === 0 && output.trim() !== "") ? output.trim() : "N/A";
        }, 50, 3000, root);
    }

    function measureLatency(target) {
        if (!target)
            target = "8.8.8.8";

        latencyMs = "";
        latencyError = "";
        Proc.runCommand("ping-" + target, ["ping", "-c", "1", "-W", "2", target], function(output, exitCode) {
            if (exitCode !== 0) {
                latencyError = I18n.trFor("ipIndicator", "Fail");
                return;
            }
            const match = output.match(/time=([\d\.]+)\s*ms/);
            if (match)
                latencyMs = match[1] + " ms";
            else
                latencyError = "N/A";
        }, 50, 5000, root);
    }

    function fetchLocalDetails() {
        _fetchLocalGateway();
    }

    function fetchIPInfo() {
        lastKnownIP = publicIP;
        isFetching = true;
        statusMessage = "...";
        tryProvider(0);
    }

    function _fetchFamily(index, flag, provider, onDone) {
        const label = flag === "-4" ? "v4" : "v6";
        Proc.runCommand("fetch-ip-" + label + "-" + index, ["curl", flag, "-sL", "--connect-timeout", "3", provider.url], function(output, exitCode) {
            let parsedData = null;
            if (exitCode === 0 && output) {
                try {
                    const data = JSON.parse(output);
                    const parsed = provider.parser(data);
                    if (parsed && parsed.ip)
                        parsedData = parsed;
                } catch (e) {
                }
            }
            onDone(parsedData);
        }, 50, 4000, root);
    }

    function tryProvider(index) {
        if (index >= IpLogic.providers.length) {
            isFetching = false;
            statusMessage = I18n.trFor("ipIndicator", "Error");
            return;
        }

        let ipv4Done = false;
        let ipv6Done = false;
        let ipv4Data = null;
        let ipv6Data = null;

        function checkComplete() {
            if (!ipv4Done || !ipv6Done)
                return;
            if (!ipv4Data && !ipv6Data) {
                tryProvider(index + 1);
                return;
            }
            const bestData = ipv4Data || ipv6Data;
            publicIPv4 = ipv4Data ? ipv4Data.ip : "";
            publicIPv6 = ipv6Data ? ipv6Data.ip : "";
            publicIP = publicIPv4 || publicIPv6 || "";
            ispName = bestData.isp || "";
            countryCode = bestData.countryCode || "";
            countryName = bestData.country || "";
            regionName = bestData.region || "";
            cityName = bestData.city || "";
            const ipChanged = lastKnownIP !== "" && publicIP !== lastKnownIP;
            if (notifyOnIPChange && ipChanged) {
                const reason = IpLogic.formatChangeNotification({
                    privacyMode: privacyMode,
                    publicIPv4: publicIPv4,
                    publicIPv6: publicIPv6,
                    countryCode: countryCode,
                    ispName: ispName,
                    cityName: cityName,
                    regionName: regionName,
                    countryName: countryName
                });
                Proc.runCommand("notify-ip-change", ["dms", "notify", "IP Indicator", reason], function() {
                }, 50, 5000);
            }
            lastKnownIP = publicIP;
            isFetching = false;
            statusMessage = "OK";
        }

        const provider = IpLogic.providers[index];
        _fetchFamily(index, "-4", provider, function(result) {
            ipv4Done = true;
            ipv4Data = result;
            checkComplete();
        });
        _fetchFamily(index, "-6", provider, function(result) {
            ipv6Done = true;
            ipv6Data = result;
            checkComplete();
        });
    }

    function togglePrivacy() {
        privacyMode = !privacyMode;
    }

    function setPillSource(showLocal) {
        if (pillShowLocal === showLocal)
            return;

        pillShowLocal = showLocal;
        if (pluginService)
            pluginService.savePluginData(root.pluginId, "pillShowLocal", showLocal);
    }

    function getDisplayText() {
        return IpLogic.formatDisplayText({
            displayMode: root.displayMode,
            privacyMode: root.privacyMode,
            pillShowLocal: root.pillShowLocal,
            localIP: root.localIP,
            isFetching: root.isFetching,
            publicIP: root.publicIP,
            statusMessage: root.statusMessage,
            countryCode: root.countryCode,
            cityName: root.cityName,
            regionName: root.regionName,
            ispName: root.ispName
        });
    }

    onRefreshIntervalMinChanged: {
        if (bgRefreshTimer.running)
            bgRefreshTimer.restart();
    }
    Component.onCompleted: {
        fetchLocalDetails();
        if (autoRefresh) {
            statusMessage = "...";
            fetchIPInfo();
        } else {
            statusMessage = I18n.trFor("ipIndicator", "Click to fetch");
        }
    }
    pillRightClickAction: () => {
        fetchLocalDetails();
        fetchIPInfo();
    }
    popoutWidth: {
        const baseWidth = 330;
        let longestIP = 15;
        if (!privacyMode) {
            if (publicIPv4 && publicIPv4.length > longestIP)
                longestIP = publicIPv4.length;
            if (publicIPv6 && publicIPv6.length > longestIP)
                longestIP = publicIPv6.length;
        }
        if (localIP && localIP.length > longestIP)
            longestIP = localIP.length;
        if (localGateway && localGateway.length > longestIP)
            longestIP = localGateway.length;

        if (longestIP > 15)
            return baseWidth + (longestIP - 15) * 8;
        return baseWidth;
    }

    Timer {
        id: bgRefreshTimer

        interval: refreshIntervalMin * 60 * 1000
        running: autoRefresh
        repeat: true
        triggeredOnStart: false
        onTriggered: {
            fetchLocalDetails();
            fetchIPInfo();
        }
    }

    // Automatically detect network or VPN changes and trigger a fast, responsive refetch
    Connections {
        function onConnectionChanged() {
            vpnRefreshTimer.restart();
        }

        target: NetworkService
    }

    Timer {
        id: vpnRefreshTimer

        interval: 1500
        running: false
        repeat: false
        onTriggered: {
            fetchLocalDetails();
            fetchIPInfo();
        }
    }

    horizontalBarPill: Component {
        IpPillContent {
            vertical: false
            countryCode: root.countryCode
            useFlagIcon: root.useFlagIcon
            privacyMode: root.privacyMode
            pillShowLocal: root.pillShowLocal
            vpnActive: root.vpnActive
            pillColor: root.pillColor
            displayMode: root.displayMode
            displayText: root.getDisplayText()
            textPixelSize: Theme.barTextSize(root.barThickness, root.barConfig?.fontScale, root.barConfig?.maximizeWidgetText)
            onMiddleClicked: root.togglePrivacy()
        }
    }

    verticalBarPill: Component {
        IpPillContent {
            vertical: true
            countryCode: root.countryCode
            useFlagIcon: root.useFlagIcon
            privacyMode: root.privacyMode
            pillShowLocal: root.pillShowLocal
            vpnActive: root.vpnActive
            pillColor: root.pillColor
            displayMode: root.displayMode
            displayText: root.getDisplayText()
            textPixelSize: Theme.barTextSize(root.barThickness, root.barConfig?.fontScale, root.barConfig?.maximizeWidgetText)
            onMiddleClicked: root.togglePrivacy()
        }
    }

    popoutContent: Component {
        FocusScope {
            width: parent ? parent.width : 0
            implicitHeight: mainContent.implicitHeight
            Component.onCompleted: measureLatency("8.8.8.8")

            PopoutComponent {
                id: mainContent

                readonly property real labelWidth: Math.round(Theme.fontSizeMedium * 7)
                readonly property real cardTitleHeight: Math.max(24, Math.ceil(Theme.fontSizeMedium * 1.6))

                width: parent.width
                headerText: I18n.trFor("ipIndicator", "IP Indicator") + (root.vpnActive ? " (" + I18n.trFor("ipIndicator", "VPN") + ")" : "")
                detailsText: root.privacyMode ? I18n.trFor("ipIndicator", "Hidden") : root.statusMessage

                Column {
                    width: parent.width
                    spacing: Theme.spacingM

                    // VPN badge
                    StyledText {
                        visible: root.vpnActive
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: I18n.trFor("ipIndicator", "VPN: ") + root.vpnInterfaceName
                        color: Theme.success
                        font.pixelSize: Theme.fontSizeMedium
                    }

                    // Group 1: Public Connection Card
                    DCard {
                        width: parent.width
                        visible: root.showIPv4 || root.showIPv6 || root.showISP || root.showLocation
                        height: visible ? (group1Column.implicitHeight + pad * 2 + mainContent.cardTitleHeight) : 0
                        pad: Theme.spacingM
                        title: I18n.trFor("ipIndicator", "Public Connection")
                        color: Theme.surfaceContainerHigh
                        radius: Theme.cornerRadius
                        border.color: Theme.withAlpha(Theme.outline, 0.1)
                        border.width: 1

                        Column {
                            id: group1Column

                            width: parent.width
                            spacing: Theme.spacingM

                            IpInfoRow {
                                visible: root.showIPv4
                                label: I18n.trFor("ipIndicator", "IPv4")
                                labelWidth: mainContent.labelWidth
                                value: root.publicIPv4
                                valueBold: true
                                copyable: true
                                copyTaskId: "copy-ipv4"
                                copyTooltip: I18n.trFor("ipIndicator", "Copy IPv4")
                                showPlaceholder: root.privacyMode || !root.publicIPv4
                            }

                            IpInfoRow {
                                visible: root.showIPv6
                                label: I18n.trFor("ipIndicator", "IPv6")
                                labelWidth: mainContent.labelWidth
                                value: root.publicIPv6
                                valueBold: true
                                copyable: true
                                copyTaskId: "copy-ipv6"
                                copyTooltip: I18n.trFor("ipIndicator", "Copy IPv6")
                                showPlaceholder: root.privacyMode || !root.publicIPv6
                                placeholderText: root.privacyMode ? "----" : ""
                            }

                            IpInfoRow {
                                visible: root.showISP
                                label: I18n.trFor("ipIndicator", "ISP")
                                labelWidth: mainContent.labelWidth
                                value: root.ispName || "N/A"
                                showPlaceholder: root.privacyMode
                            }

                            IpInfoRow {
                                visible: root.showLocation
                                label: I18n.trFor("ipIndicator", "Location")
                                labelWidth: mainContent.labelWidth
                                value: root.countryName ? root.countryName + (root.cityName || root.regionName ? " - " + (root.cityName || root.regionName) : "") : "N/A"
                                showPlaceholder: root.privacyMode
                            }
                        }
                    }

                    // Group 2: Local Network Card
                    DCard {
                        width: parent.width
                        visible: root.showLocalIP || root.showLocalGateway || root.showLocalInterface || root.showLatency
                        height: visible ? (group2Column.implicitHeight + pad * 2 + mainContent.cardTitleHeight) : 0
                        pad: Theme.spacingM
                        title: I18n.trFor("ipIndicator", "Local Network")
                        color: Theme.surfaceContainerHigh
                        radius: Theme.cornerRadius
                        border.color: Theme.withAlpha(Theme.outline, 0.1)
                        border.width: 1

                        Column {
                            id: group2Column

                            width: parent.width
                            spacing: Theme.spacingM

                            IpInfoRow {
                                visible: root.showLocalIP
                                label: I18n.trFor("ipIndicator", "Local IP")
                                labelWidth: mainContent.labelWidth
                                value: root.localIP || "N/A"
                            }

                            IpInfoRow {
                                visible: root.showLocalGateway
                                label: I18n.trFor("ipIndicator", "Gateway")
                                labelWidth: mainContent.labelWidth
                                value: root.localGateway || "N/A"
                            }

                            IpInfoRow {
                                visible: root.showLocalInterface
                                label: I18n.trFor("ipIndicator", "Interface")
                                labelWidth: mainContent.labelWidth
                                value: root.localInterface || "N/A"
                            }

                            IpInfoRow {
                                visible: root.showLatency
                                label: I18n.trFor("ipIndicator", "Latency")
                                labelWidth: mainContent.labelWidth
                                value: root.latencyMs ? root.latencyMs : (root.latencyError ? root.latencyError : "")
                                valueColor: root.latencyError ? Theme.error : Theme.surfaceText
                            }
                        }
                    }
                }

                headerActions: Component {
                    Row {
                        spacing: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter

                        DActionButton {
                            iconName: root.privacyMode ? "visibility_off" : "visibility"
                            iconSize: Theme.iconSizeSmall
                            iconColor: Theme.surfaceText
                            buttonSize: Theme.buttonHeightXS
                            anchors.verticalCenter: parent.verticalCenter
                            tooltipText: root.privacyMode ? I18n.trFor("ipIndicator", "Disable Privacy Mode") : I18n.trFor("ipIndicator", "Enable Privacy Mode")
                            onClicked: root.togglePrivacy()
                        }

                        DActionButton {
                            iconName: root.pillShowLocal ? "lan" : "public"
                            iconSize: Theme.iconSizeSmall
                            iconColor: Theme.surfaceText
                            buttonSize: Theme.buttonHeightXS
                            anchors.verticalCenter: parent.verticalCenter
                            tooltipText: root.pillShowLocal ? I18n.trFor("ipIndicator", "Show Public IP in Bar") : I18n.trFor("ipIndicator", "Show Local IP in Bar")
                            onClicked: root.setPillSource(!root.pillShowLocal)
                        }

                        DActionButton {
                            iconName: "refresh"
                            iconSize: Theme.iconSizeSmall
                            iconColor: Theme.surfaceText
                            buttonSize: Theme.buttonHeightXS
                            anchors.verticalCenter: parent.verticalCenter
                            tooltipText: I18n.trFor("ipIndicator", "Refresh Network Info")
                            onClicked: {
                                root.fetchLocalDetails();
                                root.fetchIPInfo();
                            }
                        }
                    }
                }
            }
        }
    }
}
