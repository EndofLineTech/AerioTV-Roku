' Where the media server screens join the app (components/MediaServerNavigation.brs): who may open
' them, what the hub is given, taking another device's sign-in, background checks during playback,
' and Plex watch reports from playlist playback (every 10 seconds, watched at 90%, stopped at end).

sub main()
    allowedTests()
    adoptTests()
    openHubTests()
    hubEventTests()
    readyDueTests()
    progressTests()
    reportedTests()
    severalReportedTests()
    detailOpenedTests()
    serverPlayedTests()
    tDone("MediaServerNavigation")
end sub

' ---- The app around the hub, stood in for ----

function currentUserSettingsRole() as string
    return m.tRole
end function

function connectionStoreEntry(store as dynamic, id as dynamic) as dynamic
    return m.tConnection
end function

function loadDispatcharrSyncSettings(registry as dynamic) as object
    return {enabled: m.tSyncOn = true}
end function

sub stopPlayback()
    m.tStopped = true
end sub

function vodState(value as dynamic) as object
    return m.tVod
end function

function vodResumePosition(entry as object, duration as dynamic) as integer
    return entry.position
end function

function vodStateEntry(value as dynamic, item as object) as dynamic
    return m.tVodEntry
end function

sub saveVodChange(item as object, patch as object)
    m.tSaved.push({item: item, patch: patch})
end sub

sub openVodLibrary(kind as string)
    m.tOpenedLibrary = kind
    m.page = m.tLibraryPage
end sub

sub handlePendingLaunch()
    m.tResumed = true
end sub

function uiNow() as integer
    return m.tNow
end function

function fakeNode(id as string) as object
    node = msNewNode("Node")
    node.id = id
    node.calls = []
    node.findNode = function(id as string) as dynamic
        return m.found[id]
    end function
    node.found = {}
    node.callFunc = function(name as string, data = invalid as dynamic) as dynamic
        m.calls.push({name: name, data: data})
        return invalid
    end function
    return node
end function

sub resetScene(role = "admin" as string)
    tRegistryReset()
    tNodesReset()
    m.global = invalid
    m.tRole = role
    m.tConnection = {provider: "dispatcharr"}
    m.tSyncOn = true
    m.tStopped = false
    m.tVod = []
    m.tVodEntry = invalid
    m.tSaved = []
    m.tOpenedLibrary = invalid
    m.tLibraryPage = "library"
    m.tResumed = false
    m.tNow = 1000
    m.accountIdentity = "alice"
    m.apiKey = "fake-playlist-key"
    m.baseUrl = "http://playlist.test/"
    m.serverAccountId = "7"
    m.xcUsername = "xu"
    m.xcPassword = "xp"
    m.registry = {values: {tmdbApiKey: "fake-tmdb"}, read: function(key as string) as dynamic
        return m.values[key]
    end function}
    m.accountPreferences = {vod: "x"}
    m.capabilities = {movies: "allowed", series: "denied"}
    m.connectionStore = {}
    m.selectedConnectionId = "c1"
    m.guide = {active: true, visible: true}
    m.screen = {visible: true}
    m.video = invalid
    m.vod = {}
    m.page = "guide"
    m.mediaHub = invalid
    m.mediaHubReturn = invalid
    m.mediaBypass = invalid
    m.plexPlay = invalid
    m.plexTasks = invalid
    m.pendingLaunch = invalid
    m.top = fakeNode("scene")
    m.top.found.mediaHub = fakeNode("mediaHub")
    m.top.found.mediaReady = fakeNode("mediaReady")
end sub

sub signedIn()
    msStoreOwner("alice")
    msStoreWrite({plexToken: "fake-account-token", serverId: "srv-1", serverUri: "http://plex.test:32400", serverToken: "fake-server-token"})
end sub

' ---- Tests ----

sub allowedTests()
    resetScene("admin")
    tCheck(mediaHubAllowed(), "an admin")
    m.tRole = "user"
    tCheck(mediaHubAllowed(), "an adult user")
    m.tRole = "child"
    tCheck(not mediaHubAllowed(), "never a child")
    m.tRole = ""
    tCheck(not mediaHubAllowed(), "no profile role")
end sub

