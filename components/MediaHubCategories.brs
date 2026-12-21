' The Library header, laid out as on the other AerioTV apps: the title and count, then Search,
' Sort, Filter and Browse by, then the playlist's groups as pills. Roku has no text field to type
' into in place, so Search opens the keyboard, and the menus open over the screen as lists.

function categoriesOffered() as boolean
    return m.sub = "library" and m.top.config.xtream <> true and msText(m.top.config.apiKey) <> ""
end function

function categoryNow() as string
    if m.categoryFor = invalid then m.categoryFor = {}
    return msText(m.categoryFor[m.kind])
end function

function sortNow() as string
    return msSortId(msMap(m.store.libSort)[m.kind])
end function

function hiddenGroups() as object
    return msArray(msMap(m.store.hiddenGroups)[m.kind])
end function

' Searching, or narrowed to a group or a Browse by pick.
function libraryNarrowed() as boolean
    return m.query <> "" or m.listCard <> invalid or categoryNow() <> "" or hiddenShown()
end function

sub initLibraryHeader()
    m.libHeader = m.top.findNode("libHeader")
    m.libTitle = m.top.findNode("libTitle")
    m.libCount = m.top.findNode("libCount")
    m.libBar = m.top.findNode("libBar")
    m.genres = m.top.findNode("genres")
    m.categoryPicker = m.top.findNode("categoryPicker")
    m.categoryList = m.top.findNode("categoryList")
    m.pickerTitle = m.top.findNode("pickerTitle")
    m.libBar.observeField("selection", "onLibBar")
    m.libBar.observeField("exitRequested", "onLibBarExit")
    m.genres.observeField("rowItemSelected", "onGenrePicked")
    m.categoryList.observeField("itemSelected", "onPickerPicked")
    m.categoryNames = {}
    m.plexIndex = {}
    m.rail = m.top.findNode("rail")
    ' Small letters, the focused one bold, in the shared pill list.
    for each style in [{field: "font", uri: "font:SystemFontFile"}, {field: "focusedFont", uri: "font:BoldSystemFontFile"}]
        railFont = CreateObject("roSGNode", "Font")
        railFont.uri = style.uri
        railFont.size = 20
        m.rail[style.field] = railFont
    end for
    content = CreateObject("roSGNode", "ContentNode")
    for each letter in msRailLetters()
        content.createChild("ContentNode").title = letter
    end for
    m.rail.content = content
    m.rail.observeField("itemSelected", "onRailPicked")
end sub

' The header shows only over Library; the status line and TMDB's credit move out of its way.
sub drawLibraryHeader()
    shown = m.view = "browse" and m.sub = "library"
    m.libHeader.visible = shown
    if not shown
        m.status.translation = [96, 150]
        m.credit.translation = [0, 0]
        return
    end if
    m.status.translation = [96, 560]
    pickName = ""
    if m.listCard <> invalid then pickName = m.listCard.title
    m.libTitle.text = msLibraryHeading(m.kind, m.query, pickName)
    width = m.libTitle.localBoundingRect().width
    m.libCount.translation = [96 + width + 14, 146]
    count = 0
    if m.shownGrid <> invalid then count = m.shownGrid.count()
    more = false
    shelf = invalid
    if m.query = "" and m.listCard = invalid
        shelf = m.libraries[m.kind]
        more = shelf = invalid or not shelf.done or shelf.partial
    end if
    m.libCount.text = ""
    if count > 0 then m.libCount.text = msLibraryCount(count, more)
    ' What a source could not do is said beside the count.
    note = msText(m.jumpNote)
    if note = "" and shelf <> invalid then note = msText(shelf.note)
    if m.query = "" and m.listCard = invalid and not hiddenShown() and count > 0 and note <> "" then m.libCount.text = m.libCount.text + "   ·   " + note
    ' A search that found a person says so beside the count.
    if m.query <> "" and m.listCard = invalid and msText(m.searchNote) <> "" then m.libCount.text = m.libCount.text + "   ·   " + m.searchNote
    drawLibBar()
    ' The count and any note stop short of the buttons.
    room = m.libBar.translation[0] - m.libCount.translation[0] - 24
    if room < 100 then room = 100
    m.libCount.width = room
    drawGenres()
    m.rail.visible = msRailShown(sortNow(), m.query, libraryNarrowed() or m.listCard <> invalid) and m.shownGrid <> invalid and m.shownGrid.count() > 0
    m.credit.translation = [0, 62]
