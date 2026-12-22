' Rules for the Library header shared with the other AerioTV apps: its sort orders, its title and
' count, which cards carry a source badge, and the playlist matches For You keeps between refreshes.

function msSortOptions() as object
    return [{id: "titleAsc", label: "Title · A to Z"}, {id: "titleDesc", label: "Title · Z to A"}, {id: "yearDesc", label: "Year · Newest"}, {id: "yearAsc", label: "Year · Oldest"}, {id: "ratingDesc", label: "Rating · Highest"}]
end function

function msSortId(value as dynamic) as string
    id = msText(value)
    for each option in msSortOptions()
        if option.id = id then return id
    end for
    return "titleAsc"
end function

' A new list in the chosen order. Ties keep title order, so a year or rating reads A to Z inside.
function msSortCards(cards as object, sortId as string) as object
    out = []
    for each card in cards
        card.sortTitle = msSortKey(card)
        if card.rating = invalid then card.rating = 0.0
        out.push(card)
    end for
    out.sortBy("sortTitle")
    id = msSortId(sortId)
    if id = "titleDesc" then out.sortBy("sortTitle", "r")
    if id = "yearDesc" then out.sortBy("year", "r")
    if id = "yearAsc"
        ' Titles with no year go last rather than first.
        dated = []
        undated = []
        for each card in out
            if card.year > 0 then dated.push(card) else undated.push(card)
        end for
        dated.sortBy("year")
        dated.append(undated)
        out = dated
    end if
    if id = "ratingDesc" then out.sortBy("rating", "r")
    return out
end function

' What the grid lists. A library read in year or rating order keeps the merge's order, so its rows
' never move as more arrive; name orders are put in order here, as the servers' own differ in case
' and leading articles.
function msGridOrder(cards as object, sortId as string, merged as boolean) as object
    id = msSortId(sortId)
    if merged and id <> "titleAsc" and id <> "titleDesc"
        out = []
        out.append(cards)
        return out
    end if
    return msSortCards(cards, id)
end function

' Plex's name for an order. Ties read A to Z.
function msPlexSort(sortId as string) as string
    id = msSortId(sortId)
    if id = "titleDesc" then return "title:desc"
    if id = "yearDesc" then return "year:desc,titleSort"
    if id = "yearAsc" then return "year,titleSort"
    if id = "ratingDesc" then return "audienceRating:desc,titleSort"
    return "title"
end function

' How Emby and Jellyfin are asked for an order. Ratings are not read from them, so that order has none.
function msEmbySort(sortId as string) as string
    id = msSortId(sortId)
    if id = "titleDesc" then return "SortName&SortOrder=Descending"
    if id = "yearDesc" then return "ProductionYear,SortName&SortOrder=Descending"
    if id = "yearAsc" then return "ProductionYear,SortName&SortOrder=Ascending"
    return "SortName&SortOrder=Ascending"
end function

' Whether cards came in the order asked for. A server that does not know an order may send its own
' without saying so.
function msInOrder(cards as object, sortId as string) as boolean
    last = -99999.0
    for each card in cards
        rank = msSortRank(card, msSortId(sortId))
        if rank < last then return false
        last = rank
    end for
    return true
end function

' Said beside the count when a source could not give the chosen order, or "".
function msSortNote(sources as object, sortId as string) as string
    by = "year"
    if msSortId(sortId) = "ratingDesc" then by = "rating"
    first = ""
    others = []
    seen = {}
    for each source in sources
        if source.last = true
            name = "Playlist"
            if source.id <> "playlist" then name = msKeyLabel(source.id)
            if first = "" then first = name
            if source.emby = true and seen[name] <> true then others.push(name)
            seen[name] = true
        end if
    end for
    if others.count() > 0 then first = others.join(" and ")
    if first = "" then return ""
    return first + " titles shown A to Z, not by " + by
end function

' "All Movies", "Results" or the picked collection, studio or network, and the count beside it.
function msLibraryHeading(kind as string, query as string, pickName as string) as string
    if pickName <> "" then return pickName
    if query <> "" then return "Results"
    if kind = "series" then return "All TV Shows"
    return "All Movies"
