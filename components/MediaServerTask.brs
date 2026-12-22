' All media server and request server traffic. One task per request.
' request = {op, ...}; playlist = {baseUrl, apiKey} for Dispatcharr matches, or empty.

sub init()
    m.top.functionName = "runMediaRequest"
end sub

sub runMediaRequest()
    request = m.top.request
    msPinOwner()
    ' A report made for a profile or account keeps to it, whoever is in use by its turn.
    m.who = invalid
    if type(request.who) = "roAssociativeArray"
        m.who = request.who
        m.msOwnerPin = {section: msText(request.who.owner)}
    end if
    m.store = msStoreRead()
    if m.who = invalid then m.who = msAccountsNow(m.store)
    if m.store.clientId = "" then m.store = msStoreWrite({clientId: CreateObject("roDeviceInfo").getRandomUUID()})
    m.ahead = invalid
    m.silent = invalid
    m.away = invalid
    m.plexSections = invalid
    m.embyViews = invalid
    op = request.op
    result = {ok: false, op: op}
    if op = "adopt" then result = opAdoptAccount(request)
    if op = "pinCreate" then result = opPinCreate()
    if op = "pinCheck" then result = opPinCheck(request)
    if op = "plexServers" then result = opPlexServers(msText(request.wanted), msTrue(request.only))
    if op = "plexServerList" then result = opPlexServerList()
    if op = "plexSections" then result = opPlexSections()
    if op = "seerrSignIn" then result = opSeerrSignIn(request)
    if op = "seerrFind" then result = opSeerrFind(request)
    ' Emby's and Jellyfin's setup share these; request.service says which.
    if op = "embyFind" then result = opEmbyFind(requestKind(request))
    if op = "embyServer" then result = opEmbyServer(request)
    if op = "embySignIn" then result = opEmbySignIn(request)
    if op = "embySections" then result = opEmbySections(requestKind(request))
    if op = "jellyfinCode" then result = opJellyfinCodeCheck(request)
    if op = "embyPin" then result = opEmbyPin()
    if op = "embyPinCheck" then result = opEmbyPinCheck(request)
    if op = "embyJoin" then result = opEmbyJoin(request)
    if op = "embyWatch" then result = opEmbyWatch(request)
    if op = "playReport" then result = opPlayReport(request)
    if op = "home" then result = opHome(request)
    if op = "library" then result = opLibrary(request)
    if op = "letter" then result = opLetter(request)
    if op = "collection" then result = opCollection(request)
    if op = "categories" then result = opCategories(request)
    if op = "plexIndex" then result = opPlexIndex(request)
    if op = "ready" then result = opReady()
    if op = "xtreamIndex" then result = opXtreamIndex(request)
    if op = "search" then result = opSearch(request)
    if op = "brand" then result = opBrand(request)
    if op = "title" then result = opTitle(request)
    if op = "request" then result = opRequestTitle(request)
    if op = "item" then result = opItem(request)
    if op = "plexWatch" then result = opPlexWatch(request)
    if op = "plexMark" then result = opPlexMark(request)
    if op = "timeline" then result = opTimeline(request)
    if op = "endTranscode" then result = opEndTranscode(request)
    if op = "playlistPlayed" then result = opPlaylistPlayed(request)
    if op = "playlistCopy" then result = opPlaylistCopy(request)
    if op = "playlistPlexState" then result = opPlaylistPlexState(request)
    if op = "browseArt" then result = opBrowseArt(request)
    m.who = invalid
    result.op = op
    if request.token <> invalid then result.token = request.token
    if not m.top.cancelRequested then m.top.result = result
end sub

' ---- HTTP ----

function plexHeaders(token as string) as object
    headers = {"Accept": "application/json", "X-Plex-Client-Identifier": m.store.clientId, "X-Plex-Product": "AerioTV", "X-Plex-Platform": "Roku"}
    if token <> "" then headers["X-Plex-Token"] = token
    return headers
end function

function plexGet(path as string, timeoutMs = 12000 as integer) as dynamic
    if not msHasPlex(m.store) then return invalid
    response = takeAhead("", path)
    if response = invalid and serverAway("") then return invalid
    if response = invalid then response = msHttp("GET", m.store.serverUri + path, plexHeaders(m.store.serverToken), "", timeoutMs)
    noteSilent("", response)
    if response.status < 200 or response.status > 299 then return invalid
    return response.data
end function

function serverRef() as object
    return {uri: m.store.serverUri, token: m.store.serverToken}
end function

function plexCards(path as string) as object
    return plexCardsFrom(plexGet(path))
end function

function plexCardsFrom(data as dynamic) as object
    out = []
    seen = {}
    beside = msHasOther(m.store)
    for each item in msPlexItems(data)
        card = msPlexCard(item, serverRef())
        if seen[card.key] = invalid
            seen[card.key] = true
            card.badge = msBadge(card)
            ' When it was last watched only matters beside another server's titles.
            if beside then card.seenAt = item.seenAt
            out.push(card)
        end if
    end for
    return out
end function

function seerr(method as string, path as string, body = "" as string) as object
    if not msHasSeerr(m.store) then return {status: 0, data: invalid, headers: [], body: ""}
    headers = {"Accept": "application/json", "Cookie": m.store.seerrCookie}
    if body <> "" then headers["Content-Type"] = "application/json"
    response = msHttp(method, seerrBase() + "/api/v1" + path, headers, body, 15000)
    ' An ended session is refused in the same words as a person without the permission: only one
    ' the server still knows was refused.
    if response.status = 403 and seerrSessionGone(headers) then response.status = 401
    ' An expired session signs in again with the same Plex account, once.
    if response.status = 401 and msSeerrKind(m.store) <> "Plex"
        seerrEmbyEnded(headers)
    else if response.status = 401 and m.signedInAgain <> true and m.store.plexToken <> ""
        m.signedInAgain = true
        if opSeerrSignIn({address: m.store.seerrUrl}).ok
            headers["Cookie"] = m.store.seerrCookie
            response = msHttp(method, seerrBase() + "/api/v1" + path, headers, body, 15000)
        end if
    end if
    return response
end function

' Request rows and request results follow the same rule as the screen's request buttons.
function requestsOn() as boolean
    return msRequestsAllowed(msHasSeerr(m.store), msText(m.top.request.role))
end function

function seerrCards(path as string, kind as string) as object
    response = seerr("GET", path)
    if response.status < 200 or response.status > 299 then return []
    return msSeerrPage(response.data, kind)
end function

' ---- Playlist (Dispatcharr) ----

function playlistCards(kind as string, query as string, pageSize = 20 as integer, page = 1 as integer, provider = "" as string) as object
    source = m.top.playlist
    if source = invalid or msText(source.baseUrl) = "" or query = "" then return []
    if source.xtream = true
        if page > 1 then return []
        return xtreamIndexSearch(kind, query)
    end if
    m.base = normalizeBaseUrl(source.baseUrl)
    m.key = source.apiKey
    m.clock = CreateObject("roTimespan")
    m.clock.mark()
    m.deadlineMs = 20000
    m.timeout = 5000
    if pageSize > 20 then m.timeout = 10000
    m.maxResponseBytes = 4194304
    m.more = false
    account = ""
    ' One provider's copies only, as the provider pills ask.
    if CreateObject("roRegex", "^[0-9]+$", "").isMatch(provider) then account = "&m3u_account=" + provider
    cards = dispatcharrCards(kind, "page_size=" + pageSize.toStr() + "&page=" + page.toStr() + "&search=" + msEncode(left(query, 120)) + account)
    if cards.count() = 0 and msText(m.failure) <> "" and not m.top.cancelRequested then print "AerioTV media: playlist search failed: "; m.failure
    return cards
end function

function dispatcharrCards(kind as string, parameters as string) as object
    path = "movies"
    if kind = "series" then path = "series"
    data = requestJson(m.base + "/api/vod/" + path + "/?" + parameters)
    m.answered = type(data) = "roAssociativeArray"
    m.total = 0
    if not m.answered then return []
    m.total = msNumber(data.count)
    m.more = msText(data.next) <> ""
    return playlistCardsFrom(kind, data)
end function

function playlistCardsFrom(kind as string, data as dynamic) as object
    if type(data) <> "roAssociativeArray" then return []
    out = []
    for each raw in msArray(data.results)
        tmdbId = msText(raw.tmdb_id)
        if tmdbId.toInt() <= 0 then tmdbId = ""
        name = msText(raw.name)
        if msText(raw.id) <> "" and name <> ""
            card = msCard({kind: kind, title: name, year: msPlaylistYear(raw.year, name), tmdbId: tmdbId, playlistId: msText(raw.id), overview: msText(raw.description), key: "playlist:" + msText(raw.id), rating: msRatingValue(raw.rating)})
            logo = msMap(raw.logo)
            if msText(logo.id) <> "" then card.poster = m.base + "/api/vod/vodlogos/" + msText(logo.id) + "/cache/"
            card.badge = "In Playlist"
            ' The server files it with the undated titles, whatever its name says.
            if msNumber(raw.year) <= 0 then card.undated = true
            out.push(card)
        end if
    end for
    return out
end function

function playlistMatch(card as object) as dynamic
    name = card.title
    name = CreateObject("roRegex", "\s*\([0-9]{4}\)\s*$", "").replace(name, "")
    return msMatch(playlistCards(card.kind, name), card)
end function

' ---- Sign-in ----

