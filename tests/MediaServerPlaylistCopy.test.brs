' A title on the playlist and on media servers is one title: which episode its buttons name, where they
' start, which copy Continue Watching shows, and how the playlist's copy is found when a server's plays
' (source/MediaServerWatch.brs, components/MediaServerPlaylistCopy.brs).

sub main()
    nextEpisodeTests()
    placeTests()
    startTests()
    showNextTests()
    patchTests()
    goingTests()
    copyMovieTests()
    copyEpisodeTests()
    copyXtreamTests()
    titlePageTests()
    homeTests()
    tDone("MediaServerPlaylistCopy")
end sub

' ---- Harness ----

function requestJson(url as string, body = invalid as dynamic, bearer = "" as string, method = "GET" as string) as dynamic
    m.tJsonUrls.push(url)
    m.failure = ""
    for each fragment in m.tJson
        if instr(1, url, fragment) > 0 then return m.tJson[fragment]
    end for
    return invalid
end function

function requestPages(path as string) as dynamic
    return invalid
end function

sub resetTask(more = {} as object)
    tRegistryReset()
    tHttpReset()
    store = {clientId: "client-1", plexToken: "fake-account-token", plexUser: "testuser", serverId: "srv-1", serverName: "Basement", serverUri: "http://plex.test:32400", serverToken: "fake-server-token"}
    store.append(more)
    msStoreWrite(store)
    m.top = {request: {role: "admin"}, playlist: {baseUrl: "http://playlist.test/", apiKey: "fake-playlist-key"}, cancelRequested: false, result: invalid, partial: invalid, functionName: ""}
    m.global = invalid
    m.store = msStoreRead()
    m.signedInAgain = invalid
    m.seerrBaseChecked = invalid
    m.ahead = invalid
    m.silent = invalid
    m.plexSections = invalid
    m.embyViews = invalid
    m.xtreamRows = invalid
    m.tJsonUrls = []
    m.tJson = {}
end sub

function anEpisode(season as integer, number as integer, views = 0 as integer, offset = 0 as integer, seenAt = 0 as integer) as object
    return {season: season, episode: number, ratingKey: season.toStr() + "0" + number.toStr(), viewCount: views, viewOffset: offset, seenAt: seenAt, duration: 2700}
end function

function place(season as integer, number as integer, position as integer, watched as boolean, seenAt as integer, touch = 1 as integer) as object
    return {kind: "episode", id: "e", key: "episode:e", seriesId: "601", season: season, episode: number, position: position, duration: 2700, watched: watched, touch: touch, seenAt: seenAt}
end function

function numbers(e as dynamic) as dynamic
    if e = invalid then return invalid
    return [e.season, e.episode]
end function

' ---- Rules ----

sub nextEpisodeTests()
    tEqual(msNextEpisode([]), invalid, "no episodes")
    tEqual(numbers(msNextEpisode([anEpisode(1, 1, 0, 600, 100), anEpisode(3, 4, 1, 0, 500), anEpisode(3, 5)])), [3, 5], "an old part-watched episode does not beat a later one")
    tEqual(numbers(msNextEpisode([anEpisode(1, 1, 0, 600, 100), anEpisode(2, 1, 0, 300, 500)])), [2, 1], "of two part way, the one played last")
    tEqual(numbers(msNextEpisode([anEpisode(1, 1, 1, 0, 500), anEpisode(1, 2, 1, 0, 500), anEpisode(1, 3)])), [1, 3], "marked together: after the furthest")
    tEqual(numbers(msNextEpisode([anEpisode(1, 1, 0, 600, 100), anEpisode(1, 2, 1, 0, 500)])), [1, 1], "nothing after the last one: the one part way")
    tEqual(numbers(msNextEpisode([anEpisode(1, 2, 1, 0, 500), anEpisode(1, 1, 1, 0, 400), anEpisode(1, 4), anEpisode(1, 3)])), [1, 3], "whatever the order they come in")
    tCheck(msEpisodeAfter(anEpisode(2, 1), anEpisode(1, 9)) and not msEpisodeAfter(anEpisode(1, 1), anEpisode(1, 1)), "later in the show")
