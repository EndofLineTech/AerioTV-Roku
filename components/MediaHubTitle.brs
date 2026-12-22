' One title, laid out as on the other AerioTV apps: a backdrop hero with the title, the meta line,
' badges, the plot and a row of buttons; then season pills and an episode strip for a series, the
' cast, a facts grid and related titles. Roku pages cannot scroll on their own, so the body moves
' up as focus goes down, one section at a time. Android's long press is the * key here.

sub initTitlePage()
    if m.titlePage <> invalid then return
    for each id in ["titlePage", "titleBody", "heroArt", "heroPoster", "heroTitle", "heroMeta", "heroRating", "heroText", "buttons", "titleNote", "seasonPills", "episodeRow", "castTitle", "castRow", "facts", "relatedTitle", "relatedRow", "titleCredit"]
        m[id] = m.top.findNode(id)
    end for
    m.buttons.observeField("selection", "onButton")
    m.buttons.observeField("exitRequested", "onButtonsExit")
    m.seasonPills.observeField("rowItemSelected", "onSeasonPicked")
    m.episodeRow.observeField("rowItemSelected", "onEpisodePicked")
    m.relatedRow.observeField("rowItemSelected", "onRelatedPicked")
    m.titleStack = []
end sub

sub hideTitlePage()
    initTitlePage()
    m.titlePage.visible = false
    m.buttons.active = false
end sub

' fromTitle: opened from this page's related row, so Back returns to the title before.
sub openTitle(card as object, fromTitle = false as boolean)
    initTitlePage()
    if fromTitle and m.card <> invalid
        m.titleStack.push(m.card)
    else if not fromTitle and m.view <> "title"
        m.titleStack = []
    end if
    m.view = "title"
    m.card = card
    m.title = invalid
    m.titlePage.visible = true
    m.titleBody.translation = [0, 0]
    m.heroArt.uri = ""
    m.heroPoster.visible = false
    m.heroTitle.text = card.title
    drawMeta(card.year, 0, [], card.rating)
    m.heroText.text = card.overview
    drawBadges(msPageBadges(card), "heroBadges")
    m.titleNote.text = ""
    for each id in ["seasonPills", "episodeRow", "castTitle", "castRow", "facts", "relatedTitle", "relatedRow", "titleCredit"]
        m[id].visible = false
    end for
    m.titleStops = ["buttons"]
    m.stopAt = 0
    m.buttons.focusIndex = 0
    m.airNote = ""
    m.buttons.items = [{id: "", label: "Loading...", kind: "normal"}]
    ' Off then on, so the row takes focus back from a section below.
    m.buttons.active = false
    m.buttons.active = true
    ' The task must not edit the card a list is still showing.
    copy = {}
    copy.append(card)
    runTask("title", {op: "title", card: copy, places: playlistPlaces()})
end sub

sub onTitle(result as object)
    if m.view <> "title" then return
    m.title = result
    card = result.card
    m.card = card
    details = result.details
    if details = invalid then details = msEmptyDetails()
    m.details = details
    rating = details.rating
    if rating <= 0 then rating = card.rating
    drawMeta(card.year, details.minutes, details.genres, rating)
    if card.overview <> "" then m.heroText.text = card.overview
    ' The backdrop, or the plain hero color without one: the other AerioTV apps show no poster here.
    if details.backdrop <> "" then m.heroArt.uri = details.backdrop
    drawTitleButtons()
    drawSections()
end sub

' ---- The button row ----

