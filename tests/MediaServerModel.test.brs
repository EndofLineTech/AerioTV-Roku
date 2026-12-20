sub main()
    ' Every address is tried at once; the most preferred one that answers wins.
    if msProbeWinner(["pending", "ok"]) <> -1 then stop
    if msProbeWinner(["failed", "ok", "pending"]) <> 1 then stop
    if msProbeWinner(["failed", "failed"]) <> -2 then stop
    if msProbeWinner(["ok", "pending"]) <> 0 then stop
    shared = {id: "s", owned: false, connections: [{uri: "http://s"}]}
    own = {id: "o", owned: true, connections: [{uri: "http://o1"}, {uri: "http://o2"}]}
    order = msProbeOrder([shared, own], "")
    if order.count() <> 3 or order[0].uri <> "http://o1" or order[2].uri <> "http://s" then stop
    order = msProbeOrder([shared, own], "s")
    if order[0].uri <> "http://s" then stop
    if msProbeOrder([own, own, own], "", 4).count() <> 4 then stop
    if msCleanTitle("EN - The Thing (1982) [4K]") <> "thething" then stop
    ' A playlist title without a year takes the one in its name.
    if msPlaylistYear(0, "'Tis the Season for Setups (2026)") <> 2026 or msPlaylistYear(2019, "X (2026)") <> 2019 then stop
    if msPlaylistYear(invalid, "Setups") <> 0 or msPlaylistYear(0, "Room 1408") <> 0 then stop
    ' The library merge then lists the Plex and playlist copies once, as Plex + Playlist.
    merge = {seen: {}, sources: [{buffer: [msCard({kind: "movie", title: "'Tis the Season for Setups", year: 2026, ratingKey: "19702", key: "plex:19702"})], done: true}, {buffer: [msCard({kind: "movie", title: "'Tis the Season for Setups (2026)", year: msPlaylistYear(0, "'Tis the Season for Setups (2026)"), playlistId: "117373", key: "playlist:117373"})], done: true}]}
    merged = []
    msMergeStep(merge, merged)
    if merged.count() <> 1 or merged[0].badge <> "Plex + Playlist" then stop
    if not msSameTitle({tmdbId: "", title: "Up", year: 2009}, {tmdbId: "1", title: "UP (2009)", year: 2009}) then stop
    if msSameTitle({tmdbId: "", title: "The Thing", year: 1982}, {tmdbId: "", title: "The Thing", year: 2011}) then stop
    two = [{title: "Dune", year: 2021, tmdbId: ""}, {title: "Dune", year: 2021, tmdbId: "11"}]
    if msMatch(two, {title: "Dune", year: 2021, tmdbId: "10"}) <> invalid then stop
    if msMatch([two[0]], {title: "Dune", year: 2021, tmdbId: "10"}) = invalid then stop
    if msMatch([two[0]], {title: "Dune", year: 0, tmdbId: "10"}) <> invalid then stop
    card = msCard({title: "A", tmdbId: "5"})
    if msBadge(card) <> "Request" then stop
    card.playlistId = "9"
    if msBadge(card) <> "In Playlist" then stop
    card.status = 5
    if msBadge(card) <> "Plex + Playlist" then stop
    if msRequestLabel(msCard({title: "A", tmdbId: "5", playlistId: "9"}), []) <> "Get on Plex" then stop
    if msRequestLabel(msCard({title: "A", tmdbId: "5"}), []) <> "Request" then stop
    badges = msPageBadges(msCard({title: "A", tmdbId: "5"}))
    if badges.count() <> 1 or badges[0] <> "Not on Plex yet" then stop
    badges = msPageBadges(msCard({title: "A", tmdbId: "5", playlistId: "9", status: 3, downloading: true, percent: 64}))
    if badges.count() <> 2 or badges[0] <> "In Playlist" or badges[1] <> "Downloading 64%" then stop
    badges = msPageBadges(msCard({title: "A", tmdbId: "5", ratingKey: "3", playlistId: "9"}))
    if badges.count() <> 1 or badges[0] <> "Plex + Playlist" then stop
    if msTimeLeft(86 * 60 + 1, 128 * 60) <> "42 min left" then stop
    if msTimeLeft(600, 75 * 60) <> "1h 5m left" then stop
    if msTimeLeft(0, 600) <> "" or msTimeLeft(10, 0) <> "" then stop
    if msRequestLabel(msCard({title: "A", tmdbId: "5", ratingKey: "3"}), []) <> "" then stop
    seasons = msSeerrSeasons({mediaInfo: {seasons: [{seasonNumber: 1, status: 5}]}, seasons: [{seasonNumber: 0}, {seasonNumber: 1}, {seasonNumber: 2}]})
    if seasons.count() <> 2 or not seasons[1].requestable or seasons[0].requestable then stop
    if msRequestLabel(msCard({kind: "series", title: "S", tmdbId: "7"}), seasons) <> "Request Missing Seasons" then stop
    movie = msSeerrCard(ParseJson("{" + chr(34) + "id" + chr(34) + ":12," + chr(34) + "mediaType" + chr(34) + ":" + chr(34) + "movie" + chr(34) + "," + chr(34) + "title" + chr(34) + ":" + chr(34) + "M" + chr(34) + "," + chr(34) + "releaseDate" + chr(34) + ":" + chr(34) + "2020-01-01" + chr(34) + "}"))
    if movie = invalid or movie.tmdbId <> "12" or movie.year <> 2020 or movie.badge <> "Request" then stop
    if msSeerrAddress("192.168.1.5:5055/") <> "http://192.168.1.5:5055" then stop
    if msSeerrAddress("https://user@host") <> "" then stop
    episodes = [{viewOffset: 0, viewCount: 1}, {viewOffset: 0, viewCount: 0, episode: 2}]
    if msNextEpisode(episodes).episode <> 2 then stop
    watch = msStallWatch()
    if msStallTick(watch, 1, false, true) then stop
    if msStallTick(watch, 20, true, true) then stop
    if not msStallTick(watch, 32, true, true) then stop
    listTests()
    setupTests()
    profilePlexTests()
    promptTests()
    rulesTests()
    artTests()
    libraryTests()
    titleTests()
    forYouTests()
    searchTests()
    settingsTests()
    print "ALL TESTS PASSED"
