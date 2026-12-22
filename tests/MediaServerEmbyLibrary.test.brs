' For You, Library, search and a title page in a home with Emby: what each asks, all servers at
' once, and what it shows. Plex-only answers stay in MediaServerTaskBrowse, unchanged.

sub main()
    togetherTests()
    goingTests()
    buttonTests()
    homeTests()
    favoriteTests()
    libraryTests()
    indexTests()
    searchTests()
    titleTests()
    readyTests()
    requestSignInTests()
    budgetTests()
    awayTests()
    partTests()
    adoptTests()
    tDone("MediaServerEmbyLibrary")
end sub

' ---- Harness ----

function plexStore() as object
    return {clientId: "client-1", plexToken: "fake-account-token", plexUser: "testuser", serverId: "srv-1", serverName: "Basement", serverUri: "http://plex.test:32400", serverToken: "fake-server-token"}
end function

function embyStore() as object
    return {clientId: "client-1", emby: {id: "8d3c", name: "Home Emby", address: "http://emby.test:8096", token: "token-secret", userId: "user-1", userName: "alex"}}
end function

function bothStore() as object
    store = plexStore()
    store.append(embyStore())
    return store
end function

sub freshTask()
    m.store = msStoreRead()
    m.signedInAgain = invalid
    m.seerrBaseChecked = invalid
    m.ahead = invalid
    m.silent = invalid
    m.plexSections = invalid
    m.embyViews = invalid
end sub

sub resetTask(store as object)
    tRegistryReset()
    tHttpReset()
    if store.count() > 0 then msStoreWrite(store)
    m.top = {request: {role: "admin"}, playlist: invalid, cancelRequested: false, result: invalid, partial: invalid, functionName: ""}
    m.global = invalid
    freshTask()
end sub

function requestJson(url as string, body = invalid as dynamic, bearer = "" as string, method = "GET" as string) as dynamic
    return invalid
end function

function requestPages(path as string) as dynamic
    return invalid
end function

function runOp(request as object) as object
    request.role = "admin"
    m.top.request = request
    m.top.result = invalid
    runMediaRequest()
    return m.top.result
end function

' How many requests an op sent, and how many times it waited for them: a batch is one wait.
function cost(request as object) as object
    before = tRequests().count()
    batches = GetGlobalAA().tBatches.count()
    runOp(request)
    sent = tRequests().count() - before
    waits = sent
    all = GetGlobalAA().tBatches
    for i = batches to all.count() - 1
        waits += 1 - all[i]
    end for
    return {sent: sent, waits: waits}
end function

function fieldOf(list as object, name as string) as object
    out = []
    for each entry in list
        out.push(entry[name])
    end for
    return out
end function

function rowNamed(rows as object, title as string) as dynamic
    for each row in rows
        if row.title = title then return row
    end for
    return invalid
end function

' An Emby answer whose titles were added within the last day, so none is ever too old to be new.
function newlyAdded(name as string) as object
    items = tFixture(name)
    now = CreateObject("roDateTime")
    now.fromSeconds(now.asSeconds() - 3600)
    for each item in items
        item.DateCreated = now.toISOString()
    end for
    return items
end function

sub plexRoutes()
    tRoute("GET", "/library/sections", 200, tFixture("plex-sections"))
    tRoute("GET", "/all?type=1", 200, tFixture("plex-movies"))
    tRoute("GET", "/all?type=2", 200, tFixture("plex-shows"))
    tRoute("GET", "/library/metadata/", 200, tFixture("plex-movies"))
    tRoute("GET", "/allLeaves", 200, tFixture("plex-episodes"))
    tRoute("GET", "/library/onDeck", 200, tFixture("plex-ondeck"))
    tRoute("GET", "/similar", 200, tFixture("plex-movies"))
    tRoute("GET", "/recentlyAdded", 200, tFixture("plex-movies"))
end sub

sub embyRoutes()
    tRoute("GET", "/Users/user-1/Views", 200, tFixture("emby/views"))
    tRoute("GET", "IncludeItemTypes=Movie", 200, tFixture("emby/movies-page-1"))
    tRoute("GET", "StartIndex=60", 200, tFixture("emby/movies-page-2"))
    tRoute("GET", "IncludeItemTypes=Series", 200, tFixture("emby/series-page"))
    tRoute("GET", "/Items/Resume?IncludeItemTypes=Movie", 200, {Items: [tFixture("emby/item-movie")], TotalRecordCount: 1})
    tRoute("GET", "/Items/Resume?IncludeItemTypes=Episode", 200, tFixture("emby/resume"))
    tRoute("GET", "/Shows/NextUp", 200, tFixture("emby/nextup"))
    tRoute("GET", "/Items/Latest?ParentId=lib-movies", 200, newlyAdded("emby/latest-movies"))
    tRoute("GET", "/Items/Latest?ParentId=lib-shows", 200, newlyAdded("emby/latest-episodes"))
    tRoute("GET", "Filters=IsFavorite", 200, tFixture("emby/favorites"))
    tRoute("GET", "/Items/101?", 200, tFixture("emby/item-movie"))
    tRoute("GET", "/Items/200?", 200, tFixture("emby/series-page").Items[0])
    tRoute("GET", "/Shows/200/Episodes", 200, tFixture("emby/episodes"))
end sub

' ---- One list from two servers ----

