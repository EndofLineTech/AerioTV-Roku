sub init()
    m.top.focusable = true
    m.task = invalid
    m.descriptionTask = invalid
    m.tmdbTask = invalid
    m.discoveryStack = []
    m.items = []
    m.dialog = invalid
    m.tiles = []
    m.index = 0
    m.pageNumber = 1
    m.kind = "movie"
    m.query = ""
    m.category = ""
    m.providerId = ""
    m.seriesId = ""
    m.ordering = "name"
    m.shelf = "catalog"
    m.targetDetailKind = ""
    m.pendingSeriesTarget = invalid
    m.pendingShelfNext = invalid
    m.fromUnifiedSearch = false
    m.playWhenReady = false
    m.playFromStart = false
    m.failure = ""
    m.bypassCache = false
    background = uiRect(m.top, 0, 0, 1920, 1080, "0x0A1628FF")
    m.top.removeChild(background)
    m.top.insertChild(background, 0)
    m.primaryNavigation = m.top.findNode("primaryNavigation")
    m.libraryNavigation = m.top.findNode("libraryNavigation")
    m.primaryNavigation.observeField("selection", "onLibraryPrimarySelection")
    m.primaryNavigation.observeField("exitRequested", "onLibraryPrimaryExit")
    m.libraryNavigation.observeField("selection", "onLibraryTabSelection")
    m.libraryNavigation.observeField("exitRequested", "onLibraryTabExit")
    updateLibraryTabs()
    m.heading = uiLabel(m.top, "Movies", 96, 91, 280, 55, 32)
    m.status = uiLabel(m.top, "", 96, 154, 1728, 40, 24, "0x9EB5C9FF")
    for i = 0 to 19
        root = m.top.createChild("Group")
        border = uiSurface(root, 68, 0, 200, 296, 12, "0x263549FF")
        poster = root.createChild("Poster")
        poster.translation = [72, 4]
        poster.width = 192
        poster.height = 288
        poster.loadWidth = 192
        poster.loadHeight = 288
        poster.loadDisplayMode = "scaleToFit"
        corners = []
        names = ["tl", "tr", "bl", "br"]
        positions = [[72, 4], [256, 4], [72, 284], [256, 284]]
        for j = 0 to 3
            mask = root.createChild("Poster")
            mask.uri = "pkg:/images/ui-cutout-" + names[j] + ".png"
            mask.translation = positions[j]
            mask.width = 8
            mask.height = 8
            mask.loadDisplayMode = "scaleToFill"
            corners.push(mask)
        end for
        title = uiLabel(root, "", 4, 304, 328, 52, uiTypeSize("body"))
        title.wrap = true
        title.maxLines = 2
        title.horizAlign = "center"
        fact = uiLabel(root, "", 4, 354, 328, 26, uiTypeSize("caption"), "0x9EB5C9FF")
        fact.horizAlign = "center"
        m.tiles.push({root: root, border: border, poster: poster, title: title, fact: fact, corners: corners})
    end for
    hints = uiRemoteHints(m.top, 96, 990, 1728, 40, 23)
    hints.text = "Up from first row  Navigation    OK  Details    *  Library options    FF / Rew  Pages    Back  Return"
end sub

sub configureVod()
    m.userSessionId = userViewSession(m.top.config)
    cancelVod()
    dismissVodDialog()
    m.discoveryStack = []
    m.discoveryAnchor = invalid
    m.discoveryPerson = ""
    m.items = []
    m.detail = invalid
    m.expectedDetail = invalid
    for each tile in m.tiles
        tile.poster.uri = ""
        tile.title.text = ""
    end for
    if m.top.config = invalid then return
    m.kind = m.top.config.kind
    updateLibraryTabs()
    m.pageNumber = 1
    m.index = 0
    m.query = ""
    m.category = ""
    m.providerId = ""
    m.seriesId = ""
    m.items = []
    m.ordering = "name"
    m.parentPage = invalid
    m.versionItem = invalid
    m.versionReturn = invalid
    m.relationId = ""
    m.versionFor = ""
    m.targetDetailKind = ""
    m.pendingSeriesTarget = invalid
    m.pendingShelfNext = invalid
    m.fromUnifiedSearch = false
    m.playWhenReady = false
    m.shelf = "catalog"
    if textValue(m.top.config.providerType) = "xtream" then m.shelf = "categories"
    m.failure = ""
    saved = m.top.config.bookmark
    if type(saved) = "roAssociativeArray"
        m.query = left(textValue(saved.query), 120)
        m.category = left(textValue(saved.category), 240)
        m.providerId = left(textValue(saved.providerId), 20)
        m.ordering = textValue(saved.ordering)
        m.pageNumber = textValue(saved.page).toInt()
        if m.pageNumber < 1 then m.pageNumber = 1
        m.index = textValue(saved.index).toInt()
        if m.index < 0 or m.index > 19 then m.index = 0
    end if
    if textValue(m.top.config.providerType) = "xtream"
        m.pageNumber = 1
        m.index = 0
        m.category = ""
        m.query = ""
    end if
    loadVodPage()
end sub

sub activateVod()
    m.top.visible = m.top.active
    if m.top.active
        m.lastSpokenVod = ""
        if m.shelf <> "catalog" and m.shelf <> "categories" and m.shelf <> "providers" then loadVodPage()
        drawVod()
        m.top.setFocus(true)
    else
        m.primaryNavigation.active = false
        m.libraryNavigation.active = false
        cancelVod()
    end if
end sub

sub onUnsupportedTitles()
    if m.top.active then drawVod()
end sub

' Device-local evidence from an earlier native format refusal on this Roku.
function vodTitleUnsupported(item as dynamic) as boolean
    if type(item) <> "roAssociativeArray" or type(m.top.unsupportedTitles) <> "roAssociativeArray" then return false
    uuid = textValue(item.uuid)
    return uuid <> "" and m.top.unsupportedTitles[uuid] = true
end function

sub refreshVodHistory()
    if m.top.active and m.top.config <> invalid and m.shelf = "recent" then loadVodPage()
end sub

sub cancelVod()
    cancelDescription()
    cancelTmdb()
    if m.task <> invalid
        m.task.unobserveField("result")
        cancelNetworkTask(m.task)
        m.task = invalid
    end if
end sub

sub openUnifiedSearchResult()
    selected = m.top.searchSelection
    config = m.top.config
    if not m.top.active or type(selected) <> "roAssociativeArray" or type(config) <> "roAssociativeArray" then return
    xtream = textValue(config.providerType) = "xtream"
    ' A media title page names the exact Xtream item; search results do not.
    if (xtream and selected.direct <> true) or selected.accountScope <> config.accountScope then return
    if selected.kind <> m.kind or (m.kind <> "movie" and m.kind <> "series") then return
    if not CreateObject("roRegex", "^[1-9][0-9]{0,9}$", "").isMatch(textValue(selected.id)) then return
    m.fromUnifiedSearch = true
    ' "Play from Playlist" on a media page: the title starts once its page is ready.
    m.playWhenReady = selected.play = true
    ' "Play from Beginning in Playlist" plays from the start even where there is a resume point.
    m.playFromStart = selected.restart = true
    m.shelf = "catalog"
    if xtream then m.shelf = "categories"
    m.query = left(textValue(selected.query), 120)
    m.category = ""
    m.providerId = ""
    m.pageNumber = 1
    m.index = 0
    m.items = []
    loadVodPage(selected.id)
