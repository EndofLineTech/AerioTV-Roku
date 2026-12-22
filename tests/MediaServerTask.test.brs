' MediaServerTask's sign-in, server, request server and playback ops against canned answers
' (tests/support/MediaServerFakeHttp.brs). m.top is a plain object standing in for the task node.

sub main()
    dispatchTests()
    headerTests()
    pinTests()
    serverTests()
    adoptTests()
    seerrSignInTests()
    seerrSessionTests()
    seerrBaseTests()
    seerrFindTests()
    failureTests()
    seerrHttpsTests()
    itemAndTimelineTests()
    markTests()
    watchlistOpTests()
    playlistPlayedTests()
    heldReportTests()
    playlistStateTests()
    tDone("MediaServerTask")
end sub

' ---- Harness ----

function plexStore() as object
    return {clientId: "client-1", plexToken: "fake-account-token", plexUser: "testuser", serverId: "srv-1", serverName: "Basement", serverUri: "http://plex.test:32400", serverToken: "fake-server-token"}
end function

function seerrStore() as object
    store = plexStore()
    store.seerrUrl = "http://seerr.lan:5055"
    store.seerrCookie = "connect.sid=old"
    return store
end function

sub resetTask(store as object)
    tRegistryReset()
    tHttpReset()
    if store.count() > 0 then msStoreWrite(store)
    m.top = {request: {role: "admin"}, playlist: invalid, cancelRequested: false, result: invalid, partial: invalid, functionName: ""}
    m.store = msStoreRead()
    m.signedInAgain = invalid
    m.seerrBaseChecked = invalid
    m.global = invalid
end sub

function cookieHeaders(cookie as string) as object
    return [{"Content-Type": "application/json"}, {"Set-Cookie": cookie + "; Path=/; HttpOnly"}]
end function

' Stand-ins for the playlist reads in source/DispatcharrHttp.brs, which these ops do not reach.
function requestJson(url as string, body = invalid as dynamic, bearer = "" as string, method = "GET" as string) as dynamic
    return invalid
end function

function requestPages(path as string) as dynamic
    return invalid
end function

' ---- Dispatch ----

sub dispatchTests()
    resetTask({})
    init()
    tEqual(m.top.functionName, "runMediaRequest", "the task runs runMediaRequest")
    tRoute("POST", "plex.tv/api/v2/pins", 201, tFixture("plex-pin"))
    m.top.request = {op: "pinCreate", token: 7}
    runMediaRequest()
    tEqual(m.top.result.op, "pinCreate", "the result names its op")
    tEqual(m.top.result.token, 7, "and carries the request's token back")
    tCheck(m.top.result.ok, "a PIN was made")
    tCheck(msStoreRead().clientId <> "", "a first request gives this Roku a client id")
    tEqual(len(msStoreRead().clientId), 36, "a UUID")
    m.top.request = {op: "nonsense"}
    runMediaRequest()
    tEqual(m.top.result, {ok: false, op: "nonsense"}, "an unknown op fails")
    m.top.result = invalid
    m.top.cancelRequested = true
    m.top.request = {op: "nonsense"}
    runMediaRequest()
    tEqual(m.top.result, invalid, "a cancelled task sends nothing")
end sub

sub headerTests()
    resetTask(plexStore())
    headers = plexHeaders("tok")
    tEqual(headers["X-Plex-Client-Identifier"], "client-1", "the client id")
    tEqual(headers["X-Plex-Token"], "tok", "the token")
    tEqual(headers["X-Plex-Product"], "AerioTV", "the product")
    tCheck(not plexHeaders("").doesExist("X-Plex-Token"), "no token header without one")
    tEqual(plexWatchHeaders()["X-Plex-Token"], "fake-account-token", "the watchlist uses the account token")
    tEqual(serverRef(), {uri: "http://plex.test:32400", token: "fake-server-token"}, "the server for posters")
    tRoute("GET", "/library/sections", 200, tFixture("plex-sections"))
    tEqual(plexGet("/library/sections").MediaContainer.Directory.count(), 4, "a Plex read")
    tEqual(tRequests("/library/sections")[0].headers["X-Plex-Token"], "fake-server-token", "Plex reads use the server token")
    tEqual(plexGet("/missing"), invalid, "a read with no answer")
    tRoute("GET", "/library/sections", 500, {})
    tEqual(plexGet("/library/sections"), invalid, "a server error reads as nothing")
    resetTask({clientId: "c"})
    tEqual(plexGet("/library/sections"), invalid, "no server, no read")
    tEqual(tRequests().count(), 0, "and no request")
end sub

' ---- Sign-in ----

