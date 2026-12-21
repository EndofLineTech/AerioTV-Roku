' What a home with several media servers sees as one: a title, a show's episodes and Continue
' Watching, whichever server each part came from.

' The same title on two servers. An episode's card carries only its show's name, so two of those are
' the same by name.
function msSameShown(left as object, right as object) as boolean
    if left.kind <> right.kind then return false
    if msSameTitle(left, right) then return true
    if left.kind <> "series" or left.year <> 0 or right.year <> 0 then return false
    if left.tmdbId <> "" and right.tmdbId <> "" then return false
    return msCleanTitle(left.title) <> "" and msCleanTitle(left.title) = msCleanTitle(right.title)
end function

' Two servers' cards as one list, the second's titles joining the first's. The first server by name
' names a title both have. For Continue Watching the place and the server watched last win.
function msCardsTogether(first as object, second as object, going = false as boolean) as object
    out = []
    out.append(first)
    for each card in second
        same = invalid
        for each mine in first
            if same = invalid and msSameShown(mine, card) then same = mine
        end for
        if same = invalid
            out.push(card)
        else
            for each name in ["ratingKey", "tmdbId", "poster", "overview"]
                if msText(same[name]) = "" then same[name] = card[name]
            end for
            msTakeEmbyKey(same, card)
            if going and msNumber(card.seenAt) > msNumber(same.seenAt)
                for each name in ["playKey", "playOffset", "progress", "subtitle", "seenAt"]
                    same[name] = card[name]
                end for
            end if
            if msText(same.newTag) = "" then same.badge = msBadge(same)
        end if
    end for
    return out
end function

' Continue Watching from both servers, the one watched last first. A server's episodes up next have
' no time of their own and keep their order behind those. Lists come in the servers' name order, so
' a tie goes to the first. One server's list is left as it came.
function msGoingTogether(emby as object, plex as object) as object
    all = msCardsTogether(emby, plex, true)
    if plex.count() = 0 or emby.count() = 0 then return all
    out = []
    for each card in all
        at = out.count()
        while at > 0
            if msNumber(out[at - 1].seenAt) >= msNumber(card.seenAt) then exit while
            at--
        end while
        msInsert(out, at, card)
    end for
    return out
end function

sub msInsert(list as object, at as integer, value as dynamic)
    list.push(value)
    for i = list.count() - 1 to at + 1 step -1
        list[i] = list[i - 1]
    end for
    list[at] = value
end sub

' A show's episodes from both servers: Emby's, the first by name, each knowing Plex's copy, and the
' ones only Plex has. Where the two disagree on how far it was watched, the server that saw it last
' is right.
function msEpisodesTogether(emby as object, plex as object) as object
    if emby.count() = 0 then return plex
    if plex.count() = 0 then return emby
    byNumber = {}
    out = []
    for each e in emby
        out.push(e)
        if e.episode > 0 then byNumber[e.season.toStr() + "x" + e.episode.toStr()] = e
    end for
    for each e in plex
        same = invalid
        if e.episode > 0 then same = byNumber[e.season.toStr() + "x" + e.episode.toStr()]
        if same = invalid
            at = out.count()
            while at > 0
                before = out[at - 1]
                if before.season < e.season or (before.season = e.season and before.episode <= e.episode) then exit while
                at--
            end while
            msInsert(out, at, e)
        else if msText(same.plexKey) = ""
            same.plexKey = e.ratingKey
            if (same.viewCount > 0) <> (e.viewCount > 0) then same.marksDiffer = true
            if e.seenAt > same.seenAt and msSameLength(same.duration, e.duration)
                same.viewOffset = e.viewOffset
                same.viewCount = e.viewCount
                same.seenAt = e.seenAt
            end if
        end if
    end for
    return out
end function

' ---- Emby's Continue Watching, less what was taken out of it ----

' Emby has no way to take a title off Continue Watching without losing its place, so this Roku
' remembers when it was taken off, and shows it again once it is watched after that. hidden is
' {key: seconds}; an episode goes by its show.
function msGoingKey(item as object) as string
    if msText(item.showKey) <> "" then return item.showKey
    return item.ratingKey
end function

function msGoingVisible(items as object, hidden as dynamic) as object
    off = msMap(hidden)
    out = []
    for each item in items
        at = off[msGoingKey(item)]
        if at = invalid or item.seenAt > msNumber(at) then out.push(item)
    end for
    return out
end function

' Fifty at most, the newest, since the registry is small.
function msGoingHide(hidden as dynamic, key as string, now as integer) as object
    entries = []
    for each name in msMap(hidden)
        if name <> lcase(key) and name <> key then entries.push({key: name, at: msNumber(hidden[name])})
    end for
    entries.sortBy("at", "r")
    out = {}
    for i = 0 to entries.count() - 1
        if i < 49 then out[entries[i].key] = entries[i].at
    end for
    out[key] = now
    return out
