' For You, Search and Library, one title page, and the media server's own settings.
' The same title always opens the same page, whichever list it was picked from.

sub init()
    for each id in ["kinds", "subs", "rows", "grid", "page", "pageTitle", "pagePoster", "pageMeta", "pageText", "actions", "pageNote", "status", "player", "pinClock"]
        m[id] = m.top.findNode(id)
    end for
    ' Shelf titles as on the other AerioTV apps: small and bold.
    shelfFont = CreateObject("roSGNode", "Font")
    shelfFont.uri = "font:BoldSystemFontFile"
    shelfFont.size = 24
    m.rows.rowLabelFont = shelfFont
    m.kinds.observeField("selection", "onKind")
    m.kinds.observeField("exitRequested", "onKindsExit")
    m.subs.observeField("selection", "onSub")
    m.subs.observeField("exitRequested", "onSubsExit")
    m.rows.observeField("rowItemSelected", "onRowSelected")
    m.grid.observeField("itemSelected", "onGridSelected")
    m.grid.observeField("itemFocused", "onGridFocused")
    m.actions.observeField("itemSelected", "onAction")
    m.player.observeField("closed", "onPlayerClosed")
    m.player.observeField("progress", "onServerProgress")
    m.pinClock.observeField("fire", "onPinTick")
    m.newsClock = m.top.findNode("newsClock")
    m.newsClock.observeField("fire", "onNewsTick")
    m.tasks = {}
    m.generation = 0
    m.credit = m.top.findNode("credit")
    m.creditText = m.top.findNode("creditText")
    m.status.observeField("text", "updateCredit")
    m.matchCache = {}
    initLibraryHeader()
end sub

sub onActive()
    m.top.visible = m.top.active
    if not m.top.active
        cancelTasks()
        stopEmbyCode()
        m.newsClock.control = "stop"
        m.player.callFunc("stopMedia")
        return
    end if
    config = m.top.config
    m.store = msStoreRead()
    m.kind = config.kind
    m.sub = "foryou"
    m.query = ""
    m.view = "browse"
    m.listCard = invalid
    m.providers = {}
    m.providerFor = {}
    m.homeRows = {}
    m.homeAge = {}
    m.libraries = {}
    m.shelfAge = {}
    ' Download tags came from the last profile's requests; this one starts with none.
    m.downloads = invalid
    m.quietHome = false
    m.newsClock.control = "start"
    m.saved = []
    m.saved.append(msArray(config.saved))
    ' Playlist matches belong to one playlist.
    if m.matchFor <> msText(config.baseUrl) then m.matchCache = {}
    m.matchFor = msText(config.baseUrl)
    m.plexIndex = {}
    startXtreamIndex()
    m.page.visible = false
    hideTitlePage()
    m.player.visible = false
    if config.open = "settings" or hubKind(msText(config.open)) <> "" or not msConfigured()
        showSettings()
        if hubKind(msText(config.open)) <> "" then startEmbySignIn(hubKind(config.open))
    else
        ' Back from the playlist's page: the studio, network, collection or search that was up.
        kept = m.kept
        returning = config.open = "back" and kept <> invalid and kept.kind = m.kind and kept.scope = config.scope
        if returning
            m.sub = kept.sub
            m.query = kept.query
        end if
        showBrowse()
        if returning and kept.list <> invalid and kept.query = kept.list.title then openCard(kept.list)
    end if
    m.kept = invalid
end sub

' ---- Tasks ----

sub cancelTasks()
    for each name in m.tasks
        task = m.tasks[name]
        task.unobserveField("result")
        task.unobserveField("partial")
        task.cancelRequested = true
    end for
    m.tasks = {}
end sub

' Stops a slot's task. A For You read stopped before it answered leaves some of its rows behind; it
' does not count as read, so coming back to that tab asks again.
sub stopTask(slot as string)
    task = m.tasks[slot]
    if task = invalid then return
    task.unobserveField("result")
    task.unobserveField("partial")
    task.cancelRequested = true
    if slot = "home" and m.homeAsking = true then m.homeAge.delete(task.request.kind)
    m.tasks.delete(slot)
end sub

' One task per slot: a newer request replaces the older one.
sub runTask(slot as string, request as object)
    stopTask(slot)
    m.generation++
    request.token = slot + ":" + m.generation.toStr()
    request.role = msText(m.top.config.role)
    task = msNewNode("MediaServerTask")
    tagTaskForCurrentUser(task)
    task.request = request
    task.playlist = playlistSource()
    task.observeField("result", "onTaskResult")
    task.observeField("partial", "onTaskPartial")
    m.tasks[slot] = task
    task.control = "RUN"
end sub

sub startXtreamIndex()
    if m.top.config.xtream <> true or not msConfigured() then return
    if m.indexTask <> invalid and m.indexTask.state = "run" then return
    m.indexKinds = ["movie", "series"]
    nextXtreamIndex()
end sub

sub nextXtreamIndex()
    if m.indexKinds = invalid or m.indexKinds.count() = 0 then return
    m.indexTask = CreateObject("roSGNode", "MediaServerTask")
    tagTaskForCurrentUser(m.indexTask)
    m.indexTask.request = {op: "xtreamIndex", kind: m.indexKinds.shift()}
    m.indexTask.playlist = playlistSource()
    m.indexTask.observeField("result", "onXtreamIndex")
    m.indexTask.control = "RUN"
end sub

sub onXtreamIndex(event as object)
    if not m.top.active then return
    if event.getData().changed = true
        m.homeRows = {}
        m.libraries = {}
        if m.view = "browse" and m.sub = "foryou" then showForYou()
    end if
    nextXtreamIndex()
end sub

' One rule for every request prompt on these screens: a request server, and not a child.
function requestsOn() as boolean
    return msRequestsAllowed(msHasSeerr(m.store), msText(m.top.config.role))
end function

function playlistSource() as object
    config = m.top.config
    if config.xtream = true then return {xtream: true, baseUrl: config.baseUrl, username: config.username, password: config.password, scope: config.scope}
    if msText(config.apiKey) = "" then return {}
    return {baseUrl: config.baseUrl, apiKey: config.apiKey}
end function