sub pinTests()
    resetTask({clientId: "client-1"})
    tRoute("POST", "plex.tv/api/v2/pins", 201, tFixture("plex-pin"))
    result = opPinCreate()
    tEqual(result, {ok: true, pin: {id: "4242", code: "MOCK"}}, "a PIN to show")
    tEqual(tRequests("pins")[0].method, "POST", "made with a POST")
    resetTask({clientId: "client-1"})
    tEqual(opPinCreate(), {ok: false, message: "Plex could not be reached."}, "no answer")
    tRoute("GET", "plex.tv/api/v2/pins/4242", 200, tFixture("plex-pin"))
    tEqual(opPinCheck({pin: {id: "4242", code: "MOCK"}}), {ok: false, message: ""}, "not linked yet")
    tEqual(tRequests("pins/4242")[0].headers.code, "MOCK", "the code goes in a header")
    tRoute("GET", "plex.tv/api/v2/pins/4242", 200, tFixture("plex-pin-claimed"))
    tRoute("GET", "plex.tv/api/v2/user", 200, tFixture("plex-user"))
    tEqual(opPinCheck({pin: {id: "4242", code: "MOCK"}}), {ok: true, user: "testuser"}, "linked")
    tEqual(msStoreRead().plexToken, "fake-account-token", "the account token is kept")
    tEqual(msStoreRead().plexUser, "testuser", "with the account name")
    tEqual(tRequests("api/v2/user")[0].headers["X-Plex-Token"], "fake-account-token", "the user is read with the new token")
end sub

sub serverTests()
    resetTask(plexStore())
    tRoute("GET", "clients.plex.tv/api/v2/resources", 200, tFixture("plex-resources"))
    GetGlobalAA().tAnswering = {"https://relay.plex.example.test:8443": true, "https://friend.example.test:32400": true}
    result = opPlexServers()
    tEqual(result, {ok: true, name: "Basement"}, "an owned server beats a shared one")
    store = msStoreRead()
    tEqual(store.serverUri, "https://relay.plex.example.test:8443", "the best address that answered")
    tEqual(store.serverRoute, "Plex Relay", "reached through the relay")
    tEqual(store.serverToken, "fake-server-token", "with the server's token")
    tEqual(GetGlobalAA().tProbes[0], "https://10-0-0-5.abc.plex.direct:32400", "the home address is tried first")
    GetGlobalAA().tAnswering["https://10-0-0-5.abc.plex.direct:32400"] = true
    opPlexServers()
    tEqual(msStoreRead().serverRoute, "Home network", "home beats relay")
    tEqual(opPlexServers("shared-1"), {ok: true, name: "Friend Plex"}, "a named server wins")
    GetGlobalAA().tAnswering = {}
    tEqual(opPlexServers("srv-1", true), {ok: false, message: "No Plex server answered."}, "nothing answered")
    tEqual(msStoreRead().serverId, "shared-1", "the saved server is kept when none answers")
    GetGlobalAA().tAnswering = {"https://friend.example.test:32400": true}
    tEqual(opPlexServers("srv-1", true).ok, false, "a server picked in Setup is that server or none")
    tEqual(opPlexServers("missing", true).ok, false, "a picked server that is gone")
    list = opPlexServerList()
    tEqual(list, {ok: true, servers: [{id: "shared-1", name: "Friend Plex", owned: false}, {id: "srv-1", name: "Basement", owned: true}]}, "Change Server lists without trying them")
    tRoute("GET", "clients.plex.tv/api/v2/resources", 401, {})
    tEqual(opPlexServers(), {ok: false, message: "Plex could not be reached."}, "a refused sign-in")
    tEqual(opPlexServerList(), {ok: false, message: "Plex could not be reached.", servers: []}, "no list")
    resetTask(plexStore())
    tRoute("GET", "/library/sections", 200, tFixture("plex-sections"))
    tEqual(opPlexSections().sections.count(), 3, "Setup's library toggles")
    msStoreWrite({disabledLibraries: ["4"]})
    m.store = msStoreRead()
    tEqual(plexSectionsOn().count(), 2, "a library turned off is skipped")
end sub

' ---- Taking a sign-in another device left through Dispatcharr Sync ----

function adoptRequest() as object
    return {op: "adopt", baseUrl: "http://dispatch.test", apiKey: "fake-dispatch-key", authMode: "x-api-key", userAgent: ""}
end function

function syncedRecord(data as object) as object
    return {categories: {mediaServers: {data: data}}}
end function

sub adoptRoutes(data as object)
    tRoute("GET", "/api/accounts/users/me/", 200, {username: "alice"})
    tRoute("GET", "/app-data/", 200, syncedRecord(data))
    tRoute("GET", "clients.plex.tv/api/v2/resources", 200, tFixture("plex-resources"))
    tRoute("POST", "/api/v1/auth/plex", 200, {id: 1}, cookieHeaders("connect.sid=adopted"))
end sub

