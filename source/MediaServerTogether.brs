' What a home with several media servers sees as one: a title, a show's episodes and Continue
' Watching, whichever server each part came from. Three servers are joined two at a time, the last by
' name first, so each step's first list always has the earlier name.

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
            msTakeServerKeys(same, card)
            if going and msNumber(card.seenAt) > msNumber(same.seenAt)
                for each name in ["playKey", "playOffset", "playAt", "progress", "subtitle", "seenAt"]
                    same[name] = card[name]
                end for
            end if
            if msText(same.newTag) = "" then same.badge = msBadge(same)
        end if
    end for
    return out
end function

' Continue Watching from two servers, the one watched last first. A server's episodes up next have
' no time of their own and keep their order behind those. Lists come in the servers' name order, so
' a tie goes to the first. One server's list is left as it came.
function msGoingTogether(first as object, second as object) as object
    all = msCardsTogether(first, second, true)
    if second.count() = 0 or first.count() = 0 then return all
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

' A show's episodes from two servers: the first one's, each knowing the second's copy (plexKey,
' jellyfinKey), and the ones only the second has. Where the two disagree on how far it was watched,
' the server that saw it last is right.
function msEpisodesTogether(first as object, second as object) as object
    if first.count() = 0 then return second
    if second.count() = 0 then return first
    byNumber = {}
    out = []
    for each e in first
        out.push(e)
        if e.episode > 0 then byNumber[e.season.toStr() + "x" + e.episode.toStr()] = e
    end for
    for each e in second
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
        else if msText(same[msEpisodeField(e.ratingKey)]) = ""
            same[msEpisodeField(e.ratingKey)] = e.ratingKey
            if (same.viewCount > 0) <> (e.viewCount > 0) or msTrue(e.marksDiffer) then same.marksDiffer = true
            ' The copies the second's own episode already knew.
            if msText(e.plexKey) <> "" then same.plexKey = e.plexKey
            if e.seenAt > same.seenAt and msSameLength(same.duration, e.duration)
                same.viewOffset = e.viewOffset
                same.viewCount = e.viewCount
                same.seenAt = e.seenAt
            end if
        end if
    end for
    return out
end function

' Where an episode keeps another server's copy of itself.
function msEpisodeField(key as string) as string
    if msIsTaggedKey(key) then return msKeyField(msKeyLabel(key))
    return "plexKey"
end function

' Every server's copy of an episode, by server name.
function msEpisodeKeys(e as object) as object
    out = [e.ratingKey]
    if msText(e.jellyfinKey) <> "" then out.push(e.jellyfinKey)
    if msText(e.plexKey) <> "" then out.push(e.plexKey)
    return out
end function

' ---- Emby's and Jellyfin's Continue Watching, less what was taken out of it ----

' These servers have no way to take a title off Continue Watching without losing its place, so this Roku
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
    silent = msMap(title.silent)
    copies = []
    for each kind in msOtherKinds()
        copies.push({label: kind, key: card[msKeyField(kind)], movie: title[lcase(kind) + "Movie"], nextUp: title[lcase(kind) + "Next"], id: lcase(kind)})
    end for
    copies.push({label: "Plex", key: card.ratingKey, movie: title.movie, nextUp: title.nextUp, id: "plex"})
    for each copy in copies
        if msText(copy.key) <> ""
            if card.kind = "movie" and copy.movie <> invalid
                out.push({id: copy.id, label: msPlayLabel(copy.label, copy.movie.viewOffset, copy.movie.duration, 0, 0), item: copy.movie})
            else if card.kind = "movie" and silent[copy.id] = true
                ' Its server did not answer: the title is still there to try.
                out.push({id: copy.id, label: msPlayLabel(copy.label, 0, 0, 0, 0), item: {ratingKey: copy.key, viewOffset: 0, duration: 0, seenAt: 0}})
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
    if title.jellyfinNext <> invalid then return title.jellyfinNext
    return title.nextUp
end function

' An episode's menu on its strip: {id, label, keys} for the mark, {id, label, ratingKey, start} for
' playing. An episode on several servers can be played from any of them.
function msEpisodeMenu(e as object) as object
    keys = msEpisodeKeys(e)
    mark = {id: "watched", label: "Mark as Watched", keys: keys}
    if e.viewCount > 0 and e.viewOffset = 0
        mark.id = "unwatched"
        mark.label = "Mark as Unwatched"
    end if
    items = [mark]
    if e.viewOffset > 0 then items.push({id: "episodeStart", label: "Play from the Start", ratingKey: e.ratingKey, start: 0})
    if keys.count() > 1
        start = "Play from "
        if e.viewOffset > 0 then start = "Resume from "
        for each key in keys
            items.push({id: "episodeStart", label: start + msKeyLabel(key), ratingKey: key, start: e.viewOffset})
        end for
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
            keys = msEpisodeKeys(e)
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

' A mark for a title on every server that has it: {op, mark, keys}. hide is what Emby's or Jellyfin's
' Continue Watching knows it by, and also is the other one's when both have it.
function msMarkRequest(mark as string, keys as object, hide = "" as string, also = "" as string) as object
    kept = []
    for each key in keys
        if msText(key) <> "" then kept.push(key)
    end for
    request = {op: "plexMark", mark: mark, ratingKey: msText(kept[0]), hide: hide}
    if also <> "" then request.hideAlso = also
    if kept.count() > 1 or msIsTaggedKey(request.ratingKey) then request.keys = kept
    return request
end function

function msMarkFailed() as string
    name = msServerName()
    if msNames().several then name = "A media server"
    return name + " did not take that change. Try again."
end function

' The episode every play button of a show names: the playlist's next one, unless a server saw an
' episode of the show after this Roku did. {item, fromPlaylist}, or invalid with no episodes.
function msShowNext(episodes as object, places as dynamic, seriesId as string) as dynamic
    if episodes.count() = 0 then return invalid
    playlist = msPlaylistNext(places, seriesId, episodes)
    if playlist <> invalid
        newest = 0
        for each e in episodes
            if msNumber(e.seenAt) > newest then newest = msNumber(e.seenAt)
        end for
        if playlist.seenAt >= newest
            found = msPlexEpisode(episodes, playlist.season, playlist.episode)
            if found <> invalid then return {item: found, fromPlaylist: true}
        end if
    end if
    return {item: msNextEpisode(episodes), fromPlaylist: false}
end function
