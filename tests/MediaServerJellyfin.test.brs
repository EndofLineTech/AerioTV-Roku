' Jellyfin through MediaServerTask against canned answers: its requests and headers, the two ways to
' sign in, playing and reporting, its place in sync and with the request server, and homes that have
' it beside Plex and Emby. The answers in tests/fixtures/media-server/jellyfin are copies of the
' Android app's.

sub main()
    ruleTests()
    pathTests()
    codeTests()
    signInTests()
    readTests()
    playTests()
    reportTests()
    markTests()
    togetherTests()
    screenTests()
    adoptTests()
    requestServerTests()
    budgetTests()
    tDone("MediaServerJellyfin")
end sub

' ---- Harness ----

function plexStore() as object
    return {clientId: "client-1", plexToken: "fake-account-token", plexUser: "testuser", serverId: "srv-1", serverName: "Basement", serverUri: "http://plex.test:32400", serverToken: "fake-server-token"}
end function

function embyStore() as object
    return {clientId: "client-1", emby: {id: "8d3c", name: "Home Emby", address: "http://emby.test:8096", token: "token-secret", userId: "user-1", userName: "alex"}}
end function

function jellyfinStore() as object
    return {clientId: "client-1", jellyfin: {id: "7c1d", name: "Home Jellyfin", address: "http://jellyfin.test:8096", token: "token-secret", userId: "a001", userName: "alex"}}
end function

' All three, or the ones named.
function allStore(kinds = "Emby Jellyfin Plex" as string) as object
    store = {clientId: "client-1"}
    if instr(1, kinds, "Plex") > 0 then store.append(plexStore())
    if instr(1, kinds, "Emby") > 0 then store.append(embyStore())
    if instr(1, kinds, "Jellyfin") > 0 then store.append(jellyfinStore())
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

function jfKey(id as string) as string
    return "jellyfin-7c1d:" + jfId(id)
end function

function jfId(id as string) as string
    return "0000000000000000000000000000" + id
end function

' Every server has The Matrix: Jellyfin 0105, Emby 105 and Plex 9.
sub jellyfinRoutes()
    at = "jellyfin.test:8096"
    tRoute("GET", at + "/UserViews", 200, tFixture("jellyfin/views"))
    tRoute("GET", at + "/Items?", 200, {Items: [tFixture("jellyfin/item-movie")], TotalRecordCount: 1})
    tRoute("GET", at + "/Items?UserId=a001&Recursive=true&IncludeItemTypes=Movie,Series&Filters=IsFavorite", 200, tFixture("jellyfin/favorites"))
    tRoute("GET", at + "/Items/Latest", 200, tFixture("jellyfin/latest-movies"))
    tRoute("GET", at + "/UserItems/Resume?UserId=a001&IncludeItemTypes=Movie", 200, {Items: [tFixture("jellyfin/item-movie")]})
    tRoute("GET", at + "/UserItems/Resume?UserId=a001&IncludeItemTypes=Episode", 200, tFixture("jellyfin/resume"))
    tRoute("GET", at + "/Shows/NextUp", 200, tFixture("jellyfin/nextup"))
    tRoute("GET", at + "/Items/" + jfId("0105"), 200, tFixture("jellyfin/item-movie"))
    tRoute("GET", at + "/Items/" + jfId("0200"), 200, tFixture("jellyfin/series-page").Items[0])
    tRoute("GET", at + "/Shows/" + jfId("0200") + "/Episodes", 200, tFixture("jellyfin/episodes"))
    tRoute("GET", at + "/MediaSegments/", 200, tFixture("jellyfin/media-segments"))
    tRoute("POST", at + "/Sessions/Playing", 204, invalid)
    tRoute("*", at + "/UserPlayedItems/", 200, tFixture("jellyfin/played"))
    tRoute("*", at + "/UserFavoriteItems/", 200, tFixture("jellyfin/favorite"))
    tRoute("DELETE", at + "/Videos/ActiveEncodings", 204, invalid)
end sub

' The same film as Emby would send it: Emby's own answer, renamed.
function embyMatrix() as object
    item = tFixture("emby/item-movie")
    item.Id = "105"
    item.Name = "The Matrix"
    item.ProductionYear = 1999
    item.ProviderIds = {Tmdb: "603"}
    item.RunTimeTicks = 3600000000&
    return item
end function

function plexMatrix() as object
    return {MediaContainer: {Metadata: [{ratingKey: "9", title: "The Matrix", type: "movie", year: 1999, duration: 360000, Guid: [{id: "tmdb://603"}]}]}}
end function