end sub

sub placeTests()
    rows = [
        {kind: "movie", id: "501", key: "movie:a", position: 600, duration: 6000, watched: false, touch: 3}
        {kind: "episode", id: "7", key: "episode:b", seriesId: "601", season: "2", episode: "1", position: 0, duration: 2700, watched: true, touch: 2}
        {kind: "episode", id: "8", key: "episode:c", seriesId: "601", season: "2", episode: "2", position: 0, duration: 2700, watched: false, touch: 1}
        {kind: "series", id: "601", key: "series:d", position: 0, duration: 0, watched: true, touch: 1}
    ]
    places = msPlaylistPlaces(rows, {"movie:a": 900})
    tEqual(places.count(), 2, "titles watched here; not one only saved, nor a show")
    tEqual([places[0].seenAt, places[1].seenAt], [900, 0], "with when, where that is known")
    rows[2].fromServer = true
    tEqual(msPlaylistPlaces(rows, invalid).count(), 3, "and one a server's copy made the current one")
    tEqual(msPlaceOf(places, "501", "movie").position, 600, "a movie's place")
    tEqual(msPlaceOf(places, "601", "series", 2, 1).id, "7", "an episode's")
    tEqual([msPlaceOf(places, "601", "series", 2, 3), msPlaceOf(places, "", "movie"), msPlaceOf(invalid, "501", "movie")], [invalid, invalid, invalid], "none")
end sub

sub startTests()
    here = place(1, 1, 900, false, 500)
    tEqual(msStartAt(here, 300, 2700, 400), 900, "the playlist's place is the later one")
    tEqual(msStartAt(here, 300, 2700, 500), 300, "the server's is as new")
    tEqual(msStartAt(here, 300, 3600, 400), 300, "copies of another length keep their own")
    tEqual(msStartAt(place(1, 1, 0, true, 500), 300, 2700, 400), 300, "finished here is no place to start")
    tEqual(msStartAt(invalid, 300, 2700, 0), 300, "not on the playlist")
    movie = {ratingKey: "102", viewOffset: 0, duration: 2700, seenAt: 0}
    tEqual([msTakePlace(movie, here).viewOffset, movie.viewOffset], [900, 0], "the button's own copy of the title")
end sub

sub showNextTests()
    episodes = [anEpisode(1, 1, 1, 0, 100), anEpisode(1, 2, 0, 600, 200), anEpisode(1, 3), anEpisode(2, 1)]
    tEqual(numbers(msShowNext(episodes, [], "601").item), [1, 2], "the server's own next episode")
    pick = msShowNext(episodes, [place(1, 3, 900, false, 300)], "601")
    tEqual([numbers(pick.item), pick.fromPlaylist], [[1, 3], true], "the playlist's, played later")
    tEqual(numbers(msShowNext(episodes, [place(1, 3, 900, false, 150)], "601").item), [1, 2], "a server saw something newer")
    tEqual(numbers(msShowNext(episodes, [place(1, 3, 0, true, 300)], "601").item), [2, 1], "after the one finished here")
    tEqual(numbers(msShowNext(episodes, [place(1, 3, 0, true, 300), place(2, 1, 0, true, 250)], "601").item), [1, 2], "nothing left here: the server's")
    tEqual(numbers(msShowNext(episodes, [place(9, 9, 900, false, 300)], "601").item), [1, 2], "an episode the servers do not have")
    tEqual(numbers(msShowNext(episodes, [place(0, 0, 900, false, 300)], "601").item), [1, 2], "a row from before the numbers were kept")
    tEqual(msPlaylistNext([place(1, 1, 5, false, 300, 1), place(1, 2, 5, false, 300, 2)], "601", episodes).episode, 2, "at one time, the last saved")
    tEqual([msPlaylistNext([], "601", episodes), msPlaylistNext([place(1, 1, 5, false, 3)], "", episodes), msShowNext([], [], "601")], [invalid, invalid, invalid], "nothing to say")
