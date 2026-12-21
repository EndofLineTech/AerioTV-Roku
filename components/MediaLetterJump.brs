' Opening the library at a letter. The screen gets the titles on both sides of where the letter
' starts and reads on from there either way, so nothing before the letter has to be loaded.
'
' A window source reads one way: back = towards the start of the list. The playlist's goes by page of
' its own name order. A list kept on this Roku (the Xtream index, or a media server's titles read whole) goes by
' offset into its rows, which are A to Z as the app sorts.

' request = {kind, sort, letter, known}. known is what earlier jumps learned about this library.
' Returns next and prev (the sources either way), the letter it landed on, and missed: what kept a
' source out. top = the letter is the start of the library.
function opLetter(request as object) as object
    m.jumpClock = CreateObject("roTimespan")
    m.jumpClock.mark()
    known = {marks: {}, strays: invalid, stamps: {}, mixed: false}
    known.append(msMap(request.known))
    sort = msSortId(request.sort)
    down = sort = "titleDesc"
    letter = 0
    if request.letter <> "#" then letter = asc(request.letter)
    out = {ok: false, letter: request.letter, kind: request.kind, sort: sort, known: known, missed: [], top: false, next: [], prev: []}
    readers = letterReaders(request.kind, known, out.missed)
    spots = []
    for pass = 1 to 2
        spots = []
        ahead = []
        behind = []
        kept = []
        failed = false
        for each reader in readers
            ' The strays are the playlist's, and go with it.
            if not (failed and reader.id = "strays")
                spot = letterSpot(request.kind, reader, sort, msLetterEdge(letter, down), known)
                if spot.failure <> ""
                    out.missed.push(spot.failure)
                    failed = true
                else
                    kept.push(reader)
                    spots.push(spot)
                    ahead.push(spot.ahead)
                    behind.push(spot.behind)
                end if
            end if
        end for
        readers = kept
        if m.top.cancelRequested or spots.count() = 0 then return out
        choice = msLetterChoice(letter, ahead, behind, down)
        letter = choice.code
        if not choice.again then exit for
        if letter = 0 and not down
            out.ok = true
            out.top = true
            return out
        end if
    end for
    for each spot in spots
        out.next.push(spot.next)
        out.prev.push(spot.prev)
    end for
    fillSources(request.kind, out.next, sort)
    out.letter = msRailLetter(letter)
    out.ok = true
    return out
end function

' The sources a letter can be looked for in, each made ready.
function letterReaders(kind as string, known as object, missed as object) as object
    out = []
    plexType = "movie"
    if kind = "series" then plexType = "show"
    askTogether(["/library/sections"], viewPathsAll())
    for each server in msOthersOn(m.store)
        views = embyGet(embyViewsPath(server), server)
        if views = invalid then missed.push(server + " did not answer")
        for each view in msEmbyViewsOn(msEmbyViews(views), msAccount(m.store, server).libraries)
            id = msServerKey(embyTag(server), view.id)
            if view.kind = plexType
                if serverRowsReady(kind, id, known) then out.push({id: id}) else missed.push(server + " did not answer")
            end if
        end for
    end for
    listed = plexGet("/library/sections")
    if listed = invalid and msHasPlex(m.store) then missed.push("Plex did not answer")
    for each section in msSectionsOn(msPlexSections(listed), msArray(m.store.disabledLibraries))
        if section.kind = plexType
            if serverRowsReady(kind, section.id, known) then out.push({id: section.id}) else missed.push("Plex did not answer")
        end if
    end for
    playlist = m.top.playlist
    if playlist = invalid or msText(playlist.baseUrl) = "" then return out
    if playlist.xtream = true
        out.push({id: "playlist"})
    else if playlistStrays(kind, known)
        out.push({id: "playlist", paged: true})
        out.push({id: "strays"})
    else
        missed.push("Playlist did not answer")
    end if
    return out
end function