sub adoptTests()
    full = {plexAccount: {token: "fake-synced-token", name: "Alice", serverId: "srv-1", changedAt: 1766000000000&}, plex: {serverId: "srv-1", serverName: "Basement", changedAt: 1766000000000&}, seerr: {url: "http://seerr.lan:5055", changedAt: 1766000000000&}, perProfile: {on: true, changedAt: 1766000000000&}}
    resetTask({clientId: "client-1", plexToken: "shared-token"})
    msStoreOwner("alice")
    adoptRoutes(full)
    GetGlobalAA().tAnswering = {"https://10-0-0-5.abc.plex.direct:32400": true}
    tEqual(opAdoptAccount(adoptRequest()), {ok: true}, "a synced sign-in is taken")
    tEqual(tRequests("app-data/")[0].url, "http://dispatch.test/api/accounts/users/me/app-data/" + dispatcharrSyncUserKey("alice") + "/", "the profile's own record")
    tEqual(tRequests("users/me")[0].headers["X-API-Key"], "fake-dispatch-key", "with the playlist key")
    tEqual(msStoreSection(), msOwnSection(), "the profile gets its own section")
    store = msStoreRead()
    tEqual(store.plexToken, "fake-synced-token", "with the synced token")
    tEqual(store.plexUser, "Alice", "and name")
    tEqual(msTime(store.accountAt), 1766000000000&, "when it changed, in full")
    tEqual(store.serverUri, "https://10-0-0-5.abc.plex.direct:32400", "its server found")
    tEqual(store.seerrCookie, "connect.sid=adopted", "and the request server signed in")
    household = msHousehold()
    tCheck(household.separate = true, "the household's separate accounts setting")
    tEqual(household.main, msOwnSection(), "set by the main profile")
    tEqual(household.serverName, "Basement", "the household's server for setup")
    tEqual(household.seerrUrl, "http://seerr.lan:5055", "and its request server")
    ' The same change again is not news.
    tHttpReset()
    adoptRoutes(full)
    tEqual(opAdoptAccount(adoptRequest()), {ok: false}, "the same sign-in is not taken twice")
    tEqual(tRequests("resources").count(), 0, "no server search for it")
    ' Half a second later, past 32 bits: the old int() reading saw these as equal or backwards.
    newer = ParseJson(FormatJson(full))
    newer.plexAccount.changedAt = 1766000000500&
    newer.plexAccount.token = "fake-newer-token"
    tHttpReset()
    adoptRoutes(newer)
    GetGlobalAA().tAnswering = {"https://10-0-0-5.abc.plex.direct:32400": true}
    tEqual(opAdoptAccount(adoptRequest()), {ok: true}, "a newer sign-in in milliseconds is taken")
    tEqual(msStoreRead().plexToken, "fake-newer-token", "the newer token")
    ' A newer sign-in whose server never answers is rolled back to the profile's own one.
    newest = ParseJson(FormatJson(newer))
    newest.plexAccount.changedAt = "1766000000900"
    newest.plexAccount.token = "fake-newest-token"
    tHttpReset()
    adoptRoutes(newest)
    tEqual(opAdoptAccount(adoptRequest()), {ok: false}, "no server answered")
    tEqual(msStoreRead().plexToken, "fake-newer-token", "the profile keeps the sign-in it had")
    tEqual(msTime(msStoreRead().accountAt), 1766000000500&, "and when it changed, so the next try takes it")
    ' A removal that is newer signs the profile out of its own account.
    gone = {plexAccount: {removed: true, changedAt: 1766000001000&}}
    tHttpReset()
    adoptRoutes(gone)
    tEqual(opAdoptAccount(adoptRequest()), {ok: true}, "a newer removal is taken")
    tEqual(msStoreSection(), "AerioTVMedia", "the profile is back on the shared sign-in")
    tEqual(msStoreRead().plexToken, "shared-token", "the shared token")
    ' A first sign-in that finds no server leaves the profile on the shared one.
    tHttpReset()
    adoptRoutes(full)
    tEqual(opAdoptAccount(adoptRequest()), {ok: false}, "no server for a first sign-in")
    tEqual(msStoreSection(), "AerioTVMedia", "nothing is left behind")
    ' A removal for a profile with no account of its own is not news.
    tHttpReset()
    adoptRoutes(gone)
    tEqual(opAdoptAccount(adoptRequest()), {ok: false}, "nothing to remove")
    ' The household setup is read even with no sign-in for this profile.
    resetTask({clientId: "client-1"})
    msStoreOwner("bob")
    adoptRoutes({plex: {serverId: "  ", serverName: "Ghost", changedAt: 1766000000000&}, perProfile: {on: "true", changedAt: 1766000000000&}})
    tEqual(opAdoptAccount(adoptRequest()), {ok: false}, "no sign-in to take")
    tCheck(msHousehold().separate = true, "a flag sent as text is read")
    tCheck(msHousehold().serverName = invalid, "a blank server id is no server")
    adoptRoutes({plex: {serverId: "srv-9", serverName: "Attic", changedAt: 1}, seerr: {removed: true, url: "http://old"}})
    opAdoptAccount(adoptRequest())
    tEqual(msHousehold().serverName, "Attic", "the household's server")
    tEqual(msHousehold().seerrUrl, "", "a removed request server is not offered")
    ' Failures reading the record.
    resetTask({clientId: "client-1"})
    tEqual(opAdoptAccount(adoptRequest()), {ok: false}, "Dispatcharr cannot be reached")
    tRoute("GET", "/api/accounts/users/me/", 200, {username: ""})
    tEqual(opAdoptAccount(adoptRequest()), {ok: false}, "no user name")
    tRoute("GET", "/api/accounts/users/me/", 200, {username: "alice"})
    tRoute("GET", "/app-data/", 404, {})
    tEqual(opAdoptAccount(adoptRequest()), {ok: false}, "no synced record")
    tRoute("GET", "/app-data/", 200, {categories: "x"})
    tEqual(opAdoptAccount(adoptRequest()), {ok: false}, "a record of the wrong shape")
