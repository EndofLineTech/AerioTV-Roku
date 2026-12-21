' Where the media server screens join the app.

function mediaHubAllowed() as boolean
    ' A child profile's limits are the playlist server's; these servers know nothing of them.
    role = currentUserSettingsRole()
    return role = "admin" or role = "user"
end function

' A profile became active: use its account, and take one another device left for it. Only with
' Dispatcharr Sync switched on for this Roku.
sub adoptProfileSignIn()
    msStoreOwner(textValue(m.accountIdentity))
    if m.accountIdentity = "" or m.apiKey = "" or not mediaHubAllowed() then return
    connection = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    if connection = invalid or connection.provider <> "dispatcharr" then return
    if not loadDispatcharrSyncSettings(m.registry).enabled then return
    m.adoptTask = msNewNode("MediaServerTask")
    m.adoptTask.request = {op: "adopt", baseUrl: normalizeBaseUrl(m.baseUrl), apiKey: m.apiKey, authMode: textValue(m.global.authHeaderMode), userAgent: textValue(m.global.httpUserAgent)}
    m.adoptTask.control = "RUN"
end sub

function openMediaHub(kind as string, open as string) as boolean
    if userProfileGateClosed() or not mediaHubAllowed() then return false
    msStoreOwner(textValue(m.accountIdentity))
    if open <> "settings" and open <> "emby" and open <> "jellyfin" and (m.mediaBypass = true or not msConfigured()) then return false
    stopPlayback()
    m.guide.active = false
    m.guide.visible = false
    m.screen.visible = false
    m.page = "media"
    if m.mediaHub = invalid
        m.mediaHub = m.top.findNode("mediaHub")
        m.mediaHub.observeField("exitRequested", "onMediaHubExit")
        m.mediaHub.observeField("playlistRequested", "onMediaPlaylist")
        m.mediaHub.observeField("watchlistRemoved", "onMediaWatchlistRemoved")
        m.mediaHub.observeField("progressCleared", "onMediaProgressCleared")
        m.mediaHub.observeField("notice", "onMediaNotice")
    end if
    connection = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    xtream = connection <> invalid and connection.provider = "xtream"
    key = m.apiKey
    username = ""
    password = ""
    if xtream
        key = ""
        username = m.xcUsername
        password = m.xcPassword
    end if
    saved = []
    progress = []
    for each entry in vodState(m.accountPreferences.vod)
        if entry.watchlist and not entry.hidden and (entry.kind = "movie" or entry.kind = "series") then saved.push(entry)
        ' The playlist's titles in progress, for For You's Continue Watching and Resume buttons.
        if not entry.hidden and (entry.kind = "movie" or entry.kind = "episode") and vodResumePosition(entry, entry.duration) > 0 then progress.push({kind: entry.kind, id: entry.id, title: entry.title, seriesId: entry.seriesId, seriesTitle: entry.seriesTitle, position: entry.position, duration: entry.duration, touch: entry.touch})
    end for
    progress.sortBy("touch", "r")
    m.mediaHub.config = {kind: kind, open: open, xtream: xtream, baseUrl: m.baseUrl, apiKey: key, username: username, password: password, scope: m.accountIdentity, role: currentUserSettingsRole(), saved: saved, progress: progress, tmdbKey: textValue(m.registry.read("tmdbApiKey")), permissions: {movies: m.capabilities.movies = "allowed", series: m.capabilities.series = "allowed"}}
    m.mediaHub.active = true
    m.mediaHub.setFocus(true)
    return true
end function

sub closeMediaHub()
    if m.mediaHub = invalid then return
    m.mediaHub.active = false
    m.mediaHub.config = {}
end sub

sub onMediaHubExit()
    closeMediaHub()
    m.page = "guide"
    m.guide.visible = true
    m.guide.active = true
    resumePendingVodDeepLink()
end sub

' The playlist's own page, and back to here when it closes.
sub onMediaPlaylist(event as object)
    selected = event.getData()
    closeMediaHub()
    m.mediaHubReturn = selected.kind
    m.mediaBypass = true
    openVodLibrary(selected.kind)
    m.mediaBypass = false
    if m.page <> "library" or selected.id = "" then return
    connection = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    if connection <> invalid and connection.provider = "xtream"
        m.vod.searchSelection = {direct: true, accountScope: m.accountIdentity, kind: selected.kind, id: selected.id, query: selected.query, play: selected.play = true, restart: selected.restart = true}
    else
        m.vod.searchSelection = {accountScope: normalizeBaseUrl(m.baseUrl) + "|" + m.serverAccountId, kind: selected.kind, id: selected.id, query: selected.query, play: selected.play = true, restart: selected.restart = true}
    end if
end sub

function reopenMediaHub() as boolean
    kind = m.mediaHubReturn
    m.mediaHubReturn = invalid
    if kind = invalid then return false
    return openMediaHub(kind, "back")
end function

' Remove from Continue Watching on a playlist title: its resume point goes.
sub onMediaProgressCleared(event as object)
    saveVodChange(event.getData(), {position: 0})
end sub

sub onMediaWatchlistRemoved(event as object)
    saveVodChange(event.getData(), {watchlist: false})
end sub

sub onMediaNotice(event as object)
    m.top.findNode("mediaReady").callFunc("announce", event.getData())
end sub

sub onMediaReadyDue()
    if userProfileGateClosed() or not mediaHubAllowed() then return
    watcher = m.top.findNode("mediaReady")
    ' Nothing in the background while a video plays: live TV, the playlist's titles or Plex.
    if mediaPlaybackBusy()
        watcher.callFunc("later")
        return
    end if
    watcher.callFunc("check")