end sub

sub rulesTests()
    ' A child never sees a request prompt; nobody does without a request server.
    if not msRequestsAllowed(true, "admin") or not msRequestsAllowed(true, "user") or not msRequestsAllowed(true, "") then stop
    if msRequestsAllowed(true, "child") or msRequestsAllowed(true, "Child") then stop
    if msRequestsAllowed(false, "admin") or msRequestsAllowed(false, "child") then stop
    ' Background work waits while a video plays or buffers, not while one is paused or stopped.
    if not msPlaybackBusy(["stopped", "playing"]) or not msPlaybackBusy(["buffering"]) then stop
    if msPlaybackBusy(["paused", "stopped", "finished", "", "none"]) or msPlaybackBusy([]) then stop
    ' The library is read only when a card could still gain a Plex mark.
    onPlex = [{title: "R", cards: [msCard({title: "A", ratingKey: "1", year: 2001})]}]
    if msRowsNeedPlexMatch(onPlex) or msRowsNeedPlexMatch([]) then stop
    if msRowsNeedPlexMatch([{title: "R", cards: [msCard({title: "No year", playlistId: "4"})]}]) then stop
    if not msRowsNeedPlexMatch([{title: "R", cards: [msCard({title: "B", tmdbId: "9"})]}]) then stop
    if not msRowsNeedPlexMatch([{title: "R", cards: [msCard({title: "C", year: 1999, playlistId: "4"})]}]) then stop
    ' A title page's lookup by name follows the same ambiguity rule as the full match.
    twins = [msCard({title: "Heat", year: 1995, tmdbId: "949"}), msCard({title: "Heat", year: 1995, tmdbId: "950"})]
    if msMatch(twins, msCard({title: "Heat", year: 1995})) <> invalid then stop
    if msMatch([twins[0]], msCard({title: "Heat", year: 0})) <> invalid then stop
    if msMatch([twins[0]], msCard({title: "Heat", year: 1995})).tmdbId <> "949" then stop
end sub

sub listTests()
    if msBadge(msCard({title: "A", ratingKey: "1"})) <> "On Plex" then stop
    if msBadge(msCard({title: "A", status: 4})) <> "Partly on Plex" then stop
    if msBadge(msCard({title: "A", status: 4, playlistId: "2"})) <> "Plex + Playlist" then stop
    if msCollections(12)[0].id <> "christmas" or msCollections(10)[0].id <> "halloween" then stop
    ' Browse: the holiday in season first and marked, studios with a request server, networks for shows.
    if msSeasonCollection(12).id <> "christmas" or msSeasonCollection(10).id <> "halloween" then stop
    if msSeasonCollection(7) <> invalid then stop
    december = msBrowseRows("movie", 12, true)
    if december.count() <> 2 or december[0].title <> "Collections" or december[1].title <> "Studios" then stop
    if december[0].cards[0].title <> "Christmas" or december[0].cards[0].badge <> "This season" or december[0].cards[1].badge <> "" then stop
    if december[0].cards[0].kind <> "collection" or december[1].cards[0].kind <> "brand" then stop
    if msBrowseRows("movie", 7, true)[0].cards[0].badge <> "" then stop
    if msBrowseRows("movie", 12, false).count() <> 1 then stop
    shows = msBrowseRows("series", 12, true)
    if shows.count() <> 1 or shows[0].title <> "Networks" or shows[0].cards[0].title <> "Netflix" then stop
    if msBrowseRows("series", 12, false).count() <> 0 then stop
    halloween = msCollection("halloween")
    if not msCollectionMatches(halloween, "The Ghosts of Summer") or msCollectionMatches(halloween, "Ghostbusters Again") then stop
    body = ParseJson("{" + chr(34) + "MediaContainer" + chr(34) + ":{" + chr(34) + "Metadata" + chr(34) + ":[{" + chr(34) + "ratingKey" + chr(34) + ":" + chr(34) + "abc1" + chr(34) + "," + chr(34) + "type" + chr(34) + ":" + chr(34) + "movie" + chr(34) + "," + chr(34) + "title" + chr(34) + ":" + chr(34) + "Heat" + chr(34) + "," + chr(34) + "year" + chr(34) + ":1995,"+ chr(34) + "Guid" + chr(34) + ":[{" + chr(34) + "id" + chr(34) + ":" + chr(34) + "tmdb://949" + chr(34) + "}]},{" + chr(34) + "ratingKey" + chr(34) + ":" + chr(34) + "abc3" + chr(34) + "," + chr(34) + "type" + chr(34) + ":" + chr(34) + "episode" + chr(34) + "," + chr(34) + "title" + chr(34) + ":" + chr(34) + "X" + chr(34) + "}]}}")
    watched = msPlexWatchItems(body)
    if watched.count() <> 1 or watched[0].discoverKey <> "abc1" or watched[0].tmdbId <> "949" or watched[0].kind <> "movie" then stop
    if msPlexWatchItems("nope").count() <> 0 then stop
    if msPlexWatchPick(watched, {kind: "movie", title: "Heat", year: 1995, tmdbId: ""}) = invalid then stop
    if msPlexWatchPick(watched, {kind: "series", title: "Heat", year: 1995, tmdbId: ""}) <> invalid then stop
    if msPlexWatchPick(watched, {kind: "movie", title: "Heat", year: 2001, tmdbId: ""}) <> invalid then stop
    one = msCard({title: "Up", year: 2009, tmdbId: "1", ratingKey: "5"})
    list = msWatchToggle([], one)
    if list.count() <> 1 or msWatchToggle(list, one).count() <> 0 then stop
    waiting = [{key: "movie:1", card: one, state: "waiting"}]
    arrived = [{key: "movie:1", card: one, state: "ready"}]
    if msReadyUpdate({}, arrived, 10).newly.count() <> 0 then stop
    first = msReadyUpdate({}, waiting, 10)
    second = msReadyUpdate(first.board, arrived, 20)
    if second.newly.count() <> 1 or second.board.ready.count() <> 1 then stop
    if msReadyMessage(second.newly) <> "Up is ready to watch" then stop
    third = msReadyUpdate(second.board, arrived, 30)
    if third.newly.count() <> 0 or third.board.ready.count() <> 1 then stop
    if msReadyDismiss(third.board, one).ready.count() <> 0 then stop
    merge = {seen: {}, sources: [{done: false, buffer: [msCard({title: "Alien", ratingKey: "1"}), msCard({title: "Cars", ratingKey: "2"})]}, {done: false, buffer: [msCard({title: "Alien", playlistId: "7"}), msCard({title: "Brave", playlistId: "8"})]}]}
    all = []
    msMergeStep(merge, all)
    if all.count() <> 2 or all[0].playlistId <> "7" or all[1].title <> "Brave" then stop
    merge.sources[1].done = true
    msMergeStep(merge, all)
    if all.count() <> 3 or all[2].title <> "Cars" then stop