sub adoptTests()
    resetScene()
    adoptProfileSignIn()
    task = tLastNode("MediaServerTask")
    tCheck(task <> invalid, "a task asks for the profile's synced sign-in")
    tEqual(task.request, {op: "adopt", baseUrl: "http://playlist.test", apiKey: "fake-playlist-key", authMode: "", userAgent: ""}, "with the playlist's address and key")
    tEqual(task.control, "RUN", "and runs")
    tEqual(msOwnSection(), "AerioTVMedia.owner-alice", "the profile's own section is named")
    resetScene()
    m.tSyncOn = false
    adoptProfileSignIn()
    tEqual(tNodesOf("MediaServerTask").count(), 0, "not without Dispatcharr Sync")
    resetScene()
    m.tConnection = {provider: "xtream"}
    adoptProfileSignIn()
    tEqual(tNodesOf("MediaServerTask").count(), 0, "not on an Xtream playlist")
    m.tConnection = invalid
    adoptProfileSignIn()
    tEqual(tNodesOf("MediaServerTask").count(), 0, "not without a playlist")
    resetScene("child")
    adoptProfileSignIn()
    tEqual(tNodesOf("MediaServerTask").count(), 0, "not for a child")
    tEqual(msOwnSection(), "AerioTVMedia.owner-alice", "the owner is still set for a child")
    resetScene()
    m.accountIdentity = ""
    adoptProfileSignIn()
    tEqual(tNodesOf("MediaServerTask").count(), 0, "not without a profile")
end sub

sub openHubTests()
    resetScene()
    tCheck(not openMediaHub("movie", "home"), "nothing to open before a server is set up")
    tCheck(not m.tStopped, "playback is left alone")
    tCheck(openMediaHub("movie", "settings"), "Settings opens with nothing set up")
    resetScene()
    signedIn()
    m.tVod = [{kind: "movie", id: "501", title: "Northern Static", watchlist: true, hidden: false, position: 600, duration: 6000, touch: 5}, {kind: "episode", id: "e1", title: "Pilot", seriesId: "s9", seriesTitle: "Prairie Doctors", watchlist: false, hidden: false, position: 60, duration: 2700, touch: 9}, {kind: "series", id: "s2", title: "Hidden", watchlist: true, hidden: true, position: 0, duration: 0, touch: 1}, {kind: "movie", id: "502", title: "Unstarted", watchlist: false, hidden: false, position: 0, duration: 6000, touch: 2}]
    tCheck(openMediaHub("movie", "home"), "opened")
    tCheck(m.tStopped, "live TV stops")
    tEqual(m.page, "media", "the media page")
    tCheck(not m.guide.visible and not m.guide.active and not m.screen.visible, "the guide is put away")
    hub = m.top.found.mediaHub
    tCheck(hub.active and hub.focused, "the hub is active and focused")
    tEqual(hub.observers, {exitRequested: "onMediaHubExit", playlistRequested: "onMediaPlaylist", watchlistRemoved: "onMediaWatchlistRemoved", progressCleared: "onMediaProgressCleared", serverPlayed: "onServerPlayed", notice: "onMediaNotice"}, "the hub's events are heard")
    config = hub.config
    tEqual(config.apiKey, "fake-playlist-key", "the playlist key")
    tCheck(not config.xtream, "a Dispatcharr playlist")
    tEqual(config.saved.count(), 1, "To Watch titles that are not hidden")
    tEqual(config.progress.count(), 2, "titles in progress")
    tEqual(config.progress[0].id, "e1", "the most recent first")
    tEqual(config.tmdbKey, "fake-tmdb", "the TMDB key")
    tEqual(config.permissions, {movies: true, series: false}, "what the playlist allows")
    tEqual(config.role, "admin", "the role")
    m.tConnection = {provider: "xtream"}
    openMediaHub("series", "home")
    tEqual([hub.config.apiKey, hub.config.username, hub.config.password, hub.config.xtream], ["", "xu", "xp", true], "an Xtream sign-in instead of a key")
    m.mediaBypass = true
    tCheck(not openMediaHub("movie", "home"), "the playlist's own page asked for is not taken over")
    m.mediaBypass = false
    m.tRole = "child"
    tCheck(not openMediaHub("movie", "home"), "never for a child")
    m.tRole = "admin"
    m.global = {profilegateclosed: true}
    tCheck(not openMediaHub("movie", "home"), "not while the profile gate is closed")