sub togetherTests()
    plex = msCard({title: "Arrival", year: 2016, tmdbId: "329865", ratingKey: "7", playKey: "7", playOffset: 100, seenAt: 50, overview: "Plex's"})
    emby = msCard({title: "Arrival", year: 2016, tmdbId: "329865", embyKey: "emby-8d3c:101", playKey: "emby-8d3c:101", playOffset: 900, seenAt: 90, overview: "Emby's"})
    out = msCardsTogether([plex], [emby])
    tEqual(out.count(), 1, "one title, shown once")
    tEqual([out[0].ratingKey, out[0].embyKey], ["7", "emby-8d3c:101"], "with both copies")
    tEqual([out[0].overview, out[0].playKey], ["Emby's", "7"], "Emby, first by name, describes it")
    other = msCard({title: "Arrival", year: 2016, tmdbId: "329865", ratingKey: "7", overview: "Plex's"})
    tEqual(msCardsTogether([emby], [other])[0].overview, "Emby's", "whichever list came first")
    other.playlistId = "5"
    tEqual(msCardsTogether([other], [emby])[0].overview, "Plex's", "a playlist title keeps its own")
    plex = msCard({title: "Arrival", year: 2016, tmdbId: "329865", ratingKey: "7", playKey: "7", playOffset: 100, seenAt: 50})
    emby.ratingKey = ""
    out = msCardsTogether([plex], [emby], true)
    tEqual([out[0].playKey, out[0].playOffset, out[0].seenAt], ["emby-8d3c:101", 900, 90], "the place watched last wins")
    out = msCardsTogether([emby], [msCard({title: "Arrival", year: 2016, tmdbId: "329865", ratingKey: "7"})])
    tEqual([out.count(), out[0].ratingKey], [1, "7"], "either way round")
    ' Watched at the same moment, or never: the first server by name plays it.
    a = msCard({title: "Heat", year: 1995, embyKey: "emby-8d3c:5", playKey: "emby-8d3c:5", seenAt: 50})
    b = msCard({title: "Heat", year: 1995, ratingKey: "5", playKey: "5", seenAt: 50})
    out = msGoingTogether([a], [b])
    tEqual([out.count(), out[0].playKey, out[0].key], [1, "emby-8d3c:5", "plex:5"], "a tie is Emby's, under the key it has on a Plex home")
    b.seenAt = 60
    tEqual(msGoingTogether([msCard({title: "Heat", year: 1995, embyKey: "emby-8d3c:5", playKey: "emby-8d3c:5", seenAt: 50})], [b])[0].playKey, "5", "Plex when it was watched there last")
    other = msCard({title: "Arrival", year: 1996, tmdbId: "12345", embyKey: "emby-8d3c:1"})
    tEqual(msCardsTogether([plex], [other]).count(), 2, "another film of the same name is another title")
    show = msCard({kind: "series", title: "Prairie Doctors", ratingKey: "201"})
    tCheck(msSameShown(show, msCard({kind: "series", title: "Prairie Doctors", embyKey: "e"})), "an episode's card goes by its show's name")
    tCheck(not msSameShown(show, msCard({kind: "movie", title: "Prairie Doctors", embyKey: "e"})), "a movie is not a show")
    tCheck(not msSameShown(show, msCard({kind: "series", title: "Prairie Doctors", year: 2020, embyKey: "e"})), "a year is a year")
    tCheck(not msSameShown(msCard({title: "Heat", ratingKey: "1"}), msCard({title: "Heat", year: 1995, embyKey: "e"})), "a movie needs its year")
    list = [1, 2, 4]
    msInsert(list, 2, 3)
    tEqual(list, [1, 2, 3, 4], "put in its place")
    msInsert(list, 0, 0)
    tEqual(list, [0, 1, 2, 3, 4], "or first")
end sub

sub goingTests()
    a = msCard({title: "A", year: 2001, ratingKey: "1", seenAt: 100})
    b = msCard({title: "B", year: 2002, ratingKey: "2", seenAt: 0})
    c = msCard({title: "C", year: 2003, embyKey: "emby-8d3c:3", seenAt: 200})
    d = msCard({title: "D", year: 2004, embyKey: "emby-8d3c:4", seenAt: 50})
    tEqual(fieldOf(msGoingTogether([c, d], [a, b]), "title"), ["C", "A", "D", "B"], "watched last first, up next behind")
    tEqual(fieldOf(msGoingTogether([b, a], []), "title"), ["B", "A"], "one server's list is left as it came")
    tEqual(fieldOf(msGoingTogether([], [d, c]), "title"), ["D", "C"], "the other's too")
    ' Taken off Continue Watching, and back once watched after that.
    items = [{ratingKey: "emby-8d3c:212", showKey: "emby-8d3c:200", seenAt: 1000}, {ratingKey: "emby-8d3c:101", showKey: "", seenAt: 1000}]
    tEqual(msGoingKey(items[0]), "emby-8d3c:200", "an episode goes by its show")
    tEqual(msGoingKey(items[1]), "emby-8d3c:101", "a movie by itself")
    hidden = msGoingHide(invalid, "emby-8d3c:200", 1500)
    tEqual(fieldOf(msGoingVisible(items, hidden), "ratingKey"), ["emby-8d3c:101"], "gone")
    items[0].seenAt = 1600
    tEqual(msGoingVisible(items, hidden).count(), 2, "back once watched again")
    tEqual(msGoingVisible(items, invalid).count(), 2, "nothing taken off")
    for i = 1 to 60
        hidden = msGoingHide(hidden, "emby-8d3c:" + i.toStr(), 2000 + i)
    end for
    tEqual(hidden.count(), 50, "fifty at most")
    tCheck(hidden["emby-8d3c:60"] <> invalid and hidden["emby-8d3c:200"] = invalid, "the newest")
    hidden = msGoingHide(hidden, "emby-8d3c:60", 9999)
    tEqual([hidden.count(), hidden["emby-8d3c:60"]], [50, 9999], "again only moves its time")
end sub

' ---- Play buttons ----

function titleAnswer() as object
    movie = {viewOffset: 0, duration: 6000, seenAt: 10, ratingKey: "7"}
    copy = {viewOffset: 1200, duration: 6000, seenAt: 20, ratingKey: "emby-8d3c:101"}
    return {card: msCard({title: "Arrival", ratingKey: "7", embyKey: "emby-8d3c:101"}), movie: movie, nextUp: invalid, embyMovie: copy, embyNext: invalid}
end function