end sub

sub promptTests()
    if not msPromptRule(true, false, false, true, false) then stop
    if msPromptRule(false, false, false, true, false) or msPromptRule(true, true, false, true, false) then stop
    if msPromptRule(true, false, true, true, false) or msPromptRule(true, false, false, false, false) or msPromptRule(true, false, false, true, true) then stop
end sub

sub profilePlexTests()
    part = profilePlexAccount({categories: {mediaServers: {data: {plexAccount: {token: "t", name: "Sam", changedAt: 5}, seerr: {url: "http://s"}}}}})
    if part = invalid or part.token <> "t" or part.seerrUrl <> "http://s" then stop
    if profilePlexAccount({categories: {mediaServers: {data: {}}}}) <> invalid then stop
    if not profilePlexIsNews(part, invalid) or profilePlexIsNews(part, 5) or not profilePlexIsNews(part, 4) then stop
    gone = profilePlexAccount({categories: {mediaServers: {data: {plexAccount: {removed: true, changedAt: 9}}}}})
    if profilePlexIsNews(gone, invalid) or not profilePlexIsNews(gone, 5) then stop
    ' Odd types from another app read as not removed, never as a type mismatch.
    odd = profilePlexAccount({categories: {mediaServers: {data: {plexAccount: {removed: "true", token: "t", changedAt: 3}}}}})
    if odd = invalid or odd.removed then stop
    if msTrue("true") or msTrue(1) or msTrue(invalid) or not msTrue(true) then stop
end sub

sub setupTests()
    if msSetupStep("admin", false, false, "") <> "offer" then stop
    if msSetupStep("user", false, false, "Home") <> "finish" then stop
    if msSetupStep("child", false, false, "") <> "skip" then stop
    if msSetupStep("restricted", false, false, "") <> "skip" then stop
    if msSetupStep("admin", true, false, "") <> "skip" then stop
    if msSetupStep("admin", false, true, "Home") <> "skip" then stop
    copy = msSetupCopy("finish", "Basement")
    if copy.message <> "Your home uses Plex on Basement. Sign in to finish." or copy.buttons[1] <> "Skip for Now" then stop
    if msSetupCopy("offer", "").title <> "Movies and TV from your own servers" then stop
    if msSetupPinText("AB12") <> "On a phone or computer, go to plex.tv/link and enter AB12" then stop
    if msSetupFoundCopy("Basement", "http://10.0.0.5:5055").buttons[0] <> "Use It" then stop
    if msSetupFoundCopy("Basement", "").buttons.count() <> 1 then stop
    if msSetupAsksSameAccount(1) or not msSetupAsksSameAccount(2) then stop
    if msHostOf("https://192-168-1-5.abc123.plex.direct:32400") <> "192.168.1.5" then stop
    if msHostOf("http://Media.Local:9191/api?x=1") <> "media.local" then stop
    if msHostOf("http://user@host:1") <> "" then stop
    if msHostOf("http://[fe80::1]:32400/") <> "[fe80::1]" then stop
    found = msSeerrCandidates("10.0.0.9:5055", "https://10-0-0-9.h.plex.direct:32400", "http://10.0.0.2:9191")
    if found.count() <> 2 or found[0] <> "http://10.0.0.9:5055" or found[1] <> "http://10.0.0.2:5055" then stop
    if msSeerrCandidates("", "", "").count() <> 0 then stop
    if not msLooksLikeSeerr({version: "2.1.0"}) or msLooksLikeSeerr({}) or msLooksLikeSeerr(invalid) then stop
end sub

