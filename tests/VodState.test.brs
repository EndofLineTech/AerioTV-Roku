sub main()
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
    recommendedTests()
    print "ALL TESTS PASSED"
end sub

function recoSignal(genre as string, weight as float, age = 0 as integer, year = 0 as integer) as object
    return {tags: vodRecoTags(genre), weight: weight, ageDays: age, year: year}
end function

function recoCandidate(key as string, genre as string, year = 0 as integer, rating = 0.0 as float) as object
    return {key: key, tags: vodRecoTags(genre), year: year, rating: rating}
end function

function recoKeys(rows as object) as string
    out = ""
    for each row in rows
        out += row.key + ","
    end for
    return out
end function

sub recommendedTests()
    tags = vodRecoTags("Action, Sci-Fi / Thriller | EN")
    if tags.count() <> 4 or not tags["action"] or not tags["sci-fi"] or not tags["thriller"] or not tags["en"] then stop
    if vodRecoTags("").count() <> 0 or vodRecoTags(invalid).count() <> 0 or vodRecoTags("a").count() <> 0 then stop
    if vodRecoWatchWeight(60, 7200, false) <> 0 or vodRecoWatchWeight(0, 0, true) <> 1 or vodRecoWatchWeight(4000, 7200, false) <> 0.8 or vodRecoWatchWeight(1000, 7200, false) <> 0.4 then stop
    watched = [recoSignal("action, thriller", 1), recoSignal("action, sci-fi", 1), recoSignal("action", 1)]
    if vodRecoRank([watched[0], watched[1]], [recoCandidate("x", "action")], {}, 20).count() <> 0 then stop
    candidates = [recoCandidate("a", "action"), recoCandidate("x", "action, thriller"), recoCandidate("y", "romance"), recoCandidate("z", "sci-fi")]
    if recoKeys(vodRecoRank(watched, candidates, {a: true}, 20)) <> "x,z," then stop
    wide = [recoCandidate("wide", "action, x1, x2, x3, x4"), recoCandidate("tight", "action")]
    if vodRecoRank(watched, wide, {}, 20)[0].key <> "tight" then stop
    aged = [recoSignal("horror", 1, 400), recoSignal("horror", 1, 400), recoSignal("comedy", 1, 1), recoSignal("comedy", 1, 1)]
    if vodRecoRank(aged, [recoCandidate("h", "horror"), recoCandidate("c", "comedy")], {}, 20)[0].key <> "c" then stop
    many = []
    for i = 1 to 30
        many.push(recoCandidate("c" + i.toStr(), "action"))
    end for
    if vodRecoRank(watched, many, {}, 20).count() <> 12 then stop
    ' Seeds: an episode maps to its series, hidden titles are only excluded.
    history = [{kind: "episode", id: "900", seriesId: "7"}, {kind: "movie", id: "5"}]
    state = [
        {kind: "series", id: "7", position: 0, duration: 0, watched: false, favorite: true, watchlist: false, hidden: false},
        {kind: "series", id: "8", position: 0, duration: 0, watched: false, favorite: false, watchlist: false, hidden: true},
        {kind: "series", id: "9", position: 0, duration: 0, watched: false, favorite: false, watchlist: true, hidden: false}
    ]
    result = vodRecoSeeds(state, history, "series")
    if result.seeds.count() <> 2 or result.seeds[0].key <> "series:7" or result.seeds[0].weight <> 1 then stop
    if result.seeds[1].key <> "series:9" or result.seeds[1].weight < 0.29 or result.seeds[1].weight > 0.31 then stop
    if not result.seen["series:8"] or result.seen.doesExist("movie:5") then stop
end sub