function slotFor(token as dynamic) as string
    if token = invalid then return ""
    slot = token.split(":")[0]
    task = m.tasks[slot]
    if task = invalid or task.request.token <> token then return ""
    return slot
end function

sub onTaskPartial(event as object)
    data = event.getData()
    slot = slotFor(data.token)
    if slot = "art" then addArt(data.art)
    if slot = "list" and data.cards <> invalid then onList({op: "collection", cards: data.cards})
    if slot = "list" and data.loaded <> invalid and m.sub = "library" then m.status.text = "Sorting " + data.loaded.toStr() + " titles..."
    if slot <> "home" or m.quietHome then return
    ' Rows belong to the tab the task was asked for, which may no longer be the open one.
    kind = m.tasks.home.request.kind
    m.homeRows[kind] = data.rows
    if m.sub = "foryou" and kind = m.kind then drawRows()
end sub

sub onTaskResult(event as object)
    result = event.getData()
    slot = slotFor(result.token)
    if slot = "" then return
    if slot = "home"
        m.homeAsking = false
        m.store = msStoreRead()
        kind = m.tasks.home.request.kind
        ' With several servers, one that did not answer keeps the titles it last gave.
        result.rows = msKeepSilentRows(m.homeRows[kind], result.rows, result.silent)
        m.homeRows[kind] = result.rows
        if m.homeSilent = invalid then m.homeSilent = {}
        m.homeSilent[kind] = msArray(result.silent).count() > 0
        ' Nothing to show because a server was away: coming back asks again at once.
        if m.homeSilent[kind] and result.rows.count() = 0 then m.homeAge.delete(kind)
        if type(result.matchCache) = "roAssociativeArray" then m.matchCache = result.matchCache
        noteDownloads(result.rows)
        if m.sub = "foryou" and kind = m.kind then drawRows()
        if msText(result.message) <> "" and m.store.notify then m.top.notice = result.message
    else if slot = "art"
        addArt(result.art)
    else if slot = "cats"
        onCategories(result)
    else if slot = "pidx"
        onPlexIndex(result)
    else if slot = "list"
        onList(result)
    else if slot = "title"
        onTitle(result)
    else if slot = "request"
        onRequested(result)
    else if slot = "mark"
        onMarked(result)
    else if slot = "copy"
        onPlaylistCopy(result)
    else if slot = "pin"
        onPin(result)
    else if slot = "serverList"
        onServerList(result)
    else if slot = "sections"
        if result.ok then m.settingSections = result.sections else m.settingSections = []
        if m.view = "settings" then showSettings()
    else if slot = "servers"
        m.store = msStoreRead()
        m.settingSections = invalid
        showSettings()
        if not result.ok then m.pageNote.text = result.message
    else if hubKind(slot) <> ""
        onEmbyResult(slot, result)
    else if slot = "seerr"
        ' It may have carried a password.
        m.tasks.delete("seerr")
        m.store = msStoreRead()
        m.homeRows = {}
        showSettings()
        if result.ok then m.pageNote.text = "Connected" else m.pageNote.text = result.message
        ' The request server uses another server's account than expected: its password is needed.
        if msText(result.needs) <> "" then askSeerrPassword(result.address, result.needs)
    end if
end sub

' ---- Browsing ----

sub showBrowse()
    m.view = "browse"
    m.page.visible = false
    hideTitlePage()
    permissions = m.top.config.permissions
    m.kinds.items = [{id: "movie", label: "Movies", enabled: permissions.movies}, {id: "series", label: "TV Shows", enabled: permissions.series}, {id: "guide", label: "Live TV", enabled: true}]
    m.kinds.callFunc("configureNavigation")
    m.kinds.selected = m.kind
    drawSubs()
    showSub()
end sub

sub drawSubs()
    ' The same view row as the other AerioTV apps: For You, Library, Browse, then the holiday in
    ' season. Its pill is lit while it is the pick and clears it on a second press. Search, Sort,
    ' Filter and the groups live in the Library header; the Plex prompt is a For You row.
    season = seasonNow()
    seasonOn = msSeasonPicked(m.listCard, m.query, season)
    items = [{id: "foryou", label: "For You", enabled: true}, {id: "library", label: "Library", enabled: true}, {id: "browse", label: "Browse", enabled: true}]
    if season <> invalid then items.push({id: "season", label: season.label, enabled: true})
    m.subs.items = items
    selected = m.sub
    if seasonOn then selected = "season"
    m.subs.selected = selected
    drawLibraryHeader()
end sub

function seasonNow() as dynamic
    if m.kind <> "movie" then return invalid
    return msSeasonCollection(CreateObject("roDateTime").getMonth())
end function

sub showForYou()
    m.grid.visible = false
    m.rows.visible = true
    drawRows()
    if m.homeRows[m.kind] = invalid then m.status.text = "Loading..."
    ' Shown from the last answer at once, then asked again so badges stay current.
    if m.homeRows[m.kind] = invalid or m.homeAge[m.kind] = invalid or m.homeAge[m.kind].totalSeconds() > 60
        askForHome()
    end if
    focusContent()
end sub

' With rows already up, the answer replaces them whole rather than filling in piece by piece.
' This Roku's playlist titles in progress, less those removed from Continue Watching since the
' hub opened.
function playlistProgress() as object
    out = []
    for each entry in msArray(m.top.config.progress)
        if m.clearedProgress = invalid or m.clearedProgress[msText(entry.key)] = invalid then out.push(entry)
    end for
    return out
end function

sub askForHome()
    m.quietHome = m.homeRows[m.kind] <> invalid
    runTask("home", {op: "home", kind: m.kind, saved: m.saved, matchCache: m.matchCache, progress: playlistProgress()})
    m.homeAge[m.kind] = CreateObject("roTimespan")
    m.homeAsking = true
end sub

' What is on screen is asked for again each minute, so new titles get marked.
sub onNewsTick()
    if m.view <> "browse" or m.sub <> "foryou" or m.player.visible or not msConfigured() then return
    askForHome()
end sub