end sub

sub drawLibBar()
    items = [{id: "search", label: "Search", enabled: true}]
    if m.query <> "" and m.listCard = invalid then items.push({id: "clear", label: "Clear  ×", enabled: true})
    items.push({id: "sort", label: "Sort", enabled: true})
    if categoriesOffered() or hiddenTitles().count() > 0 then items.push({id: "filter", label: "Filter", enabled: true})
    items.push({id: "browseby", label: "Browse by", enabled: true})
    if m.listCard <> invalid
        label = m.listCard.title
        if len(label) > 11 then label = left(label, 10) + "…"
        items.push({id: "pick", label: label + "  ×", enabled: true})
    end if
    ' Right-aligned, so a long title keeps the room on the left.
    m.libBar.translation = [1824 - items.count() * 208 + 12, 149]
    m.libTitle.width = 0
    if m.libBar.items = invalid or FormatJson(m.libBar.items) <> FormatJson(items) then m.libBar.items = items
    ' Filter is lit while any group is hidden.
    selected = ""
    if hiddenGroups().count() > 0 then selected = "filter"
    m.libBar.selected = selected
end sub

' All, then the playlist's groups that are not hidden; hidden while searching or on a pick.
sub drawGenres()
    plain = m.sub = "library" and m.query = "" and m.listCard = invalid
    offered = categoriesOffered() and plain
    names = []
    if offered
        names = m.categoryNames[m.kind]
        if names = invalid
            names = []
            askForCategories()
        end if
    end if
    pills = msGenrePills(names, hiddenGroups())
    ' The Hidden pill, last, while Filter's Hidden row is checked and titles are hidden.
    if plain and hiddenPillOn() then pills.push("Hidden")
    now = categoryNow()
    if hiddenShown() then now = "Hidden"
    ' While searching, the row holds the provider pills instead.
    m.pillMode = "genres"
    if m.sub = "library" and m.query <> "" and m.listCard = invalid and m.providers <> invalid
        pills = msProviderPills(m.providers.list)
        m.pillMode = "providers"
        now = providerName()
        plain = pills.count() > 0
    end if
    m.genres.visible = plain and pills.count() > 1
    if not m.genres.visible then return
    key = m.pillMode + "|" + m.kind + "|" + now + "|" + pills.join("|")
    if m.genresDrawn = key then return
    m.genresDrawn = key
    content = CreateObject("roSGNode", "ContentNode")
    row = content.createChild("ContentNode")
    picked = 0
    for i = 0 to pills.count() - 1
        node = row.createChild("ContentNode")
        node.title = pills[i]
        on = (i = 0 and now = "") or (i > 0 and pills[i] = now)
        node.addFields({picked: on})
        if on then picked = i
    end for
    m.genres.content = content
    m.genres.jumpToRowItem = [0, picked]
    m.genrePills = pills
end sub

sub askForCategories()
    if m.categoryNames[m.kind] <> invalid then return
    running = m.tasks.cats
    if running <> invalid and running.state = "run" and running.request.kind = m.kind then return
    runTask("cats", {op: "categories", kind: m.kind})
end sub

sub onCategories(result as object)
    if result.ok then m.categoryNames[result.kind] = result.names else m.categoryNames[result.kind] = []
    if result.kind <> m.kind then return
    drawLibraryHeader()
    if m.pendingPicker = "filter" then openFilter()
end sub

sub onGenrePicked()
    picked = m.genres.rowItemSelected
    if m.genrePills = invalid or picked = invalid or picked[1] >= m.genrePills.count() then return
    name = ""
    if picked[1] > 0 then name = m.genrePills[picked[1]]
    if m.hiddenView = invalid then m.hiddenView = {}
    if m.pillMode = "providers"
        pickProvider(picked[1])
        return
    end if
    if name = "Hidden" and picked[1] = m.genrePills.count() - 1 and hiddenPillOn()
        ' Hidden lists the hidden titles; pressed again, back to the library.
        m.hiddenView[m.kind] = not hiddenShown()
        m.genresDrawn = ""
        drawGrid(currentGridSource())
        m.genres.setFocus(true)
        return
    end if
    if hiddenShown()
        m.hiddenView[m.kind] = false
        m.genresDrawn = ""
        if name = categoryNow() then drawGrid(currentGridSource())
    else if name = categoryNow()
        ' The pill already picked clears it.
        name = ""
    end if
    pickCategory(name)
    m.genres.setFocus(true)