function opPinCreate() as object
    response = msHttp("POST", "https://plex.tv/api/v2/pins", plexHeaders(""))
    pin = msPlexPin(response.data)
    if pin = invalid then return {ok: false, message: "Plex could not be reached."}
    return {ok: true, pin: pin}
end function

function opPinCheck(request as object) as object
    headers = plexHeaders("")
    headers["code"] = request.pin.code
    response = msHttp("GET", "https://plex.tv/api/v2/pins/" + request.pin.id, headers)
    token = msText(msMap(response.data).authToken)
    if token = "" then return {ok: false, message: ""}
    user = msHttp("GET", "https://plex.tv/api/v2/user", plexHeaders(token))
    name = msText(msMap(user.data).username)
    changes = {plexToken: token, plexUser: name}
    before = msStoreRead()
    if before.plexToken <> token
        ' The last account's server goes too: its token is not this person's.
        changes.append({serverId: "", serverName: "", serverUri: "", serverToken: "", serverRoute: ""})
        changes.append(msLetGo(before, "Plex"))
    end if
    m.store = msStoreWrite(changes)
    return {ok: true, user: name}
end function

' Saves the first server that answers, preferring one the account owns. A named one wins.
function opPlexServers(wanted = "" as string, only = false as boolean) as object
    response = msHttp("GET", "https://clients.plex.tv/api/v2/resources?includeHttps=1&includeRelay=1", plexHeaders(m.store.plexToken))
    if response.status < 200 or response.status > 299 then return {ok: false, message: "Plex could not be reached."}
    servers = msPlexServers(response.data)
    ' A server picked in Setup is that server or none.
    if only
        picked = []
        for each server in servers
            if server.id = wanted then picked.push(server)
        end for
        servers = picked
    end if
    ordered = msProbeOrder(servers, wanted)
    picked = probeAll(ordered, 6000)
    if picked < 0 then return {ok: false, message: "No Plex server answered."}
    server = ordered[picked].server
    ' Signed out, or in as someone else, while Plex answered: this server's token is the last person's.
    before = msStoreRead()
    if before.plexToken <> m.store.plexToken then return {ok: false, message: "Plex could not be reached."}
    if before.serverId <> "" and before.serverId <> server.id then msStoreWrite(msLetGo(before, "Plex"))
    m.store = msStoreWrite({serverId: server.id, serverName: server.name, serverUri: ordered[picked].uri, serverToken: server.token, serverRoute: msRouteLabel(ordered[picked])})
    print "AerioTV media: plex server "; server.name; " by "; msRouteLabel(ordered[picked])
    return {ok: true, name: server.name}
end function

' The account's servers for Change Server, without trying them.
function opPlexServerList() as object
    response = msHttp("GET", "https://clients.plex.tv/api/v2/resources?includeHttps=1&includeRelay=1", plexHeaders(m.store.plexToken))
    if response.status < 200 or response.status > 299 then return {ok: false, message: "Plex could not be reached.", servers: []}
    out = []
    for each server in msPlexServers(response.data)
        out.push({id: server.id, name: server.name, owned: server.owned})
    end for
    return {ok: true, servers: out}
end function

' Every movie and show library on the server, for Setup's toggles.
function opPlexSections() as object
    return {ok: true, sections: msPlexSections(plexGet("/library/sections"))}
end function

' The libraries this profile has left on.
function plexSectionsOn() as object
    ' Beside another server the list is read once for the whole request.
    if m.plexSections <> invalid then return m.plexSections
    sections = msSectionsOn(msPlexSections(plexGet("/library/sections")), msArray(m.store.disabledLibraries))
    if msHasOther(m.store) and msHasPlex(m.store) then m.plexSections = sections
    return sections
end function

' Reads this profile's own Dispatcharr data and takes the Plex account another device left there.
function opAdoptAccount(request as object) as object
    headers = dispatcharrRequestHeaders(request.apiKey, request.authMode, request.userAgent)
    base = request.baseUrl + "/api/accounts/users/me/"
    me = msHttp("GET", base, headers)
    key = dispatcharrSyncUserKey(msText(msMap(me.data).username))
    if me.status <> 200 or key = "" then return {ok: false}
    record = msHttp("GET", base + "app-data/" + key + "/", headers)
    if record.status <> 200 then return {ok: false}
    ' Only the main profile's data carries the household setup.
    shared = msMap(msMap(msMap(msMap(record.data)["categories"])["mediaServers"])["data"])
    setup = msSyncedSetup(shared)
    if shared["plex"] <> invalid or shared["perProfile"] <> invalid or shared["emby"] <> invalid or shared["jellyfin"] <> invalid
        msHouseholdWrite({separate: msTrue(setup.perProfile), main: msOwnSection()})
    end if
    ' What setup needs to say "Your home uses Plex on ..." and to find the request server.
    if setup.plexServerId <> invalid then msHouseholdWrite({serverName: setup.plexServerName, seerrUrl: msText(setup.seerrUrl)})
    news = adoptPlex(profilePlexAccount(record.data), setup)
    for each kind in msOtherKinds()
        if adoptEmby(profileServerAccount(record.data, kind), setup, kind) then news = true
    end for
    return {ok: news}
end function

' Takes the profile's Plex sign-in when it is news. The other servers', beside it, are kept.
function adoptPlex(part as dynamic, setup as object) as boolean
    if part = invalid then return false
    ' Read now: someone may have signed out, or in, while Dispatcharr answered.
    m.store = msStoreRead()
    ' Epoch milliseconds: read long, so the comparison cannot wrap at 32 bits.
    ownAt = invalid
    if msStoreSection() = msOwnSection() then ownAt = msTime(m.store.accountAt)
    if not profilePlexIsNews(part, ownAt) then return false
    if part.removed
        if msHasOther(m.store)
            changes = msSignOutChanges(msStoreRead(), "Plex", 0)
            changes.accountAt = part.changedAt
            m.store = msStoreWrite(changes)
        else
            msStoreDropOwnAccount()
        end if
        return true
    end if
    previous = msStoreSection()
    before = m.store
    account = {plexToken: part.token, plexUser: part.name, accountAt: part.changedAt}
    if previous = msOwnSection() or embyIsShared() then account.append(msOthersPart(m.store))
    if part.token = before.plexToken
        ' The same account with news: its server and what waits for it stay.
        account.append({serverId: before.serverId, serverName: before.serverName, serverUri: before.serverUri, serverToken: before.serverToken})
        account.pendingReports = msArray(before.pendingReports)
    end if
    m.store = msStoreOwnAccount(account)
    servers = opPlexServers(part.serverId)
    if not servers.ok
        ' Signed out, or in as someone else, while Plex answered: that stands.
        now = msStoreRead()
        if now.plexToken <> part.token
            m.store = now
            return false
        end if
        ' Left for the next time, so it is not marked as taken without a server.
        if previous = msOwnSection() then msStoreOwnAccount(msPlexPutBack(before, now)) else msStoreDropOwnAccount()
        m.store = msStoreRead()
        return false
    end if
    ' One signed in to with another server, known here or not, is never signed in to with Plex.
    kind = msText(setup.seerrKind)
    if part.seerrUrl <> "" and (kind = "" or kind = "Plex") then opSeerrSignIn({address: part.seerrUrl})
    return true
end function

' Setup: the first address that answers as a request server, a few seconds each.
function opSeerrFind(request as object) as object
    others = []
    for each kind in msOthersOn(m.store)
        others.push(msAccount(m.store, kind).address)
    end for
    for each address in msSeerrCandidates(msText(request.synced), m.store.serverUri, msText(request.playlistUrl), others)
        response = msHttp("GET", address + "/api/v1/status", {"Accept": "application/json"}, "", 2500)
        if response.status = 200 and msLooksLikeSeerr(response.data) then return {ok: true, address: address}
    end for
    return {ok: false, address: ""}
end function

function opSeerrSignIn(request as object) as object
    address = msSeerrAddress(request.address)
    if address = "" then return {ok: false, message: "That server address is not valid."}
    ' A password or Plex token is never sent readable over the internet.
    if lcase(left(address, 7)) = "http://" and not msIsLocalHost(msHostOf(address)) then return {ok: false, message: "A request server on the internet needs an https:// address."}
    if msText(request.kind) <> "" then return seerrEmbySignIn(address, msText(request.password), request.kind)
    if msSeerrAsksKind(m.store)
        ' Which account it takes depends on the server it was set up with. needs asks for that
        ' account's password.
        uses = msSeerrUses(seerrServerType(address))
        if uses <> "" and uses <> "Plex"
            if msHasAccount(m.store, uses) then return {ok: false, needs: uses, address: address, message: "This request server uses " + uses + ". Enter your " + uses + " password to sign in."}
            return {ok: false, message: "This request server uses " + uses + ". Sign in to " + uses + " to use it."}
        end if
        ' It did not say: the way it was signed in to before, or Plex's.
        other = msSeerrPasswordKind(m.store)
        if uses = "" and other <> "" then return {ok: false, needs: other, address: address, message: "Enter your " + other + " password to sign in."}
        if m.store.plexToken = "" then return {ok: false, message: "This request server uses Plex. Sign in to Plex to use it."}
    end if
    if m.store.plexToken = "" then return {ok: false, message: "Sign In to Plex first."}
    body = "{" + chr(34) + "authToken" + chr(34) + ":" + FormatJson(m.store.plexToken) + "}"
    response = msHttp("POST", address + "/api/v1/auth/plex", {"Accept": "application/json", "Content-Type": "application/json"}, body, 15000)
    cookie = msSessionCookie(response.headers)
    if response.status >= 200 and response.status <= 299 and cookie <> ""
        m.store = msStoreWrite({seerrUrl: address, seerrCookie: cookie, seerrKind: invalid})
        return {ok: true}
    end if
    if response.status = 0 then return {ok: false, message: "The server cannot be reached right now."}
    return {ok: false, message: "The server did not accept this Plex account."}
