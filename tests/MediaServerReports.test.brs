' Watch state in a home with Emby: every server that has a title is told, in the right order, and a
' server that is away is told later. Plex-only reports stay in MediaServerTask's suite, unchanged.

sub main()
    stepTests()
    sendTests()
    playItemTests()
    playingTests()
    otherCopyTests()
    heldTests()
    signOutTests()
    accountChangeTests()
    markTests()
    playlistTests()
    queueTests()
    tDone("MediaServerReports")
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

' Both servers have Arrival (Plex 7, Emby 101) and take every report.
sub routes()
    tRoute("GET", "/library/sections", 200, tFixture("plex-sections"))
    tRoute("GET", "/all?type=1", 200, plexArrival())
    tRoute("GET", "/library/metadata/7", 200, plexArrival())
    tRoute("GET", "/:/timeline", 200, {})
    tRoute("GET", "/:/scrobble", 200, {})
    tRoute("GET", "/:/unscrobble", 200, {})
    tRoute("GET", "IncludeItemTypes=Movie", 200, tFixture("emby/movies-page-1"))
    tRoute("GET", "/Items/101?", 200, tFixture("emby/item-movie"))
    tRoute("POST", "/Sessions/Playing", 204, invalid)
    tRoute("POST", "/PlayedItems/101", 200, tFixture("emby/played"))
    tRoute("DELETE", "/PlayedItems/101", 200, tFixture("emby/played"))
    tRoute("DELETE", "/Videos/ActiveEncodings", 204, invalid)
end sub

function plexArrival() as object
    return {MediaContainer: {Metadata: [{ratingKey: "7", title: "Arrival", type: "movie", year: 2016, duration: 6942000, viewOffset: 60000, lastViewedAt: 1700000000, Guid: [{id: "tmdb://329865"}]}]}}
end function

' What was sent since a count, as "POST /Sessions/Playing", in order.
function sentSince(count as integer) as object
    out = []
    all = tRequests()
    for i = count to all.count() - 1
        path = all[i].url
        path = mid(path, instr(10, path, "/"))
        if left(path, 5) = "/emby" then path = mid(path, 6)
        at = instr(1, path, "?")
        if at > 0 then path = left(path, at - 1)
        out.push(all[i].method + " " + path)
    end for
    return out
end function

function embyCopy() as object
    return {key: "emby-8d3c:101", duration: 6942, session: "abc", started: false, transcoding: false}
end function

function plexCopy() as object
    return {key: "7", duration: 6942, session: "def", started: false, transcoding: false}
end function

' ---- One server ----

sub stepTests()
    resetTask(bothStore())
    session = msPlaySession()
    tEqual([len(session), instr(1, session, "-")], [32, 0], "32 letters and digits")
    copy = newCopy({ratingKey: "emby-8d3c:101", duration: 100})
    tEqual([copy.key, copy.duration, copy.started, copy.transcoding, len(copy.session)], ["emby-8d3c:101", 100, false, false, 32], "a copy starts untold")
    steps = reportSteps(embyCopy(), "playing", 60)
    tEqual(steps.count(), 1, "one request")
    tEqual(steps[0].url, "http://emby.test:8096/emby/Sessions/Playing", "a start first")
    tEqual(steps[0].headers["X-Emby-Token"], "token-secret", "the token goes in a header")
    tEqual(instr(1, steps[0].url + steps[0].body, "token-secret"), 0, "and nowhere else")
    started = embyCopy()
    started.started = true
    tEqual(reportSteps(started, "playing", 60)[0].url, "http://emby.test:8096/emby/Sessions/Playing/Progress", "then progress")
    tEqual(ParseJson(reportSteps(started, "paused", 60)[0].body).IsPaused, true, "paused says so")
    tEqual(reportSteps(started, "stopped", 60).count(), 1, "a started one is only stopped")
    tEqual(reportSteps(embyCopy(), "stopped", 60).count(), 2, "one never started is started first")
    tEqual(reportSteps(embyCopy(), "watched", 0)[0].method, "POST", "watched")
    tEqual(reportSteps(embyCopy(), "unwatched", 0)[0].method, "DELETE", "unwatched")
    tEqual(embyStep("DELETE", "/x").headers.doesExist("Content-Type"), false, "no body, no type")
    tCheck(instr(1, endStream(embyCopy()).url, "/Videos/ActiveEncodings?DeviceId=client-1&PlaySessionId=abc") > 0, "this stream's encoding")
    tEqual([copyServer("7"), copyServer("emby-8d3c:101")], ["srv-1", "emby-8d3c"], "whose copy")
    tEqual(plexStep("/x").url, "http://plex.test:32400/x", "Plex's address")
    ' Plex hears exactly what the app has always told it.
    routes()
    opTimeline({ratingKey: "7", state: "playing", position: 60, duration: 6942})
    tEqual(reportSteps(plexCopy(), "playing", 60)[0].url, tRequests("/:/timeline")[0].url, "the same place report")
    deliverPlexReport({key: "7", watched: "yes"}, "")
    deliverPlexReport({key: "7", watched: "no"}, "")
    tEqual(reportSteps(plexCopy(), "watched", 0)[0].url, tRequests("/:/scrobble")[0].url, "the same watched mark")
    tEqual(reportSteps(plexCopy(), "unwatched", 0)[0].url, tRequests("/:/unscrobble")[0].url, "and unwatched")
