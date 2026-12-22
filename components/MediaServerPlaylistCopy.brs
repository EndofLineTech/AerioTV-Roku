' The playlist's copy of a media server's title, for MediaServerTask: found when the title plays, so
' its saved place on this Roku moves along, and compared with the servers' on For You and on a title's
' page. The rules are in source/MediaServerWatch.brs.

' A movie or show as its server names it, with its TMDB id.
function serverTitle(key as string) as dynamic
    if key = "" then return invalid
    if msIsTaggedKey(key) then return embyItem(key)
    return msPlexItems(plexGet("/library/metadata/" + key + "?includeGuids=1"))[0]
end function

' The playlist's movie or episode for the server title being played: {op, play, item, playlistId}.
' item is opItem's. Asked once per playback; nothing is found when Setup keeps the two apart.
function opPlaylistCopy(request as object) as object
    failed = {ok: false, play: request.play}
    item = request.item
    if m.store.playlistWatch = false or type(item) <> "roAssociativeArray" then return failed
    if m.top.playlist = invalid or msText(m.top.playlist.baseUrl) = "" then return failed
    kind = "movie"
    if item.plexType = "episode"
        kind = "series"
        if msNumber(item.episode) <= 0 then return failed
    end if
    id = msText(request.playlistId)
    if id = ""
        ' An episode carries only its show's name, and Plex gives a title to play without its ids.
        title = item
        if kind = "series"
            title = serverTitle(msText(item.showKey))
        else if msText(item.tmdbId) = "" and not msIsTaggedKey(item.ratingKey)
            title = serverTitle(item.ratingKey)
        end if
        if title = invalid then return failed
        id = playlistIdOf(kind, title)
    end if
    if id = "" then return failed
    found = playlistItem(kind, id, msNumber(item.season), msNumber(item.episode))
    if found = invalid then return failed
    copy = {}
    for each name in ["id", "uuid", "key", "kind", "title", "season", "episode", "seriesId", "seriesTitle"]
        if found[name] <> invalid then copy[name] = found[name]
    end for
    if kind = "series" and msText(copy.seriesTitle) = "" then copy.seriesTitle = left(msText(item.showTitle), 120)
    print "AerioTV media: also keeping the playlist's copy"
    return {ok: true, play: request.play, item: copy}
end function

' The playlist's id for a title. By name alone only when a single one has it and nothing says it is
' another title.
function playlistIdOf(kind as string, title as object) as string
    name = CreateObject("roRegex", "\s*\([0-9]{4}\)\s*$", "").replace(msText(title.title), "")
    cards = playlistCards(kind, name)
    hit = msMatch(cards, title)
    if hit <> invalid then return hit.playlistId
    named = []
    for each card in cards
        other = msText(card.tmdbId) <> "" and msText(title.tmdbId) <> "" and card.tmdbId <> title.tmdbId
        if not other and msPlexCopy([card], "", msText(title.title), msNumber(title.year)) <> invalid then named.push(card)
    end for
    if named.count() <> 1 then return ""
    return named[0].playlistId
end function

' A playlist movie, or a show's episode by its numbers, as the playlist's own pages read it.
function playlistItem(kind as string, id as string, season as integer, episode as integer) as dynamic
    source = m.top.playlist
    if source.xtream = true
        action = "get_vod_info"
        if kind = "series" then action = "get_series_info"
        url = xtreamVodApiUrl(source.baseUrl, source.username, source.password, action, id)
        if url = "" then return invalid
        data = xtreamIndexGet(url)
        if kind = "movie" then return xtreamVodDetail(data, "movie", id, msText(source.scope))
        for page = 1 to 31
            batch = xtreamVodEpisodes(data, id, page, msText(source.scope))
            found = episodeIn(batch.items, season, episode)
            if found <> invalid or batch.next = "" then return found
        end for
        return invalid
    end if
    readyPlaylist()
    m.clock.mark()
    if kind = "movie" then return vodNormalize(requestJson(m.base + "/api/vod/movies/" + id + "/"), "movie")
    return playlistEpisode(id, season, episode)
end function

function episodeIn(items as object, season as integer, episode as integer) as dynamic
    for each item in items
        if msNumber(item.season) = season and msNumber(item.episode) = episode then return item
    end for
    return invalid