' What "My Requests" says is coming down, so library cards for those titles can say it too.
sub noteDownloads(rows as object)
    for each row in msArray(rows)
        if row.title = "My Requests"
            if m.downloads = invalid then m.downloads = {}
            for each card in msArray(row.cards)
                key = msDownloadKey(card)
                tag = msDownloadTag(card)
                if tag <> "" then m.downloads[key] = tag else m.downloads.delete(key)
            end for
        end if
    end for
end sub

function cardNode(parent as object, card as object) as object
    node = parent.createChild("ContentNode")
    headers = {}
    if card.playlistId <> "" then headers = dispatcharrRequestHeaders(msText(m.top.config.apiKey), msText(m.global.authHeaderMode), msText(m.global.httpUserAgent))
    shown = card
    tag = invalid
    if m.downloads <> invalid then tag = m.downloads[msDownloadKey(card)]
    ' Every poster names its source or request, on every screen; a download on its way comes first.
    badge = msLibraryBadge(card)
    if tag <> invalid then badge = tag
    if badge <> card.badge
        shown = {}
        shown.append(card)
        shown.badge = badge
    end if
    node.addFields({card: shown, headers: headers, playlistBase: msText(m.top.config.baseUrl)})
    return node
end function

' The view picked in the row under Movies and TV Shows.
sub showSub()
    if m.sub = "foryou"
        showForYou()
    else if m.sub = "browse"
        showTiles()
    else
        showLibrary()
    end if
end sub

' Browse: holiday collections, studios and networks as tiles. Picking one opens it in Library.
sub showTiles()
    m.grid.visible = false
    m.rows.visible = true
    m.tileRows = msBrowseRows(m.kind, CreateObject("roDateTime").getMonth(), requestsOn())
    drawTiles()
    askForArt()
    focusContent()
end sub

' The tiles with whatever art has arrived; a tile keeps its color until then.
sub drawTiles()
    if m.art = invalid then m.art = msArtCacheRead()
    ' For You's prompt row may have left its own sizes.
    m.rows.rowItemSize = [[220, 402]]
    m.rows.rowHeights = [460]
    content = CreateObject("roSGNode", "ContentNode")
    m.shownRows = []
    m.shownTitles = []
    for each row in msArtApply(m.tileRows, m.art, m.kind)
        parent = content.createChild("ContentNode")
        parent.title = row.title
        for each card in row.cards
            cardNode(parent, card)
        end for
        m.shownRows.push(row.cards)
        m.shownTitles.push(row.title)
    end for
    m.rows.content = content
    if content.getChildCount() > 0
        m.status.text = ""
    else if msHasSeerr(m.store)
        m.status.text = "Nothing to browse here."
    else
        m.status.text = "Connect a request server in Setup to browse studios and networks."
    end if
    updateCredit()
end sub

' Logos and backdrops from TMDB, read on the task thread, only with a TMDB key and never while
' a video plays. What is already known is not asked for again.
sub askForArt()
    key = msText(m.top.config.tmdbKey).trim()
    if key = "" or m.tileRows = invalid or mediaPlaying() then return
    running = m.tasks.art
    if running <> invalid and running.state = "run" and running.request.kind = m.kind then return
    if m.art = invalid then m.art = msArtCacheRead()
    wanted = msArtWanted(m.tileRows, m.kind, m.art)
    if wanted.count() > 0 then runTask("art", {op: "browseArt", kind: m.kind, tmdbKey: key, tiles: wanted})
end sub

sub addArt(art as dynamic)
    if type(art) <> "roAssociativeArray" or art.count() = 0 then return
    if m.art = invalid then m.art = {}
    m.art.append(art)
    if m.sub <> "browse" or m.rows.content = invalid or m.shownRows = invalid then return
    ' In place, so the row keeps its place and focus as each picture arrives.
    for r = 0 to m.shownRows.count() - 1
        row = m.rows.content.getChild(r)
        cards = m.shownRows[r]
        for i = 0 to cards.count() - 1
            tileKey = msArtKey(cards[i], m.kind)
            url = msArtWhite(art[tileKey], tileKey)
            if row <> invalid and url <> invalid
                copy = {}
                copy.append(cards[i])
                copy.poster = url
                cards[i] = copy
                node = row.getChild(i)
                if node <> invalid then node.card = copy
            end if
        end for
    end for
end sub

function mediaPlaying() as boolean
    video = m.player.findNode("video")
    if video = invalid then return false
    return msPlaybackBusy([msText(video.state)])
end function

' TMDB's credit under the titles, in the status line's place, with the key line only while
' no key is set. Never under a loading or empty message.
sub updateCredit()
    node = m.rows
    if m.sub = "library" then node = m.grid
    count = 0
    if node.content <> invalid then count = node.content.getChildCount()
    shown = msTmdbCreditShown(m.status.text, count)
    ' Over Library it takes the pills' place, so only while they are hidden.
    if m.sub = "library" and m.view = "browse" and m.genres.visible then shown = false
    m.credit.visible = shown
    if shown then m.creditText.text = msTmdbCredit(msText(m.top.config.tmdbKey).trim() <> "")
end sub

sub drawRows()
    if m.view <> "browse" or m.sub <> "foryou" then return
    rows = []
    ' The Plex prompt is the first shelf, with its two buttons.
    prompt = msAsksForPlex()
    if prompt then rows.push({title: "Sign in to Plex to watch your library and see your own history.", cards: [msCard({kind: "action", key: "action:signin", title: "Sign In"}), msCard({kind: "action", key: "action:notnow", title: "Not Now"})]})
    hidden = hiddenTitles()
    for each row in msArray(m.homeRows[m.kind])
        ' Hidden titles stay out of every shelf.
        cards = msWithoutHidden(row.cards, hidden)
        if cards.count() > 0 then rows.push({title: row.title, cards: cards})
    end for
    sizes = []
    heights = []
    for i = 0 to rows.count() - 1
        if prompt and i = 0
            sizes.push([300, 84])
            heights.push(170)
        else
            sizes.push([220, 402])
            heights.push(460)
        end if
    end for
    if sizes.count() > 0
        m.rows.rowItemSize = sizes
        m.rows.rowHeights = heights
    end if
    focused = m.rows.rowItemFocused
    content = CreateObject("roSGNode", "ContentNode")
    m.shownRows = []
    m.shownTitles = []
    for each row in rows
        parent = content.createChild("ContentNode")
        parent.title = row.title
        for each card in row.cards
            cardNode(parent, card)
        end for
        m.shownRows.push(row.cards)
        m.shownTitles.push(row.title)
    end for
    hadFocus = m.rows.hasFocus()
    m.rows.content = content
    if focused <> invalid and focused.count() = 2 and focused[0] >= 0 and focused[0] < m.shownRows.count() then m.rows.jumpToRowItem = focused
    if content.getChildCount() > 0 and (m.homeRows[m.kind] <> invalid or not prompt)
        m.status.text = ""
        if hadFocus then m.rows.setFocus(true)
    else if content.getChildCount() > 0
        if hadFocus then m.rows.setFocus(true)
    else
        m.status.text = msHomeEmpty(m.store, m.homeSilent <> invalid and m.homeSilent[m.kind] = true)
    end if
    updateCredit()
    if m.wantContent = true and content.getChildCount() > 0 then focusContent()