' The play buttons first, the playlist's ahead of the media servers', then the status card or Request, the
' watchlist, and More with the rest.
sub drawTitleButtons()
    result = m.title
    if result = invalid then return
    card = result.card
    m.store = msStoreRead()
    items = []
    if card.playlistId <> ""
        if card.kind = "series"
            items.push({id: "playlistEpisodes", label: "Episodes in Playlist"})
        else
            ' The playlist page resumes where this Roku left off.
            resume = msPlaylistResume(m.top.config.progress, card)
            items.push({id: "playlist", label: msPlayLabel("Playlist", resume.position, resume.duration, 0, 0)})
        end if
    end if
    m.serverPlays = {}
    for each button in msPlayButtons(result)
        m.serverPlays[button.id] = button.item
        items.push({id: button.id, label: button.label})
    end for
    ' The other AerioTV apps' order: the plays, the first one filled; with nothing to play, the request
    ' takes that place. Then the status pill, Watchlist, the request, and More.
    request = ""
    status = msStatusCard(card)
    if status = invalid and requestsOn() then request = msRequestLabel(card, result.seasons)
    if items.count() = 0 and request <> ""
        items.push({id: "request", label: request})
        request = ""
    end if
    if items.count() > 0 then items[0].kind = "primary"
    if status <> invalid then items.push({id: "", label: status.title, note: status.note, percent: status.percent, kind: "status"})
    label = "Watchlist"
    if onWatchlist(card) then label = "On Watchlist"
    items.push({id: "watchlist", label: label})
    if request <> "" then items.push({id: "request", label: request, kind: "request"})
    if moreItems().count() > 0 then items.push({id: "more", label: "More"})
    for each item in items
        if item.kind = invalid then item.kind = "normal"
    end for
    m.buttons.items = items
    drawBadges(msPageBadges(card), "heroBadges")
    note = ""
    if card.kind = "series" then note = msNextAirText(m.details.nextEpisode, today())
    if m.titleNote.text = "" or m.titleNote.text = m.airNote then m.titleNote.text = note
    m.airNote = note
    layoutTitle()
    if m.titlePage.visible and not m.player.visible and m.stopAt = 0 then m.buttons.active = true
end sub

function today() as string
    now = CreateObject("roDateTime")
    now.toLocalTime()
    return now.toISOString()
end function

function resumeTarget() as dynamic
    if m.title = invalid then return invalid
    return msResumeCopy(m.title)
end function

' What More holds: Trailer, Start Over, View on TMDB, Remove from Continue Watching and Remove
' from Ready to Watch, each only where it applies.
function moreItems() as object
    result = m.title
    card = result.card
    items = []
    if m.details.trailer <> "" then items.push({id: "trailer", label: "Trailer"})
    if resumeTarget() <> invalid
        items.push({id: "restart", label: "Start Over"})
    end if
    if card.tmdbId <> "" then items.push({id: "tmdb", label: "View on TMDB"})
    if resumeTarget() <> invalid then items.push({id: "removeContinue", label: "Remove from Continue Watching"})
    for each entry in msArray(msMap(m.store.board).ready)
        if entry.kind = card.kind and msSameTitle(entry, card)
            items.push({id: "dismiss", label: "Remove from Ready to Watch"})
            exit for
        end if
    end for
    if msNumber(m.details.requestEnded) = 1 then items.push({id: "dismissRequest", label: "Remove from My Requests"})
    return items
end function

sub onButton()
    id = m.buttons.selection
    card = m.card
    copy = m.serverPlays[id]
    if copy <> invalid
        play(copy.ratingKey, copy.viewOffset)
    else if id = "more"
        openPicker("more", "More", moreItems(), 0)
    else if id = "watchlist"
        toggleWatchlist(card)
    else if id = "playlist" or id = "playlistEpisodes"
        m.kept = {kind: m.kind, scope: m.top.config.scope, sub: m.sub, query: m.query, list: m.listCard}
        m.top.playlistRequested = {kind: card.kind, id: card.playlistId, query: card.title, play: id = "playlist"}
    else if id = "request"
        seasons = []
        if card.kind = "series"
            for each season in m.title.seasons
                if season.requestable then seasons.push(season.number)
            end for
        end if
        requestSeasons(seasons)
    end if
end sub

sub requestSeasons(seasons as object)
    m.titleNote.text = "Requesting..."
    runTask("request", {op: "request", kind: m.card.kind, tmdbId: m.card.tmdbId, seasons: seasons})
end sub

sub onRequested(result as object)
    if m.view <> "title" then return
    if result.ok
        openTitle(m.card)
    end if
    m.titleNote.text = result.message
