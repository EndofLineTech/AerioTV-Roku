' All guide times are UTC epoch seconds. Local time is a presentation concern.
function guideDictionary() as object
    result = {}
    result.setModeCaseSensitive()
    return result
end function

function guideEpoch(value as dynamic) as dynamic
    if value = invalid then return invalid
    if GetInterface(value, "ifString") = invalid
        if GetInterface(value, "ifInt") <> invalid then return value
        if GetInterface(value, "ifFloat") <> invalid then return int(value)
        return invalid
    end if
    pattern = CreateObject("roRegex", "^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})(\.\d+)?(Z|[+-]\d{2}:\d{2})$", "")
    parts = pattern.match(value)
    if parts.count() = 0 then return invalid
    date = CreateObject("roDateTime")
    date.fromISO8601String(parts[1] + "Z")
    if left(date.toISOString(), 19) <> parts[1] then return invalid
    seconds = date.asSeconds()
    zone = parts[3]
    if zone <> "Z"
        hours = val(mid(zone, 2, 2))
        minutes = val(right(zone, 2))
        if hours > 23 or minutes > 59 then return invalid
        offset = hours * 3600 + minutes * 60
        if left(zone, 1) = "+" then seconds -= offset else seconds += offset
    end if
    return seconds
end function

function normalizeProgram(raw as dynamic, baseUrl = "" as string) as dynamic
    if type(raw) <> "roAssociativeArray" then return invalid
    startsAt = guideEpoch(raw.start_time)
    endsAt = guideEpoch(raw.end_time)
    if startsAt = invalid or endsAt = invalid then return invalid
    if endsAt <= startsAt then return invalid
    title = textValue(raw.title)
    if title = "" then title = "Untitled program"
    result = {
        id: textValue(raw.id), title: left(title, 256)
        description: left(textValue(raw.description), 1500)
        subtitle: left(textValue(raw.sub_title), 256)
        startsAt: startsAt, endsAt: endsAt, key: textValue(raw.tvg_id)
    }
    cp = raw.custom_properties
    if GetInterface(cp, "ifString") <> invalid
        if len(cp) <= 16384 and left(cp.trim(), 1) = "{" then cp = ParseJson(cp)
    end if
    if type(cp) <> "roAssociativeArray" then cp = {}
    for each field in ["is_new", "is_live", "is_premiere", "is_finale", "is_previously_shown"]
        result[field] = invalid
        if type(raw[field]) = "Boolean" or type(raw[field]) = "roBoolean" then result[field] = raw[field]
    end for
    result.season = textValue(raw.season)
    result.episode = textValue(raw.episode)
    categories = raw.categories
    if categories = invalid then categories = cp.categories
    result.categories = programTextList(categories, 12)
    result.rating = left(textValue(raw.rating), 40)
    result.year = left(textValue(raw.production_date), 10)
    result.language = left(textValue(raw.language), 40)
    result.country = left(textValue(raw.country), 60)
    result.quality = left(textValue(raw.video_quality), 40)
    result.poster = ""
    for each candidate in [raw.poster_url, raw.icon, cp.icon]
        candidate = programArtworkCandidate(candidate)
        if candidate <> "" and baseUrl <> ""
            if programArtworkUri(baseUrl, candidate) = "" then candidate = ""
        end if
        if candidate <> ""
            result.poster = candidate
            exit for
        end if
    end for
    result.credits = ""
    if type(raw.credits) = "roAssociativeArray"
        actors = programTextList(raw.credits.actors, 8)
        for each actor in actors
            if result.credits <> "" then result.credits += ", "
            result.credits += actor
        end for
    end if
    return result
end function

function guideProgramSecondary(program as dynamic, settings as object) as string
    if type(program) <> "roAssociativeArray" or settings.showSubtitles <> true then return ""
    subtitle = textValue(program.subtitle)
    if lcase(subtitle) = lcase(textValue(program.title)) then subtitle = ""
    episode = ""
    if type(settings.badges) = "roAssociativeArray" then episode = programEpisodeText(program, settings)
    if episode <> "" and subtitle <> "" then return left(episode + "  " + subtitle, 256)
    if episode <> "" then return episode
    return left(subtitle, 256)
end function

