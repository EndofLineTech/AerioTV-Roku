' MediaServerTask's browsing ops against canned answers: For You, Library, holiday collections,
' search, studios, a title page, requests, the playlist's categories, the Xtream title index and
' Browse art. The playlist's own reads (requestJson, requestPages) are stood in for below.

sub main()
    xtreamIndexTests()
    playlistTests()
    homeTests()
    homeChildTests()
    readyOpTests()
    libraryTests()
    categoryTests()
    collectionTests()
    searchTests()
    brandTests()
    titleTests()
    requestTests()
    plexIndexTests()
    mergeTests()
    artTests()
    tDone("MediaServerTaskBrowse")
end sub

' ---- Harness ----

function plexStore() as object
    return {clientId: "client-1", plexToken: "fake-account-token", plexUser: "testuser", serverId: "srv-1", serverName: "Basement", serverUri: "http://plex.test:32400", serverToken: "fake-server-token"}
end function

function seerrStore() as object
    store = plexStore()
    store.seerrUrl = "http://seerr.lan:5055"
    store.seerrCookie = "connect.sid=s"
    return store
end function

sub resetTask(store as object, role = "admin" as string)
    tRegistryReset()
    tHttpReset()
    if store.count() > 0 then msStoreWrite(store)
    m.top = {request: {role: role, token: 3}, playlist: invalid, cancelRequested: false, result: invalid, partial: invalid}
    m.store = msStoreRead()
    m.signedInAgain = invalid
    m.seerrBaseChecked = invalid
    m.xtreamRows = invalid
    m.global = invalid
    m.tJsonUrls = []
    m.tPagesFail = false
end sub

function xtreamPlaylist() as object
    return {xtream: true, scope: "xt-account", baseUrl: "http://xt.test", username: "u", password: "p"}
end function

function dispatcharrPlaylist() as object
    return {baseUrl: "http://playlist.test/", apiKey: "fake-playlist-key"}
end function

sub xtreamRoutes()
    tRoute("GET", "action=get_vod_categories", 200, tFixture("xtream-categories"))
    tRoute("GET", "action=get_vod_streams", 200, tFixture("xtream-streams"))
end sub

' Builds the Xtream index, as the hub does before searching it.
sub buildXtreamIndex()
    xtreamRoutes()
    opXtreamIndex({kind: "movie"})
    m.xtreamRows = invalid
end sub

' The playlist (Dispatcharr) reads, recorded so a test can see what was asked.
function requestJson(url as string, body = invalid as dynamic, bearer = "" as string, method = "GET" as string) as dynamic
    m.tJsonUrls.push(url)
    m.failure = ""
    if instr(1, url, "/api/vod/movies/501/") > 0 then return tFixture("dispatcharr-movies").results[0]
    if instr(1, url, "/api/vod/movies/?") > 0 then return tFixture("dispatcharr-movies")
    if instr(1, url, "/api/vod/series/?") > 0 then return {count: 1, next: invalid, results: [{id: 601, name: "Prairie Doctors", year: 2019, tmdb_id: 900201}]}
    m.failure = "not found"
    return invalid
end function

function requestPages(path as string) as dynamic
    if m.tPagesFail then return invalid
    if path = "/api/m3u/accounts/" then return tFixture("dispatcharr-accounts")
    if instr(1, path, "/api/vod/categories/") = 1 then return tFixture("dispatcharr-categories")
    return invalid
end function

function cardTitles(cards as object) as object
    out = []
    for each card in cards
        out.push(card.title)
    end for
    return out
end function

function rowTitles(rows as object) as object
    out = []
    for each row in rows
        out.push(row.title)
    end for
    return out
end function

function rowNamed(rows as object, title as string) as dynamic
    for each row in rows
        if row.title = title then return row
    end for
    return invalid
end function

' Plex answers with every title added within the last day, so New in Your Library is never stale.
function recentMovies() as object
    data = tFixture("plex-movies")
    now = CreateObject("roDateTime").asSeconds()
    i = 0
    for each item in data.MediaContainer.Metadata
        i++
        item.addedAt = now - i * 3600
    end for
    return data
end function

sub plexLibraryRoutes()
    tRoute("GET", "/library/sections", 200, tFixture("plex-sections"))
    tRoute("GET", "/all?type=1", 200, tFixture("plex-movies"))
    tRoute("GET", "/all?type=2", 200, tFixture("plex-shows"))
    tRoute("GET", "/library/metadata/", 200, tFixture("plex-movies"))
    tRoute("GET", "/library/onDeck", 200, tFixture("plex-ondeck"))
    tRoute("GET", "/similar", 200, tFixture("plex-movies"))
    tRoute("GET", "/recentlyAdded", 200, recentMovies())
end sub

sub seerrRoutes()
    tRoute("GET", "/api/v1/discover/", 200, tFixture("seerr-page"))
    tRoute("GET", "/api/v1/auth/me", 200, tFixture("seerr-me"))
    tRoute("GET", "/api/v1/request?", 200, tFixture("seerr-requests"))
    tRoute("GET", "/api/v1/movie/", 200, tFixture("seerr-movie"))
    tRoute("GET", "/api/v1/tv/", 200, tFixture("seerr-tv"))
    ready = tFixture("seerr-movie")
    ready.id = 900110
    ready.title = "Glass Orchard"
    ready.mediaInfo = {status: 5, ratingKey: "110"}
    tRoute("GET", "/api/v1/movie/900110", 200, ready)
    declined = tFixture("seerr-movie")
    declined.id = 900113
    declined.title = "Ten Below Zero"
    declined.mediaInfo = invalid
    tRoute("GET", "/api/v1/movie/900113", 200, declined)
    ' Last, so it wins over the title routes above.
    tRoute("GET", "/recommendations", 200, tFixture("seerr-page"))
end sub

' ---- Xtream index ----