sub otherRoutes()
    tRoute("GET", "emby.test:8096/emby/Users/user-1/Items", 200, {Items: [embyMatrix()], TotalRecordCount: 1})
    tRoute("GET", "emby.test:8096/emby/Users/user-1/Items/105?", 200, embyMatrix())
    tRoute("GET", "emby.test:8096/emby/Users/user-1/Views", 200, tFixture("emby/views"))
    tRoute("*", "emby.test:8096/emby/Sessions/", 204, invalid)
    tRoute("*", "emby.test:8096/emby/Users/user-1/FavoriteItems/", 200, tFixture("emby/favorite"))
    tRoute("*", "emby.test:8096/emby/Users/user-1/PlayedItems/", 200, tFixture("emby/played"))
    tRoute("GET", "plex.test:32400/library/sections", 200, tFixture("plex-sections"))
    tRoute("GET", "/all?type=1", 200, plexMatrix())
    tRoute("GET", "/library/metadata/9", 200, plexMatrix())
    tRoute("GET", "plex.test:32400/:/", 200, {})
    ' Plex answers, with nothing, what the rest of it is asked: one that does not answer is left
    ' alone for the rest of a request, and these counts are for a Plex that is on.
    tRoute("GET", "plex.test:32400/library/onDeck", 200, {MediaContainer: {size: 0}})
    tRoute("GET", "/recentlyAdded", 200, {MediaContainer: {size: 0}})
end sub

function matrixCard(keys = {} as object) as object
    card = msCard({title: "The Matrix", year: 1999, tmdbId: "603"})
    card.append(keys)
    return card
end function

' ---- Rules ----

sub ruleTests()
    q = chr(34)
    tEqual(msJellyfinHeaders("client-1", "0.3.1", "t"), {"Accept": "application/json", "Authorization": "MediaBrowser Token=" + q + "t" + q + ", Client=" + q + "AerioTV" + q + ", Device=" + q + "Roku" + q + ", DeviceId=" + q + "client-1" + q + ", Version=" + q + "0.3.1" + q}, "everything in the one header Jellyfin 12 takes")
    tEqual(instr(1, msJellyfinHeaders("c", "1", "")["Authorization"], "Token"), 0, "no token before a sign-in")
    tEqual(msServerHeaders("Jellyfin", "c", "1", "t"), msJellyfinHeaders("c", "1", "t"), "by server")
    tEqual(msServerHeaders("Emby", "c", "1", "t"), msEmbyHeaders("c", "1", "t"), "Emby's as they were")
    tEqual([msServerRoot("Emby", "http://a"), msServerRoot("Jellyfin", "http://a/jellyfin")], ["http://a/emby", "http://a/jellyfin"], "Jellyfin has no folder of its own; a proxy's stays")
    tEqual([msUserPath("Emby", "u", "Views", "a=1"), msUserPath("Jellyfin", "u", "Views", "a=1"), msUserPath("Jellyfin", "u", "Items/Resume", "a=1"), msUserPath("Jellyfin", "u", "Items/9", "")], ["/Users/u/Views?a=1", "/UserViews?UserId=u&a=1", "/UserItems/Resume?UserId=u&a=1", "/Items/9?UserId=u"], "a user's lists")
    tEqual([msMarkPath("Emby", "u", "PlayedItems", "9"), msMarkPath("Jellyfin", "u", "PlayedItems", "9"), msMarkPath("Jellyfin", "u", "FavoriteItems", "9")], ["/Users/u/PlayedItems/9", "/UserPlayedItems/9?UserId=u", "/UserFavoriteItems/9?UserId=u"], "a user's marks")
    code = msJellyfinCode(tFixture("jellyfin/quickconnect-initiate"))
    tEqual(code, {code: "868726", secret: "token-secret"}, "a code")
    tEqual([msJellyfinCode({Code: "1"}), msJellyfinCode("x")], [invalid, invalid], "or none")
    tEqual([msJellyfinCodeShown("868726"), msJellyfinCodeShown("1234")], ["868 726", "1234"], "in two groups")
    tCheck(instr(1, msJellyfinCodeText("868726"), "868 726") > 0 and len(msJellyfinCodeText("868726")) < 95, "one line that says where")
    states = []
    for each answer in [[200, tFixture("jellyfin/quickconnect-approved")], [200, tFixture("jellyfin/quickconnect-waiting")], [404, invalid], [401, invalid], [500, invalid], [0, invalid]]
        states.push(msJellyfinCodeState(answer[0], answer[1]))
    end for
    tEqual(states, ["approved", "waiting", "gone", "gone", "waiting", "waiting"], "what a check means")
    tEqual(msJellyfinIntro(tFixture("jellyfin/media-segments")), {start: 30, finish: 120}, "the intro")
    tEqual([msJellyfinIntro({Items: []}), msJellyfinIntro(invalid), msJellyfinIntro({Items: [{Type: "Intro", StartTicks: 5, EndTicks: 5}]}), msJellyfinIntro({Items: [{Type: "Outro", StartTicks: 0, EndTicks: 300000000}]})], [invalid, invalid, invalid, invalid], "or none")
    tEqual([msSeerrUses(1), msSeerrUses(2), msSeerrUses(3), msSeerrUses(4)], ["Plex", "Jellyfin", "Emby", ""], "what a request server signs in with")
    ' Keys, names and copies.
    tEqual([msOtherKinds(), msKeyField("Jellyfin"), msEpisodeField(jfKey("0211"))], [["Emby", "Jellyfin"], "jellyfinKey", "jellyfinKey"], "each server's place on a card")
    tEqual([msKeyLabel(jfKey("0105")), msKeyId(jfKey("0105")), msKeyTag(jfKey("0105")), msIsTaggedKey(jfKey("0105")), msIsTaggedKey("9")], ["Jellyfin", jfId("0105"), "jellyfin-7c1d", true, false], "a key says whose it is")
    card = matrixCard({ratingKey: "9", embyKey: "emby-8d3c:105"})
    msTakeServerKeys(card, matrixCard({jellyfinKey: jfKey("0105")}))
    tEqual(msCardKeys(card), ["emby-8d3c:105", jfKey("0105"), "9"], "one card, three copies, by name")
    tEqual([msTaggedKey(card), msTaggedKey({jellyfinKey: "jellyfin-1:2"}), msTaggedKey({ratingKey: "9"})], ["emby-8d3c:105", "jellyfin-1:2", ""], "the first one with a sign-in of its own")
    named = {title: "a", poster: "a.jpg"}
    msTakeNames(named, {title: "b", poster: "b.jpg"})
    tEqual([named.title, named.poster], ["b", "b.jpg"], "named and pictured by another")
    tEqual(msEpisodeKeys({ratingKey: "emby-8d3c:1", jellyfinKey: jfKey("0211"), plexKey: "7"}).count(), 3, "an episode's copies")
    ' Who is set up.
    all = allStore()
    tEqual([msOthersOn(all), msKindsOn(all), msHasOther(all), msHasOther(plexStore())], [["Emby", "Jellyfin"], ["Emby", "Jellyfin", "Plex"], true, false], "by name")
    tEqual([msSeerrAsksKind(all), msSeerrAsksKind(jellyfinStore()), msSeerrAsksKind(allStore("Jellyfin"))], [true, false, false], "a request server is asked only when it could be either")
    tEqual([msSeerrPasswordKind(jellyfinStore()), msSeerrPasswordKind(plexStore())], ["Jellyfin", ""], "whose password")
    tEqual(msBadgeKind("On Jellyfin"), msBadgeKind("On Emby"), "its badge has the same color")
    done = msSetupDoneCopy({Plex: "", Emby: "", Jellyfin: "Home"}, "")
    tEqual([done.also, done.buttons[0]], [["Plex", "Emby"], "Done"], "what the last page of setup offers")
