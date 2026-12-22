' Watch state in a home with Emby or Jellyfin, for MediaServerTask: every server that has a title is told where
' it is and when it is watched, so all of them resume at the same spot. A home with only Plex uses
' MediaServerTask's own reports, unchanged.
'
' A copy is one server's title: {key, duration, session, started, transcoding}. session, started and
' transcoding are Emby's and Jellyfin's: each wants a start, then progress, then a stop, all under one play session.

' ---- One copy's requests ----

function msPlaySession() as string
    return CreateObject("roRegex", "-", "").replaceAll(lcase(CreateObject("roDeviceInfo").getRandomUUID()), "")
end function

function newCopy(item as object) as object
    return {key: item.ratingKey, duration: item.duration, session: msPlaySession(), started: false, transcoding: false}
end function

function embyStep(method as string, path as string, body = "" as string, kind = "Emby" as string) as object
    account = msAccount(m.store, kind)
    headers = embyHeaders(msText(account.token), kind)
    if body <> "" then headers["Content-Type"] = "application/json"
    return {method: method, url: msServerRoot(kind, msText(account.address)) + path, headers: headers, body: body}
end function

function plexStep(path as string, method = "GET" as string) as object
    return {method: method, url: m.store.serverUri + path, headers: plexHeaders(m.store.serverToken), body: ""}
end function

' The requests that tell a copy's server one thing, in the order they must arrive. state is
' "playing", "paused", "stopped", "watched" or "unwatched".
function reportSteps(copy as object, state as string, position as integer) as object
    id = msEncode(msKeyId(copy.key))
    kind = msKeyLabel(copy.key)
    if kind = "Plex"
        if state = "watched" then return [plexStep("/:/scrobble?identifier=com.plexapp.plugins.library&key=" + id)]
        if state = "unwatched" then return [plexStep("/:/unscrobble?identifier=com.plexapp.plugins.library&key=" + id)]
        return [plexStep("/:/timeline?ratingKey=" + id + "&key=" + msEncode("/library/metadata/" + copy.key) + "&identifier=com.plexapp.plugins.library&state=" + state + "&time=" + position.toStr() + "000&duration=" + msNumber(copy.duration).toStr() + "000")]
    end if
    mark = msMarkPath(kind, msText(msAccount(m.store, kind).userId), "PlayedItems", msKeyId(copy.key))
    if state = "watched" then return [embyStep("POST", mark, "", kind)]
    if state = "unwatched" then return [embyStep("DELETE", mark, "", kind)]
    session = msText(copy.session)
    working = msTrue(copy.transcoding)
    started = msTrue(copy.started)
    title = msKeyId(copy.key)
    if state <> "stopped"
        if started then return [embyStep("POST", "/Sessions/Playing/Progress", msEmbyReport(title, session, position, working, state, false, kind), kind)]
        return [embyStep("POST", "/Sessions/Playing", msEmbyReport(title, session, position, working, "started", state = "paused", kind), kind)]
    end if
    steps = []
    ' A stop with nothing started opens a session first, so there is one to close.
    if not started then steps.push(embyStep("POST", "/Sessions/Playing", msEmbyReport(title, session, position, working, "started", true, kind), kind))
    steps.push(embyStep("POST", "/Sessions/Playing/Stopped", msEmbyReport(title, session, position, working, "stopped", false, kind), kind))
    return steps
end function

' Ends the stream the server was preparing.
function endStream(copy as object) as object
    return embyStep("DELETE", "/Videos/ActiveEncodings?DeviceId=" + msEncode(m.store.clientId) + "&PlaySessionId=" + msEncode(msText(copy.session)), "", msKeyLabel(copy.key))
end function

' Sends each server's requests in order, and the servers' at the same time. Returns whether each
' list got through; the rest of a list is not sent after one that did not.
function sendSteps(lists as object) as object
    oks = []
    for each list in lists
        oks.push(list.count() > 0)
    end for
    at = 0
    while true
        jobs = []
        who = []
        for i = 0 to lists.count() - 1
            if oks[i] and at < lists[i].count()
                jobs.push(lists[i][at])
                who.push(i)
            end if
        end for
        if jobs.count() = 0 then exit while
        answers = msHttpAll(jobs, 8000)
        for i = 0 to who.count() - 1
            if not msAnswered(answers[i]) then oks[who[i]] = false
        end for
        at++
    end while
    return oks
end function