end function

' The episodes come in order, sixty at a time, so reading stops at the one wanted or past it.
function playlistEpisode(seriesId as string, season as integer, episode as integer) as dynamic
    path = m.base + "/api/vod/episodes/?ordering=season_number%2Cepisode_number&series=" + seriesId
    for page = 1 to 20
        if m.top.cancelRequested then return invalid
        m.clock.mark()
        url = path + "&page_size=60&page=" + page.toStr()
        batch = vodPage(requestJson(url), "episode", m.base, 60)
        if page = 1 and batch.ok and batch.items.count() = 0
            ' A show nobody opened yet: the playlist server reads its episodes when asked.
            if not vodHydrateEpisodes(seriesId, path + "&page_size=20&page=1", "").ok then return invalid
            m.clock.mark()
            batch = vodPage(requestJson(url), "episode", m.base, 60)
        end if
        if not batch.ok or batch.items.count() = 0 then return invalid
        found = episodeIn(batch.items, season, episode)
        if found <> invalid or batch.next = "" then return found
        last = batch.items[batch.items.count() - 1]
        if msEpisodeAfter({season: msNumber(last.season), episode: msNumber(last.episode)}, {season: season, episode: episode}) then return invalid
    end for
    return invalid
end function

' ---- For You ----

' Continue Watching from the servers and the playlist, each title once: {server, playlist}. A title
' on both is the server's card at the later place, except a show whose playlist episode is the newer.
function goingOnce(onDeck as object, playlist as object) as object
    server = []
    server.append(onDeck)
    kept = []
    for each card in playlist
        ' Setup keeps the two apart: a title on both is the server's card, as it is there.
        apart = m.store.playlistWatch = false
        if apart then same = msMatch(server, card) else same = goingMatch(server, card)
        if same = invalid
            kept.push(card)
        else if not apart and msPlaylistGoes(same, card)
            kept.push(card)
            others = []
            for each other in server
                if other.key <> same.key then others.push(other)
            end for
            server = others
        else if not apart
            msGoingPlace(same, card)
            ' Taking it off Continue Watching takes the playlist's place off too.
            same.vodKey = card.vodKey
        end if
    end for
    return {server: server, playlist: kept}
end function

' The server's card for the same title. An episode's card has only its show's name, so a show of that
' name is read from its server before the two are taken for one.
function goingMatch(server as object, card as object) as dynamic
    hit = msMatch(server, card)
    if hit <> invalid or card.kind <> "series" then return hit
    name = msCleanTitle(card.title)
    if name = "" then return invalid
    for each other in server
        if other.tmdbId = "" and other.year = 0 and msCleanTitle(other.title) = name
            key = other.ratingKey
            if key = "" then key = msTaggedKey(other)
            title = serverTitle(key)
            if title <> invalid
                differ = title.tmdbId <> "" and card.tmdbId <> "" and title.tmdbId <> card.tmdbId
                if not differ and msPlexCopy([title], card.tmdbId, card.title, card.year) <> invalid then return other
            end if
        end if
    end for
    return invalid
end function

' ---- A title's page ----

' Every server's play button at one episode, and at the playlist's place when that is the later one.
' lists has each server's own episodes by the name of its part in result.
sub placeButtons(result as object, lists as object, places as dynamic)
    if m.store.playlistWatch = false then places = invalid
    id = msText(result.card.playlistId)
    if result.card.kind = "movie"
        for each name in ["movie", "embyMovie", "jellyfinMovie"]
            if result[name] <> invalid then result[name] = msTakePlace(result[name], msPlaceOf(places, id, "movie"))
        end for
        return
    end if
    pick = msShowNext(result.episodes, places, id)
    if pick = invalid then return
    if pick.fromPlaylist then result.opensAt = {season: pick.item.season, episode: pick.item.episode}
    for each name in lists
        mine = msPlexEpisode(lists[name], pick.item.season, pick.item.episode)
        ' A server without that episode keeps its own next one.
        if mine = invalid then mine = result[name]
        if mine <> invalid then result[name] = msTakePlace(mine, msPlaceOf(places, id, "series", mine.season, mine.episode))
    end for
end sub
