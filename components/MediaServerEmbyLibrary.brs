' What For You, Library, search and a title page read from Emby and Jellyfin, for MediaServerTask.
' Each screen's first questions go to every server at once (askTogether), and the reads below take
' the answers. kind is "Emby" or "Jellyfin".

' ---- For You ----

function embyHomePaths(plexType as string, kind = "Emby" as string) as object
    if not msHasAccount(m.store, kind) then return []
    paths = [embyViewsPath(kind), embyResumePath(plexType, kind), embyFavoritesPath(kind)]
    if plexType = "show" then paths.push(embyNextUpPath(kind))
    return paths
end function

function homePathsAll(plexType as string) as object
    out = {}
    for each kind in msOthersOn(m.store)
        out[kind] = embyHomePaths(plexType, kind)
    end for
    return out
end function

' That server's part of Continue Watching, less what was taken off it on this Roku.
function embyGoing(plexType as string, kind = "Emby" as string) as object
    if not msHasAccount(m.store, kind) then return []
    resume = embyItems(embyResumePath(plexType, kind), kind)
    upNext = []
    if plexType = "show" then upNext = embyItems(embyNextUpPath(kind), kind)
    items = msGoingVisible(msEmbyGoing(resume, upNext), m.store[lcase(kind) + "Hidden"])
    cards = embyCards(items)
    seen = {}
    for each item in items
        if seen[msGoingKey(item)] = invalid then seen[msGoingKey(item)] = item.seenAt
    end for
    for each card in cards
        card.seenAt = msNumber(seen[msTaggedKey(card)])
    end for
    return cards
end function

' Asks for the rest of For You together: titles like the first ones watched, what is new in every
' library, and the TMDB ids suggestions need.
sub askHomeRest(seeds as object, sections as object, views as object, plexType as string)
    if not msHasOther(m.store) then return
    plexPaths = []
    others = {Emby: [], Jellyfin: []}
    for i = 0 to seeds.count() - 1
        seed = seeds[i]
        if i < 3 and seed.ratingKey <> ""
            plexPaths.push("/library/metadata/" + seed.ratingKey + "/similar?count=10&includeGuids=1")
            if seed.tmdbId = "" and requestsOn() then plexPaths.push("/library/metadata/" + seed.ratingKey + "?includeGuids=1")
        else if i < 3 and seed.tmdbId = "" and requestsOn()
            key = msTaggedKey(seed)
            if key <> "" then others[msKeyLabel(key)].push(embyItemPath(key))
        end if
    end for
    for each section in sections
        if section.kind = plexType then plexPaths.push("/library/sections/" + section.id + "/recentlyAdded?X-Plex-Container-Start=0&X-Plex-Container-Size=40&includeGuids=1")
    end for
    for each view in views
        if view.kind = plexType then others[view.server].push(embyLatestPath(view.id, plexType, view.server))
    end for
    askTogether(plexPaths, others)
end sub

' These servers have favorites where Plex has a watchlist, so they stand in the same row. embyFav on
' a card says it is a favorite on either.
function embyFavorites(cardKind as string, kind = "Emby" as string) as object
    if not msHasAccount(m.store, kind) then return []
    out = []
    ' One taken off here that the server has not heard about yet stays off.
    off = {}
    for each change in msArray(m.store.pendingFavorites)
        if change.on <> true then off[msText(change.key)] = true
    end for
    for each card in embyCards(embyItems(embyFavoritesPath(kind), kind))
        if card.kind = cardKind and not off.doesExist(msTaggedKey(card))
            card.embyFav = true
            out.push(card)
        end if
    end for
    return out
end function