end sub

sub pickCategory(name as string)
    if name = categoryNow() then return
    m.categoryFor[m.kind] = name
    ' The cached library belongs to the old pick.
    m.libraries.delete(m.kind)
    m.shelfAge.delete(m.kind)
    if name <> "" then askForPlexIndex()
    showLibrary()
end sub

' The media servers' titles stay linked inside a group: their index is read once per tab.
sub askForPlexIndex()
    if not msHasServer(m.store) or m.plexIndex[m.kind] <> invalid then return
    runTask("pidx", {op: "plexIndex", kind: m.kind})
end sub

sub onPlexIndex(result as object)
    if not result.ok then return
    m.plexIndex[result.kind] = {plex: result.index, emby: result.embyIndex, jellyfin: result.jellyfinIndex}
    shelf = m.libraries[result.kind]
    if result.kind = m.kind and m.sub = "library" and shelf <> invalid and categoryNow() <> ""
        if linkCopies(shelf.all, m.plexIndex[result.kind]) > 0 then drawGrid(shelf.all)
    end if
end sub

' Links playlist titles to their copies on each server; returns how many were.
function linkCopies(cards as object, index as object) as integer
    linked = 0
    if index.plex <> invalid then linked += msPlexLink(cards, index.plex)
    if index.emby <> invalid then linked += msPlexLink(cards, index.emby, "embyKey")
    if index.jellyfin <> invalid then linked += msPlexLink(cards, index.jellyfin, "jellyfinKey")
    return linked
end function

' ---- The header's buttons ----

sub onLibBar()
    choice = m.libBar.selection
    if choice = "search"
        label = "Search movies"
        if m.kind = "series" then label = "Search TV shows"
        askText(label, "", "onSearchText")
    else if choice = "clear" or choice = "pick"
        m.query = ""
        m.listCard = invalid
        drawSubs()
        showLibrary()
        m.libBar.active = true
    else if choice = "sort"
        openSort()
    else if choice = "filter"
        openFilter()
    else if choice = "browseby"
        openBrowseBy()
    end if
end sub

sub onLibBarExit()
    reason = m.libBar.exitRequested
    if reason = "down"
        if m.genres.visible and m.genres.content <> invalid
            m.genres.setFocus(true)
        else
            focusGrid()
        end if
    else
        m.subs.active = true
    end if
end sub

sub focusHeader()
    m.kinds.active = false
    m.subs.active = false
    m.libBar.active = true
end sub

sub focusGrid()
    if m.grid.content <> invalid and m.grid.content.getChildCount() > 0
        m.kinds.active = false
        m.subs.active = false
        m.grid.setFocus(true)
    else
        focusHeader()
    end if
end sub

' Up and down between the header's rows and the grid.
function libraryKey(key as string) as boolean
    if m.view <> "browse" or m.sub <> "library" then return false
    if m.genres.hasFocus()
        if key = "up" then focusHeader()
        if key = "down" then focusGrid()
        return key = "up" or key = "down"
    end if
    if key = "up" and m.grid.hasFocus()
        ' The first row shown is not the library's first while more is read above it.
        if m.query = "" and m.listCard = invalid and not hiddenShown() and moreAbove(m.libraries[m.kind])
            if m.tasks.list = invalid or m.tasks.list.state <> "run" then loadMore(true)
            return true
        end if
        if m.genres.visible and m.genres.content <> invalid then m.genres.setFocus(true) else focusHeader()
        return true
    end if
    ' Right off the grid's last column reaches the rail; left goes back.
    if key = "right" and m.grid.hasFocus() and m.rail.visible
        m.rail.setFocus(true)
        return true
    end if
    if m.rail.hasFocus()
        if key = "left" then focusGrid()
        if key = "up" and m.rail.itemFocused = 0 then focusHeader()
        return key = "left" or key = "up"
    end if
    return false
