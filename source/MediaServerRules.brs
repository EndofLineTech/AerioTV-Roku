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

' Whether a title answers a search: every word asked for is in its name. For a server that may give
' back more than it was asked for.
function msNamedLike(title as string, query as string) as boolean
    name = msCleanTitle(title)
    for each typed in query.split(" ")
        word = msCleanTitle(typed)
        if word <> "" and instr(1, name, word) = 0 then return false
    end for
    return true
end function

' True when a card on a row has nothing yet saying it is on the server that field is for and could
' be matched to its library, by TMDB id or by name and year. With none, the library read is skipped.
function msRowsNeedPlexMatch(rows as object, field = "ratingKey" as string) as boolean
    for each row in rows
        for each card in row.cards
            if msText(card[field]) = "" and (msText(card.tmdbId) <> "" or msNumber(card.year) > 0) then return true
        end for
    end for
    return false
end function
