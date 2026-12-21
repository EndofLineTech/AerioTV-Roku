' Rules for the holiday collections, the watchlist, ready notices and the merged library.

function msCollections(month as integer) as object
    all = [
        {id: "christmas", label: "Christmas", months: [11, 12], words: "christmas|xmas|santa|noel|grinch|scrooge|nutcracker|reindeer|rudolph|frosty|elf|north pole|polar express|mistletoe|snowman|yule|jingle|krampus|home alone|love actually|wonderful life", keywords: ["christmas", "xmas", "santa claus", "christmas tree", "christmas special", "christmas eve", "holiday season"], search: ["christmas", "xmas", "santa", "grinch", "scrooge", "nutcracker", "rudolph"]},
        {id: "halloween", label: "Halloween", months: [9, 10], words: "halloween|haunted|haunting|ghost|witch|zombie|vampire|werewolf|frankenstein|dracula|hocus pocus|trick r treat|pumpkin|spooky|scream|nightmare|exorcist|conjuring|evil dead|poltergeist|beetlejuice|addams family|casper|goosebumps|coraline", keywords: ["halloween", "trick or treating", "halloween party", "jack-o'-lantern"], search: ["halloween", "hocus pocus", "trick r treat", "pumpkin"]},
        {id: "thanksgiving", label: "Thanksgiving", months: [11], words: "thanksgiving|pilgrim|harvest|planes trains|turkey day|friendsgiving", keywords: ["thanksgiving"], search: ["thanksgiving", "friendsgiving"]},
        {id: "valentines", label: "Valentine's", months: [1, 2], words: "valentine|cupid|romeo|love story|love actually|sleepless in seattle|when harry met sally|the notebook", keywords: ["valentine's day"], search: ["valentine", "cupid"]},
        {id: "easter", label: "Easter", months: [3, 4], words: "easter|bunny|egg hunt|peter rabbit|passion of the christ|easter parade", keywords: ["easter", "easter bunny", "easter egg hunt"], search: ["easter", "peter rabbit"]}
    ]
    inSeason = []
    others = []
    for each collection in all
        found = false
        for each m1 in collection.months
            if m1 = month then found = true
        end for
        if found then inSeason.push(collection) else others.push(collection)
    end for
    inSeason.append(others)
    return inSeason
end function

function msCollection(id as string) as dynamic
    for each collection in msCollections(1)
        if collection.id = id then return collection
    end for
    return invalid
end function

' The holiday collection in season this month, or invalid outside every holiday.
function msSeasonCollection(month as integer) as dynamic
    for each collection in msCollections(month)
        for each inMonth in collection.months
            if inMonth = month then return collection
        end for
    end for
    return invalid
end function

' The Browse view, the same on every AerioTV app: holiday collections first for movies, the one in
' season marked, then the studios; the networks for shows. Studios and networks come from the
' request server, so they need one.
function msBrowseRows(kind as string, month as integer, hasRequests as boolean) as object
    rows = []
    if kind = "movie"
        season = msSeasonCollection(month)
        cards = []
        for each collection in msCollections(month)
            badge = ""
            if season <> invalid and collection.id = season.id then badge = "This season"
            cards.push(msCard({kind: "collection", title: collection.label, key: "collection:" + collection.id, ratingKey: collection.id, badge: badge}))
        end for
        rows.push({title: "Collections", cards: cards})
    end if
    if hasRequests
        title = "Studios"
        if kind = "series" then title = "Networks"
        cards = []
        for each brand in msBrands(kind)
            cards.push(msCard({kind: "brand", title: brand.label, key: "brand:" + brand.id.toStr(), ratingKey: brand.id.toStr()}))
        end for
        rows.push({title: title, cards: cards})
    end if
    return rows
end function

' Whole words, a plural "s" allowed.
function msCollectionMatches(collection as object, title as string) as boolean
    return CreateObject("roRegex", "\b(?:" + collection.words + ")s?\b", "i").isMatch(title)
end function

' ---- Watchlist ----

function msWatchIndex(list as object, card as object) as integer
    for i = 0 to list.count() - 1
        if list[i].kind = card.kind and msSameTitle(list[i], card) then return i
    end for
    return -1
