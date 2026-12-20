' Small rules the media screens, their tasks and the scene share, kept apart so each has one home.

' Every request prompt (Request, Get on Plex, My Requests, request rows, studios and networks,
' request results in search and collections) needs a request server, and never shows to a child.
function msRequestsAllowed(hasSeerr as boolean, role as string) as boolean
    return hasSeerr and lcase(role) <> "child"
end function

' Background media server work waits while any of these video states means something is on
' screen and moving. Paused, stopped or finished video does not hold it.
function msPlaybackBusy(states as object) as boolean
    for each state in states
        if state = "playing" or state = "buffering" then return true
    end for
    return false
end function

' True when a card on a row has nothing yet saying it is on Plex and could be matched to the
' library, by TMDB id or by name and year. With none, the whole-library read is skipped.
function msRowsNeedPlexMatch(rows as object) as boolean
    for each row in rows
        for each card in row.cards
            if msText(card.ratingKey) = "" and (msText(card.tmdbId) <> "" or msNumber(card.year) > 0) then return true
        end for
    end for
    return false
end function