sub xtreamIndexTests()
    resetTask(plexStore())
    tEqual(opXtreamIndex({kind: "movie"}), {ok: false}, "not an Xtream playlist")
    m.top.playlist = xtreamPlaylist()
    tEqual(opXtreamIndex({kind: "movie"}), {ok: false}, "the categories could not be read")
    xtreamRoutes()
    tEqual(opXtreamIndex({kind: "movie"}), {ok: true, changed: true}, "the index is built")
    tCheck(instr(1, tRequests("get_vod_streams")[0].url, "category_id=10") > 0, "one category at a time")
    stored = ParseJson(msReadFile(xtreamIndexPath("movie")))
    tEqual(xtreamIndexPath("series"), "cachefs:/media-xtream-series.json", "kept per kind in the cache")
    tEqual(stored.scope, "xt-account", "for this sign-in")
    names = []
    for each row in stored.rows
        names.push(row[1])
    end for
    tEqual(names, ["Amélie (2001)", "EN - A Christmas Carol (1984)", "Gingerbread Street", "Northern Static"], "each title once, by name")
    tEqual(stored.rows[0], ["amelie", "Amélie (2001)", 2001, "9002", "", "https://xt.example.test/2.png", 0], "clean name, year from the name, cover for poster, no TMDB id")
    tEqual(stored.rows[2][2], 2023, "year from the release date")
    tEqual(stored.rows[3][4], "900102", "TMDB id")
    tEqual(opXtreamIndex({kind: "movie"}), {ok: true, changed: false}, "rebuilt only once a day")
    m.top.playlist.scope = "other-account"
    tEqual(opXtreamIndex({kind: "movie"}).changed, true, "or when the sign-in changes")
    rows = xtreamIndexRows("movie")
    tEqual(rows.count(), 4, "rows read back")
    tEqual(xtreamIndexRows("movie").count(), 4, "and remembered")
    m.xtreamRows = invalid
    m.top.playlist.scope = "someone-else"
    tEqual(xtreamIndexRows("movie").count(), 0, "another sign-in's index is not used")
    m.xtreamRows = invalid
    m.top.playlist.scope = "other-account"
    found = xtreamIndexSearch("movie", "4K | Amélie")
    tEqual(found.count(), 1, "searched by clean name")
    tEqual(found[0].key, "playlist:9002", "a playlist card")
    tEqual(found[0].badge, "In Playlist", "badged")
    tEqual(xtreamIndexSearch("movie", "!!"), [], "nothing to search for")
    tEqual(cardTitles(xtreamIndexPage("movie", 1, 2)), ["EN - A Christmas Carol (1984)", "Gingerbread Street"], "a page of the index")
    tEqual(xtreamIndexPage("movie", 3, 60).count(), 1, "the last page")
    tCheck(not xtreamIndexCapped("movie"), "the whole playlist fits")
    rows = [["a", "A", 2001, "1", "", "", 5.5], ["b", "B", 0, "2", "", "", 0], ["c", "C", 2020, "3", "", "", 9.0], ["d", "D", 2001, "4", "", "", 5.5]]
    names = {}
    for each sort in ["titleAsc", "titleDesc", "yearDesc", "yearAsc", "ratingDesc"]
        names[sort] = ""
        for each row in xtreamIndexOrder(rows, sort)
            names[sort] = names[sort] + row[1]
        end for
    end for
    tEqual(names, {titleAsc: "ABCD", titleDesc: "DCBA", yearDesc: "CADB", yearAsc: "ADCB", ratingDesc: "CADB"}, "the index in every order, ties A to Z, no year or rating last")
    m.xtreamRows = {movie: rows}
    tCheck(xtreamIndexRated("movie"), "an index with ratings")
    tEqual(cardTitles(xtreamIndexPage("movie", 0, 2, "ratingDesc")), ["C", "A"], "a page by rating")
    tEqual(xtreamIndexPage("movie", 0, 1, "ratingDesc")[0].rating, 9.0, "with its rating")
    source = {id: "playlist", offset: 0, page: 1, done: false, buffer: []}
    playlistBatch("movie", source, "yearAsc")
    tEqual(cardTitles(source.buffer), ["A", "D", "C", "B"], "the playlist's batch by year")
    ' An index kept before ratings were: A to Z, and marked so.
    m.xtreamRows = {movie: [["a", "A", 2001, "1", "", ""], ["b", "B", 2002, "2", "", ""]]}
    tCheck(not xtreamIndexRated("movie"), "an index without ratings")
    source = {id: "playlist", offset: 0, page: 1, done: false, buffer: []}
    playlistBatch("movie", source, "ratingDesc")
    playlistBatch("movie", source, "ratingDesc")
    tCheck(source.last = true, "goes last")
    tEqual(cardTitles(source.buffer), ["A", "B"], "by name")
    m.xtreamRows = invalid
    tEqual(xtreamIndexCard("series", ["x", "X", 0, "1", "", ""]).kind, "series", "a series card")
    tEqual(xtreamIndexGet("http://xt.test/none"), invalid, "a failed read")
    tRoute("GET", "action=get_vod_streams", 200, [])
    m.top.playlist.scope = "third"
    tEqual(opXtreamIndex({kind: "movie"}), {ok: false}, "no titles is not an index")
    m.top.cancelRequested = true
    tEqual(opXtreamIndex({kind: "series"}), {ok: false}, "a cancelled build")
end sub

' ---- Playlist (Dispatcharr) reads ----