end function

' Only what a row needs, since the registry is small.
function msWatchEntry(card as object) as object
    entry = {}
    for each name in ["kind", "title", "year", "tmdbId", "poster", "ratingKey", "playlistId"]
        entry[name] = card[name]
    end for
    msTakeEmbyKey(entry, card)
    return entry
end function

function msWatchToggle(list as object, card as object) as object
    out = []
    at = msWatchIndex(list, card)
    if at < 0 then out.push(msWatchEntry(card))
    for i = 0 to list.count() - 1
        if i <> at and out.count() < 24 then out.push(list[i])
    end for
    return out
end function

' ---- Marks that stay on this Roku ----

' True for a watchlist or hidden-title entry (or a card) the playlist does not have: a title only the
' Plex or request server knows. Such a mark never goes into Dispatcharr Sync rows, since an app
' without the media server feature would show it as a blank tile, and a list applied from another
' device never removes it. The key cannot tell: a server title's "movie:<TMDB id>" reads like a
' playlist key, so the playlist id decides. Anything unreadable stays here too.
function msIsServerMark(entry as dynamic) as boolean
    if type(entry) <> "roAssociativeArray" then return true
    return msText(entry.playlistId) = ""
end function

' The one checkpoint for any sync writer: the marks it may share, server-only ones left out.
function msShareableMarks(list as dynamic) as object
    out = []
    if type(list) <> "roArray" then return out
    for each entry in list
        if not msIsServerMark(entry) then out.push(entry)
    end for
    return out
end function

' ---- Plex watchlist ----

' Every title the Plex catalog answered with, wherever the answer nests it: a Metadata list, or
' one Metadata object per hit as the catalog search nests them (SearchResult[].Metadata).
sub msCollectMetadata(node as dynamic, out as object, depth as integer)
    if depth > 6 then return
    if type(node) = "roAssociativeArray"
        for each name in node
            value = node[name]
            if lcase(name) = "metadata" and type(value) = "roArray"
                for each raw in value
                    out.push(raw)
                end for
            else if lcase(name) = "metadata" and type(value) = "roAssociativeArray"
                out.push(value)
            else
                msCollectMetadata(value, out, depth + 1)
            end if
        end for
    else if type(node) = "roArray"
        for each child in node
            msCollectMetadata(child, out, depth + 1)
        end for
    end if
end sub

' Movies and shows from the account's watchlist or a catalog search. discoverKey is the id Plex's
' catalog uses for the title, which is what adding and removing take.
function msPlexWatchItems(body as dynamic) as object
    raws = []
    msCollectMetadata(body, raws, 0)
    out = []
    for each raw in raws
        item = msMap(raw)
        kind = ""
        if msText(item.type) = "movie" then kind = "movie"
        if msText(item.type) = "show" then kind = "series"
        key = msText(item.ratingKey)
        if key = ""
            parts = msText(item.guid).split("/")
            if parts.count() > 1 then key = parts[parts.count() - 1]
        end if
        if kind <> "" and key <> "" and msText(item.title) <> ""
            out.push({discoverKey: key, kind: kind, title: msText(item.title), year: msNumber(item.year), tmdbId: msPlexTmdbId(item), poster: msText(item.thumb)})
        end if
    end for
    return out
end function

' The catalog entry that is the same title as the card, or invalid.
function msPlexWatchPick(results as object, card as object) as dynamic
    same = []
    for each result in results
        if result.kind = card.kind then same.push(result)
    end for
    return msMatch(same, card)
end function

' ---- Ready to Watch ----

function msKeySet(keys as dynamic) as object
    out = {}
    for each key in msArray(keys)
        out[key] = true
    end for
    return out
end function