' A season is many copies: eight are told at a time, and a server that took none of its share is not
' asked again.
function sendGroups(copies as object, lists as object) as object
    size = 8
    if lists.count() <= size then return sendSteps(lists)
    oks = []
    away = {}
    for at = 0 to lists.count() - 1 step size
        group = []
        took = {}
        last = at + size - 1
        if last >= lists.count() then last = lists.count() - 1
        for i = at to last
            server = copyServer(copies[i].key)
            if away.doesExist(server) then group.push([]) else group.push(lists[i])
        end for
        answers = sendSteps(group)
        for i = at to last
            server = copyServer(copies[i].key)
            oks.push(answers[i - at])
            if not took.doesExist(server) then took[server] = false
            if answers[i - at] then took[server] = true
        end for
        for each server in took
            if not took[server] then away[server] = true
        end for
    end for
    return oks
end function

' ---- What a server did not take ----

function copyServer(key as string) as string
    if msIsTaggedKey(key) then return msKeyTag(key)
    return m.store.serverId
end function

' Tells each copy one thing, at once. What a server did not take is held until it answers.
function tellCopies(copies as object, states as object, position as integer) as object
    who = reportsAs()
    lists = []
    for i = 0 to copies.count() - 1
        ' One made for an account that signed out since is not told as the next one.
        if msStillSignedIn(who, m.store, msKeyLabel(copies[i].key)) then lists.push(reportSteps(copies[i], states[i], position)) else lists.push([])
    end for
    oks = sendGroups(copies, lists)
    ' Read now: sending may have been slow, and another report may have been held meanwhile.
    m.store = msStoreRead()
    held = msArray(m.store.pendingReports)
    changed = false
    reached = false
    for i = 0 to copies.count() - 1
        copy = copies[i]
        ' Signed out meanwhile: nothing is held for, or let go of, whoever is next.
        same = msStillSignedIn(who, m.store, msKeyLabel(copy.key))
        if oks[i] and same
            reached = true
            if msIsTaggedKey(copy.key) and (states[i] = "playing" or states[i] = "paused") then copy.started = true
            if states[i] = "stopped" then copy.started = false
        end if
        if same and (held.count() > 0 or not oks[i])
            kept = msPendingWithout(held, copyServer(copy.key), copy.key)
            if not oks[i]
                report = {server: copyServer(copy.key), key: copy.key, position: position, duration: msNumber(copy.duration), watched: "", at: msNow()}
                if states[i] = "watched" then report.watched = "yes"
                if states[i] = "unwatched" then report.watched = "no"
                kept = msPendingAdd(held, report)
                print "AerioTV media: watch state not sent to "; msKeyLabel(copy.key); "; kept for later"
            end if
            if not oks[i] or kept.count() <> held.count() then changed = true
            held = kept
        end if
    end for
    if changed then m.store = msStoreWrite({pendingReports: held})
    if reached and held.count() > 0 then flushPlexReports()
    return oks
end function

' The titles held reports are about, read from every server at once.
sub askHeldAhead(held as object, now as integer)
    plexPaths = []
    others = {Emby: [], Jellyfin: []}
    for each report in held
        key = msText(report.key)
        if not msPendingStale(report, 0, now)
            kind = msKeyLabel(key)
            if kind = "Plex"
                if msText(report.server) = m.store.serverId then plexPaths.push("/library/metadata/" + key)
            else if msText(report.server) = embyTag(kind)
                others[kind].push(embyItemPath(key))
            end if
        end if
    end for
    askTogether(plexPaths, others, 6000)
end sub

function deliverEmbyReport(report as object, state as string) as boolean
    if report.watched = "yes" then state = "watched"
    if report.watched = "no" then state = "unwatched"
    if state = "" then state = "stopped"
    copy = {key: msText(report.key), duration: msNumber(report.duration), session: msPlaySession()}
    return sendSteps([reportSteps(copy, state, msNumber(report.position))])[0]
end function

' ---- Playing a server's title ----

' The file to play, as opItem gives Plex's.
function embyPlayItem(key as string) as object
    kind = msKeyLabel(key)
    account = msAccount(m.store, kind)
    ' Jellyfin keeps intros apart from the title, so both are asked for at once.
    segments = "/MediaSegments/" + msEncode(msKeyId(key)) + "?IncludeSegmentTypes=Intro"
    if kind = "Jellyfin" then askTogether([], {Jellyfin: [embyItemPath(key), segments]})
    item = embyItem(key)
    if item = invalid
        if m.silent <> invalid then return {ok: false, message: embyUnreachable(msText(account.name), kind)}
        return {ok: false, message: kind + " would not play this title. Check that this account can watch it on this server."}
    end if
    if kind = "Jellyfin" then item.intro = msJellyfinIntro(embyGet(segments, kind))
    return {ok: true, item: item, uri: account.address, serverToken: account.token, clientId: m.store.clientId, version: msAppVersion(), session: msPlaySession()}