end sub

' A pick from More or from an episode's options.
sub onTitleMore(item as object)
    card = m.card
    if item.id = "trailer"
        ' Roku cannot open YouTube from here; the link is shown to open on a phone.
        m.titleNote.text = "Trailer on YouTube: youtube.com/watch?v=" + m.details.trailer
    else if item.id = "restart"
        target = resumeTarget()
        if target <> invalid then play(target.ratingKey, 0)
    else if item.id = "tmdb"
        path = "movie"
        if card.kind = "series" then path = "tv"
        m.titleNote.text = "On TMDB: themoviedb.org/" + path + "/" + card.tmdbId
    else if item.id = "removeContinue"
        keys = msGoingKeys(m.title)
        clearPlaylistTitle(card)
        if keys.count() > 0 then runTask("mark", msMarkRequest("removeContinue", keys, msText(card.embyKey), msText(card.jellyfinKey)))
    else if item.id = "dismiss"
        dismissReady(card)
        drawTitleButtons()
    else if item.id = "dismissRequest"
        m.store = msStoreWrite({board: msRequestDismiss(msStoreRead().board, card)})
        m.homeRows = {}
        m.titleNote.text = "Removed from My Requests."
    else if item.id = "watched" or item.id = "unwatched"
        runTask("mark", msMarkRequest(item.id, item.keys))
    else if item.id = "seasonClear"
        openPicker("episode", "Clear all Season " + item.season.toStr() + " progress?", msSeasonClearMenu(item), 0)
    else if item.id = "episodeStart"
        play(item.ratingKey, item.start)
    end if
end sub

sub onMarked(result as object)
    m.homeRows = {}
    if m.view <> "title" then return
    if not result.ok
        m.titleNote.text = msMarkFailed()
        return
    end if
    if result.mark = "removeContinue" then m.titleNote.text = "Removed from Continue Watching."
    ' Watched marks and resume points have moved.
    openTitle(m.card)
end sub

sub onButtonsExit()
    if m.buttons.exitRequested = "down" and m.titleStops.count() > 1 then focusStop(1)
end sub

' ---- Seasons, episodes, cast, facts and related titles ----

sub drawSections()
    result = m.title
    card = result.card
    ' Season pills: the media servers' seasons, then any the request server could still fetch.
    m.seasonChoices = []
    onPlex = {}
    for each number in msEpisodeSeasons(result.episodes)
        onPlex["s" + number.toStr()] = true
        m.seasonChoices.push({number: number, label: "Season " + number.toStr(), state: "plex"})
    end for
    if card.kind = "series" and requestsOn() and card.tmdbId <> ""
        for each season in result.seasons
            if onPlex["s" + season.number.toStr()] = invalid
                state = "request"
                label = "Season " + season.number.toStr() + " · Request"
                if season.available
                    state = "available"
                    label = "Season " + season.number.toStr() + " · On " + msRequestsName()
                else if season.requested
                    state = "requested"
                    label = "Season " + season.number.toStr() + " · Requested"
                end if
                m.seasonChoices.push({number: season.number, label: label, state: state})
            end if
        end for
    end if
    if m.seasonNow = invalid or m.seasonCard <> card.key
        m.seasonNow = -1
        opensAt = msPageEpisode(result)
        if opensAt <> invalid then m.seasonNow = opensAt.season
        entry = msEpisodeEntry(result.episodes)
        if entry >= 0 then m.seasonNow = result.episodes[entry].season
        if result.opensAt <> invalid then m.seasonNow = result.opensAt.season
        if m.seasonNow < 0 and m.seasonChoices.count() > 0 then m.seasonNow = m.seasonChoices[0].number
    end if
    m.seasonCard = card.key
    drawSeasonPills()
    drawEpisodes()
    ' Cast & Crew.
    details = m.details
    content = CreateObject("roSGNode", "ContentNode")
    row = content.createChild("ContentNode")
    for each person in details.cast
        row.createChild("ContentNode").addFields({person: person})
    end for
    m.castRow.content = content
    m.castRow.visible = details.cast.count() > 0
    m.castTitle.visible = m.castRow.visible
    drawFacts(msFacts(details, card.kind))
    ' Related titles.
    m.relatedCards = msArray(result.related)
    content = CreateObject("roSGNode", "ContentNode")
    row = content.createChild("ContentNode")
    for each related in m.relatedCards
        cardNode(row, related)
    end for
    m.relatedRow.content = content
    m.relatedRow.visible = m.relatedCards.count() > 0
    m.relatedTitle.visible = m.relatedRow.visible
    m.titleCredit.visible = card.tmdbId <> ""
    if m.titleCredit.visible then m.titleCredit.text = msTmdbCredit(msText(m.top.config.tmdbKey).trim() <> "")
    layoutTitle()