' Folds the latest requests into the board. A request's state is "ready", "waiting"
' or "closed". Only a title this Roku saw waiting is announced.
function msReadyUpdate(board as dynamic, requests as object, now as integer) as object
    old = msMap(board)
    waiting = {}
    for each request in requests
        if request.state = "waiting" then waiting[request.key] = true
    end for
    wasWaiting = msKeySet(old.waiting)
    dismissed = {}
    dismissedList = []
    for each key in msArray(old.dismissed)
        if not waiting.doesExist(key) and dismissedList.count() < 60
            dismissed[key] = true
            dismissedList.push(key)
        end if
    end for
    newly = []
    taken = {}
    for each request in requests
        key = request.key
        if request.state = "ready" and not waiting.doesExist(key) and wasWaiting.doesExist(key) and not dismissed.doesExist(key) and not taken.doesExist(key)
            card = msWatchEntry(request.card)
            card.key = key
            card.readyAt = now
            newly.push(card)
            taken[key] = true
        end if
    end for
    ready = []
    ready.append(newly)
    for each card in msArray(old.ready)
        if ready.count() < 12 and not taken.doesExist(card.key) and not waiting.doesExist(card.key) and not dismissed.doesExist(card.key) then ready.push(card)
    end for
    waitingList = []
    for each key in waiting
        if waitingList.count() < 40 then waitingList.push(key)
    end for
    return {board: {waiting: waitingList, ready: ready, dismissed: dismissedList}, newly: newly}
end function

function msReadyDismiss(board as dynamic, card as object) as object
    old = msMap(board)
    ready = []
    dismissed = []
    dismissed.append(msArray(old.dismissed))
    for each entry in msArray(old.ready)
        if entry.kind = card.kind and msSameTitle(entry, card)
            dismissed.push(entry.key)
        else
            ready.push(entry)
        end if
    end for
    return {waiting: msArray(old.waiting), ready: ready, dismissed: dismissed}
end function

function msReadyMessage(newly as object) as string
    if newly.count() = 0 then return ""
    if newly.count() = 1 then return newly[0].title + " is ready to watch"
    return newly.count().toStr() + " requests are ready to watch"
end function

' ---- One library from several sorted sources ----

function msSortKey(card as object) as string
    return lcase(msText(card.title))
end function

' Takes from the sources' buffers in name order until one that has more runs dry.
' A title already listed gains the other copy instead of appearing twice.
function msMergeStep(merge as object, all as object, limit = 60 as integer) as integer
    added = 0
    while added < limit
        pick = invalid
        for each source in merge.sources
            if source.buffer.count() = 0
                if not source.done then return added
            else if pick = invalid
                pick = source
            else if msSortKey(source.buffer[0]) < msSortKey(pick.buffer[0])
                pick = source
            end if
        end for
        if pick = invalid then return added
        card = pick.buffer.shift()
        keys = ["n:" + card.kind + msCleanTitle(card.title) + "|" + card.year.toStr()]
        if card.tmdbId <> "" then keys.unshift("t:" + card.kind + card.tmdbId)
        at = invalid
        for each key in keys
            if at = invalid
                at = merge.seen[key]
                ' The same name under another id is another film.
                if at <> invalid and card.tmdbId <> "" and all[at].tmdbId <> "" and all[at].tmdbId <> card.tmdbId then at = invalid
            end if
        end for
        if at <> invalid
            hit = all[at]
            for each name in ["playlistId", "ratingKey", "tmdbId", "poster"]
                if hit[name] = "" then hit[name] = card[name]
            end for
            msTakeEmbyKey(hit, card)
            hit.badge = msBadge(hit)
        else
            at = all.count()
            all.push(card)
            added++
        end if
        for each key in keys
            merge.seen[key] = at
        end for
    end while
    return added
end function

' The board key a request goes by: "movie:603" or "series:1399".
function msRequestKey(card as object) as string
    return msText(card.kind) + ":" + msText(card.tmdbId)
end function

' Clears a declined or failed request from My Requests, as Android TV's Remove from My Requests does.
function msRequestDismiss(board as dynamic, card as object) as object
    old = msMap(board)
    key = msRequestKey(card)
    dismissed = []
    for each entry in msArray(old.dismissed)
        if entry <> key then dismissed.push(entry)
    end for
    dismissed.push(key)
    while dismissed.count() > 60
        dismissed.shift()
    end while
    return {waiting: msArray(old.waiting), ready: msArray(old.ready), dismissed: dismissed}
end function