sub artTests()
    q = chr(34)
    ' Each tile has one key: studios for movies, networks for shows, collections by id.
    rows = msBrowseRows("movie", 12, true)
    if msArtKey(rows[0].cards[0], "movie") <> "collection:christmas" then stop
    if msArtKey(rows[1].cards[0], "movie") <> "brand:studio:2" then stop
    shows = msBrowseRows("series", 12, true)
    if msArtKey(shows[0].cards[0], "series") <> "brand:network:213" then stop
    if msArtKey(msCard({title: "Up", tmdbId: "1"}), "movie") <> "" then stop
    ' What to ask for: a logo path per brand, keyword names per collection, nothing already known.
    wanted = msArtWanted(rows, "movie", {"collection:christmas": "x"})
    if wanted[0].key <> "collection:halloween" or wanted[0].keywords[0] <> "halloween" then stop
    last = wanted[wanted.count() - 1]
    if last.key <> "brand:studio:1632" or last.path <> "/company/1632" then stop
    if msArtWanted(shows, "series", {})[0].path <> "/network/213" then stop
    ' Logos in white through TMDB's filter, except the solid ones; tints by name.
    netflix = "https://image.tmdb.org/t/p/w300/wwemzKWzjKYJFfCeiB57q3r4Bcm.png"
    if msArtWhite(netflix, "brand:network:213") <> "https://image.tmdb.org/t/p/w300_filter(duotone,ffffff,ffffff)/wwemzKWzjKYJFfCeiB57q3r4Bcm.png" then stop
    if msArtWhite(netflix, "brand:studio:174") <> netflix or msArtWhite(netflix, "brand:network:2") <> netflix or msArtWhite(netflix, "collection:christmas") <> netflix then stop
    if msArtWhite(invalid, "brand:network:213") <> invalid then stop
    if msTileHue("Netflix") <> msTileHue("Netflix") or left(msTileHue("HBO"), 2) <> "0x" then stop
    ' Logos: TMDB's path at w300, or none.
    if msArtLogoUrl(ParseJson("{" + q + "logo_path" + q + ":" + q + "/wwemzKWzjKYJFfCeiB57q3r4Bcm.png" + q + "}")) <> "https://image.tmdb.org/t/p/w300/wwemzKWzjKYJFfCeiB57q3r4Bcm.png" then stop
    if msArtLogoUrl(ParseJson("{" + q + "logo_path" + q + ":null}")) <> "" or msArtLogoUrl(invalid) <> "" or msArtLogoUrl("nope") <> "" then stop
    ' Keywords: only an exact name, any case.
    found = ParseJson("{" + q + "results" + q + ":[{" + q + "id" + q + ":1," + q + "name" + q + ":" + q + "christmas party" + q + "},{" + q + "id" + q + ":207317," + q + "name" + q + ":" + q + "Christmas" + q + "}]}")
    if msArtKeywordId(found, "christmas") <> "207317" or msArtKeywordId(found, "xmas") <> "" or msArtKeywordId(invalid, "christmas") <> "" then stop
    if msArtDiscoverQuery(["207317", "65"]) <> "with_keywords=207317%7C65&include_adult=false&sort_by=popularity.desc&page=1" then stop
    ' Backdrops: the first movie that has one, at w780.
    movies = ParseJson("{" + q + "results" + q + ":[{" + q + "backdrop_path" + q + ":null},{" + q + "backdrop_path" + q + ":" + q + "/b.jpg" + q + "}]}")
    if msArtBackdropUrl(movies) <> "https://image.tmdb.org/t/p/w780/b.jpg" then stop
    if msArtBackdropUrl(ParseJson("{" + q + "results" + q + ":[]}")) <> "" or msArtBackdropUrl(invalid) <> "" then stop
    ' Art goes on copies of the tiles, logos in white; a tile with none keeps its color.
    shown = msArtApply(rows, {"brand:studio:2": "https://image.tmdb.org/t/p/w300/d.png"}, "movie")
    if shown[1].cards[0].poster <> "https://image.tmdb.org/t/p/w300_filter(duotone,ffffff,ffffff)/d.png" or rows[1].cards[0].poster <> "" then stop
    if shown[1].cards[1].poster <> "" or shown[0].cards[0].poster <> "" then stop
    ' TMDB's line always; the key line only while no key is set; never under a spinner or nothing.
    if instr(1, msTmdbCredit(true), "not endorsed or certified by TMDB") = 0 or instr(1, msTmdbCredit(true), "API key") > 0 then stop
    if instr(1, msTmdbCredit(false), "API key") = 0 then stop
    if not msTmdbCreditShown("", 3) or msTmdbCreditShown("Loading...", 3) or msTmdbCreditShown("", 0) then stop
    ' The holiday in season is the pick only while its own name is the filter.
    season = msSeasonCollection(12)
    pick = msCard({kind: "collection", title: "Christmas", ratingKey: "christmas"})
    if not msSeasonPicked(pick, "Christmas", season) then stop
    if msSeasonPicked(pick, "elf", season) or msSeasonPicked(invalid, "Christmas", season) or msSeasonPicked(pick, "Christmas", invalid) then stop
    if msSeasonPicked(msCard({kind: "collection", title: "Halloween", ratingKey: "halloween"}), "Halloween", season) then stop
    if msSeasonPicked(msCard({kind: "brand", title: "Christmas", ratingKey: "christmas"}), "Christmas", season) then stop
end sub

