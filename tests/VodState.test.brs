sub main()
    testEpisodeSeek()
    testFromServer()
    item = vodNormalize({id: 2, uuid: "movie-2", name: "A movie"}, "movie")
    state = vodStateUpdate(invalid, item, {position: 100, duration: 1000, watchlist: true})
    if vodResumePosition(state[0], 1000) <> 100 then stop
    if vodResumePosition(state[0], 90) <> 0 then stop
    state = vodStateUpdate(state, item, {hidden: true})
    if vodResumePosition(state[0], 1000) <> 0 then stop
    state = vodStateUpdate(state, item, {hidden: false, watched: true})
    if vodResumePosition(state[0], 1000) <> 0 then stop
    state = vodStateUpdate(state, item, {watched: false, position: 0})
    if not state[0].watchlist or state[0].position <> 0 then stop
    state = []
    for i = 1 to 30
        item = vodNormalize({id: i, uuid: "title-" + i.toStr(), name: "Title"}, "movie")
        state = vodStateUpdate(state, item, {position: 100})
    end for
    if state.count() <> 20 then stop
    if state[0].uuid <> "title-30" then stop
    curated = vodNormalize({id: 901, uuid: "saved-movie", name: "Saved movie"}, "movie")
    state = vodStateUpdate(state, curated, {watchlist: true, hidden: true})
    for i = 31 to 70
        episode = vodNormalize({id: i, uuid: "episode-" + i.toStr(), name: "Episode"}, "episode")
        state = vodStateUpdate(state, episode, {position: 100, duration: 1000})
    end for
    if state.count() <> 21 or not vodStateEntry(state, curated).watchlist or not vodStateEntry(state, curated).hidden then stop
    if state[1].uuid <> "episode-70" then stop
    for i = 1 to 39
        pin = vodNormalize({id: 1000 + i, uuid: "pin-" + i.toStr(), name: "Pinned"}, "episode")
        state = vodStateUpdate(state, pin, {watched: true})
    end for
    if state.count() <> 60 or not vodStateEntry(state, curated).hidden then stop
    overflow = vodNormalize({id: 2000, uuid: "overflow", name: "Overflow"}, "movie")
    if vodStateUpdate(state, overflow, {watchlist: true}) <> invalid then stop
    if vodStateEntry(state, curated).watchlist <> true then stop
    ' Removing an explicit choice makes space again without evicting another.
    state = vodStateUpdate(state, curated, {watchlist: false, hidden: false})
    if vodStateUpdate(state, overflow, {watchlist: true}) = invalid then stop
    legacy = vodState([{id: 55, uuid: "legacy", kind: "movie", title: "Legacy", watchlist: true, hidden: true}])
    if not legacy[0].watchlist or not legacy[0].hidden then stop
    first = vodNormalize({id: 501, uuid: "chronology-first", name: "First"}, "episode")
    second = vodNormalize({id: 502, uuid: "chronology-second", name: "Second"}, "episode")
    chronology = vodStateUpdate([], first, {watched: true})
    chronology = vodStateUpdate(chronology, second, {position: 200, duration: 1000})
    if vodStateEntry(chronology, second).touch <= vodStateEntry(chronology, first).touch then stop
    if vodState(chronology)[0].key <> first.key then stop ' storage groups pinned choices, not chronology
    legacy = []
    for i = 1 to 20
        legacy.push({id: i, uuid: "old-" + i.toStr(), kind: "movie", title: "Old", watchlist: true})
    end for
    for i = 1 to 30
        episode = vodNormalize({id: i, uuid: "new-" + i.toStr(), name: "Episode"}, "episode")
        legacy = vodStateUpdate(legacy, episode, {position: 100})
    end for
    if legacy.count() <> 40 or not vodStateEntry(legacy, vodNormalize({id: 20, uuid: "old-20", name: "Old"}, "movie")).watchlist then stop
    if vodState([{id: "../bad", uuid: "bad", kind: "movie"}]).count() <> 0 then stop
    item.authorization = "current"
    state = vodStateUpdate([], item, {position: 100, duration: 1000})
    if vodShelfEntries(state, "continue", {movies: "allowed", series: "allowed", authorization: "changed"}).count() <> 0 then stop
    if vodShelfEntries(state, "continue", {movies: "allowed", series: "allowed", authorization: "current"}).count() <> 1 then stop
    if vodShelfEntries(state, "continue", {movies: "denied", series: "allowed", authorization: "current"}).count() <> 0 then stop
    longScope = "https://example.test|xc-012345678901234567890123|connection-012345678901234567890123456789"
    item.authorization = longScope
    scopedState = vodStateUpdate([], item, {watchlist: true})
    if vodShelfEntries(scopedState, "watchlist", {movies: "allowed", series: "allowed", authorization: longScope}).count() <> 0 then stop ' truncated legacy scope cannot authorize a saved item
    item.authorization = "012345678901234567890123456789012345678901234567890123456789abcd"
    scopedState = vodStateUpdate(scopedState, item, {watchlist: true})
    if vodShelfEntries(scopedState, "watchlist", {movies: "allowed", series: "allowed", authorization: item.authorization}).count() <> 1 then stop
    item.streamFormat = "mkv"
    item.duration = 10
    if vodDetailMenu(item, state[0]).actions[0] <> "resume" then stop
    item.duration = 1000
    menu = vodDetailMenu(item, state[0])
    if menu.buttons.count() <> menu.actions.count() or menu.actions[0] <> "resume" then stop
    if menu.actions[menu.actions.count() - 1] <> "back" then stop
    item.kind = "series"
    menu = vodDetailMenu(item, state[0])
    if menu.actions[0] <> "episodes" or menu.buttons.count() <> 6 then stop
    item = vodNormalize({id: 8, uuid: "source-test", name: "Source test"}, "movie")
    state = vodStateUpdate(state, item, {relationId: "42"})
    if vodStateEntry(state, item).relationId <> "42" then stop
    state = vodStateUpdate(state, item, {relationId: "../invalid"})
    if vodStateEntry(state, item).relationId <> "" then stop
    state = vodStateUpdate([], item, {watchlist: true, position: 100, duration: 1000})
    updated = vodApplyAvailability(state, [{key: item.key, availability: "missing", authorization: "new"}])
    if not updated[0].watchlist or updated[0].position <> 100 or updated[0].availability <> "missing" then stop
    if vodShelfEntries(updated, "continue", {authorization: "new", movies: "allowed", series: "allowed"}).count() <> 0 then stop
    if vodApplyAvailability([], [{key: item.key, availability: "available"}]).count() <> 0 then stop
    movie = vodNormalize({id: 88, uuid: "fav-only", name: "A favorite"}, "movie")
    favorites = vodStateUpdate([], movie, {favorite: true})
    if favorites.count() <> 1 or not favorites[0].favorite or favorites[0].watchlist then stop
    if vodShelfEntries(favorites, "favorite", {movies: "allowed", series: "allowed", authorization: "current"}).count() <> 0 then stop
    movie.authorization = "current"
    favorites = vodStateUpdate([], movie, {favorite: true, watchlist: true})
    if vodShelfEntries(favorites, "favorite", {movies: "allowed", series: "allowed", authorization: "current"}).count() <> 1 then stop
    favorites = vodStateUpdate(favorites, movie, {watchlist: false})
    if favorites.count() <> 1 or not favorites[0].favorite or favorites[0].watchlist then stop
    favorites = vodStateUpdate(favorites, movie, {favorite: false})
    if favorites[0].favorite or favorites[0].watchlist then stop
    if vodState([{id: 88, uuid: "fav-only", kind: "movie", title: "Legacy", watchlist: true}])[0].favorite then stop
    pinnedFavorites = []
    for i = 1 to 40
        favoriteMovie = vodNormalize({id: i, uuid: "star-" + i.toStr(), name: "Starred"}, "movie")
        pinnedFavorites = vodStateUpdate(pinnedFavorites, favoriteMovie, {favorite: true})
    end for
    if pinnedFavorites.count() <> 40 or vodStateUpdate(pinnedFavorites, movie, {favorite: true}) <> invalid then stop

    history = []
    for i = 1 to 22
        played = vodNormalize({id: i, uuid: "played-" + i.toStr(), name: "Played"}, "movie")
        history = vodHistoryRecord(history, played)
    end for
    if history.count() <> 20 or history[0].id <> "22" or history[19].id <> "3" then stop
    history = vodHistoryRecord(history, vodNormalize({id: 5, uuid: "played-5", name: "Again"}, "movie"))
    if history.count() <> 20 or history[0].title <> "Again" or history[0].id <> "5" then stop
    history = vodHistoryRemove(history, history[0].key)
    if history.count() <> 19 or history[0].id <> "22" then stop
    episode = vodNormalize({id: 90, uuid: "xc-episode-90", name: "Episode", series: {id: 12}}, "episode")
    history = vodHistoryRecord(history, episode)
    if history[0].seriesId <> "12" or vodHistoryRecord(history, {id: "bad", kind: "movie"}).count() <> history.count() then stop
    ' The playlist watchlist and hidden titles are what Dispatcharr Sync's watchlist and hiddenTitles
    ' rows carry. A mark on a title only the Plex or request server has is kept in the media server's
    ' own store, and even if one were written here in its shape, the playlist state drops it.
    serverMarks = [{kind: "movie", title: "Glass Orchard", year: 2026, tmdbId: "900110", ratingKey: "77", playlistId: "", watchlist: true}, {key: "movie:900110", kind: "movie", title: "Glass Orchard", tmdbId: "900110", playlistId: "", hidden: true}, {kind: "series", id: "plex:5150", uuid: "", title: "Tin Harbor", watchlist: true}, {kind: "movie", id: "-5150", uuid: "plex-5150", title: "Tin Harbor", hidden: true}]
    if vodState(serverMarks).count() <> 0 then stop
    print "ALL TESTS PASSED"