end function

function msLibraryCount(count as integer, more as boolean) as string
    text = count.toStr()
    if count >= 1000
        rest = (count mod 1000).toStr()
        while len(rest) < 3
            rest = "0" + rest
        end while
        text = (count \ 1000).toStr() + "," + rest
    end if
    if more then text = text + "+"
    return text
end function

function msLibraryEmpty(kind as string, query as string, pickName as string, unanswered = false as boolean) as string
    ' A server that did not answer is not an empty library.
    if unanswered then return "The media server did not answer. Open Library again to try once more."
    if pickName <> "" then return "No " + pickName + " titles found"
    if query <> "" then return "No results"
    if kind = "series" then return "No TV Shows"
    return "No Movies"
end function

' For You with nothing on it. A server that did not answer is not one still to be connected.
function msHomeEmpty(store as object, unanswered as boolean) as string
    if unanswered then return "The media server did not answer. Open For You again to try once more."
    if msHasOther(store) then return "Nothing to show yet. Connect a request server in AerioTV Settings."
    return "Nothing to show yet. Connect Plex or a request server in AerioTV Settings."
end function

' A Library poster's badge, the same on every screen as on the other AerioTV apps: a download on
' its way, else where the title plays from or how its request stands.
function msLibraryBadge(card as object) as string
    tag = msDownloadTag(card)
    if tag <> "" then return tag
    return msText(card.badge)
end function

' The Browse by menu: holiday collections first, the one in season tagged, then the studios; for
' shows the networks. Studios and networks need a request server.
function msBrowseByItems(kind as string, month as integer, hasRequests as boolean) as object
    out = []
    if kind = "movie"
        season = msSeasonCollection(month)
        for each collection in msCollections(month)
            label = collection.label
            if season <> invalid and collection.id = season.id then label = label + " · this season"
            out.push({label: label, card: msCard({kind: "collection", title: collection.label, key: "collection:" + collection.id, ratingKey: collection.id})})
        end for
    end if
    if hasRequests
        for each brand in msBrands(kind)
            out.push({label: brand.label, card: msCard({kind: "brand", title: brand.label, key: "brand:" + brand.id.toStr(), ratingKey: brand.id.toStr()})})
        end for
    end if
    return out
end function

' The pills under the header: All, then the playlist's groups that are not hidden.
function msGenrePills(names as object, hidden as object) as object
    out = ["All"]
    skip = msKeySet(hidden)
    for each name in names
        if skip[name] = invalid then out.push(name)
    end for
    return out
end function

function msToggleName(list as object, name as string) as object
    out = []
    found = false
    for each entry in list
        if entry = name then found = true else out.push(entry)
    end for
    if not found then out.push(name)
    return out
end function

' ---- Playlist matches For You keeps between refreshes ----

' A found title is kept an hour, a miss half an hour, so new playlist titles still turn up.
function msMatchCacheLook(cache as object, key as string, now as integer) as dynamic
    entry = cache[key]
    if entry = invalid then return invalid
    ttl = 1800
    if entry.id <> "" then ttl = 3600
    if now - entry.at > ttl then return invalid
    return entry.id
end function

sub msMatchCacheKeep(cache as object, key as string, id as string, now as integer)
    cache[key] = {id: id, at: now}
end sub

sub msMatchCachePrune(cache as object, now as integer)
    stale = []
    for each key in cache
        if msMatchCacheLook(cache, key, now) = invalid then stale.push(key)
    end for
    for each key in stale
        cache.delete(key)
    end for
end sub

function msMatchCacheKey(card as object) as string
    return card.kind + "|" + card.key
end function

' ---- A server's titles linked to the playlist's ----

' A compact index of a server's library: TMDB id or name and year to its key.
function msPlexIndex(items as object) as object
    index = {byId: {}, byName: {}}
    for each item in items
        if item.tmdbId <> "" then index.byId[item.tmdbId] = item.ratingKey
        name = msCleanTitle(item.title) + "|" + item.year.toStr()
        if index.byName[name] = invalid then index.byName[name] = []
        index.byName[name].push({title: item.title, year: item.year, tmdbId: item.tmdbId, ratingKey: item.ratingKey})
    end for
    return index
