' What For You, Library, search and a title page read from Emby, for MediaServerTask. Each screen's
' first questions go to every server at once (askTogether), and the reads below take the answers.

' ---- For You ----

function embyHomePaths(plexType as string) as object
    if not msHasEmby(m.store) then return []
    paths = [embyViewsPath(), embyResumePath(plexType), embyFavoritesPath()]
    if plexType = "show" then paths.push(embyNextUpPath())
    return paths
end function

' Emby's part of Continue Watching, less what was taken off it on this Roku.
function embyGoing(plexType as string) as object
    if not msHasEmby(m.store) then return []
    resume = embyItems(embyResumePath(plexType))
    upNext = []
    if plexType = "show" then upNext = embyItems(embyNextUpPath())
    items = msGoingVisible(msEmbyGoing(resume, upNext), m.store.embyHidden)
    cards = embyCards(items)
    seen = {}
    for each item in items
        if seen[msGoingKey(item)] = invalid then seen[msGoingKey(item)] = item.seenAt
    end for
    for each card in cards
        card.seenAt = msNumber(seen[card.embyKey])
    end for
    return cards
end function

' Asks for the rest of For You together: titles like the first ones watched, what is new in every
' library, and the TMDB ids suggestions need.
sub askHomeRest(seeds as object, sections as object, views as object, plexType as string)
    if not msHasEmby(m.store) then return
    plexPaths = []
    embyPaths = []
    for i = 0 to seeds.count() - 1
        seed = seeds[i]
        if i < 3 and seed.ratingKey <> ""
            plexPaths.push("/library/metadata/" + seed.ratingKey + "/similar?count=10&includeGuids=1")
            if seed.tmdbId = "" and requestsOn() then plexPaths.push("/library/metadata/" + seed.ratingKey + "?includeGuids=1")
        else if i < 3 and seed.tmdbId = "" and requestsOn()
            embyPaths.push(embyItemPath(seed.embyKey))
        end if
    end for
    for each section in sections
        if section.kind = plexType then plexPaths.push("/library/sections/" + section.id + "/recentlyAdded?X-Plex-Container-Start=0&X-Plex-Container-Size=40&includeGuids=1")
    end for
    for each view in views
        if view.kind = plexType then embyPaths.push(embyLatestPath(view.id, plexType))
    end for
    askTogether(plexPaths, embyPaths)
end sub

' Emby has favorites where Plex has a watchlist, so they stand in the same row.
function embyFavorites(kind as string) as object
    if not msHasEmby(m.store) then return []
    out = []
    for each card in embyCards(embyItems(embyFavoritesPath()))
        if card.kind = kind
            card.embyFav = true
            out.push(card)
        end if
    end for
    return out
end function

' Adds a title to Emby's favorites or takes it off, as opPlexWatch does for Plex's watchlist.
function opEmbyWatch(request as object) as object
    key = msText(request.key)
    if key = ""
        plexType = "movie"
        if request.kind = "series" then plexType = "show"
        found = embyFind(plexType, msText(request.tmdbId), msText(request.title), msNumber(request.year))
        if found <> invalid then key = found.ratingKey
    end if
    if key = "" then return {ok: false, message: ""}
    method = "DELETE"
    if request.on = true then method = "POST"
    return {ok: embySend(method, embyUserPath() + "/FavoriteItems/" + msEncode(msKeyId(key))), message: ""}
end function

' ---- Library, marks and search ----

function embyIndexPaths(plexType as string) as object
    out = []
    for each view in embyViewsOnce()
        if view.kind = plexType then out.push(embyIndexPath(view.id, plexType))
    end for
    return out
end function

' The libraries left on, read once for the whole request.
function embyViewsOnce() as object
    if m.embyViews = invalid then m.embyViews = embyViewsOn()
    return m.embyViews
end function

function embyLibrary(plexType as string) as object
    library = []
    for each path in embyIndexPaths(plexType)
        library.append(embyItems(path, 30000))
    end for
    return library