end sub

sub sendTests()
    resetTask(bothStore())
    routes()
    before = tRequests().count()
    oks = sendSteps([reportSteps(embyCopy(), "stopped", 60), reportSteps(plexCopy(), "stopped", 60)])
    tEqual(oks, [true, true], "both took it")
    tEqual(sentSince(before), ["POST /Sessions/Playing", "GET /:/timeline", "POST /Sessions/Playing/Stopped"], "servers side by side, each in order")
    tEqual(GetGlobalAA().tBatches, [2, 1], "in two waits")
    tRoute("POST", "/Sessions/Playing", 0, invalid)
    before = tRequests().count()
    tEqual(sendSteps([reportSteps(embyCopy(), "stopped", 60)]), [false], "not reached")
    tEqual(sentSince(before).count(), 1, "the rest is not sent")
    tEqual(sendSteps([[]]), [false], "nothing to say")
end sub

sub playItemTests()
    resetTask(plexStore())
    routes()
    tEqual(opItem({ratingKey: "7"}).session, invalid, "a Plex home reports as it always did")
    resetTask(bothStore())
    routes()
    tEqual(len(opItem({ratingKey: "7"}).session), 32, "with Emby beside it Plex's title is told to both")
    resetTask(embyStore())
    routes()
    result = runOp({op: "item", ratingKey: "emby-8d3c:101"})
    tCheck(result.ok, "Emby's file")
    tEqual([result.uri, result.item.ratingKey, len(result.session)], ["http://emby.test:8096", "emby-8d3c:101", 32], "where and what")
    tEqual(tRequests().count(), 1, "in one request")
    tRoute("GET", "/Items/101?", 404, invalid)
    freshTask()
    tEqual(embyPlayItem("emby-8d3c:101").message, "Emby would not play this title. Check that this account can watch it on this server.", "not for this account")
    tRoute("GET", "/Items/101?", 0, invalid)
    freshTask()
    tEqual(embyPlayItem("emby-8d3c:101").message, "Could not reach Home Emby. Check that it is on, then try again.", "away")
end sub

' ---- Playing ----

