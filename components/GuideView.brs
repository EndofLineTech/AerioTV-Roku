sub init()
    m.canvas = m.top.findNode("canvas")
    initGuideLogos()
    m.rows = []
    m.recordingMarks = {}
    m.top.focusable = true
    m.primaryNavigation = m.top.findNode("primaryNavigation")
    m.primaryNavigation.observeField("selection", "onPrimarySelection")
    m.primaryNavigation.observeField("exitRequested", "onPrimaryExit")
    m.primaryNavigation.observeField("active", "onGuideChromeFocus")
    updatePrimaryTabs()
    m.navigator = m.top.findNode("groupNavigator")
    m.navigator.observeField("preview", "onGroupPreview")
    m.navigator.observeField("closed", "onNavigatorClosed")
    m.navigator.observeField("optionsRequested", "handleOptionsShortcut")
    m.navigator.observeField("defaultRequested", "onGroupDefaultRequested")
    m.navigator.observeField("topRequested", "focusPrimaryNavigation")
    m.navigator.observeField("active", "onGuideChromeFocus")
    m.holdKey = ""
    m.pickerWakeKey = ""
    m.holdTimer = m.top.findNode("holdTimer")
    m.holdTimer.observeField("fire", "repeatGuideHold")
    m.loadDelay = m.top.findNode("loadDelay")
    m.clock = m.top.findNode("clock")
    m.saveDelay = m.top.findNode("saveDelay")
    m.saveDelay.observeField("fire", "savePreferences")
    m.loadDelay.observeField("fire", "loadVisibleWindows")
    m.clock.observeField("fire", "tick")
    m.task = invalid
    m.mappingTask = invalid
    m.cacheClearTask = invalid
    m.mappingState = "idle"
    m.mappingWarning = ""
    m.cacheScope = ""
    m.searchTask = invalid
    m.searchMovieTask = invalid
    m.searchSeriesTask = invalid
    m.searchPending = 0
    m.searchView = m.top.findNode("programSearch")
    m.searchView.observeField("selection", "onProgramSearchSelection")
    m.programQuery = ""
    m.programSearchField = "title"
    m.programSearchScope = "all"
    m.details = m.top.findNode("programDetails")
    m.details.observeField("action", "onRichDetailAction")
    m.detailDelay = m.top.findNode("detailDelay")
    m.detailDelay.observeField("fire", "loadProgramDetail")
    m.detailTask = invalid
    m.detailCache = {}
    m.detailOrder = []
    m.detailFailures = {}
    m.tmdbTask = invalid
    m.picker = invalid
    m.ready = false
    m.epgLaunchPending = false
    m.epgLaunchRecorded = false
    m.span = 8928 ' 1488 pixels at upstream's 600 pixels/hour.
    m.rowCount = 6
end sub

sub configure()
    m.userSessionId = userViewSession(m.top.config)
    m.top.channelFacts = {}
    m.top.catchupPermission = "unknown"
    m.top.moviesPermission = "unknown"
    m.top.seriesPermission = "unknown"
    m.top.dvrPermission = "unknown"
    m.metadataElapsed = CreateObject("roTimespan")
    m.metadataElapsed.mark()
    m.initialGridReported = false
    m.initialProgramReported = false
    cancelMetadataLoads()
    suspendGuide()
    resetGuideLogos()
    m.ready = false
    m.top.playbackChannel = invalid
    m.top.playbackInfo = invalid
    config = m.top.config
    m.top.archiveBookmarks = []
    if config = invalid then return
    m.userRole = config.userRole
    m.top.vodEnabled = config.preferences.vodEnabled <> false
    m.channels = config.channels
    m.guideLogoUrls = channelLogoRemoteUrls(m.channels)
    m.cacheScope = textValue(config.scope)
    m.cacheGeneration = textValue(config.generation)
    m.lineupGeneration = m.cacheGeneration
    m.forceGuideFetch = false
    m.serverGroups = config.groups
    prefs = normalizeAccountPreferences(config.preferences)
    m.top.archiveBookmarks = catchupBookmarks(prefs.archiveBookmarks, uiNow())
    m.settings = prefs.guide
    m.collections = prefs.collections
    m.reminders = prefs.reminders
    m.recent = prefs.recent
    m.groups = organizedGroups(m.serverGroups, m.collections, m.settings, false, m.channels)
    m.base = config.baseUrl
    m.key = config.apiKey
    m.providerType = textValue(config.providerType)
    m.guideUrl = textValue(config.guideUrl)
    m.guideCacheKey = textValue(config.guideCacheKey)
    m.tmdbKey = textValue(config.tmdbKey)
    m.favorites = {}
    m.allowedKeys = guideDictionary()
    m.cache = guideNewCache()
    m.detailCache = {}
    m.detailOrder = []
    m.detailFailures = {}
    m.failures = {}
    m.connectionWarning = config.warning
    m.message = ""
    m.query = ""
    m.programQuery = ""
    m.programSearchScope = "all"
    m.filtered = []
    m.groupIndex = 0
    m.selected = 0
    m.rowStart = 0
    m.anchor = uiNow()
    m.followNow = true
    m.viewStart = (m.anchor \ 1800) * 1800
    m.direction = 1
    m.savedFavoriteIds = []
    if type(prefs) = "roAssociativeArray"
        if type(prefs.favoriteIds) = "roArray"
            m.savedFavoriteIds = copyPreferenceValue(prefs.favoriteIds)
        end if
        for i = 0 to m.groups.count() - 1
            startup = m.settings.startupGroup
            if startup = "last" then startup = prefs.group
            if m.groups[i].id = startup then m.groupIndex = i
        end for
    end if
    m.favorites = guideFavoriteSelection(m.savedFavoriteIds, m.channels)
    for each channel in m.channels
        m.allowedKeys[channel.uuid] = true
        if channel.epgKey <> "" then m.allowedKeys[channel.epgKey] = true
    end for
    filterLineup()
    if type(prefs) = "roAssociativeArray"
        for i = 0 to m.filtered.count() - 1
            if m.filtered[i].uuid = prefs.lastChannel then m.selected = i
        end for
    end if
    agent = CreateObject("roHttpAgent")
    agent.setCertificatesFile("common:/certs/ca-bundle.crt")
    agent.setHeaders(dispatcharrRequestHeaders(m.key, textValue(m.global.authHeaderMode), textValue(m.global.httpUserAgent)))
    m.canvas.setHttpAgent(agent)
    prefetchInitialGuideLogos()
    loadMappings()
    buildCanvas()
    m.ready = true
    updateMiniLayout()
    if m.top.active then onActive()
end sub

sub buildCanvas()
    m.canvas.removeChildrenIndex(m.canvas.getChildCount(), 0)
    uiLabel(m.canvas, "AerioTV", 96, 62, 400, 64, 46)
    m.liveTitle = uiLabel(m.canvas, "Live TV", 580, 76, 200, 48, 32, "0x1AC4D8FF")
    m.liveUnderline = uiRect(m.canvas, 580, 129, 112, 3, "0x1AC4D8FF")
    m.heading = uiLabel(m.canvas, "", 1000, 82, 820, 38, 25, "0x9EB5C9FF")
    m.title = uiLabel(m.canvas, "", 96, 150, 1728, 50, 34)
    m.subtitle = uiLabel(m.canvas, "", 96, 201, 1728, 28, 24, "0xB6DCE7FF")
    m.subtitle.visible = false
    m.description = uiLabel(m.canvas, "", 96, 205, 1728, 57, 23, "0x9EB5C9FF")
    m.description.wrap = true
    m.description.maxLines = 2
    m.dateLabel = uiLabel(m.canvas, "", 96, 270, 235, 30, 22, "0x1AC4D8FF")
    m.ticks = []
    for i = 0 to 4
        m.ticks.push(uiLabel(m.canvas, "", 346 + i * 300, 270, 280, 30, 22, "0x9EB5C9FF"))
    end for
    m.rows = []
    ' Reuse enough rows to cover every density and display scale.
    for i = 1 to guideRowPoolSize()
        root = m.canvas.createChild("Group")
        root.translation = [96, 306 + (i - 1) * 96]
        background = uiRect(root, 0, 0, 239, 95, "0x0D1E35FF")
        number = uiLabel(root, "", 12, 4, 170, 27, 20, "0x1AC4D8FF")
        badge = uiLabel(root, "", 180, 4, 55, 27, 18, "0x1AC4D8FF")
        logo = root.createChild("Poster")
        logo.translation = [12, 33]
        logo.width = 58
        logo.height = 52
        logo.loadWidth = 116
        logo.loadHeight = 104
        logo.loadDisplayMode = "scaleToFit"
        logo.observeField("loadStatus", "onGuideLogoAppearanceStatus")
        name = uiLabel(root, "", 80, 34, 150, 56, 21)
        name.wrap = true
        name.maxLines = 2
        catchup = root.createChild("Poster")
        catchup.uri = "pkg:/images/catchup-history.png"
        catchup.translation = [12, 4]
        catchup.width = 20
        catchup.height = 20
        catchup.loadDisplayMode = "scaleToFit"
        catchup.visible = false
        m.rows.push({root: root, background: background, number: number, badge: badge, catchup: catchup, logo: logo, logoBounds: invalid, logoCorners: [], railCorners: [], name: name, tiles: []})
    end for
    m.nowLine = uiRect(m.canvas, 336, 300, 2, 678, "0x1AC4D8AA")
    m.nowDot = uiSurface(m.canvas, 331, 294, 12, 12, 6, "0x1AC4D8FF")
    m.nowDot.visible = false
    m.footer = uiRemoteHints(m.canvas, 96, 998, 1728, 36, 22)
end sub

sub updateGuideLogoCorners(row as object)
    bounds = invalid
    if guideLogosRounded() and row.logoBounds <> invalid and row.logo.uri <> "" and row.logo.loadStatus = "ready"
        bounds = uiFittedImageBounds(row.logoBounds, row.logo.bitmapWidth, row.logo.bitmapHeight)
    end if
    backing = "0x0D1E35FF"
    if row.studioRail <> invalid then backing = row.studioRail
    uiLayoutCutoutCorners(row.root, row.logoCorners, bounds, backing)