end sub

sub patchTests()
    fresh = {position: 0, duration: 0, watched: false}
    tEqual(msPlayedPatch(fresh, 900, 2700), {position: 900, duration: 2700, watched: false, fromServer: true}, "a title never played here")
    tEqual(msPlayedPatch(fresh, 2430, 2700), {position: 0, duration: 2700, watched: true, fromServer: true}, "watched at 90 percent")
    tEqual(msPlayedPatch({position: 100, duration: 2710, watched: true}, 900, 2700), {position: 900, duration: 2710, watched: false, fromServer: true}, "the same length: the same place, watched again")
    tEqual(msPlayedPatch({position: 100, duration: 3600, watched: false}, 900, 2700), {position: 100, duration: 3600, watched: false, fromServer: true}, "another length keeps its own place")
    tEqual(msPlayedPatch({position: 100, duration: 3600, watched: true}, 900, 2700).position, 0, "from its start when it was finished")
end sub

function serverCard(season as integer, number as integer, seenAt as integer, offset = 300 as integer) as object
    card = msCard({kind: "series", title: "Prairie Doctors", ratingKey: "201"})
    card.playKey = "201" + number.toStr()
    card.playOffset = offset
    card.playAt = {season: season, episode: number, duration: 2700, seenAt: seenAt}
    return card
end function

function playlistCard(season as integer, number as integer, seenAt as integer, past = false as boolean) as object
    card = msCard({kind: "series", title: "Prairie Doctors", year: 2019, tmdbId: "900201", playlistId: "601"})
    card.vodKey = "episode:b"
    card.playAt = {season: season, episode: number, position: 900, duration: 2700, seenAt: seenAt, past: past}
    return card
end function

sub goingTests()
    tCheck(msPlaylistGoes(serverCard(1, 1, 1000), playlistCard(1, 2, 1000)), "another episode, played here last")
    tCheck(msPlaylistGoes(serverCard(1, 1, 1120), playlistCard(1, 2, 1000)), "two minutes are no other play")
    tCheck(not msPlaylistGoes(serverCard(1, 1, 1121), playlistCard(1, 2, 1000)), "past them the server's is the newer")
    tCheck(not msPlaylistGoes(serverCard(1, 2, 1000), playlistCard(1, 2, 2000)), "one episode is the server's card")
    tCheck(not msPlaylistGoes(serverCard(1, 3, 0), playlistCard(1, 2, 1000)), "an episode up next, later in the show")
    tCheck(msPlaylistGoes(serverCard(1, 1, 0), playlistCard(1, 2, 1000)), "one up next that is behind")
    tCheck(not msPlaylistGoes(serverCard(1, 1, 0), playlistCard(1, 2, 1000, true)), "an old one part way, after a later one was finished")
    tCheck(not msPlaylistGoes(serverCard(1, 1, 0), msCard({kind: "series"})), "no time known: as before")
    card = serverCard(1, 2, 1000)
    msGoingPlace(card, playlistCard(1, 2, 2000))
    tEqual(card.playOffset, 900, "the later place")
    tCheck(card.progress > 0.33 and card.progress < 0.34, "and its bar")
    card = serverCard(1, 1, 1000)
    msGoingPlace(card, playlistCard(1, 2, 2000))
    tEqual(card.playOffset, 300, "not another episode's")
    ' The cards themselves.
    resetTask()
    tRoute("GET", "/library/metadata/201", 200, tFixture("plex-shows"))
    going = goingOnce([serverCard(1, 1, 1000)], [playlistCard(1, 2, 2000)])
    tEqual([going.server.count(), going.playlist.count()], [0, 1], "one card for the show: the playlist's")
    going = goingOnce([serverCard(1, 1, 3000)], [playlistCard(1, 2, 2000)])
    tEqual([going.server.count(), going.playlist.count(), going.server[0].vodKey], [1, 0, "episode:b"], "or the server's, which knows the playlist's row")
    before = tRequests().count()
    going = goingOnce([serverCard(1, 1, 3000)], [msCard({kind: "series", title: "Other Show", year: 2001}), msCard({kind: "movie", title: "Prairie Doctors", year: 2019})])
    tEqual([going.server.count(), going.playlist.count(), tRequests().count() - before], [1, 2, 0], "other titles, without a request")
    remake = playlistCard(1, 2, 2000)
    remake.tmdbId = "55"
    tEqual(goingOnce([serverCard(1, 1, 1000)], [remake]).server.count(), 1, "another show of the same name")
    m.store.playlistWatch = false
    apart = goingOnce([serverCard(1, 1, 1000)], [playlistCard(1, 2, 2000)])
    tEqual([apart.server.count(), apart.playlist.count()], [1, 1], "the setting off: each as it is")
    m.store.playlistWatch = true
    tEqual(goingMatch([serverCard(1, 1, 1)], msCard({kind: "series"})), invalid, "a card with no name")
