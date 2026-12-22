' The Library screen without a device, for the MediaHub suites. test.mjs leaves the parts below out of
' the screen's files; runTask here queues the request instead of starting a task.

' ---- Stand-in servers ----

function playlistRow(id as integer, name as string, year as dynamic, rating as dynamic, tmdbId = invalid as dynamic) as object
    return {id: id, name: name, year: year, rating: rating, tmdb_id: tmdbId}
end function

' By name: "Title 00001" on, then the oldest, the newest and the best rated at the end of the alphabet.
' Every 40th title has no year.
function playlistTitles(count as integer) as object
    rows = []
    for i = 1 to count
        year = 1950 + (i mod 60)
        if i mod 40 = 0 then year = invalid
        rows.push(playlistRow(i, "Title " + right("00000" + i.toStr(), 5), year, "5.0"))
    end for
    rows.push(playlistRow(90001, "Zulu Best", 1980, "9.9"))
    rows.push(playlistRow(90002, "Zulu Newest", 2026, invalid, "777"))
    rows.push(playlistRow(90003, "Zulu Oldest", 1901, ""))
    return rows
end function

function queryValue(url as string, name as string) as string
    found = CreateObject("roRegex", "[?&]" + name + "=([^&]*)", "").match(url)
    if found.count() < 2 then return ""
    return found[1]
end function

' Dispatcharr's answers as its code gives them: name, year and created_at sort, anything else is
' ignored without an error; "-year" lists titles with no year first and "year" lists them last.
function requestJson(url as string, body = invalid as dynamic, bearer = "" as string, method = "GET" as string) as dynamic
    m.playlistUrls.push(url)
    page = queryValue(url, "page").toInt()
    if m.failPage = m.playlistUrls.count() then return invalid
    size = queryValue(url, "page_size").toInt()
    order = queryValue(url, "ordering")
    if m.playlistDown = true then return invalid
    if m.letterRows <> invalid then return letterPage(page, size, order)
    if order = "name,created_at" then order = "name"
    if order = "-name,-created_at" then order = "-name"
    if m.serverIgnoresYear = true and instr(1, order, "year") > 0 then order = "name"
    cacheKey = order + "|" + queryValue(url, "year_gte")
    if m.sorted[cacheKey] = invalid then m.sorted[cacheKey] = serverOrder(m.playlistRows, order, queryValue(url, "year_gte") <> "")
    rows = m.sorted[cacheKey]
    out = []
    for i = (page - 1) * size to page * size - 1
        if i < rows.count() then out.push(rows[i])
    end for
    following = invalid
    if page * size < rows.count() then following = "more"
    return {count: rows.count(), next: following, results: out}
end function

' A playlist too big to list: 4,000 titles under every letter but Q, X, Y and Z, made as they are asked
' for. 88,000 in all.
function letterPage(page as integer, size as integer, order as string) as object
    letters = "ABCDEFGHIJKLMNOPRSTUVW"
    total = len(letters) * 4000
    out = []
    for i = (page - 1) * size to page * size - 1
        if i < total
            at = i
            if left(order, 1) = "-" then at = total - 1 - i
            out.push(playlistRow(at + 1, mid(letters, at \ 4000 + 1, 1) + "itle " + right("0000" + ((at mod 4000) + 1).toStr(), 4), 2001, "5.0"))
        end if
    end for
    if out.count() = 0 then return invalid
    following = invalid
    if page * size < total then following = "more"
    return {count: total, next: following, results: out}
end function

function serverOrder(rows as object, order as string, datedOnly as boolean) as object
    dated = []
    undated = []
    for each row in rows
        if row.year = invalid then undated.push(row) else dated.push(row)
    end for
    out = []
    if order = "year,name" or order = "-year,name"
        groups = {}
        for each row in dated
            name = row.year.toStr()
            if groups[name] = invalid then groups[name] = []
            groups[name].push(row)
        end for
        years = groups.keys()
        years.sort()
        if order = "-year,name"
            years.reverse()
            if not datedOnly then out.append(undated)
        end if
        for each year in years
            out.append(groups[year])
        end for
        if order = "year,name" and not datedOnly then out.append(undated)
        return out
    end if
    out.append(rows)
    if order = "-name" then out.reverse()
    return out
end function

function requestPages(path as string) as dynamic
    return invalid
end function

' Plex: one movie library, in the order its "sort" names.
function msHttp(method as string, url as string, headers as object, body = "" as string, timeoutMs = 12000 as integer) as object
    if instr(1, url, "http://emby.test/emby/") = 1 then return embyAnswer(url, "emby")
    if instr(1, url, "http://jellyfin.test/") = 1 then return embyAnswer(url, "jellyfin")
    data = {MediaContainer: {Directory: [{key: "1", type: "movie", title: "Films"}]}}
    if m.plexListDown = true then return {status: 0, data: invalid, headers: [], body: ""}
    if instr(1, url, "/all?") > 0
        m.plexUrls.push(url)
        if m.plexDown = true then return {status: 0, data: invalid, headers: [], body: ""}
        start = queryValue(url, "X-Plex-Container-Start").toInt()
        size = queryValue(url, "X-Plex-Container-Size").toInt()
        rows = m.plexOrders[queryValue(url, "sort")]
        if rows = invalid then rows = m.plexOrders["title"]
        page = []
        for i = start to start + size - 1
            if i < rows.count() then page.push(rows[i])
        end for
        data = {MediaContainer: {Metadata: page}}
    end if
    return {status: 200, data: ParseJson(FormatJson(data)), headers: [], body: ""}
