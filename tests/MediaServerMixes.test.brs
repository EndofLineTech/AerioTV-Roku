' Every mix of a playlist, Plex, Emby and Jellyfin: sixteen homes, each through the same screens and
' playback. A home without Jellyfin must ask exactly what it asked before there was a Jellyfin: the
' requests of those eight are recorded in tests/fixtures/media-server/requests-before-jellyfin.json,
' taken from the version before it. Changes made on purpose since are carried into it: Ready to Watch
' reads a profile's latest 100 requests, not 40.

sub main()
    before = tFixture("requests-before-jellyfin")
    counts = {}
    for each home in homes()
        lines = requestsOf(home, screens(home))
        counts[homeName(home)] = lines.count() - screens(home).count()
        if home.jellyfin then jellyfinTests(home) else unchangedTests(home, lines, before[homeName(home)])
        shownTests(home)
    end for
    budgetTests(counts)
    tDone("MediaServerMixes")
end sub

' ---- What each home asks ----

function screens(home as object) as object
    keys = copyKeys(home)
    movie = {title: "Arrival", year: 2016, tmdbId: "329865"}
    movie.append(keys)
    unknown = {title: "Arrival", year: 2016, tmdbId: "329865"}
    all = [
        {op: "home", kind: "movie"}
        {op: "home", kind: "series"}
        {op: "library", kind: "movie"}
        {op: "library", kind: "series"}
        {op: "plexIndex", kind: "movie"}
        {op: "search", kind: "movie", query: "arrival"}
        {op: "collection", id: "christmas"}
        {op: "title", card: msCard(movie)}
        {op: "title", card: msCard(unknown)}
        {op: "title", card: msCard({kind: "series", title: "Breaking Bad", year: 2008, tmdbId: "1396"})}
        {op: "ready"}
        {op: "playlistPlayed", kind: "movie", title: "Arrival", year: 2016, tmdbId: "329865", position: 600, duration: 6942, state: "playing"}
        {op: "playlistPlayed", kind: "movie", title: "Arrival", year: 2016, tmdbId: "329865", position: 6900, duration: 6942, state: "stopped"}
        {op: "playlistPlexState", key: "k", kind: "episode", seriesTitle: "Breaking Bad", seriesTmdbId: "1396", season: 1, episode: 2}
    ]
    for each key in [keys.embyKey, keys.jellyfinKey, keys.ratingKey]
        if msText(key) <> ""
            all.push({op: "item", ratingKey: key})
            copy = {key: key, duration: 6942, session: "abc", started: false, transcoding: false}
            item = {ratingKey: key, plexType: "movie", tmdbId: "329865", title: "Arrival", year: 2016}
            all.push({op: "playReport", state: "playing", position: 60, copy: copy, others: invalid, item: item})
            all.push({op: "playReport", state: "stopped", position: 6900, copy: copy, others: invalid, item: item})
            all.push({op: "plexMark", mark: "watched", ratingKey: key, keys: [key]})
        end if
    end for
    all.push({op: "embyWatch", on: true, kind: "movie", key: "", title: "Arrival", year: 2016, tmdbId: "329865"})
    return all
end function

sub unchangedTests(home as object, lines as object, before as object)
    name = homeName(home)
    tEqual(lines.count(), before.count(), name + ": as many requests as before Jellyfin")
    for i = 0 to lines.count() - 1
        if i < before.count() and lines[i] <> before[i]
            tEqual(lines[i], before[i], name + ": the same request as before Jellyfin")
            return
        end if
    end for
    tCheck(true, name + ": the same requests in the same order")
end sub

sub jellyfinTests(home as object)
    name = homeName(home)
    ownServersTests(home, name)
end sub

' The words on screen in one home: the badge, the play buttons and the request server's name.
sub shownTests(home as object)
    name = homeName(home)
    useHome(home)
    kinds = []
    if home.emby then kinds.push("Emby")
    if home.jellyfin then kinds.push("Jellyfin")
    if home.plex then kinds.push("Plex")
    tEqual(msKindsOn(m.store), kinds, name + ": its servers, by name")
    word = "Plex"
    if kinds.count() = 1 then word = kinds[0]
    if kinds.count() > 1 then word = "Media Server"
    tEqual(msNamesFor(m.store).name, word, name + ": what a badge calls them")
    if kinds.count() = 0 then return
    card = msCard({title: "Arrival", year: 2016, tmdbId: "329865"})
    card.append(copyKeys(home))
    result = runOp({op: "title", card: card})
    ids = []
    for each button in msPlayButtons(result)
        ids.push(button.id)
    end for
    wanted = []
    for each kind in kinds
        wanted.push(lcase(kind))
    end for
    tEqual(ids, wanted, name + ": one play button for each server, in the order of their names")
end sub

' Another server costs no more than the requests a home with only that server makes.
sub budgetTests(counts as object)
    for each home in homes()
        if home.jellyfin and (home.playlist or home.plex or home.emby)
            without = {playlist: home.playlist, plex: home.plex, emby: home.emby, jellyfin: false}
            tCheck(counts[homeName(home)] <= counts[homeName(without)] + counts["jellyfin"], homeName(home) + ": " + counts[homeName(home)].toStr() + " requests, no more than its parts, " + counts[homeName(without)].toStr() + " and " + counts["jellyfin"].toStr())
        end if
    end for
end sub