end sub

' A media server's play of a title the playlist has.
sub testFromServer()
    item = vodNormalize({id: 7, uuid: "srv-7", name: "Pilot", series: {id: 42, name: "Prairie Doctors"}, season_number: 2, episode_number: 1}, "episode")
    state = vodStateUpdate([], item, {position: 0, duration: 2700, watched: false, fromServer: true})
    if state.count() <> 1 or state[0].fromServer <> true or state[0].season <> "2" or state[0].episode <> "1" or state[0].seriesTitle <> "Prairie Doctors" then stop
    if vodLastEpisode(state, "42").key <> item.key then stop
    ' Watched there takes none of the forty places, and never the "full" notice.
    for i = 1 to 40
        state = vodStateUpdate(state, vodNormalize({id: i + 100, uuid: "pin-" + i.toStr(), name: "Pin"}, "movie"), {watchlist: true})
    end for
    state = vodStateUpdate(state, item, {position: 0, watched: true, fromServer: true})
    if state = invalid then stop
    if state.count() <> 41 or vodStatePinned(state[40]) then stop
    if vodStateUpdate(state, item, {watched: true}) <> invalid then stop
    ' Played on the playlist since: a row like any other.
    state = vodStateUpdate(state, item, {position: 60, watched: false})
    for each row in vodState(state)
        if row.key = item.key and (row.fromServer = true or row.position <> 60) then stop
    end for