end sub

sub onGuideLogoAppearanceStatus(event as object)
    if m.ready and guideLogosRounded()
        logo = event.getRoSGNode()
        for each row in m.rows
            if row.root.visible and row.logo.isSameNode(logo)
                updateGuideLogoCorners(row)
                exit for
            end if
        end for
    end if
    onGuideLogoStatus()
end sub

sub onActive()
    if not m.ready then return
    if m.top.active
        ' The clock is stopped while playing; restore the live guide playhead
        ' on re-entry without overriding deliberate historical/future browsing.
        m.anchor = guideResumeAnchor(m.anchor, m.followNow, uiNow(), m.settings)
        keepAnchorVisible()
        m.clock.control = "start"
        drawGuide()
        scheduleLoad()
        m.top.setFocus(true)
        completeEpgLaunch()
    else
        suspendGuide()
        if m.top.playbackChannel <> invalid then onPlaybackChannel()
    end if
end sub

' Measure only a real remote request to open the guide from the player.
' Startup into the guide has no initiating keypress and is measured by the
' app launch beacon instead.
function beginEpgLaunch() as boolean
    if not m.ready or m.top.active or m.epgLaunchPending or m.epgLaunchRecorded then return false
    m.epgLaunchPending = true
    m.top.signalBeacon("EPGLaunchInitiate")
    return true
end function

sub completeEpgLaunch()
    if not m.epgLaunchPending or not m.top.active or not m.ready then return
    m.top.signalBeacon("EPGLaunchComplete")
    m.epgLaunchPending = false
    m.epgLaunchRecorded = true
end sub

sub suspendGuide()
    m.guideTuneOkUuid = invalid
    m.primaryNavigation.active = false
    m.guideBackOwner = ""
    m.guideBackHandoff = invalid
    cancelGuideHold()
    if m.tmdbTask <> invalid
        m.tmdbTask.unobserveField("result")
        cancelNetworkTask(m.tmdbTask)
        m.tmdbTask = invalid
    end if
    cancelProgramDetail()
    m.details.active = false
    m.navigator.active = false
    cancelProgramSearch()
    m.searchView.active = false
    m.clock.control = "stop"
    m.guideLogoDelay.control = "stop"
    m.saveDelay.control = "stop"
    m.loadDelay.control = "stop"
    if m.task <> invalid
        m.task.unobserveField("cached")
        m.task.unobserveField("result")
        cancelNetworkTask(m.task)
        m.task = invalid
    end if
    closePicker()
end sub

sub tick()
    guideCachePrune(m.cache, uiNow())
    if not m.top.active
        if m.top.playbackChannel <> invalid
            publishPlaybackInfo()
            scheduleLoad()
        end if
        return
    end if
    ' Live browsing follows the clock; historical/future browsing stays anchored.
    if m.followNow then m.anchor = uiNow() else m.anchor = guideTimeClamp(m.anchor, uiNow(), m.settings)
    keepAnchorVisible()
    drawGuide()
    scheduleLoad()
end sub

sub scheduleLoad()
    if not m.ready then return
    if m.task <> invalid
        windows = requestedWindows()
        relevant = false
        needed = false
        for each start in windows
            if start = m.task.windowStart then relevant = true
            if not guideCacheHas(m.cache, start, uiNow()) then needed = true
        end for
        if needed and not relevant
            m.task.unobserveField("cached")
            m.task.unobserveField("result")
            cancelNetworkTask(m.task)
            m.task = invalid
        end if
    end if
    m.loadDelay.control = "stop"
    m.loadDelay.control = "start"
end sub

sub loadVisibleWindows()
    if not m.ready then return
    guideCachePrune(m.cache, uiNow())
    if m.mappingState = "loading" then return
    if not m.top.active and m.top.playbackChannel = invalid then return
    if m.task <> invalid then return
    if m.top.active and m.filtered.count() = 0 then return
    now = uiNow()
    windows = requestedWindows()
    for each start in windows
        if guideCacheHas(m.cache, start, now)
            guideCacheTouch(m.cache, start)
        else
            key = start.toStr()
            retry = true
            if m.failures.doesExist(key) then retry = m.failures[key] <= now
            if retry
                m.task = CreateObject("roSGNode", "GuideTask")
                tagTaskForCurrentUser(m.task)
                m.task.baseUrl = m.base
                m.task.providerType = m.providerType
                m.task.guideUrl = m.guideUrl
                m.task.apiKey = m.key
                m.task.windowStart = start
                m.task.allowedKeys = m.allowedKeys
                m.task.scope = m.cacheScope
                m.task.generation = m.cacheGeneration
                m.task.cacheEpoch = m.global.cacheEpoch
                m.task.bypassCache = m.forceGuideFetch
                m.task.observeField("result", "onWindowLoaded")
                m.task.observeField("cached", "onWindowCached")
                m.task.control = "RUN"
                if m.top.active then m.footer.text = "Loading guide...  Navigation and live tuning remain available."
                return
            end if
        end if
    end for
end sub

sub onWindowLoaded(event as object)
    if not isCurrentTaskEvent(event, m.task) then return
    result = event.getData()
    m.top.metadataEvent = {ok: result.ok, stage: "window", source: textValue(result.source), elapsedMs: m.metadataElapsed.totalMilliseconds(), message: textValue(result.message)}
    m.task.unobserveField("cached")
    m.task.unobserveField("result")
    m.task = invalid
    if result.ok
        fetched = uiNow()
        if result.fetched <> invalid then fetched = result.fetched
        guideCachePut(m.cache, result.windowStart, result.index, fetched)
        m.forceGuideFetch = false
        print "[guide-cache] source="; result.source; " resident="; m.cache.order.count(); " ms-after-lineup="; m.metadataElapsed.totalMilliseconds()
        changedReminder = false
        for each reminder in m.reminders
            matchedReminder = false
            channel = channelByUuid(reminder.channelUuid)
            if channel <> invalid
                key = guideChannelKey(channel, result.index)
                if result.index.doesExist(key)
                    for each program in result.index[key]
                        if reminder.id = channel.uuid + "|" + program.id
                            matchedReminder = true
                            if reminder.unavailable = true
                                reminder.unavailable = false
                                changedReminder = true
                            end if
                            if reminder.startsAt <> program.startsAt or reminder.endsAt <> program.endsAt or reminder.title <> program.title
                                reminder.startsAt = program.startsAt
                                reminder.endsAt = program.endsAt
                                reminder.title = program.title
                                changedReminder = true
                            end if
                        end if
                    end for
                end if
            end if
            if not matchedReminder and reminder.startsAt >= result.windowStart and reminder.startsAt < result.windowStart + 10800
                if reminder.unavailable <> true
                    reminder.unavailable = true
                    changedReminder = true
                end if
            end if
        end for
        if changedReminder then savePreferences()
        m.failures.delete(result.windowStart.toStr())
        m.message = ""
    else
        m.failures[result.windowStart.toStr()] = uiNow() + 60
        if result.windowStart >= guideWindowStart(m.viewStart) and result.windowStart <= guideWindowStart(m.viewStart + m.span - 1)
            m.message = "Guide unavailable: " + result.message + "  * > Refresh guide to retry."
        end if
    end if
    if m.top.active
        drawGuide()
        scheduleLoad()
    else if m.top.playbackChannel <> invalid
        publishPlaybackInfo()
        scheduleLoad()
    end if
end sub

function requestedWindows() as object
    now = uiNow()
    if not m.top.active and m.top.playbackChannel <> invalid
        return cachedPlaybackInfo(m.top.playbackChannel, playbackClockEpoch()).windows
    end if
    first = guideWindowStart(m.viewStart)
    last = guideWindowStart(m.viewStart + m.span - 1)
    windows = [first]
    if last <> first then windows.push(last)
    adjacent = last + 10800
    if m.direction < 0 then adjacent = first - 10800
    if adjacent >= guideWindowStart(now - m.settings.historyDays * 86400) and adjacent <= guideWindowStart(now + m.settings.futureDays * 86400 - 1) then windows.push(adjacent)
    return windows
end function

function cachedPlaybackInfo(channel as object, now as integer) as object
    if not m.ready or m.mappingState = "loading" then return {channelUuid: channel.uuid, status: "loading", programs: [], windows: []}
    current = channelByUuid(channel.uuid)
    if current <> invalid then channel = current
    return playbackSnapshot(m.cache, m.failures, channel, now, uiNow())
end function

sub publishPlaybackInfo()
    if m.top.playbackChannel = invalid then return
    m.top.playbackInfo = cachedPlaybackInfo(m.top.playbackChannel, playbackClockEpoch())
end sub

function playbackClockEpoch() as integer
    now = uiNow()
    if m.top.playbackEpoch > 0 and m.top.playbackEpoch <= now then return m.top.playbackEpoch
    return now
end function

sub onPlaybackTime()
    if m.ready <> true or m.top.playbackChannel = invalid or m.top.active then return
    window = guideWindowStart(playbackClockEpoch())
    if m.playbackRequestedWindow = window then return
    m.playbackRequestedWindow = window
    scheduleLoad()
end sub

sub onPlaybackChannel()
    if not m.ready then return
    if m.top.playbackChannel = invalid
        m.top.playbackInfo = invalid
        if not m.top.active then suspendGuide()
        return
    end if
    publishPlaybackInfo()
    m.clock.control = "start"
    scheduleLoad()
end sub

function channelPrograms(channel as object) as object
    key = channel.epgKey
    for each window in m.cache.entries
        index = m.cache.entries[window].index
        if index.doesExist(channel.uuid) then key = channel.uuid
    end for
    programs = guideCachePrograms(m.cache, key, m.viewStart, m.viewStart + m.span)
    for i = 0 to programs.count() - 1
        if m.detailCache.doesExist(programs[i].id) then programs[i] = mergeProgramFacts(programs[i], m.detailCache[programs[i].id], m.base)
    end for
    return programs
end function

function rowCells(channel as object) as object
    return guideCells(channelPrograms(channel), m.viewStart, m.viewStart + m.span)
end function

