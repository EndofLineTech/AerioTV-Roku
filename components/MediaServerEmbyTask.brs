' Emby's and Jellyfin's side of MediaServerTask: signing in, asking, and what each screen reads from
' them. Jellyfin grew out of Emby and shares nearly all of this; kind says which of the two, and is
' Emby where nothing says otherwise. Everything here does nothing, and asks nothing, until someone
' signs in to that server.

' ---- Asking ----

' device is this Roku unless a Jellyfin sign-in names a new one (jellyfinDevice).
function embyHeaders(token as string, kind = "Emby" as string, device = "" as string) as object
    if device = "" then device = m.store.clientId
    return msServerHeaders(kind, device, msAppVersion(), token)
end function

' A request to an address that is not signed in to yet.
function embyAsk(method as string, address as string, path as string, token = "" as string, body = "" as string, timeoutMs = 15000 as integer, kind = "Emby" as string, device = "" as string) as object
    headers = embyHeaders(token, kind, device)
    if body <> "" then headers["Content-Type"] = "application/json"
    return msHttp(method, msServerRoot(kind, address) + path, headers, body, timeoutMs)
end function

function msAnswered(response as object) as boolean
    return response.status >= 200 and response.status <= 299
end function

function embyTag(kind = "Emby" as string) as string
    return msServerTag(kind, msText(msAccount(m.store, kind).id))
end function

' One of this user's lists (msUserPath).
function embyUserPath(kind as string, list as string, query as string) as string
    return msUserPath(kind, msText(msAccount(m.store, kind).userId), list, query)
end function

function embyGet(path as string, kind = "Emby" as string, timeoutMs = 15000 as integer) as dynamic
    if not msHasAccount(m.store, kind) then return invalid
    response = takeAhead(embyTag(kind), path)
    if response = invalid and serverAway(embyTag(kind)) then return invalid
    if response = invalid
        account = msAccount(m.store, kind)
        response = embyAsk("GET", account.address, path, account.token, "", timeoutMs, kind)
    end if
    noteSilent(embyTag(kind), response)
    if not msAnswered(response) then return invalid
    return response.data
end function

' Asks every server at once, so the slowest one is the only wait. others is {Emby: paths, Jellyfin:
' paths}. The answers are kept for the plexGet and embyGet that read them next. In a home with only
' Plex it does nothing: that home asks exactly as it always has.
sub askTogether(plexPaths as object, others as object, timeoutMs = 15000 as integer)
    if not msHasOther(m.store) then return
    if m.ahead = invalid then m.ahead = {}
    jobs = []
    names = []
    if msHasPlex(m.store) and not serverAway("")
        for each path in plexPaths
            names.push("|" + path)
            jobs.push({method: "GET", url: m.store.serverUri + path, headers: plexHeaders(m.store.serverToken), body: ""})
        end for
    end if
    for each kind in msOthersOn(m.store)
        account = msAccount(m.store, kind)
        if serverAway(embyTag(kind)) then others[kind] = []
        for each path in msArray(others[kind])
            names.push(embyTag(kind) + "|" + path)
            jobs.push({method: "GET", url: msServerRoot(kind, account.address) + path, headers: embyHeaders(account.token, kind), body: ""})
        end for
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

' Remembers a server that did not answer at all, so its titles are not taken for gone, Plex's in a
' home with only Plex too. A refusal or a missing title is an answer. One that gave no answer at all
' is not asked again by the rest of this request (serverAway): a screen read with the server off
' waits one time limit, not one for every question.
sub noteSilent(tag as string, response as object)
    if response.status > 0 and response.status < 500 then return
    if response.status = 0
        if m.away = invalid then m.away = {}
        m.away["t" + tag] = true
    end if
    if m.silent = invalid then m.silent = []
    for each known in m.silent
        if known = tag then return
    end for
    m.silent.push(tag)
end sub

function serverAway(tag as string) as boolean
    return m.away <> invalid and m.away["t" + tag] = true
end function

function serverSilent(tag as string) as boolean
    for each known in msArray(m.silent)
        if known = tag then return true
    end for
    return false
end function

' ---- Signing in ----

' "Jellyfin" when a request says so, else Emby.
function requestKind(request as object) as string
    if msText(request.service) = "Jellyfin" then return "Jellyfin"
    return "Emby"
end function