end sub

sub loadVodPage(itemId = "" as string)
    cancelVod()
    if itemId = "" and (m.shelf = "people" or m.shelf = "related" or m.shelf = "person")
        loadDiscovery()
        return
    end if
    if itemId <> m.versionFor
        m.relationId = ""
        if itemId <> "" and type(m.top.permissions) = "roAssociativeArray"
            if m.top.permissions.level >= 10
                for each item in m.items
                    if item.id = itemId and item.kind = m.kind
                        saved = vodStateEntry(m.top.savedState, item)
                        m.relationId = textValue(saved.relationId)
                        exit for
                    end if
                end for
            end if
        end if
    end if
    m.failure = ""
    if itemId = ""
        m.expectedDetail = invalid
        m.targetDetailKind = ""
        m.items = []
    end if
    m.status.text = "Loading... Back cancels."
    savedShelf = m.shelf = "continue" or m.shelf = "watchlist" or m.shelf = "favorite" or m.shelf = "recent" or m.shelf = "hidden"
    if itemId = "" and savedShelf and textValue(m.top.config.providerType) <> "xtream"
        m.task = CreateObject("roSGNode", "VodShelfTask")
        tagTaskForCurrentUser(m.task)
        m.task.baseUrl = m.top.config.baseUrl
        m.task.apiKey = m.top.config.apiKey
        m.task.accountId = m.top.config.accountId
        m.task.savedState = m.top.savedState
        m.task.history = m.top.history
        m.task.shelf = m.shelf
        m.task.observeField("result", "onVodLoaded")
        m.task.control = "RUN"
        return
    end if
    if textValue(m.top.config.providerType) = "xtream"
        m.task = CreateObject("roSGNode", "XtreamVodTask")
        tagTaskForCurrentUser(m.task)
        m.task.baseUrl = m.top.config.baseUrl
        m.task.username = m.top.config.username
        m.task.password = m.top.config.password
        m.task.accountScope = m.top.config.accountScope
        m.task.kind = m.kind
        if itemId <> "" and m.targetDetailKind <> "" then m.task.kind = m.targetDetailKind
        m.task.pageNumber = m.pageNumber
        m.task.query = m.query
        m.task.category = m.category
        m.task.seriesId = m.seriesId
        if itemId <> "" and m.expectedDetail <> invalid and m.task.kind = "episode" then m.task.seriesId = m.expectedDetail.seriesId
        m.task.itemId = itemId
        if m.shelf = "categories" then m.task.operation = "categories"
        if itemId = "" and (m.shelf = "watchlist" or m.shelf = "favorite" or m.shelf = "recent")
            m.task.operation = "shelf"
            m.task.shelf = m.shelf
            m.task.savedState = m.top.savedState
            m.task.history = m.top.history
        end if
        m.task.observeField("result", "onVodLoaded")
        m.task.control = "RUN"
        return
    end if
    m.task = CreateObject("roSGNode", "VodTask")
    tagTaskForCurrentUser(m.task)
    m.task.baseUrl = m.top.config.baseUrl
    m.task.apiKey = m.top.config.apiKey
    m.task.accountId = m.top.config.accountId
    m.task.kind = m.kind
    m.task.pageNumber = m.pageNumber
    m.task.query = m.query
    m.task.category = m.category
    m.task.providerId = m.providerId
    m.task.seriesId = m.seriesId
    m.task.itemId = itemId
    if m.targetDetailKind <> "" and itemId <> "" then m.task.kind = m.targetDetailKind
    m.task.relationId = m.relationId
    m.task.ordering = m.ordering
    m.task.cacheEpoch = m.global.cacheEpoch
    m.task.bypassCache = m.bypassCache
    m.bypassCache = false
    if m.shelf <> "catalog" and m.shelf <> "categories" and m.shelf <> "providers" and m.shelf <> "versions" and itemId = "" then m.task.operation = "authorize"
    if m.shelf = "categories" then m.task.operation = "categories"
    if m.shelf = "providers" then m.task.operation = "providers"
    if m.shelf = "versions"
        m.task.operation = "versions"
        m.task.itemId = m.versionItem.id
        m.task.relationId = ""
    end if
    m.task.observeField("result", "onVodLoaded")
    m.task.control = "RUN"
end sub

sub onVodLoaded(event as object)
    if not isCurrentTaskEvent(event, m.task) then return
    result = event.getData()
    shelfResult = m.task.subtype() = "VodShelfTask"
    if m.task.subtype() = "XtreamVodTask" then shelfResult = m.task.operation = "shelf"
    targetResult = not shelfResult and m.task.operation = "seriesTarget"
    detail = false
    if not shelfResult then detail = m.task.itemId <> "" and m.task.operation <> "versions"
    m.task.unobserveField("result")
    m.task = invalid
    if targetResult
        if not result.ok
            m.pendingSeriesTarget = invalid
            m.failure = result.message
            drawVod()
            return
        end if
        selection = result.target
        if selection.status = "browse" or selection.status = "end"
            m.pendingSeriesTarget = invalid
            if selection.status = "end" then m.failure = "No next unwatched episode was confirmed. Browse episodes for this series."
            if selection.status = "browse" then m.failure = "The episode list is incomplete. Browse episodes to choose explicitly."
            drawVod()
            return
        end if
        if m.pendingSeriesTarget = invalid then return
        m.pendingSeriesTarget.key = selection.item.key
        m.pendingSeriesTarget.action = selection.status
        m.targetDetailKind = "episode"
        loadVodPage(selection.item.id)
        return
    end if
    if not result.ok
        m.expectedDetail = invalid
        if m.targetDetailKind <> "" then m.pendingSeriesTarget = invalid
        m.pendingShelfNext = invalid
        m.targetDetailKind = ""
        if result.relogin = true and textValue(m.top.config.providerType) = "xtream"
            m.top.authRejected = true
            return
        end if
        if detail
            m.relationId = ""
            m.versionFor = ""
        end if
        if not detail and m.pageNumber > 1 and result.status = 404
            m.pageNumber = 1
            m.index = 0
            loadVodPage()
            return
        end if
        m.failure = vodRetryStatus(result.message)
        drawVod()
        return
    end if
    if shelfResult
        if result.patches.count() > 0 then m.top.stateChange = userViewEvent({scope: m.top.config.accountScope, availability: result.patches}, m.userSessionId)
        m.items = result.items
        m.total = m.items.count()
        m.hasNext = false
        if m.index >= m.items.count() then m.index = 0
        if result.partial = true
            m.failure = vodRetryStatus("Some saved titles could not be checked.")
            if m.shelf = "continue" then m.failure = "Some completed series need explicit episode selection in TV Shows."
        end if
        drawVod()
        return
    end if
    if detail
        if m.expectedDetail <> invalid
            sameItem = result.item <> invalid
            if sameItem then sameItem = result.item.id = m.expectedDetail.id and result.item.key = m.expectedDetail.key and result.item.kind = m.expectedDetail.kind
            if sameItem and m.expectedDetail.kind = "episode" then sameItem = result.item.seriesId = m.expectedDetail.seriesId
            m.expectedDetail = invalid
            if not sameItem
                m.targetDetailKind = ""
                m.failure = "Saved title identity changed. Refresh the library to retry."
                drawVod()
                return
            end if
        end if
        if m.pendingSeriesTarget <> invalid or m.pendingShelfNext <> invalid
            expected = m.pendingSeriesTarget
            if expected = invalid then expected = m.pendingShelfNext
            validTarget = result.item <> invalid
            if validTarget then validTarget = result.item.kind = "episode" and result.item.seriesId = expected.seriesId and result.item.key = expected.key
            if not validTarget
                m.targetDetailKind = ""
                m.pendingSeriesTarget = invalid
                m.pendingShelfNext = invalid
                m.failure = "The next episode could not be verified. Browse episodes to choose explicitly."
                drawVod()
                return
            end if
        end if
        m.detail = result.item
        dismissVodDialog()
        dialog = CreateObject("roSGNode", "VodDetails")
        dialog.id = "vodDetails"
        m.top.appendChild(dialog)
        dialog.baseUrl = m.top.config.baseUrl
        dialog.apiKey = m.top.config.apiKey
        dialog.title = m.detail.title
        m.descriptionNotice = ""
        m.tmdbNotice = ""
        menu = buildDetailMenu()
        m.top.detailOpened = m.detail
        m.detailActions = menu.actions
        dialog.buttons = menu.buttons
        dialog.observeField("buttonSelected", "onVodDetailAction")
        dialog.observeField("wasClosed", "onVodDialogClosed")
        m.dialog = dialog
        renderDetailDescription()
        dialog.callFunc("focusActions")
        beginDescription()
        beginTmdb()
        drawVod()
        if m.playWhenReady = true
            first = m.detailActions[0]
            ' A show first looks up its next episode, then comes back here to play it.
            if first <> "seriesTarget" then m.playWhenReady = false
            if first = "resume" and m.playFromStart = true then first = "play"
            m.playFromStart = false
            if first = "seriesTarget" or first = "play" or first = "resume" then runDetailAction(first)
        end if
        return
    end if
    m.items = []
    for each item in result.items
        entry = vodStateEntry(m.top.savedState, item)
        if not vodItemHidden(m.top.savedState, item) then m.items.push(item)
    end for
    m.total = result.total
    m.hasNext = result.next <> ""
    seek = m.episodeSeek
    m.episodeSeek = invalid
    if seek <> invalid and seek.last <> invalid and m.kind = "episode" and m.seriesId = seek.seriesId and m.pageNumber = seek.page and m.query = ""
        found = vodEpisodeSeek(m.items, seek.last, m.pageNumber, m.hasNext)
        m.index = found.index
        if found.page > 0
            m.pageNumber = found.page
            if not found.found then m.episodeSeek = {seriesId: m.seriesId, page: found.page, last: seek.last}
            loadVodPage()
            return
        end if
    end if
    if m.index >= m.items.count() then m.index = 0
    drawVod()