end sub

sub hubEventTests()
    resetScene()
    closeMediaHub()
    tEqual(m.mediaHub, invalid, "nothing to close")
    signedIn()
    openMediaHub("movie", "home")
    m.pendingLaunch = {kind: "vod"}
    onMediaHubExit()
    tCheck(not m.mediaHub.active, "the hub closes")
    tEqual(m.mediaHub.config, {}, "and forgets its setup")
    tEqual(m.page, "guide", "back to the guide")
    tCheck(m.guide.visible and m.guide.active, "shown")
    tCheck(m.tResumed, "a waiting deep link carries on")
    ' The playlist's own page, then back to the hub.
    openMediaHub("movie", "home")
    onMediaPlaylist(tEvent(m.mediaHub, {kind: "movie", id: "501", query: "Northern", play: true}))
    tEqual(m.tOpenedLibrary, "movie", "the playlist's movies")
    tEqual(m.mediaBypass, false, "the bypass is only for that open")
    tEqual(m.vod.searchSelection, {accountScope: "http://playlist.test|7", kind: "movie", id: "501", query: "Northern", play: true, restart: false}, "the title is picked on a Dispatcharr playlist")
    tCheck(reopenMediaHub(), "back to the hub")
    tEqual(m.mediaHub.config.open, "back", "where it was")
    tCheck(not reopenMediaHub(), "only once")
    m.tConnection = {provider: "xtream"}
    onMediaPlaylist(tEvent(m.mediaHub, {kind: "series", id: "9", query: "", restart: true}))
    tEqual(m.vod.searchSelection, {direct: true, accountScope: "alice", kind: "series", id: "9", query: "", play: false, restart: true}, "or directly on Xtream")
    m.vod.searchSelection = invalid
    onMediaPlaylist(tEvent(m.mediaHub, {kind: "movie", id: ""}))
    tEqual(m.vod.searchSelection, invalid, "nothing to pick")
    m.tLibraryPage = "guide"
    onMediaPlaylist(tEvent(m.mediaHub, {kind: "movie", id: "1"}))
    tEqual(m.vod.searchSelection, invalid, "the library did not open")
    item = {key: "v1"}
    onMediaProgressCleared(tEvent(invalid, item))
    onMediaWatchlistRemoved(tEvent(invalid, item))
    tEqual(m.tSaved, [{item: item, patch: {position: 0}}, {item: item, patch: {watchlist: false}}], "resume point and To Watch are cleared on the playlist title")
    onMediaNotice(tEvent(invalid, "Glass Orchard is ready to watch"))
    tEqual(m.top.found.mediaReady.calls, [{name: "announce", data: "Glass Orchard is ready to watch"}], "a notice is announced")
end sub

sub readyDueTests()
    resetScene()
    watcher = m.top.found.mediaReady
    onMediaReadyDue()
    tEqual(watcher.calls[0].name, "check", "checked when nothing plays")
    m.video = {state: "playing"}
    onMediaReadyDue()
    tEqual(watcher.calls[1].name, "later", "put off during live TV")
    tCheck(mediaPlaybackBusy(), "live TV is busy")
    m.video = {state: "stopped"}
    tCheck(not mediaPlaybackBusy(), "stopped is not")
    hubPlayer = fakeNode("player")
    hubPlayer.found.video = {state: "buffering"}
    m.top.found.mediaHub.found.player = hubPlayer
    tCheck(mediaPlaybackBusy(), "a Plex title playing in the hub")
    m.top.found.mediaHub.found.player = invalid
    onDemand = fakeNode("onDemandPlayer")
    onDemand.found.mediaVideo = {state: "paused"}
    tCheck(not mediaPlaybackBusy(), "a paused playlist title does not hold checks")
    onDemand.found.mediaVideo = {state: "playing"}
    m.top.found.onDemandPlayer = onDemand
    tCheck(mediaPlaybackBusy(), "a playlist title playing")
    m.tRole = "child"
    count = watcher.calls.count()
    onMediaReadyDue()
    tEqual(watcher.calls.count(), count, "never for a child")
end sub

function movieItem() as object
    return {kind: "movie", key: "v501", tmdbId: "900102", title: "Northern Static", year: "2023"}