end function

' ---- The play buttons ----

' One button for each server that can play the title, by server name: {id, label, item}. title is
' opTitle's answer.
function msPlayButtons(title as object) as object
    out = []
    card = title.card
    copies = [{label: "Emby", key: card.embyKey, movie: title.embyMovie, nextUp: title.embyNext, id: "emby"}, {label: "Plex", key: card.ratingKey, movie: title.movie, nextUp: title.nextUp, id: "plex"}]
    for each copy in copies
        if msText(copy.key) <> ""
            if card.kind = "movie" and copy.movie <> invalid
                out.push({id: copy.id, label: msPlayLabel(copy.label, copy.movie.viewOffset, copy.movie.duration, 0, 0), item: copy.movie})
            else if card.kind = "series" and copy.nextUp <> invalid
                e = copy.nextUp
                out.push({id: copy.id, label: msPlayLabel(copy.label, e.viewOffset, e.duration, e.season, e.episode), item: e})
            end if
        end if
    end for
    return out
end function

' The copy that is part way, on the server that saw it last, or invalid.
function msResumeCopy(title as object) as dynamic
    best = invalid
    for each button in msPlayButtons(title)
        if button.item.viewOffset > 0
            if best = invalid
                best = button.item
            else if msNumber(button.item.seenAt) > msNumber(best.seenAt)
                best = button.item
            end if
        end if
    end for
    return best
end function

' The copies that are part way, on every server, to take off Continue Watching.
function msGoingKeys(title as object) as object
    out = []
    for each button in msPlayButtons(title)
        if button.item.viewOffset > 0 then out.push(button.item.ratingKey)
    end for
    return out
end function

' The episode a show's page opens at: the one part way, else the next one on the first server that
' has one.
function msPageEpisode(title as object) as dynamic
    going = msResumeCopy(title)
    if going <> invalid then return going
    if title.embyNext <> invalid then return title.embyNext
    return title.nextUp
end function

' An episode's menu on its strip: {id, label, keys} for the mark, {id, label, ratingKey, start} for
' playing. An episode on two servers can be played from either.
function msEpisodeMenu(e as object) as object
    mark = {id: "watched", label: "Mark as Watched", keys: [e.ratingKey]}
    if e.viewCount > 0 and e.viewOffset = 0
        mark.id = "unwatched"
        mark.label = "Mark as Unwatched"
    end if
    items = [mark]
    if e.viewOffset > 0 then items.push({id: "episodeStart", label: "Play from the Start", ratingKey: e.ratingKey, start: 0})
    if msText(e.plexKey) <> ""
        mark.keys.push(e.plexKey)
        start = "Play from "
        if e.viewOffset > 0 then start = "Resume from "
        items.push({id: "episodeStart", label: start + "Emby", ratingKey: e.ratingKey, start: e.viewOffset})
        items.push({id: "episodeStart", label: start + "Plex", ratingKey: e.plexKey, start: e.viewOffset})
    end if
    return items
end function

' A season's own mark, {id, label, keys, season}: watched, or unwatched when all of it is. Watched
' leaves out the episodes every server already has as watched. Invalid with no episodes.
function msSeasonMark(episodes as object, season as integer) as dynamic
    all = []
    left = []
    for each e in episodes
        if e.season = season
            keys = [e.ratingKey]
            if msText(e.plexKey) <> "" then keys.push(e.plexKey)
            all.append(keys)
            if e.viewCount <= 0 or e.viewOffset > 0
                left.append(keys)
            else if msTrue(e.marksDiffer)
                left.append(keys)
            end if
        end if
    end for
    if all.count() = 0 then return invalid
    if left.count() > 0 then return {id: "watched", label: "Mark Season " + season.toStr() + " as Watched", keys: left, season: season}
    return {id: "seasonClear", label: "Mark Season " + season.toStr() + " as Unwatched", keys: all, season: season}
end function

' Asked before a season's marks go, since its resume points go with them.
function msSeasonClearMenu(mark as object) as object
    return [{id: "keep", label: "Cancel"}, {id: "unwatched", label: mark.label, keys: mark.keys}]
end function

' A mark for a title on every server that has it: {op, mark, keys}. hide is what Emby's Continue
' Watching knows it by.
function msMarkRequest(mark as string, keys as object, hide = "" as string) as object
    kept = []
    for each key in keys
        if msText(key) <> "" then kept.push(key)
    end for
    request = {op: "plexMark", mark: mark, ratingKey: msText(kept[0]), hide: hide}
    if kept.count() > 1 or msIsEmbyKey(request.ratingKey) then request.keys = kept
    return request
end function

function msMarkFailed() as string
    name = msServerName()
    if msNames().several then name = "A media server"
    return name + " did not take that change. Try again."
end function