' Where the edge falls in one source: the letters either side, and a source to read each way.
function letterSpot(kind as string, reader as object, sort as string, edge as integer, known as object) as object
    down = sort = "titleDesc"
    if reader.paged = true then return playlistSpot(kind, sort, edge, known)
    spot = {failure: "", ahead: -1, behind: -1, next: {id: reader.id, window: true, done: false, buffer: []}, prev: {id: reader.id, window: true, back: true, done: false, buffer: []}}
    rows = known.strays
    if reader.id <> "strays" then rows = windowRows(kind, reader.id)
    ' Rows read A to Z in lower case, where the edge "[" past "Z" is "{".
    wanted = chr(edge + 32)
    if edge < 65 then wanted = ""
    at = 0
    high = rows.count()
    while at < high
        middle = (at + high) \ 2
        if lcase(windowTitle(reader.id, rows[middle])) < wanted then at = middle + 1 else high = middle
    end while
    above = -1
    below = -1
    if at < rows.count() then above = msRailCode(windowTitle(reader.id, rows[at]))
    if at > 0 then below = msRailCode(windowTitle(reader.id, rows[at - 1]))
    spot.ahead = above
    spot.behind = below
    if down
        spot.ahead = below
        spot.behind = above
    end if
    if reader.id = "strays"
        ' Few enough to hand over whole.
        low = []
        rest = []
        for i = at - 1 to 0 step -1
            low.push(rows[i])
        end for
        for i = at to rows.count() - 1
            rest.push(rows[i])
        end for
        spot.next.buffer = rest
        spot.prev.buffer = low
        if down
            spot.next.buffer = low
            spot.prev.buffer = rest
        end if
        spot.next.done = true
        spot.prev.done = true
    else
        spot.next.offset = at
        spot.prev.offset = at
        spot.next.stamp = msText(known.stamps[reader.id])
        spot.prev.stamp = spot.next.stamp
    end if
    return spot
end function

' ---- The playlist ----

' One page of the playlist's name order, or invalid when it did not answer. Names repeat, so a second
' order keeps every title in one place from page to page.
function namePage(kind as string, sort as string, page as integer) as dynamic
    ordering = "name,created_at"
    if sort = "titleDesc" then ordering = "-name,-created_at"
    readyPlaylist()
    m.clock.mark()
    cards = dispatcharrCards(kind, "page_size=" + msLetterPage().toStr() + "&ordering=" + ordering + "&page=" + page.toStr())
    if not m.answered then return invalid
    return cards
end function

function cardNames(cards as object, sort as string) as object
    out = []
    for each card in cards
        if sort = "titleDesc" then out.unshift(card.title) else out.push(card.title)
    end for
    return out
end function

' Reads the names a server files between "Z" and the accented letters, small letters mostly, so they
' can stand at their own letters. They are at the end of the list; with many accented names after
' them their start is looked for. False when the playlist did not answer.
function playlistStrays(kind as string, known as object) as boolean
    if known.strays <> invalid then return true
    first = namePage(kind, "titleAsc", 1)
    if first = invalid then return false
    known.total = m.total
    pages = (m.total + msLetterPage() - 1) \ msLetterPage()
    known.strays = []
    known.skip = {}
    found = []
    page = pages
    started = false
    while page > pages - 3 and page > 0
        cards = first
        if page > 1 then cards = namePage(kind, "titleAsc", page)
        if cards = invalid
            known.strays = invalid
            return false
        end if
        names = cardNames(cards, "titleAsc")
        if not msNamesInOrder(names, false)
            known.mixed = true
            return true
        end if
        found.append(cards)
        if names.count() > 0 and msNameCode(names[0], false) < 91 then started = true
        if started then exit while
        page--
    end while
    if not started and page > 0
        found = []
        spot = playlistEdge(kind, "titleAsc", 91, {marks: {}, mixed: false, total: known.total})
        if spot.failure <> "" or spot.mixed = true
            known.mixed = spot.mixed = true
            if not known.mixed then known.strays = invalid
            return known.mixed
        end if
        page = spot.page
        cards = spot.cards
        while cards.count() > 0 and page < spot.page + 10
            found.append(cards)
            if msNameCode(cards[cards.count() - 1].title, false) > 122 then exit while
            page++
            if page > pages then exit while
            cards = namePage(kind, "titleAsc", page)
            if cards = invalid
                known.strays = invalid
                return false
            end if
        end while
        ' Too many to hold: they stay where the server lists them.
        if page >= spot.page + 10 then found = []
    end if
    for each card in found
        code = msNameCode(card.title, false)
        if code > 90 and code < 123 and known.skip[card.playlistId] = invalid
            known.skip[card.playlistId] = true
            known.strays.push(card)
        end if
    end for
    known.strays = msSortCards(known.strays, "titleAsc")
    return true