end sub

sub showLibrary()
    m.wantLetter = invalid
    m.rows.visible = false
    m.grid.visible = true
    if m.query <> "" and m.listCard = invalid
        m.status.text = "Searching..."
        m.searchNote = ""
        m.shownGrid = []
        m.grid.content = CreateObject("roSGNode", "ContentNode")
        runTask("list", {op: "search", kind: m.kind, query: m.query, provider: msText(m.providerFor[m.kind]), wantProviders: m.providers.list = invalid})
    else if shelfReady()
        shelf = m.libraries[m.kind]
        ' An answer still on its way for another tab, or for a search, does not belong on this shelf.
        running = m.tasks.list
        if running <> invalid and (running.request.op <> "library" or running.request.kind <> m.kind) then stopTask("list")
        if not shelf.done and shelf.all.count() = 0
            ' Left before its first titles came: that is not an empty library.
            m.status.text = "Loading..."
            loadMore()
        else
            drawGrid(shelf.all)
        end if
    else
        m.status.text = "Loading..."
        m.shownGrid = []
        m.grid.content = CreateObject("roSGNode", "ContentNode")
        m.libraries.delete(m.kind)
        m.jumpNote = ""
        m.shelfAge[m.kind] = CreateObject("roTimespan")
        if categoryNow() <> "" then askForPlexIndex()
        runTask("list", {op: "library", kind: m.kind, category: categoryNow(), sort: sortNow()})
    end if
    drawLibraryHeader()
    focusContent()
end sub

' Whether the titles already read can be shown in the chosen order. A library read to its end can be
' put in any order here; one still loading has to be asked for again in the new one.
function shelfReady() as boolean
    shelf = m.libraries[m.kind]
    if shelf = invalid or m.shelfAge[m.kind] = invalid or m.shelfAge[m.kind].totalSeconds() > 60 then return false
    if shelf.sort = sortNow() then return true
    if not shelf.done or shelf.partial then return false
    m.grid.content = CreateObject("roSGNode", "ContentNode")
    shelf.all = msSortCards(shelf.all, sortNow())
    shelf.sort = sortNow()
    shelf.note = ""
    shelf.back = invalid
    return true
end function

sub onList(result as object)
    if m.sub <> "library" then return
    if result.op = "letter"
        onLetter(result)
        return
    end if
    if result.op <> "library"
        if type(result.providers) = "roArray" then m.providers.list = result.providers
        m.searchNote = msText(result.note)
        m.listCards = msArray(result.cards)
        drawGrid(m.listCards)
        return
    end if
    if m.query <> "" or m.listCard <> invalid then return
    shelf = m.libraries[m.kind]
    if result.first = true
        shelf = {all: [], sort: result.sort, merge: {seen: {}, sort: result.sort, sources: result.sources}}
    else if shelf = invalid
        ' The library was dropped while its next titles were read; it starts again.
        showLibrary()
        return
    else
        merge = shelf.merge
        if result.back = true then merge = shelf.back
        ' Titles for a part of the library that is no longer on screen.
        if merge = invalid then return
        merge.sources = msFreshSources(merge.sources, result.sources)
    end if
    m.libraries[m.kind] = shelf
    growShelf(shelf, result.back = true, result.silent)
end sub

' Places the titles just read, below or above those listed, and reads on until the screen is full.
sub growShelf(shelf as object, back as boolean, silent = invalid as dynamic)
    if back
        added = msMergeStep(shelf.back, shelf.prev)
        more = msMergeMore(shelf.back)
    else
        list = shelf.all
        if shelf.back <> invalid then list = shelf.next
        added = msMergeStep(shelf.merge, list)
        more = msMergeMore(shelf.merge)
    end if
    if shelf.back <> invalid then shelf.all = msWindowCards(shelf.prev, shelf.next)
    shelf.done = not msMergeMore(shelf.merge) and not moreAbove(shelf)
    shelf.note = msSortNote(shelf.merge.sources, shelf.sort)
    shelf.partial = msText(shelf.missed) <> ""
    sources = []
    sources.append(shelf.merge.sources)
    if shelf.back <> invalid then sources.append(shelf.back.sources)
    for each source in sources
        if source.partial = true then shelf.partial = true
    end for
    if shelf.partial and shelf.note = "" then shelf.note = msText(shelf.missed)
    ' Nothing came because a server did not answer: say so, and ask again next time.
    if shelf.done and shelf.all.count() = 0 and type(silent) = "roArray"
        m.libraries.delete(m.kind)
        m.shelfAge.delete(m.kind)
        drawGrid([])
        m.status.text = msLibraryEmpty(m.kind, "", "", true)
        return
    end if
    index = m.plexIndex[m.kind]
    if index <> invalid and categoryNow() <> "" then linkCopies(shelf.all, index)
    if more and added = 0
        loadMore(back)
        return
    end if
    drawGrid(shelf.all)
    if hiddenShown() then return
    ' A step may place only a few titles; the screen still fills without waiting for a key press.
    if msMergeMore(shelf.merge) and (m.shownGrid.count() - m.gridAt < 24 or shelf.landing <> invalid)
        loadMore()
    else if moreAbove(shelf) and m.gridAt < 14
        loadMore(true)
    end if
end sub