sub libraryTests()
    ' The five sorts, ties in title order, undated titles last when oldest first.
    cards = [msCard({title: "b", year: 2001, rating: 7.0}), msCard({title: "A", year: 1999, rating: 8.5}), msCard({title: "c", year: 0}), msCard({title: "d", year: 2001, rating: 6.0})]
    if msSortCards(cards, "titleAsc")[0].title <> "A" then stop
    if msSortCards(cards, "titleDesc")[0].title <> "d" then stop
    newest = msSortCards(cards, "yearDesc")
    if newest[0].title <> "b" or newest[1].title <> "d" then stop
    oldest = msSortCards(cards, "yearAsc")
    if oldest[0].title <> "A" or oldest[3].title <> "c" then stop
    if msSortCards(cards, "ratingDesc")[0].title <> "A" then stop
    if msSortId("bogus") <> "titleAsc" or msSortId("yearAsc") <> "yearAsc" then stop
    if msSortNeedsAll("titleAsc") or not msSortNeedsAll("ratingDesc") then stop
    if msSortOptions().count() <> 5 or msSortOptions()[4].label <> "Rating · Highest" then stop
    ' The A to Z rail.
    letters = msRailLetters()
    if letters.count() <> 27 or letters[0] <> "#" or letters[1] <> "A" or letters[26] <> "Z" then stop
    if msTitleLetter(msCard({title: "alien"})) <> "A" or msTitleLetter(msCard({title: "9 to 5"})) <> "#" then stop
    if msTitleLetter(msCard({title: ""})) <> "#" then stop
    railCards = msSortCards(cards, "titleAsc")
    if msLetterIndex(railCards, "C") <> 2 or msLetterIndex(railCards, "Q") <> -1 then stop
    if not msRailShown("titleAsc", "", false) or not msRailShown("titleDesc", "", false) then stop
    if msRailShown("yearDesc", "", false) or msRailShown("titleAsc", "x", false) or msRailShown("titleAsc", "", true) then stop
    ' Provider pills: active, unlocked, not "custom", in id order; shown with two or more.
    providers = msProviders([{id: 7, name: "Beta"}, {id: 3, name: "Alpha"}, {id: 9, name: "custom"}, {id: 4, name: "Off", is_active: false}, {id: 5, name: "Locked", locked: true}, {id: 6, name: ""}])
    if providers.count() <> 3 or providers[0].name <> "Alpha" or providers[1].name <> "Provider 6" or providers[2].id <> "7" then stop
    pills = msProviderPills(providers)
    if pills.count() <> 4 or pills[0] <> "All Providers" then stop
    if msProviderPills([providers[0]]).count() <> 0 or msProviderPills(invalid).count() <> 0 then stop
    ' Remove from My Requests: only for requests that ended, kept by key.
    if msRequestEnded([{status: 3}]) <> 1 or msRequestEnded([{status: 4}, {status: 2}]) <> 0 or msRequestEnded([]) <> 0 then stop
    board = msRequestDismiss({waiting: ["movie:1"], ready: [], dismissed: ["movie:603"]}, msCard({kind: "movie", tmdbId: "603"}))
    if board.dismissed.count() <> 1 or board.waiting.count() <> 1 then stop
    board = msRequestDismiss(board, msCard({kind: "series", tmdbId: "1399"}))
    if board.dismissed[1] <> "series:1399" then stop
    ' Plex watch state from playlist playback.
    if not msWatchedAt(90, 100) or msWatchedAt(89, 100) or msWatchedAt(10, 0) then stop
    if not msSameLength(7200, 7300) or msSameLength(7200, 7700) or not msSameLength(600, 700) or msSameLength(0, 600) then stop
    ' Held reports: newest per title, fifty at most, dropped once Plex saw the title or after 30 days.
    held = msPendingAdd([], {server: "s", key: "1", position: 10, at: 100})
    held = msPendingAdd(held, {server: "s", key: "1", position: 20, at: 200})
    held = msPendingAdd(held, {server: "s", key: "2", position: 5, at: 150})
    if held.count() <> 2 or held[0].position <> 20 or msPendingWithout(held, "s", "2").count() <> 1 then stop
    for i = 3 to 60
        held = msPendingAdd(held, {server: "s", key: i.toStr(), at: 300})
    end for
    if held.count() <> 50 or held[49].key <> "60" then stop
    if not msPendingStale({at: 100}, 101, 200) or msPendingStale({at: 100}, 99, 200) or not msPendingStale({at: 100}, 0, 100 + 31 * 86400) then stop
    ' When this Roku last played each title, newest 200 kept.
    seen = msSeenKeep({a: 5, b: 9}, "c", 50)
    if seen.c <> 50 or seen.a <> 5 then stop
    ' Plex's state wins only when newer: watched, or a position for a copy of the same length.
    if msPlexMarkPatch({seenAt: 100, offset: 600, duration: 7200}, 100, 7200) <> invalid then stop
    patch = msPlexMarkPatch({seenAt: 200, offset: 600, duration: 7200}, 100, 7250)
    if patch.position <> 600 or patch.duration <> 7250 or patch.watched then stop
    if msPlexMarkPatch({seenAt: 200, offset: 600, duration: 7200}, 100, 5400) <> invalid then stop
    if not msPlexMarkPatch({seenAt: 200, offset: 0, viewCount: 1, duration: 7200}, 0, 0).watched then stop
    if msPlexMarkPatch({seenAt: 200, offset: 0, viewCount: 0}, 0, 0) <> invalid then stop
    plexItems = [{title: "Dune", year: 1984, tmdbId: "841", ratingKey: "1"}, {title: "Dune", year: 2021, tmdbId: "438631", ratingKey: "2"}]
    if msPlexCopy(plexItems, "438631", "x", 0).ratingKey <> "2" then stop
    if msPlexCopy(plexItems, "", "EN - Dune (2021)", 2021).ratingKey <> "2" then stop
    if msPlexCopy(plexItems, "", "Arrival", 2016) <> invalid then stop
    if msPlexEpisode([{season: 1, episode: 2, ratingKey: "a"}, {season: 2, episode: 1, ratingKey: "b"}], 2, 1).ratingKey <> "b" then stop
    if msSearchTitle("EN - Dune  (2021) [4K]") <> "Dune" or msSearchTitle("Arrival - 2016") <> "Arrival" then stop
    ' The header.
    if msLibraryHeading("movie", "", "") <> "All Movies" or msLibraryHeading("series", "", "") <> "All TV Shows" then stop
    if msLibraryHeading("movie", "dune", "") <> "Results" or msLibraryHeading("movie", "Pixar", "Pixar") <> "Pixar" then stop
    if msLibraryCount(1234, true) <> "1,234+" or msLibraryCount(12, false) <> "12" or msLibraryCount(2005, false) <> "2,005" then stop
    if msLibraryEmpty("series", "", "") <> "No TV Shows" or msLibraryEmpty("movie", "x", "") <> "No results" or msLibraryEmpty("movie", "Christmas", "Christmas") <> "No Christmas titles found" then stop
    ' Badges only while narrowed, except a download.
    ' Every poster keeps its badge, plain grid or narrowed.
    if msLibraryBadge({badge: "In Playlist", status: 0}) <> "In Playlist" then stop
    if msLibraryBadge({badge: "On Plex", status: 0}) <> "On Plex" then stop
    if msLibraryBadge({badge: "x", status: 3, downloading: true, percent: 40}) <> "Downloading 40%" then stop
    ' Browse by: collections first with the season tagged, then studios.
    items = msBrowseByItems("movie", 12, true)
    if items[0].label <> "Christmas · this season" or items[0].card.kind <> "collection" then stop
    if items[items.count() - 1].label <> "Lionsgate" then stop
    if msBrowseByItems("series", 12, true).count() <> 16 then stop
    if msBrowseByItems("series", 12, false).count() <> 0 then stop
    ' Genre pills and the Filter toggle.
    pills = msGenrePills(["Action", "Comedy", "Drama"], ["Comedy"])
    if pills.count() <> 3 or pills[0] <> "All" or pills[2] <> "Drama" then stop
    hidden = msToggleName(["Comedy"], "Drama")
    if hidden.count() <> 2 then stop
    if msToggleName(hidden, "Comedy").count() <> 1 then stop
    ' Playlist matches: an hour for a hit, half an hour for a miss.
    cache = {}
    msMatchCacheKeep(cache, "movie|a", "42", 1000)
    msMatchCacheKeep(cache, "movie|b", "", 1000)
    if msMatchCacheLook(cache, "movie|a", 4000) <> "42" then stop
    if msMatchCacheLook(cache, "movie|b", 2000) <> "" then stop
    if msMatchCacheLook(cache, "movie|b", 3000) <> invalid then stop
    if msMatchCacheLook(cache, "movie|c", 1000) <> invalid then stop
    msMatchCachePrune(cache, 3000)
    if cache.count() <> 1 then stop
    msMatchCachePrune(cache, 5000)
    if cache.count() <> 0 then stop
    if msMatchCacheKey(msCard({kind: "series", tmdbId: "9"})) <> "series|series:9" then stop
    ' Playlist titles linked to their Plex copies.
    index = msPlexIndex([{tmdbId: "5", title: "Up", year: 2009, ratingKey: "p1"}, {tmdbId: "", title: "Heat", year: 1995, ratingKey: "p2"}])
    linked = [msCard({title: "Up", year: 2009, tmdbId: "5", playlistId: "1"}), msCard({title: "HEAT", year: 1995, playlistId: "2"}), msCard({title: "Heat", year: 2013, playlistId: "3"})]
    if msPlexLink(linked, index) <> 2 then stop
    if linked[0].ratingKey <> "p1" or linked[0].badge <> "Plex + Playlist" or linked[1].ratingKey <> "p2" or linked[2].ratingKey <> "" then stop
    ' Ratings with one decimal, hidden at zero.
    if msRatingText(7.46) <> "7.5" or msRatingText(0) <> "" or msRatingText(invalid) <> "" then stop
    if msRatingValue("6.8") < 6.79 or msRatingValue(invalid) > 0.01 then stop