' Present a long guide description in bounded pages rather than silently
' truncating it at the eight-line SceneGraph Label boundary.
function guideDescriptionPages(description as string, limit = 300 as integer) as object
    pages = []
    if limit < 80 then limit = 80
    text = description.trim()
    if text = "" then return [""]
    while len(text) > limit
        split = limit
        while split > limit \ 2 and mid(text, split, 1) <> " "
            split--
        end while
        if split <= limit \ 2 then split = limit
        pages.push(left(text, split).trim())
        text = mid(text, split + 1).trim()
    end while
    pages.push(text)
    return pages
end function

function guideTileSecondary(program as dynamic, settings as object, width as integer) as string
    if settings.guideDensity <> "preview" or width < 260 then return ""
    return guideProgramSecondary(program, settings)
end function

' Without a subtitle line (narrow tile, Basic or subtitle Off), keep episode
' metadata visible before the title instead of mixing it with LIVE/NEW/time.
function guideEpisodeTitle(program as dynamic, settings as object, secondary as string) as string
    if type(program) <> "roAssociativeArray" then return ""
    title = textValue(program.title)
    if secondary <> "" or type(settings.badges) <> "roAssociativeArray" then return title
    episode = programEpisodeText(program, settings)
    if episode = "" then return title
    return left(episode + "  " + title, 256)
end function

function programTextList(raw as dynamic, limit as integer) as object
    result = []
    if type(raw) <> "roArray" then return result
    for each item in raw
        text = textValue(item)
        if type(item) = "roAssociativeArray" then text = textValue(item.name)
        if text <> "" then result.push(left(text, 80))
        if result.count() >= limit then exit for
    end for
    return result
end function

function programArtworkCandidate(raw as dynamic) as string
    if GetInterface(raw, "ifString") = invalid then return ""
    uri = raw.trim()
    if uri = "" or len(uri) > 4096 then return ""
    if instr(1, uri, "@") > 0 or CreateObject("roRegex", "[\x00-\x20\x7f\\]", "").isMatch(uri) then return ""
    if left(uri, 1) = "/" and left(uri, 2) <> "//" then return uri
    return channelLogoUrl(uri)
end function

function programArtworkUri(baseUrl as string, raw as dynamic) as string
    uri = programArtworkCandidate(raw)
    same = trustedPageUrl(baseUrl, uri)
    if same <> "" then return same
    if left(uri, 8) = "https://" then return uri
    return ""
end function

function programDetailIdentityMatches(base as object, details as object) as boolean
    return details.id = base.id and details.startsAt = base.startsAt and details.endsAt = base.endsAt and details.key = base.key
end function

function mergeProgramFacts(base as object, details as object, baseUrl = "" as string) as object
    if not programDetailIdentityMatches(base, details) then return base
    result = {}
    result.append(base)
    for each field in details
        lower = lcase(field)
        if lower <> "id" and lower <> "startsat" and lower <> "endsat" and lower <> "key" and lower <> "poster" and lower <> "artsource" then result[field] = details[field]
    end for
    detailArt = programArtworkCandidate(details.poster)
    feedArt = programArtworkCandidate(base.poster)
    if baseUrl <> ""
        if programArtworkUri(baseUrl, detailArt) = "" then detailArt = ""
        if programArtworkUri(baseUrl, feedArt) = "" then feedArt = ""
    end if
    if detailArt <> "" and (details.artSource <> "TMDB" or feedArt = "")
        result.poster = detailArt
        result.artSource = textValue(details.artSource)
    else
        result.poster = feedArt
    end if
    return result
end function

function programBadges(program as object, settings as object) as string
    result = ""
    for each badge in ["new", "live", "premiere", "finale"]
        if settings.badges[badge] and program["is_" + badge] = true then result += ucase(badge) + " "
    end for
    if settings.badges.episode
        if textValue(program.season) <> "" then result += "S" + program.season
        if textValue(program.episode) <> "" then result += "E" + program.episode
    end if
    return result.trim()
end function