sub buttonTests()
    title = titleAnswer()
    buttons = msPlayButtons(title)
    tEqual(fieldOf(buttons, "id"), ["emby", "plex"], "one each, by server name")
    tEqual(fieldOf(buttons, "label"), [msPlayLabel("Emby", 1200, 6000, 0, 0), msPlayLabel("Plex", 0, 6000, 0, 0)], "each with its own place")
    tCheck(instr(1, buttons[0].label, "Resume") = 1 and instr(1, buttons[0].label, "Emby") > 0, "resume from Emby")
    tEqual(msResumeCopy(title).ratingKey, "emby-8d3c:101", "the one part way")
    title.movie.viewOffset = 600
    title.movie.seenAt = 30
    tEqual(msResumeCopy(title).ratingKey, "7", "or the one watched last")
    title.card.embyKey = ""
    tEqual(fieldOf(msPlayButtons(title), "id"), ["plex"], "Plex alone")
    title.card.ratingKey = ""
    tEqual(msPlayButtons(title), [], "on no server")
    tEqual(msResumeCopy(title), invalid, "nothing to resume")
    e = {viewOffset: 0, duration: 2700, seenAt: 0, season: 1, episode: 2, ratingKey: "emby-8d3c:212"}
    show = {card: msCard({kind: "series", title: "Show", embyKey: "emby-8d3c:200"}), movie: invalid, nextUp: invalid, embyMovie: invalid, embyNext: e}
    tEqual(fieldOf(msPlayButtons(show), "label"), ["Play S1 E2 from Emby"], "the next episode")
    title = titleAnswer()
    tEqual(msGoingKeys(title), ["emby-8d3c:101"], "only the copy part way is taken off")
    title.movie.viewOffset = 5
    tEqual(msGoingKeys(title), ["emby-8d3c:101", "7"], "or both")
    tEqual(msPageEpisode(show).ratingKey, "emby-8d3c:212", "the page opens at Emby's next episode")
    upNext = {viewOffset: 0, ratingKey: "9", season: 3, episode: 1}
    show.nextUp = upNext
    tEqual(msPageEpisode(show).ratingKey, "emby-8d3c:212", "the first server by name, not Plex")
    show.embyNext = invalid
    tEqual(msPageEpisode(show).ratingKey, "9", "Plex's when Emby has none, or is away")
    show.embyNext = e
    e.viewOffset = 60
    tEqual(msPageEpisode(show).ratingKey, "emby-8d3c:212", "the one part way comes first")
    ' An episode's own menu.
    part = {ratingKey: "9", viewCount: 0, viewOffset: 60}
    tEqual(fieldOf(msEpisodeMenu(part), "label"), ["Mark as Watched", "Play from the Start"], "as on a Plex home")
    tEqual(fieldOf(msEpisodeMenu({ratingKey: "9", viewCount: 1, viewOffset: 0}), "label"), ["Mark as Unwatched"], "watched")
    part.ratingKey = "emby-8d3c:212"
    part.plexKey = "9"
    menu = msEpisodeMenu(part)
    tEqual(fieldOf(menu, "label"), ["Mark as Watched", "Play from the Start", "Resume from Emby", "Resume from Plex"], "on both, from either")
    tEqual([menu[0].keys, menu[2].ratingKey, menu[2].start], [["emby-8d3c:212", "9"], "emby-8d3c:212", 60], "marked on both")
    tEqual([menu[1].ratingKey, menu[3].ratingKey], ["emby-8d3c:212", "9"], "the start plays the first server's copy")
    ' A season's.
    season = [{season: 1, ratingKey: "emby-8d3c:1", plexKey: "1", viewCount: 1, viewOffset: 0}, {season: 1, ratingKey: "2", viewCount: 0, viewOffset: 0}, {season: 1, ratingKey: "3", viewCount: 1, viewOffset: 60}, {season: 2, ratingKey: "4", viewCount: 0, viewOffset: 0}]
    mark = msSeasonMark(season, 1)
    tEqual([mark.id, mark.label, mark.keys], ["watched", "Mark Season 1 as Watched", ["2", "3"]], "only what is not watched yet")
    season[0].marksDiffer = true
    tEqual(msSeasonMark(season, 1).keys, ["emby-8d3c:1", "1", "2", "3"], "and what one server has as not watched")
    season[1].viewCount = 1
    season[2].viewOffset = 0
    season[0].marksDiffer = false
    mark = msSeasonMark(season, 1)
    tEqual([mark.id, mark.label, mark.keys], ["seasonClear", "Mark Season 1 as Unwatched", ["emby-8d3c:1", "1", "2", "3"]], "all of it watched")
    menu = msSeasonClearMenu(mark)
    tEqual([menu[0].label, menu[1].id, menu[1].keys.count()], ["Cancel", "unwatched", 4], "asked first, on Cancel")
    tEqual(msSeasonMark(season, 9), invalid, "no such season")
    tEqual(msMarkRequest("watched", ["7", ""]), {op: "plexMark", mark: "watched", ratingKey: "7", hide: ""}, "a Plex title is marked as before")
    tEqual(msMarkRequest("watched", ["7", "emby-8d3c:101"]).keys, ["7", "emby-8d3c:101"], "every copy")
    tEqual(msMarkRequest("removeContinue", ["emby-8d3c:212"], "emby-8d3c:200").hide, "emby-8d3c:200", "by its show")
    resetTask(plexStore())
    tEqual(msMarkFailed(), "Plex did not take that change. Try again.", "as it always said")
    resetTask(embyStore())
    tEqual(msMarkFailed(), "Emby did not take that change. Try again.", "Emby's")
    resetTask(bothStore())
    tEqual(msMarkFailed(), "A media server did not take that change. Try again.", "either")
end sub

' ---- For You ----