sub playingTests()
    ' Emby alone: a start, progress, a stop.
    resetTask(embyStore())
    routes()
    item = msEmbyItem(tFixture("emby/item-movie"), "emby-8d3c")
    result = runOp({op: "playReport", state: "playing", position: 60, copy: embyCopy(), others: invalid, item: item})
    tEqual([result.ok, result.others.count(), result.copy.started], [true, 0, true], "started")
    tEqual(sentSince(0), ["POST /Sessions/Playing"], "no other server to look on")
    result = runOp({op: "playReport", state: "playing", position: 70, copy: result.copy, others: result.others})
    result = runOp({op: "playReport", state: "stopped", position: 80, copy: result.copy, others: result.others})
    tEqual(sentSince(1), ["POST /Sessions/Playing/Progress", "POST /Sessions/Playing/Stopped"], "then the stop, last")
    tEqual(ParseJson(tRequests("/Stopped")[0].body).PlaySessionId, "abc", "of the same session")
    ' Emby playing, Plex told as well.
    resetTask(bothStore())
    routes()
    result = runOp({op: "playReport", state: "playing", position: 60, copy: embyCopy(), others: invalid, item: item})
    tEqual(fieldOf(result.others, "key"), ["7"], "Plex's copy is found")
    tEqual(tRequests("/:/timeline").count(), 1, "and told")
    before = tRequests().count()
    result = runOp({op: "playReport", state: "playing", position: 70, copy: result.copy, others: result.others})
    tEqual(sentSince(before), ["POST /Sessions/Playing/Progress", "GET /:/timeline"], "after that one request each")
    before = tRequests().count()
    result = runOp({op: "playReport", state: "playing", position: 6500, copy: result.copy, others: result.others})
    tCheck(result.marked, "watched at ninety percent")
    tEqual(sentSince(before), ["POST /Sessions/Playing/Progress", "GET /:/scrobble", "POST /Users/user-1/PlayedItems/101"], "said on both")
    before = tRequests().count()
    result = runOp({op: "playReport", state: "playing", position: 6510, copy: result.copy, others: result.others, marked: result.marked})
    tEqual(sentSince(before), ["POST /Sessions/Playing/Progress"], "once")
    ' Plex playing, Emby told as well: Plex marks what it plays itself.
    resetTask(bothStore())
    routes()
    plexItem = msPlexItems(plexArrival())[0]
    result = runOp({op: "playReport", state: "playing", position: 60, copy: plexCopy(), others: invalid, item: plexItem})
    tEqual([fieldOf(result.others, "key")[0], result.others[0].started], ["emby-8d3c:101", true], "Emby's copy is found and started")
    before = tRequests().count()
    result = runOp({op: "playReport", state: "stopped", position: 6500, copy: result.copy, others: result.others})
    tEqual(sentSince(before), ["GET /:/timeline", "POST /Sessions/Playing/Stopped", "POST /Users/user-1/PlayedItems/101"], "stopped before it is marked")
    ' A copy of another length only hears that it was watched.
    resetTask(bothStore())
    routes()
    long = embyCopy()
    long.duration = 9000
    result = runOp({op: "playReport", state: "playing", position: 60, copy: plexCopy(), others: [long]})
    tEqual(tRequests("emby.test").count(), 0, "no place for another cut")
    runOp({op: "playReport", state: "playing", position: 6500, copy: plexCopy(), others: [long]})
    tEqual(tRequests("/PlayedItems/").count(), 1, "but watched")
    ' Nothing before playback has a position, and an encoding is ended with its stop.
    resetTask(embyStore())
    routes()
    copy = embyCopy()
    copy.transcoding = true
    opPlayReport({state: "stopped", position: 0, copy: copy, others: []})
    tEqual(sentSince(0), ["DELETE /Videos/ActiveEncodings"], "only the encoding is ended")
end sub

sub otherCopyTests()
    resetTask(embyStore())
    tEqual(otherCopies({ratingKey: "emby-8d3c:101", tmdbId: "329865", plexType: "movie"}), [], "one server, no search")
    tEqual(tRequests().count(), 0, "nothing asked")
    resetTask(bothStore())
    routes()
    tEqual(otherCopies(invalid), [], "nothing known")
    tEqual(findOther("Plex", "movie", {tmdbId: "1", title: "Arrival", year: 2016}), invalid, "the name alone is not enough")
    tEqual(otherCopies({ratingKey: "7", tmdbId: "", plexType: "movie"})[0].key, "emby-8d3c:101", "the id is read when missing")
    ' Episodes: by the show's id, season and number.
    tRoute("GET", "IncludeItemTypes=Series", 200, tFixture("emby/series-page"))
    tRoute("GET", "/Shows/200/Episodes", 200, tFixture("emby/episodes"))
    tRoute("GET", "/Items/200?", 200, tFixture("emby/series-page").Items[0])
    show = {MediaContainer: {Metadata: [{ratingKey: "50", title: "Breaking Bad", type: "show", year: 2008, Guid: [{id: "tmdb://1396"}]}]}}
    tRoute("GET", "/library/metadata/50", 200, show)
    tRoute("GET", "/all?type=2", 200, show)
    tRoute("GET", "/library/metadata/50/allLeaves", 200, {MediaContainer: {Metadata: [{ratingKey: "52", title: "E2", type: "episode", parentIndex: 1, index: 2, duration: 2820000, grandparentRatingKey: "50"}]}})
    freshTask()
    tEqual(otherCopies({ratingKey: "52", plexType: "episode", showKey: "50", season: 1, episode: 2})[0].key, "emby-8d3c:212", "from Plex to Emby")
    freshTask()
    tEqual(otherCopies({ratingKey: "emby-8d3c:212", plexType: "episode", showKey: "emby-8d3c:200", season: 1, episode: 2})[0].key, "52", "and back")
    tEqual(otherCopies({ratingKey: "52", plexType: "episode", showKey: "50", season: 0, episode: 0}), [], "an episode with no number has no pair")
    tEqual(otherCopies({ratingKey: "52", plexType: "episode", showKey: "50", season: 9, episode: 9}), [], "not on the other one")
