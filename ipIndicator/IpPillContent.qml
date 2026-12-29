import QtQuick
import qs.Common
import qs.DCommon.Widgets

Item {
    id: pill

    required property bool vertical
    required property string countryCode
    required property bool useFlagIcon
    required property bool privacyMode
    required property bool pillShowLocal
    required property bool vpnActive
    required property color pillColor
    required property string displayMode
    required property string displayText
    required property real textPixelSize

    readonly property bool showFlag: useFlagIcon && !privacyMode && !pillShowLocal && countryCode !== ""
    readonly property bool showText: displayMode !== "icon" && displayText !== ""

    implicitWidth: contentGrid.implicitWidth
    implicitHeight: contentGrid.implicitHeight
    width: implicitWidth
    height: implicitHeight

    signal middleClicked()

    Grid {
        id: contentGrid

        columns: pill.vertical ? 1 : 3
        rowSpacing: Theme.spacingXS
        columnSpacing: Theme.spacingS
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Image {
            source: pill.countryCode ? "./flags/" + pill.countryCode.toLowerCase() + ".png" : ""
            width: Theme.iconSizeMedium
            height: Math.round(Theme.iconSizeMedium * 0.7)
            fillMode: Image.PreserveAspectFit
            visible: pill.showFlag
            smooth: true
            asynchronous: true
            cache: true
        }

        DIcon {
            name: pill.privacyMode ? "visibility_off" : (pill.pillShowLocal ? "lan" : (pill.vpnActive ? "vpn_key" : "public"))
            size: Theme.iconSizeSmall
            color: pill.pillColor
            visible: !pill.showFlag
        }

        StyledText {
            text: pill.displayText
            color: pill.pillColor
            font.pixelSize: pill.textPixelSize
            visible: pill.showText
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton)
                pill.middleClicked();
        }
    }
}