sub homeTests()
    resetTask(embyStore())
    embyRoutes()
    result = runOp({op: "home", kind: "movie"})
    going = rowNamed(result.rows, "Continue Watching")
    tEqual(fieldOf(going.cards, "title"), ["Arrival"], "Emby's part-way film")
    tEqual([going.cards[0].badge, going.cards[0].playKey], ["On Emby", "emby-8d3c:101"], "says where, and plays there")
    tEqual(fieldOf(rowNamed(result.rows, "New in Your Library").cards, "title"), ["Dune: Part Two"], "what Emby added")
    tEqual(rowNamed(result.rows, "New in Your Library").cards[0].badge, "New", "marked new")
    tEqual(rowNamed(result.rows, "Watchlist").cards.count(), 2, "favorites are the watchlist")
    tCheck(result.silent = invalid, "everyone answered")
    tEqual(tRequests("plex").count(), 0, "Plex is not asked")
    tEqual(tRequests("token-secret").count(), 0, "no token in any address")
    result = runOp({op: "home", kind: "series"})
    going = rowNamed(result.rows, "Continue Watching")
    tEqual(fieldOf(going.cards, "title"), ["Breaking Bad"], "a show once, by its name")
    tEqual(going.cards[0].playKey, "emby-8d3c:212", "at the episode part way")
    ' Taken off this Roku's list, it is gone until watched again.
    msStoreWrite({embyHidden: msGoingHide(invalid, "emby-8d3c:200", msNow() + 86400)})
    result = runOp({op: "home", kind: "series"})
    tEqual(rowNamed(result.rows, "Continue Watching"), invalid, "taken off")
    ' Both servers.
    resetTask(bothStore())
    plexRoutes()
    embyRoutes()
    result = runOp({op: "home", kind: "movie"})
    going = rowNamed(result.rows, "Continue Watching")
    tEqual(fieldOf(going.cards, "title"), ["Arrival", "Northern Static"], "from both, watched last first")
    tEqual(fieldOf(going.cards, "badge"), ["On Media Server", "On Media Server"], "several servers go by one name")
    tEqual(m.silent, invalid, "nobody silent")
    ' The same film on both is shown once.
    resetTask(bothStore())
    plexRoutes()
    embyRoutes()
    same = tFixture("emby/item-movie")
    same.Name = "Northern Static"
    same.ProductionYear = 2023
    same.ProviderIds = {Tmdb: "900102"}
    tRoute("GET", "/Items/Resume?IncludeItemTypes=Movie", 200, {Items: [same]})
    result = runOp({op: "home", kind: "movie"})
    going = rowNamed(result.rows, "Continue Watching")
    tEqual([going.cards.count(), going.cards[0].ratingKey, going.cards[0].embyKey], [1, "102", "emby-8d3c:101"], "once, knowing both copies")
    tEqual(going.cards[0].playKey, "emby-8d3c:101", "where it was watched last")
    tCheck(instr(1, going.cards[0].poster, "http://emby.test:8096/emby/Items/") = 1, "with the poster of the first server by name")
    ' Emby away: Plex's copy, poster and all.
    resetTask(bothStore())
    plexRoutes()
    result = runOp({op: "home", kind: "movie"})
    going = rowNamed(result.rows, "Continue Watching")
    tEqual([going.cards[0].playKey, going.cards[0].embyKey], ["102", ""], "Plex's copy when Emby does not answer")
    tEqual(instr(1, going.cards[0].poster, "emby.test"), 0, "and Plex's poster")
end sub

sub favoriteTests()
    resetTask(plexStore())
    tEqual(embyFavorites("movie"), [], "none without Emby")
    tEqual(embyHomePaths("movie"), [], "no paths either")
    tEqual(embyGoing("movie"), [], "nor Continue Watching")
    askHomeRest([], [], [], "movie")
    tEqual(tRequests().count(), 0, "nothing asked")
    resetTask(embyStore())
    embyRoutes()
    tEqual(fieldOf(embyFavorites("movie"), "embyKey"), ["emby-8d3c:101", "emby-8d3c:102"], "the favorite films")
    tEqual(embyFavorites("series"), [], "no show among them")
    tEqual(embyHomePaths("show").count(), 4, "shows ask what is up next too")
    tRoute("POST", "/FavoriteItems/101", 200, tFixture("emby/favorite"))
    tCheck(runOp({op: "embyWatch", key: "emby-8d3c:101", on: true}).ok, "added")
    tEqual(tRequests("/FavoriteItems/")[0].method, "POST", "by posting it")
    tCheck(not runOp({op: "embyWatch", key: "emby-8d3c:101", on: false}).ok, "Emby did not take it")
    tEqual(tRequests("/FavoriteItems/")[1].method, "DELETE", "taken off by deleting it")
    tEqual([favoriteStep("Emby", "emby-8d3c:101", true).method, favoriteStep("Emby", "emby-8d3c:101", false).method], ["POST", "DELETE"], "a favorite is posted, and deleted to take it off")
    ' What Emby did not take is not lost: it stays off here and is sent again with the next For You.
    m.store = msStoreRead()
    tEqual(m.store.pendingFavorites, [{server: "emby-8d3c", key: "emby-8d3c:101", on: false}], "held")
    tEqual(fieldOf(embyFavorites("movie"), "embyKey"), ["emby-8d3c:102"], "and kept off the Watchlist row meanwhile")
    m.away = {}
    m.away["temby-8d3c"] = true
    sendHeldFavorites()
    tEqual([tRequests("/FavoriteItems/").count(), msStoreRead().pendingFavorites.count()], [2, 1], "not to a server that did not answer")
    m.away = invalid
    tRoute("DELETE", "/FavoriteItems/101", 200, tFixture("emby/favorite"))
    sendHeldFavorites()
    tEqual(tRequests("/FavoriteItems/")[2].method, "DELETE", "sent again")
    tEqual(msStoreRead().pendingFavorites, [], "and no longer held")
    m.store = msStoreRead()
    sendHeldFavorites()
    tEqual(tRequests("/FavoriteItems/").count(), 3, "nothing held, nothing sent")
    tCheck(runOp({op: "embyWatch", key: "emby-8d3c:101", on: false}).ok, "once taken")
    tEqual(msStoreRead().pendingFavorites, [], "nothing is held")
    result = opEmbyWatch({kind: "movie", tmdbId: "329865", title: "Arrival", year: 2016, on: true})
    tCheck(result.ok, "found by its id when the card has no key")
    tCheck(not opEmbyWatch({kind: "series", tmdbId: "1", title: "Nothing", year: 1, on: true}).ok, "not on Emby")
end sub

' ---- Library ----

sub libraryTests()
    resetTask(embyStore())
    embyRoutes()
    page = runOp({op: "library", kind: "movie", sources: invalid})
    tCheck(page.ok, "a page")
    tEqual(fieldOf(tRequests("/Items?ParentId=lib-movies"), "method"), ["GET"], "one page of one library")
    source = embySource("lib-movies", "titleAsc")
    tRoute("GET", "ParentId=lib-movies", 200, {Items: tFixture("emby/movies-page-1").Items, TotalRecordCount: 61})
    freshTask()
    embyBatch("movie", source, "titleAsc")
    tEqual([source.buffer.count(), source.offset, source.done], [2, 60, false], "more to come")
    tRoute("GET", "StartIndex=60", 200, {Items: tFixture("emby/movies-page-2").Items, TotalRecordCount: 61})
    embyBatch("movie", source, "titleAsc")
    tEqual([source.buffer.count(), source.done], [1, true], "the last page says so")
    tRoute("GET", "ParentId=lib-movies", 500, invalid)
    source = embySource("lib-movies", "titleAsc")
    embyBatch("movie", source, "titleAsc")
    tEqual([source.buffer.count(), source.done], [0, true], "a server that is away ends its part")
    ' Switched-off libraries are not read.
    store = embyStore()
    store.emby.libraries = ["lib-shows"]
    resetTask(store)
    embyRoutes()
    tEqual(embyViewsOnce().count(), 1, "one left on")
    tEqual(embyViewsOnce().count(), 1, "still one")
    tEqual(tRequests("/Views").count(), 1, "read once for the request")
    tEqual(embyIndexPaths("movie"), [], "no film library")
    tEqual(embyIndexPaths("show").count(), 1, "one of shows")
    tEqual(plexPagePath("movie", {id: "4", offset: 60}, "titleAsc"), "/library/sections/4/all?type=1&sort=title&includeGuids=1&X-Plex-Container-Start=60&X-Plex-Container-Size=60", "Plex's page, as before")