end sub

' ---- Request server ----

sub seerrSignInTests()
    resetTask(plexStore())
    tEqual(opSeerrSignIn({address: "ftp://x"}), {ok: false, message: "That server address is not valid."}, "a bad address")
    resetTask({clientId: "client-1"})
    tEqual(opSeerrSignIn({address: "seerr.lan:5055"}), {ok: false, message: "Sign In to Plex first."}, "Plex first")
    resetTask(plexStore())
    tRoute("POST", "/api/v1/auth/plex", 200, {id: 1}, cookieHeaders("connect.sid=fresh"))
    tEqual(opSeerrSignIn({address: "seerr.lan:5055/api/v1/"}), {ok: true}, "signed in with the Plex account")
    sent = tRequests("auth/plex")[0]
    tEqual(sent.url, "http://seerr.lan:5055/api/v1/auth/plex", "to the cleaned address")
    tEqual(ParseJson(sent.body), {authToken: "fake-account-token"}, "with the Plex token")
    tEqual(msStoreRead().seerrUrl, "http://seerr.lan:5055", "the address is kept")
    tEqual(msStoreRead().seerrCookie, "connect.sid=fresh", "with the session")
    tRoute("POST", "/api/v1/auth/plex", 200, {id: 1}, [])
    tEqual(opSeerrSignIn({address: "seerr.lan:5055"}), {ok: false, message: "The server did not accept this Plex account."}, "no session cookie")
    tRoute("POST", "/api/v1/auth/plex", 403, {}, cookieHeaders("connect.sid=x"))
    tEqual(opSeerrSignIn({address: "seerr.lan:5055"}).message, "The server did not accept this Plex account.", "refused")
    tRoute("POST", "/api/v1/auth/plex", 0, invalid)
    tEqual(opSeerrSignIn({address: "seerr.lan:5055"}), {ok: false, message: "The server cannot be reached right now."}, "unreachable")
end sub

' An expired session signs in again with the Plex account, once per task run.
sub seerrSessionTests()
    resetTask(seerrStore())
    tRoute("GET", "/discover/trending", 200, tFixture("seerr-page"))
    tRoute("GET", "/discover/trending", 401, {}, [], 1)
    tRoute("POST", "/api/v1/auth/plex", 200, {id: 1}, cookieHeaders("connect.sid=renewed"))
    response = seerr("GET", "/discover/trending?page=1")
    tEqual(response.status, 200, "the request is tried again after signing in")
    calls = tRequests("/discover/trending")
    tEqual(calls.count(), 2, "twice")
    tEqual(calls[0].headers.Cookie, "connect.sid=old", "first with the old session")
    tEqual(calls[1].headers.Cookie, "connect.sid=renewed", "then with the new one")
    tEqual(calls[0].timeoutMs, 15000, "request server reads wait 15 seconds")
    tRoute("GET", "/discover/movies", 401, {})
    tEqual(seerr("GET", "/discover/movies").status, 401, "a second expiry in the same run is not retried")
    tEqual(tRequests("auth/plex").count(), 1, "one sign-in per run")
    resetTask(seerrStore())
    tRoute("GET", "/discover/movies", 401, {})
    tRoute("POST", "/api/v1/auth/plex", 403, {})
    tEqual(seerr("GET", "/discover/movies").status, 401, "a refused sign-in leaves the 401")
    tEqual(tRequests("/discover/movies").count(), 1, "and does not retry")
    resetTask(plexStore())
    tEqual(seerr("GET", "/x").status, 0, "no request server, no request")
    tEqual(tRequests().count(), 0, "nothing sent")
    resetTask(seerrStore())
    tRoute("POST", "/api/v1/request", 201, {id: 1})
    seerr("POST", "/request", "{}")
    tEqual(tRequests("/request")[0].headers["Content-Type"], "application/json", "a body is sent as JSON")
    m.top.request = {role: "admin"}
    tCheck(requestsOn(), "requests on for an adult with a request server")
    m.top.request = {role: "child"}
    tCheck(not requestsOn(), "never for a child")
    m.top.request = {role: "admin"}
    tRoute("GET", "/discover/tv", 200, tFixture("seerr-page"))
    tEqual(seerrCards("/discover/tv?page=1", "series").count(), 1, "request server cards of one kind")
    tRoute("GET", "/discover/tv", 500, {})
    tEqual(seerrCards("/discover/tv?page=1", "series").count(), 0, "a failed read is no cards")