end function

' ---- Menus over the screen ----

sub openPicker(mode as string, title as string, items as object, focusAt as integer)
    m.pickerMode = mode
    m.pickerItems = items
    m.pendingPicker = ""
    m.pickerTitle.text = title
    if not m.categoryPicker.visible
        m.pickerFrom = "header"
        if m.grid.hasFocus() then m.pickerFrom = "grid"
        if m.rows.hasFocus() then m.pickerFrom = "rows"
    end if
    content = CreateObject("roSGNode", "ContentNode")
    for each item in items
        content.createChild("ContentNode").title = item.label
    end for
    m.categoryList.content = content
    if focusAt < 0 or focusAt >= items.count() then focusAt = 0
    m.categoryList.jumpToItem = focusAt
    m.categoryPicker.visible = true
    m.subs.active = false
    m.libBar.active = false
    if m.buttons <> invalid then m.buttons.active = false
    m.categoryList.setFocus(true)
end sub

function checked(on as boolean, label as string) as string
    if on then return "✓  " + label
    return "     " + label
end function

sub openSort()
    items = []
    at = 0
    for each option in msSortOptions()
        if option.id = sortNow() then at = items.count()
        items.push({label: checked(option.id = sortNow(), option.label), id: option.id})
    end for
    openPicker("sort", "Sort", items, at)
end sub

sub openFilter()
    names = []
    if categoriesOffered()
        names = m.categoryNames[m.kind]
        if names = invalid
            m.pendingPicker = "filter"
            askForCategories()
            return
        end if
    end if
    if names.count() = 0 and hiddenTitles().count() = 0
        m.status.text = "This playlist has no groups."
        return
    end if
    at = 0
    if m.categoryPicker.visible and m.pickerMode = "filter" then at = m.categoryList.itemFocused
    hidden = msKeySet(hiddenGroups())
    items = [{label: "Show All Groups", id: ""}]
    if hiddenTitles().count() > 0 then items.push({label: checked(msTrue(msMap(m.store.hiddenPill)[m.kind]), "Hidden"), id: "", hiddenRow: true})
    for each name in names
        items.push({label: checked(hidden[name] = invalid, name), id: name})
    end for
    openPicker("filter", "Filter", items, at)
end sub

sub openBrowseBy()
    items = []
    at = 0
    for each entry in msBrowseByItems(m.kind, CreateObject("roDateTime").getMonth(), requestsOn())
        on = m.listCard <> invalid and m.listCard.key = entry.card.key
        if on then at = items.count()
        items.push({label: checked(on, entry.label), card: entry.card})
    end for
    items.push({label: "Clear, show the whole library", id: "clear"})
    openPicker("browseby", "Browse by", items, at)
end sub

sub onPickerPicked()
    item = m.pickerItems[m.categoryList.itemSelected]
    if item = invalid then return
    if hubKind(m.pickerMode) <> ""
        ' The search for servers is still running; the line only says so.
        if item.id = "looking" then return
        mode = m.pickerMode
        closeCategoryPicker()
        onEmbyPicked(mode, item)
    else if m.pickerMode = "sort"
        closeCategoryPicker()
        m.store = msStoreWrite({libSort: mapWith(m.store.libSort, m.kind, item.id)})
        if m.query = "" and m.listCard = invalid then showLibrary() else drawGrid(m.listCards)
    else if m.pickerMode = "filter"
        if msTrue(item.hiddenRow)
            on = not msTrue(msMap(m.store.hiddenPill)[m.kind])
            m.store = msStoreWrite({hiddenPill: mapWith(m.store.hiddenPill, m.kind, on)})
            if not on and hiddenShown()
                m.hiddenView[m.kind] = false
                drawGrid(currentGridSource())
            end if
            openFilter()
            drawLibraryHeader()
            return
        end if
        if item.id = ""
            hidden = []
        else
            hidden = msToggleName(hiddenGroups(), item.id)
        end if
        m.store = msStoreWrite({hiddenGroups: mapWith(m.store.hiddenGroups, m.kind, hidden)})
        ' Hiding the group that is picked goes back to All.
        if msKeySet(hidden)[categoryNow()] <> invalid then pickCategory("")
        openFilter()
        drawLibraryHeader()
    else if m.pickerMode = "browseby"
        closeCategoryPicker()
        if item.card = invalid or (m.listCard <> invalid and m.listCard.key = item.card.key)
            m.query = ""
            m.listCard = invalid
            drawSubs()
            showLibrary()
        else
            openCard(item.card)
        end if
    else if m.pickerMode = "options"
        closeCategoryPicker()
        onCardOption(item)
    else if m.pickerMode = "server"
        closeCategoryPicker()
        onServerPicked(item)
    else if m.pickerMode = "more" or m.pickerMode = "episode"
        closeCategoryPicker()
        onTitleMore(item)
    end if