function selectedCell() as dynamic
    if m.filtered.count() = 0 then return invalid
    return guideCellAt(rowCells(m.filtered[m.selected]), m.anchor)
end function

sub drawGuide()
    if not m.ready then return
    if not m.initialGridReported
        print "[guide-paint] first-grid-ms="; m.metadataElapsed.totalMilliseconds()
        m.initialGridReported = true
    end if
    geometry = currentGuideGeometry()
    channelLayout = guideChannelGeometry(geometry, m.settings)
    m.rowCount = geometry.rowCount
    gridX = guideGridX(m.settings)
    railW = guideRailWidth(m.settings)
    timeX = gridX + railW
    m.span = (1824 - timeX) * 6
    keepAnchorVisible()
    m.detailDelay.control = "stop"
    m.detailDelay.control = "start"
    m.rowStart = guideVisibleRowStart(m.rowStart, m.selected, m.rowCount, m.filtered.count())
    now = uiNow()
    groupTitle = m.groups[m.groupIndex].name
    if m.query <> "" then groupTitle = "Search all channels"
    m.heading.text = groupTitle + "  |  " + m.filtered.count().toStr() + " channels  |  " + uiTime(now)
    m.liveTitle.visible = false
    m.liveUnderline.visible = false
    m.heading.visible = m.settings.groupLayout <> "pills"
    if not m.navigator.active then m.navigator.model = {groups: m.groups, layout: m.settings.groupLayout, overlay: m.settings.sidebarLayout = "overlay", selected: m.groups[m.groupIndex].id}
    m.dateLabel.text = uiLocalDate(m.viewStart)
    m.dateLabel.translation = [gridX, 270]
    m.dateLabel.width = railW - 5
    ' Grid labels are created after the navigator; hide the ones an open
    ' overlay sidebar covers so they do not paint over it.
    overlayOpen = m.settings.groupLayout = "sidebar" and m.settings.sidebarLayout = "overlay" and m.navigator.active = true
    m.dateLabel.visible = not overlayOpen
    m.nowLine.height = m.rowCount * geometry.rowHeight
    for i = 0 to m.ticks.count() - 1
        m.ticks[i].text = uiTime(m.viewStart + i * 1800)
        styleGuideTick(m.ticks[i], m.viewStart + i * 1800)
        tickX = timeX + 10 + i * 300
        m.ticks[i].translation = [tickX, 270]
        m.ticks[i].visible = not (overlayOpen and tickX < 400)
        m.ticks[i].visible = tickX < 1824
    end for
    appearance = uiAppearance()
    badgeFont = uiScaledFontSize(16, geometry.badgeHeight - guideScalePixels(4, geometry.scale), false, appearance, geometry.scale)
    badgeWidthFactor = badgeFont / 16.0
    if geometry.scale = 100 and badgeWidthFactor < 1.0 then badgeWidthFactor = 1.0
    for i = 0 to m.rows.count() - 1
        row = m.rows[i]
        row.root.translation = [gridX, 306 + i * geometry.rowHeight]
        index = m.rowStart + i
        row.root.visible = i < m.rowCount and index < m.filtered.count()
        if row.root.visible
            row.background.height = geometry.tileHeight
            row.background.width = railW - 1
            railBounds = invalid
            if m.settings.guideStyle = "broadcast"
                row.background.width = railW - 4
                ' The rail cell is rounded like the program tiles beside it.
                railBounds = {x: 0, y: 0, w: row.background.width, h: geometry.tileHeight, radius: guideBroadcastCornerRadius()}
            end if
            uiLayoutCutoutCorners(row.root, row.railCorners, railBounds, "0x0A1628FF")
            studio = guideStudioCurrent()
            if studio <> invalid
                if row.studioRail <> studio.rail
                    row.studioRail = studio.rail
                    uiSetColor(row.background, studio.rail)
                end if
            else if row.studioRail <> invalid
                row.studioRail = invalid
                uiSetColor(row.background, "0x0D1E35FF")
            end if
            row.logoBounds = channelLayout.logo
            if row.logoBounds <> invalid
                row.logo.translation = [channelLayout.logo.x, channelLayout.logo.y]
                row.logo.width = channelLayout.logo.w
                row.logo.height = channelLayout.logo.h
            end if
            row.name.translation = [channelLayout.textX, channelLayout.nameY]
            row.name.width = channelLayout.nameWidth
            row.name.height = channelLayout.nameHeight
            row.name.maxLines = channelLayout.nameLines
            lineHeight = channelLayout.nameHeight / channelLayout.nameLines
            nameFontBase = 21
            if m.settings.guideStyle = "broadcast" then nameFontBase = 20
            if row.nameLineHeight <> lineHeight or row.displayScale <> geometry.scale or row.nameFontBase <> nameFontBase
                row.nameLineHeight = lineHeight
                row.nameFontBase = nameFontBase
                uiSetFont(row.name, nameFontBase, "font", false, lineHeight, geometry.scale)
            end if
            if row.displayScale <> geometry.scale
                row.displayScale = geometry.scale
                row.number.height = channelLayout.indicatorHeight
                row.badge.height = channelLayout.indicatorHeight
                row.badge.translation = [180, channelLayout.indicatorY]
                uiSetFont(row.number, 20, "font", false, channelLayout.indicatorHeight, geometry.scale)
                uiSetFont(row.badge, 18, "font", false, channelLayout.indicatorHeight, geometry.scale)
            end if
            numberY = channelLayout.indicatorY
            numberHeight = channelLayout.indicatorHeight
            numberVAlign = "top"
            numberHAlign = "left"
            nameVAlign = "top"
            if channelLayout.doesExist("numberY")
                numberY = channelLayout.numberY
                numberHeight = channelLayout.numberHeight
                numberVAlign = channelLayout.numberVAlign
                numberHAlign = channelLayout.numberHAlign
                nameVAlign = channelLayout.nameVAlign
            end if
            row.number.translation = [channelLayout.numberX, numberY]
            if row.number.height <> numberHeight then row.number.height = numberHeight
            row.number.vertAlign = numberVAlign
            row.number.horizAlign = numberHAlign
            row.name.vertAlign = nameVAlign
            channel = m.filtered[index]
            row.uuid = channel.uuid
            row.channelId = textValue(channel.id)
            row.logoId = ""
            if m.settings.showLogos then row.logoId = channelLogoCacheId(channel)
            row.number.text = channel.number
            row.catchup.visible = catchupChannelDays(m.top.catchupPermission, m.top.channelFacts, channel.id) > 0
            numberWidth = channelLayout.numberWidth
            if row.catchup.visible and m.settings.showNumbers
                ' Measure the resolved Label font so the icon follows the digits.
                row.number.width = 0
                measuredWidth = row.number.localBoundingRect().width
                numberWidth = 154 - channelLayout.numberX
                if numberWidth > 128 then numberWidth = 128
                if measuredWidth < numberWidth then numberWidth = measuredWidth
            end if
            row.number.width = numberWidth
            row.catchup.translation = [154, channelLayout.indicatorY]
            if m.settings.showNumbers then row.catchup.translation = [channelLayout.numberX + numberWidth + 6, channelLayout.indicatorY]
            if channelLayout.doesExist("catchupX")
                if row.numberMuted <> true
                    row.numberMuted = true
                    uiSetColor(row.number, "0x9EB5C9FF")
                end if
                ' Broadcast: the number column is fixed width, so the icon sits above the number.
                row.number.width = channelLayout.numberWidth
                row.catchup.translation = [channelLayout.catchupX, channelLayout.catchupY]
                row.badge.translation = [channelLayout.badgeX, channelLayout.badgeY]
                row.badge.width = channelLayout.badgeWidth
                row.badge.horizAlign = channelLayout.badgeHAlign
            else
                if row.numberMuted = true
                    row.numberMuted = false
                    uiSetColor(row.number, "0x1AC4D8FF")
                end if
                ' Classic: restore the badge lane in case the style was just switched.
                row.badge.translation = [180, channelLayout.indicatorY]
                row.badge.width = 55
                row.badge.horizAlign = "left"
            end if
            row.name.text = channel.name
            row.badge.text = ""
            if m.favorites.doesExist(channel.uuid) then row.badge.text = "FAV"
            uri = ""
            if m.settings.showLogos and m.guideLogoFiles.doesExist(row.logoId)
                uri = m.guideLogoFiles[row.logoId].uri
                touchGuideLogo(row.logoId)
            end if
            if row.logo.uri <> uri then row.logo.uri = uri
            row.logo.visible = m.settings.showLogos
            updateGuideLogoCorners(row)
            row.number.visible = m.settings.showNumbers
            row.name.visible = m.settings.showNames
            renderCells(row, rowCells(channel), index = m.selected, geometry, badgeWidthFactor)
        end if
    end for
    scheduleGuideLogos()
    x = timeX + (now - m.viewStart) / 6
    m.nowLine.visible = x >= timeX and x < 1824
    if m.nowLine.visible then m.nowLine.translation = [x, 300]
    ' Broadcast: a dot on top of the now line marks "now" instead of a colored cell.
    m.nowDot.visible = m.nowLine.visible and m.settings.guideStyle = "broadcast"
    if m.nowDot.visible then m.nowDot.translation = [x - 5, 294]
    updateGuideFooter()
    clearGuideProgramSummary()
    if m.filtered.count() = 0
        m.title.text = "No matching channels"
        m.description.text = "Use * to choose another group or clear your search."
        return
    end if
    channel = m.filtered[m.selected]
    retention = catchupRetentionLabel(catchupChannelDays(m.top.catchupPermission, m.top.channelFacts, channel.id))
    cell = selectedCell()
    m.title.text = channel.name
    m.description.text = gapText() + "  |  OK to watch live."
    if retention <> "" then m.description.text = retention + " (provider advertised)  |  " + m.description.text
    if cell <> invalid
        if cell.program <> invalid
            program = cell.program
            secondary = guideProgramSecondary(program, m.settings)
            m.title.text = guideEpisodeTitle(program, m.settings, secondary)
            if secondary <> ""
                m.subtitle.text = secondary
                m.subtitle.visible = true
                m.description.translation = [96, 233]
                m.description.height = 29
                m.description.wrap = false
                m.description.maxLines = 1
            end if
            m.description.text = channel.name + "  |  " + uiTime(program.startsAt) + " - " + uiTime(program.endsAt) + "  " + program.description
            if retention <> "" then m.description.text = retention + " (provider advertised)  |  " + m.description.text
        end if
    end if