end function

' ---- For You ----

sub publishRows(rows as object)
    if not m.top.cancelRequested then m.top.partial = {rows: rows, token: m.top.request.token}
end sub

' A grid that is still filling in, such as a holiday collection.
sub publishCards(cards as object)
    if not m.top.cancelRequested and cards.count() > 0 then m.top.partial = {cards: cards, token: m.top.request.token}
end sub

' How many titles are in while a whole list is read to sort it here.
sub publishLoaded(count as integer)
    if not m.top.cancelRequested then m.top.partial = {loaded: count, token: m.top.request.token}
end sub

sub addRow(rows as object, title as string, cards as object)
    if cards.count() = 0 then return
    rows.push({title: title, cards: msShelfCards(title, cards)})
    publishRows(rows)
end sub

' For You, in the other AerioTV apps' order: Continue Watching, Ready to Watch, Recommended for
' You, Trending, Popular, Upcoming, New in Your Library, Watchlist, then My Requests.
function opHome(request as object) as object
    kind = request.kind
    rows = []
    plexType = "movie"
    if kind = "series" then plexType = "show"
    deck = "/library/onDeck?X-Plex-Container-Start=0&X-Plex-Container-Size=40&includeGuids=1"
    askTogether(["/library/sections", deck], homePathsAll(plexType))
    sendHeldFavorites()
    sections = plexSectionsOn()
    onDeck = []
    for each card in plexCards(deck)
        if card.kind = kind then onDeck.push(card)
    end for
    views = embyViewsOnce()
    others = msOthersOn(m.store)
    for i = others.count() - 1 to 0 step -1
        onDeck = msGoingTogether(embyGoing(plexType, others[i]), onDeck)
    end for
    ' Plex's partly watched titles and the playlist's, one from each in turn.
    going = goingOnce(onDeck, playlistProgressCards(request))
    continuing = msInterleave(going.server, going.playlist, 12, {})
    arrived = ""
    if requestsOn() then arrived = opReady().message
    ready = []
    for each entry in msArray(msMap(m.store.board).ready)
        if entry.kind = kind then ready.push(storedCard(entry))
    end for
    addRow(rows, "Continue Watching", continuing)
    addRow(rows, "Ready to Watch", ready)
    watchlist = watchlistRow(request)
    label = "Movies"
    popular = "movies"
    path = "/movie/"
    if kind = "series"
        label = "TV Shows"
        popular = "tv"
        path = "/tv/"
    end if
    ' Recommended: titles already in the library like what was watched or saved, in turn with
    ' the request server's suggestions.
    seeds = []
    for each card in onDeck
        if seeds.count() < 3 then seeds.push(card)
    end for
    for each card in watchlist
        if seeds.count() < 5 and msHasCopy(card) then seeds.push(card)
    end for
    askHomeRest(seeds, sections, views, plexType)
    taken = {}
    for each card in continuing
        taken[card.key] = true
    end for
    library = []
    for each seed in seeds
        if seed.ratingKey <> "" and library.count() < 20
            for each card in plexCards("/library/metadata/" + seed.ratingKey + "/similar?count=10&includeGuids=1")
                if card.kind = kind then library.push(card)
            end for
        end if
    end for
    suggestions = []
    if requestsOn()
        seen = {}
        asked = 0
        for each seed in seeds
            tmdbId = seed.tmdbId
            if tmdbId = "" and seed.ratingKey <> ""
                found = msPlexItems(plexGet("/library/metadata/" + seed.ratingKey + "?includeGuids=1"))
                if found.count() > 0 then tmdbId = found[0].tmdbId
            else if tmdbId = "" and asked < 3
                found = embyItem(msTaggedKey(seed))
                if found <> invalid then tmdbId = found.tmdbId
            end if
            if tmdbId <> "" and asked < 3
                asked++
                for each suggestion in seerrCards(path + tmdbId + "/recommendations", kind)
                    if seen[suggestion.key] = invalid and suggestions.count() < 30
                        seen[suggestion.key] = true
                        suggestions.push(suggestion)
                    end if
                end for
            end if
        end for
    end if
    addRow(rows, "Recommended for You", msInterleave(library, suggestions, 20, taken))
    if requestsOn()
        addRow(rows, "Trending " + label, seerrCards("/discover/trending?page=1", kind))
        addRow(rows, "Popular " + label, seerrCards("/discover/" + popular + "?page=1", kind))
        addRow(rows, "Upcoming " + label, seerrCards("/discover/" + popular + "/upcoming?page=1", kind))
    end if
    recent = newInLibrary(sections, plexType, views)
    addRow(rows, "New in Your Library", recent)
    addRow(rows, "Watchlist", watchlist)
    if requestsOn() then addRow(rows, "My Requests", myRequests(kind))
    markPlex(rows, plexType)
    m.matchCache = msMap(request.matchCache)
    markPlaylist(rows)
    keepHeldWatch(rows)
    ' Marks above may have replaced New's badges.
    for each card in recent
        card.badge = card.newTag
    end for
    publishRows(rows)
    ' Collections, studios and networks live in Browse, so For You is titles only.
    result = {ok: true, rows: rows, message: arrived, matchCache: m.matchCache}
    if m.silent <> invalid then result.silent = m.silent
    return result
end function

' What the servers added in the last 30 days, newest first, up to 20, each tagged New, New Season or
' New Episodes.
function newInLibrary(sections as object, plexType as string, views = [] as object) as object
    since = CreateObject("roDateTime").asSeconds() - 30 * 86400
    items = []
    for each section in sections
        if section.kind = plexType then items.append(msPlexItems(plexGet("/library/sections/" + section.id + "/recentlyAdded?X-Plex-Container-Start=0&X-Plex-Container-Size=40&includeGuids=1")))
    end for
    for each view in views
        if view.kind = plexType then items.append(embyItems(embyLatestPath(view.id, plexType, view.server), view.server))
    end for
    items.sortBy("addedAt", "r")
    out = []
    seen = {}
    for each item in items
        if item.addedAt >= since and out.count() < 20
            if msIsTaggedKey(item.ratingKey) then card = msEmbyCard(item, msText(msAccount(m.store, msKeyLabel(item.ratingKey)).address)) else card = msPlexCard(item, serverRef())
            card.subtitle = ""
            ' With several servers, a title another one has too is shown once and knows both copies.
            if views.count() > 0 and msCardsTogether(out, [card]).count() = out.count()
                seen[card.key] = true
            else if seen[card.key] = invalid
                seen[card.key] = true
                card.newTag = msNewTag(item.plexType)
                card.badge = card.newTag
                out.push(card)
            end if
        end if
    end for
    return out
end function

' This profile's requests of this kind, each with a note on how it stands.
function myRequests(kind as string) as object
    mine = []
    dismissed = msKeySet(msMap(m.store.board).dismissed)
    me = seerr("GET", "/auth/me")
    id = msText(msMap(me.data).id)
    if id = "" then return mine
    response = seerr("GET", "/request?take=20&sort=added&requestedBy=" + id)
    for each entry in msArray(msMap(response.data).results)
        media = msMap(entry.media)
        wanted = "movie"
        if msText(entry.type) = "tv" then wanted = "series"
        status = msNumber(entry.status)
        cleared = (status = 3 or status = 4) and dismissed.doesExist(wanted + ":" + msText(media.tmdbId))
        if wanted = kind and msText(media.tmdbId) <> "" and not cleared
            path = "/movie/"
            forced = "movie"
            if wanted = "series"
                path = "/tv/"
                forced = "tv"
            end if
            detail = seerr("GET", path + msText(media.tmdbId))
            card = msSeerrCard(detail.data, forced)
            if card <> invalid
                is4k = msTrue(entry.is4k)
                if is4k then msSeerrUse4k(card, msMap(msMap(detail.data).mediaInfo))
                card.minutesLeft = downloadMinutesLeft(detail.data, is4k)
                card.badge = msRequestNote(msNumber(entry.status), card)
                mine.push(card)
            end if
        end if
        if mine.count() >= 10 then exit for
    end for
    return mine
end function

' The playlist's titles in progress on this Roku, with their posters from the playlist.
function playlistProgressCards(request as object) as object
    cards = msPlaylistProgressCards(request.progress, request.kind)
    source = m.top.playlist
    if cards.count() = 0 or source = invalid or msText(source.baseUrl) = "" or source.xtream = true then return cards
    m.base = normalizeBaseUrl(source.baseUrl)
    m.key = source.apiKey
    m.timeout = 5000
    m.deadlineMs = invalid
    m.maxResponseBytes = 1048576
    path = "movies"
    if request.kind = "series" then path = "series"
    for each card in cards
        if m.top.cancelRequested then exit for
        data = requestJson(m.base + "/api/vod/" + path + "/" + card.playlistId + "/")
        found = []
        if type(data) = "roAssociativeArray" then found = playlistCardsFrom(request.kind, {results: [data]})
        if found.count() > 0
            if card.title = "" then card.title = found[0].title
            card.poster = found[0].poster
            card.year = found[0].year
            card.tmdbId = found[0].tmdbId
            card.overview = found[0].overview
            card.rating = found[0].rating
        end if
    end for
    return cards