end sub

function mapWith(map as dynamic, key as string, value as dynamic) as object
    out = {}
    out.append(msMap(map))
    out[key] = value
    return out
end function

function closeCategoryPicker() as boolean
    if m.categoryPicker = invalid or not m.categoryPicker.visible then return false
    m.categoryPicker.visible = false
    m.pickerMode = ""
    if m.view = "title"
        focusStop(m.stopAt)
    else if m.view <> "browse"
        m.actions.setFocus(true)
    else if m.pickerFrom = "grid" and m.sub = "library"
        focusGrid()
    else if m.pickerFrom = "header" and m.sub = "library"
        focusHeader()
    else
        focusContent()
    end if
    return true
end function

' A card's options, picked from its menu.
sub onCardOption(item as object)
    card = item.card
    if card = invalid then return
    if item.id = "details" and m.view = "title"
        openTitle(card, true)
    else if item.id = "details"
        openCard(card)
    else if item.id = "watchlist"
        toggleWatchlist(card)
        if m.sub = "foryou" then askForHome()
    else if item.id = "hide"
        m.store = msStoreWrite({hiddenTitles: mapWith(m.store.hiddenTitles, card.kind, msHiddenToggle(hiddenTitles(card.kind), card))})
        if hiddenTitles().count() = 0 and hiddenShown() then m.hiddenView[m.kind] = false
        if m.sub = "foryou" then drawRows() else drawGrid(currentGridSource())
    else if item.id = "removeContinue"
        runTask("mark", msMarkRequest("removeContinue", msCardKeys(card), msText(card.embyKey), msText(card.jellyfinKey)))
    else if item.id = "clearProgress"
        ' A playlist title's place is this Roku's own: the scene clears it, and the shelf drops it now.
        if m.clearedProgress = invalid then m.clearedProgress = {}
        m.clearedProgress[card.vodKey] = true
        for each entry in msArray(m.top.config.progress)
            if msText(entry.key) = card.vodKey then m.top.progressCleared = entry
        end for
        m.homeRows = {}
        askForHome()
    else if item.id = "playPlex" or item.id = "restartPlex"
        m.card = card
        start = 0
        if item.id = "playPlex" then start = msNumber(card.playOffset)
        play(card.playKey, start)
    else if item.id = "playPlaylist" or item.id = "restartPlaylist"
        m.kept = {kind: m.kind, scope: m.top.config.scope, sub: m.sub, query: m.query, list: m.listCard}
        m.top.playlistRequested = {kind: card.kind, id: card.playlistId, query: card.title, play: true, restart: item.id = "restartPlaylist"}
    end if
end sub

' ---- Hidden titles ----

function hiddenTitles(kind = "" as string) as object
    if kind = "" then kind = m.kind
    return msArray(msMap(m.store.hiddenTitles)[kind])
end function

' Filter's Hidden row puts a Hidden pill among the groups while titles are hidden.
function hiddenPillOn() as boolean
    return msTrue(msMap(m.store.hiddenPill)[m.kind]) and hiddenTitles().count() > 0
end function

function hiddenShown() as boolean
    if m.hiddenView = invalid then m.hiddenView = {}
    return msTrue(m.hiddenView[m.kind]) and m.sub = "library"
end function

function hiddenCards() as object
    out = []
    for each entry in hiddenTitles()
        values = {}
        values.append(entry)
        card = msCard(values)
        card.badge = msBadge(card)
        out.push(card)
    end for
    return out
end function

' What the grid lists when it is redrawn in place.
function currentGridSource() as object
    if m.query <> "" or m.listCard <> invalid then return msArray(m.listCards)
    shelf = m.libraries[m.kind]
    if shelf = invalid then return []
    return shelf.all