end sub

sub indexTests()
    resetTask(bothStore())
    plexRoutes()
    embyRoutes()
    result = runOp({op: "plexIndex", kind: "movie"})
    tCheck(result.ok and result.index <> invalid and result.embyIndex <> invalid, "both libraries in short")
    cards = [msCard({title: "Arrival", year: 2016, tmdbId: "329865", playlistId: "9"})]
    tEqual(msPlexLink(cards, result.embyIndex, "embyKey"), 1, "a playlist title finds its Emby copy")
    tEqual(cards[0].embyKey, "emby-8d3c:101", "that one")
    resetTask(embyStore())
    embyRoutes()
    result = runOp({op: "plexIndex", kind: "series"})
    tCheck(result.ok and result.index = invalid and result.embyIndex <> invalid, "Emby's alone")
    tEqual(embyLibrary("show").count(), 1, "the shows")
    tEqual(plexLibraryPaths("movie"), [], "no Plex library")
    resetTask({})
    tCheck(not runOp({op: "plexIndex", kind: "movie"}).ok, "nothing without a server")
end sub

' ---- Search ----

sub searchTests()
    tCheck(msNamedLike("Harry Potter and the Goblet of Fire", "potter goblet"), "every word is in the name")
    tCheck(not msNamedLike("Arrival", "potter"), "another title")
    resetTask(embyStore())
    embyRoutes()
    result = runOp({op: "search", kind: "movie", query: "arrival"})
    tCheck(result.ok, "searched")
    asked = tRequests("SearchTerm=")
    tEqual(asked.count(), 1, "one search")
    found = cardTitles(result)
    tEqual(found, ["Arrival"], "only what matches, whatever Emby gave back")
    resetTask(bothStore())
    plexRoutes()
    embyRoutes()
    result = runOp({op: "search", kind: "movie", query: "arrival"})
    tCheck(tRequests("SearchTerm=").count() = 1 and tRequests("&title=arrival").count() = 2, "every library is searched")
    result = runOp({op: "collection", id: "christmas"})
    tCheck(result.ok and tRequests("SearchTerm=").count() > 1, "holiday titles too")
end sub

function cardTitles(result as object) as object
    out = []
    for each row in msArray(result.rows)
        for each card in row.cards
            out.push(card.title)
        end for
    end for
    for each card in msArray(result.cards)
        out.push(card.title)
    end for
    return out
end function

' ---- A title page ----

sub titleTests()
    tEqual([cardPlexType({kind: "series"}), cardPlexType({kind: "movie"})], ["show", "movie"], "as the servers name them")
    resetTask(embyStore())
    embyRoutes()
    result = runOp({op: "title", card: msCard({title: "Arrival", year: 2016, embyKey: "emby-8d3c:101"})})
    tEqual([result.embyMovie.ratingKey, result.embyMovie.viewOffset], ["emby-8d3c:101", 1200], "Emby's copy and its place")
    tEqual([result.card.tmdbId, result.card.overview <> ""], ["329865", true], "the card learns what Emby knows")
    tEqual(result.movie, invalid, "no Plex copy")
    tEqual(result.details.minutes, 115, "its length")
    tEqual(fieldOf(msPlayButtons(result), "label"), [msPlayLabel("Emby", 1200, 6942, 0, 0)], "one button")
    ' From a card that names no copy: found by its id.
    result = runOp({op: "title", card: msCard({title: "Arrival", year: 2016, tmdbId: "329865"})})
    tEqual(result.card.embyKey, "emby-8d3c:101", "found")
    result = runOp({op: "title", card: msCard({title: "Nothing Like It", year: 2016, tmdbId: "1"})})
    tEqual([result.card.embyKey, result.embyMovie], ["", invalid], "not on Emby")
    ' A show.
    result = runOp({op: "title", card: msCard({kind: "series", title: "Breaking Bad", year: 2008, embyKey: "emby-8d3c:200"})})
    tEqual(result.embyNext.ratingKey, "emby-8d3c:212", "the episode part way")
    tCheck(result.episodes.count() >= 2 and instr(1, result.episodes[0].still, "http://emby.test:8096/emby/Items/") = 1, "stills come from Emby")
    tEqual(instr(1, result.episodes[0].still, "token"), 0, "without its token")
    ' On both.
    resetTask(bothStore())
    plexRoutes()
    embyRoutes()
    result = runOp({op: "title", card: msCard({title: "Arrival", year: 2016, tmdbId: "329865", ratingKey: "101", embyKey: "emby-8d3c:101"})})
    tEqual(fieldOf(msPlayButtons(result), "id"), ["emby", "plex"], "a button each")
    ' A show's episodes on both play from Emby, and from Plex when Emby is away.
    plexShow = {MediaContainer: {Metadata: [{ratingKey: "9", type: "episode", title: "Pilot", grandparentTitle: "Breaking Bad", grandparentRatingKey: "8", parentIndex: 1, index: 1, duration: 3480000}]}}
    first = tFixture("emby/episodes").Items[0]
    plexShow.MediaContainer.Metadata[0].parentIndex = first.ParentIndexNumber
    plexShow.MediaContainer.Metadata[0].index = first.IndexNumber
    tRoute("GET", "/library/metadata/8/allLeaves", 200, plexShow)
    ask = {op: "title", card: msCard({kind: "series", title: "Breaking Bad", year: 2008, tmdbId: "1396", ratingKey: "8", embyKey: "emby-8d3c:200"})}
    result = runOp(ask)
    same = invalid
    for each e in result.episodes
        if msText(e.plexKey) = "9" then same = e
    end for
    tCheck(same <> invalid and msIsTaggedKey(same.ratingKey), "Emby's copy first, knowing Plex's")
    tCheck(msIsTaggedKey(msPageEpisode(result).ratingKey), "and the page opens on Emby's next one")
    tRoute("GET", "/Shows/200/Episodes", 0, invalid)
    result = runOp(ask)
    tEqual([fieldOf(result.episodes, "ratingKey"), msPageEpisode(result).ratingKey], [["9"], "9"], "Plex's while Emby is away")
    ' Gone from Emby while Emby answers: no button for it. Away: the card keeps its copy.
    tRoute("GET", "/Items/101?", 404, invalid)
    result = runOp({op: "title", card: msCard({title: "Arrival", year: 2016, tmdbId: "329865", embyKey: "emby-8d3c:101"})})
    tEqual(result.card.embyKey, "", "gone")
    tRoute("GET", "/Items/101?", 0, invalid)
    result = runOp({op: "title", card: msCard({title: "Arrival", year: 2016, tmdbId: "329865", embyKey: "emby-8d3c:101"})})
    tEqual(result.card.embyKey, "emby-8d3c:101", "only away")
    resetTask(plexStore())
    askTitleAhead(msCard({title: "Arrival"}))
    tEqual(embyTitleFirst(msCard({title: "Arrival", embyKey: "x"})), invalid, "no Emby, no copy")
    tEqual(embyTitleRest(msCard({title: "Arrival"}), invalid).episodes, [], "nor episodes")
    tEqual(tRequests().count(), 0, "and nothing asked")
    ' Episodes on both: one list, each knowing its copies.
    p = [{season: 1, episode: 1, ratingKey: "1", duration: 2700, viewOffset: 0, viewCount: 0, seenAt: 10}, {season: 2, episode: 1, ratingKey: "3", duration: 2700, viewOffset: 0, viewCount: 0, seenAt: 0}]
    e = [{season: 1, episode: 1, ratingKey: "emby-8d3c:1", duration: 2710, viewOffset: 300, viewCount: 0, seenAt: 20}, {season: 1, episode: 2, ratingKey: "emby-8d3c:2", duration: 2700, viewOffset: 0, viewCount: 1, seenAt: 5}]
    both = msEpisodesTogether(e, p)
    tEqual(fieldOf(both, "ratingKey"), ["emby-8d3c:1", "emby-8d3c:2", "3"], "in order, once each, Emby's copy first by name")
    tEqual([both[0].plexKey, both[0].viewOffset], ["1", 300], "the place seen last")
    e[0].plexKey = invalid
    p[0].seenAt = 30
    p[0].viewOffset = 900
    both = msEpisodesTogether(e, p)
    tEqual([both[0].ratingKey, both[0].viewOffset], ["emby-8d3c:1", 900], "Emby's copy from Plex's place, when that is newer")
    tEqual(msEpisodesTogether(e, []).count(), 2, "Emby's alone")
    tEqual(fieldOf(msEpisodesTogether([], p), "ratingKey"), ["1", "3"], "Plex's copies when Emby does not answer")