end function

function msHttpAll(jobs as object, timeoutMs = 12000 as integer) as object
    out = []
    for each job in jobs
        out.push(msHttp(job.method, job.url, job.headers, "", timeoutMs))
    end for
    return out
end function

' Emby: one movie library with the same number as Plex's, sorted as "SortBy" says. It files "The" and
' "A" under the next word, and lists titles with no year as year 0. Jellyfin does the same.
function embyAnswer(url as string, server as string) as object
    m[server + "Urls"].push(url)
    down = m[server + "Down"]
    if down = "all" or (down = "items" and instr(1, url, "/Items?") > 0) then return {status: 0, data: invalid, headers: [], body: ""}
    if instr(1, url, "Views?") > 0 then return {status: 200, data: {Items: [{Id: "1", Name: "Films", CollectionType: "movies"}]}, headers: [], body: ""}
    if queryValue(url, "ParentId") <> "1" then return {status: 404, data: invalid, headers: [], body: ""}
    order = server + queryValue(url, "SortBy") + queryValue(url, "SortOrder")
    if m.embySorted[order] = invalid
        rows = []
        for each row in m[server + "Rows"]
            key = lcase(row.Name)
            if left(key, 4) = "the " then key = mid(key, 5)
            if left(queryValue(url, "SortBy"), 14) = "ProductionYear" then key = (10000 + msNumber(row.ProductionYear)).toStr() + key
            rows.push({key: key, row: row})
        end for
        rows.sortBy("key")
        if queryValue(url, "SortOrder") = "Descending" then rows.reverse()
        m.embySorted[order] = rows
    end if
    rows = m.embySorted[order]
    start = queryValue(url, "StartIndex").toInt()
    page = []
    for i = start to start + queryValue(url, "Limit").toInt() - 1
        if i < rows.count() then page.push(rows[i].row)
    end for
    return {status: 200, data: {Items: page, TotalRecordCount: rows.count()}, headers: [], body: ""}
end function

function embyRow(id as string, name as string, year as integer, tmdbId = "" as string) as object
    row = {Id: id, Name: name, Type: "Movie"}
    if year > 0 then row.ProductionYear = year
    if tmdbId <> "" then row.ProviderIds = {Tmdb: tmdbId}
    return row
end function

function msAppVersion() as string
    return "0"
end function

function msReadFile(path as string) as string
    return msText(m.files[path])
end function

function msWriteFile(path as string, text as string) as boolean
    m.files[path] = text
    return true
end function

function plexRow(key as string, title as string, year as integer, rating as float, tmdbId = "" as string) as object
    row = {ratingKey: key, type: "movie", title: title}
    if year > 0 then row.year = year
    if rating > 0 then row.audienceRating = rating
    if tmdbId <> "" then row.Guid = [{id: "tmdb://" + tmdbId}]
    return row
end function

' ---- The screen ----

sub runTask(slot as string, request as object)
    m.pending = {slot: slot, request: request}
end sub

' A node per card on every page would take the suite minutes; what is shown is read from shownGrid.
function cardNode(parent as object, card as object) as object
    return invalid
end function

sub drawLibBar()
end sub

sub drawGenres()
end sub

' Runs what the screen asked for until it asks for nothing more; how many reads it took.
function pump() as integer
    reads = 0
    while m.pending <> invalid
        request = m.pending.request
        m.pending = invalid
        reads++
        if reads > 400 then stop
        m.top.request = {token: "list:1", role: "admin"}
        m.serverKept = invalid
        ' Each request has a task of its own.
        m.ahead = invalid
        m.embyViews = invalid
        m.plexSections = invalid
        m.silent = invalid
        m.away = invalid
        if request.op = "letter" then result = opLetter(request) else result = opLibrary(request)
        result.op = request.op
        m.grid.jumpToItem = -1
        onList(result)
        if m.grid.jumpToItem >= 0 then m.grid.itemFocused = m.grid.jumpToItem
    end while
    return reads
end function