end sub

' ---- Finding the playlist's copy ----

function runCopy(item as object, playlistId = "" as string) as object
    m.top.request = {op: "playlistCopy", role: "admin", play: 4, item: item, playlistId: playlistId}
    runMediaRequest()
    return m.top.result
end function

sub copyMovieTests()
    movies = {count: 1, next: invalid, results: [{id: 501, uuid: "m-501", name: "Northern Static (2023)", year: 2023, tmdb_id: 900102, duration_secs: 6000}]}
    item = {plexType: "movie", ratingKey: "102", title: "Northern Static", year: 2023, tmdbId: ""}
    resetTask()
    m.tJson["/movies/?"] = movies
    m.tJson["/movies/501/"] = movies.results[0]
    tRoute("GET", "/library/metadata/102", 200, {MediaContainer: {Metadata: [tFixture("plex-movies").MediaContainer.Metadata[1]]}})
    found = runCopy(item)
    tEqual([found.ok, found.play, found.item.key, found.item.kind], [true, 4, "movie:m-501", "movie"], "a movie, by the TMDB id its server has")
    resetTask()
    m.tJson["/movies/501/"] = movies.results[0]
    tEqual(runCopy(item, "501").item.key, "movie:m-501", "the page already knew it")
    tEqual(tRequests().count(), 0, "no server asked")
    tCheck(not runCopy(item, "777").ok, "gone from the playlist")
    tEqual(opPlaylistCopy({play: 4, item: invalid}), {ok: false, play: 4}, "nothing playing")
    resetTask()
    tCheck(not runCopy(item).ok, "a server that does not answer")
    resetTask({playlistWatch: false})
    tCheck(not runCopy(item, "501").ok, "the setting is off")
    tEqual(m.tJsonUrls.count(), 0, "and nothing is asked")
    resetTask()
    m.top.playlist = invalid
    tCheck(not runCopy(item, "501").ok, "no playlist")
    ' Names alone.
    resetTask()
    m.tJson["/movies/?"] = {count: 2, next: invalid, results: [{id: 1, uuid: "a", name: "Twin", year: invalid}, {id: 2, uuid: "b", name: "Twin", year: invalid}]}
    tEqual(playlistIdOf("movie", {title: "Twin", year: 2001, tmdbId: "5"}), "", "two of one name: neither")
    m.tJson["/movies/?"] = {count: 1, next: invalid, results: [{id: 1, uuid: "a", name: "Twin", year: invalid}]}
    tEqual(playlistIdOf("movie", {title: "Twin", year: 2001, tmdbId: "5"}), "1", "a single one without a year")
    m.tJson["/movies/?"].results[0].tmdb_id = 6
    tEqual(playlistIdOf("movie", {title: "Twin", year: 2001, tmdbId: "5"}), "", "known to be another title")