' Adds a title to each server's favorites or takes it off, as opPlexWatch does for Plex's watchlist.
' key and jellyfinKey are the copies the card knows; the others are looked for by name.
function opEmbyWatch(request as object) as object
    keys = {Emby: msText(request.key), Jellyfin: msText(request.jellyfinKey)}
    plexType = "movie"
    if request.kind = "series" then plexType = "show"
    title = msText(request.title)
    ask = {}
    for each kind in msOthersOn(m.store)
        if keys[kind] = "" then ask[kind] = embySearchPaths(msSearchTitle(title), plexType, 50, kind)
    end for
    askTogether([], ask)
    lists = []
    changes = []
    for each kind in msOthersOn(m.store)
        key = keys[kind]
        if key = ""
            found = embyFind(plexType, msText(request.tmdbId), title, msNumber(request.year), kind)
            if found <> invalid then key = found.ratingKey
        end if
        if key <> ""
            lists.push([favoriteStep(kind, key, request.on = true)])
            changes.push({server: embyTag(kind), key: key, on: request.on = true})
        end if
    end for
    ok = lists.count() > 0
    who = reportsAs()
    sent = sendSteps(lists)
    m.store = msStoreRead()
    held = msArray(m.store.pendingFavorites)
    for i = 0 to sent.count() - 1
        ' What a server did not take is sent again before its favorites are next shown.
        ' Signed out meanwhile, it is not the next person's.
        if msStillSignedIn(who, m.store, msKeyLabel(changes[i].key))
            if sent[i] then held = msPendingWithout(held, changes[i].server, changes[i].key) else held = msPendingAdd(held, changes[i])
        end if
        if not sent[i] then ok = false
    end for
    if held.count() > 0 or msArray(m.store.pendingFavorites).count() > 0 then m.store = msStoreWrite({pendingFavorites: held})
    return {ok: ok, message: ""}
end function

function favoriteStep(kind as string, key as string, isOn as boolean) as object
    method = "DELETE"
    if isOn then method = "POST"
    return embyStep(method, msMarkPath(kind, msText(msAccount(m.store, kind).userId), "FavoriteItems", msKeyId(key)), "", kind)
end function

' Sends the favorite changes a server did not take, to the servers that answered this request.
sub sendHeldFavorites()
    held = msArray(m.store.pendingFavorites)
    if held.count() = 0 then return
    lists = []
    for each change in held
        kind = msKeyLabel(msText(change.key))
        if msHasAccount(m.store, kind) and embyTag(kind) = msText(change.server) and not serverAway(embyTag(kind)) then lists.push([favoriteStep(kind, msText(change.key), change.on = true)]) else lists.push([])
    end for
    sent = sendSteps(lists)
    kept = []
    for i = 0 to held.count() - 1
        ' Another server's sign-in, or none, takes nothing: only an away server's wait for it.
        away = lists[i].count() = 0 and serverAway(msText(held[i].server))
        if (lists[i].count() > 0 and not sent[i]) or away then kept.push(held[i])
    end for
    m.store = msStoreWrite({pendingFavorites: msPendingSettle(msStoreRead().pendingFavorites, held, kept)})
end sub

' ---- Library, marks and search ----

function embyIndexPaths(plexType as string, kind = "Emby" as string) as object
    out = []
    for each view in embyViewsOnce()
        if view.kind = plexType and view.server = kind then out.push(embyIndexPath(view.id, plexType, kind))
    end for
    return out
end function

' Those paths on each server a caller wants to read.
function indexPathsAll(plexType as string, kinds as object) as object
    out = {}
    for each kind in kinds
        out[kind] = embyIndexPaths(plexType, kind)
    end for
    return out
end function

function viewPathsAll() as object
    out = {}
    for each kind in msOthersOn(m.store)
        out[kind] = [embyViewsPath(kind)]
    end for
    return out
end function

' The libraries left on, on every server but Plex, each naming its server; read once for the whole
' request.
function embyViewsOnce() as object
    if m.embyViews = invalid
        m.embyViews = []
        for each kind in msOthersOn(m.store)
            for each view in embyViewsOn(kind)
                view.server = kind
                m.embyViews.push(view)
            end for
        end for
    end if
    return m.embyViews
end function

function embyLibrary(plexType as string, kind = "Emby" as string) as object
    library = []
    for each path in embyIndexPaths(plexType, kind)
        library.append(embyItems(path, kind, 30000))
    end for
    return library
end function

' One Emby or Jellyfin library as a source of opLibrary. Its id names the server, since two servers'
' libraries can have the same number.
function embySource(view as string, sort as string, kind = "Emby" as string) as object
    source = {id: msServerKey(embyTag(kind), view), emby: true, offset: 0, page: 1, done: false, buffer: []}
    if sort = "ratingDesc" then source.last = true
    return source
end function

function embySourcePath(kind as string, source as object, sort as string) as string
    plexType = "movie"
    if kind = "series" then plexType = "show"
    if source.last = true then sort = "titleAsc"
    return embyLibraryPath(msKeyId(source.id), plexType, source.offset, 60, sort, msKeyLabel(source.id))
end function