end function

' One report from the player: {state, position, copy, others, item, marked}. The first one looks for
' the title on the other servers, so playing never waits for that; the answer hands every copy back
' for the next report. Watched, at 90 percent, is said once.
function opPlayReport(request as object) as object
    copy = request.copy
    ' Whether the server is preparing the stream can change while a title plays.
    if request.transcoding <> invalid then copy.transcoding = request.transcoding
    position = msNumber(request.position)
    others = request.others
    if type(others) <> "roArray" then others = otherCopies(request.item)
    result = {ok: true, copy: copy, others: others, marked: msTrue(request.marked), play: request.play}
    stopping = request.state = "stopped"
    if position > 0
        watched = msWatchedAt(position, msNumber(copy.duration))
        copies = []
        states = []
        copies.push(copy)
        states.push(request.state)
        for each other in others
            ' A copy of another length would put the place somewhere else in it.
            same = msSameLength(msNumber(copy.duration), msNumber(other.duration))
            if same and (not watched or (stopping and msTrue(other.started)))
                copies.push(other)
                states.push(request.state)
            end if
        end for
        oks = tellCopies(copies, states, position)
        result.ok = oks[0]
        if watched and not result.marked
            ' Plex marks what it plays itself; the others are told.
            copies = []
            copies.append(others)
            if msIsTaggedKey(copy.key) then copies.push(copy)
            states = []
            for i = 1 to copies.count()
                states.push("watched")
            end for
            if copies.count() > 0 then tellCopies(copies, states, position)
            result.marked = true
        end if
    end if
    if stopping and msTrue(copy.transcoding) and msStillSignedIn(reportsAs(), m.store, msKeyLabel(copy.key)) then sendSteps([[endStream(copy)]])
    return result
end function

' The same title on the other servers, for a title one server is playing: a movie by its TMDB id, an
' episode by its show's and its season and number. Nothing is asked with one server set up.
function otherCopies(item as dynamic) as object
    if type(item) <> "roAssociativeArray" then return []
    playing = msKeyLabel(msText(item.ratingKey))
    others = []
    for each kind in msKindsOn(m.store)
        if kind <> playing then others.push(kind)
    end for
    if others.count() = 0 then return []
    title = item
    plexType = "movie"
    if item.plexType = "episode"
        if msText(item.showKey) = "" or msNumber(item.episode) <= 0 then return []
        title = serverTitle(item.showKey)
        plexType = "show"
    else if msText(item.tmdbId) = "" and playing = "Plex"
        ' The item was read for playing, without its ids.
        title = serverTitle(item.ratingKey)
    end if
    if title = invalid or msText(title.tmdbId) = "" then return []
    ' With two others to look on, both are asked at once.
    if others.count() > 1
        ask = {}
        plexAsk = []
        for each kind in others
            if kind = "Plex" then plexAsk.push("/library/sections") else ask[kind] = embySearchPaths(msSearchTitle(title.title), plexType, 50, kind)
        end for
        askTogether(plexAsk, ask)
    end if
    out = []
    for each kind in others
        found = findOther(kind, plexType, title)
        if found <> invalid and plexType = "show"
            if kind = "Plex" then list = msPlexItems(plexGet("/library/metadata/" + found.ratingKey + "/allLeaves")) else list = embyEpisodes(found.ratingKey)
            found = msPlexEpisode(list, item.season, item.episode)
        end if
        if found <> invalid
            print "AerioTV media: also telling "; kind
            out.push(newCopy(found))
        end if
    end for
    return out
end function

' One server's copy of a title another is playing, only when both agree on the TMDB id.
function findOther(kind as string, plexType as string, title as object) as dynamic
    if kind = "Plex"
        found = plexFind(plexType, title.tmdbId, title.title, title.year)
    else
        found = embyFind(plexType, title.tmdbId, title.title, title.year, kind)
    end if
    if found = invalid or found.tmdbId <> title.tmdbId then return invalid
    return found
end function

' ---- Marks ----

function serverIsSetUp(key as string) as boolean
    kind = msKeyLabel(key)
    if kind = "Plex" then return msHasPlex(m.store)
    return msHasAccount(m.store, kind) and msKeyTag(key) = embyTag(kind)
end function

' What a server's Continue Watching knows a title by: the request's own word for that server, else
' the title's key.
function hideKey(request as object, key as string) as string
    for each hide in [msText(request.hide), msText(request.hideAlso)]
        if hide <> "" and msKeyTag(hide) = msKeyTag(key) then return hide
    end for
    return key
end function