end sub

function playlistEpisodeRows(first as integer, last as integer) as object
    out = []
    for i = first to last
        out.push({id: i, uuid: "e-" + i.toStr(), name: "Episode", duration_secs: 2700, season_number: (i - 1) \ 20 + 1, episode_number: (i - 1) mod 20 + 1, series: {id: 601, name: "Prairie Doctors", tmdb_id: 900201}})
    end for
    return out
end function

sub copyEpisodeTests()
    item = {plexType: "episode", ratingKey: "2010201", showKey: "201", showTitle: "Prairie Doctors", season: 4, episode: 5}
    resetTask()
    tRoute("GET", "/library/metadata/201", 200, tFixture("plex-shows"))
    m.tJson["&page=1"] = {count: 187, next: "http://playlist.test/api/vod/episodes/?page=9", results: playlistEpisodeRows(1, 60)}
    m.tJson["&page=2"] = {count: 187, next: "http://playlist.test/api/vod/episodes/?page=9", results: playlistEpisodeRows(61, 120)}
    found = runCopy(item, "601")
    tEqual([found.item.key, found.item.seriesId, found.item.season, found.item.episode, found.item.seriesTitle], ["episode:e-65", "601", "4", "5", "Prairie Doctors"], "an episode by its numbers, on the second page of a long show")
    tEqual(m.tJsonUrls.count(), 2, "and no page after it")
    m.tJsonUrls = []
    item.season = 2
    item.episode = 30
    tCheck(not runCopy(item, "601").ok, "an episode the playlist does not have")
    tEqual(m.tJsonUrls.count(), 1, "stops once past where it would be")
    item.episode = 0
    tCheck(not runCopy(item, "601").ok, "no episode number")
    m.top.cancelRequested = true
    tEqual(playlistEpisode("601", 1, 1), invalid, "a cancelled task")
    ' The show found by its server's TMDB id.
    resetTask()
    tRoute("GET", "/library/metadata/201", 200, tFixture("plex-shows"))
    m.tJson["/api/vod/series/?"] = {count: 1, next: invalid, results: [{id: 601, name: "Prairie Doctors", year: 2019, tmdb_id: 900201}]}
    m.tJson["/api/vod/episodes/?"] = {count: 20, next: invalid, results: playlistEpisodeRows(1, 20)}
    item.season = 1
    item.episode = 3
    tEqual(runCopy(item).item.key, "episode:e-3", "from the episode's show")
    tEqual(serverTitle(""), invalid, "no show, nothing read")
end sub

sub copyXtreamTests()
    resetTask()
    m.top.playlist = {xtream: true, baseUrl: "http://xt.test", username: "u", password: "p", scope: "alice"}
    tRoute("GET", "action=get_series_info", 200, {info: {name: "Prairie Doctors"}, episodes: {"1": [{id: 34, title: "Pilot", episode_num: 1, container_extension: "mkv", info: {duration_secs: 2700}}]}})
    item = {plexType: "episode", ratingKey: "1", showKey: "201", showTitle: "Prairie Doctors", season: 1, episode: 1}
    found = runCopy(item, "14")
    tEqual([found.item.key, found.item.seriesId, found.item.seriesTitle], ["episode:xc-episode-34", "14", "Prairie Doctors"], "an Xtream episode, with its show's name")
    item.episode = 2
    tCheck(not runCopy(item, "14").ok, "not one it lacks")
    tRoute("GET", "action=get_vod_info", 200, {info: {name: "Northern Static", duration_secs: 6000}, movie_data: {stream_id: 9, container_extension: "mp4"}})
    tEqual(runCopy({plexType: "movie", ratingKey: "102", title: "Northern Static"}, "9").item.key, "movie:xc-movie-9", "an Xtream movie")
    tEqual(playlistItem("movie", "bad", 0, 0), invalid, "not an id")
    tEqual(episodeIn([], 1, 1), invalid, "no episodes")
