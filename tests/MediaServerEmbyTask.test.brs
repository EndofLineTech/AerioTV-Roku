' Emby's side of MediaServerTask against canned answers: signing in, asking both servers at once,
' and the paths each screen reads. m.top is a plain object standing in for the task node.

sub main()
    quietTests()
    askingTests()
    togetherTests()
    findTests()
    signInTests()
    connectTests()
    pathTests()
    readTests()
    tDone("MediaServerEmbyTask")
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

sub resetTask(store as object)
    tRegistryReset()
    tHttpReset()
    if store.count() > 0 then msStoreWrite(store)
    m.top = {request: {role: "admin"}, playlist: invalid, cancelRequested: false, result: invalid, partial: invalid, functionName: ""}
    m.store = msStoreRead()
    m.signedInAgain = invalid
    m.seerrBaseChecked = invalid
    m.ahead = invalid
    m.silent = invalid
    m.plexSections = invalid
    m.embyViews = invalid
    m.global = invalid
end sub

function requestJson(url as string, body = invalid as dynamic, bearer = "" as string, method = "GET" as string) as dynamic
    return invalid
end function

function requestPages(path as string) as dynamic
    return invalid
end function

function runOp(request as object) as object
    m.top.request = request
    m.top.result = invalid
    runMediaRequest()
    return m.top.result
end function

' ---- Nothing before a sign-in ----

sub quietTests()
    resetTask(plexStore())
    tEqual(embyGet("/Users"), invalid, "no Emby, no read")
    tEqual(embyViewsOn(), [], "no libraries")
    tEqual(embySearch("Arrival", "movie", 5), [], "no search")
    tEqual(embyFind("movie", "329865", "Arrival", 2016), invalid, "no copy")
    askTogether(["/library/sections"], {})
    tEqual(tRequests().count(), 0, "a Plex home sends Emby nothing, and asks nothing ahead")
    tEqual(GetGlobalAA().tBatches.count(), 0, "in no batch")
    tEqual(plexGet("/library/sections"), invalid, "Plex does not answer")
    tEqual(m.silent, [""], "Plex alone that does not answer is known to be away, so its rows are kept")
    tEqual(serverAway(""), true, "and not asked again in this request")
    tEqual(serverAway("emby-8d3c"), false, "a server not asked is not away")
end sub

' ---- Asking ----

sub askingTests()
    resetTask(embyStore())
    tRoute("GET", "/emby/Users/user-1/Views", 200, tFixture("emby/views"))
    tEqual(opEmbySections().sections.count(), 2, "the libraries for Setup")
    sent = tRequests("/Views")[0]
    tEqual(sent.url, "http://emby.test:8096/emby/Users/user-1/Views?IncludeExternalContent=false", "asked under /emby")
    tEqual(sent.headers["X-Emby-Token"], "token-secret", "with the token in a header")
    tCheck(instr(1, sent.url, "token") = 0, "never in the address")
    tCheck(instr(1, sent.headers["X-Emby-Authorization"], "DeviceId=" + chr(34) + "client-1") > 0, "and this Roku's own id")
    tEqual(embyHeaders("t")["X-Emby-Token"], "t", "headers for any token")
    tRoute("GET", "/Views", 401, {})
    tEqual(opEmbySections().ok, false, "a refused read is not an empty library")
    tEqual(m.silent, invalid, "but the server did answer")
    tRoute("GET", "/Views", 503, {})
    opEmbySections()
    opEmbySections()
    tEqual(m.silent, ["emby-8d3c"], "a server that cannot answer is remembered once")
    tEqual(embyTag(), "emby-8d3c", "by its tag")
    tRoute("POST", "/emby/Users/user-1/PlayedItems/101", 200, tFixture("emby/played"))
    tCheck(msAnswered({status: 204}) and not msAnswered({status: 404}) and not msAnswered({status: 0}), "what counts as an answer")
    response = embyAsk("POST", "http://other.test", "/x", "", "{}")
    tEqual(tRequests("other.test")[0].headers["Content-Type"], "application/json", "a body says what it is")
    tEqual(response.status, 0, "and no answer is no answer")
