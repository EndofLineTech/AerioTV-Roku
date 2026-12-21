' Emby's side of MediaServerTask: signing in, asking, and what each screen reads from it. Everything
' here does nothing, and asks nothing, until someone signs in to Emby.

' ---- Asking ----

function embyHeaders(token as string) as object
    return msEmbyHeaders(m.store.clientId, msAppVersion(), token)
end function

' A request to an address that is not signed in to yet.
function embyAsk(method as string, address as string, path as string, token = "" as string, body = "" as string, timeoutMs = 15000 as integer) as object
    headers = embyHeaders(token)
    if body <> "" then headers["Content-Type"] = "application/json"
    return msHttp(method, address + "/emby" + path, headers, body, timeoutMs)
end function

function msAnswered(response as object) as boolean
    return response.status >= 200 and response.status <= 299
end function

function embyTag() as string
    return msEmbyTag(msText(msEmby(m.store).id))
end function

function embyUserPath() as string
    return "/Users/" + msEncode(msText(msEmby(m.store).userId))
end function

' One change on the server signed in to.
function embySend(method as string, path as string, body = "" as string, timeoutMs = 8000 as integer) as boolean
    if not msHasEmby(m.store) then return false
    emby = msEmby(m.store)
    return msAnswered(embyAsk(method, emby.address, path, emby.token, body, timeoutMs))
end function

function embyGet(path as string, timeoutMs = 15000 as integer) as dynamic
    if not msHasEmby(m.store) then return invalid
    response = takeAhead(embyTag(), path)
    if response = invalid
        emby = msEmby(m.store)
        response = embyAsk("GET", emby.address, path, emby.token, "", timeoutMs)
    end if
    noteSilent(embyTag(), response)
    if not msAnswered(response) then return invalid
    return response.data
end function

' Asks both servers at once, so the slower one is the only wait. The answers are kept for the
' plexGet and embyGet that read them next. Without Emby it does nothing: a Plex home asks exactly
' as it always has.
sub askTogether(plexPaths as object, embyPaths as object, timeoutMs = 15000 as integer)
    if not msHasEmby(m.store) then return
    if m.ahead = invalid then m.ahead = {}
    jobs = []
    names = []
    if msHasPlex(m.store)
        for each path in plexPaths
            names.push("|" + path)
            jobs.push({method: "GET", url: m.store.serverUri + path, headers: plexHeaders(m.store.serverToken), body: ""})
        end for
    end if
    emby = msEmby(m.store)
    for each path in embyPaths
        names.push(embyTag() + "|" + path)
        jobs.push({method: "GET", url: emby.address + "/emby" + path, headers: embyHeaders(emby.token), body: ""})
    end for
    ' One request gains nothing from going ahead.
    if jobs.count() < 2 then return
    answers = msHttpAll(jobs, timeoutMs)
    for i = 0 to names.count() - 1
        m.ahead[names[i]] = answers[i]
    end for
end sub

' An answer asked for ahead of time, once.
function takeAhead(tag as string, path as string) as dynamic
    if m.ahead = invalid then return invalid
    name = tag + "|" + path
    response = m.ahead[name]
    if response <> invalid then m.ahead.delete(name)
    return response
end function

' Remembers a server that did not answer at all, so its titles are not taken for gone. A refusal
' or a missing title is an answer.
sub noteSilent(tag as string, response as object)
    if response.status > 0 and response.status < 500 then return
    if not msHasEmby(m.store) then return
    if m.silent = invalid then m.silent = []
    for each known in m.silent
        if known = tag then return
    end for
    m.silent.push(tag)
end sub

' ---- Signing in ----

' Servers on the home network, once each.
function opEmbyFind() as object
    servers = []
    seen = {}
    for each reply in msEmbyReplies(2000)
        server = msEmbyFound(reply)
        if server <> invalid and seen[server.id] = invalid
            seen[server.id] = true
            servers.push(server)
        end if
    end for
    return {ok: true, servers: servers}