' The next page of one Emby or Jellyfin library. The answer says how many titles there are, so the last page
' needs no empty one after it. A server that is away ends its part of the list; the rest still shows.
sub embyBatch(kind as string, source as object, sort as string)
    server = msKeyLabel(source.id)
    body = embyGet(embySourcePath(kind, source, sort), server)
    if body = invalid then source.partial = true
    takeBatch(source, embyCards(msEmbyItems(body, embyTag(server))), sort, body = invalid or source.offset + 60 >= msNumber(msMap(body).TotalRecordCount))
end sub

' Whether the request server's own media server has a title a request was for.
function embyHas(card as object, kind = "Emby" as string) as boolean
    plexType = "movie"
    if card.kind = "series" then plexType = "show"
    found = embyFind(plexType, card.tmdbId, card.title, card.year, kind)
    return found <> invalid and (card.tmdbId = "" or found.tmdbId = card.tmdbId or found.tmdbId = "")
end function

' ---- One title ----

function cardPlexType(card as object) as string
    if card.kind = "series" then return "show"
    return "movie"
end function

' A title page's first questions, to every server at once: the title where its key is known, else a
' search for it.
sub askTitleAhead(card as object)
    if not msHasOther(m.store) then return
    plexPaths = []
    if card.ratingKey <> ""
        plexPaths.push("/library/metadata/" + card.ratingKey + "?includeGuids=1")
        if card.kind = "series" then plexPaths.push("/library/metadata/" + card.ratingKey + "/allLeaves")
    else
        plexPaths.push("/library/sections")
    end if
    others = {}
    for each kind in msOthersOn(m.store)
        key = msText(card[msKeyField(kind)])
        if key = ""
            others[kind] = embySearchPaths(msSearchTitle(card.title), cardPlexType(card), 50, kind)
        else
            others[kind] = [embyItemPath(key)]
            if card.kind = "series" then others[kind].push(embyEpisodesPath(key))
        end if
    end for
    askTogether(plexPaths, others)
end sub

' That server's own copy when its key is known, and what the card lacks from it. Read before the
' request server, which needs the TMDB id.
function embyTitleFirst(card as object, kind = "Emby" as string) as dynamic
    if msText(card[msKeyField(kind)]) = "" or not msHasAccount(m.store, kind) then return invalid
    item = embyItem(card[msKeyField(kind)])
    if item = invalid then return invalid
    if card.tmdbId = "" then card.tmdbId = item.tmdbId
    if card.overview = "" then card.overview = item.overview
    if card.year = 0 then card.year = item.year
    if msTrue(item.favorite) then card.embyFav = true
    return item
end function

' Finds that server's copy when the card did not name one, by the rule every match uses. Returns what
' the server says of it, or "".
function embyTitleFind(card as object, kind = "Emby" as string) as string
    if msText(card[msKeyField(kind)]) <> "" or not msHasAccount(m.store, kind) then return ""
    found = msMatch(embySearch(msSearchTitle(card.title), cardPlexType(card), 50, kind), card)
    if found = invalid then return ""
    card[msKeyField(kind)] = found.ratingKey
    if card.tmdbId = "" then card.tmdbId = found.tmdbId
    return msText(found.overview)
end function

' With two of these servers, the copies just found are read from both at once. read holds the ones
' already known.
sub askCopiesAhead(card as object, read as object)
    ask = {}
    for each kind in msOthersOn(m.store)
        key = msText(card[msKeyField(kind)])
        if key <> "" and read[kind] = invalid
            if card.kind = "series" then ask[kind] = [embyEpisodesPath(key)] else ask[kind] = [embyItemPath(key)]
        end if
    end for
    askTogether([], ask)
end sub

' The rest of that server's part of the page: {movie, episodes, nextUp, overview}.
function embyTitleRest(card as object, copy as dynamic, kind = "Emby" as string) as object
    out = {movie: invalid, episodes: [], nextUp: invalid, overview: ""}
    if not msHasAccount(m.store, kind) then return out
    field = msKeyField(kind)
    out.overview = embyTitleFind(card, kind)
    if msText(card[field]) = "" then return out
    if card.kind = "series"
        out.episodes = embyEpisodes(card[field])
        out.nextUp = msNextEpisode(out.episodes)
    else
        if copy = invalid then copy = embyItem(card[field])
        out.movie = copy
        ' Gone from the server, rather than the server being away.
        if copy = invalid and not serverSilent(embyTag(kind)) then card[field] = ""
        if copy <> invalid and card.overview = "" then card.overview = copy.overview
    end if
    return out