end sub

sub drawVod()
    if m.kind = "movie" then m.libraryNavigation.selected = "movie" else m.libraryNavigation.selected = "series"
    if m.shelf = "continue" or m.shelf = "watchlist" or m.shelf = "favorite" or m.shelf = "recent" or m.shelf = "hidden" or m.shelf = "categories" then m.libraryNavigation.selected = m.shelf
    m.heading.text = "Movies"
    if m.kind = "series" then m.heading.text = "TV Shows"
    if m.kind = "episode" then m.heading.text = "Episodes"
    if m.shelf <> "catalog" then m.heading.text = "Library — " + m.shelf
    if m.shelf = "continue" then m.heading.text = "Continue Watching"
    if m.shelf = "watchlist" then m.heading.text = "To Watch"
    if m.shelf = "favorite" then m.heading.text = "Favorites"
    if m.shelf = "recent" then m.heading.text = "Recently Watched"
    if m.shelf = "hidden" then m.heading.text = "Hidden titles"
    if m.shelf = "categories" then m.heading.text = "Categories"
    if m.shelf = "providers" then m.heading.text = "Providers"
    if m.shelf = "versions" then m.heading.text = "Sources"
    headingSize = 32
    if m.shelf = "recent" or m.shelf = "continue" then headingSize = 24
    appearance = uiAppearance()
    scale = normalizeVodDisplayScale(appearance["vodDisplayScale"])
    titleSize = uiTypeSize("body")
    factSize = uiTypeSize("caption")
    compact = m.shelf = "categories" or m.shelf = "providers" or m.shelf = "versions"
    typographyKey = scale.toStr() + "|" + textValue(appearance.textSize) + "|" + textValue(appearance.subtextSize)
    if compact then typographyKey += "|compact"
    m.heading.translation = [96, 91]
    m.heading.width = 280
    m.heading.height = 55
    m.status.translation = [96, 154]
    m.status.width = 1728
    m.status.height = 40
    if scale <> 100
        ' Keep heading and full-width status on separate lines below the tabs.
        ' The two-row grid reflows below them without changing D-pad movement.
        m.heading.translation = [96, 143]
        m.heading.width = 680
        m.heading.height = 66
        m.status.translation = [96, 210]
        m.status.height = 62
    end if
    uiSetFont(m.heading, headingSize, "font", false, 0, scale)
    uiSetFont(m.status, 24, "font", true, 0, scale)
    if m.task = invalid and m.tmdbTask = invalid
        m.status.text = "Page " + m.pageNumber.toStr() + "  |  " + m.items.count().toStr() + " titles loaded"
        if m.total <> invalid then m.status.text += " of " + m.total.toStr()
        if m.items.count() = 0 then m.status.text = "No available titles match this account and search."
        if m.items.count() = 0 and m.shelf = "recent" then m.status.text = "No recently played titles are available for this account."
        if m.items.count() = 0 and m.shelf = "watchlist" then m.status.text = "Nothing in To Watch yet. Add a movie or TV show from its details."
        if m.items.count() = 0 and m.shelf = "favorite" then m.status.text = "No favorites yet. Add a movie or TV show from its details."
        if m.items.count() = 0 and m.hasNext = true then m.status.text = "Nothing visible on this page. FF loads the next page."
        if m.query <> "" then m.status.text += "  |  Search: " + m.query
        if m.category <> "" and m.shelf = "catalog" then m.status.text += "  |  " + m.category
        if m.providerId <> "" and m.shelf = "catalog" then m.status.text += "  |  Provider " + m.providerId
    end if
    if m.failure <> "" then m.status.text = m.failure
    if m.top.active and m.items.count() > m.index and m.index >= 0 and not m.primaryNavigation.active and not m.libraryNavigation.active and m.detail = invalid
        focused = m.items[m.index]
        identity = m.shelf + "|" + textValue(focused.kind) + "|" + textValue(focused.id) + "|" + m.index.toStr()
        if identity <> m.lastSpokenVod
            uiAnnounce(focused.title)
            m.lastSpokenVod = identity
        end if
    end if
    if (m.shelf = "related" or m.shelf = "person") and m.failure = "" and textValue(m.discoveryMessage) <> "" then m.status.text = m.discoveryMessage
    extraStatus = fitVodFailureStatus(scale)
    layout = vodTextLayout(scale, appearance.textSize, uiScaledFontSize(titleSize, 0, false, appearance, scale), uiScaledFontSize(factSize, 0, true, appearance, scale), extraStatus)
    for i = 0 to 19
        tile = m.tiles[i]
        placement = vodVisualTile(i, m.index, m.items.count(), compact, scale, extraStatus)
        tile.root.translation = [placement.x, placement.y]
        tile.root.visible = placement.visible
        tile.border.visible = i < m.items.count()
        tile.poster.visible = i < m.items.count() and not compact
        tile.title.visible = i < m.items.count()
        tile.fact.visible = i < m.items.count()
        if i < m.items.count()
            item = m.items[i]
            sourceVersion = compact and m.shelf = "versions" and item.kind = "version"
            tileTypographyKey = typographyKey
            if sourceVersion then tileTypographyKey += "|version"
            borderColor = "0x263549FF"
            if i = m.index then borderColor = "0x1AC4D8FF"
            uiSetColor(tile.border, borderColor)
            uiSetColor(tile.title, "0xE8F3FAFF")
            if compact
                style = uiControlStyle("action", false, i = m.index, true, false)
                tile.border.translation = [0, 0]
                tile.border.width = 336
                tile.border.height = 116
                tile.border.radius = 58
                borderColor = style.fill
                uiSetColor(tile.border, borderColor)
                tile.title.wrap = true
                uiSetColor(tile.title, style.ink)
                uiSetColor(tile.fact, style.ink)
            else
                uiReleaseCenteredLabel(tile.title)
                uiReleaseCenteredLabel(tile.fact)
                tile.title.maxLines = 2
                tile.border.translation = [layout.posterX - 4, 0]
                tile.border.width = layout.posterWidth + 8
                tile.border.height = layout.posterHeight + 8
                tile.border.radius = 12
                tile.poster.translation = [layout.posterX, 4]
                tile.poster.width = layout.posterWidth
                tile.poster.height = layout.posterHeight
                tile.title.translation = [4, layout.titleY]
                tile.title.width = 328
                tile.title.height = layout.titleHeight
                tile.fact.translation = [4, layout.factY]
                tile.fact.width = 328
                tile.fact.height = layout.factHeight
                uiSetColor(tile.fact, "0x9EB5C9FF")
            end if
            if not compact and tile.typographyKey <> tileTypographyKey
                uiSetFont(tile.title, titleSize, "font", false, 0, scale)
                uiSetFont(tile.fact, factSize, "font", true, 0, scale)
                tile.typographyKey = tileTypographyKey
            end if
            for j = 0 to tile.corners.count() - 1
                corner = tile.corners[j]
                corner.visible = not compact
                uiSetColor(corner, borderColor, "blendColor")
                px = tile.poster.translation[0]
                py = tile.poster.translation[1]
                if j mod 2 = 1 then px += tile.poster.width - 8
                if j >= 2 then py += tile.poster.height - 8
                corner.translation = [px, py]
            end for
            tile.title.text = item.title
            tile.fact.text = item.year + "  " + item.rating
            if item.kind = "episode" then tile.fact.text = "S" + item.season + " E" + item.episode
            if (m.shelf = "continue" or m.shelf = "recent") and item.kind = "episode" and textValue(item.seriesTitle) <> "" then tile.title.text = item.seriesTitle + " — " + item.title
            uri = vodArtworkUrl(m.top.config.baseUrl, item)
            if textValue(m.top.config.providerType) = "xtream" then uri = ""
            if not placement.visible or compact then uri = ""
            if item.metadataPending = true then tile.fact.text = "Refresh to verify"
            if item.unavailable = true
                tile.fact.text = "Unavailable — * to remove"
                uri = ""
            else if not compact and vodTitleUnsupported(item)
                tile.fact.text = "Won't play on Roku"
                uiSetColor(tile.fact, "0xF3C14BFF")
            end if
            if sourceVersion
                tile.title.text = textValue(item.sourceName)
                tile.fact.text = "Version " + item.id
            else if compact
                if tile.fact.text.trim() <> "" then tile.title.text += chr(10) + tile.fact.text.trim()
                tile.fact.visible = false
            end if
            if compact then layoutVodCompactCard(tile, scale, sourceVersion, tileTypographyKey)
            if placement.visible and not compact and uri = "" and tmdbImagePath(item.tmdbPosterPath) <> "" then uri = "https://image.tmdb.org/t/p/w185" + item.tmdbPosterPath
            if placement.visible and not compact and uri = "" and item.unavailable <> true then uri = "pkg:/images/channel-icon-hd.png"
            if tile.poster.uri <> uri
                agent = CreateObject("roHttpAgent")
                agent.setCertificatesFile("common:/certs/ca-bundle.crt")
                if trustedPageUrl(m.top.config.baseUrl, uri) <> "" then agent.setHeaders(dispatcharrRequestHeaders(m.top.config.apiKey, textValue(m.global.authHeaderMode), textValue(m.global.httpUserAgent)))
                tile.poster.setHttpAgent(agent)
                key = ""
                if trustedPageUrl(m.top.config.baseUrl, uri) <> "" then key = m.top.config.apiKey
                requestGateSetPoster(tile.poster, uri, key)
            end if
        else
            tile.poster.uri = ""
        end if
    end for