end sub

sub drawSeasonPills()
    ' A single season with nothing to ask for needs no pill.
    shown = m.seasonChoices.count() > 1 or (m.seasonChoices.count() = 1 and m.seasonChoices[0].state = "request")
    m.seasonPills.visible = shown
    if not shown then return
    content = CreateObject("roSGNode", "ContentNode")
    row = content.createChild("ContentNode")
    at = 0
    for i = 0 to m.seasonChoices.count() - 1
        choice = m.seasonChoices[i]
        node = row.createChild("ContentNode")
        node.title = choice.label
        on = choice.state = "plex" and choice.number = m.seasonNow
        node.addFields({picked: on})
        if on then at = i
    end for
    m.seasonPills.content = content
    m.seasonPills.jumpToRowItem = [0, at]
    m.seasonAt = at
end sub

sub drawEpisodes()
    m.shownEpisodes = []
    for each e in m.title.episodes
        if e.season = m.seasonNow
            shown = {}
            shown.append(e)
            ' Played from the playlist since: its place there is this one's too.
            shown.viewOffset = msStartAt(msPlaceOf(playlistPlaces(), msText(m.title.card.playlistId), "series", e.season, e.episode), e.viewOffset, e.duration, msNumber(e.seenAt))
            shown.line = msEpisodeLine(e.duration \ 60, msText(e.airDate))
            if shown.still = invalid then shown.still = ""
            m.shownEpisodes.push(shown)
        end if
    end for
    content = CreateObject("roSGNode", "ContentNode")
    row = content.createChild("ContentNode")
    at = 0
    opensAt = msPageEpisode(m.title)
    for i = 0 to m.shownEpisodes.count() - 1
        row.createChild("ContentNode").addFields({episode: m.shownEpisodes[i]})
        if opensAt <> invalid and msKeySet(msEpisodeKeys(m.shownEpisodes[i]))[opensAt.ratingKey] <> invalid then at = i
    end for
    entry = msEpisodeEntry(m.shownEpisodes)
    if entry >= 0 and m.title.opensAt = invalid then at = entry
    m.episodeAt = at
    m.episodeRow.content = content
    m.episodeRow.visible = m.shownEpisodes.count() > 0
    if m.episodeRow.visible then m.episodeRow.jumpToRowItem = [0, at]
end sub

' Label over value, three to a row.
sub drawFacts(facts as object)
    while m.facts.getChildCount() > 0
        m.facts.removeChildIndex(0)
    end while
    for i = 0 to facts.count() - 1
        ' Two columns, row by row; the label in small capitals over its value.
        x = (i mod 2) * 824
        y = 46 + (i \ 2) * 74
        label = m.facts.createChild("Label")
        label.translation = [x, y]
        label.width = 784
        label.text = ucase(facts[i].label)
        label.color = "0x6F8296FF"
        labelFont = CreateObject("roSGNode", "Font")
        labelFont.uri = "font:BoldSystemFontFile"
        labelFont.size = 16
        label.font = labelFont
        value = m.facts.createChild("Label")
        value.translation = [x, y + 24]
        value.width = 784
        value.text = facts[i].value
        value.color = "0x9EB5C9FF"
        valueFont = CreateObject("roSGNode", "Font")
        valueFont.uri = "font:SystemFontFile"
        valueFont.size = 24
        value.font = valueFont
    end for
    if facts.count() > 0
        header = m.facts.createChild("Label")
        header.text = "Details"
        header.color = "0xE8F3FAFF"
        headerFont = CreateObject("roSGNode", "Font")
        headerFont.uri = "font:BoldSystemFontFile"
        headerFont.size = 28
        header.font = headerFont
    end if
    m.facts.visible = facts.count() > 0
    m.factRows = (facts.count() + 1) \ 2
