' Emby and Jellyfin, read: addresses, answers and the addresses of their pictures. Jellyfin grew out
' of Emby and answers in the same shapes; what is its own is in MediaServerJellyfin.brs.
' Free of nodes and requests, so the tests can run every rule. The shapes are the ones in
' tests/fixtures/media-server/emby and its jellyfin neighbour, checked against real servers (see
' their READMEs).
'
' A title becomes the same item a Plex title does (msPlexItem's shape), with keys that name
' its server, so everything after this file handles both alike.

' ---- Addresses ----

' "192.168.1.20" to "http://192.168.1.20:8096", as the servers' own apps read it: no scheme means http,
' and then no port means 8096. "" for something that is not an address.
function msEmbyAddress(typed as string) as string
    text = CreateObject("roRegex", "/+$", "").replace(typed.trim(), "")
    text = CreateObject("roRegex", "/emby$", "i").replace(text, "")
    text = CreateObject("roRegex", "/+$", "").replace(text, "")
    if text = "" or CreateObject("roRegex", "\s", "").isMatch(text) then return ""
    scheme = "http"
    at = instr(1, text, "://")
    if at > 0
        scheme = lcase(left(text, at - 1))
        text = mid(text, at + 3)
    end if
    if scheme <> "http" and scheme <> "https" then return ""
    parts = CreateObject("roRegex", "^(\[[0-9a-f:.]+\]|[a-z0-9._-]+)(:[0-9]{1,5})?(/[^?#@]*)?$", "i").match(text)
    if parts.count() = 0 then return ""
    port = msText(parts[2])
    if port = "" and at = 0 then port = ":8096"
    return scheme + "://" + lcase(parts[1]) + port + msText(parts[3])
end function

' "Home network" or "Away from home", from the address alone: these servers have no relay to name.
function msEmbyRoute(address as string) as string
    host = msHostOf(address)
    home = host = "localhost" or right(host, 6) = ".local"
    if CreateObject("roRegex", "^(10\.|127\.|192\.168\.|169\.254\.|172\.(1[6-9]|2[0-9]|3[01])\.)[0-9.]+$", "").isMatch(host) then home = true
    if CreateObject("roRegex", "^\[(::1\]|fe[89ab][0-9a-f]:|f[cd][0-9a-f]{2}:)", "i").isMatch(host) then home = true
    if home then return "Home network"
    return "Away from home"
end function

' ---- Answers about the server and its users ----

' {id, name} from /System/Info/Public, or invalid when that is not such a server.
function msEmbyInfo(body as dynamic, kind = "Emby" as string) as dynamic
    data = msMap(body)
    if msText(data.Id) = "" then return invalid
    return {id: msText(data.Id), name: msEmbyName(data.ServerName, kind)}
end function

' A server's own name, or what it is when it has none.
function msEmbyName(value as dynamic, kind = "Emby" as string) as string
    name = msText(value)
    if name = "" then return kind
    return name
end function

' The users a server shows on its sign-in screen.
function msEmbyUsers(body as dynamic) as object
    out = []
    for each raw in msArray(body)
        user = msMap(raw)
        if msText(user.Id) <> "" and msText(user.Name) <> "" then out.push({id: msText(user.Id), name: msText(user.Name), hasPassword: msTrue(user.HasPassword)})
    end for
    return out
end function

' What a sign-in returned: {token, userId, userName, serverId}, or invalid.
function msEmbySignedIn(body as dynamic) as dynamic
    data = msMap(body)
    user = msMap(data.User)
    serverId = msText(data.ServerId)
    if serverId = "" then serverId = msText(user.ServerId)
    if msText(data.AccessToken) = "" or msText(user.Id) = "" or serverId = "" then return invalid
    return {token: msText(data.AccessToken), userId: msText(user.Id), userName: msText(user.Name), serverId: serverId}
end function