end sub

sub pathTests()
    resetTask(jellyfinStore())
    fields = "&Fields=ProviderIds,DateCreated"
    tEqual(embyFields("Jellyfin"), mid(fields, 9), "it sends the rest unasked")
    tEqual(embyViewsPath("Jellyfin"), "/UserViews?UserId=a001&IncludeExternalContent=false", "libraries")
    tEqual(embyResumePath("show", "Jellyfin"), "/UserItems/Resume?UserId=a001&IncludeItemTypes=Episode" + fields + "&Limit=50&EnableUserData=true", "what is part way")
    tEqual(embyNextUpPath("Jellyfin"), "/Shows/NextUp?UserId=a001&EnableResumable=false" + fields + "&Limit=50&EnableUserData=true", "what is next, without what is part way")
    tEqual(embyItemPath(jfKey("0105")), "/Items/" + jfId("0105") + "?UserId=a001", "one title, asked for whole")
    tCheck(instr(1, embyLibraryPath("b001", "movie", 0, 60, "titleAsc", "Jellyfin"), "/Items?UserId=a001&ParentId=b001&Recursive=true&") = 1, "a library page")
    tCheck(instr(1, embyIndexPath("b001", "movie", "Jellyfin"), "Fields=ProviderIds&") > 0, "a whole library asks for little")
    tCheck(instr(1, embyLatestPath("b001", "movie", "Jellyfin"), "/Items/Latest?UserId=a001&ParentId=b001&") = 1, "what is new")
    tCheck(instr(1, embyFavoritesPath("Jellyfin"), "Filters=IsFavorite") > 0, "favorites")
    paths = searchPathsAll("Dune", "movie", 5)
    tEqual([paths.count(), left(paths.Jellyfin[0], 20)], [1, "/Items?UserId=a001&R"], "a search on each server set up")
    m.store = allStore()
    tEqual([searchPathsAll("Dune", "movie", 5).count(), homePathsAll("movie").count(), viewPathsAll().Jellyfin], [2, 2, [embyViewsPath("Jellyfin")]], "both")
    tEqual(embyTag("Jellyfin"), "jellyfin-7c1d", "its tag")
end sub

' ---- Signing in ----