end function

' The request server can lag behind the media servers, so its titles are checked against their
' libraries themselves.
sub markPlex(rows as object, plexType as string)
    plex = msHasPlex(m.store) and msRowsNeedPlexMatch(rows)
    others = []
    for each kind in msOthersOn(m.store)
        if msRowsNeedPlexMatch(rows, msKeyField(kind)) then others.push(kind)
    end for
    if not plex and others.count() = 0 then return
    if plex and others.count() > 0
        askTogether(plexLibraryPaths(plexType), indexPathsAll(plexType, others))
    else if others.count() > 1
        askTogether([], indexPathsAll(plexType, others))
    end if
    changed = 0
    if plex
        index = msPlexIndex(plexLibrary(plexType))
        for each row in rows
            changed += msPlexLink(row.cards, index)
        end for
    end if
    for each kind in others
        index = msPlexIndex(embyLibrary(plexType, kind))
        for each row in rows
            changed += msPlexLink(row.cards, index, msKeyField(kind))
        end for
    end for
    ' The rows were already published; only a new mark is worth drawing again.
    if changed > 0 then publishRows(rows)
end sub

function plexLibraryPaths(plexType as string) as object
    number = "1"
    if plexType = "show" then number = "2"
    out = []
    for each section in plexSectionsOn()
        if section.kind = plexType then out.push("/library/sections/" + section.id + "/all?type=" + number + "&includeGuids=1&X-Plex-Container-Start=0&X-Plex-Container-Size=5000")
    end for
    return out
end function

function plexLibrary(plexType as string) as object
    library = []
    for each path in plexLibraryPaths(plexType)
        library.append(msPlexItems(plexGet(path, 30000)))
    end for
    return library
end function

' The media servers' libraries in short, so a playlist category's titles can be linked to their
' copies there.
function opPlexIndex(request as object) as object
    if not msHasServer(m.store) then return {ok: false, kind: request.kind}
    plexType = "movie"
    if request.kind = "series" then plexType = "show"
    result = {ok: true, kind: request.kind}
    others = msOthersOn(m.store)
    if others.count() > 0
        askTogether(["/library/sections"], viewPathsAll())
        askTogether(plexLibraryPaths(plexType), indexPathsAll(plexType, others), 30000)
        for each kind in others
            result[lcase(kind) + "Index"] = msPlexIndex(embyLibrary(plexType, kind))
        end for
    end if
    if msHasPlex(m.store) then result.index = msPlexIndex(plexLibrary(plexType))
    return result
end function

' The playlist only answers one search at a time, so badges are added after the rows show.
sub markPlaylist(rows as object)
    source = m.top.playlist
    if source = invalid or msText(source.baseUrl) = "" then return
    clock = CreateObject("roTimespan")
    clock.mark()
    now = CreateObject("roDateTime").asSeconds()
    cache = m.matchCache
    msMatchCachePrune(cache, now)
    ' Each distinct title once, top rows first, four searches at a time. A title looked up in the
    ' last half hour is answered from what was found then, so a refresh does not search again.
    wanted = []
    seen = {}
    found = {}
    remembered = 0
    for each row in rows
        for each card in row.cards
            if card.playlistId = "" and seen[card.key] = invalid
                seen[card.key] = true
                known = msMatchCacheLook(cache, msMatchCacheKey(card), now)
                if known <> invalid
                    remembered++
                    if known <> "" then found[card.key] = known
                else if wanted.count() < 120
                    wanted.push(card)
                end if
            end if
        end for
    end for
    matched = applyPlaylistFound(rows, found)
    if matched > 0 then publishRows(rows)
    for start = 0 to wanted.count() - 1 step 4
        if m.top.cancelRequested then return
        batch = []
        for i = start to start + 3
            if i < wanted.count() then batch.push(wanted[i])
        end for
        hits = playlistMatchBatch(batch)
        changed = false
        for i = 0 to batch.count() - 1
            if hits[i] <> invalid
                found[batch[i].key] = hits[i].playlistId
                msMatchCacheKeep(cache, msMatchCacheKey(batch[i]), hits[i].playlistId, now)
                matched++
                changed = true
            else if m.batchAnswered <> invalid and m.batchAnswered[i] = true
                ' Only a search that answered is a miss worth remembering.
                msMatchCacheKeep(cache, msMatchCacheKey(batch[i]), "", now)
            end if
        end for
        if changed
            applyPlaylistFound(rows, found)
            publishRows(rows)
        end if
    end for
    print "AerioTV media: for you playlist "; matched; " of "; wanted.count() + remembered; " in "; clock.totalMilliseconds(); " ms ("; remembered; " remembered)"
end sub

function applyPlaylistFound(rows as object, found as object) as integer
    count = 0
    for each row in rows
        for each card in row.cards
            if card.playlistId = "" and found[card.key] <> invalid
                card.playlistId = found[card.key]
                card.badge = msBadge(card)
                count++
            end if
        end for
    end for
    return count
end function

' ---- Search and Library ----

' Fetches the next batch of each source that has run dry, in the chosen order. The screen merges
' them. A source: buffer = titles read but not yet shown; held = titles with no year or rating, kept
' for its end; last = it cannot give this order, so it goes A to Z after the others; partial = some
' of its titles could not be read.
function opLibrary(request as object) as object
    plexType = "movie"
    if request.kind = "series" then plexType = "show"
    sort = msSortId(request.sort)
    sources = request.sources
    first = sources = invalid
    category = msText(request.category)
    if first
        sources = []
        ' A playlist category lists that category's titles only; the media servers have none.
        if category = ""
            askTogether(["/library/sections"], viewPathsAll())
            for each view in embyViewsOnce()
                if view.kind = plexType then sources.push(embySource(view.id, sort, view.server))
            end for
            for each section in plexSectionsOn()
                if section.kind = plexType then sources.push({id: section.id, offset: 0, page: 1, done: false, buffer: []})
            end for
        end if
        playlist = m.top.playlist
        if playlist <> invalid and msText(playlist.baseUrl) <> "" then sources.push({id: "playlist", offset: 0, page: 1, done: false, buffer: [], category: category})
    end if
    fillSources(request.kind, sources, sort)
    result = {ok: true, sources: sources, sort: sort, first: first, back: request.back = true}
    ' A server that did not answer is named, so the screen does not call an empty library empty.
    if m.silent <> invalid then result.silent = m.silent
    return result
end function

' Every media server library that has run dry is asked at once.
sub askSourcesTogether(kind as string, sources as object, sort as string)
    plexPaths = []
    others = {Emby: [], Jellyfin: []}
    for each source in sources
        if not source.done and source.buffer.count() = 0 and source.window <> true
            if source.emby = true
                others[msKeyLabel(source.id)].push(embySourcePath(kind, source, sort))
            else if source.id <> "playlist"
                plexPaths.push(plexPagePath(kind, source, sort))
            end if
        end if
    end for
    askTogether(plexPaths, others)
end sub

function plexPagePath(kind as string, source as object, sort as string) as string
    number = "1"
    if kind = "series" then number = "2"
    if source.last = true then sort = "titleAsc"
    return "/library/sections/" + source.id + "/all?type=" + number + "&sort=" + msPlexSort(sort) + "&includeGuids=1&X-Plex-Container-Start=" + source.offset.toStr() + "&X-Plex-Container-Size=60"
end function

sub fillSources(kind as string, sources as object, sort as string)
    askSourcesTogether(kind, sources, sort)
    for each source in sources
        while not source.done and source.buffer.count() = 0 and not m.top.cancelRequested
            if source.window = true
                windowBatch(kind, source, sort)
            else if source.id = "playlist"
                playlistBatch(kind, source, sort)
            else if source.emby = true
                embyBatch(kind, source, sort)
            else
                plexBatch(kind, source, sort)
            end if
        end while
    end for
end sub

sub plexBatch(kind as string, source as object, sort as string)
    data = plexGet(plexPagePath(kind, source, sort))
    if data = invalid then source.partial = true
    batch = plexCardsFrom(data)
    takeBatch(source, batch, sort, batch.count() = 0)
end sub

' A page of a media server's library. Titles with no year or rating are held for the end of the list.
sub takeBatch(source as object, batch as object, sort as string, ended as boolean)
    if source.last = true then sort = "titleAsc"
    if source.held = invalid then source.held = []
    ready = []
    unknown = []
    for each card in batch
        if msSortRank(card, sort) < 99999 then ready.push(card) else unknown.push(card)
    end for
    if not msInOrder(ready, sort)
        startOver(source)
        return
    end if
    source.held.append(unknown)
    source.buffer = ready
    source.offset += 60
    if not ended then return
    source.done = true
    source.buffer.append(msSortCards(source.held, sort))
    source.held = []
end sub

' The server did not sort: its titles are read again A to Z and shown after the others.
sub startOver(source as object)
    source.last = true
    source.offset = 0
    source.page = 1
    source.held = []
    source.buffer = []
end sub