sub playlistTests()
    resetTask(plexStore())
    tEqual(playlistCards("movie", "x"), [], "no playlist")
    m.top.playlist = dispatcharrPlaylist()
    tEqual(playlistCards("movie", ""), [], "nothing to search for")
    cards = playlistCards("movie", "Glass Orchard")
    tEqual(m.tJsonUrls[0], "http://playlist.test/api/vod/movies/?page_size=20&page=1&search=Glass%20Orchard", "the playlist's search")
    tEqual(cards.count(), 3, "rows without an id are left out")
    tEqual(cards[0].poster, "http://playlist.test/api/vod/vodlogos/77/cache/", "the playlist's poster")
    tEqual(cards[0].tmdbId, "900102", "TMDB id")
    tEqual(cards[1].tmdbId, "", "an id of 0 is none")
    tEqual(cards[1].year, 2026, "year from the name")
    tEqual(cards[0].badge, "In Playlist", "badged")
    tCheck(m.more, "more pages")
    playlistCards("movie", "Glass", 100, 2, "3")
    tEqual(m.tJsonUrls[1], "http://playlist.test/api/vod/movies/?page_size=100&page=2&search=Glass&m3u_account=3", "one provider's copies, a bigger page")
    tEqual(m.timeout, 10000, "a bigger page waits longer")
    playlistCards("movie", "Glass", 20, 1, "abc")
    tCheck(instr(1, m.tJsonUrls[2], "m3u_account") = 0, "a provider id must be a number")
    tEqual(playlistCards("series", "Nothing")[0].kind, "series", "series search")
    tEqual(dispatcharrCards("movie", "x=1").count(), 3, "a page of the playlist")
    tEqual(playlistCardsFrom("movie", "x"), [], "not a page")
    tEqual(playlistMatch(msCard({kind: "movie", title: "Northern Static (2023)", year: 2023})).playlistId, "501", "a title found on the playlist by name and year")
    last = m.tJsonUrls[m.tJsonUrls.count() - 1]
    tCheck(instr(1, last, "search=Northern%20Static") > 0 and instr(1, last, "2023") = 0, "searched without the year: " + last)
    tEqual(playlistMatch(msCard({kind: "movie", title: "Northern Static", year: 0})), invalid, "a name needs a year")
    m.top.playlist = xtreamPlaylist()
    buildXtreamIndex()
    tEqual(playlistCards("movie", "gingerbread").count(), 1, "an Xtream search uses the index")
    tEqual(playlistCards("movie", "gingerbread", 20, 2).count(), 0, "the index has one page per search")
    ' Titles in progress on this Roku, with the playlist's posters.
    resetTask(plexStore())
    progress = [{kind: "movie", id: "501", title: "Northern Static", position: 600, duration: 6000}]
    tEqual(playlistProgressCards({kind: "movie", progress: progress})[0].poster, "", "no playlist, no poster")
    m.top.playlist = dispatcharrPlaylist()
    card = playlistProgressCards({kind: "movie", progress: progress})[0]
    tEqual(card.poster, "http://playlist.test/api/vod/vodlogos/77/cache/", "the playlist's poster")
    tEqual(card.tmdbId, "900102", "and TMDB id")
    tEqual(card.year, 2023, "and year")
    tEqual(m.tJsonUrls[0], "http://playlist.test/api/vod/movies/501/", "read by id")
    tEqual(playlistProgressCards({kind: "series", progress: progress}), [], "no shows in progress")
    ' The playlist's providers for the search pills.
    tEqual(playlistProviders(), [{id: "1", name: "Alpha"}, {id: "2", name: "Beta"}], "active providers, not custom")
    m.tPagesFail = true
    tEqual(playlistProviders(), invalid, "the providers could not be read")
    m.top.playlist = xtreamPlaylist()
    tEqual(playlistProviders(), [], "Xtream has no providers")
    ' Several searches at once: with no playlist, or Xtream's index; first pages only.
    m.top.playlist = invalid
    none = playlistSearchBatch([{kind: "movie", query: "a", pageSize: 20, page: 1}])
    tEqual(none, [{cards: [], more: false, answered: false}], "no playlist answers nothing")
    m.top.playlist = xtreamPlaylist()
    buildXtreamIndex()
    batch = playlistSearchBatch([{kind: "movie", query: "northern", pageSize: 25, page: 1}, {kind: "movie", query: "northern", pageSize: 100, page: 2}])
    tEqual(batch[0].cards.count(), 1, "the index answers a first page")
    tCheck(batch[0].answered and not batch[1].answered, "a deeper page is not asked of the index")
    hits = playlistMatchBatch([msCard({kind: "movie", title: "Northern Static (2023)", year: 2023}), msCard({kind: "movie", title: "Nothing", year: 2000})])
    tEqual(hits[0].playlistId, "9001", "a title matched on the playlist")
    tEqual(hits[1], invalid, "a miss")
    tEqual(m.batchAnswered, [true, true], "both searches answered")
end sub

' ---- For You ----

function homeRequest(kind as string) as object
    return {op: "home", kind: kind, role: "admin", token: 3, matchCache: {}, saved: [], progress: [{kind: "movie", id: "9003", title: "Gingerbread Street", position: 600, duration: 6000}]}
end function