end sub

sub togetherTests()
    resetTask(bothStore())
    tRoute("GET", "plex.test:32400/library/sections", 200, tFixture("plex-sections"))
    tRoute("GET", "/Views", 200, tFixture("emby/views"))
    askTogether(["/library/sections"], {Emby: [embyViewsPath()]})
    tEqual(GetGlobalAA().tBatches, [2], "both servers are asked at once")
    ' Read into a name first: the test interpreter runs a call twice when its answer is used at once.
    sections = plexSectionsOn()
    views = embyViewsOn()
    tCheck(sections.count() > 0, "Plex's answer is used")
    tEqual(views.count(), 2, "and Emby's")
    tEqual(tRequests().count(), 2, "without asking again")
    tEqual(takeAhead("", "/library/sections"), invalid, "each once")
    tEqual(tRequests("plex.test")[0].headers["X-Plex-Token"], "fake-server-token", "Plex sees only its own token")
    tCheck(not tRequests("plex.test")[0].headers.doesExist("X-Emby-Token"), "never Emby's")
    tCheck(not tRequests("emby.test")[0].headers.doesExist("X-Plex-Token"), "nor the other way")
    askTogether([], {Emby: ["/one"]})
    tEqual(GetGlobalAA().tBatches.count(), 1, "one request needs no batch")
    ' One server down: the other's answer still counts, and the wait is one time limit, not two.
    resetTask(bothStore())
    tRoute("GET", "/Views", 200, tFixture("emby/views"))
    askTogether(["/library/sections"], {Emby: [embyViewsPath()]})
    sections = plexSectionsOn()
    views = embyViewsOn()
    tEqual([sections.count(), views.count()], [0, 2], "Plex is away and Emby is not")
    tEqual(m.silent, [""], "and Plex is known to be away")
    noteSilent("", {status: 500})
    tEqual(m.silent.count(), 1, "once")
end sub

' ---- Signing in ----

sub findTests()
    resetTask({})
    reply = FormatJson(tFixture("emby/discovery-reply"))
    GetGlobalAA().tReplies = [reply, "noise", reply]
    result = runOp({op: "embyFind"})
    tEqual(result.servers, [{id: "8d3c2f6a9b1e4c7d", name: "Home Emby", address: "http://192.168.1.20:8096"}], "a server that answers twice is listed once")
    tEqual(opEmbyFind().servers.count(), 1, "the same on its own")
    resetTask({})
    tEqual(opEmbyFind(), {ok: true, servers: []}, "or none")
    tRoute("GET", "http://192.168.1.20:8096/emby/System/Info/Public", 200, tFixture("emby/system-info-public"))
    tRoute("GET", "http://192.168.1.20:8096/emby/Users/Public", 200, tFixture("emby/users-public"))
    result = runOp({op: "embyServer", address: "192.168.1.20"})
    tEqual(result.server, {id: "8d3c2f6a9b1e4c7d", name: "Home Emby", address: "http://192.168.1.20:8096"}, "a typed address")
    tEqual(result.users.count(), 2, "and who can sign in")
    tEqual(tRequests("Info")[0].timeoutMs, 4000, "a wrong address is given up quickly")
    tEqual(opEmbyServer({address: "not here"}).message, "No Emby server answered at that address. Check it and try again.", "not an address")
    tEqual(opEmbyServer({address: "10.0.0.9"}).ok, false, "nothing there")
    tRoute("GET", "/Users/Public", 403, {})
    result = opEmbyServer({address: "192.168.1.20"})
    tEqual([result.ok, result.users.count()], [true, 0], "a server that hides its users still signs in by name")
end sub