' Whether the library goes on above the titles read, after opening it at a letter.
function moreAbove(shelf as dynamic) as boolean
    return shelf <> invalid and shelf.back <> invalid and msMergeMore(shelf.back)
end function

sub loadMore(back = false as boolean)
    shelf = m.libraries[m.kind]
    merge = shelf.merge
    if back then merge = shelf.back
    runTask("list", {op: "library", kind: m.kind, sources: msDrySources(merge.sources), sort: shelf.sort, back: back})
end sub

sub drawGrid(cards as object)
    focused = m.grid.itemFocused
    if hiddenShown() then cards = hiddenCards() else cards = msWithoutHidden(msArray(cards), hiddenTitles())
    merged = m.query = "" and m.listCard = invalid and not hiddenShown()
    shown = msGridOrder(msArray(cards), sortNow(), merged)
    window = invalid
    if merged and m.libraries[m.kind] <> invalid and m.libraries[m.kind].back <> invalid then window = m.libraries[m.kind]
    landed = false
    if window <> invalid
        key = ""
        if focused >= 0 and focused < msArray(m.shownGrid).count() then key = m.shownGrid[focused].key
        if window.landing <> invalid
            key = landingKey(window, shown)
            landed = key <> ""
            window.top = key
        end if
        ' Titles arrive above the ones on screen, so the place is kept by title and not by number.
        skip = msWindowSkip(shown, msText(window.top), moreAbove(window))
        if skip > 0
            kept = []
            for i = skip to shown.count() - 1
                kept.push(shown[i])
            end for
            shown = kept
        end if
        if shown.count() > 0 then window.top = shown[0].key
        at = msCardIndex(shown, key)
        if at >= 0 then focused = at
    end if
    content = CreateObject("roSGNode", "ContentNode")
    for each card in shown
        cardNode(content, card)
    end for
    m.shownGrid = shown
    hadFocus = m.grid.hasFocus()
    ' Set first: new content reports the first title focused before the jump below.
    m.gridAt = 0
    if focused > 0 and focused < shown.count() then m.gridAt = focused
    m.gridFilling = m.gridAt > 0
    m.grid.content = content
    if m.gridAt > 0 or landed then m.grid.jumpToItem = m.gridAt
    if shown.count() = 0
        pickName = ""
        if m.listCard <> invalid then pickName = m.listCard.title
        m.status.text = msLibraryEmpty(m.kind, m.query, pickName)
    else
        m.status.text = ""
        if landed
            m.wantLetter = invalid
            window.landing = invalid
            m.grid.setFocus(true)
        else if hadFocus or m.wantContent = true
            focusContent()
        end if
    end if
    drawLibraryHeader()
    updateCredit()
    if m.wantLetter <> invalid then jumpToLetter()
end sub

sub onGridFocused()
    if m.sub <> "library" or m.query <> "" or m.listCard <> invalid or hiddenShown() then return
    shelf = m.libraries[m.kind]
    if shelf = invalid or shelf.done then return
    ' Not the viewer at the top, only the grid being filled again.
    if m.grid.itemFocused = 0 and m.gridFilling = true then return
    m.gridFilling = false
    if m.tasks.list <> invalid and m.tasks.list.state = "run" then return
    ' Counted on what is shown: hidden titles are in the library but not in the grid.
    if msMergeMore(shelf.merge) and m.grid.itemFocused >= m.shownGrid.count() - 14
        loadMore()
    else if moreAbove(shelf) and m.grid.itemFocused < 14
        loadMore(true)
    end if
end sub

sub focusContent()
    node = m.rows
    if m.sub = "library" then node = m.grid
    if m.categoryPicker.visible then return
    if m.sub = "library" and m.view = "browse" and (node.content = invalid or node.content.getChildCount() = 0)
        ' An empty library still has its header to work with.
        m.wantContent = true
        if not m.subs.active and not m.kinds.active then focusHeader()
        return
    end if
    if node.content <> invalid and node.content.getChildCount() > 0
        m.wantContent = false
        m.kinds.active = false
        m.subs.active = false
        node.setFocus(true)
    else
        m.wantContent = true
        m.subs.active = true
    end if
end sub

sub onKind()
    choice = m.kinds.selection
    if choice = "guide"
        m.top.exitRequested = true
        return
    end if
    ' Another tab from the top row lands on For You, as opening the hub from Live TV does; the
    ' view only stays while moving around inside one tab.
    if choice <> m.kind
        m.sub = "foryou"
        m.listCard = invalid
    end if
    m.kind = choice
    m.query = ""
    showBrowse()
end sub

sub onKindsExit()
    if m.kinds.exitRequested = "back" then m.top.exitRequested = true else m.subs.active = true
end sub

sub onSub()
    choice = m.subs.selection
    if choice = "season"
        season = seasonNow()
        if msSeasonPicked(m.listCard, m.query, season)
            ' Its lit pill toggles it off, back to the whole library.
            m.query = ""
            m.listCard = invalid
            m.sub = "library"
            drawSubs()
            showLibrary()
        else if season <> invalid
            openCard(msCard({kind: "collection", title: season.label, key: "collection:" + season.id, ratingKey: season.id}))
        end if
    else if choice = "library"
        ' Library keeps a search or a pick; For You and Browse clear them.
        m.sub = choice
        drawSubs()
        showSub()
    else
        m.sub = choice
        m.query = ""
        m.listCard = invalid
        drawSubs()
        showSub()
    end if
end sub

' The Plex prompt's buttons on For You.
sub onPromptAction(id as string)
    if id = "action:signin"
        ' A sign-in of this profile's own, so the shared one stays as it is.
        m.store = msStoreOwnAccount({pendingOwn: true})
        showSettings()
        onSetting("signin")
    else
        msDismissPlexPrompt()
        drawRows()
        focusContent()
    end if
end sub

sub onSubsExit()
    if m.subs.exitRequested <> "down"
        m.kinds.active = true
    else if m.sub = "library"
        focusHeader()
    else
        focusContent()
    end if
end sub

sub askText(title as string, value as string, callback as string)
    m.dialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    m.dialog.title = title
    m.dialog.textEditBox.voiceEnabled = true
    m.dialog.text = value
    m.dialog.buttons = ["OK", "Cancel"]
    m.dialog.observeField("buttonSelected", callback)
    m.top.getScene().dialog = m.dialog