sub homeTests()
    store = seerrStore()
    store.watchlist = [{kind: "movie", title: "Signal and Noise", year: 2025, tmdbId: "900108", poster: "", ratingKey: "", playlistId: ""}]
    store.board = {waiting: [], ready: [{kind: "movie", title: "Copper Canyon", year: 2017, tmdbId: "900109", key: "movie:900109", readyAt: 1}], dismissed: []}
    resetTask(store)
    m.top.playlist = xtreamPlaylist()
    buildXtreamIndex()
    plexLibraryRoutes()
    seerrRoutes()
    tRoute("GET", "discover.provider.plex.tv/library/sections/watchlist/all", 200, tFixture("plex-watchlist"))
    request = homeRequest("movie")
    m.top.request = request
    result = opHome(request)
    tCheck(result.ok, "For You")
    tEqual(rowTitles(result.rows), ["Continue Watching", "Ready to Watch", "Recommended for You", "Trending Movies", "Popular Movies", "Upcoming Movies", "New in Your Library", "Watchlist", "My Requests"], "every row, in the other apps' order")
    tEqual(rowTitles(m.top.partial.rows), rowTitles(result.rows), "the last partial is the whole page")
    tEqual(m.top.partial.token, 3, "partials carry the request's token")
    going = rowNamed(result.rows, "Continue Watching").cards
    tEqual(cardTitles(going), ["Northern Static", "Gingerbread Street"], "Plex's and the playlist's, one from each")
    tEqual(going[0].rating, 0.0, "no rating on Continue Watching")
    tEqual(going[0].badge, "Plex + Playlist", "the Plex title found on the playlist too")
    tEqual(going[1].playlistId, "9003", "the playlist's title")
    tEqual(cardTitles(rowNamed(result.rows, "Ready to Watch").cards), ["Copper Canyon"], "ready to watch")
    recommended = rowNamed(result.rows, "Recommended for You").cards
    tEqual(cardTitles(recommended), ["The Harbour Light", "Orbit Below", "Paper Planets", "Ten Below Zero", "Last Train to Lakeside"], "library and request server suggestions in turn, each title once")
    for each card in recommended
        tCheck(card.key <> going[0].key, "nothing already in Continue Watching")
    end for
    tCheck(instr(1, tRequests("/recommendations")[0].url, "/movie/900102/recommendations") > 0, "suggestions like what was watched")
    recent = rowNamed(result.rows, "New in Your Library").cards
    tEqual(recent.count(), 4, "titles Plex added this month, each once across libraries")
    tEqual(recent[0].badge, "New", "tagged New after every other mark")
    tEqual(recent[0].subtitle, "", "no episode line")
    watch = rowNamed(result.rows, "Watchlist").cards
    tEqual(cardTitles(watch), ["Signal and Noise"], "this Roku's watchlist; Plex watchlist titles nobody can play are dropped")
    requests = rowNamed(result.rows, "My Requests").cards
    tEqual(requests.count(), 3, "this profile's movie requests")
    tEqual(requests[0].badge, "Ready", "the request's note")
    tEqual(requests[2].badge, "Declined", "a declined one")
    tCheck(requests[1].minutesLeft > 0, "with time left on a download")
    tCheck(result.matchCache.count() > 0, "playlist matches are kept for the next refresh")
    tEqual(result.message, "", "no ready notice")
    ' The next refresh answers from the kept matches without searching again.
    request.matchCache = result.matchCache
    again = opHome(request)
    tEqual(rowNamed(again.rows, "Continue Watching").cards[0].playlistId, "9001", "a remembered match")
    ' Shows.
    resetTask(seerrStore())
    plexLibraryRoutes()
    seerrRoutes()
    request = homeRequest("series")
    m.top.request = request
    shows = opHome(request)
    tEqual(rowNamed(shows.rows, "Continue Watching").cards[0].title, "Prairie Doctors", "an episode stands for its show")
    tCheck(rowNamed(shows.rows, "Trending TV Shows") <> invalid, "TV Shows rows")
    tCheck(instr(1, tRequests("/discover/tv")[0].url, "/discover/tv?page=1") > 0, "popular shows")
end sub

sub homeChildTests()
    resetTask(seerrStore(), "child")
    plexLibraryRoutes()
    seerrRoutes()
    request = homeRequest("movie")
    request.role = "child"
    m.top.request = request
    result = opHome(request)
    tEqual(rowTitles(result.rows), ["Continue Watching", "Recommended for You", "New in Your Library"], "a child sees no request rows")
    tEqual(tRequests("seerr.lan").count(), 0, "and the request server is not asked")
    resetTask({clientId: "c"})
    m.top.request = homeRequest("movie")
    tEqual(opHome(m.top.request).rows.count(), 1, "nothing but the playlist's progress without servers")
    tEqual(publishRows([]), invalid, "publishRows is a sub")
    m.top.cancelRequested = true
    m.top.partial = invalid
    publishRows([{title: "x", cards: []}])
    publishCards([msCard({})])
    tEqual(m.top.partial, invalid, "a cancelled task publishes nothing")
    m.top.cancelRequested = false
    publishCards([])
    tEqual(m.top.partial, invalid, "no cards, nothing to publish")
    rows = []
    addRow(rows, "Empty", [])
    tEqual(rows.count(), 0, "an empty row is not added")
end sub

sub readyOpTests()
    store = seerrStore()
    store.board = {waiting: ["movie:900110"], ready: [], dismissed: []}
    resetTask(store)
    seerrRoutes()
    result = opReady()
    tEqual(result, {ok: true, message: "Glass Orchard is ready to watch"}, "a waiting request arrived")
    board = msStoreRead().board
    tEqual(board.ready[0].key, "movie:900110", "on the board")
    tEqual(board.waiting, ["movie:900111", "series:900205"], "what is still waiting")
    tEqual(opReady().message, "", "announced once")
    tCheck(instr(1, tRequests("/request?")[0].url, "take=100&") > 0, "as many requests as the other apps read")
    ' A 4K request goes by the 4K copy: the usual one already there is not its arrival.
    store.board = {waiting: ["movie:900110"], ready: [], dismissed: []}
    resetTask(store)
    seerrRoutes()
    tRoute("GET", "/api/v1/request?", 200, {results: [{id: 7, status: 2, type: "movie", is4k: true, media: {tmdbId: 900110, status: 5, status4k: 3, ratingKey: "110"}}]})
    tEqual(opReady().message, "", "the 4K copy has not come")
    tEqual(msStoreRead().board.waiting, ["movie:900110"], "still waiting for it")
    tRoute("GET", "/api/v1/request?", 200, {results: [{id: 7, status: 2, type: "movie", is4k: true, media: {tmdbId: 900110, status: 5, status4k: 5, ratingKey: "110"}}]})
    tEqual(opReady().message, "Glass Orchard is ready to watch", "and is announced when it does")
    ' My Requests shows how the 4K copy stands.
    resetTask(seerrStore())
    seerrRoutes()
    tRoute("GET", "/api/v1/request?", 200, {results: [{id: 7, status: 2, type: "movie", is4k: true, media: {tmdbId: 900110}}]})
    tRoute("GET", "/api/v1/movie/900110", 200, {id: 900110, title: "Glass Orchard", mediaInfo: {status: 5, status4k: 3, ratingKey: "110", downloadStatus4k: [{size: 100, sizeLeft: 25}]}})
    mine = myRequests("movie")
    tEqual([mine[0].status, mine[0].percent, mine[0].downloading], [3, 75, true], "the 4K copy coming down, not the usual one already there")
    resetTask(plexStore())
    tEqual(opReady(), {ok: true, message: ""}, "no request server")
    resetTask(seerrStore())
    tEqual(opReady(), {ok: true, message: ""}, "the request server cannot be reached")
    tRoute("GET", "/api/v1/auth/me", 200, tFixture("seerr-me"))
    tRoute("GET", "/api/v1/request?", 500, {})
    tEqual(opReady(), {ok: true, message: ""}, "requests could not be read")
    ' A ready title whose details cannot be read stays waiting.
    resetTask(store)
    tRoute("GET", "/api/v1/auth/me", 200, tFixture("seerr-me"))
    tRoute("GET", "/api/v1/request?", 200, tFixture("seerr-requests"))
    tEqual(opReady().message, "", "no details, no notice")
    tCheck(msKeySet(msStoreRead().board.waiting).doesExist("movie:900110"), "still waiting")
    ' My Requests leaves out declined requests the profile cleared.
    store.board = {dismissed: ["movie:900113"]}
    resetTask(store)
    seerrRoutes()
    tEqual(cardTitles(myRequests("movie")).count(), 2, "a cleared declined request is left out")
    tEqual(myRequests("series").count(), 1, "shows")
    resetTask(seerrStore())
    tEqual(myRequests("movie"), [], "no account")
    tEqual(downloadMinutesLeft(tFixture("seerr-movie")) > 1000, true, "minutes until a far-off finish")
    tEqual(downloadMinutesLeft({mediaInfo: {downloadStatus: [{estimatedCompletionTime: "2000-01-01T00:00:00Z"}]}}), 0, "a finish already past")
    tEqual(downloadMinutesLeft({mediaInfo: {downloadStatus: [{}]}}), 0, "no estimate")
    tEqual(downloadMinutesLeft(invalid), 0, "no download")
    entry = {kind: "movie", title: "Copper Canyon", year: 2017, tmdbId: "900109", key: "movie:900109", readyAt: 1}
    card = storedCard(entry)
    tEqual(card.key, "movie:900109", "a stored card is keyed again")
    tCheck(not card.doesExist("readyAt"), "without the board's time")
    tEqual(card.badge, "Request", "and badged")