sub signInTests()
    server = {id: "8d3c2f6a9b1e4c7d", name: "Home Emby", address: "http://192.168.1.20:8096"}
    resetTask({})
    tEqual(opEmbySignIn({server: server, userName: " ", password: "x"}).message, "Enter a user name.", "no name")
    tEqual(tRequests().count(), 0, "asks nothing")
    tEqual(opEmbySignIn({server: server, userName: "alex", password: "pw-secret"}).message, "Could not reach Home Emby. Check that it is on, then try again.", "a server that is off")
    tRoute("POST", "/emby/Users/AuthenticateByName", 401, {})
    tEqual(opEmbySignIn({server: server, userName: "alex", password: "wrong"}).message, "Emby did not accept that name and password. Check them and try again.", "a wrong password")
    tEqual(msHasAccount(msStoreRead(), "Emby"), false, "nothing is kept")
    tRoute("POST", "/emby/Users/AuthenticateByName", 200, tFixture("emby/authenticate"))
    result = runOp({op: "embySignIn", server: server, userName: "alex", password: "pw-secret", token: 3})
    tEqual([result.ok, result.name, result.token], [true, "Home Emby", 3], "signed in")
    sent = tRequests("AuthenticateByName")
    tEqual(ParseJson(sent[sent.count() - 1].body), {Username: "alex", Pw: "pw-secret"}, "the password is sent once")
    kept = msStoreRead()
    tEqual(kept.emby, {id: "8d3c2f6a9b1e4c7d", name: "Home Emby", address: "http://192.168.1.20:8096", token: "token-secret", userId: "user-1", userName: "alex"}, "only the token is kept")
    tCheck(msTime(kept.embyAt) > 1000000000000&, "with when, in milliseconds")
    tCheck(instr(1, FormatJson(kept), "pw-secret") = 0, "never the password")
    tCheck(instr(1, FormatJson(result), "secret") = 0, "and the answer to the screen holds neither")
    tEqual(embyUnreachable(""), "Could not reach Emby. Check that it is on, then try again.", "a server with no name")
    keepEmby({id: "2", name: "B", address: "https://b.example.com", token: "t", userId: "u", userName: ""})
    tEqual(msStoreRead().emby.id, "2", "another server takes its place")
end sub

sub connectRoutes()
    tRoute("POST", "connect.emby.media/service/pin", 200, tFixture("emby/connect-pin-created"))
    tRoute("GET", "connect.emby.media/service/pin?", 200, tFixture("emby/connect-pin-confirmed"))
    tRoute("POST", "connect.emby.media/service/pin/authenticate", 200, tFixture("emby/connect-pin-authenticate"))
    tRoute("GET", "connect.emby.media/service/servers", 200, tFixture("emby/connect-servers"))
    tRoute("GET", "/emby/Connect/Exchange", 200, tFixture("emby/connect-exchange"))
    tRoute("GET", "/emby/Users/user-1", 200, tFixture("emby/user"))
end sub