end sub

function takeText() as string
    text = ""
    if m.dialog.buttonSelected = 0 then text = m.dialog.text.trim()
    m.dialog.close = true
    return text
end function

sub onSearchText()
    text = takeText()
    if text = ""
        focusContent()
        return
    end if
    ' A studio's or network's own name opens it, as a pick.
    brand = invalid
    if requestsOn() then brand = msBrandNamed(text, m.kind)
    if brand <> invalid
        openCard(brand)
        return
    end if
    m.query = text
    m.listCard = invalid
    m.sub = "library"
    drawSubs()
    showLibrary()
end sub

' ---- One title ----

sub onRowSelected()
    picked = m.rows.rowItemSelected
    card = m.shownRows[picked[0]][picked[1]]
    if card.kind = "action"
        onPromptAction(card.key)
        return
    end if
    openCard(card)
end sub

sub onGridSelected()
    openCard(m.shownGrid[m.grid.itemSelected])
end sub

sub openCard(card as object)
    if card.kind = "brand" or card.kind = "collection"
        m.listCard = card
        m.sub = "library"
        m.query = card.title
        m.shownGrid = []
        drawSubs()
        m.rows.visible = false
        m.grid.visible = true
        m.grid.content = CreateObject("roSGNode", "ContentNode")
        m.status.text = "Loading..."
        if card.kind = "brand"
            runTask("list", {op: "brand", kind: m.kind, id: card.ratingKey.toInt()})
        else
            runTask("list", {op: "collection", kind: m.kind, id: card.ratingKey})
        end if
        focusContent()
        return
    end if
    openTitle(card)
end sub

' The title page's badges, as on the other AerioTV apps: where it plays from, then how a request
' stands, each in its hue at a fifth behind lighter text of the same hue.
sub drawBadges(badges as object, rowId = "pageBadges" as string)
    row = m.top.findNode(rowId)
    while row.getChildCount() > 0
        row.removeChildIndex(0)
    end while
    for each text in badges
        tone = msDetailBadge(text)
        pill = row.createChild("Group")
        label = CreateObject("roSGNode", "Label")
        font = CreateObject("roSGNode", "Font")
        font.uri = "font:BoldSystemFontFile"
        font.size = 20
        label.font = font
        label.text = text
        label.color = tone.ink
        label.height = 36
        label.vertAlign = "center"
        width = label.localBoundingRect().width + 32
        fill = pill.createChild("AerioSurface")
        fill.width = width
        fill.height = 36
        fill.radius = 12
        fill.color = tone.fill
        label.translation = [16, 0]
        pill.appendChild(label)
    end for
end sub

sub setActions(actions as object)
    m.actionList = actions
    content = CreateObject("roSGNode", "ContentNode")
    for each action in actions
        content.createChild("ContentNode").title = action.label
    end for
    m.actions.content = content
end sub

sub onAction()
    if m.view = "settings" then onSetting(m.actionList[m.actions.itemSelected].id)
end sub

' The playlist's own To Watch entries carry a title and an id, nothing else.
function savedShape(card as object) as object
    return {kind: card.kind, title: card.title, year: card.year, tmdbId: "", playlistId: card.playlistId}
end function

sub toggleWatchlist(card as object)
    m.store = msStoreRead()
    saved = msWatchIndex(m.saved, savedShape(card))
    plexKey = msText(card.plexWatch)
    removing = onWatchlist(card)
    if removing
        card.plexWatch = ""
        card.delete("embyFav")
        if saved >= 0
            m.top.watchlistRemoved = m.saved[saved]
            m.saved.delete(saved)
        end if
        if msWatchIndex(m.store.watchlist, card) >= 0 then m.store = msStoreWrite({watchlist: msWatchToggle(m.store.watchlist, card)})
    else
        m.store = msStoreWrite({watchlist: msWatchToggle(m.store.watchlist, card)})
    end if
    ' The Plex watchlist follows, when this profile is signed in to Plex.
    if m.store.plexToken <> "" then runTask("plexWatch", {op: "plexWatch", on: not removing, key: plexKey, kind: card.kind, title: card.title, year: card.year, tmdbId: card.tmdbId})
    ' So do Emby's and Jellyfin's favorites, their own lists of what to watch.
    if msHasOther(m.store) then runTask("embyWatch", {op: "embyWatch", on: not removing, key: msText(card.embyKey), jellyfinKey: msText(card.jellyfinKey), kind: card.kind, title: card.title, year: card.year, tmdbId: card.tmdbId})
    m.homeRows = {}
    if m.view = "title" then drawTitleButtons()
end sub

function onWatchlist(card as object) as boolean
    return msWatchIndex(m.store.watchlist, card) >= 0 or msWatchIndex(m.saved, savedShape(card)) >= 0 or msText(card.plexWatch) <> "" or msTrue(card.embyFav)
end function