sub playlistBatch(kind as string, source as object, sort = "titleAsc" as string)
    if source.last = true then sort = "titleAsc"
    if m.top.playlist.xtream = true
        if sort = "ratingDesc" and not xtreamIndexRated(kind)
            startOver(source)
            return
        end if
        batch = xtreamIndexPage(kind, source.offset, 60, sort)
        source.offset += 60
        source.done = batch.count() < 60
        source.partial = xtreamIndexCapped(kind)
        source.buffer = batch
        return
    end if
    readyPlaylist()
    if sort = "yearDesc" or sort = "yearAsc"
        playlistYears(kind, source, sort)
    else if sort = "ratingDesc"
        playlistRated(kind, source)
    else
        ordering = "name"
        if sort = "titleDesc" then ordering = "-name"
        source.buffer = playlistPage(kind, source, 60, ordering)
        source.done = not m.more
    end if
end sub

sub readyPlaylist()
    m.base = normalizeBaseUrl(m.top.playlist.baseUrl)
    m.key = m.top.playlist.apiKey
    m.clock = CreateObject("roTimespan")
    m.deadlineMs = 20000
    m.timeout = 10000
    m.maxResponseBytes = 4194304
end sub

' One page of the playlist. A page that did not answer ends the source and marks it partial.
function playlistPage(kind as string, source as object, size as integer, ordering as string) as object
    m.clock.mark()
    m.more = false
    filter = ""
    if msText(source.category) <> "" then filter = "&category=" + msEncode(source.category)
    batch = dispatcharrCards(kind, "page_size=" + size.toStr() + "&ordering=" + ordering + "&page=" + source.page.toStr() + filter)
    if not m.answered then source.partial = true
    if batch.count() = 0 then m.more = false
    source.page++
    return batch
end function

' Dispatcharr sorts by year, but "-year" lists titles with no year first. So the dated ones are read
' first (year_gte leaves the others out), then the undated from the front of "-year" up to the first
' dated one.
sub playlistYears(kind as string, source as object, sort as string)
    if source.undated <> true
        ordering = "year,name&year_gte=1"
        if sort = "yearDesc" then ordering = "-" + ordering
        batch = playlistPage(kind, source, 60, ordering)
        sorted = msInOrder(batch, sort)
        for each card in batch
            if card.undated = true then sorted = false
        end for
        if not sorted
            startOver(source)
            return
        end if
        source.buffer = batch
        if m.more then return
        source.undated = true
        source.page = 1
        ' With a page missing the rest cannot be placed.
        source.done = source.partial = true
        return
    end if
    batch = playlistPage(kind, source, 60, "-year,name")
    source.done = not m.more
    for each card in batch
        if card.undated = true
            source.buffer.push(card)
        else
            source.done = true
        end if
    end for
end sub

' Dispatcharr cannot sort by rating, and ignores being asked. A list small enough to hold is read
' whole and sorted here; a bigger one goes A to Z after the other sources, and the screen says so.
sub playlistRated(kind as string, source as object)
    batch = playlistPage(kind, source, 100, "name")
    if m.total > 3000 or m.total < batch.count()
        startOver(source)
        return
    end if
    cards = batch
    while m.more and cards.count() < m.total and not m.top.cancelRequested
        publishLoaded(cards.count())
        cards.append(playlistPage(kind, source, 100, "name"))
    end while
    source.buffer = msSortCards(cards, "ratingDesc")
    source.done = true
end sub

' The playlist's own categories for this kind, from the providers it has turned on, by name.
function opCategories(request as object) as object
    source = m.top.playlist
    if source = invalid or msText(source.baseUrl) = "" or source.xtream = true then return {ok: false, kind: request.kind, names: []}
    m.base = normalizeBaseUrl(source.baseUrl)
    m.key = source.apiKey
    m.timeout = 10000
    m.deadlineMs = invalid
    m.maxResponseBytes = 8388608
    categoryType = "movie"
    if request.kind = "series" then categoryType = "series"
    accounts = requestPages("/api/m3u/accounts/")
    rows = requestPages("/api/vod/categories/?category_type=" + categoryType)
    if accounts = invalid or rows = invalid then return {ok: false, kind: request.kind, names: []}
    names = []
    seen = {}
    for each row in vodEnabledCategories(rows, vodEnabledProviders(accounts), categoryType)
        name = msText(row.name)
        if name <> "" and seen[lcase(name)] = invalid
            seen[lcase(name)] = true
            names.push(name)
        end if
    end for
    names.sort("i")
    return {ok: true, kind: request.kind, names: names}
end function

' ---- Holiday collections ----

' The library's matches, the playlist's, then tagged titles that can be requested.
function opCollection(request as object) as object
    collection = msCollection(request.id)
    if collection = invalid then return {ok: false, cards: []}
    clock = CreateObject("roTimespan")
    clock.mark()
    mine = []
    paths = []
    for each section in plexSectionsOn()
        if section.kind = "movie"
            for each word in collection.search
                paths.push("/library/sections/" + section.id + "/all?type=1&title=" + msEncode(word) + "&includeGuids=1&X-Plex-Container-Start=0&X-Plex-Container-Size=40")
            end for
        end if
    end for
    others = {}
    for each kind in msOthersOn(m.store)
        others[kind] = []
        for each word in collection.search
            others[kind].append(embySearchPaths(word, "movie", 40, kind))
        end for
    end for
    askTogether(paths, others)
    for each kind in msOthersOn(m.store)
        for each path in others[kind]
            for each card in embyCards(embyItems(path, kind))
                if msCollectionMatches(collection, card.title) then mine.push(card)
            end for
        end for
    end for
    for each path in paths
        for each card in plexCards(path)
            if msCollectionMatches(collection, card.title) then mine.push(card)
        end for
    end for
    ' The library shows first; the playlist and request server fill in behind it.
    publishCards(mergeCards([mine]))
    print "AerioTV media: collection plex "; mine.count(); " in "; clock.totalMilliseconds(); " ms"
    ' A big playlist can hold hundreds of titles for one word. The first page of every word comes
    ' before any deeper page, and the grid grows after each one, so titles show within seconds.
    playlist = []
    words = []
    for each word in collection.search
        words.push({word: word, more: true})
    end for
    ' The server answers a small page much faster, so the first pass asks for 25 per word and the
    ' later passes for 100 (their first page repeats those 25; the merge drops the repeats).
    ' Four words are searched at once, and the grid grows after each batch.
    passes = [{size: 25, page: 1}, {size: 100, page: 1}, {size: 100, page: 2}, {size: 100, page: 3}]
    for p = 0 to passes.count() - 1
        open = []
        for each entry in words
            if entry.more then open.push(entry)
        end for
        for start = 0 to open.count() - 1 step 4
            if m.top.cancelRequested or clock.totalMilliseconds() > 30000 then exit for
            batch = []
            jobs = []
            for i = start to start + 3
                if i < open.count()
                    batch.push(open[i])
                    jobs.push({kind: "movie", query: open[i].word, pageSize: passes[p].size, page: passes[p].page})
                end if
            end for
            found = playlistSearchBatch(jobs)
            for i = 0 to batch.count() - 1
                batch[i].more = found[i].more
                for each card in found[i].cards
                    if msCollectionMatches(collection, card.title) then playlist.push(card)
                end for
            end for
            publishCards(mergeCards([mine, playlist]))
        end for
        print "AerioTV media: collection playlist pass "; p + 1; ": "; playlist.count(); " in "; clock.totalMilliseconds(); " ms"
    end for
    others = []
    if requestsOn()
        for each word in collection.keywords
            response = seerr("GET", "/search/keyword?query=" + msEncode(word))
            for each entry in msArray(msMap(response.data).results)
                if lcase(msText(entry.name)) = word
                    others.append(seerrCards("/discover/movies?page=1&keywords=" + msText(entry.id), "movie"))
                    exit for
                end if
            end for
        end for
    end if
    cards = mergeCards([mine, playlist, others])
    publishCards(cards)
    print "AerioTV media: collection requestable "; others.count(); ", shown "; cards.count(); " in "; clock.totalMilliseconds(); " ms"
    ' A tagged title may be on the playlist under a name with none of the words. Each check is
    ' its own search, so only the first few are worth the wait, four at a time.
    wanted = []
    for each card in cards
        if wanted.count() < 12 and card.playlistId = "" and not msHasCopy(card) and card.status <> 5 then wanted.push(card)
    end for
    for start = 0 to wanted.count() - 1 step 4
        if m.top.cancelRequested then exit for
        batch = []
        for i = start to start + 3
            if i < wanted.count() then batch.push(wanted[i])
        end for
        hits = playlistMatchBatch(batch)
        for i = 0 to batch.count() - 1
            if hits[i] <> invalid
                batch[i].playlistId = hits[i].playlistId
                batch[i].badge = msBadge(batch[i])
            end if
        end for
    end for
    print "AerioTV media: collection done in "; clock.totalMilliseconds(); " ms"
    return {ok: true, cards: cards}
end function

' ---- Watchlist and ready notices ----

function storedCard(entry as object) as object
    values = {}
    values.append(entry)
    values.delete("key")
    values.delete("readyAt")
    card = msCard(values)
    card.badge = msBadge(card)
    return card
end function