end sub

' Stacks the visible sections under the buttons and notes where each focus stop sits.
sub layoutTitle()
    y = 572 + m.buttons.bottom + 14
    m.titleNote.translation = [136, y]
    if m.titleNote.text <> "" then y += 50
    y += 28
    m.titleStops = ["buttons"]
    m.stopTops = [0]
    if m.seasonPills.visible
        m.seasonPills.translation = [136, y]
        m.titleStops.push("seasonPills")
        m.stopTops.push(y)
        y += 64
    end if
    if m.episodeRow.visible
        m.episodeRow.translation = [136, y]
        m.titleStops.push("episodeRow")
        if m.seasonPills.visible then m.stopTops.push(y - 64) else m.stopTops.push(y)
        y += 262 + 36
    end if
    if m.castRow.visible
        m.castTitle.translation = [136, y]
        m.castRow.translation = [136, y + 54]
        m.titleStops.push("castRow")
        m.stopTops.push(y)
        y += 54 + 392 + 32
    end if
    if m.facts.visible
        m.facts.translation = [136, y]
        y += 46 + m.factRows * 74 + 32
    end if
    if m.relatedRow.visible
        m.relatedTitle.translation = [136, y]
        m.relatedRow.translation = [136, y + 54]
        m.titleStops.push("relatedRow")
        m.stopTops.push(y)
        y += 54 + 402 + 36
    end if
    m.titleCredit.translation = [136, y]
    if m.stopAt >= m.titleStops.count() then m.stopAt = 0
end sub

' "2021 · 2h 35m · Science Fiction" and then "· ★ 7.9" in the accent, as on the other AerioTV apps.
sub drawMeta(year as integer, minutes as integer, genres as object, rating as dynamic)
    meta = msTitleMeta(year, minutes, genres, invalid)
    stars = msRatingText(rating)
    m.heroMeta.text = meta
    m.heroRating.text = ""
    if stars = "" then return
    m.heroRating.text = "★ " + stars
    if meta <> "" then m.heroMeta.text = meta + " · "
    m.heroRating.translation = [136 + m.heroMeta.localBoundingRect().width, 288]
end sub

sub focusStop(index as integer)
    if index < 0 or index >= m.titleStops.count() then return
    before = m.stopAt
    m.stopAt = index
    name = m.titleStops[index]
    ' Coming from another row: the first button, the season shown, and from above the episode to watch
    ' next. Up from the cast returns to the episode that was left.
    if name = "buttons" and before > index then m.buttons.focusIndex = 0
    if name = "seasonPills" and before <> index then m.seasonPills.jumpToRowItem = [0, m.seasonAt]
    if name = "episodeRow" and before < index then m.episodeRow.jumpToRowItem = [0, m.episodeAt]
    offset = 0
    if index > 0 then offset = m.stopTops[index] - 120
    if offset < 0 then offset = 0
    m.titleBody.translation = [0, -offset]
    if name = "buttons"
        m.buttons.active = true
    else
        m.buttons.active = false
        m[name].setFocus(true)
    end if
end sub