end function

' The first page holding a name at or past the edge, and that name's place on it. known.marks keeps
' the end of every page looked at, so the next letter needs fewer looks.
function playlistEdge(kind as string, sort as string, edge as integer, known as object) as object
    down = sort = "titleDesc"
    out = {failure: "", page: 1, cards: [], at: 0, before: 0, mixed: known.mixed}
    pages = (msNumber(known.total) + msLetterPage() - 1) \ msLetterPage()
    wanted = msNameGuess(chr(edge))
    if edge > 90 then wanted = 1.0
    low = {page: 0, guess: 0.0, code: 0}
    high = {page: pages + 1, guess: 1.0, code: 0}
    if down
        low.guess = 1.0
        high.guess = 0.0
    end if
    for each name in known.marks
        mark = known.marks[name]
        if msPastEdge(mark.code, edge, down)
            if mark.page < high.page then high = mark
        else if mark.page > low.page
            low = mark
        end if
    end for
    cards = invalid
    looks = 0
    while high.page - low.page > 1
        if looks > 40 or (m.jumpClock <> invalid and m.jumpClock.totalMilliseconds() > 45000)
            out.failure = "Playlist did not answer in time"
            return out
        end if
        page = msNextLook(low, high, wanted, looks)
        looks++
        look = namePage(kind, sort, page)
        if look = invalid
            out.failure = "Playlist did not answer"
            return out
        end if
        names = cardNames(look, sort)
        last = msPageEnd(cardNames(look, "titleAsc"), known.mixed)
        mark = {page: page, code: msNameCode(last, known.mixed), guess: msNameGuess(last)}
        if mark.code > 90 then mark.guess = 1.0
        ' A page of names that say nothing stands with the one before it.
        if mark.code = 0
            mark.code = low.code
            mark.guess = low.guess
        end if
        if not msNamesInOrder(names, known.mixed) or outOfPlace(mark, low, high, down)
            if not known.mixed then return mixedEdge(kind, sort, edge, known)
            out.failure = "Playlist is not in name order"
            return out
        end if
        known.marks[page.toStr()] = mark
        if msPastEdge(mark.code, edge, down)
            high = mark
            cards = look
        else
            low = mark
        end if
    end while
    out.page = high.page
    out.before = low.code
    if high.page > pages then return out
    if cards = invalid then cards = namePage(kind, sort, high.page)
    if cards = invalid
        out.failure = "Playlist did not answer"
        return out
    end if
    out.cards = cards
    while out.at < cards.count() - 1 and not msPastEdge(msNameCode(cards[out.at].title, known.mixed), edge, down)
        out.at++
    end while
    ' A small letter or a mark at the end of the page looks past any letter. The next page tells
    ' whether this server files them there or among the capitals.
    if not known.mixed and high.page < pages and cards.count() > 0
        code = msNameCode(cards[out.at].title, false)
        if code < 65 or code > 90
            following = namePage(kind, sort, high.page + 1)
            if following = invalid
                out.failure = "Playlist did not answer"
                return out
            end if
            both = []
            both.append(cards)
            both.append(following)
            if not msNamesInOrder(cardNames(both, sort), false) then return mixedEdge(kind, sort, edge, known)
        end if
    end if
    return out