end sub

sub updateGuideFooter()
    if not m.ready or not m.top.active then return
    m.footer.text = guideRemoteHint()
    remote = m.top.remotePreferences
    if type(remote) = "roAssociativeArray"
        m.footer.visible = remote.infoHints <> false
    end if
    if m.query <> "" then m.footer.text = "Search ALL: " + m.query + "    * > Clear search to restore the selected group"
    if m.connectionWarning <> "" then m.footer.text = m.connectionWarning
    if m.message <> "" then m.footer.text = m.message
    for each window in [guideWindowStart(m.viewStart), guideWindowStart(m.viewStart + m.span - 1)]
        if m.cache.entries.doesExist(window.toStr()) and not guideCacheHas(m.cache, window, uiNow())
            m.footer.text = "Cached guide (refresh pending). " + m.footer.text
            exit for
        end if
    end for
    if m.mappingState = "loading" then m.footer.text = "Loading guide mappings... Channels are ready to watch."
    if m.mappingWarning <> "" then m.footer.text = m.mappingWarning
end sub

function gapText() as string
    first = guideWindowStart(m.viewStart)
    last = guideWindowStart(m.viewStart + m.span - 1)
    for start = first to last step 10800
        if m.failures.doesExist(start.toStr()) then return "Guide unavailable"
        if not m.cache.entries.doesExist(start.toStr()) then return "Loading guide..."
    end for
    return "No guide information"
end function

sub renderCells(row as object, cells as object, selected as boolean, geometry as object, badgeWidthFactor as float)
    ' Bound node count even if a malformed source produces sub-minute schedules.
    if cells.count() > 128
        cells = [{startsAt: m.viewStart, endsAt: m.viewStart + m.span, program: invalid}]
        m.message = "This schedule is too dense to display. Live tuning is available."
    end if
    ' Guide style (Settings > Live TV): broadcast is a clean look: every cell is a
    ' flat, rounded tile with a thin gap, and the airing program is a little lighter.
    broadcast = m.settings.guideStyle = "broadcast"
    railW = guideRailWidth(m.settings)
    oneLine = geometry.doesExist("oneLine")
    gap = 1
    ' Broadcast: a 4 px gutter between tiles (and rows: rowHeight - tileHeight),
    ' with the fill covering the whole tile, so the gutter stays even and narrow
    ' against the corner radius.
    if broadcast then gap = 4
    nowSeconds = uiNow()
    studio = guideStudioCurrent()
    while row.tiles.count() < cells.count()
        root = row.root.createChild("Group")
        border = uiRect(root, 0, 0, 100, 95, "0x17344AFF")
        fill = uiRect(root, 2, 2, 96, 91, "0x0D1E35FF")
        ' Broadcast: shades the part of the airing program that has already aired.
        elapsed = uiRect(root, 0, 0, 1, 1, "0x00000038")
        elapsed.visible = false
        title = uiLabel(root, "", 14, 14, 70, 37, 25)
        title.maxLines = 1
        time = uiLabel(root, "", 14, 55, 70, 29, 20, "0x9EB5C9FF")
        time.vertAlign = "center"
        row.tiles.push({root: root, border: border, fill: fill, elapsed: elapsed, title: title, subtitle: invalid, time: time, badges: [], corners: [], inkMode: ""})
    end while
    for i = 0 to row.tiles.count() - 1
        tile = row.tiles[i]
        for each badge in tile.badges
            badge.root.visible = false
        end for
        tile.root.visible = i < cells.count()
        if tile.root.visible
            cell = cells[i]
            width = (cell.endsAt - cell.startsAt) / 6 - gap
            if width < 1 then width = 1
            tile.root.translation = [railW + (cell.startsAt - m.viewStart) / 6, 0]
            ' Label and pill nodes must never paint over the adjacent program or row.
            tile.root.clippingRect = [0, 0, width, geometry.tileHeight]
            tile.border.width = width
            tile.border.height = geometry.tileHeight
            fillWidth = width - 4
            if fillWidth < 1 then fillWidth = 1
            tile.fill.width = fillWidth
            tile.fill.visible = width > 4
            tile.title.visible = width > 40
            tile.title.translation = [14, geometry.titleY]
            tile.title.height = geometry.titleHeight
            if oneLine then tile.title.vertAlign = "center" else tile.title.vertAlign = "top"
            if tile.subtitle <> invalid then tile.subtitle.visible = false
            textWidth = width - 28
            if textWidth < 1 then textWidth = 1
            tile.title.width = textWidth
            tile.time.width = textWidth
            tile.time.translation = [14, geometry.timeY]
            tile.time.height = geometry.timeHeight
            timeY = geometry.timeY
            badgeY = geometry.badgeY
            focused = selected and cell.startsAt <= m.anchor and cell.endsAt > m.anchor and not m.primaryNavigation.active and not m.navigator.active and m.picker = invalid and not m.details.active and not m.searchView.active
            inset = 2
            if broadcast then inset = 0
            if focused and not (broadcast and studio <> invalid) then inset = 4
            tile.fill.translation = [inset, inset]
            fillWidth = width - inset * 2
            if fillWidth < 1 then fillWidth = 1
            tile.fill.width = fillWidth
            tile.fill.height = geometry.tileHeight - inset * 2
            tile.fill.visible = width > inset * 2
            uiSetColor(tile.border, "0x17344AFF")
            uiSetColor(tile.fill, "0x0D1E35FF")
            airing = cell.program <> invalid and cell.startsAt <= nowSeconds and cell.endsAt > nowSeconds
            if broadcast
                ' No outline: the border takes the screen background so the fill
                ' reads as one flat rounded tile.
                uiSetColor(tile.border, "0x0A1628FF")
            end if
            if studio <> invalid
                ' Studio palette: lifted layers, accent-tinted airing cell and a
                ' near-white focus cell with dark ink.
                uiSetColor(tile.fill, studio.cell)
                ' The Broadcast style leaves the airing program unhighlighted (the now
                ' line marks "now"); Classic with Studio keeps the accent tint.
                if airing and not broadcast then uiSetColor(tile.fill, studio.airing)
                if broadcast then uiSetColor(tile.border, "0x0A1628FF")
            end if
            if focused and not (broadcast and studio <> invalid)
                uiSetColor(tile.border, "0xFFFFFEFF")
                uiSetColor(tile.fill, "0x365163FF")
                if studio <> invalid then uiSetColor(tile.fill, studio.focus)
            end if
            if focused and broadcast and studio <> invalid then uiSetColor(tile.fill, studio.focus)
            ' Broadcast: a light shade from the cell's left edge to the now line on
            ' the airing program. The focused cell stays clear so its text reads.
            elapsedWidth = 0
            if broadcast and airing and not focused then elapsedWidth = int((nowSeconds - cell.startsAt) / 6)
            if elapsedWidth > width then elapsedWidth = width
            tile.elapsed.visible = elapsedWidth >= 1
            if tile.elapsed.visible
                tile.elapsed.width = elapsedWidth
                tile.elapsed.height = geometry.tileHeight
            end if
            inkMode = ""
            if studio <> invalid
                inkMode = "light"
                if focused then inkMode = "dark"
            end if
            if tile.inkMode <> inkMode
                tile.inkMode = inkMode
                if inkMode = "dark"
                    uiSetColor(tile.title, studio.ink)
                    uiSetColor(tile.time, studio.inkSecondary)
                else if inkMode = "light"
                    uiSetColor(tile.title, studio.text)
                    uiSetColor(tile.time, studio.time)
                else
                    uiSetColor(tile.title, "0xE8F3FAFF")
                    uiSetColor(tile.time, "0x9EB5C9FF")
                end if
            end if
            cornerBounds = invalid
            if broadcast
                ' The fill covers the whole tile; a focus ring (theme colors only)
                ' insets the fill, and the cut-outs still round the full tile.
                cornerBounds = {x: 0, y: 0, w: width, h: geometry.tileHeight, radius: guideBroadcastCornerRadius()}
            else if m.settings.roundedProgramCells
                cornerBounds = {x: 0, y: 0, w: width, h: geometry.tileHeight}
            end if
            uiLayoutCutoutCorners(tile.root, tile.corners, cornerBounds, "0x0A1628FF")
            tile.title.text = gapText()
            tile.fit = invalid
            tile.time.text = ""
            offset = 0
            if cell.program <> invalid
                program = cell.program
                secondary = guideTileSecondary(program, m.settings, width)
                if oneLine then secondary = ""
                tile.title.text = guideEpisodeTitle(program, m.settings, secondary)
                split = guideSplitTitleTag(tile.title.text)
                tile.title.text = split.title
                plainTitle = split.title
                episodeText = ""
                if oneLine
                    ' Title first, the episode after it ("Impractical Jokers  S13E6").
                    split = guideSplitTitleTag(textValue(program.title))
                    plainTitle = split.title
                    tile.title.text = plainTitle
                    episodeText = programEpisodeText(program, m.settings)
                    if episodeText <> "" then tile.title.text = left(plainTitle + "   " + episodeText, 256)
                end if
                if not m.initialProgramReported
                    print "[guide-paint] first-program-ms="; m.metadataElapsed.totalMilliseconds()
                    m.initialProgramReported = true
                end if
                if secondary <> ""
                    secondaryLayout = geometry.withSubtitle
                    if tile.subtitle = invalid
                        tile.subtitle = uiLabel(tile.root, "", 14, secondaryLayout.subtitleY, textWidth, secondaryLayout.subtitleHeight, 21, "0x9EB5C9FF")
                        tile.subtitle.maxLines = 1
                    end if
                    tile.title.translation = [14, secondaryLayout.titleY]
                    tile.title.height = secondaryLayout.titleHeight
                    tile.subtitle.text = secondary
                    tile.subtitle.visible = true
                    tile.subtitle.translation = [14, secondaryLayout.subtitleY]
                    tile.subtitle.height = secondaryLayout.subtitleHeight
                    if tile.subtitleScale <> geometry.scale
                        uiSetFont(tile.subtitle, 21, "font", true, secondaryLayout.subtitleHeight, geometry.scale)
                        tile.subtitleScale = geometry.scale
                    end if
                    tile.subtitle.width = textWidth
                    uiSetColor(tile.subtitle, "0x9EB5C9FF")
                    if focused then uiSetColor(tile.subtitle, "0xE8F3FAFF")
                    if studio <> invalid
                        if focused then uiSetColor(tile.subtitle, studio.inkSecondary) else uiSetColor(tile.subtitle, studio.secondary)
                    end if
                    timeY = secondaryLayout.timeY
                    badgeY = secondaryLayout.badgeY
                    tile.time.translation = [14, timeY]
                    tile.time.height = secondaryLayout.timeHeight
                end if
                tile.time.text = uiTime(program.startsAt) + " - " + uiTime(program.endsAt)
                if oneLine then tile.time.text = ""
                flags = programFlagPills(program, m.settings, textWidth, badgeWidthFactor, guideRecordingMark(m.recordingMarks, textValue(row.channelId), program))
                if oneLine
                    ' Only the flags that matter at a glance, and only on a cell wide enough for them.
                    kept = []
                    if width >= 220
                        for each candidate in flags
                            if candidate.label = "LIVE" or candidate.label = "NEW" or candidate.label = "REC" then kept.push(candidate)
                        end for
                    end if
                    ' A NEW / LIVE tag the provider put in the title becomes a real badge.
                    if split.tag <> "" and width >= 220
                        have = false
                        for each candidate in kept
                            if candidate.label = split.tag then have = true
                        end for
                        if not have
                            if split.tag = "LIVE" then kept.push({key: "live", label: "LIVE", color: "0xFF4757FF", width: int(56 * badgeWidthFactor + 0.5), x: 0}) else kept.push({key: "new", label: "NEW", color: "0x27AE60FF", width: int(46 * badgeWidthFactor + 0.5), x: 0})
                        end if
                    end if
                    flags = kept
                end if
                flagRight = width - 10
                for j = 0 to flags.count() - 1
                    flag = flags[j]
                    if j >= tile.badges.count()
                        badgeRoot = tile.root.createChild("Group")
                        surface = uiSurface(badgeRoot, 0, 0, flag.width, 24, 12, flag.color)
                        label = uiLabel(badgeRoot, "", 0, 0, flag.width, 24, 16, "0xFFFFFFFF")
                        label.horizAlign = "center"
                        label.vertAlign = "center"
                        tile.badges.push({root: badgeRoot, surface: surface, label: label})
                    end if
                    badge = tile.badges[j]
                    badge.root.visible = true
                    badge.root.translation = [14 + flag.x, badgeY]
                    if oneLine
                        ' Right-aligned and vertically centered, after the title.
                        flagRight = flagRight - flag.width
                        badge.root.translation = [flagRight, int((geometry.tileHeight - geometry.badgeHeight) / 2)]
                        flagRight = flagRight - 6
                    end if
                    badge.surface.width = flag.width
                    badge.surface.height = geometry.badgeHeight
                    badge.surface.radius = geometry.badgeHeight / 2
                    uiSetColor(badge.surface, flag.color)
                    labelBounds = uiFlagLabelBounds(flag.label, flag.width)
                    badgeYInset = guideScalePixels(labelBounds.y, geometry.scale)
                    badge.label.translation = [labelBounds.x, badgeYInset]
                    badge.label.width = labelBounds.width
                    badge.label.height = geometry.badgeHeight - badgeYInset
                    if badge.displayScale <> geometry.scale
                        uiSetFont(badge.label, 16, "font", false, badge.label.height, geometry.scale)
                        badge.displayScale = geometry.scale
                    end if
                    badge.label.text = flag.label
                    offset = flag.x + flag.width + 8
                end for
                if oneLine
                    reserved = 0
                    if flags.count() > 0 then reserved = (width - 10) - flagRight
                    tile.title.width = textWidth - reserved - 4
                    if tile.title.width < 1 then tile.title.width = 1
                    ' Remembered so the episode can be dropped if it will not fit whole.
                    if episodeText <> "" then tile.fit = {plain: plainTitle, available: tile.title.width}
                end if
                if hasReminder(m.reminders, row.uuid, program.id) then tile.title.text = "REM | " + tile.title.text
            end if
            if tile.displayScale <> geometry.scale or tile.titleFontHeight <> tile.title.height or tile.timeFontHeight <> tile.time.height
                tile.displayScale = geometry.scale
                tile.titleFontHeight = tile.title.height
                tile.timeFontHeight = tile.time.height
                uiSetFont(tile.title, 25, "font", false, tile.title.height, geometry.scale)
                uiSetFont(tile.time, 20, "font", true, tile.time.height, geometry.scale)
            end if
            if tile.fit <> invalid
                ' "Title  S1..." reads worse than the title alone: drop the episode
                ' unless it fits in full.
                tile.title.width = 0
                needed = tile.title.localBoundingRect().width
                tile.title.width = tile.fit.available
                if needed > tile.fit.available then tile.title.text = tile.fit.plain
            end if
            remaining = textWidth - offset
            showTime = false
            if tile.time.text <> "" and remaining >= 100
                ' Measure the whole interval at the actual font, before the
                ' width constraint. If it will not fit after the flags, the
                ' full interval remains available in the summary and details.
                size = tile.time.font.size
                if tile.measuredTime <> tile.time.text or tile.measuredTimeSize <> size or tile.timeMeasuredWidth <= 0
                    tile.time.visible = true
                    tile.time.width = 0
                    tile.timeMeasuredWidth = tile.time.localBoundingRect().width
                    tile.measuredTime = tile.time.text
                    tile.measuredTimeSize = size
                end if
                if tile.timeMeasuredWidth > 0 and tile.timeMeasuredWidth + 2 <= remaining
                    tile.time.translation = [14 + offset, timeY]
                    tile.time.width = remaining
                    showTime = true
                end if
            end if
            tile.time.visible = showTime
            ' Broadcast: programs that have already ended draw their text dimmer; the
            ' focused cell keeps full ink.
            ink = 1.0
            if broadcast and cell.program <> invalid and not focused
                if cell.program.endsAt <= nowSeconds then ink = 0.58
            end if
            tile.title.opacity = ink
            tile.time.opacity = ink
            if tile.subtitle <> invalid then tile.subtitle.opacity = ink
        end if
    end for
