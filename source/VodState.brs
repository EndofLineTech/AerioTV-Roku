' Compact device-local state, nested under the existing account preference scope.
function vodState(raw as dynamic) as object
    curated = []
    recent = []
    if type(raw) <> "roArray" then return curated
    seen = {}
    for each row in raw
        if type(row) = "roAssociativeArray"
            item = vodNormalize({id: row.id, uuid: row.uuid, name: row.title}, textValue(row.kind))
            if item <> invalid
                if not seen.doesExist(item.key)
                    item.position = 0
                    item.duration = 0
                    if mediaNumber(row.position) then item.position = int(row.position)
                    if mediaNumber(row.duration) then item.duration = int(row.duration)
                    if item.position < 0 or item.position > 864000 then item.position = 0
                    if item.duration < 0 or item.duration > 864000 then item.duration = 0
                    touch = 0
                    if mediaNumber(row.touch) then touch = int(row.touch)
                    if touch < 0 or touch > 999999999 then touch = 0
                    item.watchlist = row.watchlist = true
                    item.favorite = row.favorite = true
                    item.hidden = row.hidden = true
                    item.watched = row.watched = true
                    relation = textValue(row.relationId)
                    if not CreateObject("roRegex", "^[0-9]+$", "").isMatch(relation) then relation = ""
                    availability = textValue(row.availability)
                    if availability <> "missing" and availability <> "denied" and availability <> "available" then availability = "unknown"
                    entry = {id: item.id, uuid: item.uuid, key: item.key, kind: item.kind, title: left(item.title, 120), position: item.position, duration: item.duration, touch: touch, watchlist: item.watchlist, favorite: item.favorite, hidden: item.hidden, watched: item.watched, seriesId: left(textValue(row.seriesId), 20), seriesTitle: left(textValue(row.seriesTitle), 120), authorization: left(textValue(row.authorization), 64), relationId: relation, availability: availability}
                    seen[item.key] = true
                    if vodStatePinned(entry)
                        if curated.count() < 40 then curated.push(entry)
                    else
                        if recent.count() < 20 then recent.push(entry)
                    end if
                    if curated.count() >= 40 and recent.count() >= 20 then exit for
                end if
            end if
        end if
    end for
    for each entry in recent
        curated.push(entry)
    end for
    return curated
end function

function vodStatePinned(entry as object) as boolean
    return entry.watchlist or entry.favorite or entry.hidden or entry.watched
end function

function vodStateEntry(raw as dynamic, item as object) as object
    for each entry in vodState(raw)
        if entry.key = item.key
            if item.authorization <> invalid then entry.authorization = item.authorization
            if item.seriesId <> invalid then entry.seriesId = item.seriesId
            return entry
        end if
    end for
    return {id: item.id, uuid: item.uuid, key: item.key, kind: item.kind, title: left(item.title, 120), position: 0, duration: 0, touch: 0, watchlist: false, favorite: false, hidden: false, watched: false, seriesId: textValue(item.seriesId), authorization: textValue(item.authorization)}
end function

function vodItemHidden(raw as dynamic, item as object) as boolean
    for each entry in vodState(raw)
        if entry.hidden
            if entry.key = item.key then return true
            if item.kind = "episode" and entry.kind = "series" and entry.id = item.seriesId then return true
        end if
    end for
    return false
end function

function vodShelfEntries(raw as dynamic, shelf as string, permissions as object) as object
    result = []
    seenSeries = {}
    for each entry in vodState(raw)
        include = false
        if shelf = "hidden" then include = entry.hidden
        if not vodItemHidden(raw, entry)
            if shelf = "watchlist" then include = entry.watchlist
            if shelf = "favorite" then include = entry.favorite and (entry.kind = "movie" or entry.kind = "series")
            if shelf = "continue" then include = vodResumePosition(entry, entry.duration) > 0
        end if
        if entry.authorization = "" or entry.authorization <> permissions.authorization then include = false
        if entry.availability = "denied" then include = false
        if entry.availability = "missing" and shelf = "continue" then include = false
        if entry.kind = "movie" and permissions.movies <> "allowed" then include = false
        if entry.kind <> "movie" and permissions.series <> "allowed" then include = false
        if include and shelf = "continue" and entry.kind = "episode" and entry.seriesId <> ""
            if seenSeries.doesExist(entry.seriesId) then include = false
            seenSeries[entry.seriesId] = true
        end if
        if include then result.push(entry)
    end for
    return result