sub codeTests()
    server = {id: "7c1d9e5b3a8f4c2e9b6d0f1a2c3e4b5d", name: "Home Jellyfin", address: "http://192.168.1.20:8096"}
    resetTask({clientId: "client-1"})
    GetGlobalAA().tReplies = [FormatJson(tFixture("jellyfin/discovery-reply")), "noise"]
    result = runOp({op: "embyFind", service: "Jellyfin"})
    tEqual([result.servers, GetGlobalAA().tAsked], [[server], "Who is JellyfinServer?"], "found on the home network, in its own words")
    runOp({op: "embyFind"})
    tEqual(GetGlobalAA().tAsked, "who is EmbyServer?", "Emby is still asked in Emby's")
    tEqual([requestKind({}), requestKind({service: "Jellyfin"}), requestKind({service: "x"})], ["Emby", "Jellyfin", "Emby"], "Emby where nothing says otherwise")
    tEqual(runOp({op: "embyServer", service: "Jellyfin", address: "10.0.0.9"}).message, "No Jellyfin server answered at that address. Check it and try again.", "nobody there")
    tRoute("GET", "192.168.1.20:8096/System/Info/Public", 200, tFixture("jellyfin/system-info-public"))
    tRoute("GET", "192.168.1.20:8096/Users/Public", 200, tFixture("jellyfin/users-public"))
    tRoute("GET", "/QuickConnect/Enabled", 200, true)
    tRoute("POST", "/QuickConnect/Initiate", 200, tFixture("jellyfin/quickconnect-initiate"))
    result = runOp({op: "embyServer", service: "Jellyfin", address: "192.168.1.20"})
    tEqual([result.ok, result.server, result.code.code], [true, server, "868726"], "a code to show")
    tEqual(tRequests("/Users/Public").count(), 0, "the users are not needed")
    asked = tRequests("/QuickConnect/Initiate")[0]
    device = result.code.device
    tCheck(device <> "" and device <> "client-1" and instr(1, asked.headers["Authorization"], device) > 0, "as a device it has not seen, so no other sign-in ends")
    code = jellyfinNewCode(server)
    tCheck(code.device <> device, "a new one each time")
    tCheck(len(jellyfinDevice()) > 20, "long enough to be the only one")
    result = runOp({op: "embyServer", service: "Jellyfin", address: "192.168.1.20", password: true})
    tEqual([result.code, result.users.count()], [invalid, tFixture("jellyfin/users-public").count()], "a password instead: its users")
    tEqual(embyUsersAt(server, "Jellyfin").count(), result.users.count(), "the same on their own")
    for each off in [[200, false], [404, invalid]]
        tRoute("GET", "/QuickConnect/Enabled", off[0], off[1])
        tEqual(jellyfinNewCode(server), invalid, "no code where its owner turned that off")
    end for
    tRoute("GET", "/QuickConnect/Enabled", 200, true)
    ' Waiting, then approved.
    check = {op: "jellyfinCode", server: server, code: code, tries: 1}
    tRoute("GET", "/QuickConnect/Connect?secret=token-secret", 200, tFixture("jellyfin/quickconnect-waiting"))
    result = runOp(check)
    tEqual([result.ok, result.message, result.code], [false, "", invalid], "not entered yet")
    tRoute("GET", "/QuickConnect/Connect?secret=token-secret", 200, tFixture("jellyfin/quickconnect-approved"))
    result = runOp(check)
    tEqual([result.ok, result.message], [false, "Jellyfin did not finish signing in with that code. Sign in with a password instead."], "approved, but not let in")
    tRoute("POST", "/Users/AuthenticateWithQuickConnect", 200, tFixture("jellyfin/authenticate"))
    result = opJellyfinCodeCheck(check)
    tEqual(result, {ok: true, name: "Home Jellyfin"}, "signed in")
    all = tRequests("/AuthenticateWithQuickConnect")
    sent = all[all.count() - 1]
    tEqual(ParseJson(sent.body), {Secret: "token-secret"}, "the secret is handed in")
    tCheck(instr(1, sent.headers["Authorization"], code.device) > 0, "by the device that asked for it")
    kept = msStoreRead()
    tEqual(kept.jellyfin, {id: server.id, name: "Home Jellyfin", address: server.address, token: "token-secret", userId: jfId("a001"), userName: "alex"}, "what is kept")
    tCheck(msTime(kept.jellyfinAt) > 1000000000000&, "with when")
    tEqual(instr(1, FormatJson(kept), code.device), 0, "not the device it signed in as")
    ' Ran out: a new code twice, then the users.
    tRoute("GET", "/QuickConnect/Connect?", 404, invalid)
    result = runOp(check)
    tEqual([result.ok, result.message, result.code.code], [false, "", "868726"], "a new code")
    check.tries = 3
    result = runOp(check)
    tEqual([result.message, result.code, result.users.count()], ["That code expired. Sign in with a password, or start again for a new code.", invalid, tFixture("jellyfin/users-public").count()], "three are enough")
end sub

sub signInTests()
    server = {id: "7c1d", name: "Home Jellyfin", address: "http://jellyfin.test:8096"}
    resetTask(allStore("Emby Plex"))
    request = {op: "embySignIn", service: "Jellyfin", server: server, userName: "alex", password: "pw-hidden"}
    tEqual(runOp(request).message, "Could not reach Home Jellyfin. Check that it is on, then try again.", "off")
    tRoute("POST", "/Users/AuthenticateByName", 401, {})
    tEqual(runOp(request).message, "Jellyfin did not accept that name and password. Check them and try again.", "a wrong password")
    tRoute("POST", "/Users/AuthenticateByName", 200, tFixture("jellyfin/authenticate"))
    tCheck(runOp(request).ok, "signed in")
    all = tRequests("/Users/AuthenticateByName")
    sent = all[all.count() - 1]
    tEqual([sent.url, ParseJson(sent.body)], ["http://jellyfin.test:8096/Users/AuthenticateByName", {Username: "alex", Pw: "pw-hidden"}], "the password is sent once")
    tEqual(instr(1, sent.headers["Authorization"], "client-1"), 0, "as a new device")
    kept = msStoreRead()
    tEqual([msKindsOn(kept), instr(1, FormatJson(kept), "pw-hidden")], [["Emby", "Jellyfin", "Plex"], 0], "beside the others, and never the password")
    tEqual(tRequests("Logout").count(), 0, "nothing signs a user out of the server")