end function

function outOfPlace(mark as object, low as object, high as object, down as boolean) as boolean
    if down
        if low.code > 0 and mark.code > low.code then return true
        return high.code > 0 and mark.code < high.code
    end if
    if low.code > 0 and mark.code < low.code then return true
    return high.code > 0 and mark.code > high.code
end function

' The server sorts as people do, not by character code: what was learned the other way is dropped.
function mixedEdge(kind as string, sort as string, edge as integer, known as object) as object
    known.mixed = true
    known.marks = {}
    known.strays = []
    known.skip = {}
    return playlistEdge(kind, sort, edge, known)
end function

function playlistSpot(kind as string, sort as string, edge as integer, known as object) as object
    found = playlistEdge(kind, sort, edge, known)
    spot = {failure: found.failure, ahead: -1, behind: -1}
    if found.failure <> "" then return spot
    pages = (msNumber(known.total) + msLetterPage() - 1) \ msLetterPage()
    ahead = []
    behind = []
    for i = found.at to found.cards.count() - 1
        ahead.push(found.cards[i])
    end for
    for i = found.at - 1 to 0 step -1
        behind.push(found.cards[i])
    end for
    if ahead.count() > 0 then spot.ahead = capitalCode(msNameCode(ahead[0].title, known.mixed))
    if behind.count() > 0
        spot.behind = capitalCode(msNameCode(behind[0].title, known.mixed))
    else if found.page > 1
        spot.behind = capitalCode(found.before)
    end if
    skip = known.skip
    spot.next = {id: "playlist", window: true, page: found.page + 1, pages: pages, skip: skip, done: found.page >= pages, buffer: withoutStrays(ahead, skip)}
    spot.prev = {id: "playlist", window: true, back: true, page: found.page - 1, pages: pages, skip: skip, done: found.page <= 1, buffer: withoutStrays(behind, skip)}
    return spot
end function

' A place in the playlist's order as a rail letter; the names after "Z" are the strays' to answer for.
function capitalCode(code as integer) as integer
    if code > 90 then return -1
    if code < 65 then return 0
    return code
end function

function withoutStrays(cards as object, skip as dynamic) as object
    if skip = invalid or skip.count() = 0 then return cards
    out = []
    for each card in cards
        if skip[card.playlistId] = invalid then out.push(card)
    end for
    return out
end function

' ---- Reading on from a letter ----

sub windowBatch(kind as string, source as object, sort as string)
    back = source.back = true
    if source.pages <> invalid
        cards = namePage(kind, sort, source.page)
        if cards = invalid
            source.partial = true
            source.done = true
            return
        end if
        if back
            cards.reverse()
            source.page--
        else
            source.page++
        end if
        source.done = source.page < 1 or source.page > source.pages or cards.count() = 0
        source.buffer = withoutStrays(cards, source.skip)
        return
    end if
    rows = windowRows(kind, source.id, msText(source.stamp))
    if rows = invalid
        source.partial = true
        source.done = true
        return
    end if
    if source.id = "playlist" then source.partial = xtreamIndexCapped(kind) else source.partial = m.serverKept[source.id].whole <> true
    up = (sort = "titleDesc") = back
    for i = 1 to 60
        at = source.offset
        if not up then at--
        if at < 0 or at >= rows.count()
            source.done = true
            exit for
        end if
        if source.id = "playlist" then source.buffer.push(xtreamIndexCard(kind, rows[at])) else source.buffer.push(serverRowCard(rows[at]))
        if up then source.offset++ else source.offset--
    end for
end sub

function windowTitle(id as string, row as object) as string
    if id = "strays" then return row.title
    if id = "playlist" then return row[1]
    return row[0]
end function

' A list kept on this Roku. A Plex list replaced since the source was made is not the same rows.
function windowRows(kind as string, id as string, stamp = "" as string) as dynamic
    if id = "playlist" then return xtreamIndexRows(kind)
    kept = serverKept(id)
    if kept = invalid or (stamp <> "" and kept.stamp <> stamp) then return invalid
    return kept.rows