' The * key on a card: its options, per shelf as the other AerioTV apps' long press.
sub openCardOptions()
    card = invalid
    shelf = "Library"
    if m.view <> "browse" then return
    if m.sub = "library" and m.grid.hasFocus() and m.shownGrid <> invalid
        card = m.shownGrid[m.grid.itemFocused]
        if hiddenShown() then shelf = "Hidden"
    else if m.sub = "foryou" and m.rows.hasFocus() and m.shownRows <> invalid
        at = m.rows.rowItemFocused
        if at <> invalid and at.count() = 2 and at[0] < m.shownRows.count()
            card = m.shownRows[at[0]][at[1]]
            shelf = m.shownTitles[at[0]]
        end if
    end if
    if card = invalid or card.kind = "action" or card.kind = "brand" or card.kind = "collection" then return
    m.store = msStoreRead()
    watch = "Add to Watchlist"
    if onWatchlist(card) then watch = "Remove from Watchlist"
    items = [{label: "Details", id: "details", card: card}]
    if shelf = "Continue Watching"
        ' As on the other AerioTV apps: play or resume, start over, Watchlist, then remove.
        going = msNumber(card.progress) > 0
        if msText(card.playKey) <> ""
            server = msKeyLabel(card.playKey)
            if going then items.push({label: "Resume from " + server, id: "playPlex", card: card}) else items.push({label: "Play from " + server, id: "playPlex", card: card})
            if going then items.push({label: "Play from Beginning on " + server, id: "restartPlex", card: card})
        else if msText(card.playlistId) <> ""
            if going then items.push({label: "Resume from Playlist", id: "playPlaylist", card: card}) else items.push({label: "Play from Playlist", id: "playPlaylist", card: card})
            if going then items.push({label: "Play from Beginning in Playlist", id: "restartPlaylist", card: card})
        end if
        items.push({label: watch, id: "watchlist", card: card})
        if msText(card.playKey) <> ""
            items.push({label: "Remove from Continue Watching", id: "removeContinue", card: card})
        else if msText(card.vodKey) <> ""
            items.push({label: "Remove from Continue Watching", id: "clearProgress", card: card})
        end if
    else if shelf = "Watchlist"
        items.push({label: "Hide", id: "hide", card: card})
        items.push({label: "Remove from Watchlist", id: "watchlist", card: card})
    else if shelf = "Hidden"
        items.push({label: "Unhide", id: "hide", card: card})
    else if shelf <> "New in Your Library"
        items.push({label: watch, id: "watchlist", card: card})
        items.push({label: "Hide", id: "hide", card: card})
    end if
    openPicker("options", card.title, items, 0)
end sub

sub dismissReady(card as object)
    m.store = msStoreWrite({board: msReadyDismiss(msStoreRead().board, card)})
    m.homeRows = {}
end sub

' ---- Setup ----

' Setup, in the other AerioTV apps' sections: Plex, Server, Request server, Profiles, Libraries.
sub showSettings()
    m.view = "settings"
    stopEmbyCode()
    m.store = msStoreRead()
    hideTitlePage()
    m.page.visible = true
    m.pagePoster.uri = ""
    m.pageTitle.text = "Media Server Integration"
    m.pageMeta.text = ""
    drawBadges([])
    m.pageNote.text = ""
    signedIn = m.store.plexToken <> ""
    others = msOthersOn(m.store)
    lines = ["Plex"]
    if signedIn then lines.push("Signed in as " + m.store.plexUser) else lines.push("Browse and play your Plex libraries in AerioTV.")
    if signedIn
        ' With all three servers set up the page has no room for the heading.
        if others.count() < 2 then lines.append(["", "Server"])
        if m.store.serverName <> ""
            route = msText(m.store.serverRoute)
            if route <> "" then lines.push(m.store.serverName + " · " + route) else lines.push(m.store.serverName)
            if route = "Plex Relay" then lines.push("Away from home, Plex sends video through its relay, which is slower.")
        else
            lines.push("No server chosen")
        end if
    end if
    for each kind in msOtherKinds()
        lines.append(embySettingLines(m.store, kind))
    end for
    lines.push("")
    lines.push("Request server")
    via = msSeerrPasswordKind(m.store)
    if msText(m.store.seerrUrl) <> ""
        lines.push(m.store.seerrUrl + " · " + msSeerrState(m.store))
    else if msSeerrAsksKind(m.store)
        lines.push("Find and request movies and shows. Signs in with the account it uses; asks for an Emby or Jellyfin password once and never keeps it.")
    else if via <> ""
        lines.push("Find and request movies and shows. Signs in with your " + via + " account; asks for its password once and never keeps it.")
    else
        lines.push("Find and request movies and shows. Signs in with your Plex account.")
    end if
    m.pageText.text = lines.join(chr(10))
    actions = []
    if not signedIn
        actions.push({label: "Sign In to Plex", id: "signin"})
    else
        actions.push({label: plexActionLabel(m.store, "Sign Out"), id: "signout"})
        if m.store.serverName <> "" then actions.push({label: plexActionLabel(m.store, "Reconnect"), id: "servers"})
        label = "Change Server"
        if m.store.serverName = "" then label = "Choose Server"
        actions.push({label: plexActionLabel(m.store, label), id: "chooseServer"})
    end if
    for each kind in msOtherKinds()
        actions.append(embySettingActions(m.store, kind))
    end for
    if signedIn or via <> ""
        if via <> "" and msText(m.store.seerrUrl) <> "" and msText(m.store.seerrCookie) = "" then actions.push({label: "Sign In with " + via, id: "seerr" + via})
        actions.push({label: "Request Server Address", id: "address"})
        homeAddress = msText(m.store.seerrLocal)
        if homeAddress = "" then homeAddress = "Not set"
        actions.push({label: "Home Network Address (Optional): " + homeAddress, id: "localAddress"})
        if msHasSeerr(m.store) then actions.push({label: "Disconnect Request Server", id: "disconnect"})
    end if
    if msHasSeerr(m.store) then actions.push({label: "Notify Me When Ready: " + msOnOff(msTrue(m.store.notify)), id: "notify"})
    ' Profiles: only where this Roku has profiles.
    if msOwnSection() <> ""
        separate = msSeparateAccounts()
        actions.push({label: msSeparateLabel(m.store, separate), id: "separate"})
        if separate and signedIn then actions.push({label: "Apply to All Profiles", id: "applyAll"})
    end if
    ' Libraries: one switch each, once Plex has listed them.
    if msHasPlex(m.store)
        if m.settingSections = invalid
            runTask("sections", {op: "plexSections"})
        else
            off = msKeySet(msArray(m.store.disabledLibraries))
            for each section in m.settingSections
                actions.push({label: section.title + ": " + msOnOff(off[section.id] = invalid), id: "library", section: section.id})
            end for
        end if
        actions.push({label: "Update Plex from playlist playback: " + msOnOff(m.store.playlistWatch <> false), id: "playlistWatch"})
    end if
    for each kind in others
        actions.append(embyLibraryActions(m.store, kind))
    end for
    if others.count() > 0 and not msHasPlex(m.store) then actions.push({label: "Update " + others.join(" and ") + " from playlist playback: " + msOnOff(m.store.playlistWatch <> false), id: "playlistWatch"})
    if msConfigured() then actions.push({label: "Browse Libraries", id: "browse"})
    at = 0
    if m.actionList <> invalid and m.view = "settings" then at = m.actions.itemFocused
    setActions(actions)
    if at > 0 and at < actions.count() then m.actions.jumpToItem = at
    m.actions.setFocus(true)