end function

' The server at an address someone typed, with the users it shows. A server found on the network or
' picked before comes here too, by its address.
function opEmbyServer(request as object) as object
    failed = {ok: false, message: "No Emby server answered at that address. Check it and try again."}
    address = msEmbyAddress(msText(request.address))
    if address = "" then return failed
    info = msEmbyInfo(embyAsk("GET", address, "/System/Info/Public", "", "", 4000).data)
    if info = invalid then return failed
    ' A server that hides its users still signs in by name.
    users = msEmbyUsers(embyAsk("GET", address, "/Users/Public").data)
    return {ok: true, server: {id: info.id, name: info.name, address: address}, users: users}
end function

' Signs in with a name and password. The password is sent once and never kept.
function opEmbySignIn(request as object) as object
    userName = msText(request.userName).trim()
    if userName = "" then return {ok: false, message: "Enter a user name."}
    server = request.server
    response = embyAsk("POST", server.address, "/Users/AuthenticateByName", "", msEmbyLogin(userName, msText(request.password)))
    signedIn = msEmbySignedIn(response.data)
    if not msAnswered(response) or signedIn = invalid
        if response.status = 0 or response.status >= 500 then return {ok: false, message: embyUnreachable(msText(server.name))}
        return {ok: false, message: "Emby did not accept that name and password. Check them and try again."}
    end if
    keepEmby({id: signedIn.serverId, name: server.name, address: server.address, token: signedIn.token, userId: signedIn.userId, userName: signedIn.userName})
    return {ok: true, name: server.name}
end function

function embyUnreachable(name as string) as string
    return "Could not reach " + msEmbyName(name) + ". Check that it is on, then try again."
end function

' The sign-in, kept for the profile in use. The time lets a newer one from another device win.
sub keepEmby(emby as object)
    m.store = msStoreWrite({emby: emby, embyAt: msTime(msNow()) * 1000})
    print "AerioTV media: emby server by "; msEmbyRoute(emby.address)
end sub

' Every movie and show library on the server, for Setup's toggles.
function opEmbySections() as object
    body = embyGet(embyViewsPath())
    if body = invalid then return {ok: false, sections: []}
    return {ok: true, sections: msEmbyViews(body)}
end function

' ---- Emby Connect: a code entered at emby.media/pin ----

function connectAsk(method as string, path as string, body = "" as string, token = "" as string) as object
    headers = {"Accept": "application/json", "X-Application": "AerioTV/" + msAppVersion()}
    if token <> "" then headers["X-Connect-UserToken"] = token
    if body <> "" then headers["Content-Type"] = "application/x-www-form-urlencoded"
    return msHttp(method, "https://connect.emby.media/service" + path, headers, body, 15000)
end function

function opEmbyPin() as object
    response = connectAsk("POST", "/pin", "deviceId=" + msEncode(m.store.clientId))
    pin = msEmbyPin(response.data)
    if not msAnswered(response) or pin = invalid then return {ok: false, message: "Could not reach Emby Connect. Check the connection and try again."}
    return {ok: true, pin: pin}
end function

' Asked every five seconds while the code shows. Once it is entered, the only server is joined; with
' several, the answer lists them to pick from.
function opEmbyPinCheck(request as object) as object
    pin = request.pin
    device = "deviceId=" + msEncode(pin.deviceId) + "&pin=" + msEncode(pin.code)
    response = connectAsk("GET", "/pin?" + device)
    state = "waiting"
    if msAnswered(response) then state = msEmbyPinState(response.data)
    if state = "waiting" then return {ok: false, message: ""}
    if state = "expired" then return {ok: false, message: "That code expired. Start again for a new one."}
    account = msEmbyConnectAccount(connectAsk("POST", "/pin/authenticate", device).data)
    if account = invalid then return {ok: false, message: "Emby Connect did not finish signing in. Try again."}
    response = connectAsk("GET", "/servers?userId=" + msEncode(account.userId), "", account.token)
    if not msAnswered(response) then return {ok: false, message: "Could not get your servers from Emby Connect."}
    servers = msEmbyConnectServers(response.data)
    if servers.count() = 0 then return {ok: false, message: "This Emby Connect account has no server it can use."}
    if servers.count() = 1 then return opEmbyJoin({server: servers[0], userId: account.userId})
    ' The account's own token has done its work and goes no further than this request.
    return {ok: true, servers: servers, userId: account.userId}