end sub

sub filterLineup()
    previous = ""
    if m.filtered <> invalid
        if m.selected < m.filtered.count() then previous = m.filtered[m.selected].uuid
    end if
    candidates = organizedChannels(m.channels, m.groups[m.groupIndex].id, m.favorites, m.recent, m.collections, m.settings, m.query)
    m.filtered = []
    m.selected = 0
    m.rowStart = 0
    for each channel in candidates
        if m.query = "" or instr(1, lcase(channel.name + " " + channel.number), lcase(m.query)) > 0
            if channel.uuid = previous then m.selected = m.filtered.count()
            m.filtered.push(channel)
        end if
    end for
end sub

sub savePreferences()
    favoriteIds = retainedGuideFavoriteIds(m.savedFavoriteIds, m.channels, m.favorites)
    selected = guideFavoriteSelection(favoriteIds, m.channels)
    if selected.count() < m.favorites.count() then m.message = "Favorite limit reached. Remove a favorite before adding another."
    m.favorites = selected
    m.savedFavoriteIds = copyPreferenceValue(favoriteIds)
    uuid = ""
    if m.filtered.count() > 0 then uuid = m.filtered[m.selected].uuid
    m.top.preferences = userViewEvent({favoriteIds: favoriteIds, lastChannel: uuid, group: m.groups[m.groupIndex].id, guide: m.settings, collections: m.collections, reminders: m.reminders}, m.userSessionId)
end sub

sub keepAnchorVisible()
    if m.anchor < m.viewStart or m.anchor >= m.viewStart + m.span
        m.viewStart = (m.anchor \ 1800) * 1800
    end if
end sub

sub jumpTo(epoch as integer)
    m.followNow = abs(epoch - uiNow()) < 2
    m.anchor = guideTimeClamp(epoch, uiNow(), m.settings)
    m.viewStart = (m.anchor \ 1800) * 1800
    drawGuide()
    scheduleLoad()
end sub

sub watchLive(explicitVideo = false as boolean)
    if m.filtered.count() = 0 then return
    savePreferences()
    channel = userViewEvent(m.filtered[m.selected], m.userSessionId)
    if explicitVideo then channel.watchVideo = true
    m.top.watchChannel = channel
end sub

function adjacentPlayingChannel(currentUuid as string, direction as integer) as dynamic
    if not m.ready then return invalid
    ' Keep the same group/search/favorites order the viewer entered playback from.
    ' Previewing a held key does not move guide focus until a tune is committed.
    return adjacentLiveChannel(m.filtered, currentUuid, direction)
end function

sub selectPlayingChannel(uuid as string)
    if not m.ready then return
    for i = 0 to m.filtered.count() - 1
        if m.filtered[i].uuid = uuid
            m.selected = i
            savePreferences()
            return
        end if
    end for
end sub

function channelByUuid(uuid as string) as dynamic
    for each channel in m.channels
        if channel.uuid = uuid then return channel
    end for
    return invalid
end function

function playerBrowserData() as object
    return {channels: m.channels, groups: m.groups, favorites: m.favorites, collections: m.collections, settings: m.settings, group: m.groups[m.groupIndex].id}
end function

function browserNowTitles(channels as object) as object
    titles = {}
    for each channel in channels
        snapshot = cachedPlaybackInfo(channel, uiNow())
        info = selectNowNext(snapshot.programs, uiNow())
        title = "No current program listed"
        if snapshot.status = "loading" then title = "Loading program information..."
        if snapshot.status = "unavailable" then title = "Program information unavailable"
        if info.current <> invalid
            title = info.current.title
            if snapshot.status = "stale" or snapshot.status = "unavailable" then title += " (cached)"
        end if
        titles[channel.uuid] = title
    end for
    return titles