end sub

' ---- Library ----

sub libraryTests()
    store = plexStore()
    store.disabledLibraries = ["4"]
    resetTask(store)
    plexLibraryRoutes()
    m.top.playlist = dispatcharrPlaylist()
    result = opLibrary({kind: "movie"})
    tEqual(result.sources.count(), 2, "one Plex library left on, then the playlist")
    plex = result.sources[0]
    tEqual(plex.id, "1", "the Plex library")
    tEqual(plex.buffer.count(), 4, "its first batch")
    tEqual(plex.offset, 60, "the next batch's start")
    tCheck(instr(1, tRequests("/library/sections/1/all")[0].url, "sort=title") > 0, "by title")
    playlist = result.sources[1]
    tEqual(playlist.page, 2, "the playlist's next page")
    tCheck(not playlist.done, "with more to come")
    tEqual(m.tJsonUrls[0], "http://playlist.test/api/vod/movies/?page_size=60&ordering=name&page=1", "the playlist by name")
    reads = tRequests().count()
    again = opLibrary({kind: "movie", sources: result.sources})
    tEqual(tRequests().count(), reads, "a source with a full buffer is not read again")
    plex.buffer = []
    tRoute("GET", "/library/sections/1/all", 200, {MediaContainer: {Metadata: []}})
    again = opLibrary({kind: "movie", sources: [plex]})
    tCheck(again.sources[0].done, "an empty batch is the end")
    tEqual(again.silent, invalid, "from a Plex that answered")
    ' One source at a time, as the library reads them.
    source = {id: "1", offset: 0, page: 1, done: false, buffer: []}
    plexBatch("movie", source, "titleAsc")
    tCheck(source.done, "Plex has no more")
    tEqual(plexCardsFrom(invalid), [], "no answer, no cards")
    tRoute("GET", "/library/sections/1/all", 500, {})
    source = {id: "1", offset: 0, page: 1, done: false, buffer: []}
    plexBatch("movie", source, "yearDesc")
    tCheck(source.done and source.partial, "a Plex page that fails ends the source, and says so")
    startOver(source)
    tEqual([source.last, source.offset, source.page], [true, 0, 1], "a source read again A to Z")
    source = {id: "playlist", offset: 0, page: 1, done: false, buffer: [], category: "Holiday"}
    playlistBatch("movie", source, "yearDesc")
    tEqual(m.tJsonUrls[m.tJsonUrls.count() - 1], "http://playlist.test/api/vod/movies/?page_size=60&ordering=-year,name&year_gte=1&page=1&category=Holiday", "newest first, dated titles only, in the category")
    source = {id: "playlist", offset: 0, page: 1, done: false, buffer: []}
    playlistYears("movie", source, "yearAsc")
    tCheck(instr(1, m.tJsonUrls[m.tJsonUrls.count() - 1], "ordering=year,name&year_gte=1") > 0, "oldest first")
    source = {id: "playlist", offset: 0, page: 1, done: false, buffer: []}
    playlistRated("movie", source)
    tCheck(source.buffer.count() > 0 or source.last = true, "by rating")
    tCheck(playlistPage("movie", {page: 2}, 60, "name").count() > 0, "a page")
    publishLoaded(200)
    tEqual(m.top.partial.loaded, 200, "how many are in")
    resetTask(plexStore())
    tEqual(opLibrary({kind: "movie"}).silent, [""], "a Plex that did not answer is named, so the screen does not call the library empty")
    ' A playlist category lists that category only.
    resetTask(plexStore())
    plexLibraryRoutes()
    m.top.playlist = dispatcharrPlaylist()
    result = opLibrary({kind: "movie", category: "Holiday Movies"})
    tEqual(result.sources.count(), 1, "the playlist only")
    tCheck(instr(1, m.tJsonUrls[0], "&category=Holiday%20Movies") > 0, "for the category")
    ' Xtream, from the index.
    resetTask(plexStore())
    m.top.playlist = xtreamPlaylist()
    buildXtreamIndex()
    source = {id: "playlist", offset: 0, page: 1, done: false, buffer: []}
    playlistBatch("movie", source)
    tEqual(source.buffer.count(), 4, "the whole index")
    tCheck(source.done, "and done")
    tEqual(opLibrary({kind: "series"}).sources.count(), 1, "shows: the playlist, and no Plex without libraries answering")
    resetTask(plexStore())
    plexLibraryRoutes()
    tEqual(plexLibrary("show").count(), 2, "the show libraries")
    tEqual(plexLibrary("movie").count(), 8, "every movie library")
    tEqual(newInLibrary(plexSectionsOn(), "show").count(), 4, "New in Your Library reads the show libraries")
    old = tFixture("plex-movies")
    for each item in old.MediaContainer.Metadata
        item.addedAt = CreateObject("roDateTime").asSeconds() - 31 * 86400
    end for
    tRoute("GET", "/recentlyAdded", 200, old)
    tEqual(newInLibrary(plexSectionsOn(), "movie").count(), 0, "titles added more than 30 days ago are not new")