end function

' Joins one of the account's servers. Its addresses are asked at once, and the one at home wins when
' both answer; each must say it is that server before it is given the access key.
function opEmbyJoin(request as object) as object
    server = request.server
    failed = {ok: false, message: embyUnreachable(server.name)}
    jobs = []
    for each address in server.addresses
        jobs.push({method: "GET", url: address + "/emby/System/Info/Public", headers: embyHeaders(""), body: ""})
    end for
    answers = msHttpAll(jobs, 4000)
    for i = 0 to server.addresses.count() - 1
        info = msEmbyInfo(answers[i].data)
        if info <> invalid and lcase(info.id) = lcase(server.id)
            address = server.addresses[i]
            given = msEmbyExchanged(embyAsk("GET", address, "/Connect/Exchange?format=json&ConnectUserId=" + msEncode(request.userId), server.key).data)
            if given = invalid then return failed
            user = msMap(embyAsk("GET", address, "/Users/" + msEncode(given.userId), given.token).data)
            keepEmby({id: info.id, name: server.name, address: address, token: given.token, userId: given.userId, userName: msText(user.Name)})
            return {ok: true, name: server.name}
        end if
    end for
    return failed
end function

' ---- What each screen reads ----

' What a list needs to know of each title. Emby leaves the year and the last-played date out unless
' they are asked for by name.
function embyFields() as string
    return "ProviderIds,DateCreated,ProductionYear,UserDataPlayCount,UserDataLastPlayedDate"
end function

function embyType(plexType as string) as string
    if plexType = "show" then return "Series"
    return "Movie"
end function

function embyViewsPath() as string
    return embyUserPath() + "/Views?IncludeExternalContent=false"
end function

' A page of one library, by name.
function embyLibraryPath(view as string, plexType as string, start as integer, size as integer, sort = "titleAsc" as string) as string
    return embyUserPath() + "/Items?ParentId=" + msEncode(view) + "&Recursive=true&IncludeItemTypes=" + embyType(plexType) + "&Fields=" + embyFields() + "&SortBy=" + msEmbySort(sort) + "&StartIndex=" + start.toStr() + "&Limit=" + size.toStr() + "&EnableImageTypes=Primary&ImageTypeLimit=1&EnableUserData=true"
end function

' A whole library in as little as marking other titles needs: names, years and TMDB ids.
function embyIndexPath(view as string, plexType as string) as string
    return embyUserPath() + "/Items?ParentId=" + msEncode(view) + "&Recursive=true&IncludeItemTypes=" + embyType(plexType) + "&Fields=ProviderIds,ProductionYear&StartIndex=0&Limit=5000&EnableUserData=false"
end function

function embyResumePath(plexType as string) as string
    kind = "Movie"
    if plexType = "show" then kind = "Episode"
    return embyUserPath() + "/Items/Resume?IncludeItemTypes=" + kind + "&Fields=" + embyFields() + "&Limit=50&EnableUserData=true"
end function

function embyNextUpPath() as string
    return "/Shows/NextUp?UserId=" + msEncode(msText(msEmby(m.store).userId)) + "&Fields=" + embyFields() + "&Limit=50&EnableUserData=true"
end function