end function

sub updateMiniLayout()
    if not m.ready then return
    m.title.width = 1728
    m.subtitle.width = 1728
    m.description.width = 1728
    m.heading.width = 820
    if m.top.miniActive
        m.title.width = 1180
        m.subtitle.width = 1180
        m.description.width = 1180
        m.heading.width = 330
    end if
    updateGuideFooter()
end sub

sub clearGuideProgramSummary()
    m.subtitle.text = ""
    m.subtitle.visible = false
    m.description.translation = [96, 205]
    m.description.height = 57
    m.description.wrap = true
    m.description.maxLines = 2
end sub

sub showDetails()
    if m.filtered.count() = 0 then return
    cell = selectedCell()
    if cell <> invalid
        if cell.program <> invalid
            m.detailProgram = cell.program
            m.detailChannel = m.filtered[m.selected]
            updateRichDetails()
            m.details.active = true
            loadProgramDetail()
            return
        end if
    end if
    showGapDetails()
end sub

sub showGapDetails()
    if m.filtered.count() = 0 then return
    channel = m.filtered[m.selected]
    cell = selectedCell()
    dialog = CreateObject("roSGNode", "AerioDialog")
    dialog.title = channel.name
    dialog.message = gapText()
    if cell <> invalid
        if cell.program <> invalid
            program = cell.program
            dialog.title = program.title
            dialog.message = channel.name + chr(10) + uiLocalDate(program.startsAt) + "  " + uiTime(program.startsAt) + " - " + uiTime(program.endsAt) + chr(10) + program.subtitle + chr(10) + program.description
        end if
    end if
    dialog.buttons = ["Watch channel live", "Close"]
    dialog.observeField("buttonSelected", "onDetailsButton")
    dialog.observeField("wasClosed", "onDialogClosed")
    m.top.getScene().dialog = dialog
end sub

sub onDetailsButton(event as object)
    dialog = event.getRoSGNode()
    dialog.close = true
    if event.getData() = 0 then watchLive()
end sub

sub onDialogClosed()
    if not m.top.active then return
    if m.searchView.active then m.searchView.setFocus(true) else m.top.setFocus(true)
end sub

sub openPicker(title as string, items as object, kind as string)
    if not guideProfileActionAllowed(m.userRole, kind) then return
    cancelGuideHold()
    closePicker()
    m.pickerKind = kind
    m.pickerItems = items
    m.picker = m.top.createChild("Group")
    uiRect(m.picker, 0, 0, 1920, 1080, "0x000000CC")
    uiSurface(m.picker, 460, 130, 1000, 810, 24, "0x0D1E35F0")
    uiLabel(m.picker, title, 510, 170, 900, 66, 38)
    list = m.picker.createChild("AerioPillList")
    ' Shared native-scrolling action list draws centered, fully rounded rows.
    list.translation = [484, 265]
    list.itemSize = [952, 64]
    list.itemSpacing = [0, 4]
    list.numRows = 8
    uiSetFont(list, 24, "font", false, 64)
    uiSetFont(list, 24, "focusedFont", false, 64)
    list.clippingRect = [0, 0, 952, 540]
    uiSetColor(list, "0xE8F3FAFF")
    uiSetColor(list, "0x0A1629FF", "focusedColor")
    uiSetColor(list, "0x1AC4D8FF", "focusBitmapBlendColor")
    list.focusBitmapUri = "pkg:/images/ui-focus-pill.png"
    content = CreateObject("roSGNode", "ContentNode")
    for each item in items
        child = content.createChild("ContentNode")
        child.title = item.title
    end for
    list.content = content
    list.observeField("itemSelected", "onPickerSelected")
    m.pickerList = list
    hints = uiRemoteHints(m.picker, 510, 866, 900, 36, 21)
    hints.text = "Up/Down  Scroll choices     OK  Select     Back  Close"
    list.setFocus(true)
end sub

sub closePicker()
    m.guideLeftReleasePending = false
    m.pickerList = invalid
    if m.picker <> invalid
        m.top.removeChild(m.picker)
        m.picker = invalid
    end if
end sub

sub openOptions(advanced = false as boolean)
    m.navigator.active = false
    items = [
        {title: "Program details", action: "details"}
        {title: "Toggle favorite", action: "favorite"}
        {title: "Channel groups", action: "groups"}
        {title: "Channel groups (list fallback)", action: "groupList"}
        {title: "Group navigation layout", action: "navigationLayout"}
        {title: "Search channels", action: "search"}
        {title: "Search EPG / movies / TV together", action: "programSearch"}
        {title: "Clear search", action: "clear"}
        {title: "Jump to date and time", action: "date"}
        {title: "Jump to Now", action: "now"}
        {title: "Refresh guide", action: "refresh"}
        {title: "Connection settings", action: "settings"}
        {title: "Diagnostics", action: "diagnostics"}
        {title: "Clock format", action: "clock"}
        {title: "Guide settings", action: "guideSettings"}
        {title: "Settings (Live TV / Player / Appearance / General)", action: "settingsHub"}
        {title: "Manage groups", action: "manageGroups"}
        {title: "Collections", action: "collections"}
        {title: "Favorite ordering", action: "favoriteOrder"}
        {title: "Program reminders", action: "reminders"}
        {title: "Jump to top", action: "top"}
        {title: "Go to channel number", action: "number"}
        {title: "Refresh channel lineup", action: "refreshChannels"}
        {title: "Clear guide/detail cache", action: "clearCache"}
    ]
    if m.providerType = "m3u" or m.providerType = "xtream"
        visible = []
        for each item in items
            if item.action <> "programSearch" and item.action <> "toggleVod" then visible.push(item)
        end for
        items = visible
        items.push({title: "Unified search requires a Dispatcharr connection", action: "searchUnsupported"})
    end if
    if m.top.miniActive
        items.unshift({title: "Stop playback", action: "stopPlayer"})
        if m.top.sleepActive then items.unshift({title: "Cancel sleep timer", action: "cancelSleep"})
        items.unshift({title: "AerioTV player options", action: "optionsPlayer"})
        items.unshift({title: "Return to fullscreen", action: "expandPlayer"})
    end if
    if m.top.moviesPermission = "allowed" then items.push({title: "Movies", action: "movies"})
    if m.top.seriesPermission = "allowed" then items.push({title: "TV Shows", action: "series"})
    label = "Enable VOD libraries for this connection"
    if m.top.vodEnabled then label = "Disable VOD libraries for this connection"
    if m.providerType <> "m3u" and m.providerType <> "xtream" then items.push({title: label, action: "toggleVod"})
    if m.top.pendingTune then items.unshift({title: "Cancel pending channel tune", action: "cancelPendingTune"})
    if guideSelectionOpensRadio() then items.unshift({title: "Watch Video", action: "watchVideo"})
    permittedItems = []
    for each item in items
        if guideProfileActionAllowed(m.userRole, item.action) then permittedItems.push(item)
    end for
    items = permittedItems
    title = "Guide options"
    if m.groups[m.groupIndex].id = "recent" then items.unshift({title: "Manage Recently Watched", action: "recentHistory"})
    if advanced then title = "More guide actions"
    openPicker(title, guideOptionItems(items, advanced), "options")
end sub

sub onPickerSelected(event as object)
    if m.pickerList = invalid then return
    if not m.pickerList.isSameNode(event.getRoSGNode()) then return
    if event.getData() < 0 or event.getData() >= m.pickerItems.count() then return
    item = m.pickerItems[event.getData()]
    kind = m.pickerKind
    if not guideProfileActionAllowed(m.userRole, kind) then return
    if item.action <> invalid
        if not guideProfileActionAllowed(m.userRole, item.action) then return
    end if
    m.pickerWakeKey = "OK"
    closePicker()
    m.top.setFocus(true)
    if handleGuideSetting(kind, item) then return
    if kind = "programSearchField"
        m.programSearchScope = item.scope
        m.programSearchField = "title"
        if item.scope = "description" then m.programSearchField = "description"
        editProgramSearch()
        return
    else if kind = "dateCategory"
        if item.action = "now" then jumpTo(uiNow()) else openPicker(item.title, item.days, "date")
        return
    else if kind = "clock"
        m.top.devicePreference = userViewEvent({clockFormat: item.value}, m.userSessionId)
    else if kind = "groups"
        m.groupIndex = item.index
        filterLineup()
        savePreferences()
    else if kind = "date"
        openPicker(item.title + " — local time (UTC reference)", item.times, "time")
        return
    else if kind = "time"
        jumpTo(item.epoch)
        return
    else
        action = item.action
        if action = "moreOptions" or action = "mainOptions"
            openOptions(action = "moreOptions")
            return
        end if
        if action = "expandPlayer" or action = "stopPlayer" or action = "optionsPlayer" or action = "cancelSleep" or action = "cancelPendingTune"
            m.top.playerRequest = action
            return
        else if action = "watchVideo"
            watchLive(true)
            return
        else if action = "details"
            showDetails()
            return
        else if action = "recentHistory"
            uuid = ""
            if m.filtered.count() > 0 then uuid = m.filtered[m.selected].uuid
            m.top.historyRequest = userViewEvent({account: m.top.historyAccount, uuid: uuid}, m.userSessionId)
            return
        else if action = "favorite"
            if m.filtered.count() > 0
                uuid = m.filtered[m.selected].uuid
                if m.favorites.doesExist(uuid) then m.favorites.delete(uuid) else m.favorites[uuid] = true
                filterLineup()
                savePreferences()
            end if
        else if action = "navigationLayout"
            openNavigationLayout()
            return
        else if action = "groups" or action = "groupList"
            if action = "groups" and m.settings.groupLayout <> "modal"
                m.navigator.active = true
                return
            end if
            items = []
            for i = 0 to m.groups.count() - 1
                items.push({title: m.groups[i].name, index: i})
            end for
            openPicker("Channel groups", items, "groups")
            return
        else if action = "programSearch"
            openProgramSearchPicker()
            return
        else if action = "searchUnsupported"
            m.message = "Direct playlists do not provide Dispatcharr's shared EPG/VOD index. Search channels here, or use Xtream's category search."
        else if action = "guideSettings" or action = "manageGroups" or action = "collections" or action = "favoriteOrder" or action = "reminders"
            openGuideSetting(action)
            return
        else if action = "top"
            m.selected = 0
            m.rowStart = 0
        else if action = "number"
            openGuideKeyboard("number", "Channel number in current list (decimals allowed)", "")
            return
        else if action = "refreshChannels"
            m.top.playerRequest = "refreshChannels"
            return
        else if action = "movies" or action = "series" or action = "diagnostics" or action = "toggleVod" or action = "settingsHub"
            m.top.playerRequest = action
            return
        else if action = "clearCache"
            cancelProgramDetail()
            m.cache = guideNewCache()
            m.detailCache = {}
            m.detailOrder = []
            m.detailFailures = {}
            m.failures = {}
            clearStoredGuideCache()
        else if action = "clock"
            openPicker("Clock format", [{title: "System", value: "system"}, {title: "12-hour", value: "12"}, {title: "24-hour", value: "24"}], "clock")
            return
        else if action = "search"
            dialog = CreateObject("roSGNode", "StandardKeyboardDialog")
            dialog.title = "Search ALL authorized channels by name or number"
            dialog.textEditBox.voiceEnabled = true
            dialog.text = m.query
            dialog.buttons = ["Search", "Cancel"]
            dialog.observeField("buttonSelected", "onSearch")
            dialog.observeField("wasClosed", "onDialogClosed")
            m.top.getScene().dialog = dialog
            return
        else if action = "clear"
            m.query = ""
            filterLineup()
        else if action = "date"
            openDatePicker()
            return
        else if action = "now"
            jumpTo(uiNow())
            return
        else if action = "refresh"
            retryFailedGuideLogos()
            clearStoredGuideCache()
            cancelProgramDetail()
            m.detailCache = {}
            m.detailOrder = []
            m.detailFailures = {}
            for each key in m.cache.entries
                m.cache.entries[key].expiresAt = 0
            end for
            m.failures = {}
            m.message = ""
        else if action = "settings"
            savePreferences()
            m.top.exitRequested = true
            return
        end if
    end if
    drawGuide()
    scheduleLoad()