' Movie and show libraries only, in the shape msPlexSections gives.
function msEmbyViews(body as dynamic) as object
    out = []
    for each raw in msArray(msMap(body).Items)
        view = msMap(raw)
        kind = ""
        if lcase(msText(view.CollectionType)) = "movies" then kind = "movie"
        if lcase(msText(view.CollectionType)) = "tvshows" then kind = "show"
        if kind <> "" and msText(view.Id) <> "" then out.push({id: msText(view.Id), title: msText(view.Name), kind: kind})
    end for
    return out
end function

' The libraries left on; chosen is what Setup or another device chose, or nothing for all of them.
function msEmbyViewsOn(views as object, chosen as dynamic) as object
    if type(chosen) <> "roArray" then return views
    kept = msKeySet(chosen)
    out = []
    for each view in views
        if kept.doesExist(view.id) then out.push(view)
    end for
    return out
end function

' The choice after one library is switched: a list, or invalid when all of them are on.
function msEmbyViewsToggle(views as object, chosen as dynamic, id as string) as dynamic
    out = []
    for each view in views
        keep = msEmbyViewsOn([view], chosen).count() = 1
        if view.id = id then keep = not keep
        if keep then out.push(view.id)
    end for
    if out.count() = views.count() then return invalid
    return msTextList(out)
end function

' ---- Titles ----

' Emby counts in ticks, 10,000 to a millisecond.
function msEmbySeconds(ticks as dynamic) as integer
    return msNumber(msTime(ticks) \ 10000000)
end function

' Unix seconds of an ISO 8601 date; 0 when there is none, or for Emby's "never" in the year 1.
function msEmbyDate(value as dynamic) as integer
    text = msText(value)
    if len(text) < 19 or left(text, 4).toInt() < 1970 then return 0
    stamp = CreateObject("roDateTime")
    stamp.fromISO8601String(left(text, 19) + "Z")
    seconds = stamp.asSeconds()
    if seconds < 0 then return 0
    return seconds
end function

function msEmbyImage(id as string, tag as string) as string
    if id = "" or tag = "" then return ""
    return "/Items/" + msEncode(id) + "/Images/Primary?tag=" + msEncode(tag)
end function

function msEmbyTmdbId(ids as dynamic) as string
    known = msMap(ids)
    for each name in known
        if lcase(name) = "tmdb" then return msText(known[name]).trim()
    end for
    return ""
end function

' Whether this Roku can play the file as it is, by msPlexPlayable's rule.
function msEmbyPlayable(source as object) as boolean
    media = {videoCodec: "", audioCodec: ""}
    for each raw in msArray(source.MediaStreams)
        stream = msMap(raw)
        if msText(stream.Type) = "Video" and media.videoCodec = "" then media.videoCodec = msText(stream.Codec)
        if msText(stream.Type) = "Audio" and media.audioCodec = "" then media.audioCodec = msText(stream.Codec)
    end for
    return msPlexPlayable(media, {container: msEmbyContainer(source)})
end function

' Emby can name a container by several names at once ("mov,mp4,m4a").
function msEmbyContainer(source as object) as string
    return msText(lcase(msText(source.Container)).split(",")[0])
end function