end sub

' ---- A server that is away ----

sub heldTests()
    resetTask(bothStore())
    routes()
    tRoute("POST", "/Sessions/Playing", 0, invalid)
    result = runOp({op: "playReport", state: "stopped", position: 900, copy: plexCopy(), others: [embyCopy()]})
    tCheck(result.ok, "Plex took it")
    held = msStoreRead().pendingReports
    tEqual([held.count(), held[0].server, held[0].key, held[0].position], [1, "emby-8d3c", "emby-8d3c:101", 900], "Emby's is kept")
    tEqual(instr(1, FormatJson(held), "token"), 0, "without a token")
    copies = [embyCopy()]
    tEqual(tellCopies(copies, ["playing"], 900), [false], "still away")
    tCheck(not copies[0].started, "so it was not started")
    ' Emby is back: the next thing Plex or Emby is told brings it along.
    freshTask()
    item = tFixture("emby/item-movie")
    item.UserData.LastPlayedDate = "2020-01-01T00:00:00.0000000Z"
    tRoute("GET", "/Items/101?", 200, item)
    tRoute("POST", "/Sessions/Playing", 204, invalid)
    before = tRequests().count()
    flushPlexReports()
    tEqual(sentSince(before), ["GET /Users/user-1/Items/101", "POST /Sessions/Playing", "POST /Sessions/Playing/Stopped"], "sent once it answers")
    tEqual(msArray(msStoreRead().pendingReports).count(), 0, "and let go")
    ' Watched and unwatched are kept as what they are.
    tRoute("POST", "/PlayedItems/101", 0, invalid)
    markEverywhere({mark: "watched", keys: ["emby-8d3c:101"]})
    tEqual(msStoreRead().pendingReports[0].watched, "yes", "watched is held")
    tRoute("DELETE", "/PlayedItems/101", 0, invalid)
    markEverywhere({mark: "unwatched", keys: ["emby-8d3c:101"]})
    held = msStoreRead().pendingReports
    tEqual([held.count(), held[0].watched], [1, "no"], "the newer one replaces it")
    tRoute("DELETE", "/PlayedItems/101", 200, {})
    tCheck(deliverEmbyReport(held[0], "stopped"), "delivered as it was meant")
    tEqual(tRequests("/PlayedItems/")[tRequests("/PlayedItems/").count() - 1].method, "DELETE", "unwatched")
    ' Emby saw the title after the report: the report is old news.
    store = bothStore()
    store.pendingReports = [{server: "emby-8d3c", key: "emby-8d3c:101", position: 5, duration: 6942, watched: "", at: msNow() - 5 * 86400}]
    resetTask(store)
    routes()
    item.UserData.LastPlayedDate = CreateObject("roDateTime").toISOString()
    tRoute("GET", "/Items/101?", 200, item)
    before = tRequests().count()
    flushPlexReports()
    tEqual(sentSince(before).count(), 1, "read, not sent")
    tEqual(msArray(msStoreRead().pendingReports).count(), 0, "dropped")
    ' Signed out of that server: dropped without asking.
    store = plexStore()
    store.pendingReports = [{server: "emby-8d3c", key: "emby-8d3c:101", position: 5, duration: 6942, watched: "", at: msNow()}]
    resetTask(store)
    flushPlexReports()
    tEqual([tRequests().count(), msArray(msStoreRead().pendingReports).count()], [0, 0], "its server is no longer set up")
    ' Both servers' held titles are read at once.
    store = bothStore()
    store.pendingReports = [{server: "emby-8d3c", key: "emby-8d3c:101", position: 5, duration: 6942, watched: "", at: msNow()}, {server: "srv-1", key: "7", position: 5, duration: 6942, watched: "", at: msNow()}]
    resetTask(store)
    askHeldAhead(store.pendingReports, msNow())
    tEqual(GetGlobalAA().tBatches, [2], "together")
end sub