end sub

sub categoryTests()
    resetTask(plexStore())
    tEqual(opCategories({kind: "movie"}), {ok: false, kind: "movie", names: []}, "no playlist")
    m.top.playlist = dispatcharrPlaylist()
    result = opCategories({kind: "movie"})
    tEqual(result, {ok: true, kind: "movie", names: ["action", "Holiday"]}, "categories from providers with VOD on, each once, by name")
    m.tPagesFail = true
    tEqual(opCategories({kind: "series"}).ok, false, "the categories could not be read")
    m.top.playlist = xtreamPlaylist()
    tEqual(opCategories({kind: "movie"}).ok, false, "Xtream has none")
end sub

' ---- Holiday collections ----

sub collectionTests()
    resetTask(seerrStore())
    tEqual(opCollection({id: "nope"}), {ok: false, cards: []}, "an unknown collection")
    tRoute("GET", "/library/sections", 200, tFixture("plex-sections"))
    tRoute("GET", "/all?type=1&title=", 200, tFixture("plex-holiday"))
    tRoute("GET", "/api/v1/search/keyword", 200, {results: [{id: 207317, name: "christmas"}]})
    tRoute("GET", "/api/v1/discover/movies?page=1&keywords=207317", 200, tFixture("seerr-page"))
    m.top.playlist = xtreamPlaylist()
    buildXtreamIndex()
    result = opCollection({id: "christmas", token: 3})
    tCheck(result.ok, "the collection")
    titles = cardTitles(result.cards)
    tEqual(titles[0], "The Christmas Rink", "the library's matches first, once")
    tCheck(not titles.join("|").instr("Snow Patrol") >= 0, "a title without a holiday word is left out")
    tEqual(titles[1], "EN - A Christmas Carol (1984)", "then the playlist's")
    tEqual(result.cards.count(), 2 + 3, "then what can be requested")
    tEqual(m.top.partial.cards.count(), result.cards.count(), "the grid filled in as it went")
    tCheck(instr(1, tRequests("/all?type=1&title=")[0].url, "title=christmas") > 0, "searched by the holiday's words")
    resetTask(seerrStore(), "child")
    tRoute("GET", "/library/sections", 200, tFixture("plex-sections"))
    tRoute("GET", "/all?type=1&title=", 200, tFixture("plex-holiday"))
    tEqual(opCollection({id: "christmas"}).cards.count(), 1, "a child gets the library's only")
end sub

' ---- Search ----

sub searchTests()
    resetTask(seerrStore())
    plexLibraryRoutes()
    tRoute("GET", "/api/v1/search?", 200, tFixture("seerr-page"))
    tRoute("GET", "/api/v1/person/31/combined_credits", 200, tFixture("seerr-person-credits"))
    m.top.playlist = dispatcharrPlaylist()
    result = opSearch({kind: "movie", query: "Ada", wantProviders: true})
    tCheck(result.ok, "search")
    tEqual(result.note, "Includes titles with Ada Example", "a person's titles are included")
    tEqual(result.providers.count(), 2, "the provider pills")
    titles = cardTitles(result.cards)
    tEqual(titles[0], "The Harbour Light", "the library first")
    tCheck(result.cards.count() >= 8, "library, playlist, request server and the person's titles")
    seen = {}
    for each card in result.cards
        tCheck(not seen.doesExist(card.key), "each title once: " + card.key)
        seen[card.key] = true
    end for
    tCheck(instr(1, tRequests("/api/v1/search?")[0].url, "query=Ada&page=1") > 0, "the request server's search")
    result = opSearch({kind: "movie", query: "Glass", provider: "1"})
    tEqual(result.note, "", "a provider pill searches only the playlist")
    tCheck(instr(1, m.tJsonUrls[m.tJsonUrls.count() - 1], "m3u_account=1") > 0, "that provider's copies")
    tEqual(result.providers, invalid, "providers only when asked")
    resetTask(seerrStore(), "child")
    plexLibraryRoutes()
    result = opSearch({kind: "series", query: "Prairie"})
    tEqual(cardTitles(result.cards), ["Prairie Doctors", "Kitchen Rescue"], "a child searches the library only")
end sub

sub brandTests()
    resetTask(seerrStore())
    tRoute("GET", "/api/v1/discover/", 200, tFixture("seerr-page"))
    tEqual(opBrand({kind: "movie", id: 2}).cards.count(), 3, "a studio's movies")
    tCheck(instr(1, tRequests("/discover/")[0].url, "/discover/movies/studio/2?page=1") > 0, "from the studio")
    opBrand({kind: "series", id: 213})
    asked = tRequests("/discover/")
    tCheck(instr(1, asked[asked.count() - 1].url, "/discover/tv/network/213?page=1") > 0, "a network's shows")
    resetTask(seerrStore(), "child")
    tEqual(opBrand({kind: "movie", id: 2}), {ok: true, cards: []}, "never for a child")
end sub

' ---- A title ----