end sub

sub onSearch(event as object)
    dialog = event.getRoSGNode()
    if event.getData() = 0
        m.query = dialog.text.trim()
        m.message = ""
        filterLineup()
        drawGuide()
        scheduleLoad()
    end if
    dialog.close = true
end sub

sub cancelProgramSearch()
    if m.searchTask <> invalid
        m.searchTask.unobserveField("result")
        cancelNetworkTask(m.searchTask)
        m.searchTask = invalid
    end if
    if m.searchMovieTask <> invalid
        m.searchMovieTask.unobserveField("result")
        cancelNetworkTask(m.searchMovieTask)
        m.searchMovieTask = invalid
    end if
    if m.searchSeriesTask <> invalid
        m.searchSeriesTask.unobserveField("result")
        cancelNetworkTask(m.searchSeriesTask)
        m.searchSeriesTask = invalid
    end if
    m.searchPending = 0
end sub

sub editProgramSearch()
    cancelProgramSearch()
    m.searchView.active = false
    dialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    dialog.title = "Search " + m.programSearchScope + " (2-120 characters)"
    dialog.textEditBox.voiceEnabled = true
    dialog.text = m.programQuery
    dialog.buttons = ["Search", "Cancel"]
    dialog.observeField("buttonSelected", "onProgramSearchKeyboard")
    dialog.observeField("wasClosed", "onDialogClosed")
    m.top.getScene().dialog = dialog
end sub

sub onProgramSearchKeyboard(event as object)
    dialog = event.getRoSGNode()
    submitted = event.getData() = 0
    if submitted then m.programQuery = left(dialog.text.trim(), 120)
    dialog.close = true
    if submitted and m.top.active
        m.programSearchPage = 1
        m.programSearchNow = uiNow()
        m.searchNextDomains = invalid
        loadProgramSearch()
    end if
end sub

sub loadProgramSearch()
    loadUnifiedSearchPage()
end sub

sub onProgramSearchResult(event as object)
    finishUnifiedEpgSearch(event)
end sub

sub onProgramSearchSelection(event as object)
    item = event.getData()
    if not m.top.active then return
    if item.vod <> invalid
        kind = textValue(item.vod.kind)
        if m.providerType <> "dispatcharr" or m.top.vodEnabled <> true then return
        if kind = "movie" and m.top.moviesPermission <> "allowed" then return
        if kind = "series" and m.top.seriesPermission <> "allowed" then return
        if kind <> "movie" and kind <> "series" then return
        if m.top.config = invalid then return
        if m.programSearchAccount <> textValue(m.top.config.accountId) or m.programSearchConnectionScope <> textValue(m.top.config.scope) then return
        m.top.searchVodSelection = userViewEvent({scope: m.top.config.scope, accountId: textValue(m.top.config.accountId), kind: kind, id: textValue(item.vod.id), query: m.programQuery}, m.userSessionId)
    else if item.program <> invalid
        target = channelByUuid(item.channel.uuid)
        if target = invalid then return
        found = false
        for each channel in m.filtered
            if channel.uuid = target.uuid then found = true
        end for
        if not found
            m.query = ""
            allFound = false
            for i = 0 to m.groups.count() - 1
                if m.groups[i].id = "all"
                    m.groupIndex = i
                    allFound = true
                end if
            end for
            if not allFound then m.query = target.name
            filterLineup()
        end if
        selectPlayingChannel(target.uuid)
        cancelProgramSearch()
        m.searchView.active = false
        m.top.setFocus(true)
        anchor = item.program.startsAt
        if item.program.startsAt <= uiNow() and item.program.endsAt > uiNow() then anchor = uiNow()
        jumpTo(anchor)
    else if item.action = "close"
        cancelProgramSearch()
        m.searchView.active = false
        m.top.setFocus(true)
    else if item.action = "edit"
        editProgramSearch()
    else
        if item.action = "next"
            m.programSearchPage++
            m.searchNextDomains = m.searchHasNext
        end if
        if item.action = "previous" and m.programSearchPage > 1
            m.programSearchPage--
            m.searchNextDomains = invalid
        end if
        if item.action = "retry" then m.searchNextDomains = m.searchPageDomains
        loadProgramSearch()
    end if
end sub

sub openDatePicker()
    ' Build local days from actual instants. Repeated DST hours remain distinct
    ' and missing DST hours aren't offered; the UTC reference disambiguates them.
    now = uiNow()
    dates = []
    lastDate = ""
    start = ((now - m.settings.historyDays * 86400) \ 1800) * 1800 + 1800
    for epoch = start to now + m.settings.futureDays * 86400 - 1 step 1800
        date = uiLocalDate(epoch)
        if date <> lastDate
            dates.push({title: date, times: []})
            lastDate = date
        end if
        dates[dates.count() - 1].times.push({title: uiTime(epoch) + "  (" + uiTime(epoch, false) + " UTC)", epoch: epoch})
    end for
    today = []
    future = []
    past = []
    for each day in dates
        if day.title = uiLocalDate(now)
            today.push(day)
        else if day.title > uiLocalDate(now)
            future.push(day)
        else
            past.unshift(day)
        end if
    end for
    openPicker("Jump to date", [{title: "Jump to Now", action: "now"}, {title: "Today", days: today}, {title: "Upcoming", days: future}, {title: "Previous", days: past}], "dateCategory")
end sub

sub moveGuideTime(key as string)
    m.followNow = false
    m.direction = 1
    if key = "left" then m.direction = -1
    cell = selectedCell()
    if cell <> invalid
        target = cell.endsAt
        if m.direction < 0 then target = cell.startsAt - 1
        m.anchor = guideTimeClamp(target, uiNow(), m.settings)
        keepAnchorVisible()
    end if
end sub

function guideSelectionIsLive() as boolean
    cell = selectedCell()
    now = uiNow()
    if cell <> invalid and cell.program <> invalid
        return cell.program.startsAt <= now and cell.program.endsAt > now
    end if
    return true
end function

sub activateGuideSelection()
    if guideSelectionIsLive() then watchLive() else showDetails()
end sub

function guideSelectionOpensRadio() as boolean
    if m.filtered.count() = 0 then return false
    if m.top.remotePreferences <> invalid
        if m.top.remotePreferences.radioDefault = true then return true
    end if
    return channelDeclaredRadio(m.filtered[m.selected], m.top.channelFacts)
end function

function onKeyEvent(key as string, press as boolean) as boolean
    if key = "home" then return false
    if not m.top.active then return false
    ' The committing LabelList OK must not tune the grid after closing a picker.
    if m.pickerWakeKey = key
        if not press
            m.pickerWakeKey = ""
            if key = "OK" then m.guideTuneOkUuid = invalid
        end if
        return true
    end if
    ' Invalid means no gesture; an empty UUID still owns a cancelled press.
    if press and key <> "OK" and m.guideTuneOkUuid <> invalid then m.guideTuneOkUuid = ""
    if handleGuideHeldKey(key, press) then return true
    if key = "OK" and m.guideTuneOkUuid <> invalid
        if not press
            uuid = m.guideTuneOkUuid
            m.guideTuneOkUuid = invalid
            if uuid <> "" and m.picker = invalid and m.filtered.count() > 0 and guideRemoteAction("okShort") = "activateSelection"
                if m.filtered[m.selected].uuid = uuid then handleGuideMappedKey("OK")
            end if
        end if
        return true
    end if
    if key = "back" then return handleGuideBack(press)
    if not press then return false
    m.guideBackOwner = ""
    m.guideBackHandoff = invalid
    if m.picker <> invalid
        if key = "options"
            closePicker()
            m.top.setFocus(true)
        end if
        return true
    end if
    if key = "options"
        openOptions()
        return true
    end if
    if key = "play" and m.top.miniActive
        return handleGuideMappedKey(key)
    end if
    if m.filtered.count() = 0 and key = "up"
        focusPrimaryNavigation()
        return true
    end if
    if m.filtered.count() = 0 then return true
    ' A live tune can become Radio Mode when channel detail arrives. Keep
    ' ownership through release so this OK cannot operate the next screen.
    if key = "OK" and guideRemoteAction("okShort") = "activateSelection"
        if guideSelectionIsLive()
            m.guideTuneOkUuid = m.filtered[m.selected].uuid
            return true
        end if
    end if
    if handleGuideMappedKey(key) then return true
    if len(key) = 1 and instr(1, "0123456789", key) > 0
        openGuideKeyboard("number", "Channel number in current list", key)
        return true
    else if key = "up"
        if m.selected > 0 then m.selected-- else m.selected = m.filtered.count() - 1
        beginGuideHold(key)
        announceGuidePosition()
    else if key = "down"
        if m.selected < m.filtered.count() - 1 then m.selected++ else m.selected = 0
        beginGuideHold(key)
        announceGuidePosition()
    else
        return false
    end if
    drawGuide()
    scheduleLoad()
    m.saveDelay.control = "stop"
    m.saveDelay.control = "start"
    return true