end function

' ---- A sign-in from another device ----

' Whether this profile's sign-in is the household's: accounts are not separate, or this is the
' main profile.
function embyIsShared() as boolean
    household = msHousehold()
    return household.separate <> true or msText(household.main) = msOwnSection()
end function

' Takes the profile's Emby or Jellyfin sign-in when it is news. Nothing is asked of that server: a
' screen does that when it needs to. The main profile's goes where the household's sign-in is; another profile's only while
' accounts are separate, into its own section.
function adoptEmby(part as dynamic, setup as object, kind = "Emby" as string) as boolean
    if part = invalid or msOwnSection() = "" then return false
    household = msHousehold()
    if embyIsShared() and msText(household.main) <> msOwnSection() then return false
    m.store = msStoreRead()
    own = msStoreSection() = msOwnSection()
    here = msHasAccount(m.store, kind) and (own or embyIsShared())
    at = msTime(0)
    if own or embyIsShared() then at = msTime(m.store[lcase(kind) + "At"])
    news = msTime(part.changedAt) > at or (not here and at = 0)
    if part.removed
        if not news or not here then return false
        m.store = msStoreWrite(msSignOutChanges(m.store, kind, part.changedAt))
        return true
    end if
    if news
        changes = {}
        changes[lcase(kind)] = part.account
        changes[lcase(kind) + "At"] = part.changedAt
        if own or embyIsShared()
            if msSignedInAs(m.store, kind) <> msSignedInAs(changes, kind) then changes.append(msLetGo(m.store, kind))
            m.store = msStoreWrite(changes)
        else
            m.store = msStoreOwnAccount(changes)
        end if
        ' The household's request server, when it is signed in to with this account.
        if msText(setup.seerrKind) = kind and msText(setup.seerrUrl) <> "" and not msHasSeerr(m.store) then m.store = msStoreWrite({seerrUrl: setup.seerrUrl, seerrKind: kind})
    end if
    ' A session another device has and this one lost is still worth taking.
    if part.seerrSession <> "" and msSeerrKind(m.store) = kind and m.store.seerrUrl <> "" and m.store.seerrCookie = "" then m.store = msStoreWrite({seerrCookie: part.seerrSession})
    return news
end function

' ---- The request server, signed in to with Emby or Jellyfin ----

' Signs in to the request server with that server's account. Its password is sent once and never kept.
' Both kinds of server go through the request server's "jellyfin" sign-in.
function seerrEmbySignIn(address as string, password as string, kind = "Emby" as string) as object
    if not msHasAccount(m.store, kind) then return {ok: false, message: "Sign in to " + kind + " first."}
    q = chr(34)
    body = "{" + q + "username" + q + ":" + msJsonText(msText(msAccount(m.store, kind).userName)) + "," + q + "password" + q + ":" + msJsonText(password) + "}"
    response = msHttp("POST", address + "/api/v1/auth/jellyfin", {"Accept": "application/json", "Content-Type": "application/json"}, body, 15000)
    cookie = msSessionCookie(response.headers)
    if msAnswered(response) and cookie <> ""
        m.store = msStoreWrite({seerrUrl: address, seerrCookie: cookie, seerrKind: kind})
        return {ok: true}
    end if
    if response.status = 0 then return {ok: false, message: "The server cannot be reached right now."}
    ' A request server of the wrong kind refuses too; say so rather than blame the account.
    return {ok: false, message: msSeerrRefusal(seerrServerType(address), kind)}
end function

' The kind of media server a request server says it uses, as its own number.
function seerrServerType(address as string) as integer
    return msNumber(msMap(msHttp("GET", address + "/api/v1/settings/public", {"Accept": "application/json"}).data).mediaServerType)
end function

' The request server refused the session. Only Setup can renew it, since that takes the
' account's password; it is forgotten once the server confirms it has ended.
sub seerrEmbyEnded(headers as object)
    if seerrSessionGone(headers) then m.store = msStoreWrite({seerrCookie: ""})
end sub

function seerrSessionGone(headers as object) as boolean
    status = msHttp("GET", seerrBase() + "/api/v1/auth/me", headers, "", 15000).status
    return status = 401 or status = 403
end function