' One title in msPlexItem's shape. tag is the server's, and goes in front of every key.
function msEmbyItem(raw as dynamic, tag as string) as dynamic
    data = msMap(raw)
    id = msText(data.Id)
    plexType = ""
    if msText(data.Type) = "Movie" then plexType = "movie"
    if msText(data.Type) = "Series" then plexType = "show"
    if msText(data.Type) = "Episode" then plexType = "episode"
    if plexType = "" or id = "" or msText(data.Name) = "" then return invalid
    user = msMap(data.UserData)
    out = {ratingKey: msServerKey(tag, id), plexType: plexType, title: msText(data.Name), year: msNumber(data.ProductionYear), tmdbId: msEmbyTmdbId(data.ProviderIds), overview: msText(data.Overview), thumb: msEmbyImage(id, msText(msMap(data.ImageTags).Primary)), viewOffset: 0, viewCount: 0, seenAt: msEmbyDate(user.LastPlayedDate), duration: msEmbySeconds(data.RunTimeTicks), partKey: "", direct: false, container: "", season: 0, episode: 0, showKey: "", showTitle: "", showThumb: "", rating: 0.0, airDate: "", addedAt: msEmbyDate(data.DateCreated), intro: msEmbyIntro(data)}
    if msTrue(user.IsFavorite) then out.favorite = true
    if msTrue(user.Played)
        ' A watched title is not part way.
        out.viewCount = msNumber(user.PlayCount)
        if out.viewCount < 1 then out.viewCount = 1
    else
        out.viewOffset = msEmbySeconds(user.PlaybackPositionTicks)
    end if
    if plexType = "episode"
        out.season = msNumber(data.ParentIndexNumber)
        out.episode = msNumber(data.IndexNumber)
        out.showKey = msServerKey(tag, msText(data.SeriesId))
        out.showTitle = msText(data.SeriesName)
        out.showThumb = msEmbyImage(msText(data.SeriesId), msText(data.SeriesPrimaryImageTag))
    end if
    source = msMap(msArray(data.MediaSources)[0])
    if source.count() > 0
        out.partKey = "/Videos/" + msEncode(id) + "/stream?Static=true"
        if msText(source.Id) <> "" then out.partKey += "&MediaSourceId=" + msEncode(msText(source.Id))
        out.container = msEmbyContainer(source)
        out.direct = msEmbyPlayable(source)
    end if
    return out
end function

function msEmbyIntro(data as object) as dynamic
    from = -1
    finish = -1
    for each raw in msArray(data.Chapters)
        chapter = msMap(raw)
        if msText(chapter.MarkerType) = "IntroStart" and from < 0 then from = msEmbySeconds(chapter.StartPositionTicks)
        if msText(chapter.MarkerType) = "IntroEnd" and finish < 0 then finish = msEmbySeconds(chapter.StartPositionTicks)
    end for
    if from < 0 or finish <= from then return invalid
    return {start: from, finish: finish}
end function

' The titles in an answer: {Items: [...]}, or the bare list "latest" answers with.
function msEmbyItems(body as dynamic, tag as string) as object
    out = []
    list = body
    if type(body) <> "roArray" then list = msMap(body).Items
    for each raw in msArray(list)
        item = msEmbyItem(raw, tag)
        if item <> invalid then out.push(item)
    end for
    return out
end function

' Every episode of a show in season and episode order.
function msEmbyEpisodes(body as dynamic, tag as string) as object
    out = []
    for each item in msEmbyItems(body, tag)
        if item.plexType = "episode"
            item.order = item.season * 10000 + item.episode
            out.push(item)
        end if
    end for
    out.sortBy("order")
    return out
end function

' Continue Watching: what is part way, newest first, then the episodes up next. A server can list an
' up next episode in both, so each shows once.
function msEmbyGoing(resume as object, nextUp as object) as object
    started = []
    started.append(resume)
    started.sortBy("seenAt", "r")
    out = []
    seen = {}
    for each list in [started, nextUp]
        for each item in list
            if seen[item.ratingKey] = invalid
                seen[item.ratingKey] = true
                out.push(item)
            end if
        end for
    end for
    return out
end function

' ---- Pictures ----

' A picture scaled by the server. Both give pictures without a sign-in, so there is no token here.
function msEmbyPicture(address as string, thumb as string, width as integer, kind = "Emby" as string) as string
    if address = "" or thumb = "" then return ""
    return msServerRoot(kind, address) + thumb + "&MaxWidth=" + width.toStr() + "&Quality=90"
end function

' A card for a title, as msPlexCard makes one. An episode stands for its show.
function msEmbyCard(item as object, address as string) as object
    card = msPlexCard(item, {uri: "", token: ""})
    thumb = item.thumb
    if item.plexType = "episode" then thumb = item.showThumb
    kind = msKeyLabel(card.ratingKey)
    card.poster = msEmbyPicture(address, thumb, 240, kind)
    tagged = card.ratingKey
    card[msKeyField(kind)] = tagged
    card.ratingKey = ""
    if msTrue(item.favorite) then card.embyFav = true
    if left(card.key, 5) = "plex:" then card.key = tagged
    return card