end sub

sub onSetting(id as string)
    action = m.actionList[m.actions.itemSelected]
    if onEmbySetting(id, action) then return
    if id = "signin"
        stopEmbyCode()
        m.pageNote.text = "Contacting Plex..."
        runTask("pin", {op: "pinCreate"})
    else if id = "servers"
        m.pageNote.text = "Connecting..."
        runTask("servers", {op: "plexServers", wanted: m.store.serverId})
    else if id = "chooseServer"
        m.pageNote.text = "Asking Plex for your servers..."
        runTask("serverList", {op: "plexServerList"})
    else if id = "address"
        askText("Request server address", m.store.seerrUrl, "onAddressText")
    else if id = "localAddress"
        askText("Home network address, such as http://192.168.1.10:5055. Leave empty to clear.", msText(m.store.seerrLocal), "onLocalAddressText")
    else if id = "disconnect"
        msStoreWrite(msNoSeerr())
        m.homeRows = {}
        showSettings()
    else if id = "signout"
        msStoreWrite(msSignOutChanges(msStoreRead(), "Plex", 0))
        m.homeRows = {}
        m.libraries = {}
        m.settingSections = invalid
        showSettings()
    else if id = "notify"
        msStoreWrite({notify: not m.store.notify})
        showSettings()
    else if id = "playlistWatch"
        msStoreWrite({playlistWatch: m.store.playlistWatch = false})
        showSettings()
    else if id = "separate"
        msSetSeparateAccounts(not msSeparateAccounts())
        showSettings()
    else if id = "applyAll"
        msApplyToAllProfiles()
        m.pageNote.text = "Every profile now uses this Plex sign-in."
        showSettings()
        m.pageNote.text = "Every profile now uses this Plex sign-in."
    else if id = "library"
        m.store = msStoreWrite({disabledLibraries: msToggleName(msArray(m.store.disabledLibraries), action.section)})
        ' The rows and grids came from the old set of libraries.
        m.homeRows = {}
        m.libraries = {}
        m.plexIndex = {}
        showSettings()
    else if id = "browse"
        m.sub = "foryou"
        showBrowse()
    end if
end sub

sub onServerList(result as object)
    m.pageNote.text = ""
    if not result.ok or result.servers.count() = 0
        m.pageNote.text = "No Plex servers found on this account."
        if not result.ok then m.pageNote.text = result.message
        return
    end if
    items = []
    at = 0
    for each server in result.servers
        whose = "Shared with you"
        if msTrue(server.owned) then whose = "Your server"
        if server.id = m.store.serverId then at = items.count()
        items.push({label: server.name + "  ·  " + whose, id: server.id})
    end for
    title = "Choose Server"
    if m.store.serverName <> "" then title = "Change Server"
    openPicker("server", title, items, at)
end sub

sub onServerPicked(item as object)
    m.pageNote.text = "Connecting..."
    m.homeRows = {}
    m.libraries = {}
    m.plexIndex = {}
    m.settingSections = invalid
    runTask("servers", {op: "plexServers", wanted: item.id, only: true})
end sub

' The request server's address at home, tried first while it answers, as on Android TV.
sub onLocalAddressText()
    text = takeText()
    m.actions.setFocus(true)
    address = msSeerrAddress(text)
    if text.trim() <> "" and address = ""
        m.pageNote.text = "That is not a web address. Try one like http://192.168.1.10:5055."
        return
    end if
    m.store = msStoreWrite({seerrLocal: address})
    showSettings()
end sub

sub onAddressText()
    text = takeText()
    m.actions.setFocus(true)
    if text = "" then return
    ' With several servers the request server is asked first which one's account it uses.
    via = msSeerrPasswordKind(m.store)
    if via <> "" and not msSeerrAsksKind(m.store)
        askSeerrPassword(text, via)
        return
    end if
    m.pageNote.text = "Connecting..."
    runTask("seerr", {op: "seerrSignIn", address: text})
end sub

sub onPin(result as object)
    if result.op = "pinCreate"
        if not result.ok
            m.pageNote.text = result.message
            return
        end if
        m.pin = result.pin
        m.pinTries = 0
        m.pageNote.text = "Go to plex.tv/link and enter " + m.pin.code
        m.pinClock.control = "start"
    else if result.ok
        m.pinClock.control = "stop"
        m.pageNote.text = "Connecting..."
        runTask("servers", {op: "plexServers"})
    end if
end sub

sub onPinTick()
    if onEmbyCodeTick() then return
    m.pinTries++
    if m.view <> "settings" or m.pinTries > 200
        m.pinClock.control = "stop"
        return
    end if
    if m.tasks.pin <> invalid and m.tasks.pin.state = "run" then return
    runTask("pin", {op: "pinCheck", pin: m.pin})
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not m.top.active or not press then return false
    if m.player.visible then return true
    if key = "back"
        if closeCategoryPicker() then return true
        if m.view = "browse" and m.sub = "library" and (m.genres.hasFocus() or m.libBar.active)
            m.libBar.active = false
            m.subs.active = true
            return true
        end if
        if m.view = "title"
            closeTitle()
        else if m.view = "settings"
            if leaveJellyfinCode() then return true
            stopEmbyCode()
            msDropUnfinishedSignIn()
            m.store = msStoreRead()
            if msConfigured() and m.top.config.open <> "settings" and hubKind(msText(m.top.config.open)) = "" then showBrowse() else m.top.exitRequested = true
        else if not m.subs.active and not m.kinds.active
            m.subs.active = true
        else
            m.top.exitRequested = true
        end if
        return true
    end if
    if key = "options" and m.view = "browse" and not m.categoryPicker.visible and (m.rows.hasFocus() or m.grid.hasFocus())
        openCardOptions()
        return true
    end if
    if libraryKey(key) then return true
    if titleKey(key) then return true
    if key = "up" and m.view = "browse" and (m.rows.hasFocus() or m.grid.hasFocus())
        m.subs.active = true
        return true
    end if
    return false
end function