' Feed flags, not clock-derived "airing now". Colors match both upstream TV apps.
function programFlagPills(program as object, settings as object, availableWidth as float, widthFactor = 1.0 as float, recording = "" as string) as object
    result = []
    used = 0
    definitions = []
    ' A DVR marker is account state, not an EPG flag, so badge settings do not hide it.
    if recording <> "" then definitions.push({key: "rec", label: "REC", color: "0xE53935FF", width: 50, always: true})
    definitions.append([{key: "live", label: "LIVE", color: "0xFF4757FF", width: 56}, {key: "new", label: "NEW", color: "0x27AE60FF", width: 46}, {key: "premiere", label: "PREMIERE", color: "0x9B59B6FF", width: 96}, {key: "finale", label: "FINALE", color: "0x9B59B6FF", width: 76}])
    for each flag in definitions
        if flag.always = true or (settings.badges[flag.key] = true and program["is_" + flag.key] = true)
            flag.width = int(flag.width * widthFactor + 0.5)
            if used + flag.width > availableWidth then exit for
            flag.x = used
            result.push(flag)
            used += flag.width + 6
        end if
    end for
    return result
end function

function programEpisodeText(program as object, settings as object) as string
    result = ""
    if settings.badges.episode
        if textValue(program.season) <> "" then result += "S" + textValue(program.season)
        if textValue(program.episode) <> "" then result += "E" + textValue(program.episode)
    end if
    return result
end function

function guideInitialLogoIds(channels as object, selected as integer, visibleRows as integer) as object
    ids = []
    if channels = invalid or visibleRows < 1 then return ids
    if channels.count() = 0 then return ids
    first = guideVisibleRowStart(0, selected, visibleRows, channels.count())
    seen = {}
    for i = first to channels.count() - 1
        if i >= first + visibleRows then exit for
        id = channelLogoCacheId(channels[i])
        if id <> "" and not seen.doesExist(id)
            ids.push(id)
            seen[id] = true
        end if
    end for
    return ids
end function

function guideVisibleRowStart(previous as integer, selected as integer, visibleRows as integer, channelCount as integer) as integer
    first = previous
    if selected < first then first = selected
    if selected >= first + visibleRows then first = selected - visibleRows + 1
    if first > channelCount - visibleRows then first = channelCount - visibleRows
    if first < 0 then first = 0
    return first
end function

function guideClamp(value as integer, now as integer) as integer
    if value < now - 259200 then return now - 259200
    if value >= now + 604800 then return now + 604799
    return value
end function

function guideWindowStart(value as integer) as integer
    ' Integer division avoids float32 rounding at modern epoch magnitudes on Roku.
    return (value \ 10800) * 10800
end function

function guideNavigate(anchor as integer, cell as dynamic, direction as integer, now as integer) as integer
    if cell = invalid then return guideClamp(anchor, now)
    if direction < 0 then return guideClamp(cell.startsAt - 1, now)
    return guideClamp(cell.endsAt, now)
end function

function guideChannelKey(channel as object, index as object) as string
    if index.doesExist(channel.uuid) then return channel.uuid
    return channel.epgKey
end function

' Produce complete, disjoint focus regions. Gaps have no invented program data.
function guideCells(programs as object, startsAt as integer, endsAt as integer) as object
    sorted = []
    sorted.append(programs)
    sorted.sortBy("startsAt")
    cells = []
    cursor = startsAt
    for each program in sorted
        if program.endsAt > cursor and program.startsAt < endsAt
            start = program.startsAt
            if start < cursor then start = cursor
            finish = program.endsAt
            if finish > endsAt then finish = endsAt
            if start > cursor then cells.push({startsAt: cursor, endsAt: start, program: invalid})
            cells.push({startsAt: start, endsAt: finish, program: program})
            cursor = finish
        end if
    end for
    if cursor < endsAt then cells.push({startsAt: cursor, endsAt: endsAt, program: invalid})
    return cells
end function

function guideCellAt(cells as object, anchor as integer) as dynamic
    for each cell in cells
        if cell.startsAt <= anchor and cell.endsAt > anchor then return cell
    end for
    return invalid
end function

function guideNewCache() as object
    return {entries: {}, order: [], limit: 3}
end function

sub guideCacheTouch(cache as object, start as integer)
    key = start.toStr()
    order = []
    for each old in cache.order
        if old <> key then order.push(old)
    end for
    order.push(key)
    cache.order = order
