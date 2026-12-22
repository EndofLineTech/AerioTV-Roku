' A title's watch state on the playlist and on the media servers: the rules shared by AerioScene,
' MediaHub and MediaServerTask. Playing either copy moves the other.

' Watched at 90 percent, as the other AerioTV apps count it.
function msWatchedAt(position as integer, duration as integer) as boolean
    return duration > 0 and position >= duration * 0.9
end function

' Whether a position in the playlist's copy means the same moment in Plex's: within two minutes or
' five percent. An unknown length counts as different.
function msSameLength(playing as integer, server as integer) as boolean
    if playing <= 0 or server <= 0 then return false
    slack = 120
    if server * 0.05 > slack then slack = int(server * 0.05)
    return abs(playing - server) <= slack
end function

' Reports Plex has not taken yet, kept until it answers: the newest per title, fifty at most.
' A report is {server, key, position, duration, watched ("" for a position, "yes" or "no"), at}.
function msPendingWithout(list as dynamic, server as string, key as string) as object
    out = []
    for each report in msArray(list)
        if not (msText(report.server) = server and msText(report.key) = key) then out.push(report)
    end for
    return out
end function

function msPendingAdd(list as dynamic, report as object) as object
    out = msPendingWithout(list, msText(report.server), msText(report.key))
    out.push(report)
    while out.count() > 50
        out.shift()
    end while
    return out
end function

' What is still held after some of it was sent: the list as it is now, without the entries of before
' that are not kept. One added or replaced while the sending went on stays.
function msPendingSettle(current as dynamic, before as object, kept as object) as object
    out = []
    for each entry in msArray(current)
        if msPendingHas(kept, entry) or not msPendingHas(before, entry) then out.push(entry)
    end for
    return out
end function

function msPendingHas(list as object, entry as object) as boolean
    for each other in list
        same = msText(other.server) = msText(entry.server) and msText(other.key) = msText(entry.key)
        if same and msTime(other.at) = msTime(entry.at) and msNumber(other.position) = msNumber(entry.position) and msText(other.watched) = msText(entry.watched) and msTrue(other.on) = msTrue(entry.on) then return true
    end for
    return false
end function

' Plex saw the title after the report was made, or the report is over thirty days old.
' The report time is read as a long number, so a time in milliseconds or past 32 bits cannot wrap.
function msPendingStale(report as object, seenSec as integer, nowSec as integer) as boolean
    at = msTime(report.at)
    return seenSec > at or nowSec - at > 30 * 86400
end function

' When this Roku last played each playlist title, so Plex's position counts only when it is newer.
function msSeenKeep(seen as dynamic, key as string, nowSec as integer) as object
    out = {}
    entries = []
    for each name in msMap(seen)
        if name <> key then entries.push({key: name, at: msNumber(seen[name])})
    end for
    entries.sortBy("at", "r")
    for i = 0 to entries.count() - 1
        if i >= 199 then exit for
        out[entries[i].key] = entries[i].at
    end for
    out[key] = nowSec
    return out
end function

' What Plex's newer watch state changes on this Roku, or invalid to keep this Roku's own:
' watched, or a resume position when the copies are the same length.
function msPlexMarkPatch(mark as object, localSeenSec as integer, localDuration as integer) as dynamic
    if msNumber(mark.seenAt) <= localSeenSec then return invalid
    offset = msNumber(mark.offset)
    duration = msNumber(mark.duration)
    if offset <= 0
        if msNumber(mark.viewCount) > 0 then return {watched: true, position: 0}
        return invalid
    end if
    if localDuration > 0 and not msSameLength(localDuration, duration) then return invalid
    playing = localDuration
    if playing <= 0 then playing = duration
    return {position: offset, duration: playing, watched: false}
end function

' ---- Reports, in order ----

' The player's reports go one at a time, so a "playing" that is slow to arrive cannot follow the
' "stopped" that came after it. Waiting ones are kept short: a newer place replaces an older one, and
' a stop clears every place still waiting for the same playback.
sub msReportAdd(waiting as object, entry as object)
    for i = waiting.count() - 1 to 0 step -1
        if waiting[i].play = entry.play and (waiting[i].state = "playing" or waiting[i].state = "paused") then waiting.delete(i)
    end for
    waiting.push(entry)
end sub

' ---- The playlist's copy of a server's title ----

' What this Roku knows of the playlist's titles: how far each was watched and when. seen is the
' store's playlistSeen, by title key.
function msPlaylistPlaces(rows as object, seen as dynamic) as object
    times = msMap(seen)
    out = []
    for each row in rows
        if (row.kind = "movie" or row.kind = "episode") and (msTrue(row.watched) or msNumber(row.position) > 0 or msTrue(row.fromServer))
            out.push({kind: row.kind, id: row.id, key: row.key, seriesId: msText(row.seriesId), season: msNumber(row.season), episode: msNumber(row.episode), position: msNumber(row.position), duration: msNumber(row.duration), watched: msTrue(row.watched), touch: msNumber(row.touch), seenAt: msNumber(times[msText(row.key)])})
        end if
    end for
    return out