end sub

' ---- The pages ----

sub titlePageTests()
    card = msCard({kind: "series", title: "Prairie Doctors", year: 2019, tmdbId: "900201", ratingKey: "201", playlistId: "601"})
    resetTask()
    tRoute("GET", "/library/metadata/201", 200, tFixture("plex-shows"))
    tRoute("GET", "/library/metadata/201/allLeaves", 200, tFixture("plex-episodes"))
    result = opTitle({card: card})
    tEqual([numbers(result.nextUp), result.nextUp.viewOffset, result.opensAt], [[2, 1], 900, invalid], "the server's own, nothing played here")
    later = msNumber(1797556801)
    result = opTitle({card: card, places: [place(2, 2, 700, false, later)]})
    tEqual([numbers(result.nextUp), result.nextUp.viewOffset, result.opensAt], [[2, 2], 700, {season: 2, episode: 2}], "the episode and place of the playlist's later play")
    tEqual(result.episodes[3].viewOffset, 0, "the server's own list is left as it is")
    m.store.playlistWatch = false
    tEqual(numbers(opTitle({card: card, places: [place(2, 2, 700, false, later)]}).nextUp), [2, 1], "the setting is off")
    ' Several servers name one episode, each with its own copy; one without it keeps its own.
    m.store.playlistWatch = true
    emby = [anEpisode(1, 1, 1, 0, 50), anEpisode(1, 2, 0, 0, 0)]
    plex = [anEpisode(1, 1, 1, 0, 90), anEpisode(1, 2, 0, 0, 0), anEpisode(1, 3, 0, 0, 0)]
    result = {card: card, episodes: plex, nextUp: plex[0], embyNext: emby[0]}
    placeButtons(result, {nextUp: plex, embyNext: emby}, [])
    tEqual([numbers(result.nextUp), numbers(result.embyNext)], [[1, 2], [1, 2]], "one episode on every button")
    placeButtons(result, {nextUp: plex, embyNext: emby}, [place(1, 3, 300, false, 100)])
    tEqual([numbers(result.nextUp), numbers(result.embyNext)], [[1, 3], [1, 2]], "a server without it")
    movie = {card: msCard({kind: "movie", playlistId: "501"}), movie: {viewOffset: 0, duration: 6000, seenAt: 0}, embyMovie: {viewOffset: 60, duration: 7200, seenAt: 0}}
    placeButtons(movie, {}, [{kind: "movie", id: "501", position: 900, duration: 6000, watched: false, seenAt: 5}])
    tEqual([movie.movie.viewOffset, movie.embyMovie.viewOffset], [900, 60], "a movie, on the copy of the same length")
end sub

' Continue Watching as opHome gets it from the hub.
sub homeTests()
    cards = msPlaylistProgressCards([{kind: "episode", id: "7", key: "episode:b", title: "Pilot", seriesId: "601", seriesTitle: "Prairie Doctors", season: 2, episode: 3, position: 900, duration: 2700, seenAt: 70, past: false}], "series")
    tEqual([cards[0].subtitle, cards[0].playAt.seenAt, cards[0].vodKey], ["S2 E3", 70, "episode:b"], "the playlist's card names its episode and when it played")
    cards = msPlaylistProgressCards([{kind: "episode", id: "7", title: "Pilot", seriesId: "601", seriesTitle: "Prairie Doctors", position: 900, duration: 2700}], "series")
    tEqual(cards[0].playAt, invalid, "or nothing when that is not known")
    plex = msPlexCard(msPlexItems(tFixture("plex-episodes"))[2], m.store)
    tEqual(plex.playAt, {season: 2, episode: 1, duration: 2700, seenAt: 1797556800}, "and so does the server's")
end sub