' This Roku's watchlist, Plex's, the other servers' favorites, then the playlist's own To Watch titles.
function watchlistRow(request as object) as object
    cards = []
    for each entry in m.store.watchlist
        if entry.kind = request.kind then cards.push(storedCard(entry))
    end for
    for each wanted in plexWatchlist()
        if wanted.kind = request.kind and cards.count() < 30
            card = msCard({kind: wanted.kind, title: wanted.title, year: wanted.year, tmdbId: wanted.tmdbId, poster: wanted.poster, plexWatch: wanted.discoverKey})
            if msWatchIndex(cards, card) < 0
                card.badge = msBadge(card)
                cards.push(card)
            end if
        end if
    end for
    favorites = []
    for each kind in msOthersOn(m.store)
        favorites.append(embyFavorites(request.kind, kind))
    end for
    for each card in favorites
        at = msWatchIndex(cards, card)
        if at >= 0
            cards[at].embyFav = true
            msTakeServerKeys(cards[at], card)
            cards[at].badge = msBadge(cards[at])
        else if cards.count() < 30
            cards.push(card)
        end if
    end for
    for each saved in msArray(request.saved)
        if saved.kind = request.kind and cards.count() < 30
            card = msCard({kind: saved.kind, title: saved.title, playlistId: saved.id, badge: "In Playlist"})
            if msWatchIndex(cards, card) < 0
                hit = playlistMatch(card)
                if hit <> invalid
                    card.poster = hit.poster
                    card.tmdbId = hit.tmdbId
                    card.year = hit.year
                end if
                cards.push(card)
            end if
        end if
    end for
    return cards
end function

' ---- Plex watchlist ----

function plexWatchHeaders() as object
    return plexHeaders(m.store.plexToken)
end function

' The account's Plex watchlist; empty when signed out or Plex cannot be reached.
function plexWatchlist() as object
    if m.store.plexToken = "" then return []
    response = msHttp("GET", "https://discover.provider.plex.tv/library/sections/watchlist/all?includeGuids=1&X-Plex-Container-Start=0&X-Plex-Container-Size=200", plexWatchHeaders())
    if response.status < 200 or response.status > 299 then return []
    return msPlexWatchItems(response.data)
end function

' A title that came from the Plex watchlist stays only when the library or playlist holds it, so
' every card in the row can be played. The marks were added by the passes before this one.
sub keepHeldWatch(rows as object)
    changed = false
    for i = rows.count() - 1 to 0 step -1
        if rows[i].title = "Watchlist"
            kept = []
            for each card in rows[i].cards
                if msText(card.plexWatch) = "" or msHasCopy(card) or msText(card.playlistId) <> "" then kept.push(card)
            end for
            if kept.count() <> rows[i].cards.count() then changed = true
            rows[i].cards = kept
            if kept.count() = 0 then rows.delete(i)
        end if
    end for
    if changed then publishRows(rows)
end sub

' Adds or removes one title on the Plex watchlist. The key is the catalog id when the card came
' from that list; otherwise the catalog is searched for the title.
function opPlexWatch(request as object) as object
    failed = {ok: false, message: ""}
    if m.store.plexToken = "" then return failed
    key = msText(request.key)
    if key = "" and request.on = true
        response = msHttp("GET", "https://discover.provider.plex.tv/library/search?query=" + msEncode(left(msText(request.title), 120)) + "&limit=12&searchTypes=movies,tv&includeGuids=1", plexWatchHeaders())
        if response.status >= 200 and response.status <= 299
            hit = msPlexWatchPick(msPlexWatchItems(response.data), request)
            if hit <> invalid then key = hit.discoverKey
        end if
    end if
    if key = "" then return failed
    action = "removeFromWatchlist"
    if request.on = true then action = "addToWatchlist"
    response = msHttp("PUT", "https://discover.provider.plex.tv/actions/" + action + "?ratingKey=" + msEncode(key), plexWatchHeaders())
    return {ok: response.status >= 200 and response.status <= 299, message: ""}
end function

' Compares my requests with what was waiting last time.
function opReady() as object
    none = {ok: true, message: ""}
    if not msHasSeerr(m.store) then return none
    me = seerr("GET", "/auth/me")
    id = msText(msMap(me.data).id)
    if id = "" then return none
    ' As many as the other AerioTV apps read: a request left off the page is no longer waited for,
    ' so its arrival would go unannounced.
    response = seerr("GET", "/request?take=" + msReadyRequests().toStr() + "&sort=modified&requestedBy=" + id)
    if response.status <> 200 then return none
    known = msKeySet(msMap(m.store.board).waiting)
    requests = []
    for each entry in msArray(msMap(response.data).results)
        media = msMap(entry.media)
        kind = "movie"
        forced = "movie"
        if msText(entry.type) = "tv"
            kind = "series"
            forced = "tv"
        end if
        tmdbId = msText(media.tmdbId)
        status = msNumber(entry.status)
        ' A 4K request is ready when the 4K copy is, not when the usual one already was.
        arrived = msSeerrStatus(media, msTrue(entry.is4k)) = 5
        if tmdbId <> ""
            key = kind + ":" + tmdbId
            state = "waiting"
            if status = 3 or status = 4
                state = "closed"
            else if (arrived or status = 5) and msText(media.ratingKey) <> ""
                state = "ready"
            else if (arrived or status = 5) and msSeerrKind(m.store) <> "Plex"
                state = "ready"
            end if
            card = invalid
            if state = "ready" and known.doesExist(key)
                detail = seerr("GET", "/" + forced + "/" + tmdbId)
                card = msSeerrCard(detail.data, forced)
                if card = invalid then state = "waiting"
                ' The request server names Plex's copy but not another server's, so that server is asked.
                if card <> invalid and msText(media.ratingKey) = "" and not embyHas(card, msSeerrKind(m.store))
                    state = "waiting"
                    card = invalid
                end if
            end if
            if card = invalid then card = msCard({kind: kind, tmdbId: tmdbId, title: ""})
            requests.push({key: key, card: card, state: state})
        end if
    end for
    update = msReadyUpdate(m.store.board, requests, CreateObject("roDateTime").asSeconds())
    m.store = msStoreWrite({board: update.board})
    return {ok: true, message: msReadyMessage(update.newly)}
end function

' One list: the media server's, then the playlist's, then what can be requested.
' Same rule as msSameTitle, but indexed: a collection can hold hundreds of cards, and comparing
' every pair (each cleaning both names) would stall the device.
function mergeCards(groups as object) as object
    out = []
    byId = {}
    byName = {}
    for each group in groups
        for each card in group
            hit = invalid
            id = msText(card.tmdbId)
            if id <> "" then hit = byId[card.kind + "|" + id]
            ' Cleaned once per card, since a filling grid is merged again at every step.
            if card.mergeName = invalid then card.mergeName = card.kind + "|" + msCleanTitle(msText(card.title)) + "|" + msNumber(card.year).toStr()
            name = card.mergeName
            if hit = invalid and byName[name] <> invalid
                for each existing in byName[name]
                    if hit = invalid and (id = "" or msText(existing.tmdbId) = "") then hit = existing
                end for
            end if
            if hit = invalid
                out.push(card)
                if id <> "" then byId[card.kind + "|" + id] = card
                if byName[name] = invalid then byName[name] = []
                byName[name].push(card)
            else
                if msText(hit.tmdbId) = "" and id <> "" then byId[card.kind + "|" + id] = hit
                for each name in ["playlistId", "ratingKey", "tmdbId", "poster", "overview"]
                    if msText(hit[name]) = "" then hit[name] = card[name]
                end for
                msTakeServerKeys(hit, card)
                if hit.status = 0 then hit.status = card.status
                hit.badge = msBadge(hit)
            end if
        end for
    end for
    return out
end function

function opSearch(request as object) as object
    kind = request.kind
    query = request.query
    provider = msText(request.provider)
    providers = invalid
    if request.wantProviders = true then providers = playlistProviders()
    ' A provider pill narrows the search to that provider's playlist copies, as on Android TV.
    if provider <> ""
        return {ok: true, cards: playlistCards(kind, query, 20, 1, provider), note: "", providers: providers}
    end if
    mine = []
    number = "1"
    plexType = "movie"
    if kind = "series"
        plexType = "show"
        number = "2"
    end if
    paths = []
    for each section in plexSectionsOn()
        if section.kind = plexType then paths.push("/library/sections/" + section.id + "/all?type=" + number + "&title=" + msEncode(query) + "&includeGuids=1&X-Plex-Container-Start=0&X-Plex-Container-Size=40")
    end for
    askTogether(paths, searchPathsAll(query, plexType, 40))
    for each server in msOthersOn(m.store)
        for each card in embyCards(embySearch(query, plexType, 40, server))
            if msNamedLike(card.title, query) then mine.push(card)
        end for
    end for
    for each path in paths
        mine.append(plexCards(path))
    end for
    playlist = playlistCards(kind, query)
    others = []
    people = []
    note = ""
    if requestsOn()
        response = seerr("GET", "/search?query=" + msEncode(query) + "&page=1")
        if response.status >= 200 and response.status <= 299
            others = msSeerrPage(response.data, kind)
            ' A person's name also finds their titles, as the other AerioTV apps do.
            person = msSearchPerson(response.data, query)
            if person <> invalid
                credits = seerr("GET", "/person/" + person.id + "/combined_credits")
                people = msPersonCards(credits.data, kind, 20)
                if people.count() > 0 then note = "Includes titles with " + person.name
            end if
        end if
    end if
    return {ok: true, cards: mergeCards([mine, playlist, others, people]), note: note, providers: providers}
end function