end function

' Marks each card the index's server has too, in that server's own field. Returns how many changed.
' A name the cards themselves give two different TMDB ids is two films, so it pairs only by id.
function msPlexLink(cards as object, index as object, field = "ratingKey" as string) as integer
    changed = 0
    ids = {}
    for each card in cards
        if card.tmdbId <> "" and card.year > 0
            name = msCleanTitle(card.title) + "|" + card.year.toStr()
            if ids[name] = invalid
                ids[name] = card.tmdbId
            else if ids[name] <> card.tmdbId
                ids[name] = "*"
            end if
        end if
    end for
    for each card in cards
        if msText(card[field]) = ""
            key = invalid
            if card.tmdbId <> "" then key = index.byId[card.tmdbId]
            if key = invalid and card.year > 0
                name = msCleanTitle(card.title) + "|" + card.year.toStr()
                named = index.byName[name]
                if named <> invalid and ids[name] <> "*"
                    hit = msMatch(named, card)
                    if hit <> invalid then key = hit.ratingKey
                end if
            end if
            if key <> invalid
                card[field] = key
                card.badge = msBadge(card)
                changed++
            end if
        end if
    end for
    return changed
end function

' ---- For You ----

' The note under a card in My Requests, as the other AerioTV apps word it. requestStatus is the
' request server's: 1 waiting for approval, 2 approved, 3 declined, 4 failed.
function msRequestNote(requestStatus as integer, card as object) as string
    if requestStatus = 3 then return "Declined"
    if requestStatus = 4 then return "Failed"
    if requestStatus = 1 then return "Waiting for approval"
    status = msNumber(card.status)
    if status = 3 and msTrue(card.downloading)
        note = "Downloading"
        if msNumber(card.percent) >= 0 then note = note + " " + msNumber(card.percent).toStr() + "%"
        if msNumber(card.minutesLeft) > 0 then note = note + ", about " + msEtaText(msNumber(card.minutesLeft)) + " left"
        return note
    end if
    if status = 5 or status = 4
        if msHasCopy(card) then return "Ready"
        return "Not in " + msRequestsName() + " yet"
    end if
    return "Searching"
end function

' New in Your Library's badge for what Plex added: a title, a season or episodes.
function msNewTag(plexType as string) as string
    if plexType = "season" then return "New Season"
    if plexType = "episode" then return "New Episodes"
    return "New"
end function

' One from each list in turn, skipping titles already taken, up to limit.
function msInterleave(first as object, second as object, limit as integer, taken as object) as object
    out = []
    i = 0
    while out.count() < limit and (i < first.count() or i < second.count())
        for each list in [first, second]
            if i < list.count() and out.count() < limit
                card = list[i]
                if taken[card.key] = invalid
                    taken[card.key] = true
                    out.push(card)
                end if
            end if
        end for
        i++
    end while
    return out
end function

' The playlist's titles in progress on this Roku, as cards of this kind. An episode stands for its
' series.
function msPlaylistProgressCards(progress as dynamic, kind as string) as object
    out = []
    seen = {}
    for each entry in msArray(progress)
        card = invalid
        if kind = "movie" and entry.kind = "movie"
            card = msCard({kind: "movie", title: msText(entry.title), playlistId: msText(entry.id), key: "playlist:" + msText(entry.id)})
        else if kind = "series" and entry.kind = "episode" and msText(entry.seriesId) <> ""
            card = msCard({kind: "series", title: msText(entry.seriesTitle), playlistId: msText(entry.seriesId), key: "playlist:" + msText(entry.seriesId)})
        end if
        if card <> invalid and seen[card.key] = invalid and msNumber(entry.duration) > 0
            seen[card.key] = true
            card.progress = msNumber(entry.position) / msNumber(entry.duration)
            ' The saved title behind the card, so Remove from Continue Watching can clear it.
            card.vodKey = msText(entry.key)
            if msNumber(entry.seenAt) > 0
                card.playAt = {season: msNumber(entry.season), episode: msNumber(entry.episode), position: msNumber(entry.position), duration: msNumber(entry.duration), seenAt: msNumber(entry.seenAt), past: msTrue(entry.past)}
                if card.kind = "series" and card.playAt.episode > 0 then card.subtitle = "S" + card.playAt.season.toStr() + " E" + card.playAt.episode.toStr()
            end if
            card.badge = "In Playlist"
            out.push(card)
        end if
    end for
    return out