end sub

function fitVodFailureStatus(scale as integer) as integer
    m.status.wrap = false
    m.status.maxLines = 1
    if scale = 100 or m.failure = "" then return 0
    width = m.status.width
    m.status.width = 0
    measured = m.status.localBoundingRect().width
    m.status.width = width
    if measured > 0 and measured + 2 <= width then return 0
    ' Reserve a second line only for failures that need it. Tabs and the
    ' selected item stay put logically; the same tiles reflow below the text.
    extra = int(m.status.font.size * 1.12 + 0.9999)
    if extra mod 2 <> 0 then extra++
    m.status.height += extra
    m.status.wrap = true
    m.status.maxLines = 2
    return extra
end function

sub layoutVodCompactCard(tile as object, scale as integer, sourceVersion as boolean, typographyKey as string)
    cardHeight = 116
    ' Keep the optical ink offset inside each lane, not below the cap edge.
    titleY = 5
    titleHeight = cardHeight - 2 * titleY - 5
    factHeight = 0
    factFont = 0
    if sourceVersion
        factFont = uiScaledFontSize(16, 0, true, uiAppearance(), scale)
        ' Leave a full line for the stable discriminator even when the name
        ' wraps or truncates. Digits use less than one em; fit long IDs too.
        maxFactFont = int(264 / (len(tile.fact.text) * 0.7))
        if factFont > maxFactFont then factFont = maxFactFont
        factHeight = int(factFont * 1.12 + 0.9999)
        titleHeight -= factHeight + 8
    end if
    titleBase = uiTypeSize("body")
    titleFont = uiScaledFontSize(titleBase, titleHeight, false, uiAppearance(), scale)
    lines = int(titleHeight / (titleFont * 1.12))
    if lines > 3 then lines = 3
    tile.title.maxLines = lines
    uiCenterLabel(tile.title, 36, titleY, 264, titleHeight)
    if sourceVersion
        tile.fact.wrap = false
        tile.fact.maxLines = 1
        uiCenterLabel(tile.fact, 36, cardHeight - factHeight - 9, 264, factHeight)
    end if
    if sourceVersion then typographyKey += "|" + factFont.toStr()
    if tile.typographyKey <> typographyKey
        uiSetFont(tile.title, titleBase, "font", false, titleHeight, scale)
        if sourceVersion then uiSetFont(tile.fact, 16, "font", true, factHeight, scale, factFont)
        tile.typographyKey = typographyKey
    end if
    ' The same production centering path also gives host fixtures final bounds.
    uiPositionCenteredLabel(tile.title)
    if sourceVersion then uiPositionCenteredLabel(tile.fact)