end function

' Merge only fresh availability metadata into current state. Never resurrect an
' entry removed while a request was in flight or overwrite progress/curation.
function vodApplyAvailability(raw as dynamic, patches as dynamic) as object
    result = vodState(raw)
    if type(patches) <> "roArray" then return result
    for each entry in result
        for each patch in patches
            if patch.key = entry.key
                entry.availability = textValue(patch.availability)
                entry.authorization = textValue(patch.authorization)
                if textValue(patch.title) <> "" then entry.title = left(patch.title, 120)
                if textValue(patch.seriesTitle) <> "" then entry.seriesTitle = left(patch.seriesTitle, 120)
            end if
        end for
    end for
    return vodState(result)
end function

function vodStateUpdate(raw as dynamic, item as object, patch as object) as object
    prior = vodState(raw)
    entry = vodStateEntry(prior, item)
    wasPinned = vodStatePinned(entry)
    newest = 0
    for each saved in prior
        if saved.touch > newest then newest = saved.touch
    end for
    if newest >= 999999999 then newest = 0
    entry.touch = newest + 1
    for each key in ["position", "duration", "watchlist", "favorite", "hidden", "watched", "relationId"]
        if patch.doesExist(key) then entry[key] = patch[key]
    end for
    if vodStatePinned(entry) and not wasPinned
        pins = 0
        for each saved in prior
            if vodStatePinned(saved) then pins++
        end for
        ' A new explicit choice must never evict an older one at capacity.
        if pins >= 40 then return invalid
    end if
    result = [entry]
    for each saved in prior
        if saved.key <> entry.key then result.push(saved)
    end for
    return vodState(result)
end function

' A playback history is separate from curated choices and resume state. Keep only
' bounded identities; saved rows are never trusted as playable without rechecking.
function vodHistory(raw as dynamic) as object
    result = []
    if type(raw) <> "roArray" then return result
    seen = {}
    for each row in raw
        if type(row) = "roAssociativeArray"
            kind = textValue(row.kind)
            if kind = "movie" or kind = "episode"
                item = vodNormalize({id: row.id, uuid: row.uuid, name: row.title}, kind)
                if item <> invalid and not seen.doesExist(item.key)
                    seriesId = textValue(row.seriesId)
                    if not CreateObject("roRegex", "^[1-9][0-9]{0,9}$", "").isMatch(seriesId) then seriesId = ""
                    if kind = "movie" or seriesId <> ""
                        result.push({id: item.id, uuid: item.uuid, key: item.key, kind: kind, title: left(textValue(row.title), 120), seriesId: seriesId, seriesTitle: left(textValue(row.seriesTitle), 120)})
                        seen[item.key] = true
                        if result.count() >= 20 then exit for
                    end if
                end if
            end if
        end if
    end for
    return result
end function

function vodHistoryRecord(raw as dynamic, item as object) as object
    prior = vodHistory(raw)
    if type(item) <> "roAssociativeArray" then return prior
    kind = textValue(item.kind)
    if kind <> "movie" and kind <> "episode" then return prior
    seriesId = textValue(item.seriesId)
    if kind = "episode" and not CreateObject("roRegex", "^[1-9][0-9]{0,9}$", "").isMatch(seriesId) then return prior
    selected = vodHistory([{id: item.id, uuid: item.uuid, kind: kind, title: item.title, seriesId: seriesId, seriesTitle: textValue(item.seriesTitle)}])
    if selected.count() = 0 then return prior
    result = selected
    for each entry in prior
        if entry.key <> selected[0].key then result.push(entry)
        if result.count() >= 20 then exit for
    end for
    return result
end function