end function

' The playlist's place in a title, by the playlist's id for it: a movie, or one episode of a show.
function msPlaceOf(places as dynamic, playlistId as string, kind as string, season = 0 as integer, episode = 0 as integer) as dynamic
    if playlistId = "" then return invalid
    for each place in msArray(places)
        if kind = "movie"
            if place.kind = "movie" and place.id = playlistId then return place
        else if place.kind = "episode" and place.seriesId = playlistId and place.episode > 0 and place.season = season and place.episode = episode
            return place
        end if
    end for
    return invalid
end function

' Where a server's copy starts: the playlist's place when this Roku saw the title after the server
' did and both copies are the same length, else the server's own.
function msStartAt(place as dynamic, offset as integer, duration as integer, seenAt as integer) as integer
    if place = invalid then return offset
    if msTrue(place.watched) or place.position <= 0 then return offset
    if place.seenAt <= seenAt or not msSameLength(place.duration, duration) then return offset
    return place.position
end function

' The episode the playlist plays next, of the episodes a server has: the one played here last while it
' is unfinished, else the first unwatched one after it. {season, episode, seenAt}, or invalid when
' this Roku cannot say.
function msPlaylistNext(places as dynamic, seriesId as string, episodes as object) as dynamic
    if seriesId = "" then return invalid
    last = invalid
    for each place in msArray(places)
        if place.kind = "episode" and place.seriesId = seriesId and place.seenAt > 0
            if last = invalid
                last = place
            else if place.seenAt > last.seenAt or (place.seenAt = last.seenAt and place.touch > last.touch)
                last = place
            end if
        end if
    end for
    if last = invalid then return invalid
    ' A row from before the numbers were kept.
    if last.episode <= 0 then return invalid
    if not last.watched then return {season: last.season, episode: last.episode, seenAt: last.seenAt}
    found = invalid
    for each e in episodes
        if msEpisodeAfter(e, last)
            place = msPlaceOf(places, seriesId, "series", e.season, e.episode)
            done = false
            if place <> invalid then done = place.watched
            if not done
                if found = invalid
                    found = e
                else if msEpisodeAfter(found, e)
                    found = e
                end if
            end if
        end if
    end for
    if found = invalid then return invalid
    return {season: found.season, episode: found.episode, seenAt: last.seenAt}
end function

' A server's movie or episode as its play button has it, starting where msStartAt says.
function msTakePlace(item as object, place as dynamic) as object
    startsAt = msStartAt(place, item.viewOffset, item.duration, msNumber(item.seenAt))
    if startsAt = item.viewOffset then return item
    out = {}
    out.append(item)
    out.viewOffset = startsAt
    return out
end function

' What a server's play leaves in the playlist's row for the same title. Watched at 90 percent, as the
' server counts it. A copy of another length becomes the current one at its own place.
function msPlayedPatch(entry as object, position as integer, duration as integer) as object
    mine = msNumber(entry.duration)
    if msWatchedAt(position, duration)
        if mine <= 0 then mine = duration
        return {position: 0, duration: mine, watched: true, fromServer: true}
    end if
    if mine <= 0 then return {position: position, duration: duration, watched: false, fromServer: true}
    if msSameLength(mine, duration) then return {position: position, duration: mine, watched: false, fromServer: true}
    own = msNumber(entry.position)
    if msTrue(entry.watched) then own = 0
    return {position: own, duration: mine, watched: false, fromServer: true}
end function

' ---- Continue Watching ----

' Whether the playlist's card stands for a show both have, rather than the server's. A play here
' reaches the server moments later and clocks differ, so only a server more than two minutes ahead
' saw another play. An episode up next on the server has no time: it counts when it comes later in
' the show.
function msPlaylistGoes(server as object, playlist as object) as boolean
    here = playlist.playAt
    there = server.playAt
    if here = invalid or there = invalid or playlist.kind = "movie" then return false
    if here.seenAt <= 0 or msTrue(here.past) or here.episode <= 0 then return false
    if here.season = there.season and here.episode = there.episode then return false
    if there.seenAt <= 0 then return not msEpisodeAfter(there, here)
    return there.seenAt <= here.seenAt + 120
end function

' The server's card for a title both have, at the playlist's place when that is the later one.
sub msGoingPlace(server as object, playlist as object)
    here = playlist.playAt
    there = server.playAt
    if here = invalid or there = invalid then return
    if msTrue(here.past) then return
    if playlist.kind <> "movie" and (here.season <> there.season or here.episode <> there.episode) then return
    startsAt = msStartAt(here, msNumber(server.playOffset), there.duration, there.seenAt)
    if startsAt = msNumber(server.playOffset) then return
    server.playOffset = startsAt
    server.progress = startsAt / there.duration
end sub