end sub

sub titleTests()
    ' The meta line: year, runtime, first genre, then the rating.
    if msTitleMeta(2021, 155, ["Science Fiction", "Drama"], 7.94) <> "2021 · 2h 35m · Science Fiction · ★ 7.9" then stop
    if msTitleMeta(0, 45, [], 0) <> "45m" or msTitleMeta(1999, 0, [], 8) <> "1999 · ★ 8.0" then stop
    if msRuntimeText(120) <> "2h" or msRuntimeText(0) <> "" then stop
    if msDateText("2021-10-22") <> "Oct 22, 2021" or msDateText("2021-03-03T00:00:00Z") <> "Mar 3, 2021" or msDateText("soon") <> "" then stop
    ' Play labels.
    if msPlayLabel("Plex", 0, 100, 0, 0) <> "Play from Plex" then stop
    if msPlayLabel("Plex", 86 * 60 + 1, 128 * 60, 0, 0) <> "Resume from Plex · 42 min left" then stop
    if msPlayLabel("Playlist", 0, 0, 1, 2) <> "Play S1 E2 from Playlist" then stop
    ' The status card where Request was.
    if msStatusCard(msCard({tmdbId: "1", status: 2})).title <> "Requested for Plex" then stop
    card = msCard({tmdbId: "1", status: 3, downloading: true, percent: 40})
    card.minutesLeft = 75
    status = msStatusCard(card)
    if status.title <> "Downloading to Plex" or status.note <> "40%, about 1h 15m left" or status.percent <> 40 then stop
    if msStatusCard(msCard({tmdbId: "1", status: 5})).title <> "Ready on Plex" then stop
    if msStatusCard(msCard({tmdbId: "1", status: 5, ratingKey: "9"})) <> invalid then stop
    if msStatusCard(msCard({tmdbId: "1"})) <> invalid then stop
    ' Details from the request server and Plex, merged, then the facts grid.
    q = chr(34)
    seerrJson = "{" + q + "backdropPath" + q + ":" + q + "/b.jpg" + q + "," + q + "runtime" + q + ":148," + q + "voteAverage" + q + ":8.3," + q + "releaseDate" + q + ":" + q + "2010-07-15" + q + "," + q + "genres" + q + ":[{" + q + "name" + q + ":" + q + "Action" + q + "}]," + q + "credits" + q + ":{" + q + "cast" + q + ":[{" + q + "name" + q + ":" + q + "Leo" + q + "," + q + "character" + q + ":" + q + "Cobb" + q + "," + q + "profilePath" + q + ":" + q + "/l.jpg" + q + "}]," + q + "crew" + q + ":[{" + q + "job" + q + ":" + q + "Director" + q + "," + q + "name" + q + ":" + q + "Chris" + q + "}]}," + q + "relatedVideos" + q + ":[{" + q + "type" + q + ":" + q + "Trailer" + q + "," + q + "site" + q + ":" + q + "YouTube" + q + "," + q + "key" + q + ":" + q + "abc" + q + "}]}"
    details = msSeerrDetails(ParseJson(seerrJson))
    if details.backdrop <> "https://image.tmdb.org/t/p/w1280/b.jpg" or details.minutes <> 148 or details.trailer <> "abc" then stop
    if details.cast[0].photo <> "https://image.tmdb.org/t/p/w185/l.jpg" or details.directors[0] <> "Chris" then stop
    plexJson = "{" + q + "art" + q + ":" + q + "/a" + q + "," + q + "duration" + q + ":3600000," + q + "Country" + q + ":[{" + q + "tag" + q + ":" + q + "USA" + q + "}]}"
    plex = msPlexDetails(ParseJson(plexJson), {uri: "http://p", token: "t"})
    if plex.minutes <> 60 or instr(1, plex.backdrop, "http://p/photo/") <> 1 then stop
    merged = msMergeDetails(details, plex)
    if merged.minutes <> 148 or merged.countries[0] <> "USA" then stop
    facts = msFacts(merged, "movie")
    labels = []
    for each fact in facts
        labels.push(fact.label)
    end for
    if labels.join(",") <> "Genre,Released,Runtime,Director,Country" then stop
    if facts[1].value <> "Jul 15, 2010" or facts[2].value <> "2h 28m" then stop
    show = msEmptyDetails()
    show.seasons = 3
    show.episodes = 24
    if msFacts(show, "series")[0].value <> "3 seasons, 24 episodes" then stop
    ' A bare year is not shown as Released.
    yearOnly = msEmptyDetails()
    yearOnly.released = "2010"
    if msFacts(yearOnly, "movie").count() <> 0 then stop
    if msNextAirText({season: 2, episode: 5, airDate: "2026-12-18"}, "2026-12-18T10:00:00Z") <> "Next episode (S2 E5) today" then stop
    ' The next episode's air date, and the strip's lines.
    if msNextAirText({season: 2, episode: 5, airDate: "2026-12-19"}, "2026-12-18T10:00:00Z") <> "Next episode (S2 E5) tomorrow" then stop
    if msNextAirText({season: 2, episode: 5, airDate: "2027-01-03"}, "2026-12-18") <> "Next episode (S2 E5) on Jan 3, 2027" then stop
    if msNextAirText({season: 2, episode: 5, airDate: "2026-12-01"}, "2026-12-18") <> "" or msNextAirText(invalid, "2026-12-18") <> "" then stop
    if msEpisodeLine(42, "2021-03-03") <> "42m · Mar 3, 2021" or msEpisodeLine(0, "") <> "" then stop
    seasons = msEpisodeSeasons([{season: 2}, {season: 1}, {season: 2}])
    if seasons.count() <> 2 or seasons[0] <> 1 then stop