end sub

' ---- Reading ----

sub readTests()
    resetTask(jellyfinStore())
    jellyfinRoutes()
    result = runOp({op: "embySections", service: "Jellyfin"})
    tEqual(result.sections.count(), 2, "its libraries for Setup")
    sent = tRequests("/UserViews")[0]
    tEqual([sent.headers["Authorization"] <> invalid, sent.headers["X-Emby-Token"], instr(1, sent.url, "secret")], [true, invalid, 0], "the token only in its header")
    tCheck(instr(1, sent.headers["Authorization"], "client-1") > 0, "from this Roku's own id")
    item = embyItem(jfKey("0105"))
    tEqual([item.title, item.tmdbId, item.viewOffset, item.duration], ["The Matrix", "603", 60, 360], "one title")
    tEqual(embyEpisodes(jfKey("0200")).count(), 4, "a show's episodes")
    cards = embyCards([item])
    tEqual([cards[0].jellyfinKey, msText(cards[0].embyKey), cards[0].badge, instr(1, cards[0].poster, "http://jellyfin.test:8096/Items/")], [jfKey("0105"), "", "On Jellyfin", 1], "a card that says where it is")
    tEqual(embyFind("movie", "603", "The Matrix", 1999, "Jellyfin").ratingKey, jfKey("0105"), "found by name")
    tCheck(embyHas({title: "The Matrix", year: 1999, tmdbId: "603", kind: "movie"}, "Jellyfin"), "it has that title")
    tCheck(not serverSilent("jellyfin-7c1d"), "it answered")
    tRoute("GET", "jellyfin.test", 503, invalid)
    embyGet(embyViewsPath("Jellyfin"), "Jellyfin")
    tCheck(serverSilent("jellyfin-7c1d") and not serverSilent("emby-8d3c"), "it is known to be away")
end sub

' ---- Playing ----

sub playTests()
    resetTask(jellyfinStore())
    jellyfinRoutes()
    spent = cost({op: "item", ratingKey: jfKey("0105")})
    tEqual(spent, {sent: 2, waits: 1}, "the title and its intro at once")
    result = m.top.result
    tEqual([result.uri, result.item.intro], ["http://jellyfin.test:8096", {start: 30, finish: 120}], "where, and the intro to skip")
    tEqual(msJellyfinSource({ratingKey: jfKey("0105"), partKey: ""}), jfId("0105"), "a title's own file")
    tEqual(msJellyfinSource({ratingKey: jfKey("0105"), partKey: "/Videos/1/stream?Static=true&MediaSourceId=ms-2"}), "ms-2", "or the one it names")
    stream = msEmbyStream(result, 4000, true)
    tEqual(instr(1, stream.url, "http://jellyfin.test:8096/Videos/" + jfId("0105") + "/master.m3u8?MediaSourceId=" + jfId("0105") + "&DeviceId=client-1&PlaySessionId=" + result.session), 1, "a stream it prepares")
    tEqual([stream.headers.count(), left(stream.headers[0], 34), instr(1, stream.url, "secret")], [1, "Authorization: MediaBrowser Token=", 0], "with the token in the header")
    tRoute("GET", "/Items/" + jfId("0105"), 404, invalid)
    freshTask()
    tEqual(embyPlayItem(jfKey("0105")).message, "Jellyfin would not play this title. Check that this account can watch it on this server.", "not for this account")
    tRoute("GET", "jellyfin.test", 0, invalid)
    freshTask()
    tEqual(embyPlayItem(jfKey("0105")).message, "Could not reach Home Jellyfin. Check that it is on, then try again.", "away")
end sub

function jellyfinCopy() as object
    return {key: jfKey("0105"), duration: 360, session: "abc", started: false, transcoding: false}
end function