end function

' ---- A media server's titles, kept in the app's own order ----

' The media servers file "The Thing" under T or H as the server or its owner chose, so their titles are read
' once and sorted here. Kept for ten minutes, and only for the screen that asked: another profile may
' see other titles.
function serverRowsReady(kind as string, id as string, known as object) as boolean
    now = CreateObject("roDateTime").asSeconds()
    kept = serverKept(id)
    if kept <> invalid and kept.stamp = msText(known.stamps[id]) and now - msNumber(kept.built) < 600 then return true
    items = []
    whole = false
    start = 0
    seen = {}
    ' As many as the Xtream index holds.
    while not whole and items.count() < 15000
        page = serverPage(kind, id, start)
        if page = invalid or m.top.cancelRequested then return false
        fresh = 0
        for each item in page.items
            if seen[item.ratingKey] = invalid
                seen[item.ratingKey] = true
                fresh++
                items.push({k: lcase(item.title), row: [item.title, item.year, item.ratingKey, item.tmdbId, item.thumb, item.rating, item.viewOffset, item.duration, item.plexType, msTrue(item.favorite)]})
            end if
        end for
        start += 500
        whole = page.ended or fresh = 0
    end while
    items.sortBy("k")
    rows = []
    for each item in items
        rows.push(item.row)
    end for
    kept = {stamp: CreateObject("roDeviceInfo").getRandomUUID(), built: now, whole: whole, rows: rows}
    known.stamps[id] = kept.stamp
    m.serverKept[id] = kept
    msWriteFile(serverRowsPath(id), FormatJson(kept))
    return true
end function

' 500 titles of one library: {items, ended}, or invalid when the server did not answer. The end is told
' from what the server counted: an entry the app cannot use does not make a page the last one.
function serverPage(kind as string, id as string, start as integer) as dynamic
    if msIsTaggedKey(id)
        server = msKeyLabel(id)
        plexType = "movie"
        if kind = "series" then plexType = "show"
        body = embyGet(embyLibraryPath(msKeyId(id), plexType, start, 500, "titleAsc", server), server, 30000)
        if body = invalid then return invalid
        return {items: msEmbyItems(body, embyTag(server)), ended: start + 500 >= msNumber(msMap(body).TotalRecordCount)}
    end if
    number = "1"
    if kind = "series" then number = "2"
    data = plexGet("/library/sections/" + id + "/all?type=" + number + "&sort=" + msPlexSort("titleAsc") + "&includeGuids=1&X-Plex-Container-Start=" + start.toStr() + "&X-Plex-Container-Size=500", 30000)
    if data = invalid then return invalid
    return {items: msPlexItems(data), ended: msArray(msMap(msMap(data).MediaContainer).Metadata).count() < 500}
end function

function serverRowsPath(id as string) as string
    if msIsTaggedKey(id) then return "cachefs:/media-" + id.replace(":", "-") + ".json"
    return "cachefs:/media-plex-" + id + ".json"
end function

function serverKept(id as string) as dynamic
    if m.serverKept = invalid then m.serverKept = {}
    if m.serverKept[id] = invalid
        kept = ParseJson(msReadFile(serverRowsPath(id)))
        if type(kept) <> "roAssociativeArray" or type(kept.rows) <> "roArray" then return invalid
        m.serverKept[id] = kept
    end if
    return m.serverKept[id]
end function

function serverRowCard(row as object) as object
    item = {title: row[0], year: row[1], ratingKey: row[2], tmdbId: row[3], thumb: row[4], rating: row[5], viewOffset: row[6], duration: row[7], plexType: row[8], favorite: row[9], overview: ""}
    if msIsTaggedKey(row[2]) then card = msEmbyCard(item, msText(msAccount(m.store, msKeyLabel(row[2])).address)) else card = msPlexCard(item, serverRef())
    card.badge = msBadge(card)
    return card
end function