function vodHistoryRemove(raw as dynamic, key as string) as object
    result = []
    for each entry in vodHistory(raw)
        if entry.key <> key then result.push(entry)
    end for
    return result
end function

function vodResumePosition(entry as object, duration as integer) as integer
    if entry.hidden or entry.watched or entry.position < 30 then return 0
    if duration <= 0 then duration = entry.duration
    if duration <= 0 or entry.position >= duration * 0.95 or duration - entry.position < 30 then return 0
    return entry.position
end function

' Build in ordinary resizable arrays, then assign once to the native Dialog.
' Arrays read back from SceneGraph fields may be non-resizable on the device.
function vodDetailMenu(item as object, entry as object) as object
    actions = ["play"]
    buttons = ["Play from beginning"]
    if item.kind = "series"
        actions = ["episodes"]
        buttons = ["Browse episodes"]
    else if item.streamFormat = "unknown"
        actions = ["mp4", "mkv"]
        buttons = ["Play as MP4", "Play as Matroska"]
    else if vodResumePosition(entry, entry.duration) > 0
        actions.unshift("resume")
        buttons.unshift("Resume")
    end if
    label = "Add to watchlist"
    if entry.watchlist then label = "Remove from To Watch" else label = "Add to To Watch"
    buttons.push(label) : actions.push("watchlist")
    if item.kind = "movie" or item.kind = "series"
        label = "Add to Favorites"
        if entry.favorite then label = "Remove from Favorites"
        buttons.push(label) : actions.push("favorite")
    end if
    label = "Hide title"
    if entry.hidden then label = "Unhide title"
    buttons.push(label) : actions.push("hidden")
    label = "Mark watched / remove progress"
    if entry.watched then label = "Mark unwatched"
    buttons.push(label) : actions.push("watched")
    if vodExternalLinks(item).count() > 0
        buttons.push("External information / trailer links") : actions.push("links")
    end if
    buttons.push("Back") : actions.push("back")
    return {actions: actions, buttons: buttons}
end function

' ---------------------------------------------------------------------------
' Recommended for You. A small on-device scorer: no extra service and nothing
' leaves the device; it re-ranks titles the library already lists by genre and
' decade overlap with what this profile played. The same rules run on Android
' (Recommendations.kt) and Apple (Recommendations.swift): change all three.
' ---------------------------------------------------------------------------

' "Action, Sci-Fi / Thriller" -> {"action": true, "sci-fi": true, "thriller": true}
function vodRecoTags(raw as dynamic) as object
    tags = {}
    text = textValue(raw)
    if text = "" then return tags
    for each part in CreateObject("roRegex", "[,/|;&]", "").split(text)
        token = lcase(part.trim())
        if len(token) >= 2 and len(token) <= 40 then tags[token] = true
    end for
    return tags
end function

' Finished counts most, a barely started title carries no weight.
function vodRecoWatchWeight(position as integer, duration as integer, finished as boolean) as float
    if finished then return 1.0
    if duration <= 0 then return 0.4
    fraction = position / duration
    if fraction >= 0.5 then return 0.8
    if fraction >= 0.1 then return 0.4
    return 0.0
end function

' Titles this profile played or saved, newest first, reduced to a weight. A
' series is represented by the show (an episode row maps to its seriesId).
' Returns {seeds: [{kind, id, key, weight, rank}], seen: {key: true}}; `seen`
' also holds hidden titles so they never come back as a recommendation.
function vodRecoSeeds(state as object, history as object, kind as string) as object
    seeds = []
    byKey = {}
    seen = {}
    rank = 0
    for each entry in history
        titleKind = entry.kind
        titleId = entry.id
        if entry.kind = "episode"
            titleKind = "series"
            titleId = entry.seriesId
        end if
        if titleKind = kind and titleId <> ""
            vodRecoAddSeed(seeds, byKey, seen, titleKind, titleId, 0.8, rank)
            rank++
        end if
    end for
    for each entry in state
        titleKind = entry.kind
        titleId = entry.id
        if entry.kind = "episode"
            titleKind = "series"
            titleId = entry.seriesId
        end if
        if titleKind = kind and titleId <> ""
            titleKey = titleKind + ":" + titleId
            if entry.hidden
                seen[titleKey] = true
            else
                weight = 0.0
                if entry.watched then weight = 1.0
                if entry.favorite then weight = 1.0
                resume = vodRecoWatchWeight(entry.position, entry.duration, false)
                if entry.position > 0 and resume > weight then weight = resume
                if entry.watchlist and weight < 0.3 then weight = 0.3
                if weight > 0 then vodRecoAddSeed(seeds, byKey, seen, titleKind, titleId, weight, rank)
                seen[titleKey] = true
                rank++
            end if
        end if
    end for
    return {seeds: seeds, seen: seen}
