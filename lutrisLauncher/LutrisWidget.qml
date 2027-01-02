import QtQuick
import QtQuick.Effects
import Quickshell
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import "./LutrisLogic.js" as Logic

PluginComponent {
    id: root

    property bool isLoading: false
    property string statusMessage: ""

    property int launchingId: -1
    readonly property bool isLaunching: launchingId !== -1
    property string currentSlug: ""
    property bool _internalUpdate: false
    property var _gamesGridRef: null

    Component.onCompleted: {
        const cached = pluginData.cachedGames
        if (cached && cached.length > 0) {
            gamesModel.clear()
            for (let i = 0; i < cached.length; i++)
                gamesModel.append(cached[i])
            updateFilteredModel()
            statusMessage = I18n.trFor("lutrisLauncher", "%1 games (cached)").arg(cached.length)
        }
        fetchGames()
    }

    ListModel {
        id: gamesModel
    }

    ListModel {
        id: filteredGamesModel
    }

    property string searchQuery: ""
    property bool favoriteOnly: false
    property bool blacklistOnly: false

    property int sortMode: pluginData.sortMode ?? 0
    property var favorites: pluginData.favorites ?? []
    property var playCounts: pluginData.playCounts ?? {}
    property var blacklist: pluginData.blacklist ?? []
    property string dateFormat: pluginData.dateFormat ?? "YYYY - MM - DD"

    function getFormattedDate(timestamp) {
        return Logic.getFormattedDate(timestamp, root.dateFormat)
    }

    onPluginDataChanged: {
        if (pluginData.blacklist !== undefined) {
            let blacklistChanged = false
            if (!root.blacklist || root.blacklist.length !== pluginData.blacklist.length) {
                blacklistChanged = true
            } else {
                for (let i = 0; i < pluginData.blacklist.length; i++) {
                    if (root.blacklist[i] !== pluginData.blacklist[i]) {
                        blacklistChanged = true
                        break
                    }
                }
            }
            if (blacklistChanged) {
                blacklist = pluginData.blacklist
                updateFilteredModel()
            }
        }
        if (pluginData.dateFormat !== undefined)
            dateFormat = pluginData.dateFormat
    }

    readonly property var sortModes: [
        { label: I18n.trFor("lutrisLauncher", "Name"), icon: "sort_by_alpha" },
        { label: I18n.trFor("lutrisLauncher", "Recently Played"), icon: "history" },
        { label: I18n.trFor("lutrisLauncher", "Most Played"), icon: "trending_up" }
    ]

    function fetchGames() {
        isLoading = true
        statusMessage = I18n.trFor("lutrisLauncher", "Loading games...")

        Proc.runCommand(
            "lutris-launcher-fetch",
            ["python3", "-c", Logic.fetchScript],
            function(output, exitCode) {
                isLoading = false
                if (exitCode !== 0 || !output || output.trim() === "") {
                    statusMessage = I18n.trFor("lutrisLauncher", "Error reading Lutris database")
                    console.warn("Lutris Launcher: DB query failed:", output)
                    return
                }
                try {
                    const parsedGames = JSON.parse(output.trim())

                    Logic.sortGames(parsedGames, root.sortMode, root.favorites, root.playCounts)

                    gamesModel.clear()
                    for (let i = 0; i < parsedGames.length; i++)
                        gamesModel.append(parsedGames[i])
                    if (pluginService)
                        pluginService.savePluginData(pluginId, "cachedGames", parsedGames)

                    updateFilteredModel()
                    statusMessage = I18n.trFor("lutrisLauncher", "%1 games found").arg(parsedGames.length)
                } catch (e) {
                    console.error("Lutris Launcher: Error parsing DB output:", e)
                    statusMessage = I18n.trFor("lutrisLauncher", "Error parsing game list")
                }
            },
            0,
            undefined,
            root
        )
    }

    function launchGame(gameId, slug) {
        if (isLaunching)
            return

        launchingId = gameId

        const newCounts = Object.assign({}, playCounts)
        if (!newCounts[slug])
            newCounts[slug] = { count: 0, lastPlayed: 0 }
        newCounts[slug].count++
        newCounts[slug].lastPlayed = Date.now()
        playCounts = newCounts
        saveStats()

        Quickshell.execDetached(["xdg-open", "lutris:rungameid/" + gameId])

        launchResetTimer.restart()
    }

    Timer {
        id: launchResetTimer
        interval: 20000
        repeat: false
        onTriggered: root.launchingId = -1
    }

    function updateFilteredModel() {
        root._internalUpdate = true
        const previousSlug = root.currentSlug
        filteredGamesModel.clear()
        const query = searchQuery.toLowerCase().trim()

        const blackSet = new Set(root.blacklist || [])
        let foundIndex = -1
        let currentCount = 0

        for (let i = 0; i < gamesModel.count; i++) {
            const game = gamesModel.get(i)
            const isBlacklisted = blackSet.has(game.slug)

            if (blacklistOnly ? !isBlacklisted : isBlacklisted)
                continue

            const matchesSearch = query === "" || (game.name && game.name.toLowerCase().includes(query))
            const matchesFavorite = !favoriteOnly || root.isFavorite(game.slug)
            if (matchesSearch && matchesFavorite) {
                if (game.slug === previousSlug)
                    foundIndex = currentCount

                filteredGamesModel.append({
                    id: game.id,
                    name: game.name,
                    slug: game.slug,
                    coverPath: game.coverPath,
                    isBlacklisted: isBlacklisted
                })
                currentCount++
            }
        }

        if (foundIndex === -1 && filteredGamesModel.count > 0)
            foundIndex = 0

        if (foundIndex !== -1) {
            Qt.callLater(() => {
                if (root._gamesGridRef) {
                    root._gamesGridRef.currentIndex = foundIndex
                    if (root._gamesGridRef.currentIndex >= 0 && root._gamesGridRef.currentIndex < filteredGamesModel.count)
                        root.currentSlug = filteredGamesModel.get(root._gamesGridRef.currentIndex).slug
                }
                root._internalUpdate = false
            })
        } else {
            root._internalUpdate = false
            root.currentSlug = ""
        }
    }

    function onSearchTextChanged(text) {
        root.searchQuery = text
        updateFilteredModel()
    }

    function saveStats() {
        try {
            if (pluginService) {
                pluginService.savePluginData(pluginId, "favorites", favorites)
                pluginService.savePluginData(pluginId, "playCounts", playCounts)
                pluginService.savePluginData(pluginId, "sortMode", sortMode)
                pluginService.savePluginData(pluginId, "blacklist", blacklist)
            }
        } catch (e) {
            console.warn("Lutris Launcher: Failed to save stats", e)
        }
    }

    function toggleFavorite(slug) {
        const newFavs = favorites.slice()
        const idx = newFavs.indexOf(slug)
        if (idx >= 0) {
            newFavs.splice(idx, 1)
        } else {
            newFavs.push(slug)
            const newBlacklist = (root.blacklist || []).slice()
            const bIdx = newBlacklist.indexOf(slug)
            if (bIdx >= 0) {
                newBlacklist.splice(bIdx, 1)
                root.blacklist = newBlacklist
            }
        }
        favorites = newFavs
        saveStats()
        updateFilteredModel()
    }

    function isFavorite(slug) {
        return favorites.indexOf(slug) >= 0
    }

    function toggleBlacklist(slug) {
        const currentBlacklist = (root.blacklist || []).slice()
        const idx = currentBlacklist.indexOf(slug)
        if (idx >= 0)
            currentBlacklist.splice(idx, 1)
        else
            currentBlacklist.push(slug)
        root.blacklist = currentBlacklist
        if (pluginService)
            pluginService.savePluginData(pluginId, "blacklist", currentBlacklist)
        updateFilteredModel()
    }

    function sortGamesInternal() {
        const games = []
        for (let i = 0; i < gamesModel.count; i++) {
            const g = gamesModel.get(i)
            games.push({
                id: g.id,
                name: g.name,
                slug: g.slug,
                coverPath: g.coverPath
            })
        }
        Logic.sortGames(games, root.sortMode, root.favorites, root.playCounts)
        gamesModel.clear()
        for (let j = 0; j < games.length; j++)
            gamesModel.append(games[j])
        updateFilteredModel()
    }

    function cycleSortMode() {
        sortMode = (sortMode + 1) % sortModes.length
        saveStats()
        sortGamesInternal()
    }

    component BarPillIcon: DIcon {
        readonly property bool busy: root.isLaunching || root.isLoading

        name: busy ? "refresh" : "sports_esports"
        size: Theme.iconSizeSmall
        color: busy ? Theme.warning : Theme.primary

        NumberAnimation on rotation {
            from: 0
            to: 360
            duration: 1000
            loops: Animation.Infinite
            running: busy
        }

        Behavior on rotation {
            enabled: !busy
            NumberAnimation {
                duration: 300
                easing.type: Easing.OutQuad
            }
        }

        onBusyChanged: {
            if (!busy)
                rotation = 0
        }

        Component.onCompleted: {
            if (!busy)
                rotation = 0
        }
    }

    horizontalBarPill: Component {
        BarPillIcon {
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    verticalBarPill: Component {
        BarPillIcon {
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }

    popoutContent: Component {
        FocusScope {
            id: contentFocusScope
            width: parent ? parent.width : 0
            implicitHeight: mainContent.implicitHeight
            focus: true

            property var parentPopout: null
            Connections {
                target: contentFocusScope.parentPopout
                function onOpened() {
                    Qt.callLater(() => searchField.forceActiveFocus())
                }
            }

            PopoutComponent {
                id: mainContent
                width: parent.width

                Component.onDestruction: {
                    root.searchQuery = ""
                    root.updateFilteredModel()
                }

                Column {
                    width: parent.width
                    spacing: Theme.spacingM

                    Row {
                        width: parent.width
                        height: 44
                        spacing: Theme.spacingS

                        function focusGrid() {
                            if (root.isLaunching)
                                return
                            if (filteredGamesModel.count > 0) {
                                gamesGrid.currentIndex = 0
                                gamesGrid.forceActiveFocus()
                            }
                        }

                        DSearchField {
                            id: searchField
                            width: Math.max(120, parent.width - (statusBadge.visible ? statusBadge.width + Theme.spacingS : 0) - actionsRow.width - Theme.spacingS)
                            height: parent.height
                            placeholderText: I18n.trFor("lutrisLauncher", "Search your library...")
                            backgroundColor: Theme.surfaceContainerLow
                            normalBorderColor: "transparent"
                            focusedBorderColor: Theme.primary
                            onTextEdited: root.onSearchTextChanged(text)
                            onTextChanged: {
                                if (text === "") {
                                    root.searchQuery = ""
                                    root.updateFilteredModel()
                                }
                            }
                            Keys.onDownPressed: parent.focusGrid()
                            Keys.onTabPressed: parent.focusGrid()
                        }

                        StyledText {
                            id: statusBadge
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.isLaunching ? I18n.trFor("lutrisLauncher", "Launching...") : root.statusMessage
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            visible: text.length > 0
                        }

                        Row {
                            id: actionsRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.spacingXS

                            DIconButton {
                                width: Theme.buttonHeightS
                                height: Theme.buttonHeightS
                                buttonSize: Theme.buttonHeightS
                                round: false
                                variant: "tonal"
                                iconName: root.sortModes[root.sortMode].icon
                                containerColor: Theme.surfaceContainerHigh
                                contentColor: Theme.surfaceText
                                tooltipText: root.sortModes[root.sortMode].label
                                onClicked: root.cycleSortMode()
                            }

                            DIconButton {
                                width: Theme.buttonHeightS
                                height: Theme.buttonHeightS
                                buttonSize: Theme.buttonHeightS
                                round: false
                                variant: "tonal"
                                iconName: "star"
                                containerColor: root.favoriteOnly ? Theme.warning : Theme.surfaceContainerHigh
                                contentColor: root.favoriteOnly ? Theme.onPrimary : Theme.surfaceText
                                tooltipText: root.favoriteOnly ? I18n.trFor("lutrisLauncher", "Show All Games") : I18n.trFor("lutrisLauncher", "Favorites Only")
                                onClicked: {
                                    root.favoriteOnly = !root.favoriteOnly
                                    if (root.favoriteOnly)
                                        root.blacklistOnly = false
                                    root.updateFilteredModel()
                                }
                            }

                            DIconButton {
                                width: Theme.buttonHeightS
                                height: Theme.buttonHeightS
                                buttonSize: Theme.buttonHeightS
                                round: false
                                variant: "tonal"
                                iconName: "visibility_off"
                                containerColor: root.blacklistOnly ? Theme.error : Theme.surfaceContainerHigh
                                contentColor: root.blacklistOnly ? Theme.onPrimary : Theme.surfaceText
                                tooltipText: root.blacklistOnly ? I18n.trFor("lutrisLauncher", "Show Active Games") : I18n.trFor("lutrisLauncher", "Hidden Games")
                                onClicked: {
                                    root.blacklistOnly = !root.blacklistOnly
                                    if (root.blacklistOnly)
                                        root.favoriteOnly = false
                                    root.updateFilteredModel()
                                }
                            }

                            DRefreshButton {
                                width: Theme.buttonHeightS
                                height: Theme.buttonHeightS
                                buttonSize: Theme.buttonHeightS
                                circular: false
                                busy: root.isLoading
                                backgroundColor: Theme.surfaceContainerHigh
                                iconColor: root.isLoading ? Theme.surfaceVariantText : Theme.surfaceText
                                onClicked: root.fetchGames()
                            }
                        }
                    }

                    Item {
                        width: parent.width
                        height: root.isLoading ? 300 : (filteredGamesModel.count > 0 ? Math.min(500, gamesGrid.contentHeight) : 300)
                        clip: true

                        DGridView {
                            id: gamesGrid
                            anchors.fill: parent
                            visible: !root.isLoading && filteredGamesModel.count > 0
                            model: filteredGamesModel
                            cellWidth: Math.floor(parent.width / 4)
                            cellHeight: 220
                            focus: false

                            Component.onCompleted: root._gamesGridRef = gamesGrid
                            Component.onDestruction: {
                                if (root._gamesGridRef === gamesGrid)
                                    root._gamesGridRef = null
                            }

                            highlightFollowsCurrentItem: true
                            highlightMoveDuration: 0
                            keyNavigationEnabled: !root.isLaunching

                            onCurrentIndexChanged: {
                                if (!root._internalUpdate && currentIndex >= 0 && currentIndex < model.count)
                                    root.currentSlug = model.get(currentIndex).slug
                            }

                            highlight: null

                            Keys.onTabPressed: {
                                if (root.isLaunching)
                                    return
                                currentIndex = (currentIndex < count - 1) ? currentIndex + 1 : 0
                            }

                            Keys.onUpPressed: {
                                if (root.isLaunching)
                                    return
                                if (currentIndex < 4)
                                    searchField.forceActiveFocus()
                                else
                                    currentIndex -= 4
                            }

                            Keys.onBacktabPressed: {
                                if (root.isLaunching)
                                    return
                                if (currentIndex > 0)
                                    currentIndex--
                                else
                                    searchField.forceActiveFocus()
                            }

                            Keys.onReturnPressed: launchCurrent()
                            Keys.onEnterPressed: launchCurrent()
                            Keys.onSpacePressed: launchCurrent()

                            function launchCurrent() {
                                const item = model.get(currentIndex)
                                if (item)
                                    root.launchGame(item.id, item.slug)
                            }

                            delegate: Item {
                                id: delegateItem

                                width: gamesGrid.cellWidth
                                height: gamesGrid.cellHeight

                                readonly property bool isCurrent: GridView.isCurrentItem

                                Column {
                                    anchors.centerIn: parent
                                    width: parent.width - Theme.spacingS
                                    spacing: Theme.spacingXS

                                    Rectangle {
                                        id: coverContainer
                                        width: parent.width
                                        height: 180
                                        color: Theme.surfaceContainer
                                        radius: Theme.cornerRadius
                                        clip: true
                                        opacity: (root.isLaunching && model.id !== root.launchingId) ? 0.5 : 1.0
                                        z: delegateItem.isCurrent ? 5 : 1

                                        SequentialAnimation {
                                            id: clickAnimation
                                            NumberAnimation { target: coverContainer; property: "scale"; from: 1.0; to: 0.95; duration: 100; easing.type: Easing.OutQuad }
                                            NumberAnimation { target: coverContainer; property: "scale"; from: 0.95; to: 1.0; duration: 150; easing.type: Easing.OutQuad }
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            color: "transparent"
                                            border.width: model.id === root.launchingId ? 4 : 0
                                            border.color: Theme.warning
                                            radius: parent.radius
                                            visible: model.id === root.launchingId

                                            DSpinner {
                                                anchors.centerIn: parent
                                                size: 48
                                                color: Theme.warning
                                                running: model.id === root.launchingId
                                            }

                                            SequentialAnimation on opacity {
                                                loops: Animation.Infinite
                                                running: model.id === root.launchingId
                                                NumberAnimation { from: 1.0; to: 0.6; duration: 800; easing.type: Easing.InOutQuad }
                                                NumberAnimation { from: 0.6; to: 1.0; duration: 800; easing.type: Easing.InOutQuad }
                                            }
                                        }

                                        Image {
                                            id: coverImage
                                            anchors.fill: parent
                                            source: model.coverPath ? "file://" + model.coverPath : ""
                                            fillMode: Image.PreserveAspectCrop
                                            visible: Boolean(model.coverPath)
                                            layer.enabled: visible
                                            layer.effect: MultiEffect {
                                                maskEnabled: true
                                                maskSource: ShaderEffectSource {
                                                    sourceItem: Rectangle {
                                                        width: coverImage.width
                                                        height: coverImage.height
                                                        radius: coverContainer.radius
                                                    }
                                                }
                                            }
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            color: Theme.withAlpha(Theme.primary, 0.1)
                                            border.width: 3
                                            border.color: Theme.primary
                                            radius: parent.radius
                                            z: 2
                                            opacity: delegateItem.isCurrent ? 1.0 : 0.0
                                            Behavior on opacity {
                                                NumberAnimation {
                                                    duration: 150
                                                }
                                            }
                                        }

                                        DIcon {
                                            anchors.centerIn: parent
                                            name: "image"
                                            size: Theme.iconSizeLarge
                                            color: Theme.surfaceVariantText
                                            visible: !model.coverPath
                                        }

                                        MouseArea {
                                            id: tileMouseArea
                                            anchors.fill: parent
                                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                                            hoverEnabled: true
                                            cursorShape: root.isLaunching ? Qt.ArrowCursor : Qt.PointingHandCursor
                                            enabled: !root.isLaunching

                                            onClicked: mouse => {
                                                if (root.isLaunching)
                                                    return

                                                gamesGrid.currentIndex = index

                                                if (mouse.button === Qt.LeftButton) {
                                                    clickAnimation.start()
                                                    root.launchGame(model.id, model.slug)
                                                } else if (mouse.button === Qt.RightButton) {
                                                    infoPanel.visible = true
                                                }
                                            }
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            color: Theme.primary
                                            opacity: tileMouseArea.containsMouse ? 0.1 : 0
                                            radius: parent.radius
                                            Behavior on opacity {
                                                NumberAnimation {
                                                    duration: 200
                                                }
                                            }
                                        }

                                        Rectangle {
                                            id: infoPanel
                                            anchors.fill: parent
                                            color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.85)
                                            visible: false
                                            radius: parent.radius
                                            z: 10
                                            border.width: 1
                                            border.color: Theme.withAlpha(Theme.outline, 0.2)

                                            MouseArea {
                                                anchors.fill: parent
                                                onClicked: infoPanel.visible = false
                                            }

                                            Column {
                                                anchors.centerIn: parent
                                                width: parent.width - Theme.spacingM
                                                spacing: Theme.spacingS

                                                StyledText {
                                                    width: parent.width
                                                    text: root.getFormattedDate(root.playCounts[model.slug] ? root.playCounts[model.slug].lastPlayed : null)
                                                    font.bold: true
                                                    font.pixelSize: Theme.fontSizeSmall
                                                    color: Theme.primary
                                                    horizontalAlignment: Text.AlignHCenter
                                                }

                                                StyledText {
                                                    width: parent.width
                                                    text: I18n.trFor("lutrisLauncher", "Plays: ") + ((root.playCounts[model.slug] && root.playCounts[model.slug].count) || 0)
                                                    font.pixelSize: Theme.fontSizeSmall
                                                    horizontalAlignment: Text.AlignHCenter
                                                }

                                                DButton {
                                                    width: parent.width - Theme.spacingS
                                                    buttonHeight: Theme.buttonHeightXS
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    text: model.isBlacklisted ? I18n.trFor("lutrisLauncher", "Unhide") : I18n.trFor("lutrisLauncher", "Hide")
                                                    iconName: model.isBlacklisted ? "visibility" : "block"
                                                    backgroundColor: Theme.surfaceContainerHigh
                                                    textColor: model.isBlacklisted ? Theme.primary : Theme.error
                                                    enabled: model.isBlacklisted || !root.isFavorite(model.slug)
                                                    onClicked: {
                                                        root.toggleBlacklist(model.slug)
                                                        infoPanel.visible = false
                                                    }
                                                    z: 11
                                                }

                                                StyledText {
                                                    visible: !model.isBlacklisted && root.isFavorite(model.slug)
                                                    text: I18n.trFor("lutrisLauncher", "Can't hide favorites")
                                                    font.pixelSize: Theme.fontSizeSmall
                                                    color: Theme.error
                                                    horizontalAlignment: Text.AlignHCenter
                                                    width: parent.width
                                                }

                                                DButton {
                                                    width: Theme.buttonHeightS
                                                    buttonHeight: Theme.buttonHeightXXS
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    text: I18n.trFor("lutrisLauncher", "Close")
                                                    backgroundColor: "transparent"
                                                    textColor: Theme.surfaceVariantText
                                                    onClicked: infoPanel.visible = false
                                                    z: 11
                                                }
                                            }
                                        }

                                        DIconButton {
                                            width: Theme.buttonHeightXS
                                            height: Theme.buttonHeightXS
                                            buttonSize: Theme.buttonHeightXS
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.margins: Theme.spacingS
                                            round: true
                                            variant: "tonal"
                                            iconName: root.isFavorite(model.slug) ? "star" : "star_border"
                                            containerColor: root.isFavorite(model.slug) ? Theme.warning : Theme.surfaceContainerHigh
                                            contentColor: root.isFavorite(model.slug) ? Theme.onPrimary : Theme.surfaceVariantText
                                            enabled: !root.isLaunching
                                            onClicked: root.toggleFavorite(model.slug)
                                        }
                                    }

                                    StyledText {
                                        width: parent.width
                                        text: model.name || model.slug
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.weight: delegateItem.isCurrent ? Font.Bold : Font.Normal
                                        color: (root.isLaunching && model.id !== root.launchingId) ? Theme.surfaceVariantText : Theme.surfaceText
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                }
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: Theme.spacingM
                            visible: root.isLoading

                            DSpinner {
                                size: 48
                                color: Theme.primary
                                anchors.horizontalCenter: parent.horizontalCenter
                                running: root.isLoading
                            }

                            StyledText {
                                text: I18n.trFor("lutrisLauncher", "Synchronizing with Lutris...")
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceVariantText
                                anchors.horizontalCenter: parent.horizontalCenter
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 64
                            spacing: Theme.spacingM
                            visible: !root.isLoading && filteredGamesModel.count === 0

                            DIcon {
                                name: root.searchQuery !== "" ? "search_off" : "sports_esports"
                                size: 48
                                color: Theme.surfaceContainerHighest
                                anchors.horizontalCenter: parent.horizontalCenter
                            }

                            StyledText {
                                text: root.searchQuery !== "" ? I18n.trFor("lutrisLauncher", "No matches for '") + root.searchQuery + "'" : I18n.trFor("lutrisLauncher", "Your library is empty")
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceVariantText
                                horizontalAlignment: Text.AlignHCenter
                                width: parent.width
                            }

                            DButton {
                                text: I18n.trFor("lutrisLauncher", "Clear Filters")
                                visible: root.searchQuery !== "" || root.favoriteOnly || root.blacklistOnly
                                anchors.horizontalCenter: parent.horizontalCenter
                                onClicked: {
                                    root.searchQuery = ""
                                    root.favoriteOnly = false
                                    root.blacklistOnly = false
                                    root.updateFilteredModel()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    popoutWidth: 600
}