sub reportTests()
    resetTask(jellyfinStore())
    jellyfinRoutes()
    steps = reportSteps(jellyfinCopy(), "stopped", 60)
    tEqual([steps[0].url, steps[1].url], ["http://jellyfin.test:8096/Sessions/Playing", "http://jellyfin.test:8096/Sessions/Playing/Stopped"], "a stop nobody started is started first, or 10.11 ignores it")
    tEqual(ParseJson(steps[1].body), {ItemId: jfId("0105"), PlaySessionId: "abc", PositionTicks: 600000000}, "where it stopped")
    started = jellyfinCopy()
    started.started = true
    tEqual(ParseJson(reportSteps(started, "paused", 60)[0].body), {ItemId: jfId("0105"), PlaySessionId: "abc", PositionTicks: 600000000, PlayMethod: "DirectPlay", IsPaused: true, CanSeek: true}, "a pause")
    tEqual([reportSteps(started, "watched", 0)[0].url, reportSteps(started, "unwatched", 0)[0].method], ["http://jellyfin.test:8096/UserPlayedItems/" + jfId("0105") + "?UserId=a001", "DELETE"], "its marks")
    result = runOp({op: "playReport", state: "playing", position: 60, copy: jellyfinCopy(), others: invalid, item: embyItem(jfKey("0105"))})
    tEqual([result.ok, result.others.count()], [true, 0], "one server, nobody else to tell")
    before = tRequests().count()
    copy = result.copy
    copy.transcoding = true
    runOp({op: "playReport", state: "stopped", position: 80, copy: copy, others: []})
    tEqual(sentSince(before), ["POST /Sessions/Playing/Stopped", "DELETE /Videos/ActiveEncodings"], "a stop ends the server's work")
    ' Away, then back.
    tRoute("POST", "/Sessions/Playing", 0, invalid)
    runOp({op: "playReport", state: "stopped", position: 200, copy: jellyfinCopy(), others: []})
    held = msStoreRead().pendingReports
    tEqual([held.count(), held[0].server, instr(1, FormatJson(held), "secret")], [1, "jellyfin-7c1d", 0], "kept, without a token")
    tRoute("POST", "/Sessions/Playing", 204, invalid)
    freshTask()
    before = tRequests("/Stopped").count()
    flushPlexReports()
    tEqual([msStoreRead().pendingReports.count(), tRequests("/Stopped").count() - before], [0, 1], "and told later")
    ' All three: whoever plays, the other two hear it.
    resetTask(allStore())
    otherRoutes()
    jellyfinRoutes()
    plexItem = msPlexItems(plexMatrix())[0]
    result = runOp({op: "playReport", state: "playing", position: 60, copy: {key: "9", duration: 360, session: "x", started: false, transcoding: false}, others: invalid, item: plexItem})
    tEqual(fieldOf(result.others, "key"), ["emby-8d3c:105", jfKey("0105")], "both others are found")
    runOp({op: "playReport", state: "playing", position: 350, copy: result.copy, others: result.others})
    tEqual(tRequests("PlayedItems").count(), 2, "and marked watched")
    freshTask()
    tEqual(fieldOf(otherCopies(embyItem(jfKey("0105"))), "key"), ["emby-8d3c:105", "9"], "from Jellyfin")
    freshTask()
    tEqual(findOther("Jellyfin", "movie", {tmdbId: "1", title: "The Matrix", year: 1999}), invalid, "never by name alone")
end sub

sub markTests()
    resetTask(allStore())
    otherRoutes()
    jellyfinRoutes()
    request = msMarkRequest("removeContinue", ["emby-8d3c:105", jfKey("0212")], "emby-8d3c:105", jfKey("0200"))
    tEqual([hideKey(request, jfKey("0212")), hideKey(request, "emby-8d3c:105"), hideKey({}, "emby-8d3c:1")], [jfKey("0200"), "emby-8d3c:105", "emby-8d3c:1"], "each server's own name for the row")
    runOp(request)
    store = msStoreRead()
    tEqual([store.jellyfinHidden.doesExist(jfKey("0200")), store.embyHidden.doesExist("emby-8d3c:105"), store.embyHidden.doesExist(jfKey("0200"))], [true, true, false], "hidden here, each in its own list")
    ' Favorites are Jellyfin's watchlist.
    before = tRequests().count()
    tCheck(runOp({op: "embyWatch", on: true, kind: "movie", key: "emby-8d3c:105", jellyfinKey: jfKey("0105"), title: "The Matrix", year: 1999, tmdbId: "603"}).ok, "added")
    tEqual(sentSince(before), ["POST /Users/user-1/FavoriteItems/105", "POST /UserFavoriteItems/" + jfId("0105")], "to both, with no search")
    resetTask(jellyfinStore())
    jellyfinRoutes()
    tCheck(runOp({op: "embyWatch", on: false, kind: "movie", title: "The Matrix", year: 1999, tmdbId: "603"}).ok, "taken off, found by name")
    tEqual(sentSince(1), ["DELETE /UserFavoriteItems/" + jfId("0105")], "one search first")
    tEqual(fieldOf(embyFavorites("movie", "Jellyfin"), "title"), ["The Matrix"], "its favorites")
end sub

' ---- Beside the others ----