' ---- Someone signs out, and the next person signs in to the same server ----

function aloneStore(kind as string, person as string) as object
    if kind = "Plex"
        store = plexStore()
        store.plexToken = "account-of-" + person
        store.serverToken = "server-token-of-" + person
        return store
    end if
    store = {clientId: "client-1"}
    store[lcase(kind)] = {id: "8d3c", name: "Home", address: "http://" + lcase(kind) + ".test:8096", token: "token-of-" + person, userId: person, userName: person}
    return store
end function

function titleOn(kind as string) as string
    if kind = "Plex" then return "7"
    return lcase(kind) + "-8d3c:101"
end function

sub nextPersonSignsIn()
    kind = GetGlobalAA().tKind
    msStoreWrite(msSignOutChanges(msStoreRead(), kind, 1))
    msStoreWrite(aloneStore(kind, "next"))
end sub

function heldCount() as integer
    return msArray(msStoreRead().pendingReports).count()
end function

sub signOutTests()
    for each kind in ["Plex", "Emby", "Jellyfin"]
        GetGlobalAA().tKind = kind
        key = titleOn(kind)
        copy = {key: key, duration: 6942, session: "abc", started: false, transcoding: false}
        ' Held while the server was away.
        resetTask(aloneStore(kind, "first"))
        tellCopies([copy], ["stopped"], 900)
        tEqual(heldCount(), 1, kind + ": held while its server is away")
        nextPersonSignsIn()
        tEqual(heldCount(), 0, kind + ": let go with the sign-in")
        ' On its way during the sign-out.
        for each state in ["stopped", "watched", "unwatched"]
            resetTask(aloneStore(kind, "first"))
            GetGlobalAA().tMeanwhile = nextPersonSignsIn
            tellCopies([copy], [state], 900)
            tEqual([tRequests().count() > 0, heldCount()], [true, 0], kind + ": " + state + " on its way is not held for the next person")
        end for
        ' One that got through does not let go of what the next person holds, nor send it as the last one.
        resetTask(aloneStore(kind, "first"))
        tRoute("*", "http", 200, {})
        GetGlobalAA().tMeanwhile = nextPersonHolds
        tellCopies([copy], ["watched"], 0)
        tEqual([tRequests().count(), heldCount()], [1, 1], kind + ": the next person's own stays held")
        ' Made before the sign-out, and its turn came after it.
        resetTask(aloneStore(kind, "first"))
        who = msAccountsNow(m.store)
        nextPersonSignsIn()
        tRoute("*", "http", 200, {})
        runOp({op: "playReport", who: who, state: "stopped", position: 6900, copy: copy, others: []})
        tEqual([tRequests().count(), heldCount()], [0, 0], kind + ": one that waited is not sent as the next person")
        runOp({op: "playReport", who: msAccountsNow(msStoreRead()), state: "stopped", position: 900, copy: copy, others: []})
        tCheck(tRequests().count() > 0, kind + ": the next person's own is")
        ' The same person's renewed sign-in, or a server that was only away, keeps what is held.
        resetTask(aloneStore(kind, "first"))
        tellCopies([copy], ["stopped"], 900)
        m.store = msStoreRead()
        if kind <> "Plex"
            account = msAccount(aloneStore(kind, "first"), kind)
            account.token = "renewed"
            keepEmby(account, kind)
            tEqual(heldCount(), 1, kind + ": a renewed sign-in keeps it")
            account.userId = "next"
            keepEmby(account, kind)
            tEqual(heldCount(), 0, kind + ": another person's does not")
        end if
    end for
    ' A home with only Plex sends its own way.
    GetGlobalAA().tKind = "Plex"
    resetTask(aloneStore("Plex", "first"))
    GetGlobalAA().tMeanwhile = nextPersonSignsIn
    tCheck(not sendPlexReport({server: "srv-1", key: "7", position: 900, duration: 6942, watched: "", at: msNow(), state: "stopped"}), "not taken")
    tEqual(heldCount(), 0, "and not held for the next person")
    resetTask(aloneStore("Plex", "first"))
    who = msAccountsNow(m.store)
    nextPersonSignsIn()
    tRoute("*", "http", 200, {})
    runOp({op: "timeline", who: who, ratingKey: "7", state: "stopped", position: 9, duration: 90})
    runOp({op: "playlistPlayed", who: who, target: {ratingKey: "7", duration: 6942}, state: "stopped", position: 900, duration: 6942})
    tEqual([tRequests().count(), heldCount()], [0, 0], "nothing that waited goes to the next person")
    resetTask(aloneStore("Plex", "first"))
    tEqual(reportsAs(), msAccountsNow(m.store), "a request reports as who is signed in")
    m.who = who
    tEqual(reportsAs(), who, "unless it was made for someone")
    m.who = invalid
    ' The other server's stay.
    resetTask(bothStore())
    tellCopies([plexCopy(), embyCopy()], ["stopped", "stopped"], 900)
    msStoreWrite(msSignOutChanges(msStoreRead(), "Plex", 0))
    held = msStoreRead().pendingReports
    tEqual([held.count(), held[0].key], [1, "emby-8d3c:101"], "signing out of Plex leaves Emby's")