end sub

sub forYouTests()
    ' My Requests' notes.
    if msRequestNote(1, msCard({tmdbId: "1"})) <> "Waiting for approval" then stop
    if msRequestNote(3, msCard({tmdbId: "1"})) <> "Declined" or msRequestNote(4, msCard({tmdbId: "1"})) <> "Failed" then stop
    going = msCard({tmdbId: "1", status: 3, downloading: true, percent: 30})
    going.minutesLeft = 12
    if msRequestNote(2, going) <> "Downloading 30%, about 12 min left" then stop
    if msRequestNote(2, msCard({tmdbId: "1", status: 5})) <> "Not in Plex yet" then stop
    if msRequestNote(2, msCard({tmdbId: "1", status: 5, ratingKey: "4"})) <> "Ready" then stop
    if msRequestNote(2, msCard({tmdbId: "1", status: 2})) <> "Searching" then stop
    if msNewTag("season") <> "New Season" or msNewTag("episode") <> "New Episodes" or msNewTag("movie") <> "New" then stop
    if msBadgeColor("New Season") <> "0x22A861FF" then stop
    ' Poster pills and title page tints in the other AerioTV apps' colors.
    if msPosterBadge("Requested").ink <> "0x231600FF" or msPosterBadge("In Playlist").fill <> "0x0FB5AEFF" then stop
    if msPosterBadge("Downloading 40%").fill <> "0x8B5CF6FF" or msPosterBadge("Plex + Playlist").fill <> "0x22A861FF" then stop
    if msPosterBadge("Searching").fill <> "0x202733E6" or msPosterBadge("Ready").fill <> "0x22A861FF" then stop
    if msDetailBadge("Not on Plex yet").ink <> "0x8CC4FFFF" or msDetailBadge("On Plex").fill <> "0x22A86133" then stop
    continuing = msShelfCards("Continue Watching", [msCard({badge: "On Plex", rating: 7.0})])[0]
    if continuing.badge <> "On Plex" or continuing.rating <> 0 then stop
    if msShelfCards("Ready to Watch", [msCard({badge: "On Plex", rating: 7.0})])[0].badge <> "On Plex" then stop
    if msShelfCards("New in Your Library", [msCard({badge: "New", rating: 7.0})])[0].rating <> 0 then stop
    if msShelfCards("Trending Movies", [msCard({badge: "Request", rating: 7.0})])[0].badge <> "Request" then stop
    ' Turns, no repeats, a limit.
    a = [msCard({tmdbId: "1"}), msCard({tmdbId: "2"}), msCard({tmdbId: "3"})]
    b = [msCard({tmdbId: "9"}), msCard({tmdbId: "2"})]
    mixed = msInterleave(a, b, 4, {})
    if mixed.count() <> 4 or mixed[0].tmdbId <> "1" or mixed[1].tmdbId <> "9" or mixed[2].tmdbId <> "2" or mixed[3].tmdbId <> "3" then stop
    if msInterleave(a, b, 10, {"movie:1": true}).count() <> 3 then stop
    ' The playlist's progress as cards, an episode standing for its series.
    progress = [{kind: "movie", id: "7", title: "Up", position: 600, duration: 1200}, {kind: "episode", id: "8", title: "Pilot", seriesId: "3", seriesTitle: "Lost", position: 60, duration: 2400}, {kind: "episode", id: "9", title: "Two", seriesId: "3", seriesTitle: "Lost", position: 60, duration: 2400}]
    movies = msPlaylistProgressCards(progress, "movie")
    if movies.count() <> 1 or movies[0].playlistId <> "7" or movies[0].progress < 0.49 or movies[0].badge <> "In Playlist" then stop
    shows = msPlaylistProgressCards(progress, "series")
    if shows.count() <> 1 or shows[0].title <> "Lost" or shows[0].playlistId <> "3" then stop
    if msPlaylistResume(progress, msCard({kind: "movie", playlistId: "7"})).position <> 600 then stop
    if msPlaylistResume(progress, msCard({kind: "movie", playlistId: "1"})).position <> 0 then stop
    ' Hidden titles.
    hidden = msHiddenToggle([], msCard({title: "Up", year: 2009, tmdbId: "5"}))
    if hidden.count() <> 1 or hidden[0].key <> "movie:5" then stop
    kept = msWithoutHidden([msCard({title: "Up", year: 2009, playlistId: "4"}), msCard({title: "Heat", year: 1995})], hidden)
    if kept.count() <> 1 or kept[0].title <> "Heat" then stop
    if msHiddenToggle(hidden, msCard({title: "Up", year: 2009, tmdbId: "5"})).count() <> 0 then stop