end sub

function mediaPlaybackBusy() as boolean
    states = []
    if m.video <> invalid then states.push(textValue(m.video.state))
    for each path in [["onDemandPlayer", "mediaVideo"], ["mediaHub", "player", "video"]]
        node = m.top
        for each id in path
            if node <> invalid then node = node.findNode(id)
        end for
        if node <> invalid then states.push(textValue(node.state))
    end for
    return msPlaybackBusy(states)
end function

' ---- Plex watch state from playlist playback ----

' Keeps Plex up to date while a playlist movie or episode plays, as Setup's "Update Plex from
' playlist playback" asks: "playing" every ten seconds, watched once at 90 percent, "stopped" at the
' end. The Plex copy is looked up once, by the first report, and reused.
sub playlistPlexProgress(item as object, progress as object, identity as string, final as boolean)
    if item.kind <> "movie" and item.kind <> "episode" then return
    if m.plexPlay = invalid or m.plexPlay.identity <> identity
        store = msStoreRead()
        m.plexPlay = {identity: identity, off: not msHasServer(store) or store.playlistWatch = false, target: invalid, marked: false, lastSent: 0, stopped: false}
        ' With Emby or Jellyfin set up the reports go one at a time, to every server that has the title.
        if msHasOther(store) then m.plexPlay.book = {}
    end if
    play = m.plexPlay
    if play.off or play.stopped then return
    position = int(progress.position)
    duration = int(progress.duration)
    if progress.finished = true then position = duration
    if position <= 0 or duration <= 0 then return
    if final
        play.stopped = true
        ' This Roku played it now, so a Plex position from before does not win next time.
        store = msStoreRead()
        msStoreWrite({playlistSeen: msSeenKeep(store.playlistSeen, item.key, CreateObject("roDateTime").asSeconds())})
        if not play.marked then sendPlaylistReport(item, "stopped", position, duration)
        return
    end if
    target = play.target
    if play.book <> invalid then target = play.book.target
    if type(target) = "roAssociativeArray" and target.none = true then return
    if msWatchedAt(position, duration)
        if not play.marked
            play.marked = true
            sendPlaylistReport(item, "watched", position, duration)
        end if
        return
    end if
    now = uiNow()
    if now - play.lastSent < 10 then return
    play.lastSent = now
    sendPlaylistReport(item, "playing", position, duration)
end sub

sub sendPlaylistReport(item as object, state as string, position as integer, duration as integer)
    request = {op: "playlistPlayed", state: state, identity: m.plexPlay.identity, target: m.plexPlay.target, kind: item.kind, tmdbId: textValue(item.tmdbId), title: textValue(item.title), year: textValue(item.year).toInt(), seriesTmdbId: textValue(item.seriesTmdbId), seriesTitle: textValue(item.seriesTitle), season: textValue(item.season).toInt(), episode: textValue(item.episode).toInt(), position: position, duration: duration}
    if m.plexPlay.book <> invalid
        tellInOrder(m.plexPlay.identity, state, position, request, m.plexPlay.book)
        return
    end if
    task = msNewNode("MediaServerTask")
    task.request = request
    task.observeField("result", "onPlaylistReported")
    task.control = "RUN"
    if m.plexTasks = invalid then m.plexTasks = []
    m.plexTasks.push(task)
end sub

sub onPlaylistReported(event as object)
    task = event.getRoSGNode()
    result = event.getData()
    if m.plexPlay <> invalid and type(result) = "roAssociativeArray" and type(result.target) = "roAssociativeArray"
        if task.request.identity = m.plexPlay.identity then m.plexPlay.target = result.target
    end if
    kept = []
    for each running in m.plexTasks
        if not running.isSameNode(task) then kept.push(running)
    end for
    m.plexTasks = kept
end sub

' A playlist movie's or episode's page opened: reads where Plex is in it, and takes Plex's position
' or watched mark when Plex saw it after this Roku did.
sub onVodDetailOpened(event as object)
    item = event.getData()
    if type(item) <> "roAssociativeArray" then return
    if item.kind <> "movie" and item.kind <> "episode" then return
    store = msStoreRead()
    if not msHasServer(store) or store.playlistWatch = false then return
    task = msNewNode("MediaServerTask")
    task.request = {op: "playlistPlexState", key: item.key, kind: item.kind, tmdbId: textValue(item.tmdbId), title: textValue(item.title), year: textValue(item.year).toInt(), seriesTmdbId: textValue(item.seriesTmdbId), seriesTitle: textValue(item.seriesTitle), season: textValue(item.season).toInt(), episode: textValue(item.episode).toInt()}
    task.observeField("result", "onPlaylistPlexState")
    task.control = "RUN"
    m.plexStateTask = task
    m.plexStateItem = item
end sub

sub onPlaylistPlexState(event as object)
    result = event.getData()
    item = m.plexStateItem
    m.plexStateTask = invalid
    if type(result) <> "roAssociativeArray" or result.ok <> true or item = invalid or result.key <> item.key then return
    seen = msMap(msStoreRead().playlistSeen)
    entry = vodStateEntry(m.accountPreferences.vod, item)
    localDuration = 0
    if entry <> invalid then localDuration = int(entry.duration)
    patch = msPlexMarkPatch(result.mark, msNumber(seen[item.key]), localDuration)
    if patch = invalid then return
    print "AerioTV media: playlist title takes " + msServerName() + "'s newer watch state"
    saveVodChange(item, patch)
    m.vod.serverMark = {key: item.key}
end sub