end sub

sub nextPersonHolds()
    nextPersonSignsIn()
    kind = GetGlobalAA().tKind
    server = "srv-1"
    if kind <> "Plex" then server = lcase(kind) + "-8d3c"
    msStoreWrite({pendingReports: [{server: server, key: titleOn(kind), position: 5, duration: 6942, watched: "", at: msNow()}]})
end sub

sub accountChangeTests()
    held = [{server: "srv-1", key: "7", position: 5, duration: 6942, watched: "", at: msNow()}]
    ' Another Plex account signed in to over this one.
    store = plexStore()
    store.pendingReports = held
    resetTask(store)
    tRoute("GET", "/api/v2/pins/", 200, {authToken: "another-account"})
    tRoute("GET", "/api/v2/user", 200, {username: "next"})
    opPinCheck({pin: {id: "1", code: "abcd"}})
    tEqual(heldCount(), 0, "another Plex account starts with nothing held")
    ' The server list asked for as the last person is not kept for the next.
    resetTask(aloneStore("Plex", "first"))
    GetGlobalAA().tKind = "Plex"
    GetGlobalAA().tAnswering = {"http://plex.test:32400": true}
    tRoute("GET", "/api/v2/resources", 200, [{name: "Basement", clientIdentifier: "srv-1", provides: "server", owned: true, accessToken: "server-token-of-first", connections: [{uri: "http://plex.test:32400", local: true, relay: false}]}])
    GetGlobalAA().tMeanwhile = nextPersonSignsIn
    tCheck(not opPlexServers().ok, "the account changed while Plex answered")
    tEqual(msStoreRead().serverToken, "server-token-of-next", "the next person's server sign-in is theirs")
    ' A sign-in from another device, and a sign-out here while Plex answered: the sign-out stands.
    resetTask(aloneStore("Plex", "first"))
    msStoreOwner("bob")
    msStoreOwnAccount(aloneStore("Plex", "first"))
    m.store = msStoreRead()
    GetGlobalAA().tMeanwhile = nextPersonSignsIn
    adoptPlex({removed: false, token: "from-elsewhere", name: "x", serverId: "srv-1", changedAt: 1766000000000&, seerrUrl: ""}, {})
    tEqual(msStoreRead().plexToken, "account-of-next", "the last person's sign-in does not come back")
    ' Someone else signs in to Emby while Plex answers, and Plex cannot be reached.
    resetTask(aloneStore("Plex", "first"))
    msStoreOwner("bob")
    both = aloneStore("Plex", "first")
    both.emby = msMap(aloneStore("Emby", "first").emby)
    msStoreOwnAccount(both)
    m.store = msStoreRead()
    GetGlobalAA().tMeanwhile = nextPersonOnEmby
    tCheck(not adoptPlex({removed: false, token: "from-elsewhere", name: "x", serverId: "srv-1", changedAt: 1766000000000&, seerrUrl: ""}, {}), "not taken")
    tEqual([msStoreRead().plexToken, msStoreRead().emby.userId], ["account-of-first", "someone-new"], "Plex as before, the next person on Emby")
    ' The same account with news keeps what waits for its server; another account does not.
    for each token in ["account-of-first", "someone-else"]
        resetTask(aloneStore("Plex", "first"))
        msStoreOwner("bob")
        store = aloneStore("Plex", "first")
        store.pendingReports = held
        msStoreOwnAccount(store)
        m.store = msStoreRead()
        tRoute("GET", "/api/v2/resources", 200, [{name: "Basement", clientIdentifier: "srv-1", provides: "server", owned: true, accessToken: "t", connections: [{uri: "http://plex.test:32400", local: true, relay: false}]}])
        GetGlobalAA().tAnswering = {"http://plex.test:32400": true}
        tCheck(adoptPlex({removed: false, token: token, name: "x", serverId: "srv-1", changedAt: 1766000000000&, seerrUrl: ""}, {}), "taken")
        kept = 0
        if token = "account-of-first" then kept = 1
        tEqual(heldCount(), kept, "held after news of " + token)
    end for
    msStoreOwner("")
    ' A favorite on its way during the sign-out.
    resetTask(aloneStore("Emby", "first"))
    GetGlobalAA().tKind = "Emby"
    GetGlobalAA().tMeanwhile = nextPersonSignsIn
    opEmbyWatch({on: true, title: "Arrival", kind: "movie", key: "emby-8d3c:101"})
    tEqual([tRequests("/FavoriteItems/").count() > 0, msArray(msStoreRead().pendingFavorites).count()], [true, 0], "a favorite is not held for the next person")
    ' A report of a profile no longer in use goes to its own account.
    resetTask(aloneStore("Emby", "shared"))
    msStoreOwner("bob")
    msStoreOwnAccount(aloneStore("Emby", "bob"))
    who = msAccountsNow(msStoreRead())
    msStoreOwner("alice")
    runOp({op: "playReport", who: who, state: "stopped", position: 900, copy: embyCopy(), others: []})
    ' On the screen's own thread, where Alice is in use.
    msStoreOwner("alice")
    tEqual(heldCount(), 0, "nothing is held for the profile now in use")
    msStoreOwner("bob")
    tEqual(heldCount(), 1, "it waits for the one that watched")
    msStoreOwner("")