end function

' One Emby library as a source of opLibrary. Its id names the server, since a Plex library can have the
' same number.
function embySource(view as string, sort as string) as object
    source = {id: msServerKey(embyTag(), view), emby: true, offset: 0, page: 1, done: false, buffer: []}
    if sort = "ratingDesc" then source.last = true
    return source
end function

function embySourcePath(kind as string, source as object, sort as string) as string
    plexType = "movie"
    if kind = "series" then plexType = "show"
    if source.last = true then sort = "titleAsc"
    return embyLibraryPath(msKeyId(source.id), plexType, source.offset, 60, sort)
end function

' The next page of one Emby library. The answer says how many titles there are, so the last page
' needs no empty one after it. A server that is away ends its part of the list; the rest still shows.
sub embyBatch(kind as string, source as object, sort as string)
    body = embyGet(embySourcePath(kind, source, sort))
    if body = invalid then source.partial = true
    takeBatch(source, embyCards(msEmbyItems(body, embyTag())), sort, body = invalid or source.offset + 60 >= msNumber(msMap(body).TotalRecordCount))
end sub

' Whether Emby has a title a request was for.
function embyHas(card as object) as boolean
    plexType = "movie"
    if card.kind = "series" then plexType = "show"
    found = embyFind(plexType, card.tmdbId, card.title, card.year)
    return found <> invalid and (card.tmdbId = "" or found.tmdbId = card.tmdbId or found.tmdbId = "")
end function

' ---- One title ----

function cardPlexType(card as object) as string
    if card.kind = "series" then return "show"
    return "movie"
end function

' A title page's first questions, to both servers at once: the title where its key is known, else
' a search for it.
sub askTitleAhead(card as object)
    if not msHasEmby(m.store) then return
    plexPaths = []
    if card.ratingKey <> ""
        plexPaths.push("/library/metadata/" + card.ratingKey + "?includeGuids=1")
        if card.kind = "series" then plexPaths.push("/library/metadata/" + card.ratingKey + "/allLeaves")
    else
        plexPaths.push("/library/sections")
    end if
    if msText(card.embyKey) <> ""
        embyPaths = [embyItemPath(card.embyKey)]
        if card.kind = "series" then embyPaths.push(embyEpisodesPath(card.embyKey))
    else
        embyPaths = embySearchPaths(msSearchTitle(card.title), cardPlexType(card), 50)
    end if
    askTogether(plexPaths, embyPaths)
end sub

' Emby's own copy when its key is known, and what the card lacks from it. Read before the request
' server, which needs the TMDB id.
function embyTitleFirst(card as object) as dynamic
    if msText(card.embyKey) = "" or not msHasEmby(m.store) then return invalid
    item = embyItem(card.embyKey)
    if item = invalid then return invalid
    if card.tmdbId = "" then card.tmdbId = item.tmdbId
    if card.overview = "" then card.overview = item.overview
    if card.year = 0 then card.year = item.year
    if msTrue(item.favorite) then card.embyFav = true
    return item
end function

' The rest of Emby's part of the page: {movie, episodes, nextUp, overview}. Finds the copy when the card did
' not name one, by the rule every match uses.
function embyTitleRest(card as object, copy as dynamic) as object
    out = {movie: invalid, episodes: [], nextUp: invalid, overview: ""}
    if not msHasEmby(m.store) then return out
    if msText(card.embyKey) = ""
        found = msMatch(embySearch(msSearchTitle(card.title), cardPlexType(card), 50), card)
        if found = invalid then return out
        card.embyKey = found.ratingKey
        out.overview = msText(found.overview)
        if card.tmdbId = "" then card.tmdbId = found.tmdbId
    end if
    if card.kind = "series"
        out.episodes = embyEpisodes(card.embyKey)
        out.nextUp = msNextEpisode(out.episodes)
    else
        if copy = invalid then copy = embyItem(card.embyKey)
        out.movie = copy
        ' Gone from the server, rather than the server being away.
        if copy = invalid and m.silent = invalid then card.embyKey = ""
        if copy <> invalid and card.overview = "" then card.overview = copy.overview
    end if
    return out