function embyLatestPath(view as string, plexType as string) as string
    kind = "Movie"
    limit = "40"
    if plexType = "show"
        kind = "Episode"
        limit = "200"
    end if
    return embyUserPath() + "/Items/Latest?ParentId=" + msEncode(view) + "&IncludeItemTypes=" + kind + "&GroupItems=false&Limit=" + limit + "&Fields=" + embyFields() + "&EnableImageTypes=Primary&EnableUserData=true"
end function

function embyFavoritesPath() as string
    return embyUserPath() + "/Items?Recursive=true&IncludeItemTypes=Movie,Series&Filters=IsFavorite&Fields=" + embyFields() + "&EnableImageTypes=Primary&ImageTypeLimit=1&Limit=500"
end function

function embyItemPath(key as string) as string
    return embyUserPath() + "/Items/" + msEncode(msKeyId(key)) + "?Fields=" + embyFields() + ",MediaSources,Overview,Chapters"
end function

function embyEpisodesPath(showKey as string) as string
    return "/Shows/" + msEncode(msKeyId(showKey)) + "/Episodes?UserId=" + msEncode(msText(msEmby(m.store).userId)) + "&Fields=" + embyFields() + "&EnableUserData=true"
end function

' Titles by name. SearchTerm is from Emby's API reference and has not been tried on a real server
' by any AerioTV app, so every caller checks each title it gets back: a server that ignored it could
' only find too little, never the wrong title. One path for every library, or one for each library
' left on when some are off.
function embySearchPaths(title as string, plexType as string, limit as integer) as object
    if title = "" or not msHasEmby(m.store) then return []
    path = embyUserPath() + "/Items?Recursive=true&IncludeItemTypes=" + embyType(plexType) + "&SearchTerm=" + msEncode(left(title, 120)) + "&Fields=" + embyFields() + "&EnableImageTypes=Primary&ImageTypeLimit=1&EnableUserData=true&Limit=" + limit.toStr()
    chosen = msEmby(m.store).libraries
    if type(chosen) <> "roArray" then return [path]
    out = []
    for each id in chosen
        out.push(path + "&ParentId=" + msEncode(id))
    end for
    return out
end function

' Every title those paths found, asked for together.
function embySearch(title as string, plexType as string, limit as integer) as object
    paths = embySearchPaths(title, plexType, limit)
    if not embyAskedAhead(paths) then askTogether([], paths)
    out = []
    for each path in paths
        out.append(embyItems(path))
    end for
    return out
end function

function embyAskedAhead(paths as object) as boolean
    if m.ahead = invalid or paths.count() = 0 then return false
    return m.ahead[embyTag() + "|" + paths[0]] <> invalid
end function

function embyItems(path as string, timeoutMs = 15000 as integer) as object
    return msEmbyItems(embyGet(path, timeoutMs), embyTag())
end function

function embyItem(key as string) as dynamic
    return msEmbyItem(embyGet(embyItemPath(key)), embyTag())
end function

function embyEpisodes(showKey as string) as object
    return msEmbyEpisodes(embyGet(embyEpisodesPath(showKey)), embyTag())
end function

' The libraries this profile has left on.
function embyViewsOn() as object
    if not msHasEmby(m.store) then return []
    return msEmbyViewsOn(msEmbyViews(embyGet(embyViewsPath())), msEmby(m.store).libraries)
end function

' Cards for titles, one per title, each saying where it is.
function embyCards(items as object) as object
    out = []
    seen = {}
    for each item in items
        card = msEmbyCard(item, msText(msEmby(m.store).address))
        if seen[card.key] = invalid
            seen[card.key] = true
            card.badge = msBadge(card)
            out.push(card)
        end if
    end for
    return out
end function

' Emby's copy of a title, by TMDB id or by name and year, or invalid.
function embyFind(plexType as string, tmdbId as string, title as string, year as integer) as dynamic
    return msPlexCopy(embySearch(msSearchTitle(title), plexType, 50), tmdbId, title, year)
end function