end sub

' ---- Marks ----

sub markTests()
    resetTask(bothStore())
    routes()
    tCheck(serverIsSetUp("7") and serverIsSetUp("emby-8d3c:101") and not serverIsSetUp("emby-other:1"), "servers in use")
    result = runOp({op: "plexMark", mark: "watched", ratingKey: "7", keys: ["7", "emby-8d3c:101"]})
    tCheck(result.ok, "watched")
    tEqual(sentSince(0), ["GET /:/scrobble", "POST /Users/user-1/PlayedItems/101"], "on both at once")
    tEqual(GetGlobalAA().tBatches, [2], "in one wait")
    tRoute("PUT", "/actions/removeFromContinueWatching", 200, {})
    before = tRequests().count()
    result = runOp({op: "plexMark", mark: "removeContinue", ratingKey: "7", keys: ["7", "emby-8d3c:212"], hide: "emby-8d3c:200"})
    tCheck(result.ok, "taken off")
    tEqual(sentSince(before), ["PUT /actions/removeFromContinueWatching"], "Plex forgets it; Emby's place is left alone")
    tCheck(msStoreRead().embyHidden["emby-8d3c:200"] <> invalid, "and this Roku hides it by its show")
    markEverywhere({mark: "removeContinue", keys: ["emby-8d3c:101"]})
    tCheck(msStoreRead().embyHidden["emby-8d3c:101"] <> invalid, "or by itself")
    tCheck(not markEverywhere({mark: "watched", keys: ["emby-other:1"]}).ok, "no server for it")
    ' A season, in groups; Emby being away is asked once, and told all of it later.
    keys = []
    for i = 201 to 210
        keys.push("emby-8d3c:" + i.toStr())
        keys.push(i.toStr())
    end for
    resetTask(bothStore())
    routes()
    tRoute("POST", "/PlayedItems/2", 200, {})
    tCheck(runOp({op: "plexMark", mark: "watched", ratingKey: keys[0], keys: keys}).ok, "a season")
    tEqual([tRequests("/:/scrobble").count(), tRequests("/PlayedItems/").count()], [10, 10], "every episode on both")
    tEqual(GetGlobalAA().tBatches, [8, 8, 4], "eight at a time")
    resetTask(bothStore())
    routes()
    tRoute("POST", "/PlayedItems/2", 0, invalid)
    oks = sendGroups([{key: "201"}], [[]])
    tEqual(oks, [false], "nothing to send")
    tCheck(runOp({op: "plexMark", mark: "watched", ratingKey: keys[0], keys: keys}).ok, "Plex took it")
    tEqual([tRequests("/:/scrobble").count(), tRequests("/PlayedItems/").count()], [10, 4], "Emby is not asked again")
    held = msStoreRead().pendingReports
    tEqual([held.count(), held[0].key, held[9].key, held[9].watched], [10, "emby-8d3c:201", "emby-8d3c:210", "yes"], "all ten are held for it")
    ' A Plex home goes the way it always did.
    resetTask(plexStore())
    routes()
    runOp({op: "plexMark", mark: "watched", ratingKey: "7"})
    tEqual([tRequests().count(), GetGlobalAA().tBatches.count()], [1, 0], "one request")