end sub

sub seerrBaseTests()
    resetTask(seerrStore())
    tEqual(seerrBase(), "http://seerr.lan:5055", "the request server's address")
    store = seerrStore()
    store.seerrLocal = "http://10.0.0.5:5055"
    resetTask(store)
    tRoute("GET", "10.0.0.5:5055/api/v1/status", 200, tFixture("seerr-status"))
    tEqual(seerrBase(), "http://10.0.0.5:5055", "the home address when it answers")
    tEqual(seerrBase(), "http://10.0.0.5:5055", "checked once")
    tEqual(tRequests("/status").count(), 1, "one check per run")
    tEqual(tRequests("/status")[0].timeoutMs, 2500, "a quick check")
    resetTask(store)
    tEqual(seerrBase(), "http://seerr.lan:5055", "the main address when home does not answer")
    tEqual(msRouteName(true), "home address", "route name home")
    tEqual(msRouteName(false), "main address", "route name main")
end sub

sub seerrFindTests()
    resetTask(plexStore())
    tRoute("GET", "http://10.0.0.5:5055/api/v1/status", 200, tFixture("seerr-status"))
    found = opSeerrFind({synced: "requests.example.test", playlistUrl: "http://10.0.0.5:9191"})
    tEqual(found, {ok: true, address: "http://10.0.0.5:5055"}, "the first address that answers as a request server")
    tEqual(tRequests("/status")[0].url, "https://requests.example.test/api/v1/status", "the synced address is tried first, by https on the internet")
    tRoute("GET", "http://10.0.0.5:5055/api/v1/status", 200, {name: "not seerr"})
    tEqual(opSeerrFind({synced: "", playlistUrl: "http://10.0.0.5:9191"}), {ok: false, address: ""}, "an answer that is not a request server")
end sub

' Non-2xx answers, timeouts (status 0) and cancelled tasks all read as failures, never as data.
sub seerrHttpsTests()
    resetTask(plexStore())
    tEqual(opSeerrSignIn({address: "http://requests.example.test"}).message, "A request server on the internet needs an https:// address.", "a Plex token is never sent readable over the internet")
    tEqual(tRequests().count(), 0, "nothing is sent")
end sub

sub failureTests()
    resetTask(seerrStore())
    tRoute("GET", "/library/sections", 200, tFixture("plex-sections"))
    tRoute("GET", "/library/sections", 0, invalid, [], 1)
    tEqual(plexSectionsOn().count(), 0, "a timeout is no libraries")
    tEqual(plexSectionsOn().count(), 0, "a server that gave no answer is not asked again in the same request")
    tEqual(tRequests("/library/sections").count(), 1, "so a screen read waits one time limit, not one per question")
    tEqual(m.silent, [""], "and its titles are not taken for gone, with Plex alone too")
    tRoute("GET", "/library/onDeck", 200, tFixture("plex-ondeck"))
    tEqual(plexCards("/library/onDeck").count(), 0, "nothing else is asked of it")
    m.top.request = {op: "plexSections"}
    runMediaRequest()
    tEqual(m.top.result.sections.count(), 3, "the next request asks again")
    m.top.request = {role: "admin"}
    tRoute("GET", "/library/onDeck", 302, tFixture("plex-ondeck"))
    tEqual(plexCards("/library/onDeck").count(), 0, "a redirect is not data")
    tRoute("GET", "/library/onDeck", 200, tFixture("plex-ondeck"))
    cards = plexCards("/library/onDeck")
    tEqual(cards.count(), 2, "On Deck, each title once")
    tEqual(cards[0].badge, "On Plex", "badged")
    m.top.cancelRequested = true
    tEqual(plexCards("/library/onDeck").count(), 0, "a cancelled task reads nothing")
    tEqual(seerr("GET", "/discover/movies").status, 0, "nor the request server")
end sub

' ---- Playback ----