end sub

' ---- The request server ----

sub readyTests()
    store = embyStore()
    store.append({seerrUrl: "http://seerr.lan:5055", seerrCookie: "connect.sid=s", seerrKind: "Emby", board: {waiting: ["movie:900110"], ready: [], dismissed: []}})
    resetTask(store)
    embyRoutes()
    tRoute("GET", "/api/v1/auth/me", 200, tFixture("seerr-me"))
    tRoute("GET", "/api/v1/request?", 200, {results: [{id: 1, type: "movie", status: 2, media: {tmdbId: 900110, status: 5}}]})
    detail = tFixture("seerr-movie")
    detail.id = 329865
    detail.title = "Arrival"
    detail.releaseDate = "2016-11-11"
    tRoute("GET", "/api/v1/movie/900110", 200, detail)
    result = runOp({op: "ready"})
    tEqual(msStoreRead().board.ready.count(), 1, "ready once Emby has it")
    tCheck(embyHas(msCard({title: "Arrival", year: 2016, tmdbId: "329865"})), "Emby has it")
    tCheck(not embyHas(msCard({title: "Arrival", year: 2016, tmdbId: "55"})), "not another film of the name")
    store.board = {waiting: ["movie:900110"], ready: [], dismissed: []}
    resetTask(store)
    embyRoutes()
    tRoute("GET", "/api/v1/auth/me", 200, tFixture("seerr-me"))
    tRoute("GET", "/api/v1/request?", 200, {results: [{id: 1, type: "movie", status: 2, media: {tmdbId: 900110, status: 5}}]})
    tRoute("GET", "/api/v1/movie/900110", 200, tFixture("seerr-movie"))
    runOp({op: "ready"})
    board = msStoreRead().board
    tEqual([board.ready.count(), board.waiting], [0, ["movie:900110"]], "still waiting until Emby has it")
end sub