end function

function reports() as object
    out = []
    for each task in tNodesOf("MediaServerTask")
        out.push(task.request.state)
    end for
    return out
end function

sub progressTests()
    resetScene()
    item = movieItem()
    playlistPlexProgress(item, {position: 60, duration: 6000}, "alice", false)
    tEqual(reports(), [], "no Plex, no reports")
    tCheck(m.plexPlay.off, "and none for this title")
    resetScene()
    signedIn()
    playlistPlexProgress({kind: "live"}, {position: 60, duration: 6000}, "alice", false)
    tEqual(m.plexPlay, invalid, "live TV is not reported")
    playlistPlexProgress(item, {position: 0, duration: 6000}, "alice", false)
    tEqual(reports(), [], "nothing before it starts")
    playlistPlexProgress(item, {position: 60, duration: 6000}, "alice", false)
    tEqual(reports(), ["playing"], "playing is reported")
    request = tLastNode("MediaServerTask").request
    tEqual([request.op, request.title, request.year, request.position, request.duration, request.identity], ["playlistPlayed", "Northern Static", 2023, 60, 6000, "alice"], "with what Plex needs to find it")
    tEqual(tLastNode("MediaServerTask").observers.result, "onPlaylistReported", "its answer is heard")
    m.tNow = 1009
    playlistPlexProgress(item, {position: 69, duration: 6000}, "alice", false)
    tEqual(reports().count(), 1, "not again within ten seconds")
    m.tNow = 1010
    playlistPlexProgress(item, {position: 70, duration: 6000}, "alice", false)
    tEqual(reports().count(), 2, "every ten seconds")
    m.tNow = 1011
    playlistPlexProgress(item, {position: 5400, duration: 6000}, "alice", false)
    tEqual(reports(), ["playing", "playing", "watched"], "watched at 90 percent, at once")
    m.tNow = 1100
    playlistPlexProgress(item, {position: 5500, duration: 6000}, "alice", false)
    tEqual(reports().count(), 3, "watched once, and no more positions after")
    playlistPlexProgress(item, {position: 5900, duration: 6000}, "alice", true)
    tEqual(reports().count(), 3, "no stopped report after watched")
    tCheck(m.plexPlay.stopped, "the title is done")
    tCheck(msNumber(msStoreRead().playlistSeen["v501"]) > 0, "this Roku's play is remembered")
    playlistPlexProgress(item, {position: 60, duration: 6000}, "alice", false)
    tEqual(reports().count(), 3, "nothing after the end")
    ' Another title starts over; stopping early reports stopped.
    playlistPlexProgress({kind: "episode", key: "ve1", seriesTitle: "Prairie Doctors", season: "2", episode: "1"}, {position: 100, duration: 2700}, "bob", false)
    tEqual(m.plexPlay.identity, "bob", "a new title")
    tEqual(tLastNode("MediaServerTask").request.season, 2, "its season")
    playlistPlexProgress({kind: "episode", key: "ve1"}, {position: 200, duration: 2700}, "bob", true)
    tEqual(reports()[reports().count() - 1], "stopped", "stopped at the end")
    ' A finished flag counts as the whole length.
    playlistPlexProgress(item, {position: 10, duration: 6000, finished: true}, "carol", false)
    tEqual(reports()[reports().count() - 1], "watched", "finished is watched")
    ' A title Plex does not have stops reporting positions.
    playlistPlexProgress(item, {position: 10, duration: 6000}, "dave", false)
    m.plexPlay.target = {none: true}
    m.tNow = 2000
    before = reports().count()
    playlistPlexProgress(item, {position: 20, duration: 6000}, "dave", false)
    tEqual(reports().count(), before, "no positions for a title Plex does not have")
    ' Setup's switch off.
    msStoreWrite({playlistWatch: false})
    playlistPlexProgress(item, {position: 20, duration: 6000}, "erin", false)
    tCheck(m.plexPlay.off, "Update Plex from playlist playback is off")
end sub

' The states sent so far; a report still waiting has no request yet.
function told() as object
    out = []
    for each task in tNodesOf("MediaServerTask")
        if task.request <> invalid then out.push(task.request.state)
    end for
    return out
end function