end sub

sub guideCachePut(cache as object, start as integer, index as object, now as integer, ttl = 300 as integer)
    key = start.toStr()
    cache.entries[key] = {index: index, fetchedAt: now, expiresAt: now + ttl, staleUntil: now + ttl + 600}
    guideCacheTouch(cache, start)
    while cache.order.count() > cache.limit
        oldest = cache.order.shift()
        cache.entries.delete(oldest)
    end while
end sub

sub guideCachePrune(cache as object, now as integer)
    retained = []
    for each key in cache.order
        entry = cache.entries[key]
        expired = false
        if entry.staleUntil <> invalid then expired = now >= entry.staleUntil
        if entry.fetchedAt <> invalid
            if entry.fetchedAt > now then expired = true
        end if
        if expired then cache.entries.delete(key) else retained.push(key)
    end for
    cache.order = retained
end sub

' Keep the current on-air and selected guide windows under memory pressure.
' Removing only unused windows preserves live now/next and the visible grid.
sub guideCacheRetain(cache as object, windows as object)
    retained = []
    for each key in cache.order
        keep = false
        for each window in windows
            if key = window.toStr() then keep = true
        end for
        if keep then retained.push(key) else cache.entries.delete(key)
    end for
    cache.order = retained
end sub

function guideCacheHas(cache as object, start as integer, now as integer) as boolean
    key = start.toStr()
    if not cache.entries.doesExist(key) then return false
    return cache.entries[key].expiresAt > now
end function

function guideCachePrograms(cache as object, key as string, startsAt as integer, endsAt as integer) as object
    result = []
    seen = guideDictionary()
    for each window in cache.entries
        index = cache.entries[window].index
        if index.doesExist(key)
            for each program in index[key]
                if program.endsAt > startsAt and program.startsAt < endsAt
                    identity = program.id + ":" + program.startsAt.toStr() + ":" + program.endsAt.toStr()
                    if not seen.doesExist(identity)
                        result.push(program)
                        seen[identity] = true
                    end if
                end if
            end for
        end if
    end for
    return result
end function

' Providers append superscript tags to titles ("Question Period" + small NEW). The
' Roku font has no glyphs for those modifier letters, so each one draws as an empty
' box. This removes them from the title and, when they spell NEW or LIVE, returns
' that as the tag so the cell can show a real badge instead.
function guideIsModifierLetter(code as integer) as boolean
    return (code >= &h1D2C and code <= &h1DBF) or (code >= &h2070 and code <= &h209F) or (code >= &h2B0 and code <= &h2FF)
end function

function guideModifierLetterMap() as object
    ' Capital modifier letters (U+1D2C...), then the lowercase superscripts providers
    ' mix in ("New" as a capital N then small e, w), all mapped to their letter.
    return {"7469": "A", "7471": "B", "7472": "D", "7473": "E", "7475": "G", "7476": "H", "7477": "I", "7478": "J", "7479": "K", "7480": "L", "7481": "M", "7482": "N", "7484": "O", "7486": "P", "7487": "R", "7488": "T", "7489": "U", "7490": "W", "7515": "V"
        "7491": "A", "7495": "B", "7580": "C", "7496": "D", "7497": "E", "7584": "F", "7501": "G", "688": "H", "8305": "I", "7590": "I", "690": "J", "7503": "K", "737": "L", "7504": "M", "8319": "N", "7506": "O", "7510": "P", "691": "R", "738": "S", "7511": "T", "7512": "U", "7515": "V", "695": "W", "739": "X", "696": "Y", "7611": "Z"}
end function

function guideSplitTitleTag(title as string) as object
    result = {title: title, tag: ""}
    cleaned = ""
    letters = ""
    found = false
    letterMap = guideModifierLetterMap()
    for i = 1 to len(title)
        c = mid(title, i, 1)
        code = asc(c)
        if guideIsModifierLetter(code)
            found = true
            key = stri(code).trim()
            if letterMap.doesExist(key) then letters += ucase(letterMap[key])
        else
            cleaned += c
        end if
    end for
    if not found then return result
    result.title = cleaned.trim()
    if letters = "NEW" or letters = "LIVE" then result.tag = letters
    return result
end function