' The Dispatcharr playlist's providers for the search pills, or none for other playlists.
function playlistProviders() as object
    source = m.top.playlist
    if source = invalid or msText(source.baseUrl) = "" or source.xtream = true then return []
    m.base = normalizeBaseUrl(source.baseUrl)
    m.key = source.apiKey
    m.timeout = 5000
    accounts = requestPages("/api/m3u/accounts/")
    if accounts = invalid then return invalid
    providers = msProviders(accounts)
    print "AerioTV media: search providers "; providers.count()
    return providers
end function

function opBrand(request as object) as object
    if not requestsOn() then return {ok: true, cards: []}
    path = "/discover/movies/studio/"
    if request.kind = "series" then path = "/discover/tv/network/"
    cards = seerrCards(path + request.id.toStr() + "?page=1", request.kind)
    return {ok: true, cards: cards}
end function

' ---- One title ----

function opTitle(request as object) as object
    card = request.card
    seasons = []
    episodes = []
    detail = invalid
    details = msEmptyDetails()
    plexDetails = msEmptyDetails()
    related = []
    mediaType = "movie"
    if card.kind = "series" then mediaType = "tv"
    askTitleAhead(card)
    ' A media server title may arrive without its TMDB id. The first server by name is read first.
    plexOverview = ""
    others = msOthersOn(m.store)
    copies = {}
    for each kind in others
        copies[kind] = embyTitleFirst(card, kind)
    end for
    if card.ratingKey <> "" and card.tmdbId = ""
        found = msPlexItems(plexGet("/library/metadata/" + card.ratingKey + "?includeGuids=1"))
        if found.count() > 0
            card.tmdbId = found[0].tmdbId
            if card.overview = ""
                plexOverview = found[0].overview
                card.overview = plexOverview
            end if
        end if
    end if
    if msHasSeerr(m.store)
        if card.tmdbId = ""
            ' The same rule as every other match: a name needs its year, and a name two titles
            ' share is left alone rather than guessed.
            hit = msMatch(seerrCards("/search?query=" + msEncode(card.title) + "&page=1", card.kind), card)
            if hit <> invalid then card.tmdbId = hit.tmdbId
        end if
        if card.tmdbId <> ""
            response = seerr("GET", "/" + mediaType + "/" + card.tmdbId)
            detail = msSeerrCard(response.data, mediaType)
            details = msSeerrDetails(response.data)
            if detail <> invalid
                card.status = detail.status
                card.downloading = detail.downloading
                card.percent = detail.percent
                if card.overview = "" then card.overview = detail.overview
                if card.year = 0 then card.year = detail.year
                if card.poster = "" then card.poster = detail.poster
                if card.ratingKey = "" then card.ratingKey = detail.ratingKey
                if card.kind = "series" then seasons = msSeerrSeasons(response.data)
                card.minutesLeft = downloadMinutesLeft(response.data)
            end if
            related = seerrCards("/" + mediaType + "/" + card.tmdbId + "/recommendations?page=1", card.kind)
        end if
    end if
    if card.ratingKey = "" and msHasPlex(m.store)
        plexType = "movie"
        number = "1"
        if card.kind = "series"
            plexType = "show"
            number = "2"
        end if
        for each section in plexSectionsOn()
            if section.kind = plexType
                items = msPlexItems(plexGet("/library/sections/" + section.id + "/all?type=" + number + "&title=" + msEncode(card.title) + "&includeGuids=1&X-Plex-Container-Start=0&X-Plex-Container-Size=20"))
                hit = msMatch(items, card)
                if hit <> invalid
                    card.ratingKey = hit.ratingKey
                    exit for
                end if
            end if
        end for
    end if
    movie = invalid
    nextUp = invalid
    lists = {}
    if card.ratingKey <> "" and msHasPlex(m.store)
        body = plexGet("/library/metadata/" + card.ratingKey + "?includeGuids=1")
        plexDetails = msPlexDetails(msArray(msMap(msMap(body).MediaContainer).Metadata)[0], serverRef())
        if card.kind = "series"
            episodes = msPlexItems(plexGet("/library/metadata/" + card.ratingKey + "/allLeaves"))
            nextUp = msNextEpisode(episodes)
            lists.nextUp = episodes
        else
            found = msPlexItems(body)
            if found.count() > 0 then movie = found[0]
            ' Gone from Plex, rather than Plex being away.
            if found.count() = 0 and not serverSilent("") then card.ratingKey = ""
        end if
        if related.count() = 0 and card.ratingKey <> "" then related = plexCards("/library/metadata/" + card.ratingKey + "/similar?count=20")
    end if
    result = {ok: true, card: card}
    ' The signed-in servers that have the movie but did not answer, for the play buttons.
    silent = {}
    if msHasPlex(m.store) and card.ratingKey <> "" and movie = invalid and serverSilent("") then silent.plex = true
    said = ""
    if others.count() > 1
        for each kind in others
            text = embyTitleFind(card, kind)
            if said = "" then said = text
        end for
        askCopiesAhead(card, copies)
    end if
    minutes = 0
    ' The last by name first, so the first one's episodes lead.
    for i = others.count() - 1 to 0 step -1
        kind = others[i]
        part = embyTitleRest(card, copies[kind], kind)
        if part.overview <> "" then said = part.overview
        episodes = msEpisodesTogether(part.episodes, episodes)
        if part.movie <> invalid then minutes = part.movie.duration \ 60
        result[lcase(kind) + "Movie"] = part.movie
        if part.movie = invalid and serverSilent(embyTag(kind)) then silent[lcase(kind)] = true
        result[lcase(kind) + "Next"] = part.nextUp
        lists[lcase(kind) + "Next"] = part.episodes
    end for
    result.silent = silent
    if plexOverview <> "" and said <> "" then card.overview = said
    ' Episode stills, 16:9, for the strip.
    for each e in episodes
        e.still = ""
        if e.thumb <> "" and msIsTaggedKey(e.ratingKey)
            kind = msKeyLabel(e.ratingKey)
            e.still = msEmbyPicture(msText(msAccount(m.store, kind).address), e.thumb, 400, kind)
        else if e.thumb <> ""
            e.still = msPlexStill(m.store.serverUri, m.store.serverToken, e.thumb)
        end if
    end for
    out = []
    for each r in related
        if out.count() < 20 and r.key <> card.key then out.push(r)
    end for
    related = out
    if card.playlistId = ""
        hit = playlistMatch(card)
        if hit <> invalid then card.playlistId = hit.playlistId
    end if
    card.badge = msBadge(card)
    if details.minutes = 0 then details.minutes = minutes
    result.append({seasons: seasons, episodes: episodes, nextUp: nextUp, movie: movie, details: msMergeDetails(details, plexDetails), related: related})
    placeButtons(result, lists, request.places)
    return result
end function

' Minutes until the request server expects the download to finish, or 0.
function downloadMinutesLeft(data as dynamic, is4k = false as boolean) as integer
    files = msArray(msSeerrDownloads(msMap(msMap(data).mediaInfo), is4k))
    if files.count() = 0 then return 0
    eta = msText(files[0].estimatedCompletionTime)
    if eta = "" then return 0
    finish = CreateObject("roDateTime")
    finish.fromISO8601String(eta)
    now = CreateObject("roDateTime")
    remaining = finish.asSeconds() - now.asSeconds()
    if remaining <= 0 then return 0
    return (remaining + 59) \ 60
end function

' Marks a title watched or not on each server that has it, or takes it off Continue Watching.
function opPlexMark(request as object) as object
    if type(request.keys) = "roArray" then return markEverywhere(request)
    if not msHasPlex(m.store) then return {ok: false}
    key = msEncode(msText(request.ratingKey))
    path = "/:/scrobble?identifier=com.plexapp.plugins.library&key=" + key
    method = "GET"
    if request.mark = "unwatched" then path = "/:/unscrobble?identifier=com.plexapp.plugins.library&key=" + key
    if request.mark = "removeContinue"
        path = "/actions/removeFromContinueWatching?ratingKey=" + key
        method = "PUT"
    end if
    response = msHttp(method, m.store.serverUri + path, plexHeaders(m.store.serverToken))
    ok = response.status >= 200 and response.status <= 299
    print "AerioTV media: plex "; request.mark; " "; response.status
    return {ok: ok, mark: request.mark}
end function

function opRequestTitle(request as object) as object
    if not requestsOn() then return {ok: false, message: ""}
    q = chr(34)
    mediaType = "movie"
    if request.kind = "series" then mediaType = "tv"
    body = "{" + q + "mediaType" + q + ":" + q + mediaType + q + "," + q + "mediaId" + q + ":" + msNumber(request.tmdbId).toStr()
    if request.kind = "series"
        numbers = []
        for each number in request.seasons
            numbers.push(number.toStr())
        end for
        body += "," + q + "seasons" + q + ":[" + numbers.join(",") + "]"
    end if
    body += "}"
    response = seerr("POST", "/request", body)
    message = "The request could not be sent. Try again."
    if response.status = 200 or response.status = 201 then message = "Request sent."
    if response.status = 202 or response.status = 409 then message = "This has already been requested."
    if response.status = 403 then message = "This account is not allowed to make that request."
    if response.status = 401 then message = "Sign in to the request server again in AerioTV Settings."
    return {ok: response.status = 200 or response.status = 201, message: message}
end function

' ---- Playback ----