end sub

sub refreshAppearance()
    if m.heading <> invalid then drawVod()
end sub

sub onVodDetailAction(event as object)
    if not isCurrentTaskEvent(event, m.dialog) then return
    choice = event.getData()
    if choice < 0 or choice >= m.detailActions.count() then return
    runDetailAction(m.detailActions[choice])
end sub

sub runDetailAction(action as string)
    dismissVodDialog()
    if action = "back"
        if m.fromUnifiedSearch then m.top.exitRequested = true
        return
    end if
    if action = "seriesTarget"
        if m.detail.kind <> "series" or textValue(m.top.config.providerType) = "xtream" then return
        cancelVod()
        m.pendingSeriesTarget = {seriesId: m.detail.id, key: "", action: ""}
        m.task = CreateObject("roSGNode", "VodTask")
        tagTaskForCurrentUser(m.task)
        m.task.baseUrl = m.top.config.baseUrl
        m.task.apiKey = m.top.config.apiKey
        m.task.accountId = m.top.config.accountId
        m.task.kind = "series"
        m.task.operation = "seriesTarget"
        m.task.seriesId = m.detail.id
        m.task.savedState = m.top.savedState
        m.task.observeField("result", "onVodLoaded")
        m.task.control = "RUN"
        m.status.text = "Checking episodes... Back cancels."
        return
    end if
    if action = "people" or action = "related"
        enterDiscovery(action, m.detail)
        return
    end if
    if action = "synopsis"
        m.synopsisPage = 0
        openFullSynopsis()
        return
    end if
    if action = "autoSource"
        m.relationId = ""
        m.versionFor = m.detail.id
        m.top.stateChange = userViewEvent({scope: m.detail.accountScope, item: m.detail, patch: {relationId: ""}}, m.userSessionId)
        updated = vodStateUpdate(m.top.savedState, m.detail, {relationId: ""})
        if updated <> invalid then m.top.savedState = updated
        loadVodPage(m.detail.id)
        return
    end if
    if action = "versions"
        m.versionItem = m.detail
        m.versionReturn = {items: m.items, index: m.index, page: m.pageNumber, shelf: m.shelf, total: m.total, hasNext: m.hasNext}
        m.shelf = "versions"
        m.pageNumber = 1
        m.index = 0
        loadVodPage()
        return
    end if
    if action = "links"
        dialog = CreateObject("roSGNode", "AerioDialog")
        dialog.title = "Open on another device"
        message = "External links; these do not play inside AerioTV."
        for each link in vodExternalLinks(m.detail)
            message += chr(10) + link
        end for
        dialog.message = message
        dialog.buttons = ["Close"]
        dialog.observeField("buttonSelected", "closeVodLink")
        dialog.observeField("wasClosed", "onVodDialogClosed")
        m.dialog = dialog
        m.top.getScene().dialog = dialog
        return
    end if
    entry = vodStateEntry(m.top.savedState, m.detail)
    if action = "watchlist" or action = "favorite" or action = "hidden" or action = "watched"
        patch = {}
        patch[action] = not entry[action]
        if action = "watched" then patch.position = 0
        m.top.stateChange = userViewEvent({scope: m.detail.accountScope, item: m.detail, patch: patch}, m.userSessionId)
        updated = vodStateUpdate(m.top.savedState, m.detail, patch)
        if updated <> invalid then m.top.savedState = updated
        if action = "hidden" or m.shelf <> "catalog" then loadVodPage()
        return
    end if
    if action = "episodes"
        saveLibraryBookmark()
        m.parentPage = {page: m.pageNumber, index: m.index, query: m.query, category: m.category, providerId: m.providerId}
        m.seriesId = m.detail.id
        m.kind = "episode"
        m.pageNumber = 1
        m.index = 0
        m.query = ""
        m.category = ""
        m.shelf = "catalog"
        m.items = []
        m.episodeSeek = {seriesId: m.seriesId, page: 1, last: vodLastEpisode(m.top.savedState, m.seriesId)}
        loadVodPage()
    else
        saveLibraryBookmark()
        m.detail.resume = 0
        if action = "resume" then m.detail.resume = vodResumePosition(entry, entry.duration)
        if action = "mp4" then m.detail.streamFormat = "mp4"
        if action = "mkv" then m.detail.streamFormat = "mkv"
        if action <> "resume" then m.top.stateChange = userViewEvent({scope: m.detail.accountScope, item: m.detail, patch: {position: 0, watched: false}}, m.userSessionId)
        m.top.playRequested = userViewEvent(m.detail, m.userSessionId)
    end if
end sub

sub onVodDialogClosed(event as object)
    if not isCurrentTaskEvent(event, m.dialog) then return
    dismissVodDialog()
    if m.fromUnifiedSearch then m.top.exitRequested = true
end sub

sub dismissVodDialog()
    cancelDescription()
    cancelTmdb()
    node = m.dialog
    m.dialog = invalid
    if node <> invalid
        node.unobserveField("buttonSelected")
        node.unobserveField("wasClosed")
        node.close = true
        if node.subtype() = "VodDetails" then m.top.removeChild(node)
    end if
    if m.top.active then m.top.setFocus(true)
    if m.top.active and m.status <> invalid then drawVod()
end sub

sub renderDetailDescription()
    if m.dialog = invalid or m.detail = invalid then return
    message = m.detail.year + "  " + left(m.detail.genre, 100)
    if vodTitleUnsupported(m.detail) then message = "Won't play on Roku: this Roku couldn't decode its video format last time." + chr(10) + message
    actors = left(m.detail.actors, 180)
    director = left(m.detail.director, 160)
    if m.detail.tmdb <> invalid
        message += chr(10) + "TMDB rating: " + m.detail.tmdb.rating
        if m.detail.tmdb.runtimeMinutes > 0 then message += "  |  Runtime (TMDB): " + m.detail.tmdb.runtimeMinutes.toStr() + " min"
        tmdbActors = ""
        tmdbDirectors = ""
        for each person in m.detail.tmdb.people
            if person.director = true
                if tmdbDirectors <> "" then tmdbDirectors += ", "
                tmdbDirectors += person.name
            end if
            if person.cast = true and len(tmdbActors) < 160
                if tmdbActors <> "" then tmdbActors += ", "
                tmdbActors += person.name
            end if
        end for
        if tmdbActors <> "" then actors = left(tmdbActors, 200)
        if tmdbDirectors <> "" then director = left(tmdbDirectors, 160)
    else
        message += chr(10) + "Provider rating: " + m.detail.rating
        if m.detail.duration > 0 then message += "  |  Provider runtime: " + (m.detail.duration \ 60).toStr() + " min"
    end if
    if m.detail.airDate <> "" then message += "  " + m.detail.airDate
    message += chr(10) + chr(10) + left(m.detail.description, 900)
    if actors <> "" then message += chr(10) + chr(10) + "Cast: " + actors
    if director <> "" then message += chr(10) + "Director / creator: " + director
    if m.descriptionNotice <> "" then message += chr(10) + m.descriptionNotice
    if m.detail.tmdb = invalid and textValue(m.tmdbNotice) <> "" then message += chr(10) + m.tmdbNotice
    m.dialog.message = message
    if type(m.dialog) <> "roAssociativeArray"
        if m.dialog.subtype() = "VodDetails"
            uri = vodArtworkUrl(m.top.config.baseUrl, m.detail)
            if textValue(m.top.config.providerType) = "xtream" then uri = ""
            m.dialog.posterUri = uri
            fallback = ""
            if textValue(m.detail.seriesLogoId) <> "" then fallback = m.top.config.baseUrl + "/api/vod/vodlogos/" + m.detail.seriesLogoId + "/cache/"
            if tmdbImagePath(m.detail.tmdbPosterPath) <> "" then fallback = "https://image.tmdb.org/t/p/w342" + m.detail.tmdbPosterPath
            m.dialog.fallbackUri = fallback
            m.dialog.tmdbUsed = m.detail.tmdb <> invalid
        end if
    end if