sub togetherTests()
    resetTask(allStore())
    otherRoutes()
    jellyfinRoutes()
    askTogether(["/library/sections"], viewPathsAll())
    tEqual(GetGlobalAA().tBatches, [3], "three servers at once")
    views = embyViewsOnce()
    servers = {}
    for each view in views
        servers[view.server] = true
    end for
    tEqual([servers.count(), tRequests().count()], [2, 3], "each library knows its server, and nothing is asked twice")
    paths = indexPathsAll("movie", ["Emby", "Jellyfin"])
    tEqual([paths.Emby.count(), paths.Jellyfin.count()], [1, 1], "each server's own libraries")
    tEqual(embyIndexPaths("movie", "Jellyfin"), paths.Jellyfin, "the same on their own")
    ' A title page that knows none of the copies: found on both, then read from both at once.
    resetTask(allStore())
    otherRoutes()
    jellyfinRoutes()
    card = matrixCard()
    embyTitleFind(card, "Jellyfin")
    tEqual(card.jellyfinKey, jfKey("0105"), "found by name")
    embyTitleFind(card, "Emby")
    askCopiesAhead(card, {})
    batches = GetGlobalAA().tBatches
    tEqual(batches[batches.count() - 1], 2, "read from both at once")
    freshTask()
    result = runOp({op: "title", card: matrixCard({embyKey: "emby-8d3c:105", jellyfinKey: jfKey("0105"), ratingKey: "9"})})
    buttons = []
    for each button in msPlayButtons(result)
        buttons.push(button.id + " " + msKeyLabel(button.item.ratingKey))
    end for
    tEqual(buttons, ["emby Emby", "jellyfin Jellyfin", "plex Plex"], "one play button for each, by name")
    tEqual(result.jellyfinMovie.viewOffset, 60, "each with its own place")
end sub

' The grid the Library page makes of the servers' first pages.
function merged(result as object) as object
    all = []
    msMergeStep({seen: {}, sources: result.sources}, all)
    return all
end function

sub screenTests()
    resetTask(jellyfinStore())
    jellyfinRoutes()
    result = runOp({op: "home", kind: "movie"})
    going = invalid
    for each row in result.rows
        if row.title = "Continue Watching" then going = row
    end for
    tEqual([fieldOf(going.cards, "title"), going.cards[0].playKey], [["The Matrix"], jfKey("0105")], "carry on where it was left")
    m.store = msStoreWrite({jellyfinHidden: msGoingHide({}, jfKey("0105"), msNow())})
    tEqual(embyGoing("movie", "Jellyfin"), [], "until it is taken off")
    freshTask()
    result = runOp({op: "library", kind: "movie"})
    tEqual(fieldOf(merged(result), "jellyfinKey"), [jfKey("0105")], "its library")
    result = runOp({op: "plexIndex", kind: "movie"})
    tCheck(result.jellyfinIndex <> invalid and result.embyIndex = invalid, "its index, under its own name")
    library = embyLibrary("movie", "Jellyfin")
    tEqual(library.count(), 1, "the whole library")
    ' Two servers with the same film show it once.
    resetTask(allStore("Emby Jellyfin"))
    otherRoutes()
    jellyfinRoutes()
    result = runOp({op: "library", kind: "movie"})
    cards = merged(result)
    tEqual(fieldOf(cards, "title"), ["The Matrix"], "one card")
    tEqual(msCardKeys(cards[0]), ["emby-8d3c:105", jfKey("0105")], "on both servers")
end sub

' ---- Sync ----

function jellyfinAccount(changedAt as dynamic) as object
    return {token: "fake-jellyfin-token", userId: "a001", userName: "alex", serverId: "7c1d", serverName: "Home Jellyfin", address: "http://192.168.1.20:8096", changedAt: changedAt}
end function

function envelopeWith(part as object) as object
    return {categories: {mediaServerAccounts: {data: {jellyfinAccount: part}}}}
end function

sub adoptTests()
    part = profileServerAccount(envelopeWith(jellyfinAccount(1766000000000&)), "Jellyfin")
    tEqual([part.removed, part.account.token, part.account.id], [false, "fake-jellyfin-token", "7c1d"], "a whole sign-in")
    tEqual(profileServerAccount(envelopeWith(jellyfinAccount(1)), "Emby"), invalid, "never taken for Emby's")
    resetTask(allStore("Emby Plex"))
    msStoreOwner("alice")
    msHouseholdWrite({separate: false, main: msOwnSection()})
    m.store = msStoreRead()
    setup = msSyncedSetup({seerr: {url: "http://seerr.lan:5055", changedAt: 1}, seerrSignIn: {kind: "Jellyfin", changedAt: 1}})
    account = jellyfinAccount(1766000000000&)
    account.seerrSession = "connect.sid=s"
    part = profileServerAccount(envelopeWith(account), "Jellyfin")
    tCheck(adoptEmby(part, setup, "Jellyfin"), "taken")
    store = msStoreRead()
    tEqual([msKindsOn(store), msTime(store.jellyfinAt), store.seerrKind, store.seerrCookie], [["Emby", "Jellyfin", "Plex"], 1766000000000&, "Jellyfin", "connect.sid=s"], "beside the others, with its request server")
    tCheck(not adoptEmby(part, setup, "Jellyfin"), "once")
    gone = profileServerAccount(envelopeWith({removed: true, changedAt: 1766000000900&}), "Jellyfin")
    tCheck(adoptEmby(gone, setup, "Jellyfin"), "signed out elsewhere")
    tEqual(msKindsOn(msStoreRead()), ["Emby", "Plex"], "the others stay")
    ' A Jellyfin-only home, from the profile's whole record.
    resetTask({clientId: "client-1"})
    msStoreOwner("alice")
    record = envelopeWith(jellyfinAccount(1766000000000&))
    record.categories.mediaServers = {data: {jellyfin: {serverId: "7c1d", serverName: "Home Jellyfin", changedAt: 1766000000000&}}}
    tRoute("GET", "/api/accounts/users/me/", 200, {username: "alice"})
    tRoute("GET", "/app-data/", 200, record)
    tCheck(opAdoptAccount({baseUrl: "http://dispatch.test", apiKey: "k", authMode: "x-api-key", userAgent: ""}).ok, "taken from the record")
    tEqual([msKindsOn(msStoreRead()), tRequests().count()], [["Jellyfin"], 2], "asking nothing of Jellyfin")