' The file to play, with its intro marker.
function opItem(request as object) as object
    who = msAccountsNow(m.store)
    if msIsTaggedKey(request.ratingKey)
        result = embyPlayItem(request.ratingKey)
        result.who = who
        return result
    end if
    found = msPlexItems(plexGet("/library/metadata/" + request.ratingKey + "?includeMarkers=1"))
    if found.count() = 0 then return {ok: false, message: "Plex would not play this title. Check that this account can watch it on this server."}
    result = {ok: true, item: found[0], uri: m.store.serverUri, serverToken: m.store.serverToken, clientId: m.store.clientId, who: who}
    ' With another server set up too, its copy is kept up to date as this one plays.
    if msHasOther(m.store) then result.session = msPlaySession()
    return result
end function

function opTimeline(request as object) as object
    if type(request.who) = "roAssociativeArray" and not msStillSignedIn(request.who, m.store, "Plex") then return {ok: false}
    key = msEncode(request.ratingKey)
    path = "/:/timeline?ratingKey=" + key + "&key=" + msEncode("/library/metadata/" + request.ratingKey) + "&identifier=com.plexapp.plugins.library&state=" + request.state + "&time=" + request.position.toStr() + "000&duration=" + request.duration.toStr() + "000"
    response = msHttp("GET", m.store.serverUri + path, plexHeaders(m.store.serverToken), "", 8000)
    return {ok: response.status >= 200 and response.status <= 299}
end function

' Ends the stream Plex was converting for the player.
function opEndTranscode(request as object) as object
    if not msHasPlex(m.store) or msText(request.session) = "" then return {ok: false}
    response = msHttp("GET", m.store.serverUri + "/video/:/transcode/universal/stop?session=" + msEncode(request.session), plexHeaders(m.store.serverToken), "", 8000)
    return {ok: response.status >= 200 and response.status <= 299}
end function

' Playlist playback tells Plex what was watched, as Setup's "Update Plex from playlist playback"
' asks and Android TV does: "playing" every ten seconds and "stopped" at the end when the two copies
' are the same length, and watched once at 90 percent. The Plex copy is found once per playback and
' sent back for the next report. A report Plex does not take is held and sent later.
function opPlaylistPlayed(request as object) as object
    if msHasOther(m.store) then return playlistPlayedEverywhere(request)
    if not msHasPlex(m.store) or m.store.playlistWatch = false then return {ok: false, target: invalid}
    position = msNumber(request.position)
    duration = msNumber(request.duration)
    target = request.target
    if type(target) <> "roAssociativeArray" then target = playlistTarget(request)
    if target = invalid
        print "AerioTV media: playlist playback not in Plex"
        return {ok: false, target: {none: true}}
    end if
    if position <= 0 or duration <= 0 then return {ok: false, target: target}
    if request.state = "watched" or (request.state = "stopped" and msWatchedAt(position, duration))
        ok = sendPlexReport({server: m.store.serverId, key: target.ratingKey, position: 0, duration: target.duration, watched: "yes", at: msNow()})
        print "AerioTV media: playlist playback marked watched on Plex "; ok
        return {ok: ok, target: target, marked: true}
    end if
    ' A different cut would put Plex's position somewhere else.
    if not msSameLength(duration, target.duration) then return {ok: false, target: target}
    ok = sendPlexReport({server: m.store.serverId, key: target.ratingKey, position: position, duration: target.duration, watched: "", at: msNow(), state: request.state})
    if request.state = "stopped" then print "AerioTV media: playlist playback position sent to Plex "; ok
    return {ok: ok, target: target}
end function

' Plex's copy of the playlist movie or episode: {ratingKey, duration, offset, seenAt, viewCount}.
function playlistTarget(request as object) as dynamic
    found = invalid
    if request.kind = "episode"
        show = plexFind("show", msText(request.seriesTmdbId), msText(request.seriesTitle), 0)
        if show <> invalid then found = msPlexEpisode(msPlexItems(plexGet("/library/metadata/" + show.ratingKey + "/allLeaves")), msNumber(request.season), msNumber(request.episode))
    else
        found = plexFind("movie", msText(request.tmdbId), msText(request.title), msNumber(request.year))
    end if
    if found = invalid then return invalid
    return {ratingKey: found.ratingKey, duration: found.duration, offset: found.viewOffset, seenAt: found.seenAt, viewCount: found.viewCount}
end function

' Where Plex is in a playlist title, read when its page opens, so a newer Plex position or watched
' mark can show on this Roku.
function opPlaylistPlexState(request as object) as object
    if msHasOther(m.store) then return playlistStateEverywhere(request)
    if not msHasPlex(m.store) or m.store.playlistWatch = false then return {ok: false, key: request.key}
    flushPlexReports()
    target = playlistTarget(request)
    if target = invalid then return {ok: false, key: request.key}
    return {ok: true, key: request.key, mark: target}
end function

function msNow() as integer
    return CreateObject("roDateTime").asSeconds()
end function

' Whose reports this request sends: the accounts it was made for.
function reportsAs() as object
    if m.who <> invalid then return m.who
    return msAccountsNow(m.store)
end function

' Sends one report; if Plex does not take it, holds it for later. Once Plex answers again, sends
' what was held.
function sendPlexReport(report as object) as boolean
    who = reportsAs()
    if not msStillSignedIn(who, m.store, "Plex") then return false
    ok = deliverPlexReport(report, msText(report.state))
    ' Read now: sending may have been slow, and another report may have been held meanwhile.
    m.store = msStoreRead()
    ' Signed out meanwhile: nothing is held for, or let go of, whoever is next.
    if not msStillSignedIn(who, m.store, "Plex") then return ok
    held = msArray(m.store.pendingReports)
    if not ok
        print "AerioTV media: watch state not sent to Plex; kept for later"
        m.store = msStoreWrite({pendingReports: msPendingAdd(held, report)})
    else if held.count() > 0
        m.store = msStoreWrite({pendingReports: msPendingWithout(held, report.server, report.key)})
        flushPlexReports()
    end if
    return ok
end function

function deliverPlexReport(report as object, state as string) as boolean
    if msIsTaggedKey(report.key) then return deliverEmbyReport(report, state)
    key = msEncode(msText(report.key))
    if report.watched = "yes" or report.watched = "no"
        action = "scrobble"
        if report.watched = "no" then action = "unscrobble"
        response = msHttp("GET", m.store.serverUri + "/:/" + action + "?identifier=com.plexapp.plugins.library&key=" + key, plexHeaders(m.store.serverToken), "", 8000)
        return response.status >= 200 and response.status <= 299
    end if
    if state = "" then state = "stopped"
    return opTimeline({ratingKey: msText(report.key), state: state, position: msNumber(report.position), duration: msNumber(report.duration)}).ok
end function

' Sends what was held, unless Plex has seen the title since or it is too old.
sub flushPlexReports()
    held = msArray(m.store.pendingReports)
    if held.count() = 0 or not msHasServer(m.store) then return
    keep = []
    now = msNow()
    askHeldAhead(held, now)
    for each report in held
        tagged = msIsTaggedKey(report.key)
        done = msPendingStale(report, 0, now)
        if not done and tagged then done = not serverIsSetUp(report.key)
        if not done and not tagged then done = msText(report.server) <> m.store.serverId
        if not done
            if tagged
                items = []
                item = embyItem(report.key)
                if item <> invalid then items.push(item)
            else
                items = msPlexItems(plexGet("/library/metadata/" + msText(report.key), 6000))
            end if
            if items.count() = 0
                keep.push(report)
            else
                done = msPendingStale(report, items[0].seenAt, now) or deliverPlexReport(report, "stopped")
                if not done then keep.push(report)
            end if
        end if
    end for
    if keep.count() <> held.count()
        print "AerioTV media: sent "; held.count() - keep.count(); " held Plex reports"
        ' What was held by another report while these were on their way stays.
        m.store = msStoreWrite({pendingReports: msPendingSettle(msStoreRead().pendingReports, held, keep)})
    end if
end sub

' A title in the Plex libraries Setup has on, found by its name and matched by TMDB id or year.
function plexFind(plexType as string, tmdbId as string, title as string, year as integer) as dynamic
    number = "1"
    if plexType = "show" then number = "2"
    named = msSearchTitle(title)
    for each section in plexSectionsOn()
        if section.kind = plexType
            path = "/library/sections/" + section.id + "/all?type=" + number + "&includeGuids=1&X-Plex-Container-Start=0&X-Plex-Container-Size=50"
            ' Plex finds a title by its TMDB id first, then by name.
            if tmdbId <> ""
                found = msPlexCopy(msPlexItems(plexGet(path + "&guid=" + msEncode("tmdb://" + tmdbId))), tmdbId, title, year)
                if found <> invalid then return found
            end if
            if named <> ""
                found = msPlexCopy(msPlexItems(plexGet(path + "&title=" + msEncode(named))), tmdbId, title, year)
                if found <> invalid then return found
            end if
        end if
    end for
    return invalid
end function

' The request server's home address when Setup has one and it answers, else the address that works
' from anywhere. Checked once per task run.
function seerrBase() as string
    local = msText(m.store.seerrLocal)
    if local = "" then return m.store.seerrUrl
    if m.seerrBaseChecked <> invalid then return m.seerrBaseChecked
    response = msHttp("GET", local + "/api/v1/status", {"Accept": "application/json"}, "", 2500)
    if response.status >= 200 and response.status <= 299 then m.seerrBaseChecked = local else m.seerrBaseChecked = m.store.seerrUrl
    print "AerioTV media: request server at "; msRouteName(m.seerrBaseChecked = local)
    return m.seerrBaseChecked
end function

function msRouteName(home as boolean) as string
    if home then return "home address"
    return "main address"
end function