sub openLibrary(sort as string, withPlex = false as boolean)
    tRegistryReset()
    store = {clientId: "c", libSort: {movie: sort}}
    if withPlex
        store.plexToken = "t"
        store.serverId = "s"
        store.serverUri = "http://plex.test"
        store.serverToken = "t"
    end if
    if m.withEmby = true then store.emby = {id: "8d3c", name: "Home", address: "http://emby.test", token: "t", userId: "u", userName: "alex"}
    if m.withJellyfin = true then store.jellyfin = {id: "7c1d", name: "Home", address: "http://jellyfin.test", token: "t", userId: "u", userName: "alex"}
    msStoreWrite(store)
    m.store = msStoreRead()
    msNamesUse(m.store)
    m.embyUrls = []
    m.embySorted = {}
    m.embyDown = ""
    m.jellyfinUrls = []
    m.jellyfinDown = ""
    m.playlistUrls = []
    m.plexUrls = []
    m.sorted = {}
    m.pending = invalid
    m.files = {}
    m.serverKept = invalid
    m.letterRows = invalid
    m.playlistDown = false
    m.plexDown = false
    m.plexListDown = false
    m.gridAt = 0
    m.gridFilling = false
    m.jumpNote = ""
    m.failPage = -1
    m.serverIgnoresYear = false
    m.top = {active: true, config: {baseUrl: "http://playlist.test", apiKey: "k", role: "admin"}, playlist: {baseUrl: "http://playlist.test", apiKey: "k"}, request: {token: "list:1"}, cancelRequested: false}
    m.global = {authHeaderMode: "", httpUserAgent: ""}
    m.view = "browse"
    m.sub = "library"
    m.kind = "movie"
    m.query = ""
    m.listCard = invalid
    m.libraries = {}
    m.shelfAge = {}
    m.providers = {}
    m.providerFor = {}
    m.plexIndex = {}
    m.categoryFor = invalid
    m.hiddenView = invalid
    m.shownGrid = []
    m.tasks = {}
    m.downloads = invalid
    m.wantLetter = invalid
    m.wantContent = false
    no = function() as boolean
        return false
    end function
    m.rows = {visible: false, content: invalid, hasFocus: no, setFocus: invalid}
    m.grid = {visible: true, content: invalid, itemFocused: 0, jumpToItem: -1, hasFocus: no, setFocus: function(on as boolean) as boolean
        return on
    end function}
    m.kinds = {active: false}
    m.subs = {active: true}
    m.status = {text: "", translation: [0, 0]}
    m.credit = {translation: [0, 0], visible: false}
    m.creditText = {text: ""}
    m.libHeader = {visible: false}
    m.libTitle = {text: "", localBoundingRect: function() as object
        return {width: 100}
    end function}
    m.libCount = {text: "", translation: [0, 0], width: 0}
    m.libBar = {translation: [1000, 149], active: false}
    m.genres = {visible: false}
    m.rail = {visible: false, itemSelected: 0}
    m.categoryPicker = {visible: false}
    showLibrary()
end sub

function shownTitles(count = 0 as integer) as object
    out = []
    for each card in m.shownGrid
        if count = 0 or out.count() < count then out.push(card.title)
    end for
    return out
end function

function shownAt(title as string) as integer
    for i = 0 to m.shownGrid.count() - 1
        if m.shownGrid[i].title = title then return i
    end for
    return -1
end function

function noTitleTwice() as boolean
    keys = {}
    for each card in m.shownGrid
        if keys[card.key] <> invalid then return false
        keys[card.key] = true
    end for
    return true
end function

' Reads on to the end of the library, as scrolling does.
sub scrollToEnd()
    while not m.libraries.movie.done
        m.grid.itemFocused = m.shownGrid.count() - 1
        onGridFocused()
        if m.pending = invalid then stop
        pump()
    end while
end sub

' ---- The letter rail over a whole library ----

sub openLetters(sort as string, withPlex = false as boolean)
    openLibrary(sort, withPlex)
    m.letterRows = true
    pump()
end sub

sub pickLetter(letter as string)
    letters = msRailLetters()
    for i = 0 to letters.count() - 1
        if letters[i] = letter then m.rail.itemSelected = i
    end for
    m.grid.jumpToItem = -1
    onRailPicked()
    if m.grid.jumpToItem >= 0 then m.grid.itemFocused = m.grid.jumpToItem
    pump()
end sub

function focusedTitle() as string
    return m.shownGrid[m.grid.itemFocused].title
end function

' Moves to the first or last title shown and reads on, as scrolling does.
sub scrollOnce(up as boolean)
    m.gridFilling = false
    if up then m.grid.itemFocused = 0 else m.grid.itemFocused = m.shownGrid.count() - 1
    title = focusedTitle()
    column = m.grid.itemFocused mod 7
    m.grid.jumpToItem = -1
    onGridFocused()
    pump()
    tEqual(focusedTitle(), title, "the same title stays focused")
    if up and moreAbove(m.libraries.movie) then tEqual(m.grid.itemFocused mod 7, column, "in its column")
end sub

' Every title shown is the one after the last, by number across the letters.
sub checkUnbroken(message as string, down = false as boolean)
    letters = "ABCDEFGHIJKLMNOPRSTUVW"
    last = invalid
    for each card in m.shownGrid
        at = (instr(1, letters, left(card.title, 1)) - 1) * 4000 + right(card.title, 4).toInt()
        if last <> invalid
            wanted = last + 1
            if down then wanted = last - 1
            if at <> wanted
                tEqual(at, wanted, message)
                return
            end if
        end if
        last = at
    end for
    tCheck(true, message)
end sub
