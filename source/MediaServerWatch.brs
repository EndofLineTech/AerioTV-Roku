' Plex watch state from playlist playback: the rules shared by AerioScene and MediaServerTask.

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