end function

' The playlist's resume point for a title, in seconds, or 0.
function msPlaylistResume(progress as dynamic, card as object) as object
    for each entry in msArray(progress)
        if entry.kind = "movie" and card.kind = "movie" and msText(entry.id) = msText(card.playlistId) then return {position: msNumber(entry.position), duration: msNumber(entry.duration)}
    end for
    return {position: 0, duration: 0}
end function

' ---- Hidden titles ----

function msHiddenEntry(card as object) as object
    entry = {key: card.key, kind: card.kind, title: card.title, year: card.year, tmdbId: card.tmdbId, ratingKey: card.ratingKey, playlistId: card.playlistId, poster: card.poster}
    msTakeServerKeys(entry, card)
    return entry
end function

function msHiddenIndex(list as object, card as object) as integer
    for i = 0 to list.count() - 1
        entry = list[i]
        if entry.key = card.key then return i
        if entry.kind = card.kind and msSameTitle(entry, card) then return i
    end for
    return -1
end function

' Fifty at most, the newest, since the registry is small.
function msHiddenToggle(list as object, card as object) as object
    out = []
    out.append(list)
    at = msHiddenIndex(out, card)
    if at >= 0 then out.delete(at) else out.push(msHiddenEntry(card))
    while out.count() > 50
        out.shift()
    end while
    return out
end function

function msWithoutHidden(cards as object, list as object) as object
    if list.count() = 0 then return cards
    out = []
    for each card in cards
        if msHiddenIndex(list, card) < 0 then out.push(card)
    end for
    return out
end function

' ---- Search ----

' The studio or network a search names exactly, so it opens as that pick.
function msBrandNamed(query as string, kind as string) as dynamic
    wanted = lcase(query.trim())
    for each brand in msBrands(kind)
        if lcase(brand.label) = wanted then return msCard({kind: "brand", title: brand.label, key: "brand:" + brand.id.toStr(), ratingKey: brand.id.toStr()})
    end for
    return invalid
end function

' The first person in the request server's search whose name holds the whole query.
function msSearchPerson(body as dynamic, query as string) as dynamic
    wanted = lcase(query.trim())
    if len(wanted) < 3 then return invalid
    for each raw in msArray(msMap(body).results)
        if msText(raw.mediaType) = "person" and instr(1, lcase(msText(raw.name)), wanted) > 0 and msText(raw.id) <> "" then return {id: msText(raw.id), name: msText(raw.name)}
    end for
    return invalid
end function

' A person's titles of this kind from their credits, most popular first, up to limit.
function msPersonCards(body as dynamic, kind as string, limit as integer) as object
    o = msMap(body)
    raw = []
    raw.append(msArray(o.cast))
    raw.append(msArray(o.crew))
    for each entry in raw
        entry.popularityRank = msRatingValue(entry.popularity)
    end for
    raw.sortBy("popularityRank", "r")
    out = []
    seen = {}
    for each entry in raw
        card = msSeerrCard(entry)
        if card <> invalid and card.kind = kind and seen[card.key] = invalid and out.count() < limit
            seen[card.key] = true
            out.push(card)
        end if
    end for
    return out
end function

' ---- Setup ----

function msSectionsOn(sections as object, disabled as object) as object
    off = msKeySet(disabled)
    out = []
    for each section in sections
        if off[section.id] = invalid then out.push(section)
    end for
    return out
end function

' How this Roku reaches the server, from the address that answered.
function msRouteLabel(connection as object) as string
    if msTrue(connection.relay) then return "Plex Relay"
    if msTrue(connection.local) then return "Home network"
    return "Away from home"
end function