end sub

sub testEpisodeSeek()
    page = []
    for i = 1 to 4
        page.push(vodNormalize({id: i, uuid: "seek-" + i.toStr(), name: "Episode", series: {id: 42}, season_number: 1, episode_number: i}, "episode"))
    end for
    if vodLastEpisode([], "42") <> invalid then stop
    state = vodStateUpdate([], page[0], {watched: true})
    state = vodStateUpdate(state, page[2], {watched: true})
    last = vodLastEpisode(state, "42")
    if last.key <> page[2].key or vodLastEpisode(state, "43") <> invalid then stop
    ' The one after it, past the unwatched second episode.
    at = vodEpisodeSeek(page, last, 1, true)
    if at.index <> 3 or at.page <> 0 or not at.found then stop
    ' An unfinished one is returned to.
    state = vodStateUpdate(state, page[1], {position: 100, duration: 1000})
    at = vodEpisodeSeek(page, vodLastEpisode(state, "42"), 1, true)
    if at.index <> 1 or at.page <> 0 then stop
    ' The last on its page leads to the next page; the last of the show stays.
    state = vodStateUpdate(state, page[3], {watched: true})
    last = vodLastEpisode(state, "42")
    at = vodEpisodeSeek(page, last, 1, true)
    if at.index <> 0 or at.page <> 2 or not at.found then stop
    at = vodEpisodeSeek(page, last, 1, false)
    if at.index <> 3 or at.page <> 0 then stop
    ' On a later page, and on none of them.
    at = vodEpisodeSeek([page[0]], last, 1, true)
    if at.page <> 2 or at.found then stop
    at = vodEpisodeSeek([page[0]], last, 3, false)
    if at.page <> 1 or at.index <> 0 or not at.found then stop
    at = vodEpisodeSeek([], last, 1, false)
    if at.page <> 0 or at.index <> 0 then stop
end sub