' Watched, unwatched or off Continue Watching, on every server that has the title.
function markEverywhere(request as object) as object
    keys = []
    for each key in request.keys
        if serverIsSetUp(key) then keys.push(key)
    end for
    result = {ok: false, mark: request.mark}
    if keys.count() = 0 then return result
    if request.mark = "removeContinue"
        lists = []
        for each key in keys
            if msIsTaggedKey(key)
                field = lcase(msKeyLabel(key)) + "Hidden"
                changes = {}
                changes[field] = msGoingHide(m.store[field], hideKey(request, key), msNow())
                m.store = msStoreWrite(changes)
                result.ok = true
            else
                lists.push([plexStep("/actions/removeFromContinueWatching?ratingKey=" + msEncode(key), "PUT")])
            end if
        end for
        for each ok in sendSteps(lists)
            if ok then result.ok = true
        end for
        return result
    end if
    copies = []
    states = []
    for each key in keys
        copies.push({key: key, duration: 0})
        states.push(request.mark)
    end for
    for each ok in tellCopies(copies, states, 0)
        if ok then result.ok = true
    end for
    return result
end function

' ---- Playlist playback ----

' Each server's copy of a playlist movie or episode, with where that server is in it.
function playlistCopies(request as object) as object
    title = msText(request.title)
    plexType = "movie"
    if request.kind = "episode"
        title = msText(request.seriesTitle)
        plexType = "show"
    end if
    askTogether(["/library/sections"], searchPathsAll(msSearchTitle(title), plexType, 50))
    out = []
    if msHasPlex(m.store)
        found = playlistTarget(request)
        if found <> invalid then out.push(found)
    end if
    others = msOthersOn(m.store)
    hits = {}
    ask = {}
    for each kind in others
        if request.kind = "episode"
            hits[kind] = embyFind("show", msText(request.seriesTmdbId), title, 0, kind)
            if hits[kind] <> invalid then ask[kind] = [embyEpisodesPath(hits[kind].ratingKey)]
        else
            hits[kind] = embyFind("movie", msText(request.tmdbId), title, msNumber(request.year), kind)
        end if
    end for
    ' The same show on two of them: both episode lists at once.
    askTogether([], ask)
    ' In the servers' name order, so a tie goes to the first.
    for i = others.count() - 1 to 0 step -1
        found = hits[others[i]]
        if found <> invalid and request.kind = "episode" then found = msPlexEpisode(embyEpisodes(found.ratingKey), msNumber(request.season), msNumber(request.episode))
        if found <> invalid then out.unshift({ratingKey: found.ratingKey, duration: found.duration, offset: found.viewOffset, seenAt: found.seenAt, viewCount: found.viewCount})
    end for
    return out
end function

' opPlaylistPlayed for a home with Emby or Jellyfin: each server that has the title is told, all at once.
function playlistPlayedEverywhere(request as object) as object
    if m.store.playlistWatch = false then return {ok: false, target: invalid}
    position = msNumber(request.position)
    duration = msNumber(request.duration)
    target = request.target
    if type(target) <> "roAssociativeArray"
        copies = []
        for each found in playlistCopies(request)
            copies.push(newCopy(found))
        end for
        ' A server that was away is asked again by the next report.
        if copies.count() = 0 and m.silent <> invalid then return {ok: false, target: invalid}
        if copies.count() = 0 then return {ok: false, target: {none: true}}
        target = {copies: copies}
    end if
    if position <= 0 or duration <= 0 then return {ok: false, target: target}
    watched = request.state = "watched" or (request.state = "stopped" and msWatchedAt(position, duration))
    copies = []
    states = []
    for each copy in target.copies
        if watched
            copies.push(copy)
            states.push("watched")
        else if msSameLength(duration, msNumber(copy.duration))
            copies.push(copy)
            states.push(request.state)
        end if
    end for
    ok = false
    for each sent in tellCopies(copies, states, position)
        if sent then ok = true
    end for
    result = {ok: ok, target: target}
    if watched then result.marked = true
    return result
end function

' opPlaylistPlexState for a home with Emby or Jellyfin: the place of the server that saw the title last.
function playlistStateEverywhere(request as object) as object
    failed = {ok: false, key: request.key}
    if m.store.playlistWatch = false then return failed
    flushPlexReports()
    newest = invalid
    views = 0
    for each found in playlistCopies(request)
        if newest = invalid
            newest = found
        else if found.seenAt > newest.seenAt
            newest = found
        end if
        if found.viewCount > views then views = found.viewCount
    end for
    if newest = invalid then return failed
    newest.viewCount = views
    return {ok: true, key: request.key, mark: newest}
end function