end function

' ---- The A to Z rail ----

sub onRailPicked()
    m.wantLetter = msRailLetters()[m.rail.itemSelected]
    m.jumpNote = ""
    jumpToLetter()
end sub

' Moves the grid to a letter among the titles already read, or opens the library at it.
sub jumpToLetter()
    letter = m.wantLetter
    if letter = invalid or m.shownGrid = invalid then return
    shelf = m.libraries[m.kind]
    if hiddenShown() then shelf = invalid
    below = false
    if shelf <> invalid
        if shelf.landing <> invalid then return
        below = msMergeMore(shelf.merge)
    end if
    at = msLetterSpot(m.shownGrid, letter, moreAbove(shelf), below)
    if at < 0 and shelf <> invalid and not shelf.done
        ' Already on its way.
        task = m.tasks.list
        if task <> invalid and task.state = "run" and task.request.op = "letter" and task.request.letter = letter then return
        m.status.text = "Finding " + letter + "..."
        if letter = "#" and shelf.sort = "titleAsc"
            openTop()
        else
            runTask("list", {op: "letter", kind: m.kind, sort: shelf.sort, letter: letter, known: shelf.known})
        end if
        return
    end if
    endFinding()
    if at < 0 then return
    m.grid.jumpToItem = at
    m.grid.setFocus(true)
end sub

sub endFinding()
    m.wantLetter = invalid
    if left(m.status.text, 8) = "Finding " then m.status.text = ""
end sub

' The library again from its first title.
sub openTop()
    m.libraries.delete(m.kind)
    m.wantContent = true
    showLibrary()
end sub

' The library opened at a letter: the titles from it on, with those before it read as they are
' scrolled to. A source that could not be asked is left out and named beside the count; with none
' left the grid stays where it was.
sub onLetter(result as object)
    if m.wantLetter = invalid or m.query <> "" or m.listCard <> invalid or result.kind <> m.kind or result.sort <> sortNow() then return
    if result.top = true
        openTop()
        return
    end if
    missed = msArray(result.missed)
    if not result.ok
        m.jumpNote = "Could not reach " + m.wantLetter
        if missed.count() > 0 then m.jumpNote = m.jumpNote + ": " + missed[0]
        endFinding()
        drawLibraryHeader()
        return
    end if
    ' A title met on both sides is one title, so the two merges share what they have placed.
    seen = {}
    shelf = {all: [], next: [], prev: [], sort: result.sort, landing: result.letter, top: "", known: result.known, missed: "", done: false}
    if missed.count() > 0 then shelf.missed = missed[0]
    shelf.merge = {seen: seen, sort: result.sort, folded: true, sources: result.next}
    shelf.back = {seen: seen, sort: msOppositeSort(result.sort), folded: true, sources: result.prev}
    m.libraries[m.kind] = shelf
    m.shelfAge[m.kind] = CreateObject("roTimespan")
    growShelf(shelf, false)
end sub

' The title a letter opens on: its first one shown, else, with all of them hidden, the next title.
' "" while none is in yet.
function landingKey(shelf as object, shown as object) as string
    at = msLetterIndex(shown, shelf.landing)
    if at >= 0 then return shown[at].key
    for each card in shelf.next
        if msCardIndex(shown, card.key) >= 0 then return card.key
    end for
    if msMergeMore(shelf.merge) or shown.count() = 0 then return ""
    return shown[shown.count() - 1].key
end function

' ---- Provider pills ----

' The picked provider's name for the pills, or "" for All Providers.
function providerName() as string
    id = msText(m.providerFor[m.kind])
    if id = "" or m.providers = invalid then return ""
    for each provider in msArray(m.providers.list)
        if provider.id = id then return provider.name
    end for
    return ""
end function

' Picks a provider (the first pill is All Providers; the picked one again clears it) and searches again.
sub pickProvider(index as integer)
    id = ""
    if index > 0 and index <= msArray(m.providers.list).count() then id = m.providers.list[index - 1].id
    if id = msText(m.providerFor[m.kind]) then id = ""
    m.providerFor[m.kind] = id
    m.genresDrawn = ""
    showLibrary()
    m.genres.setFocus(true)
end sub