end function

function msEmbyLogin(userName as string, password as string) as string
    q = chr(34)
    return "{" + q + "Username" + q + ":" + msJsonText(userName) + "," + q + "Pw" + q + ":" + msJsonText(password) + "}"
end function

' ---- Finding a server and Emby Connect ----

' One reply to "who is EmbyServer?" or "Who is JellyfinServer?" on the home network: {id, name,
' address}, or invalid.
function msEmbyFound(text as string, kind = "Emby" as string) as dynamic
    if left(text.trim(), 1) <> "{" then return invalid
    data = msMap(ParseJson(text))
    address = msEmbyAddress(msText(data.Address))
    if msText(data.Id) = "" or address = "" then return invalid
    return {id: msText(data.Id), name: msEmbyName(data.Name, kind), address: address}
end function

' Emby Connect's code for emby.media/pin.
function msEmbyPin(body as dynamic) as dynamic
    data = msMap(body)
    if msText(data.Pin) = "" or msText(data.DeviceId) = "" then return invalid
    return {code: msText(data.Pin), deviceId: msText(data.DeviceId)}
end function

' "waiting", "confirmed" or "expired". No answer is waiting: the person may still be typing.
function msEmbyPinState(body as dynamic) as string
    data = msMap(body)
    if msTrue(data.IsExpired) then return "expired"
    if msTrue(data.IsConfirmed) then return "confirmed"
    return "waiting"
end function

' The Emby Connect account behind a code. Used once to join a server; never kept.
function msEmbyConnectAccount(body as dynamic) as dynamic
    data = msMap(body)
    if msText(data.UserId) = "" or msText(data.AccessToken) = "" then return invalid
    return {userId: msText(data.UserId), token: msText(data.AccessToken)}
end function

' The servers that account can use, each with the addresses to try: at home first, then away.
function msEmbyConnectServers(body as dynamic) as object
    out = []
    for each raw in msArray(body)
        data = msMap(raw)
        addresses = []
        for each typed in [data.LocalAddress, data.Url]
            address = msEmbyAddress(msText(typed))
            if address <> "" and msText(addresses[0]) <> address then addresses.push(address)
        end for
        if msText(data.SystemId) <> "" and msText(data.AccessKey) <> "" and addresses.count() > 0 then out.push({id: msText(data.SystemId), name: msEmbyName(data.Name), addresses: addresses, key: msText(data.AccessKey)})
    end for
    return out
end function

' The server's own user and token for an Emby Connect account.
function msEmbyExchanged(body as dynamic) as dynamic
    data = msMap(body)
    if msText(data.LocalUserId) = "" or msText(data.AccessToken) = "" then return invalid
    return {userId: msText(data.LocalUserId), token: msText(data.AccessToken)}
end function

' ---- The request server ----

' The kind of server a request server says it uses (mediaServerType), or "" when it does not say.
function msSeerrUses(mediaServerType as integer) as string
    if mediaServerType = 1 then return "Plex"
    if mediaServerType = 2 then return "Jellyfin"
    if mediaServerType = 3 then return "Emby"
    return ""
end function

' Why a request server refused a sign-in with this kind of account, from the kind of server it says
' it uses.
function msSeerrRefusal(mediaServerType as integer, kind = "Emby" as string) as string
    uses = msSeerrUses(mediaServerType)
    if uses = kind then return "The server did not accept this " + kind + " account."
    if uses = "Plex" then return "This request server uses Plex. Sign in to Plex to use it."
    if uses <> "" then return "This request server uses " + uses + ", not " + kind + "."
    if mediaServerType = 4 then return "Finish setting up the request server first."
    return "This request server cannot sign in with " + kind + ". It needs Seerr or Jellyseerr."
end function