end function

function guideBackOwner() as string
    scene = m.top.getScene()
    if scene <> invalid and scene.dialog <> invalid
        if scene.dialog.wasClosed <> true then return "dialog"
    end if
    if m.picker <> invalid then return "picker"
    if m.details.active then return "details"
    if m.searchView.active then return "search"
    if m.navigator.active then return "groups"
    if m.primaryNavigation.active then return "navigation"
    return "grid"
end function

function handleGuideBack(press as boolean) as boolean
    owner = guideBackOwner()
    if owner = "dialog"
        onGuideDialogBack(press)
        return false
    end if
    if consumeGuideBackHandoff(press) then return true
    if press
        ' Capture the focus owner, ignoring repeats. Closing it only on release
        ' keeps that same press from reaching the guide beneath it.
        if textValue(m.guideBackOwner) <> "" then return true
        if owner = "grid" and m.top.pendingTune = true
            ' Cancelling on release races AAC discovery. Own both edges even if
            ' the scene synchronously clears pendingTune on this request.
            m.guideBackOwner = "cancelledTune"
            m.top.playerRequest = "cancelPendingTune"
        else
            m.guideBackOwner = owner
        end if
        return true
    end if
    capturedOwner = m.guideBackOwner
    m.guideBackOwner = ""
    if owner <> capturedOwner then return true
    if owner = "picker"
        closePicker()
        m.top.setFocus(true)
    else if owner = "details"
        m.details.action = "close"
    else if owner = "search"
        m.searchView.selection = {action: "close"}
    else if owner = "groups"
        m.navigator.callFunc("dismissGroups")
    else if owner = "navigation" and m.primaryReturnsToGrid = true
        ' The second step of a DVR/Settings Back still lands on the grid.
        m.primaryReturnsToGrid = false
        m.primaryNavigation.active = false
        m.primaryNavigation.exitRequested = "back"
    else if owner = "navigation"
        showGuideExitPrompt()
    else
        executeGuideBack()
    end if
    return true
end function

' Back on the top menu ends the Guide's Back ladder with an exit prompt.
function guideExitPrompt() as object
    return {title: "Exit AerioTV?", buttons: ["Exit", "Stay"], focusButton: 1}
end function

sub showGuideExitPrompt()
    ' The top menu stays active beneath the prompt so Stay returns to it.
    m.guideExitPromptOpen = true
    m.guideExitLeave = false
    prompt = guideExitPrompt()
    dialog = CreateObject("roSGNode", "AerioDialog")
    if dialog = invalid then return
    dialog.title = prompt.title
    dialog.buttons = prompt.buttons
    dialog.focusButton = prompt.focusButton
    dialog.observeField("buttonSelected", "onGuideExitButton")
    dialog.observeField("wasClosed", "onGuideExitClosed")
    m.top.getScene().dialog = dialog
end sub

sub onGuideExitButton(event as object)
    m.guideExitLeave = event.getData() = 0
    event.getRoSGNode().close = true
end sub

' wasClosed also covers Back on the prompt, which means Stay.
sub onGuideExitClosed()
    if m.guideExitPromptOpen <> true then return
    m.guideExitPromptOpen = false
    if m.guideExitLeave = true
        m.guideExitLeave = false
        m.top.playerRequest = "exitApp"
    else if m.primaryNavigation.active = true
        m.primaryNavigation.setFocus(true)
    else
        focusPrimaryNavigation()
    end if
end sub

sub suppressGuideBackForHandoff()
    m.guideBackOwner = ""
    m.guideBackHandoff = CreateObject("roTimespan")
    m.guideBackHandoff.mark()
end sub

function consumeGuideBackHandoff(press as boolean) as boolean
    clock = m.guideBackHandoff
    if clock = invalid then return false
    if not press
        m.guideBackHandoff = invalid
        return true
    end if
    ' The original down (and sometimes the up) belonged to another surface.
    ' Keep swallowing repeats, but recover after a quiet second with no up.
    if clock.totalMilliseconds() >= 1000
        m.guideBackHandoff = invalid
        return false
    end if
    clock.mark()
    return true
end function

sub onGuideDialogBack(press as boolean)
    ' Roku's wasClosed event has no reason or key edge. Only a Back
    ' that actually reaches app input can establish a handoff.
    if press
        suppressGuideBackForHandoff()
    else
        m.guideBackHandoff = invalid
    end if
end sub

sub updatePrimaryTabs()
    if m.primaryNavigation = invalid then return
    enabled = m.top.moviesPermission = "allowed" or m.top.seriesPermission = "allowed"
    items = [{id: "live", label: "Live TV", enabled: true}, {id: "vod", label: "VOD", enabled: enabled}]
    if m.top.dvrPermission = "view" or m.top.dvrPermission = "manage" then items.push({id: "dvr", label: "DVR", enabled: true})
    items.push({id: "settings", label: "Settings", enabled: true})
    profile = m.top.profileSwitcher
    if type(profile) = "roAssociativeArray"
        if profile.sessionId = userViewSession(m.top.config) then items.push(profile)
    end if
    if FormatJson(m.primaryNavigation.items) <> FormatJson(items) then m.primaryNavigation.items = items
end sub

sub updateRecordingMarks()
    m.recordingMarks = guideRecordingMarks(m.top.recordingState)
    if m.ready = true and m.top.active then drawGuide()
end sub

sub onGuideChromeFocus()
    if m.ready = true and m.top.active then drawGuide()
end sub

' Two-step Back from a DVR or Settings root lands on that tab; the next Back
' leaves the tab row for the Live TV grid.
sub onFocusTab()
    tabId = textValue(m.top.focusTab)
    if tabId = "" then return
    m.top.focusTab = ""
    if m.ready <> true or not m.top.active then return
    cancelGuideHold()
    m.navigator.active = false
    m.primaryNavigation.focusId = tabId
    m.primaryNavigation.active = true
    m.primaryReturnsToGrid = true
end sub

sub openProgramSearchPicker()
    scopes = [{title: "All permitted EPG + VOD", scope: "all"}, {title: "EPG title", scope: "epg"}, {title: "EPG description", scope: "description"}]
    if m.top.vodEnabled and m.top.moviesPermission = "allowed" then scopes.push({title: "Movies", scope: "movie"})
    if m.top.vodEnabled and m.top.seriesPermission = "allowed" then scopes.push({title: "TV Shows", scope: "series"})
    openPicker("Unified TV search", scopes, "programSearchField")
end sub

sub focusPrimaryNavigation()
    if not m.top.active then return
    cancelGuideHold()
    m.navigator.active = false
    m.primaryReturnsToGrid = false
    m.primaryNavigation.active = true
end sub

sub onPrimarySelection(event as object)
    m.top.setFocus(true)
    if event.getData() = "vod"
        m.top.playerRequest = "vodHome"
    else if event.getData() = "dvr"
        m.top.playerRequest = "dvrHome"
    else if event.getData() = "settings"
        m.top.playerRequest = "settingsHub"
    else if event.getData() = "profiles"
        m.top.playerRequest = "profiles"
    else
        m.top.setFocus(true)
    end if
end sub

sub onPrimaryExit(event as object)
    m.primaryReturnsToGrid = false
    if event.getData() = "down" and m.settings.groupLayout = "pills" then m.navigator.active = true else m.top.setFocus(true)
end sub

' The Studio palette for the current theme, or invalid when the guide should
' use the app theme (Classic with Guide colors on Auto, light mode, or Theme).
function guideStudioCurrent() as dynamic
    palette = uiResolvedPalette(uiAppearance())
    if not guideStudioActive(m.settings, palette.lightMode = true) then return invalid
    return guideStudioPalette(palette.background, palette.accent)
end function

' Channel logos are rounded when the setting is on, and always in the Broadcast style.
function guideLogosRounded() as boolean
    return m.settings.roundedGuideLogos = true or m.settings.guideStyle = "broadcast"
end function

' Broadcast: the time ruler reads in hour blocks. Hour labels are bold and
' bright, half-hour labels smaller and in the secondary color. Classic keeps one
' style for every label. Fonts change only when a label's kind changes.
sub styleGuideTick(label as object, epoch as integer)
    kind = "classic"
    if m.settings.guideStyle = "broadcast"
        date = CreateObject("roDateTime")
        date.fromSeconds(epoch)
        date.toLocalTime()
        if date.getMinutes() = 0 then kind = "hour" else kind = "half"
    end if
    if not label.hasField("tickKind")
        ' uiLabel built every tick in the Classic style.
        label.addField("tickKind", "string", false)
        label.tickKind = "classic"
    end if
    if label.tickKind = kind then return
    label.tickKind = kind
    if kind = "hour"
        label.font = "font:MediumBoldSystemFont"
        uiSetFont(label, 22)
        uiSetColor(label, "0xE8F3FAFF")
        label.vertAlign = "bottom"
    else if kind = "half"
        label.font = "font:MediumSystemFont"
        uiSetFont(label, 18, "font", true)
        uiSetColor(label, "0x9EB5C9FF")
        label.vertAlign = "bottom"
    else
        label.font = "font:MediumSystemFont"
        uiSetFont(label, 22, "font", true)
        uiSetColor(label, "0x9EB5C9FF")
        label.vertAlign = "top"
    end if
end sub