end function

' ---- A sign-in from another device ----

' Whether this profile's Emby sign-in is the household's: accounts are not separate, or this is the
' main profile.
function embyIsShared() as boolean
    household = msHousehold()
    return household.separate <> true or msText(household.main) = msOwnSection()
end function

' Takes the profile's Emby sign-in when it is news. Nothing is asked of Emby: a screen does that when
' it needs to. The main profile's goes where the household's sign-in is; another profile's only while
' accounts are separate, into its own section.
function adoptEmby(part as dynamic, setup as object) as boolean
    if part = invalid or msOwnSection() = "" then return false
    household = msHousehold()
    if embyIsShared() and msText(household.main) <> msOwnSection() then return false
    m.store = msStoreRead()
    own = msStoreSection() = msOwnSection()
    here = msHasEmby(m.store) and (own or embyIsShared())
    at = msTime(0)
    if own or embyIsShared() then at = msTime(m.store.embyAt)
    news = msTime(part.changedAt) > at or (not here and at = 0)
    if part.removed
        if not news or not here then return false
        m.store = msStoreWrite(msSignOutChanges(m.store, "Emby", part.changedAt))
        return true
    end if
    if news
        changes = {emby: part.emby, embyAt: part.changedAt}
        if own or embyIsShared() then m.store = msStoreWrite(changes) else m.store = msStoreOwnAccount(changes)
        ' The household's request server, when it is signed in to with Emby.
        if msText(setup.seerrKind) = "Emby" and msText(setup.seerrUrl) <> "" and not msHasSeerr(m.store) then m.store = msStoreWrite({seerrUrl: setup.seerrUrl, seerrKind: "Emby"})
    end if
    ' A session another device has and this one lost is still worth taking.
    if part.seerrSession <> "" and msSeerrKind(m.store) = "Emby" and m.store.seerrUrl <> "" and m.store.seerrCookie = "" then m.store = msStoreWrite({seerrCookie: part.seerrSession})
    return news
end function

' ---- The request server, signed in to with Emby ----

' Signs in to the request server with the Emby account. Its password is sent once and never kept.
function seerrEmbySignIn(address as string, password as string) as object
    if not msHasEmby(m.store) then return {ok: false, message: "Sign in to Emby first."}
    q = chr(34)
    body = "{" + q + "username" + q + ":" + msJsonText(msText(msEmby(m.store).userName)) + "," + q + "password" + q + ":" + msJsonText(password) + "}"
    response = msHttp("POST", address + "/api/v1/auth/jellyfin", {"Accept": "application/json", "Content-Type": "application/json"}, body, 15000)
    cookie = msSessionCookie(response.headers)
    if msAnswered(response) and cookie <> ""
        m.store = msStoreWrite({seerrUrl: address, seerrCookie: cookie, seerrKind: "Emby"})
        return {ok: true}
    end if
    if response.status = 0 then return {ok: false, message: "The server cannot be reached right now."}
    ' A request server of the wrong kind refuses too; say so rather than blame the account.
    kind = msMap(msHttp("GET", address + "/api/v1/settings/public", {"Accept": "application/json"}).data).mediaServerType
    return {ok: false, message: msSeerrEmbyRefusal(msNumber(kind))}
end function

' The request server refused the session. Only Setup can renew it, since that takes the Emby
' password; it is forgotten once the server confirms it has ended.
sub seerrEmbyEnded(headers as object)
    me = msHttp("GET", seerrBase() + "/api/v1/auth/me", headers, "", 15000)
    if me.status = 401 then m.store = msStoreWrite({seerrCookie: ""})
end sub