sub requestSignInTests()
    resetTask(plexStore())
    tEqual(seerrEmbySignIn("http://seerr.lan", "x").message, "Sign in to Emby first.", "needs an Emby sign-in")
    resetTask(embyStore())
    tEqual(runOp({op: "seerrSignIn", address: "http://seerr.lan:5055", kind: "Emby", password: "p"}).message, "The server cannot be reached right now.", "away")
    tRoute("POST", "/api/v1/auth/jellyfin", 200, {id: 1}, [{"set-cookie": "connect.sid=s%3Aabc; Path=/; HttpOnly"}])
    result = runOp({op: "seerrSignIn", address: "http://seerr.lan:5055", kind: "Emby", password: "pa""ss"})
    tCheck(result.ok, "signed in")
    asked = tRequests("/auth/jellyfin")
    tEqual(ParseJson(asked[asked.count() - 1].body), {username: "alex", password: "pa""ss"}, "as the Emby user")
    store = msStoreRead()
    tEqual([store.seerrKind, store.seerrUrl], ["Emby", "http://seerr.lan:5055"], "remembered as Emby's")
    tEqual(instr(1, FormatJson(store), "pa"), instr(1, FormatJson(store), "pa""ss"), "the password is not kept")
    ' An ended session is forgotten, and never renewed with Plex.
    both = bothStore()
    both.append({seerrUrl: "http://seerr.lan:5055", seerrCookie: "connect.sid=old", seerrKind: "Emby"})
    resetTask(both)
    tRoute("GET", "/api/v1/", 401, invalid)
    m.top.request = {role: "admin"}
    seerr("GET", "/request?take=1")
    tEqual(tRequests("/auth/plex").count(), 0, "Plex is not used")
    tEqual(msStoreRead().seerrCookie, "", "signed out once it is confirmed")
    ' Refused: the request server says which kind of server it signs in with.
    resetTask(embyStore())
    tRoute("POST", "/api/v1/auth/jellyfin", 401, invalid)
    tRoute("GET", "/api/v1/settings/public", 200, {mediaServerType: 3})
    tEqual(runOp({op: "seerrSignIn", address: "http://seerr.lan:5055", kind: "Emby", password: "p"}).message, msSeerrRefusal(3), "why")
    tCheck(msText(msStoreRead().seerrUrl) = "", "nothing kept")
    ' One refused question is not the end of the session.
    resetTask(both)
    tRoute("GET", "/api/v1/auth/me", 200, tFixture("seerr-me"))
    seerrEmbyEnded({})
    tEqual(msStoreRead().seerrCookie, "connect.sid=old", "still signed in")
    tCheck(not seerrSessionGone({}), "a session the server still knows")
    ' An ended session can be refused as 403 as well as 401.
    tRoute("GET", "/api/v1/auth/me", 403, {})
    tCheck(seerrSessionGone({}), "a 403 from the account itself ends it")
    seerrEmbyEnded({})
    tEqual(msStoreRead().seerrCookie, "", "and it is forgotten")
end sub

' ---- What each screen costs ----

function costOf(store as object, request as object) as object
    resetTask(store)
    plexRoutes()
    embyRoutes()
    return cost(request)
end function

' Exact numbers, so a new request or a new wait has to be put here on purpose. sent is requests;
' waits is how many times the screen waited, a batch counting once.
sub budgetTests()
    arrival = msCard({title: "Arrival", year: 2016, tmdbId: "329865", embyKey: "emby-8d3c:101"})
    onBoth = msCard({title: "Arrival", year: 2016, tmdbId: "329865", embyKey: "emby-8d3c:101", ratingKey: "101"})
    show = msCard({kind: "series", title: "Breaking Bad", year: 2008, embyKey: "emby-8d3c:200"})
    checks = [
        ["home", {op: "home", kind: "movie"}, "6/6 4/2 13/4"]
        ["home shows", {op: "home", kind: "series"}, "5/5 5/2 11/4"]
        ["library", {op: "library", kind: "movie"}, "3/3 2/2 5/2"]
        ["index", {op: "plexIndex", kind: "movie"}, "3/3 2/2 5/2"]
        ["search", {op: "search", kind: "movie", query: "arrival"}, "3/3 1/1 4/2"]
        ["title", {op: "title", card: arrival}, "3/3 1/1 4/3"]
        ["show", {op: "title", card: show}, "2/2 2/1 4/2"]
        ["title on both", {op: "title", card: onBoth}, "2/2 1/1 3/2"]
    ]
    for each check in checks
        request = check[1]
        line = ""
        for each store in [plexStore(), embyStore(), bothStore()]
            spent = costOf(store, request)
            line += " " + spent.sent.toStr() + "/" + spent.waits.toStr()
        end for
        tEqual(line.trim(), msText(check[2]), check[0] + ": Plex, Emby, both, as sent/waits")
    end for
end sub

' ---- A sign-in from another device ----

function embyAccount(changedAt as dynamic) as object
    return {token: "fake-emby-token", userId: "user-1", userName: "alex", serverId: "8d3c", serverName: "Home Emby", address: "http://192.168.1.20:8096", changedAt: changedAt}
end function

function envelopeWith(part as object) as object
    return {categories: {mediaServerAccounts: {data: {embyAccount: part}}}}
end function

sub partTests()
    part = profileServerAccount(envelopeWith(embyAccount(1766000000000&)), "Emby")
    tEqual([part.removed, part.account.token, part.account.id, part.account.libraries, part.seerrSession], [false, "fake-emby-token", "8d3c", invalid, ""], "a whole sign-in")
    tEqual(msTime(part.changedAt), 1766000000000&, "its time in full")
    account = embyAccount(1)
    account.serverName = ""
    account.libraries = ["lib-movies"]
    account.password = "never"
    part = profileServerAccount(envelopeWith(account), "Emby")
    tEqual([part.account.name, part.account.libraries], ["Emby", ["lib-movies"]], "a name to fall back on, and its libraries")
    tEqual(instr(1, FormatJson(part), "never"), 0, "only the fields it knows")
    for each name in ["token", "userId", "serverId", "address"]
        account = embyAccount(1)
        account[name] = " "
        tEqual(profileServerAccount(envelopeWith(account), "Emby"), invalid, "no sign-in without its " + name)
    end for
    tEqual(profileServerAccount(envelopeWith({removed: true, changedAt: 5}), "Emby").removed, true, "signed out")
    tEqual(profileServerAccount({categories: {mediaServers: {data: {embyAccount: embyAccount(1)}}}}, "Emby"), invalid, "never read from the older category")
    tEqual(profileServerAccount("x", "Emby"), invalid, "nor from nonsense")
    tEqual(msOthersPart({}), {}, "nothing to carry")
    tEqual(msOthersPart({emby: {id: "1"}, seerrUrl: "u", seerrKind: "Emby"}), {emby: {id: "1"}, seerrUrl: "u", seerrKind: "Emby"}, "its request server goes along")
    tEqual(msOthersPart({emby: {id: "1"}, seerrUrl: "u"}), {emby: {id: "1"}}, "Plex's does not")
end sub

sub mainProfile(separate as boolean)
    msStoreOwner("alice")
    msHouseholdWrite({separate: separate, main: msOwnSection()})
    m.store = msStoreRead()
end sub