' With Emby set up the reports go in order, one at a time, to every server at once.
sub severalReportedTests()
    resetScene()
    msStoreOwner("alice")
    msStoreWrite({emby: {id: "8d3c", name: "Home Emby", address: "http://emby.test:8096", token: "token-secret", userId: "user-1"}})
    item = movieItem()
    m.msTelling = invalid
    m.msTellWaiting = invalid
    playlistPlexProgress(item, {position: 60, duration: 6000}, "alice", false)
    first = tLastNode("MediaServerTask")
    tEqual([first.control, first.request.op, first.request.state], ["RUN", "playlistPlayed", "playing"], "Emby alone is told too")
    m.tNow = 1010
    playlistPlexProgress(item, {position: 70, duration: 6000}, "alice", false)
    m.tNow = 1020
    playlistPlexProgress(item, {position: 80, duration: 6000}, "alice", false)
    playlistPlexProgress(item, {position: 85, duration: 6000}, "alice", true)
    tEqual(told(), ["playing"], "one at a time")
    tEqual(m.msTellWaiting.count(), 1, "the stop replaces the places still waiting")
    onTold(tEvent(first, {ok: true, target: {copies: [{key: "emby-8d3c:101"}]}}))
    last = m.msTelling.task
    tEqual([last.request.state, last.request.position, last.request.target.copies[0].key], ["stopped", 85, "emby-8d3c:101"], "then stopped, with the copies the first one found")
    onTold(tEvent(first, {ok: true, target: {none: true}}))
    tEqual(m.msTelling.state, "stopped", "an answer that comes twice changes nothing")
    onTold(tEvent(last, invalid))
    tEqual(m.msTelling, invalid, "done")
    tellNext()
    tEqual(m.msTelling, invalid, "nothing left to send")
    ' A title on no server stops being asked about.
    playlistPlexProgress(item, {position: 60, duration: 6000}, "bob", false)
    onTold(tEvent(m.msTelling.task, {ok: false, target: {none: true}}))
    count = told().count()
    m.tNow = 1100
    playlistPlexProgress(item, {position: 70, duration: 6000}, "bob", false)
    tEqual(told().count(), count, "no more places for it")
    ' The player's reports use the same queue, each title with a book of its own.
    book = playbackBook({session: "abc", item: {ratingKey: "emby-8d3c:101", duration: 6942}})
    tEqual([book.copy.key, book.copy.session, book.copy.started], ["emby-8d3c:101", "abc", false], "what is known when a title opens")
    tellInOrder("abc", "playing", 10, {op: "playReport"}, book)
    onTold(tEvent(m.msTelling.task, {ok: true, copy: {key: "emby-8d3c:101", started: true}, others: [], marked: false}))
    tCheck(book.copy.started and book.others.count() = 0, "the book is brought up to date")
end sub

function playedEvent(state as string, position as integer, more = {} as object) as object
    data = {scope: "alice", session: "", item: {id: "7", uuid: "b", key: "episode:b", kind: "episode", title: "Pilot", seriesId: "601", season: "2", episode: "1"}, state: state, position: position, duration: 2700}
    data.append(more)
    return tEvent(invalid, data)
end function