' The request server's line in Setup.
function msSeerrState(store as object) as string
    if msText(store.seerrUrl) = "" then return "Not connected"
    if msText(store.seerrCookie) = "" then return "Sign-in needed"
    return "Connected"
end function

function msOnOff(on as boolean) as string
    if on then return "On"
    return "Off"
end function

' ---- The A to Z rail ----

function msRailLetters() as object
    out = ["#"]
    for code = 65 to 90
        out.push(chr(code))
    end for
    return out
end function

' The rail's letter for a title: A to Z, or "#" for anything else.
function msTitleLetter(card as object) as string
    first = ucase(left(msSortKey(card).trim(), 1))
    if first >= "A" and first <= "Z" then return first
    return "#"
end function

' Where a letter starts in a grid sorted by title, or -1 when it has no titles yet.
function msLetterIndex(cards as object, letter as string) as integer
    for i = 0 to cards.count() - 1
        if msTitleLetter(cards[i]) = letter then return i
    end for
    return -1
end function

' The rail shows only over a plain library in title order.
function msRailShown(sortId as string, query as string, narrowed as boolean) as boolean
    id = msSortId(sortId)
    return (id = "titleAsc" or id = "titleDesc") and query = "" and not narrowed
end function

' ---- Provider pills in search ----

' The playlist's providers by id for the search pills: active, unlocked and not the built-in
' "custom" account, in id order.
function msProviders(accounts as dynamic) as object
    rows = []
    for each row in msArray(accounts)
        if type(row) = "roAssociativeArray"
            id = msNumber(row.id)
            name = msText(row.name).trim()
            if id > 0 and not msTrue(row.locked) and row.is_active <> false and lcase(name) <> "custom"
                if name = "" then name = "Provider " + id.toStr()
                rows.push({id: id, name: name})
            end if
        end if
    end for
    rows.sortBy("id")
    out = []
    for each row in rows
        out.push({id: row.id.toStr(), name: row.name})
    end for
    return out
end function

' "All Providers" and one pill each, only when there are two or more to pick from.
function msProviderPills(providers as object) as object
    if providers = invalid or providers.count() < 2 then return []
    out = ["All Providers"]
    for each provider in providers
        out.push(provider.name)
    end for
    return out
end function

' ---- Plex watch state from playlist playback ----

' Plex's copy of a playlist title: the same TMDB id, else the same name and year. Two different ids
' are two titles, whatever they are called.
function msPlexCopy(items as object, tmdbId as string, title as string, year as integer) as dynamic
    named = invalid
    wanted = msCleanTitle(title)
    for each item in items
        if tmdbId <> "" and item.tmdbId = tmdbId then return item
        differs = tmdbId <> "" and msText(item.tmdbId) <> ""
        if named = invalid and not differs and wanted <> "" and msCleanTitle(item.title) = wanted and (year = 0 or item.year = 0 or item.year = year) then named = item
    end for
    return named
end function

' A playlist name as Plex would file it: no "EN - " or "4K | " prefix, bracketed tags or trailing
' year. "Dune: Part Two" keeps its first word.
function msSearchTitle(raw as string) as string
    text = msStripPrefix(raw)
    text = CreateObject("roRegex", "[\(\[][^\)\]]*[\)\]]", "").replaceAll(text, " ")
    text = CreateObject("roRegex", "\s[-|]\s*(19|20)[0-9]{2}\s*$", "").replace(text, "")
    return CreateObject("roRegex", "\s+", "").replaceAll(text, " ").trim()
end function

' One episode of a Plex show's episodes by its season and episode numbers.
function msPlexEpisode(items as object, season as integer, episode as integer) as dynamic
    for each item in items
        if item.season = season and item.episode = episode then return item
    end for
    return invalid
end function

' What a For You shelf's posters carry, as on the other AerioTV apps: every poster keeps its badge;
' Continue Watching and New in Your Library show no rating.
function msShelfCards(title as string, cards as object) as object
    if title <> "Continue Watching" and title <> "New in Your Library" then return cards
    out = []
    for each card in cards
        copy = {}
        copy.append(card)
        copy.rating = 0.0
        out.push(copy)
    end for
    return out
end function