end sub

sub beginDescription()
    cancelDescription()
    if textValue(m.top.config.providerType) = "xtream" then return
    if descriptionLanguage(m.detail.description) = "en" then return
    if m.detail.kind <> "movie" and m.detail.kind <> "series" then return
    m.descriptionNotice = "Checking for an English summary... Playback is available."
    renderDetailDescription()
    m.descriptionDialog = m.dialog
    m.descriptionTask = CreateObject("roSGNode", "DescriptionTask")
    tagTaskForCurrentUser(m.descriptionTask)
    m.descriptionTask.baseUrl = m.top.config.baseUrl
    m.descriptionTask.apiKey = m.top.config.apiKey
    m.descriptionTask.accountId = m.top.config.accountId
    m.descriptionTask.item = m.detail
    m.descriptionTask.cacheEpoch = m.global.cacheEpoch
    m.descriptionTask.observeField("result", "onDescriptionLoaded")
    m.descriptionTask.control = "RUN"
end sub

sub cancelDescription()
    if m.descriptionTask <> invalid
        m.descriptionTask.unobserveField("result")
        cancelNetworkTask(m.descriptionTask)
        m.descriptionTask = invalid
    end if
    m.descriptionDialog = invalid
end sub

sub onDescriptionLoaded(event as object)
    if not isCurrentTaskEvent(event, m.descriptionTask) then return
    result = event.getData()
    dialog = m.descriptionDialog
    cancelDescription()
    if not m.top.active or m.dialog = invalid or dialog = invalid then return
    if not m.dialog.isSameNode(dialog) or m.detail.key <> result.key then return
    m.descriptionNotice = "No alternate English summary found; showing provider text."
    if m.detail.description = "" then m.descriptionNotice = "No description supplied by the provider."
    if result.ok
        if descriptionLanguage(m.detail.description) <> "en"
            m.detail.description = result.description
            m.descriptionNotice = "English provider summary."
        else
            m.descriptionNotice = ""
        end if
    else if descriptionLanguage(m.detail.description) = "en"
        m.descriptionNotice = ""
    end if
    ' Keep the existing Dialog/buttons/focus; update only its text.
    renderDetailDescription()
end sub

sub openVodOptions(advanced = false as boolean)
    dialog = CreateObject("roSGNode", "AerioDialog")
    dialog.title = "Library options"
    labels = ["Search"]
    if textValue(m.top.config.providerType) = "xtream" then labels = ["Search this category"]
    m.optionCodes = [0]
    permissions = m.top.permissions
    if type(permissions) = "roAssociativeArray"
        if permissions.movies = "allowed" then labels.push("Movies") : m.optionCodes.push(1)
        if permissions.series = "allowed" then labels.push("TV Shows") : m.optionCodes.push(2)
    end if
    if textValue(m.top.config.providerType) <> "xtream"
        for each choice in vodCatalogSortChoices(m.ordering, m.shelf, m.kind)
            labels.push("Sort: " + choice.title)
            if choice.value = "name" then m.optionCodes.push(14)
            if choice.value = "-created_at" then m.optionCodes.push(15)
            if choice.value = "-year" then m.optionCodes.push(16)
        end for
    end if
    labels.append(["Refresh", "Recently Watched", "To Watch", "Favorites", "Categories", "Close"])
    m.optionCodes.append([4, 20, 6, 21, 8, 10])
    if textValue(m.top.config.providerType) <> "xtream"
        labels.append(["Continue Watching", "Hidden titles", "Reset hidden list"])
        m.optionCodes.append([5, 7, 9])
    end if
    if type(permissions) = "roAssociativeArray"
        if permissions.level >= 10 and textValue(m.top.config.providerType) <> "xtream"
            labels.push("Filter by provider") : m.optionCodes.push(12)
            if m.items.count() > 0 and (m.kind = "movie" or m.kind = "episode") and m.shelf <> "versions" and m.shelf <> "categories" and m.shelf <> "providers"
                labels.push("Choose source for selected title") : m.optionCodes.push(13)
            end if
        end if
    end if
    if m.shelf = "continue" or m.shelf = "watchlist" or m.shelf = "favorite" or m.shelf = "recent" or m.shelf = "hidden"
        labels.push("Remove selected saved entry") : m.optionCodes.push(11)
    end if
    if m.shelf = "recent" then labels.push("Clear Recently Watched") : m.optionCodes.push(19)
    filtered = []
    codes = []
    if advanced
        dialog.title = "More library actions"
        filtered.push("Back to common actions") : codes.push(18)
    end if
    for i = 0 to labels.count() - 1
        code = m.optionCodes[i]
        common = code = 0 or code = 1 or code = 2 or code = 4 or code = 5 or code = 6 or code = 7 or code = 8 or code = 20 or code = 21
        if common <> advanced and code <> 10
            filtered.push(labels[i])
            codes.push(code)
        end if
    end for
    if not advanced then filtered.push("More library actions") : codes.push(17)
    filtered.push("Close") : codes.push(10)
    m.optionCodes = codes
    labels = filtered
    dialog.buttons = labels
    dialog.observeField("buttonSelected", "onVodOption")
    dialog.observeField("wasClosed", "onVodDialogClosed")
    m.dialog = dialog
    m.top.getScene().dialog = dialog
end sub

sub openVodSearch()
    dismissVodDialog()
    dialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    dialog.title = "Search permitted library"
    dialog.textEditBox.voiceEnabled = true
    dialog.text = m.query
    dialog.buttons = ["Search", "Cancel"]
    dialog.observeField("buttonSelected", "onVodSearch")
    dialog.observeField("wasClosed", "onVodDialogClosed")
    m.dialog = dialog
    m.top.getScene().dialog = dialog
end sub