' A server's title plays in the hub: the playlist's copy of it is saved, by this profile only.
sub serverPlayedTests()
    resetScene()
    signedIn()
    m.serverPlay = invalid
    m.tVodEntry = {key: "episode:b", position: 0, duration: 0, watched: false}
    m.tVod = [{kind: "movie", id: "1", key: "movie:a", authorization: "old", touch: 1, watched: true, hidden: false, watchlist: false, position: 0, duration: 10}, {kind: "episode", id: "6", key: "episode:a", seriesId: "601", season: "1", episode: "9", authorization: "now", touch: 5, watched: false, watchlist: false, hidden: false, position: 100, duration: 2700}]
    onServerPlayed(playedEvent("playing", 100))
    tEqual([m.tSaved.count(), m.tSaved[0].item.key, m.tSaved[0].item.authorization], [1, "episode:b", "now"], "saved under the playlist's own title")
    tEqual(m.tSaved[0].patch, {position: 100, duration: 2700, watched: false, fromServer: true}, "with its place")
    m.tNow = 1010
    onServerPlayed(playedEvent("playing", 110))
    tEqual(m.tSaved.count(), 1, "not again within fifteen seconds")
    onServerPlayed(playedEvent("paused", 112))
    tEqual(m.tSaved.count(), 2, "at once when paused")
    openMediaHub("series", "home")
    onServerPlayed(playedEvent("stopped", 2500))
    tEqual([m.tSaved[2].patch.watched, m.tSaved[2].patch.position], [true, 0], "watched at 90 percent")
    tCheck(msNumber(msStoreRead().playlistSeen["episode:b"]) > 0, "and when is remembered")
    tEqual([m.mediaHub.config.shares, m.mediaHub.config.places.count(), m.mediaHub.config.kind], [true, 2, "series"], "the page behind the player is given the new places")
    count = m.tSaved.count()
    onServerPlayed(playedEvent("stopped", 100, {scope: "bob"}))
    onServerPlayed(playedEvent("stopped", 100, {session: "another"}))
    onServerPlayed(playedEvent("stopped", 0))
    onServerPlayed(playedEvent("stopped", 100, {item: invalid}))
    msStoreWrite({playlistWatch: false})
    onServerPlayed(playedEvent("stopped", 100))
    tEqual(m.tSaved.count(), count, "not for another profile, an empty play, or with the setting off")
    watched = playlistWatched()
    tEqual([watched.shares, watched.places, watched.progress.count(), watched.progress[0].seenAt], [false, [], 1, invalid], "the setting off: only the playlist's own titles in progress")
    ' An older episode part way, after a later one was finished.
    msStoreWrite({playlistWatch: true, playlistSeen: {"episode:a": 50}})
    m.tVod.push({kind: "episode", id: "7", key: "episode:b", seriesId: "601", season: "2", episode: "1", touch: 9, watched: true, watchlist: false, hidden: false, position: 0, duration: 2700})
    row = playlistWatched().progress[0]
    tEqual([row.key, row.season, row.episode, row.seenAt, row.past], ["episode:a", 1, 9, 50, true], "is past")
    ' Titles on both sides.
    m.plexPlay = invalid
    tCheck(not playlistOnServer("x"), "nothing playing")
    m.plexPlay = {identity: "x", target: {ratingKey: "102"}}
    tCheck(playlistOnServer("x") and not playlistOnServer("y"), "a title a server has")
    m.plexPlay.target = {none: true}
    tCheck(not playlistOnServer("x"), "none has it")
    m.plexPlay = {identity: "x", target: invalid, book: {target: {copies: [{key: "emby-8d3c:101"}]}}}
    tCheck(playlistOnServer("x"), "found by the queue of several servers")
    m.plexPlay.off = true
    tCheck(not playlistOnServer("x"), "the setting off")
end sub

sub reportedTests()
    resetScene()
    signedIn()
    m.plexPlay = {identity: "zed", target: {ratingKey: "7"}}
    sendPlaylistReport({kind: "episode", seriesTmdbId: "900201", season: "1", episode: "3", year: ""}, "stopped", 100, 2700)
    sent = tLastNode("MediaServerTask").request
    tEqual([sent.state, sent.identity, sent.target.ratingKey, sent.seriesTmdbId, sent.season, sent.episode, sent.year, sent.title], ["stopped", "zed", "7", "900201", 1, 3, 0, ""], "a report carries the title, its Plex copy and the position")
    tNodesReset()
    m.plexTasks = invalid
    m.plexPlay = invalid
    item = movieItem()
    playlistPlexProgress(item, {position: 60, duration: 6000}, "alice", false)
    task = tLastNode("MediaServerTask")
    tEqual(m.plexTasks.count(), 1, "the running report is kept")
    onPlaylistReported(tEvent(task, {ok: true, target: {ratingKey: "102", duration: 6010}}))
    tEqual(m.plexPlay.target.ratingKey, "102", "the Plex copy is remembered for later reports")
    tEqual(m.plexTasks.count(), 0, "the finished report is let go")
    m.tNow = 2000
    playlistPlexProgress(item, {position: 80, duration: 6000}, "alice", false)
    tEqual(tLastNode("MediaServerTask").request.target.ratingKey, "102", "and sent with them")
    old = tLastNode("MediaServerTask")
    old.request.identity = "someone-else"
    onPlaylistReported(tEvent(old, {ok: true, target: {ratingKey: "999"}}))
    tEqual(m.plexPlay.target.ratingKey, "102", "a report for another title changes nothing")
    onPlaylistReported(tEvent(old, invalid))
    tEqual(m.plexTasks.count(), 0, "a report with no answer is let go too")