sub itemAndTimelineTests()
    resetTask(plexStore())
    movies = tFixture("plex-movies").MediaContainer.Metadata
    tRoute("GET", "/library/metadata/105?includeMarkers=1", 200, {MediaContainer: {Metadata: [movies[3]]}})
    result = opItem({ratingKey: "105"})
    tCheck(result.ok, "a title to play")
    tEqual(result.item.intro, {start: 30, finish: 95}, "with its intro")
    tEqual(result.uri, "http://plex.test:32400", "the server")
    tEqual(result.serverToken, "fake-server-token", "its token")
    tEqual(result.clientId, "client-1", "and this Roku's id")
    tEqual(opItem({ratingKey: "999"}), {ok: false, message: "Plex would not play this title. Check that this account can watch it on this server."}, "a title Plex will not give")
    tRoute("GET", "/:/timeline", 200, {})
    tEqual(opTimeline({ratingKey: "101", state: "playing", position: 60, duration: 7010}), {ok: true}, "a timeline report")
    url = tRequests("/:/timeline")[0].url
    tCheck(instr(1, url, "state=playing&time=60000&duration=7010000") > 0, "seconds are sent as milliseconds")
    tCheck(instr(1, url, "key=%2Flibrary%2Fmetadata%2F101") > 0, "the title's key")
    tEqual(tRequests("/:/timeline")[0].timeoutMs, 8000, "reports do not wait long")
    tRoute("GET", "/:/timeline", 500, {})
    tEqual(opTimeline({ratingKey: "101", state: "stopped", position: 60, duration: 7010}), {ok: false}, "a refused report")
    tCheck(msNow() > 1700000000, "the clock is in seconds")
end sub

sub markTests()
    resetTask(plexStore())
    tRoute("*", "/:/", 200, {})
    tRoute("PUT", "/actions/removeFromContinueWatching", 200, {})
    tEqual(opPlexMark({ratingKey: "101", mark: "watched"}), {ok: true, mark: "watched"}, "marked watched")
    tCheck(instr(1, tRequests("/:/scrobble")[0].url, "key=101") > 0, "by scrobbling the title")
    opPlexMark({ratingKey: "101", mark: "unwatched"})
    tEqual(tRequests("/:/unscrobble").count(), 1, "unwatched unscrobbles")
    opPlexMark({ratingKey: "10 1", mark: "removeContinue"})
    request = tRequests("removeFromContinueWatching")[0]
    tEqual(request.method, "PUT", "Continue Watching removal is a PUT")
    tCheck(instr(1, request.url, "ratingKey=10%201") > 0, "the key is encoded")
    resetTask({clientId: "c"})
    tEqual(opPlexMark({ratingKey: "1", mark: "watched"}), {ok: false}, "no server")
end sub

sub watchlistOpTests()
    resetTask(plexStore())
    tRoute("PUT", "discover.provider.plex.tv/actions/", 200, {})
    tEqual(opPlexWatch({key: "d900110", on: true}), {ok: true, message: ""}, "added to the Plex watchlist")
    tCheck(instr(1, tRequests("/actions/")[0].url, "addToWatchlist?ratingKey=d900110") > 0, "by its catalog key")
    opPlexWatch({key: "d900110", on: false})
    tCheck(instr(1, tRequests("/actions/")[1].url, "removeFromWatchlist") > 0, "removed")
    tRoute("GET", "discover.provider.plex.tv/library/search", 200, tFixture("plex-discover-search"))
    tEqual(opPlexWatch({on: true, kind: "movie", title: "Ten Below Zero", year: 2024, tmdbId: ""}).ok, true, "a title found in the catalog first")
    tCheck(instr(1, tRequests("/actions/")[2].url, "ratingKey=d900113") > 0, "the one with the right year")
    tCheck(instr(1, tRequests("library/search")[0].url, "query=Ten%20Below%20Zero") > 0, "searched by name")
    tEqual(opPlexWatch({on: true, kind: "movie", title: "Unknown", year: 2024}), {ok: false, message: ""}, "not in the catalog")
    tEqual(opPlexWatch({key: "", on: false}), {ok: false, message: ""}, "nothing to remove")
    tRoute("GET", "discover.provider.plex.tv/library/search", 500, {})
    tEqual(opPlexWatch({on: true, kind: "movie", title: "Ten Below Zero", year: 2024}).ok, false, "the catalog failed")
    tRoute("PUT", "discover.provider.plex.tv/actions/", 500, {})
    tEqual(opPlexWatch({key: "d1", on: true}).ok, false, "refused")
    resetTask({clientId: "c"})
    tEqual(opPlexWatch({key: "d1", on: true}).ok, false, "signed out")
    tEqual(plexWatchlist(), [], "no watchlist signed out")
    resetTask(plexStore())
    tRoute("GET", "discover.provider.plex.tv/library/sections/watchlist/all", 200, tFixture("plex-watchlist"))
    tEqual(plexWatchlist().count(), 4, "the account's watchlist")
    tRoute("GET", "discover.provider.plex.tv/library/sections/watchlist/all", 0, invalid)
    tEqual(plexWatchlist(), [], "Plex cannot be reached")
end sub

' ---- Plex watch state from playlist playback ----