end sub

sub searchTests()
    if msBrandNamed(" pixar ", "movie").ratingKey <> "3" or msBrandNamed("Pixar", "series") <> invalid or msBrandNamed("Pix", "movie") <> invalid then stop
    if msBrandNamed("Peacock", "series").kind <> "brand" then stop
    q = chr(34)
    body = ParseJson("{" + q + "results" + q + ":[{" + q + "mediaType" + q + ":" + q + "movie" + q + "," + q + "id" + q + ":1," + q + "title" + q + ":" + q + "Tom" + q + "},{" + q + "mediaType" + q + ":" + q + "person" + q + "," + q + "id" + q + ":31," + q + "name" + q + ":" + q + "Tom Hanks" + q + "}]}")
    person = msSearchPerson(body, "tom hanks")
    if person = invalid or person.id <> "31" or person.name <> "Tom Hanks" then stop
    if msSearchPerson(body, "to") <> invalid or msSearchPerson(body, "meryl") <> invalid then stop
    credits = ParseJson("{" + q + "cast" + q + ":[{" + q + "mediaType" + q + ":" + q + "movie" + q + "," + q + "id" + q + ":2," + q + "title" + q + ":" + q + "Big" + q + "," + q + "popularity" + q + ":5},{" + q + "mediaType" + q + ":" + q + "movie" + q + "," + q + "id" + q + ":3," + q + "title" + q + ":" + q + "Cast Away" + q + "," + q + "popularity" + q + ":9.5},{" + q + "mediaType" + q + ":" + q + "tv" + q + "," + q + "id" + q + ":4," + q + "name" + q + ":" + q + "Show" + q + "}]," + q + "crew" + q + ":[{" + q + "mediaType" + q + ":" + q + "movie" + q + "," + q + "id" + q + ":3," + q + "title" + q + ":" + q + "Cast Away" + q + "}]}")
    cards = msPersonCards(credits, "movie", 20)
    if cards.count() <> 2 or cards[0].title <> "Cast Away" then stop
    if msPersonCards(credits, "series", 20).count() <> 1 then stop
    if msBadgeColor("This season") <> "0x202733E6" then stop
end sub

sub settingsTests()
    sections = [{id: "1", title: "Movies", kind: "movie"}, {id: "2", title: "Kids", kind: "movie"}]
    on = msSectionsOn(sections, ["2"])
    if on.count() <> 1 or on[0].id <> "1" or msSectionsOn(sections, []).count() <> 2 then stop
    if msRouteLabel({local: true}) <> "Home network" or msRouteLabel({relay: true, local: false}) <> "Plex Relay" or msRouteLabel({}) <> "Away from home" then stop
    if msSeerrState({seerrUrl: "", seerrCookie: ""}) <> "Not connected" or msSeerrState({seerrUrl: "http://s", seerrCookie: ""}) <> "Sign-in needed" or msSeerrState({seerrUrl: "http://s", seerrCookie: "c"}) <> "Connected" then stop
    if msOnOff(true) <> "On" or msOnOff(false) <> "Off" then stop
    ordered = msProbeOrder([{id: "o", owned: true, connections: [{uri: "http://o", local: true}]}], "")
    if not ordered[0].local or ordered[0].relay then stop
end sub