end sub

sub detailOpenedTests()
    resetScene()
    onVodDetailOpened(tEvent(invalid, movieItem()))
    tEqual(tNodesOf("MediaServerTask").count(), 0, "no Plex, no lookup")
    signedIn()
    onVodDetailOpened(tEvent(invalid, "x"))
    onVodDetailOpened(tEvent(invalid, {kind: "series", key: "s"}))
    tEqual(tNodesOf("MediaServerTask").count(), 0, "only movies and episodes")
    item = movieItem()
    onVodDetailOpened(tEvent(invalid, item))
    task = tLastNode("MediaServerTask")
    tEqual([task.request.op, task.request.key, task.request.year], ["playlistPlexState", "v501", 2023], "Plex is asked where it is in the title")
    tEqual(task.observers.result, "onPlaylistPlexState", "and heard")
    ' Plex saw it after this Roku did: its watched mark wins.
    m.tVodEntry = {duration: 6000}
    onPlaylistPlexState(tEvent(task, {ok: true, key: "v501", mark: {viewCount: 1, offset: 0, seenAt: 2000000000, duration: 6000}}))
    tEqual(m.tSaved.count(), 1, "Plex's newer state is taken")
    tEqual(m.vod.serverMark, {key: "v501"}, "and the page is told")
    tEqual(m.plexStateTask, invalid, "the lookup is done")
    ' This Roku played it more recently.
    m.tSaved = []
    msStoreWrite({playlistSeen: {v501: 2000000001}})
    onVodDetailOpened(tEvent(invalid, item))
    onPlaylistPlexState(tEvent(tLastNode("MediaServerTask"), {ok: true, key: "v501", mark: {viewCount: 1, offset: 0, seenAt: 2000000000, duration: 6000}}))
    tEqual(m.tSaved.count(), 0, "this Roku's newer play is kept")
    for each answer in [{ok: true, key: "other", mark: {}}, {ok: false, key: "v501"}, invalid]
        onVodDetailOpened(tEvent(invalid, item))
        onPlaylistPlexState(tEvent(tLastNode("MediaServerTask"), answer))
    end for
    tEqual(m.tSaved.count(), 0, "a stale, failed or empty answer changes nothing")
    ' Another title's page opened meanwhile: only the newest lookup counts.
    msStoreWrite({playlistSeen: {}})
    newer = {ok: true, key: "v501", mark: {viewCount: 1, offset: 0, seenAt: 2000000000, duration: 6000}}
    onVodDetailOpened(tEvent(invalid, item))
    task = tLastNode("MediaServerTask")
    onVodDetailOpened(tEvent(invalid, item))
    onPlaylistPlexState(tEvent(task, newer))
    tEqual(m.tSaved.count(), 0, "an overtaken lookup changes nothing")
    onPlaylistPlexState(tEvent(tLastNode("MediaServerTask"), newer))
    tEqual(m.tSaved.count(), 1, "the newest one does")
    ' The profile changes before the server answers: the mark is the last one's.
    m.tSaved = []
    m.global = {activeusersession: "one"}
    onVodDetailOpened(tEvent(invalid, item))
    task = tLastNode("MediaServerTask")
    m.global.activeusersession = "two"
    onPlaylistPlexState(tEvent(task, newer))
    tEqual(m.tSaved.count(), 0, "one profile's watched mark is never saved for the next")
    m.global.activeusersession = "one"
    onVodDetailOpened(tEvent(invalid, item))
    m.accountIdentity = "bob"
    onPlaylistPlexState(tEvent(tLastNode("MediaServerTask"), newer))
    tEqual(m.tSaved.count(), 0, "nor for another account")
    m.accountIdentity = "alice"
    m.global = invalid
    msStoreWrite({playlistWatch: false})
    count = tNodesOf("MediaServerTask").count()
    onVodDetailOpened(tEvent(invalid, item))
    tEqual(tNodesOf("MediaServerTask").count(), count, "not when Setup turned it off")
end sub