end function

sub vodRecoAddSeed(seeds as object, byKey as object, seen as object, titleKind as string, titleId as string, weight as float, rank as integer)
    titleKey = titleKind + ":" + titleId
    seen[titleKey] = true
    if byKey.doesExist(titleKey)
        if weight > byKey[titleKey].weight then byKey[titleKey].weight = weight
    else
        seed = {kind: titleKind, id: titleId, key: titleKey, weight: weight, rank: rank}
        byKey[titleKey] = seed
        seeds.push(seed)
    end if
end sub

' signals: [{tags, year, weight, ageDays}]  candidates: [{key, tags, year, rating}]
' Returns the candidates best first. Fewer than 3 usable signals returns [].
function vodRecoRank(signals as object, candidates as object, exclude as object, limit as integer) as object
    usable = []
    for each signal in signals
        if signal.weight > 0 and signal.tags.count() > 0 then usable.push(signal)
    end for
    if usable.count() < 3 then return []
    tagWeight = {}
    decadeWeight = {}
    total = 0.0
    for each signal in usable
        age = signal.ageDays
        if age < 0 then age = 0
        weight = signal.weight * Exp(-0.693147 * age / 60)
        total += weight
        for each tag in signal.tags
            if tagWeight.doesExist(tag) then tagWeight[tag] += weight else tagWeight[tag] = weight
        end for
        if signal.year > 0
            decade = (signal.year \ 10).toStr()
            if decadeWeight.doesExist(decade) then decadeWeight[decade] += weight else decadeWeight[decade] = weight
        end if
    end for
    if total <= 0 then return []
    scored = []
    for each candidate in candidates
        if not exclude.doesExist(candidate.key) and candidate.tags.count() > 0
            best = 0.0
            lead = ""
            sum = 0.0
            for each tag in candidate.tags
                if tagWeight.doesExist(tag)
                    sum += tagWeight[tag]
                    if tagWeight[tag] > best
                        best = tagWeight[tag]
                        lead = tag
                    end if
                end if
            end for
            if sum > 0
                ' sqrt: a title with many tags must not beat a tight match.
                score = sum / total / Sqr(candidate.tags.count())
                if candidate.year > 0
                    decade = (candidate.year \ 10).toStr()
                    if decadeWeight.doesExist(decade) then score += 0.15 * decadeWeight[decade] / total
                end if
                if candidate.rating > 0
                    rating = candidate.rating
                    if rating > 10 then rating = 10
                    score += 0.2 * (rating / 10) * score
                end if
                scored.push({candidate: candidate, score: score, lead: lead})
            end if
        end if
    end for
    ' Insertion sort, best first, key order breaks ties (a few hundred rows).
    for i = 1 to scored.count() - 1
        row = scored[i]
        j = i - 1
        while j >= 0 and (scored[j].score < row.score or (scored[j].score = row.score and scored[j].candidate.key > row.candidate.key))
            scored[j + 1] = scored[j]
            j--
        end while
        scored[j + 1] = row
    end for
    ' Diversity: no single tag may own more than 60 % of the row.
    cap = int(limit * 0.6)
    if cap < 1 then cap = 1
    perTag = {}
    result = []
    for each row in scored
        used = 0
        if perTag.doesExist(row.lead) then used = perTag[row.lead]
        if used < cap
            perTag[row.lead] = used + 1
            result.push(row.candidate)
            if result.count() >= limit then exit for
        end if
    end for
    return result
end function