' Servers on the home network, once each.
function opEmbyFind(kind = "Emby" as string) as object
    question = "who is EmbyServer?"
    if kind = "Jellyfin" then question = "Who is JellyfinServer?"
    servers = []
    seen = {}
    for each reply in msEmbyReplies(question, 2000)
        server = msEmbyFound(reply, kind)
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
    kind = requestKind(request)
    failed = {ok: false, message: "No " + kind + " server answered at that address. Check it and try again."}
    address = msEmbyAddress(msText(request.address))
    if address = "" then return failed
    info = msEmbyInfo(embyAsk("GET", address, "/System/Info/Public", "", "", 4000, kind).data, kind)
    if info = invalid then return failed
    server = {id: info.id, name: info.name, address: address}
    ' Jellyfin's own code first, unless its owner turned that off or a password was asked for.
    if kind = "Jellyfin" and not msTrue(request.password)
        code = jellyfinNewCode(server)
        if code <> invalid then return {ok: true, server: server, users: [], code: code}
    end if
    return {ok: true, server: server, users: embyUsersAt(server, kind)}
end function

' The users a server shows. One that hides them still signs in by name.
function embyUsersAt(server as object, kind as string) as object
    return msEmbyUsers(embyAsk("GET", server.address, "/Users/Public", "", "", 15000, kind).data)
end function

' Signs in with a name and password. The password is sent once and never kept.
function opEmbySignIn(request as object) as object
    userName = msText(request.userName).trim()
    if userName = "" then return {ok: false, message: "Enter a user name."}
    server = request.server
    kind = requestKind(request)
    device = ""
    if kind = "Jellyfin" then device = jellyfinDevice()
    response = embyAsk("POST", server.address, "/Users/AuthenticateByName", "", msEmbyLogin(userName, msText(request.password)), 15000, kind, device)
    signedIn = msEmbySignedIn(response.data)
    if not msAnswered(response) or signedIn = invalid
        if response.status = 0 or response.status >= 500 then return {ok: false, message: embyUnreachable(msText(server.name), kind)}
        return {ok: false, message: kind + " did not accept that name and password. Check them and try again."}
    end if
    keepEmby({id: signedIn.serverId, name: server.name, address: server.address, token: signedIn.token, userId: signedIn.userId, userName: signedIn.userName}, kind)
    return {ok: true, name: server.name}
end function

function embyUnreachable(name as string, kind = "Emby" as string) as string
    return "Could not reach " + msEmbyName(name, kind) + ". Check that it is on, then try again."
end function

' The sign-in, kept for the profile in use. The time lets a newer one from another device win.
sub keepEmby(account as object, kind = "Emby" as string)
    changes = {}
    changes[lcase(kind)] = account
    changes[lcase(kind) + "At"] = msTime(msNow()) * 1000
    before = msStoreRead()
    if msSignedInAs(before, kind) <> msSignedInAs(changes, kind) then changes.append(msLetGo(before, kind))
    m.store = msStoreWrite(changes)
    print "AerioTV media: "; lcase(kind); " server by "; msEmbyRoute(account.address)
end sub

' Every movie and show library on the server, for Setup's toggles.
function opEmbySections(kind = "Emby" as string) as object
    body = embyGet(embyViewsPath(kind), kind)
    if body = invalid then return {ok: false, sections: []}
    return {ok: true, sections: msEmbyViews(body)}
end function

' ---- Quick Connect: a code entered in a Jellyfin app that is signed in ----

' A Jellyfin server signs a user out of the device they signed in on before, so each sign-in is a new
' device to it; otherwise two AerioTV profiles, or one signing in again, would end each other's. The
' token then works from this Roku's own id. AerioTV never signs a user out of the server either.
function jellyfinDevice() as string
    return CreateObject("roDeviceInfo").getRandomUUID()
end function

' A new code, {code, secret, device}, or invalid when the server gives none.
function jellyfinNewCode(server as object) as dynamic
    offered = embyAsk("GET", server.address, "/QuickConnect/Enabled", "", "", 15000, "Jellyfin")
    if not msAnswered(offered) or lcase(offered.body.trim()) <> "true" then return invalid
    device = jellyfinDevice()
    response = embyAsk("POST", server.address, "/QuickConnect/Initiate", "", "", 15000, "Jellyfin", device)
    if not msAnswered(response) then return invalid
    code = msJellyfinCode(response.data)
    if code <> invalid then code.device = device
    return code
end function