sub onVodOption(event as object)
    if not isCurrentTaskEvent(event, m.dialog) then return
    choice = event.getData()
    if choice < 0 or choice >= m.optionCodes.count() then return
    choice = m.optionCodes[choice]
    dismissVodDialog()
    if choice = 17 or choice = 18
        openVodOptions(choice = 17)
        return
    end if
    if choice = 4 then m.bypassCache = true
    if choice = 0
        if textValue(m.top.config.providerType) = "xtream" and m.category = ""
            m.failure = "Choose a category before searching Xtream titles."
            drawVod()
            return
        end if
        openVodSearch()
        return
    else if choice = 1 or choice = 2
        m.shelf = "catalog"
        m.category = ""
        m.providerId = ""
        m.kind = "movie"
        if choice = 2 then m.kind = "series"
        m.seriesId = ""
        m.query = ""
        m.parentPage = invalid
    else if choice = 14 or choice = 15 or choice = 16
        if m.shelf <> "catalog" or (m.kind <> "movie" and m.kind <> "series") then return
        if choice = 14 then m.ordering = "name"
        if choice = 15 then m.ordering = "-created_at"
        if choice = 16 then m.ordering = "-year"
    else if choice = 5 or choice = 6 or choice = 7 or choice = 20 or choice = 21
        if choice = 5 then m.shelf = "continue"
        if choice = 6 then m.shelf = "watchlist"
        if choice = 7 then m.shelf = "hidden"
        if choice = 20 then m.shelf = "recent"
        if choice = 21 then m.shelf = "favorite"
    else if choice = 8
        m.shelf = "categories"
        m.query = ""
        m.category = ""
    else if choice = 9
        m.top.stateChange = userViewEvent({scope: m.top.config.accountScope, clearHidden: true}, m.userSessionId)
        m.shelf = "catalog"
    else if choice = 11
        if m.items.count() > 0
            item = m.items[m.index]
            if m.shelf = "recent"
                m.top.stateChange = userViewEvent({scope: m.top.config.accountScope, removeHistoryKey: item.key}, m.userSessionId)
                m.top.history = vodHistoryRemove(m.top.history, item.key)
                return
            else
                patch = {}
                if m.shelf = "favorite" then patch.favorite = false
                if m.shelf = "watchlist" then patch.watchlist = false
                if m.shelf = "hidden" then patch.hidden = false
                if m.shelf = "continue" then patch.position = 0 : patch.watched = false
                m.top.stateChange = userViewEvent({scope: m.top.config.accountScope, item: item, patch: patch}, m.userSessionId)
                updated = vodStateUpdate(m.top.savedState, item, patch)
                if updated <> invalid then m.top.savedState = updated
            end if
        end if
    else if choice = 19
        m.top.stateChange = userViewEvent({scope: m.top.config.accountScope, clearHistory: true}, m.userSessionId)
        m.top.history = []
        return
    else if choice = 12
        m.shelf = "providers"
        m.query = ""
    else if choice = 13
        m.versionItem = m.items[m.index]
        m.versionReturn = {items: m.items, index: m.index, page: m.pageNumber, shelf: m.shelf, total: m.total, hasNext: m.hasNext}
        m.shelf = "versions"
    else if choice <> 4
        return
    end if
    if textValue(m.top.config.providerType) = "xtream" and (choice = 1 or choice = 2) then m.shelf = "categories"
    m.pageNumber = 1
    m.index = 0
    m.items = []
    loadVodPage()
end sub

sub onVodSearch(event as object)
    if not isCurrentTaskEvent(event, m.dialog) then return
    text = event.getRoSGNode().text
    submitted = event.getData() = 0
    dismissVodDialog()
    if submitted
        m.shelf = "catalog"
        m.query = left(text.trim(), 120)
        m.pageNumber = 1
        m.index = 0
        m.items = []
        loadVodPage()
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not m.top.active or not press then return false
    if key = "up" and m.index < 5
        m.libraryNavigation.active = true
        return true
    end if
    if key = "back"
        saveLibraryBookmark()
        cancelVod()
        if textValue(m.top.config.providerType) = "xtream" and m.shelf = "categories"
            ' Two-step Back: the root focuses the VOD tab before Live TV.
            m.primaryNavigation.active = true
            return true
        end if
        if (m.shelf = "people" or m.shelf = "related" or m.shelf = "person") and m.discoveryStack.count() > 0
            restoreDiscovery()
            return true
        end if
        if m.shelf = "versions" and m.versionReturn <> invalid
            restoreVersionPage()
            return true
        end if
        if m.kind = "episode" and m.parentPage <> invalid
            m.kind = "series"
            m.seriesId = ""
            m.pageNumber = m.parentPage.page
            m.index = m.parentPage.index
            m.query = m.parentPage.query
            m.category = m.parentPage.category
            m.providerId = m.parentPage.providerId
            m.parentPage = invalid
            m.items = []
            loadVodPage()
        else if m.shelf <> "catalog"
            m.shelf = "catalog"
            if textValue(m.top.config.providerType) = "xtream" then m.shelf = "categories"
            m.category = ""
            m.pageNumber = 1
            m.index = 0
            loadVodPage()
        else if textValue(m.top.config.providerType) = "xtream"
            m.shelf = "categories"
            m.category = ""
            m.query = ""
            m.pageNumber = 1
            m.index = 0
            loadVodPage()
        else
            m.primaryNavigation.active = true
        end if
        return true
    else if key = "options"
        openVodOptions()
        return true
    end if
    if m.task <> invalid or m.tmdbTask <> invalid then return true
    if key = "fastforward" and m.hasNext
        m.pageNumber++
        m.index = 0
        loadVodPage()
    else if key = "rewind" and m.pageNumber > 1
        m.pageNumber--
        m.index = 0
        loadVodPage()
    else if key = "OK" and m.items.count() > 0
        if m.shelf = "people"
            enterDiscovery("person", m.discoveryAnchor, m.items[m.index].id)
        else if m.shelf = "versions"
            m.relationId = m.items[m.index].id
            if m.versionNames = invalid then m.versionNames = {}
            m.versionNames[m.relationId] = textValue(m.items[m.index].sourceName)
            itemId = m.versionItem.id
            m.versionFor = itemId
            restoreVersionPage()
            loadVodPage(itemId)
        else if m.shelf = "categories" or m.shelf = "providers"
            categoryType = "movie"
            if m.kind <> "movie" then categoryType = "series"
            if m.kind = "episode"
                m.kind = "series"
                m.seriesId = ""
                m.parentPage = invalid
            end if
            if m.shelf = "categories"
                m.category = m.items[m.index].value + "|" + categoryType
                if textValue(m.top.config.providerType) = "xtream" then m.category = m.items[m.index].value
            else
                m.providerId = m.items[m.index].id
            end if
            m.shelf = "catalog"
            m.pageNumber = 1
            m.index = 0
            loadVodPage()
        else
            if m.shelf <> "catalog"
                m.targetDetailKind = m.items[m.index].kind
                if m.shelf = "continue" or m.shelf = "recent" or m.shelf = "watchlist" or m.shelf = "favorite" or m.shelf = "hidden"
                    chosen = m.items[m.index]
                    m.expectedDetail = {id: chosen.id, key: chosen.key, kind: chosen.kind, seriesId: textValue(chosen.seriesId)}
                end if
                m.pendingShelfNext = invalid
                if m.items[m.index].nextUp = true then m.pendingShelfNext = {key: m.items[m.index].key, seriesId: m.items[m.index].seriesId}
            end if
            loadVodPage(m.items[m.index].id)
        end if
    else
        change = 0
        if key = "left" then change = -1
        if key = "right" then change = 1
        if key = "up" then change = -5
        if key = "down" then change = 5
        target = m.index + change
        if target >= 0 and target < m.items.count() then m.index = target
        drawVod()
    end if
    return true
end function

function libraryStatus() as object
    language = "unknown"
    if m.detail <> invalid then language = descriptionLanguage(m.detail.description)
    return {kind: m.kind, shelf: m.shelf, page: m.pageNumber, index: m.index, loaded: m.items.count(), total: m.total, loading: m.task <> invalid or m.tmdbTask <> invalid, failure: m.failure, descriptionLanguage: language, descriptionPending: m.descriptionTask <> invalid, tmdbPending: m.tmdbTask <> invalid}