end sub

' ---- The request server ----

sub requestServerTests()
    address = "http://seerr.lan:5055"
    cookie = [{"set-cookie": "connect.sid=s%3Aabc; Path=/; HttpOnly"}]
    resetTask(plexStore())
    tEqual(seerrEmbySignIn(address, "x", "Jellyfin").message, "Sign in to Jellyfin first.", "needs its sign-in")
    resetTask(jellyfinStore())
    tRoute("POST", "/api/v1/auth/jellyfin", 200, {id: 1}, cookie)
    tCheck(runOp({op: "seerrSignIn", address: address, kind: "Jellyfin", password: "pw-hidden"}).ok, "signed in")
    store = msStoreRead()
    tEqual([store.seerrKind, instr(1, FormatJson(store), "pw-hidden")], ["Jellyfin", 0], "as Jellyfin's, the password not kept")
    tRoute("POST", "/api/v1/auth/jellyfin", 401, invalid)
    tRoute("GET", "/api/v1/settings/public", 200, {mediaServerType: 3})
    tEqual(runOp({op: "seerrSignIn", address: address, kind: "Jellyfin", password: "p"}).message, msSeerrRefusal(3, "Jellyfin"), "refused, saying why")
    ' Beside another server it is asked first whose account it takes.
    for each uses in [[2, "Jellyfin"], [3, "Emby"], [0, "Emby"]]
        resetTask(allStore("Emby Jellyfin"))
        tRoute("GET", "/api/v1/settings/public", 200, {mediaServerType: uses[0]})
        tEqual(seerrServerType(address), uses[0], "what it says")
        result = runOp({op: "seerrSignIn", address: address})
        tEqual([result.ok, result.needs, result.address], [false, uses[1], address], "the password of " + uses[1])
    end for
    resetTask(allStore("Jellyfin Plex"))
    tRoute("GET", "/api/v1/settings/public", 200, {mediaServerType: 3})
    tEqual(runOp({op: "seerrSignIn", address: address}).message, "This request server uses Emby. Sign in to Emby to use it.", "one not set up here")
    tEqual(tRequests("/auth/").count(), 0, "no account is offered to it")
    tRoute("GET", "/api/v1/settings/public", 200, {mediaServerType: 1})
    tRoute("POST", "/api/v1/auth/plex", 200, {id: 1}, cookie)
    tCheck(runOp({op: "seerrSignIn", address: address}).ok, "Plex's signs in with Plex")
    resetTask(allStore("Emby Jellyfin"))
    tRoute("GET", "/api/v1/settings/public", 200, {mediaServerType: 1})
    tEqual(runOp({op: "seerrSignIn", address: address}).message, "This request server uses Plex. Sign in to Plex to use it.", "without Plex it cannot")
    ' An ended session is never renewed with Plex.
    both = allStore("Jellyfin Plex")
    both.append({seerrUrl: address, seerrCookie: "connect.sid=old", seerrKind: "Jellyfin"})
    resetTask(both)
    tRoute("GET", "/api/v1/", 401, invalid)
    m.top.request = {role: "admin"}
    seerr("GET", "/request?take=1")
    tEqual([tRequests("/auth/plex").count(), msStoreRead().seerrCookie], [0, ""], "signed out")
end sub

' ---- What each screen costs ----

' Exact numbers, as in MediaServerEmbyLibrary's suite: requests sent and waits, for Jellyfin alone,
' with Emby, and with all three.
sub budgetTests()
    keys = {embyKey: "emby-8d3c:105", jellyfinKey: jfKey("0105")}
    checks = [
        ["home", {op: "home", kind: "movie"}, "4/2 9/3 16/4"]
        ["library", {op: "library", kind: "movie"}, "2/2 4/2 7/2"]
        ["index", {op: "plexIndex", kind: "movie"}, "2/2 4/2 7/2"]
        ["search", {op: "search", kind: "movie", query: "matrix"}, "1/1 2/1 5/2"]
        ["title", {op: "title", card: keys}, "1/1 2/1 6/4"]
        ["unknown title", {op: "title", card: {}}, "2/2 4/2 8/5"]
    ]
    for each check in checks
        line = ""
        for each kinds in ["Jellyfin", "Emby Jellyfin", "Emby Jellyfin Plex"]
            resetTask(allStore(kinds))
            otherRoutes()
            jellyfinRoutes()
            request = check[1]
            ' A fresh card each time: the page fills in what it finds.
            if request.op = "title" then request = {op: "title", card: matrixCard(request.card)}
            spent = cost(request)
            line += " " + spent.sent.toStr() + "/" + spent.waits.toStr()
        end for
        tEqual(line.trim(), check[2], check[0] + ": Jellyfin, Emby and Jellyfin, all three, as sent/waits")
    end for
end sub