sub titleTests()
    resetTask(seerrStore())
    plexLibraryRoutes()
    seerrRoutes()
    tRoute("GET", "/api/v1/search?", 200, tFixture("seerr-page"))
    tRoute("GET", "/all?type=1&title=", 200, {MediaContainer: {Metadata: []}})
    result = opTitle({card: msCard({kind: "movie", title: "Orbit Below", year: 2026})})
    tCheck(result.ok, "a title page")
    card = result.card
    tEqual(card.tmdbId, "900111", "its TMDB id found by name and year")
    tEqual(card.percent, 62, "a download over 2 GB reads its percent")
    tEqual(card.badge, "Downloading 62%", "badged")
    tCheck(card.minutesLeft > 0, "time left")
    tEqual(result.details.minutes, 128, "details from the request server")
    tEqual(result.related.count(), 3, "related titles")
    tEqual(result.movie, invalid, "not on Plex")
    tEqual(opTitle({card: msCard({kind: "movie", title: "Orbit Below", year: 0})}).card.tmdbId, "", "a name without a year is not guessed")
    ' A Plex show without its TMDB id.
    resetTask(seerrStore())
    plexLibraryRoutes()
    seerrRoutes()
    tRoute("GET", "/library/metadata/201", 200, tFixture("plex-shows"))
    tRoute("GET", "/library/metadata/201/allLeaves", 200, tFixture("plex-episodes"))
    tRoute("GET", "/library/metadata/201/similar", 200, tFixture("plex-shows"))
    show = opTitle({card: msCard({kind: "series", title: "Prairie Doctors", ratingKey: "201"})})
    tEqual(show.card.tmdbId, "900201", "the id from Plex")
    tEqual(show.seasons.count(), 3, "seasons from the request server")
    tEqual(show.episodes.count(), 4, "episodes from Plex")
    tEqual(show.nextUp.episode, 1, "the episode Play starts")
    tEqual(show.nextUp.season, 2, "in season two")
    tCheck(instr(1, show.episodes[0].still, "width=400&height=225") > 0, "episode stills")
    tEqual(show.details.seasons, 3, "merged details")
    ' A Plex movie, without a request server.
    resetTask(plexStore())
    plexLibraryRoutes()
    tRoute("GET", "/library/metadata/102", 200, {MediaContainer: {Metadata: [tFixture("plex-movies").MediaContainer.Metadata[1]]}})
    tRoute("GET", "/library/metadata/102/similar", 200, tFixture("plex-movies"))
    movie = opTitle({card: msCard({kind: "movie", title: "Northern Static", year: 2023, tmdbId: "900102", ratingKey: "102"})})
    tEqual(movie.movie.ratingKey, "102", "the file to play")
    tEqual(movie.related.count(), 3, "similar titles from Plex, without itself")
    ' A title found on Plex by name.
    resetTask(plexStore())
    plexLibraryRoutes()
    tRoute("GET", "/library/metadata/101", 200, {MediaContainer: {Metadata: []}})
    found = opTitle({card: msCard({kind: "movie", title: "The Harbour Light", year: 2021, tmdbId: "900101"})})
    tEqual(found.card.ratingKey, "", "a Plex key with no title behind it is dropped")
    m.top.playlist = dispatcharrPlaylist()
    found = opTitle({card: msCard({kind: "movie", title: "Northern Static", year: 2023})})
    tEqual(found.card.playlistId, "501", "the playlist's copy")
    tEqual(found.card.badge, "Plex + Playlist", "on both")
    ' Plex is off: the movie is not gone, so it is not offered as a request.
    resetTask(seerrStore())
    seerrRoutes()
    away = opTitle({card: msCard({kind: "movie", title: "Northern Static", year: 2023, tmdbId: "900102", ratingKey: "102", status: 1})})
    tEqual([away.card.ratingKey, away.movie], ["102", invalid], "a server that did not answer keeps its title")
    tEqual(msRequestLabel(away.card, []), "", "which is not requested again")
    buttons = msPlayButtons(away)
    tEqual([buttons.count(), buttons[0].label, buttons[0].item.ratingKey], [1, "Play from Plex", "102"], "and can still be played")
    ' The request server knows Plex has it, but nobody is signed in to Plex here.
    alone = seerrStore()
    alone.serverUri = ""
    alone.serverToken = ""
    resetTask(alone)
    seerrRoutes()
    away = opTitle({card: msCard({kind: "movie", title: "Northern Static", year: 2023, tmdbId: "900102", ratingKey: "102", status: 5})})
    tEqual([msHasPlex(m.store), msPlayButtons(away)], [false, []], "no play button for a server that is not signed in")
end sub

sub requestTests()
    resetTask(seerrStore())
    tRoute("POST", "/api/v1/request", 201, {id: 1})
    tEqual(opRequestTitle({kind: "series", tmdbId: "900202", seasons: [2, 3]}), {ok: true, message: "Request sent."}, "a request")
    tEqual(ParseJson(tRequests("/request")[0].body), {mediaType: "tv", mediaId: 900202, seasons: [2, 3]}, "the seasons asked for")
    opRequestTitle({kind: "movie", tmdbId: "900113"})
    tEqual(ParseJson(tRequests("/request")[1].body), {mediaType: "movie", mediaId: 900113}, "a movie")
    for each pair in [[202, "This has already been requested."], [409, "This has already been requested."], [401, "Sign in to the request server again in AerioTV Settings."], [403, "This account is not allowed to make that request."], [500, "The request could not be sent. Try again."], [0, "The request could not be sent. Try again."]]
        resetTask(seerrStore())
        tRoute("POST", "/api/v1/request", pair[0], {})
        tRoute("POST", "/api/v1/auth/plex", 403, {})
        result = opRequestTitle({kind: "movie", tmdbId: "1"})
        tEqual(result.message, pair[1], "status " + pair[0].toStr())
        tCheck(not result.ok, "not sent: " + pair[0].toStr())
    end for
    ' A 403 from a session the server has ended is a sign-out: Plex's is renewed and the request sent.
    resetTask(seerrStore())
    tRoute("POST", "/api/v1/request", 201, {id: 2})
    tRoute("POST", "/api/v1/request", 403, {}, [], 1)
    tRoute("GET", "/api/v1/auth/me", 403, {})
    tRoute("POST", "/api/v1/auth/plex", 200, {id: 1}, [{"Set-Cookie": "connect.sid=new; Path=/; HttpOnly"}])
    tEqual(opRequestTitle({kind: "movie", tmdbId: "1"}), {ok: true, message: "Request sent."}, "an ended session is renewed, not called a refusal")
    tEqual(tRequests("/auth/plex").count(), 1, "signed in again once")
    resetTask(seerrStore(), "child")
    tEqual(opRequestTitle({kind: "movie", tmdbId: "1"}), {ok: false, message: ""}, "a child cannot request")
end sub