sub plexFindRoutes()
    tRoute("GET", "/library/sections", 200, tFixture("plex-sections"))
    tRoute("GET", "/all?type=1", 200, {MediaContainer: {Metadata: []}})
    tRoute("GET", "&guid=tmdb%3A%2F%2F900101", 200, tFixture("plex-movies"))
    tRoute("GET", "&title=Northern%20Static", 200, tFixture("plex-movies"))
    tRoute("GET", "/all?type=2", 200, tFixture("plex-shows"))
    tRoute("GET", "/library/metadata/201/allLeaves", 200, tFixture("plex-episodes"))
    tRoute("GET", "/:/", 200, {})
end sub

sub playlistPlayedTests()
    resetTask({clientId: "c"})
    tEqual(opPlaylistPlayed({kind: "movie", position: 60, duration: 6000}), {ok: false, target: invalid}, "no Plex, nothing sent")
    store = plexStore()
    store.playlistWatch = false
    resetTask(store)
    tEqual(opPlaylistPlayed({kind: "movie", position: 60, duration: 6000}), {ok: false, target: invalid}, "Setup turned it off")
    resetTask(plexStore())
    plexFindRoutes()
    result = opPlaylistPlayed({kind: "movie", tmdbId: "", title: "Not In Plex", year: 2020, state: "playing", position: 60, duration: 6000})
    tEqual(result, {ok: false, target: {none: true}}, "a title Plex does not have is remembered as none")
    result = opPlaylistPlayed({kind: "movie", tmdbId: "900101", title: "The Harbour Light", year: 2021, state: "playing", position: 60, duration: 7000})
    tCheck(result.ok, "a position on the same cut is sent")
    tEqual(result.target, {ratingKey: "101", duration: 7010, offset: 0, seenAt: msNumber(tFixture("plex-movies").MediaContainer.Metadata[0].lastViewedAt), viewCount: 1}, "the Plex copy, found by TMDB id")
    tCheck(instr(1, tRequests("/:/timeline")[0].url, "state=playing&time=60000&duration=7010000") > 0, "Plex's own length is reported")
    target = result.target
    before = tRequests().count()
    result = opPlaylistPlayed({kind: "movie", target: target, state: "playing", position: 120, duration: 7000})
    tEqual(tRequests().count(), before + 1, "a known copy is not looked up again")
    tEqual(opPlaylistPlayed({kind: "movie", target: target, state: "playing", position: 0, duration: 7000}), {ok: false, target: target}, "no position, nothing sent")
    tEqual(opPlaylistPlayed({kind: "movie", target: target, state: "playing", position: 60, duration: 9000}), {ok: false, target: target}, "a different cut is not sent a position")
    result = opPlaylistPlayed({kind: "movie", target: target, state: "watched", position: 8000, duration: 9000})
    tCheck(result.marked and result.ok, "watched at 90 percent is marked, whatever the cut")
    tEqual(tRequests("/:/scrobble").count(), 1, "by scrobbling")
    result = opPlaylistPlayed({kind: "movie", target: target, state: "stopped", position: 6500, duration: 7000})
    tCheck(result.marked, "stopped past 90 percent counts as watched")
    result = opPlaylistPlayed({kind: "movie", target: target, state: "stopped", position: 600, duration: 7000})
    tCheck(result.ok and result.marked = invalid, "stopped earlier sends the position")
    tCheck(instr(1, tRequests("/:/timeline")[tRequests("/:/timeline").count() - 1].url, "state=stopped") > 0, "as stopped")
    ' By name when there is no TMDB id: the playlist's prefixes are dropped before searching.
    result = opPlaylistPlayed({kind: "movie", tmdbId: "", title: "4K | Northern Static", year: 2023, state: "playing", position: 60, duration: 6010})
    tEqual(result.target.ratingKey, "102", "found by its cleaned name and year")
    ' An episode, through its show.
    result = opPlaylistPlayed({kind: "episode", seriesTmdbId: "900201", seriesTitle: "Prairie Doctors", season: 2, episode: 1, state: "playing", position: 60, duration: 2700})
    tEqual(result.target.ratingKey, "2010201", "the show's episode by season and number")
    tEqual(playlistTarget({kind: "episode", seriesTmdbId: "", seriesTitle: "Nobody", season: 1, episode: 1}), invalid, "a show Plex does not have")
    tEqual(plexFind("movie", "", "", 0), invalid, "nothing to look for")
end sub