' Asked every few seconds while a code shows: {server, code, tries}. The answer is a sign-in (ok and
' name), nothing yet (no message), a new code when one ran out, or after the third the users to pick
' from, with why.
function opJellyfinCodeCheck(request as object) as object
    server = request.server
    code = request.code
    response = embyAsk("GET", server.address, "/QuickConnect/Connect?secret=" + msEncode(code.secret), "", "", 15000, "Jellyfin", code.device)
    state = msJellyfinCodeState(response.status, response.data)
    if state = "waiting" then return {ok: false, message: ""}
    if state = "gone"
        if msNumber(request.tries) < 3
            fresh = jellyfinNewCode(server)
            if fresh <> invalid then return {ok: false, message: "", code: fresh}
        end if
        return {ok: false, message: "That code expired. Sign in with a password, or start again for a new code.", server: server, users: embyUsersAt(server, "Jellyfin")}
    end if
    q = chr(34)
    response = embyAsk("POST", server.address, "/Users/AuthenticateWithQuickConnect", "", "{" + q + "Secret" + q + ":" + msJsonText(code.secret) + "}", 15000, "Jellyfin", code.device)
    signedIn = msEmbySignedIn(response.data)
    if not msAnswered(response) or signedIn = invalid then return {ok: false, message: "Jellyfin did not finish signing in with that code. Sign in with a password instead.", server: server, users: embyUsersAt(server, "Jellyfin")}
    keepEmby({id: signedIn.serverId, name: server.name, address: server.address, token: signedIn.token, userId: signedIn.userId, userName: signedIn.userName}, "Jellyfin")
    return {ok: true, name: server.name}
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
' they are asked for by name; Jellyfin always sends them.
function embyFields(kind = "Emby" as string) as string
    if kind = "Jellyfin" then return "ProviderIds,DateCreated"
    return "ProviderIds,DateCreated,ProductionYear,UserDataPlayCount,UserDataLastPlayedDate"
end function

function embyType(plexType as string) as string
    if plexType = "show" then return "Series"
    return "Movie"
end function

function embyViewsPath(kind = "Emby" as string) as string
    return embyUserPath(kind, "Views", "IncludeExternalContent=false")
end function

' A page of one library, in the chosen order.
function embyLibraryPath(view as string, plexType as string, start as integer, size as integer, sort = "titleAsc" as string, kind = "Emby" as string) as string
    return embyUserPath(kind, "Items", "ParentId=" + msEncode(view) + "&Recursive=true&IncludeItemTypes=" + embyType(plexType) + "&Fields=" + embyFields(kind) + "&SortBy=" + msEmbySort(sort) + "&StartIndex=" + start.toStr() + "&Limit=" + size.toStr() + "&EnableImageTypes=Primary&ImageTypeLimit=1&EnableUserData=true")
end function

' A whole library in as little as marking other titles needs: names, years and TMDB ids.
function embyIndexPath(view as string, plexType as string, kind = "Emby" as string) as string
    fields = "ProviderIds,ProductionYear"
    if kind = "Jellyfin" then fields = "ProviderIds"
    return embyUserPath(kind, "Items", "ParentId=" + msEncode(view) + "&Recursive=true&IncludeItemTypes=" + embyType(plexType) + "&Fields=" + fields + "&StartIndex=0&Limit=5000&EnableUserData=false")
end function

function embyResumePath(plexType as string, kind = "Emby" as string) as string
    wanted = "Movie"
    if plexType = "show" then wanted = "Episode"
    return embyUserPath(kind, "Items/Resume", "IncludeItemTypes=" + wanted + "&Fields=" + embyFields(kind) + "&Limit=50&EnableUserData=true")
end function

function embyNextUpPath(kind = "Emby" as string) as string
    ' Jellyfin lists episodes part way here too unless told not to; those come from Resume.
    more = ""
    if kind = "Jellyfin" then more = "&EnableResumable=false"
    return "/Shows/NextUp?UserId=" + msEncode(msText(msAccount(m.store, kind).userId)) + more + "&Fields=" + embyFields(kind) + "&Limit=50&EnableUserData=true"
end function

function embyLatestPath(view as string, plexType as string, kind = "Emby" as string) as string
    wanted = "Movie"
    limit = "40"
    if plexType = "show"
        wanted = "Episode"
        limit = "200"
    end if
    return embyUserPath(kind, "Items/Latest", "ParentId=" + msEncode(view) + "&IncludeItemTypes=" + wanted + "&GroupItems=false&Limit=" + limit + "&Fields=" + embyFields(kind) + "&EnableImageTypes=Primary&EnableUserData=true")
end function