sub connectTests()
    resetTask({clientId: "client-1"})
    result = opEmbyPin()
    tEqual(result.message, "Could not reach Emby Connect. Check the connection and try again.", "Emby Connect is away")
    connectRoutes()
    result = runOp({op: "embyPin"})
    pin = result.pin
    tEqual(pin, {code: "48213", deviceId: "device-1"}, "a code to show")
    sent = tRequests("/service/pin")[1]
    tEqual([sent.body, sent.headers["Content-Type"]], ["deviceId=client-1", "application/x-www-form-urlencoded"], "for this Roku")
    tCheck(left(sent.headers["X-Application"], 8) = "AerioTV/", "from this app")
    tEqual(connectAsk("GET", "/nothing").status, 0, "an unknown address")
    tRoute("GET", "/service/pin?", 200, tFixture("emby/connect-pin-waiting"))
    tEqual(opEmbyPinCheck({pin: pin}), {ok: false, message: ""}, "not entered yet")
    tRoute("GET", "/service/pin?", 0, invalid)
    tEqual(opEmbyPinCheck({pin: pin}).message, "", "no answer keeps waiting")
    tRoute("GET", "/service/pin?", 200, tFixture("emby/connect-pin-expired"))
    tEqual(opEmbyPinCheck({pin: pin}).message, "That code expired. Start again for a new one.", "too late")
    tRoute("GET", "/service/pin?", 200, tFixture("emby/connect-pin-confirmed"))
    result = runOp({op: "embyPinCheck", pin: pin})
    tEqual([result.ok, result.servers.count(), result.userId], [true, 2, "connect-user-7"], "entered: two servers to pick from")
    tCheck(instr(1, FormatJson(result), "connect-token-secret") = 0, "the account's token goes no further")
    tCheck(not msHasAccount(msStoreRead(), "Emby"), "nothing is kept yet")
    asked = tRequests("/service/servers")
    tEqual(asked[asked.count() - 1].headers["X-Connect-UserToken"], "connect-token-secret", "it is sent in a header")
    ' Joining: the address must say it is that server.
    join = {op: "embyJoin", server: result.servers[0], userId: result.userId}
    tEqual(runOp(join).message, "Could not reach Home Emby. Check that it is on, then try again.", "neither address answers")
    tRoute("GET", "http://192.168.1.20:8096/emby/System/Info/Public", 200, {Id: "another", ServerName: "x"})
    tEqual(opEmbyJoin(join).ok, false, "another server at that address")
    tEqual(tRequests("/Connect/Exchange").count(), 0, "is never given the key")
    tRoute("GET", "https://emby.example.net:8920/emby/System/Info/Public", 200, tFixture("emby/system-info-public"))
    tCheck(opEmbyJoin(join).ok, "the address away from home")
    tEqual(msStoreRead().emby.address, "https://emby.example.net:8920", "is kept")
    tRoute("GET", "http://192.168.1.20:8096/emby/System/Info/Public", 200, tFixture("emby/system-info-public"))
    before = GetGlobalAA().tBatches.count()
    tCheck(opEmbyJoin(join).ok, "both answer")
    tEqual(GetGlobalAA().tBatches[before], 2, "asked at once")
    emby = msStoreRead().emby
    tEqual([emby.address, emby.token, emby.userName], ["http://192.168.1.20:8096", "server-token-secret", "alex"], "home wins, with the server's own token")
    exchange = tRequests("/Connect/Exchange")
    tEqual(exchange[0].headers["X-Emby-Token"], "access-key-secret", "the key goes in a header")
    tCheck(instr(1, exchange[0].url, "secret") = 0, "not in the address")
    tCheck(instr(1, FormatJson(msStoreRead()), "connect-token-secret") = 0, "the account's token is never kept")
    ' One server is joined straight away; none says so.
    tRoute("GET", "/service/servers", 200, [tFixture("emby/connect-servers")[0]])
    tEqual(opEmbyPinCheck({pin: pin}), {ok: true, name: "Home Emby"}, "the only server is joined")
    tRoute("GET", "/service/servers", 200, [])
    tEqual(opEmbyPinCheck({pin: pin}).message, "This Emby Connect account has no server it can use.", "an account with none")
    tRoute("GET", "/service/servers", 500, {})
    tEqual(opEmbyPinCheck({pin: pin}).message, "Could not get your servers from Emby Connect.", "the list fails")
    tRoute("POST", "/pin/authenticate", 500, {})
    tEqual(opEmbyPinCheck({pin: pin}).message, "Emby Connect did not finish signing in. Try again.", "the account fails")
end sub

' ---- Paths and reads ----

