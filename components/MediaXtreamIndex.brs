' Xtream has no search, so a small index of its titles is kept on the device. It is
' built one category at a time, the way the library itself reads them.

function xtreamIndexPath(kind as string) as string
    return "cachefs:/media-xtream-" + kind + ".json"
end function

' Rows are [clean name, name, year, id, TMDB id, poster, rating], sorted by name. An index from
' before ratings were kept has none, and is rebuilt.
function xtreamIndexRows(kind as string) as object
    if m.xtreamRows = invalid then m.xtreamRows = {}
    if m.xtreamRows[kind] <> invalid then return m.xtreamRows[kind]
    rows = []
    stored = ParseJson(msReadFile(xtreamIndexPath(kind)))
    if type(stored) = "roAssociativeArray"
        if stored.scope = m.top.playlist.scope and type(stored.rows) = "roArray" then rows = stored.rows
    end if
    m.xtreamRows[kind] = rows
    return rows
end function

function xtreamIndexRated(kind as string) as boolean
    for each row in xtreamIndexRows(kind)
        if msRatingValue(row[6]) > 0 then return true
    end for
    return false
end function

' The index stops at 15,000 titles, so one that full may not hold them all.
function xtreamIndexCapped(kind as string) as boolean
    return xtreamIndexRows(kind).count() >= 15000
end function

function xtreamIndexCard(kind as string, row as object) as object
    return msCard({kind: kind, rating: msRatingValue(row[6]), title: row[1], year: row[2], playlistId: row[3], tmdbId: row[4], poster: row[5], badge: "In Playlist", key: "playlist:" + row[3]})
end function

function xtreamIndexSearch(kind as string, query as string) as object
    wanted = msCleanTitle(query)
    out = []
    if wanted = "" then return out
    for each row in xtreamIndexRows(kind)
        if instr(1, row[0], wanted) > 0
            out.push(xtreamIndexCard(kind, row))
            if out.count() >= 20 then exit for
        end if
    end for
    return out
end function

' The rows in an order. They are kept by name, so a year or rating only gathers them in groups,
' which keeps each group A to Z without a sort.
function xtreamIndexOrder(rows as object, sort as string) as object
    out = []
    if sort = "titleAsc" then return rows
    if sort = "titleDesc"
        for i = rows.count() - 1 to 0 step -1
            out.push(rows[i])
        end for
        return out
    end if
    groups = {}
    ranks = []
    for each row in rows
        rank = msSortRank({year: row[2], rating: msRatingValue(row[6])}, sort)
        name = rank.toStr()
        if groups[name] = invalid
            groups[name] = []
            ' A few score of years or ratings at most, each put in its place as it turns up.
            at = ranks.count()
            ranks.push(rank)
            while at > 0
                if ranks[at - 1] <= rank then exit while
                ranks[at] = ranks[at - 1]
                at--
            end while
            ranks[at] = rank
        end if
        groups[name].push(row)
    end for
    for each rank in ranks
        out.append(groups[rank.toStr()])
    end for
    return out
end function

function xtreamIndexPage(kind as string, offset as integer, count as integer, sort = "titleAsc" as string) as object
    rows = xtreamIndexOrder(xtreamIndexRows(kind), sort)
    out = []
    last = offset + count - 1
    if last > rows.count() - 1 then last = rows.count() - 1
    for i = offset to last
        out.push(xtreamIndexCard(kind, rows[i]))
    end for
    return out
end function

' Rebuilt once a day, or when the sign-in changes.
function opXtreamIndex(request as object) as object
    source = m.top.playlist
    if source = invalid or source.xtream <> true then return {ok: false}
    kind = request.kind
    now = CreateObject("roDateTime").asSeconds()
    stored = ParseJson(msReadFile(xtreamIndexPath(kind)))
    if type(stored) = "roAssociativeArray"
        if stored.scope = source.scope and stored.version = 2 and now - msNumber(stored.built) < 86400 then return {ok: true, changed: false}
    end if
    action = "get_vod_categories"
    listing = "get_vod_streams"
    if kind = "series"
        action = "get_series_categories"
        listing = "get_series"
    end if
    categories = xtreamIndexGet(xtreamApiUrl(source.baseUrl, source.username, source.password, action))
    if type(categories) <> "roArray" then return {ok: false}
    rows = []
    seen = {}
    for each category in categories
        if m.top.cancelRequested or rows.count() >= 15000 then exit for
        id = msText(msMap(category).category_id)
        if id <> ""
            streams = xtreamIndexGet(xtreamApiUrl(source.baseUrl, source.username, source.password, listing) + "&category_id=" + msEncode(id))
            for each raw in msArray(streams)
                o = msMap(raw)
                itemId = msText(o.stream_id)
                if kind = "series" then itemId = msText(o.series_id)
                name = msText(o.name)
                clean = msCleanTitle(name)
                if itemId <> "" and clean <> "" and rows.count() < 15000 and not seen.doesExist(itemId)
                    seen[itemId] = true
                    year = msNumber(left(msText(o.year), 4))
                    if year = 0 then year = msNumber(left(msText(o.releaseDate), 4))
                    if year = 0
                        found = CreateObject("roRegex", "\(((19|20)[0-9]{2})\)", "").match(name)
                        if found.count() > 1 then year = found[1].toInt()
                    end if
                    tmdbId = msText(o.tmdb)
                    if tmdbId.toInt() <= 0 then tmdbId = ""
                    poster = msText(o.stream_icon)
                    if poster = "" then poster = msText(o.cover)
                    rows.push([clean, name, year, itemId, tmdbId, poster, msRatingValue(o.rating)])
                end if
            end for
        end if
    end for
    if m.top.cancelRequested or rows.count() = 0 then return {ok: false}
    sorted = []
    for each row in rows
        sorted.push({k: lcase(row[1]), row: row})
    end for
    sorted.sortBy("k")
    rows = []
    for each entry in sorted
        rows.push(entry.row)
    end for
    msWriteFile(xtreamIndexPath(kind), FormatJson({version: 2, scope: source.scope, built: now, rows: rows}))
    return {ok: true, changed: true}
end function

function xtreamIndexGet(url as string) as dynamic
    response = msHttp("GET", url, {"Accept": "application/json"}, "", 20000)
    if response.status <> 200 or len(response.body) > 4194304 then return invalid
    return response.data
end function