sub heldReportTests()
    resetTask(plexStore())
    plexFindRoutes()
    tRoute("GET", "/:/timeline", 0, invalid)
    target = {ratingKey: "101", duration: 7010}
    result = opPlaylistPlayed({kind: "movie", target: target, state: "playing", position: 60, duration: 7000})
    tCheck(not result.ok, "Plex did not answer")
    held = msStoreRead().pendingReports
    tEqual(held.count(), 1, "the report is held")
    tEqual(held[0].key, "101", "for its title")
    tEqual(held[0].server, "srv-1", "and server")
    tEqual(held[0].state, "playing", "as a position")
    opPlaylistPlayed({kind: "movie", target: target, state: "playing", position: 90, duration: 7000})
    tEqual(msStoreRead().pendingReports.count(), 1, "the newest report per title is kept")
    tEqual(msStoreRead().pendingReports[0].position, 90, "the newer position")
    ' Another title's report goes through, and the held one is sent behind it.
    tRoute("GET", "/:/timeline", 200, {})
    tRoute("GET", "/library/metadata/101", 200, {MediaContainer: {Metadata: [{ratingKey: "101", type: "movie", title: "The Harbour Light", lastViewedAt: 1000}]}})
    sendPlexReport({server: "srv-1", key: "102", position: 30, duration: 6010, watched: "", at: msNow(), state: "playing"})
    tEqual(msStoreRead().pendingReports, [], "the held report was sent")
    timeline = tRequests("/:/timeline")
    tCheck(instr(1, timeline[timeline.count() - 1].url, "ratingKey=101") > 0 and instr(1, timeline[timeline.count() - 1].url, "state=stopped") > 0, "as stopped, for the held title")
    ' Held reports Plex has moved past, from another server or too old are dropped unsent.
    now = msNow()
    msStoreWrite({pendingReports: [{server: "srv-1", key: "101", position: 5, duration: 7010, watched: "", at: now - 600}, {server: "other", key: "1", at: now}, {server: "srv-1", key: "103", at: now - 40 * 86400}, {server: "srv-1", key: "999", watched: "yes", at: now}]})
    m.store = msStoreRead()
    tRoute("GET", "/library/metadata/101", 200, {MediaContainer: {Metadata: [{ratingKey: "101", type: "movie", title: "The Harbour Light", lastViewedAt: now}]}})
    before = tRequests("/:/").count()
    flushPlexReports()
    kept = msStoreRead().pendingReports
    tEqual(kept.count(), 1, "only the report for a title Plex did not answer about is kept")
    tEqual(kept[0].key, "999", "the one still waiting")
    tEqual(tRequests("/:/").count(), before, "nothing was sent for the dropped ones")
    ' A held watched mark is sent as a scrobble once Plex knows the title, in a later request.
    m.away = invalid
    tRoute("GET", "/library/metadata/999", 200, {MediaContainer: {Metadata: [{ratingKey: "999", type: "movie", title: "X", lastViewedAt: 0}]}})
    flushPlexReports()
    tEqual(msStoreRead().pendingReports, [], "sent")
    tEqual(tRequests("/:/scrobble").count(), 1, "as a scrobble")
    tCheck(deliverPlexReport({key: "5", watched: "no"}, ""), "an unwatched mark unscrobbles")
    tCheck(deliverPlexReport({key: "5", watched: "", position: 1, duration: 2}, ""), "a position with no state is sent as stopped")
    tCheck(instr(1, tRequests("/:/timeline")[tRequests("/:/timeline").count() - 1].url, "state=stopped") > 0, "stopped")
    ' Another report is held while these are being sent: it is not lost.
    older = {server: "srv-1", key: "999", watched: "yes", at: msNow()}
    newer = {server: "srv-1", key: "102", watched: "yes", at: msNow()}
    msStoreWrite({pendingReports: [older]})
    m.store = msStoreRead()
    msStoreWrite({pendingReports: [older, newer]})
    flushPlexReports()
    tEqual(msStoreRead().pendingReports, [newer], "only what was sent is let go")
    resetTask(plexStore())
    tRoute("GET", "/transcode/universal/stop?session=c-1", 200, {})
    tEqual([opEndTranscode({session: "c-1"}).ok, tRequests("/universal/stop").count()], [true, 1], "a stream Plex converts is ended")
    tEqual([opEndTranscode({session: ""}).ok, tRequests("/universal/stop").count()], [false, 1], "not without one")
    resetTask({clientId: "c"})
    msStoreWrite({pendingReports: [{server: "srv-1", key: "1", at: 1}]})
    m.store = msStoreRead()
    flushPlexReports()
    tEqual(msStoreRead().pendingReports.count(), 1, "without a server nothing is flushed")
end sub

sub playlistStateTests()
    resetTask({clientId: "c"})
    tEqual(opPlaylistPlexState({key: "v1", kind: "movie"}), {ok: false, key: "v1"}, "no Plex")
    resetTask(plexStore())
    plexFindRoutes()
    state = opPlaylistPlexState({key: "v1", kind: "movie", tmdbId: "900101", title: "The Harbour Light", year: 2021})
    tCheck(state.ok, "Plex's state for a playlist title")
    tEqual(state.key, "v1", "for the page that asked")
    tEqual(state.mark.viewCount, 1, "watched on Plex")
    tEqual(opPlaylistPlexState({key: "v2", kind: "movie", tmdbId: "", title: "Not In Plex", year: 1}), {ok: false, key: "v2"}, "not on Plex")
end sub