sub pathTests()
    resetTask(embyStore())
    fields = "&Fields=ProviderIds,DateCreated,ProductionYear,UserDataPlayCount,UserDataLastPlayedDate"
    tEqual(embyFields(), mid(fields, 9), "the fields a list asks for")
    tEqual(embyUserPath("Emby", "Views", "a=1"), "/Users/user-1/Views?a=1", "this user")
    tEqual([embyType("show"), embyType("movie")], ["Series", "Movie"], "Emby's names for the kinds")
    tEqual(embyLibraryPath("lib-movies", "movie", 60, 60), "/Users/user-1/Items?ParentId=lib-movies&Recursive=true&IncludeItemTypes=Movie" + fields + "&SortBy=SortName&SortOrder=Ascending&StartIndex=60&Limit=60&EnableImageTypes=Primary&ImageTypeLimit=1&EnableUserData=true", "a page of a library")
    tCheck(instr(1, embyIndexPath("lib-shows", "show"), "Fields=ProviderIds,ProductionYear&") > 0, "a whole library asks for little")
    tEqual(embyResumePath("show"), "/Users/user-1/Items/Resume?IncludeItemTypes=Episode" + fields + "&Limit=50&EnableUserData=true", "what is part way")
    tCheck(instr(1, embyResumePath("movie"), "IncludeItemTypes=Movie") > 0, "movies too")
    tEqual(embyNextUpPath(), "/Shows/NextUp?UserId=user-1" + fields + "&Limit=50&EnableUserData=true", "what is next")
    tEqual(embyLatestPath("lib-shows", "show"), "/Users/user-1/Items/Latest?ParentId=lib-shows&IncludeItemTypes=Episode&GroupItems=false&Limit=200" + fields + "&EnableImageTypes=Primary&EnableUserData=true", "what is new")
    tCheck(instr(1, embyLatestPath("lib-movies", "movie"), "IncludeItemTypes=Movie&GroupItems=false&Limit=40&") > 0, "new movies")
    tEqual(embyFavoritesPath(), "/Users/user-1/Items?Recursive=true&IncludeItemTypes=Movie,Series&Filters=IsFavorite" + fields + "&EnableImageTypes=Primary&ImageTypeLimit=1&Limit=500", "favorites")
    tEqual(embyItemPath("emby-8d3c:101"), "/Users/user-1/Items/101?" + mid(fields, 2) + ",MediaSources,Overview,Chapters", "one title")
    tEqual(embyEpisodesPath("emby-8d3c:200"), "/Shows/200/Episodes?UserId=user-1" + fields + "&EnableUserData=true", "a show's episodes")
    tEqual(embySearchPaths("", "movie", 5), [], "no name, no search")
    tEqual(embySearchPaths("Dune", "movie", 5).count(), 1, "one search for every library")
    m.store.emby.libraries = ["lib-a", "lib-b"]
    paths = embySearchPaths("Dune", "movie", 5)
    tEqual(paths.count(), 2, "or one for each library left on")
    tEqual(right(paths[1], 15), "&ParentId=lib-b", "in that library")
    m.store.emby.libraries = []
    tEqual(embySearchPaths("Dune", "movie", 5), [], "none when all are off")
end sub

sub readTests()
    resetTask(embyStore())
    tRoute("GET", "SearchTerm=Arrival", 200, tFixture("emby/movies-page-1"))
    tEqual(embySearch("Arrival", "movie", 20).count(), 2, "what the server found")
    tEqual(embyFind("movie", "329865", "Arrival", 2016).ratingKey, "emby-8d3c:101", "only the title itself is taken")
    tEqual(embyFind("movie", "1", "Arrival", 1996), invalid, "another film of that name is not")
    m.store.emby.libraries = ["lib-a", "lib-b"]
    found = embySearch("Arrival", "movie", 20)
    tEqual(found.count(), 4, "each library")
    tEqual(GetGlobalAA().tBatches, [2], "searched at once")
    tCheck(not embyAskedAhead(["/x"]) and not embyAskedAhead([]), "nothing left waiting")
    tRoute("GET", "/Items/101?", 200, tFixture("emby/item-movie"))
    tEqual(embyItem("emby-8d3c:101").partKey, "/Videos/101/stream?Static=true&MediaSourceId=ms-101", "one title")
    tRoute("GET", "/Items/404?", 404, invalid)
    tEqual(embyItem("emby-8d3c:404"), invalid, "one that is gone")
    tRoute("GET", "/Shows/200/Episodes", 200, tFixture("emby/episodes"))
    tEqual(embyEpisodes("emby-8d3c:200").count(), 3, "its episodes")
    tRoute("GET", "/Items/Resume", 200, tFixture("emby/resume"))
    items = embyItems(embyResumePath("show"))
    cards = embyCards(items)
    tEqual([items.count(), cards.count()], [2, 1], "two episodes of a show are one card")
    tEqual([cards[0].badge, cards[0].embyKey], ["On Emby", "emby-8d3c:200"], "which says where it is")
    tEqual(left(cards[0].poster, 27), "http://emby.test:8096/emby/", "with a poster from there")
end sub