sub plexIndexTests()
    resetTask({clientId: "c"})
    tEqual(opPlexIndex({kind: "movie"}), {ok: false, kind: "movie"}, "no Plex")
    resetTask(plexStore())
    plexLibraryRoutes()
    index = opPlexIndex({kind: "movie"}).index
    tEqual(index.byId["900104"], "104", "by TMDB id")
    tEqual(opPlexIndex({kind: "series"}).index.byId["900203"], "203", "shows")
    ' Request server rows are checked against the library itself.
    rows = [{title: "Trending Movies", cards: [msCard({title: "The Harbour Light", year: 2021, tmdbId: "900101"})]}]
    markPlex(rows, "movie")
    tEqual(rows[0].cards[0].badge, "On Plex", "a title the request server has not seen arrive")
    rows = [{title: "x", cards: [msCard({title: "A", ratingKey: "1"})]}]
    before = tRequests().count()
    markPlex(rows, "movie")
    tEqual(tRequests().count(), before, "nothing to match, no library read")
end sub

sub mergeTests()
    plex = [msCard({title: "Dune", year: 2021, tmdbId: "438631", ratingKey: "7"})]
    playlist = [msCard({title: "4K | Dune", year: 2021, playlistId: "9", key: "playlist:9", overview: "from the playlist"})]
    seerrCards = [msCard({title: "Dune", year: 2021, tmdbId: "438631", status: 5}), msCard({title: "Dune", year: 1984, tmdbId: "841"})]
    merged = mergeCards([plex, playlist, seerrCards])
    tEqual(merged.count(), 2, "one Dune per film")
    tEqual(merged[0].playlistId, "9", "the playlist copy joins the Plex one")
    tEqual(merged[0].overview, "from the playlist", "and fills in what it lacks")
    tEqual(merged[0].status, 5, "with the request server's status")
    tEqual(merged[0].badge, "Plex + Playlist", "badged as both")
    tEqual(merged[1].year, 1984, "the 1984 film stays its own")
    other = mergeCards([[msCard({title: "Same", year: 2000, tmdbId: "1"})], [msCard({title: "Same", year: 2000, tmdbId: "2"})]])
    tEqual(other.count(), 2, "the same name under two ids is two films")
    found = {}
    rows = [{cards: [msCard({title: "A", tmdbId: "1"}), msCard({title: "B", tmdbId: "2", playlistId: "x"})]}]
    found[rows[0].cards[0].key] = "55"
    tEqual(applyPlaylistFound(rows, found), 1, "a found playlist copy is applied")
    tEqual(rows[0].cards[0].badge, "In Playlist", "and badged")
    rows = [{title: "Watchlist", cards: [msCard({title: "Held", plexWatch: "d1"}), msCard({title: "Kept", plexWatch: "d2", ratingKey: "1"}), msCard({title: "Mine"})]}, {title: "Watchlist", cards: [msCard({title: "Gone", plexWatch: "d3"})]}]
    keepHeldWatch(rows)
    tEqual(rows.count(), 1, "a watchlist row left empty goes")
    tEqual(cardTitles(rows[0].cards), ["Kept", "Mine"], "only titles that can be played stay")
    resetTask(plexStore())
    m.top.request = {kind: "movie", saved: [{kind: "movie", title: "Northern Static (2023)", id: "501"}, {kind: "series", title: "Other", id: "1"}]}
    m.top.playlist = dispatcharrPlaylist()
    row = watchlistRow(m.top.request)
    tEqual(row.count(), 1, "the playlist's own To Watch titles of this kind")
    ' A saved entry carries no year, and a name match needs one, so nothing is filled in.
    tEqual(row[0].tmdbId, "", "a saved title without a year is not matched by name")
    tEqual(row[0].playlistId, "501", "it keeps its playlist id")
    tEqual(row[0].badge, "In Playlist", "badged")
    markPlaylist([])
end sub

' ---- Browse art ----

sub artTests()
    resetTask(plexStore())
    tEqual(opBrowseArt({tmdbKey: " ", tiles: []}), {ok: false, art: {}, missed: []}, "no TMDB key")
    tRoute("GET", "api.themoviedb.org/3/company/2", 200, tFixture("tmdb-company"))
    tRoute("GET", "api.themoviedb.org/3/search/keyword", 200, tFixture("tmdb-keyword"))
    tRoute("GET", "api.themoviedb.org/3/discover/movie", 200, tFixture("tmdb-discover"))
    tiles = [{key: "brand:studio:2", path: "/company/2"}, {key: "brand:studio:3", path: "/company/3"}, {key: "collection:christmas", keywords: ["christmas", "xmas"]}]
    key = "0123456789abcdef0123456789abcdef"
    result = opBrowseArt({tmdbKey: key, tiles: tiles, token: 9})
    tEqual(result.art, {"brand:studio:2": "https://image.tmdb.org/t/p/w300/studio-logo.png", "collection:christmas": "https://image.tmdb.org/t/p/w780/snow.jpg"}, "a logo and a backdrop")
    tEqual(result.missed, ["brand:studio:3"], "a tile with nothing is tried again next time")
    tEqual(msArtCacheRead()["collection:christmas"], "https://image.tmdb.org/t/p/w780/snow.jpg", "finds are kept on this Roku")
    tEqual(m.top.partial.token, 9, "each find is sent as it comes")
    first = tRequests("company/2")[0]
    tCheck(instr(1, first.url, "?api_key=" + key) > 0, "a v3 key goes in the address")
    tCheck(not first.headers.doesExist("Authorization"), "not in a header")
    tCheck(instr(1, tRequests("discover/movie")[0].url, "with_keywords=207317") > 0, "the keyword named exactly")
    resetTask(plexStore())
    tRoute("GET", "api.themoviedb.org/3/company/2", 200, tFixture("tmdb-company"))
    opBrowseArt({tmdbKey: "a-long-read-access-token", tiles: [tiles[0]]})
    sent = tRequests("company/2")[0]
    tEqual(sent.headers.Authorization, "Bearer a-long-read-access-token", "a read token goes in the header")
    tCheck(instr(1, sent.url, "api_key") = 0, "not in the address")
    tEqual(tmdbGet("k", "/missing", ""), invalid, "a failed read")
    m.top.cancelRequested = true
    tEqual(opBrowseArt({tmdbKey: key, tiles: tiles}).art, {}, "a cancelled run stops")
end sub