end function

function handleLibraryKey(key as string, press as boolean) as boolean
    return onKeyEvent(key, press)
end function

sub saveLibraryBookmark()
    if m.fromUnifiedSearch or m.top.config = invalid or m.shelf <> "catalog" or m.kind = "episode" then return
    m.top.bookmark = userViewEvent({scope: m.top.config.accountScope, kind: m.kind, query: m.query, category: m.category, providerId: m.providerId, ordering: m.ordering, page: m.pageNumber, index: m.index}, m.userSessionId)
end sub

sub updateLibraryTabs()
    if m.primaryNavigation = invalid or m.libraryNavigation = invalid then return
    permissions = m.top.permissions
    movies = false
    series = false
    if type(permissions) = "roAssociativeArray"
        movies = permissions.movies = "allowed"
        series = permissions.series = "allowed"
    end if
    primary = [{id: "live", label: "Live TV", enabled: true}, {id: "vod", label: "VOD", enabled: movies or series}]
    libraries = [{id: "movie", label: "Movies", enabled: movies}, {id: "series", label: "TV Shows", enabled: series}]
    destinations = [{id: "continue", label: "Continue"}, {id: "recent", label: "Recent"}, {id: "watchlist", label: "To Watch"}, {id: "favorite", label: "Favorites"}, {id: "hidden", label: "Hidden"}, {id: "categories", label: "Categories"}]
    if m.top.config <> invalid
        if textValue(m.top.config.providerType) = "xtream" then destinations = [{id: "recent", label: "Recent"}, {id: "watchlist", label: "To Watch"}, {id: "favorite", label: "Favorites"}, {id: "categories", label: "Categories"}]
    end if
    for each destination in destinations
        destination.enabled = movies or series
        libraries.push(destination)
    end for
    if FormatJson(m.primaryNavigation.items) <> FormatJson(primary) then m.primaryNavigation.items = primary
    if FormatJson(m.libraryNavigation.items) <> FormatJson(libraries) then m.libraryNavigation.items = libraries
end sub

sub onLibraryPrimarySelection(event as object)
    if event.getData() = "live" then m.top.exitRequested = true else m.libraryNavigation.active = true
end sub

sub onLibraryPrimaryExit(event as object)
    request = event.getData()
    if request = "down"
        m.libraryNavigation.active = true
    else if request = "back"
        saveLibraryBookmark()
        cancelVod()
        m.top.exitRequested = true
    else
        m.top.setFocus(true)
    end if
end sub

sub onLibraryTabSelection(event as object)
    selected = event.getData()
    if selected = "continue" or selected = "recent" or selected = "watchlist" or selected = "favorite" or selected = "hidden" or selected = "categories"
        saveLibraryBookmark()
        dismissVodDialog()
        m.shelf = selected
        m.pageNumber = 1
        m.index = 0
        if selected = "categories" and m.kind = "episode"
            m.kind = "series"
            m.seriesId = ""
        end if
        if selected = "categories" then m.category = ""
        loadVodPage()
        m.top.setFocus(true)
        return
    end if
    if selected = m.kind and m.shelf = "catalog" and m.seriesId = ""
        m.top.setFocus(true)
    else
        saveLibraryBookmark()
        m.top.destination = selected
    end if
end sub

sub onLibraryTabExit(event as object)
    if event.getData() = "up" then m.primaryNavigation.active = true else m.top.setFocus(true)
end sub

sub restoreVersionPage()
    m.items = m.versionReturn.items
    m.index = m.versionReturn.index
    m.pageNumber = m.versionReturn.page
    m.shelf = m.versionReturn.shelf
    m.total = m.versionReturn.total
    m.hasNext = m.versionReturn.hasNext
    m.versionReturn = invalid
    drawVod()
end sub

sub closeVodLink(event as object)
    if not isCurrentTaskEvent(event, m.dialog) then return
    m.dialog.close = true
end sub

' The playlist title page's buttons for m.detail, from its saved state.
function buildDetailMenu() as object
    entry = vodStateEntry(m.top.savedState, m.detail)
    menu = vodDetailMenu(m.detail, entry)
    if m.pendingSeriesTarget <> invalid and (menu.actions[0] = "play" or menu.actions[0] = "resume")
        verb = "Play"
        if m.pendingSeriesTarget.action = "resume" then verb = "Resume"
        menu.buttons[0] = verb + " S" + m.detail.season + " E" + m.detail.episode + " from Playlist"
    end if
    if m.pendingShelfNext <> invalid and menu.actions[0] = "play" then menu.buttons[0] = "Play next S" + m.detail.season + " E" + m.detail.episode + " from Playlist"
    m.targetDetailKind = ""
    m.pendingSeriesTarget = invalid
    m.pendingShelfNext = invalid
    if m.detail.kind = "series" and textValue(m.top.config.providerType) <> "xtream"
        menu.actions.unshift("seriesTarget")
        menu.buttons.unshift("Play / resume next episode from Playlist")
    end if
    if textValue(m.top.config.providerType) = "xtream"
        directMenu = {actions: [], buttons: []}
        for i = 0 to menu.actions.count() - 1
            if menu.actions[i] <> "hidden" and menu.actions[i] <> "watched"
                directMenu.actions.push(menu.actions[i])
                directMenu.buttons.push(menu.buttons[i])
            end if
        end for
        menu = directMenu
    end if
    menu.actions.pop()
    menu.buttons.pop()
    if type(m.top.permissions) = "roAssociativeArray"
        if m.top.permissions.level >= 10 and m.detail.kind <> "series" and textValue(m.top.config.providerType) <> "xtream"
            menu.actions.push("versions")
            ' Named as Android TV names it: "Version: Auto" or the chosen provider's copy.
            version = "Auto"
            if textValue(entry.relationId) <> ""
                version = "Chosen source"
                if m.versionNames <> invalid and textValue(m.versionNames[textValue(entry.relationId)]) <> "" then version = m.versionNames[textValue(entry.relationId)]
            end if
            menu.buttons.push("Version: " + version)
            if textValue(entry.relationId) <> ""
                menu.actions.push("autoSource")
                menu.buttons.push("Use Auto source")
            end if
        end if
    end if
    if m.top.config.tmdbEnabled = true and m.top.config.tmdbKey <> ""
        menu.actions.push("related") : menu.buttons.push("Related titles in my library")
        menu.actions.push("people") : menu.buttons.push("Cast and crew discovery")
        if vodExternalLinks(m.detail).count() = 0 then menu.actions.push("links") : menu.buttons.push("External information / trailer links")
    end if
    menu.actions.push("synopsis") : menu.buttons.push("Full synopsis")
    menu.actions.push("back") : menu.buttons.push("Back")
    return menu
end function

' Plex's newer watch state arrived for the open title: its Play and Resume buttons follow it.
sub onServerMark()
    mark = m.top.serverMark
    if m.detail = invalid or m.dialog = invalid or type(mark) <> "roAssociativeArray" then return
    if mark.key <> m.detail.key or m.dialog.id <> "vodDetails" then return
    menu = buildDetailMenu()
    m.detailActions = menu.actions
    m.dialog.buttons = menu.buttons
end sub