function embyFavoritesPath(kind = "Emby" as string) as string
    return embyUserPath(kind, "Items", "Recursive=true&IncludeItemTypes=Movie,Series&Filters=IsFavorite&Fields=" + embyFields(kind) + "&EnableImageTypes=Primary&ImageTypeLimit=1&Limit=500")
end function

' One title in full. Jellyfin sends everything without being asked.
function embyItemPath(key as string) as string
    kind = msKeyLabel(key)
    query = ""
    if kind <> "Jellyfin" then query = "Fields=" + embyFields() + ",MediaSources,Overview,Chapters"
    return embyUserPath(kind, "Items/" + msEncode(msKeyId(key)), query)
end function

function embyEpisodesPath(showKey as string) as string
    kind = msKeyLabel(showKey)
    return "/Shows/" + msEncode(msKeyId(showKey)) + "/Episodes?UserId=" + msEncode(msText(msAccount(m.store, kind).userId)) + "&Fields=" + embyFields(kind) + "&EnableUserData=true"
end function

' Titles by name. SearchTerm is from the servers' API references and has not been tried on a real one
' by any AerioTV app, so every caller checks each title it gets back: a server that ignored it could
' only find too little, never the wrong title. One path for every library, or one for each library
' left on when some are off.
function embySearchPaths(title as string, plexType as string, limit as integer, kind = "Emby" as string) as object
    if title = "" or not msHasAccount(m.store, kind) then return []
    path = embyUserPath(kind, "Items", "Recursive=true&IncludeItemTypes=" + embyType(plexType) + "&SearchTerm=" + msEncode(left(title, 120)) + "&Fields=" + embyFields(kind) + "&EnableImageTypes=Primary&ImageTypeLimit=1&EnableUserData=true&Limit=" + limit.toStr())
    chosen = msAccount(m.store, kind).libraries
    if type(chosen) <> "roArray" then return [path]
    out = []
    for each id in chosen
        out.push(path + "&ParentId=" + msEncode(id))
    end for
    return out
end function

' Those paths on each server set up, for askTogether.
function searchPathsAll(title as string, plexType as string, limit as integer) as object
    out = {}
    for each kind in msOthersOn(m.store)
        out[kind] = embySearchPaths(title, plexType, limit, kind)
    end for
    return out
end function

' Every title those paths found, asked for together.
function embySearch(title as string, plexType as string, limit as integer, kind = "Emby" as string) as object
    paths = embySearchPaths(title, plexType, limit, kind)
    if not embyAskedAhead(paths, kind)
        ask = {}
        ask[kind] = paths
        askTogether([], ask)
    end if
    out = []
    for each path in paths
        out.append(embyItems(path, kind))
    end for
    return out
end function

function embyAskedAhead(paths as object, kind = "Emby" as string) as boolean
    if m.ahead = invalid or paths.count() = 0 then return false
    return m.ahead[embyTag(kind) + "|" + paths[0]] <> invalid
end function

function embyItems(path as string, kind = "Emby" as string, timeoutMs = 15000 as integer) as object
    return msEmbyItems(embyGet(path, kind, timeoutMs), embyTag(kind))
end function

function embyItem(key as string) as dynamic
    kind = msKeyLabel(key)
    return msEmbyItem(embyGet(embyItemPath(key), kind), embyTag(kind))
end function

function embyEpisodes(showKey as string) as object
    kind = msKeyLabel(showKey)
    return msEmbyEpisodes(embyGet(embyEpisodesPath(showKey), kind), embyTag(kind))
end function

' The libraries this profile has left on.
function embyViewsOn(kind = "Emby" as string) as object
    if not msHasAccount(m.store, kind) then return []
    return msEmbyViewsOn(msEmbyViews(embyGet(embyViewsPath(kind), kind)), msAccount(m.store, kind).libraries)
end function

' Cards for titles, one per title, each saying where it is.
function embyCards(items as object) as object
    out = []
    seen = {}
    for each item in items
        card = msEmbyCard(item, msText(msAccount(m.store, msKeyLabel(item.ratingKey)).address))
        if seen[card.key] = invalid
            seen[card.key] = true
            card.badge = msBadge(card)
            out.push(card)
        end if
    end for
    return out
end function

' That server's copy of a title, by TMDB id or by name and year, or invalid.
function embyFind(plexType as string, tmdbId as string, title as string, year as integer, kind = "Emby" as string) as dynamic
    return msPlexCopy(embySearch(msSearchTitle(title), plexType, 50, kind), tmdbId, title, year)
end function