end sub

' ---- The playlist's own copy ----

sub playlistTests()
    resetTask(bothStore())
    routes()
    request = {op: "playlistPlayed", kind: "movie", title: "Arrival", year: 2016, tmdbId: "329865", position: 600, duration: 6942, state: "playing"}
    result = runOp(request)
    tEqual(fieldOf(result.target.copies, "key"), ["emby-8d3c:101", "7"], "found on both, by server name")
    tEqual([tRequests("/:/timeline").count(), tRequests("/Sessions/Playing").count()], [1, 1], "both told")
    request.target = result.target
    request.state = "stopped"
    before = tRequests().count()
    result = runOp(request)
    tEqual(sentSince(before), ["POST /Sessions/Playing/Stopped", "GET /:/timeline"], "without looking again")
    request.position = 6500
    before = tRequests().count()
    result = runOp(request)
    tEqual([result.ok, result.marked], [true, true], "watched")
    tEqual(sentSince(before), ["POST /Users/user-1/PlayedItems/101", "GET /:/scrobble"], "on both")
    ' Not on any server, and a server being away.
    tEqual(runOp({op: "playlistPlayed", kind: "movie", title: "Nothing Like It", year: 1999, tmdbId: "3", position: 5, duration: 10, state: "playing"}).target, {none: true}, "not asked again")
    resetTask(bothStore())
    tEqual(runOp({op: "playlistPlayed", kind: "movie", title: "Arrival", year: 2016, tmdbId: "329865", position: 5, duration: 10, state: "playing"}).target, invalid, "asked again next time")
    store = bothStore()
    store.playlistWatch = false
    resetTask(store)
    tCheck(not playlistPlayedEverywhere(request).ok and not playlistStateEverywhere({key: "k"}).ok, "switched off")
    tEqual(tRequests().count(), 0, "asks nothing")
    ' The page shows the place of the server that saw it last.
    resetTask(bothStore())
    routes()
    result = runOp({op: "playlistPlexState", key: "k", kind: "movie", title: "Arrival", year: 2016, tmdbId: "329865"})
    tEqual([result.ok, result.key, result.mark.ratingKey, result.mark.offset], [true, "k", "emby-8d3c:101", 1200], "Emby's")
    ' An episode, on Emby alone.
    resetTask(embyStore())
    tRoute("GET", "IncludeItemTypes=Series", 200, tFixture("emby/series-page"))
    tRoute("GET", "/Shows/200/Episodes", 200, tFixture("emby/episodes"))
    copies = playlistCopies({kind: "episode", seriesTitle: "Breaking Bad", seriesTmdbId: "1396", season: 1, episode: 2})
    tEqual([copies.count(), copies[0].ratingKey, copies[0].offset], [1, "emby-8d3c:212", 600], "by its show")
end sub

' ---- The player's queue ----

sub queueTests()
    waiting = []
    msReportAdd(waiting, {play: 1, state: "playing", position: 10})
    msReportAdd(waiting, {play: 1, state: "playing", position: 20})
    tEqual(fieldOf(waiting, "position"), [20], "a newer place replaces one still waiting")
    msReportAdd(waiting, {play: 1, state: "stopped", position: 25})
    tEqual(fieldOf(waiting, "state"), ["stopped"], "nothing is said to be playing once it stopped")
    msReportAdd(waiting, {play: 2, state: "playing", position: 1})
    tEqual(fieldOf(waiting, "state"), ["stopped", "playing"], "the next title waits for that stop")
    msReportAdd(waiting, {play: 2, state: "paused", position: 2})
    tEqual(fieldOf(waiting, "position"), [25, 2], "and keeps only its own newest")
end sub

' The next person signs in to Emby alone.
sub nextPersonOnEmby()
    store = msStoreRead()
    account = msMap(store.emby)
    account.userId = "someone-new"
    msStoreWrite({emby: account})
end sub