' Up and down between the page's sections; * for a season's, episode's or related title's options.
function titleKey(key as string) as boolean
    if m.view <> "title" or m.titlePage = invalid or m.categoryPicker.visible then return false
    if m.buttons.active then return false
    if key = "up"
        focusStop(m.stopAt - 1)
        return true
    end if
    if key = "down"
        focusStop(m.stopAt + 1)
        return true
    end if
    if key = "options" and m.episodeRow.hasFocus()
        e = m.shownEpisodes[m.episodeRow.rowItemFocused[1]]
        if e = invalid then return true
        menu = msEpisodeMenu(e)
        ' A show with one season has no pill to press * on.
        if not m.seasonPills.visible
            mark = msSeasonMark(m.title.episodes, e.season)
            if mark <> invalid then menu.push(mark)
        end if
        openPicker("episode", "S" + e.season.toStr() + " E" + e.episode.toStr() + "  " + e.title, menu, 0)
        return true
    end if
    if key = "options" and m.seasonPills.hasFocus()
        choice = m.seasonChoices[m.seasonPills.rowItemFocused[1]]
        if choice = invalid or choice.state <> "plex" then return true
        mark = msSeasonMark(m.title.episodes, choice.number)
        if mark = invalid then return true
        ' The page stays on the season being marked.
        m.seasonNow = choice.number
        drawSeasonPills()
        drawEpisodes()
        layoutTitle()
        openPicker("episode", "Season " + choice.number.toStr(), [mark], 0)
        return true
    end if
    if key = "options" and m.relatedRow.hasFocus()
        card = m.relatedCards[m.relatedRow.rowItemFocused[1]]
        if card = invalid then return true
        label = "Add to Watchlist"
        if onWatchlist(card) then label = "Remove from Watchlist"
        openPicker("options", card.title, [{label: "Details", id: "details", card: card}, {label: label, id: "watchlist", card: card}], 0)
        return true
    end if
    return false
end function

sub onSeasonPicked()
    choice = m.seasonChoices[m.seasonPills.rowItemSelected[1]]
    if choice = invalid then return
    if choice.state = "plex"
        m.seasonNow = choice.number
        drawSeasonPills()
        drawEpisodes()
        layoutTitle()
        m.seasonPills.setFocus(true)
    else if choice.state = "request"
        requestSeasons([choice.number])
    end if
end sub

sub onEpisodePicked()
    e = m.shownEpisodes[m.episodeRow.rowItemSelected[1]]
    if e <> invalid then play(e.ratingKey, e.viewOffset)
end sub

sub onRelatedPicked()
    card = m.relatedCards[m.relatedRow.rowItemSelected[1]]
    if card <> invalid then openTitle(card, true)
end sub

' Back: to the title this one was opened from, else to the list.
sub closeTitle()
    if m.titleStack.count() > 0
        openTitle(m.titleStack.pop())
        ' openTitle from Back must not push the page it is leaving.
        return
    end if
    m.view = "browse"
    hideTitlePage()
    drawLibraryHeader()
    if m.sub = "foryou" and m.homeRows[m.kind] = invalid then showForYou() else focusContent()
    ' Art held back while a video played is asked for now.
    if m.sub = "browse" then askForArt()
end sub

' ---- Playback ----

sub play(ratingKey as string, start as integer)
    ' A For You refresh still running reads whole libraries, and Browse art reads TMDB;
    ' both wait until playback ends.
    for each slot in ["home", "art"]
        if m.tasks[slot] <> invalid
            stopTask(slot)
            if slot = "home" then m.homeAge.delete(m.kind)
        end if
    end for
    if m.card <> invalid then dismissReady(m.card)
    ' Each playback finds the playlist's copy of its title once.
    m.copyFor = invalid
    m.plays = msNumber(m.plays) + 1
    m.buttons.active = false
    m.player.visible = true
    m.player.request = {ratingKey: ratingKey, start: start, play: m.plays}
    m.player.setFocus(true)
    m.player.callFunc("focusPlayer")
end sub

sub onPlayerClosed()
    m.player.visible = false
    if m.card <> invalid and m.view = "title"
        ' Watched state and resume position have moved.
        m.homeRows = {}
        stack = m.titleStack
        openTitle(m.card)
        m.titleStack = stack
    else if m.view = "browse"
        ' Played from a For You card's menu: the shelves move on, and focus goes back to them.
        m.homeRows = {}
        if m.sub = "foryou" then askForHome()
        focusContent()
    end if
end sub