sub adoptTests()
    none = msSyncedSetup({})
    part = profileServerAccount(envelopeWith(embyAccount(1766000000000&)), "Emby")
    ' The main profile's sign-in is the household's.
    resetTask(plexStore())
    mainProfile(false)
    tCheck(embyIsShared(), "the household's")
    tCheck(adoptEmby(part, none), "taken")
    tEqual(tRequests().count(), 0, "without asking Emby anything")
    store = msStoreRead()
    tEqual([msStoreSection(), store.plexToken, msAccount(store, "Emby").userName], ["AerioTVMedia", "fake-account-token", "alex"], "beside the shared Plex sign-in")
    tEqual(msTime(store.embyAt), 1766000000000&, "with its time")
    tCheck(not adoptEmby(part, none), "once")
    tCheck(adoptEmby(profileServerAccount(envelopeWith(embyAccount(1766000000500&)), "Emby"), none), "a newer one is taken")
    tCheck(not adoptEmby(profileServerAccount(envelopeWith({removed: true, changedAt: 1766000000400&}), "Emby"), none), "an older sign-out is not")
    tCheck(adoptEmby(profileServerAccount(envelopeWith({removed: true, changedAt: 1766000000900&}), "Emby"), none), "a newer one is")
    tCheck(not msHasAccount(msStoreRead(), "Emby") and msHasPlex(msStoreRead()), "and leaves Plex alone")
    tCheck(not adoptEmby(part, none), "the old sign-in stays away")
    tCheck(not adoptEmby(invalid, none), "nothing sent, nothing taken")
    ' Another profile's, only while accounts are separate.
    resetTask(plexStore())
    mainProfile(false)
    msStoreOwner("bob")
    tCheck(not adoptEmby(part, none), "not while everyone shares one")
    msHouseholdWrite({separate: true})
    tCheck(not embyIsShared() and adoptEmby(part, none), "its own")
    tEqual([msStoreSection(), msStoreRead().plexToken], [msOwnSection(), ""], "in its own section")
    msStoreOwner("alice")
    tCheck(not msHasAccount(msStoreRead(), "Emby"), "the household does not get it")
    ' A request server signed in to with Emby comes with its session.
    setup = msSyncedSetup({seerr: {url: "http://seerr.lan:5055", changedAt: 1}, seerrSignIn: {kind: "Emby", changedAt: 1}})
    resetTask({clientId: "client-1"})
    mainProfile(false)
    account = embyAccount(1766000000000&)
    account.seerrSession = "connect.sid=s"
    withSession = profileServerAccount(envelopeWith(account), "Emby")
    tCheck(adoptEmby(withSession, setup), "taken")
    store = msStoreRead()
    tEqual([store.seerrUrl, store.seerrKind, store.seerrCookie], ["http://seerr.lan:5055", "Emby", "connect.sid=s"], "ready to use")
    msStoreWrite({seerrCookie: ""})
    adoptEmby(withSession, setup)
    tEqual(msStoreRead().seerrCookie, "connect.sid=s", "a lost session is filled in again")
    ' Plex arriving keeps Emby, and never signs in to an Emby request server.
    tRoute("GET", "/api/v2/resources", 200, tFixture("plex-resources"))
    GetGlobalAA().tAnswering = {"https://10-0-0-5.abc.plex.direct:32400": true}
    m.store = msStoreRead()
    plexPart = profilePlexAccount({categories: {mediaServers: {data: {plexAccount: {token: "fake-synced-token", name: "Alice", serverId: "srv-1", changedAt: 1766000000000&}, seerr: {url: "http://seerr.lan:5055"}}}}})
    tCheck(adoptPlex(plexPart, setup), "Plex as well")
    store = msStoreRead()
    tCheck(msHasAccount(store, "Emby") and store.plexToken = "fake-synced-token", "both")
    tEqual(tRequests("/auth/plex").count(), 0, "the request server is left as it is")
    ' Plex signing out leaves Emby.
    gone = profilePlexAccount({categories: {mediaServers: {data: {plexAccount: {removed: true, changedAt: 1766000000900&}}}}})
    tCheck(adoptPlex(gone, setup), "signed out of Plex")
    tCheck(msHasAccount(msStoreRead(), "Emby") and not msHasPlex(msStoreRead()), "Emby stays")
    tCheck(not adoptPlex(invalid, setup), "nothing for Plex")
    ' Nor is one signed in to with a server this version does not know; without a word it is Plex's.
    for each kind in ["Future", "Plex", ""]
        resetTask({clientId: "client-1"})
        mainProfile(false)
        tRoute("GET", "/api/v2/resources", 200, tFixture("plex-resources"))
        GetGlobalAA().tAnswering = {"https://10-0-0-5.abc.plex.direct:32400": true}
        m.store = msStoreRead()
        shared = {seerr: {url: "http://seerr.lan:5055", changedAt: 1}}
        if kind <> "" then shared.seerrSignIn = {kind: kind, changedAt: 1}
        tCheck(adoptPlex(plexPart, msSyncedSetup(shared)), "Plex is taken")
        tries = 1
        if kind = "Future" then tries = 0
        tEqual(tRequests("/auth/plex").count(), tries, "request server signed in to with '" + kind + "'")
    end for
    ' An Emby-only home, read from the profile's whole synced record.
    resetTask({clientId: "client-1"})
    msStoreOwner("alice")
    record = envelopeWith(embyAccount(1766000000000&))
    record.categories.mediaServers = {data: {emby: {serverId: "8d3c", serverName: "Home Emby", changedAt: 1766000000000&}}}
    tRoute("GET", "/api/accounts/users/me/", 200, {username: "alice"})
    tRoute("GET", "/app-data/", 200, record)
    tCheck(opAdoptAccount({baseUrl: "http://dispatch.test", apiKey: "k", authMode: "x-api-key", userAgent: ""}).ok, "taken from the record")
    tCheck(msHasAccount(msStoreRead(), "Emby") and msStoreSection() = "AerioTVMedia", "for the household, since this is the main profile")
    tEqual(tRequests().count(), 2, "with no request but the record's two")
end sub

' ---- One server away ----

sub awayTests()
    resetTask(bothStore())
    plexRoutes()
    result = runOp({op: "home", kind: "movie"})
    tEqual(result.silent, ["emby-8d3c"], "Emby is named as away")
    tEqual(fieldOf(rowNamed(result.rows, "Continue Watching").cards, "title"), ["Northern Static"], "Plex's titles still show")
    resetTask(bothStore())
    embyRoutes()
    result = runOp({op: "home", kind: "movie"})
    tEqual(result.silent, [""], "Plex is")
    tEqual(fieldOf(rowNamed(result.rows, "Continue Watching").cards, "title"), ["Arrival"], "Emby's still show")
end sub
