' Media server (Plex, Emby, Jellyfin) and request server (Overseerr/Jellyseerr) rules with no I/O.
' Wording, badges and matching mirror the Android app.

function msText(value as dynamic) as string
    kind = type(value)
    if kind = "String" or kind = "roString" then return value
    if kind = "Integer" or kind = "roInt" or kind = "roInteger" then return value.toStr()
    ' Whole numbers past 32 bits, such as epoch milliseconds, keep every digit.
    if kind = "LongInteger" or kind = "roLongInteger" then return msLongText(value)
    if kind = "Float" or kind = "roFloat"
        if value > -2147483648 and value < 2147483647 then return int(value).toStr()
        return msLongText(msTime(value))
    end if
    if kind = "Double" or kind = "roDouble" then return msLongText(msTime(value))
    return ""
end function

function msNumber(value as dynamic) as integer
    kind = type(value)
    ' An integer as it is: int() takes a Float, which keeps only 24 bits, so a time in seconds
    ' such as 1766000001 would come back rounded.
    if kind = "Integer" or kind = "roInt" or kind = "roInteger" then return value
    if kind = "Float" or kind = "roFloat" then return int(value)
    ' A long number or a double that fits, through its digits; one that does not is a time, read
    ' with msTime.
    if kind = "LongInteger" or kind = "roLongInteger" then return msLongText(value).toInt()
    if kind = "Double" or kind = "roDouble" then return msLongText(msTime(value)).toInt()
    if kind = "String" or kind = "roString" then return value.toInt()
    return 0
end function

' A time or other whole number that may not fit in 32 bits, such as the epoch milliseconds the
' other apps sync, as a LongInteger: from a number, or the digits of a string. 0 when there is none.
' msNumber is for small values only; int() wraps past 2^31.
function msTime(value as dynamic) as dynamic
    kind = type(value)
    if kind = "LongInteger" or kind = "roLongInteger" then return value
    if kind = "Integer" or kind = "roInt" or kind = "roInteger" then return 0& + value
    if kind = "String" or kind = "roString" then return msTimeFromText(value)
    if kind = "Float" or kind = "roFloat" or kind = "Double" or kind = "roDouble" then return msTimeFromReal(value)
    return 0&
end function

function msTimeFromText(raw as string) as dynamic
    text = raw.trim()
    if CreateObject("roRegex", "[eE]", "").isMatch(text) then return msTimeFromReal(val(text))
    negative = left(text, 1) = "-"
    if negative then text = mid(text, 2)
    out = 0&
    for i = 1 to len(text)
        digit = asc(mid(text, i, 1)) - 48
        if digit < 0 or digit > 9 then exit for
        out = out * 10 + digit
    end for
    if negative then return 0& - out
    return out
end function

' A real number's whole part as a LongInteger, built from powers of two so no 32-bit int() is used.
function msTimeFromReal(value as dynamic) as dynamic
    negative = value < 0
    rest = value
    if negative then rest = 0 - value
    powers = []
    unit = 1&
    while unit <= rest and powers.count() < 62
        powers.push(unit)
        unit = unit * 2
    end while
    out = 0&
    for i = powers.count() - 1 to 0 step -1
        if rest >= powers[i]
            rest = rest - powers[i]
            out = out + powers[i]
        end if
    end for
    if negative then return 0& - out
    return out
end function

' A LongInteger's digits, without the ifLongInt toStr some test interpreters lack.
function msLongText(value as dynamic) as string
    digits = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"]
    n = msTime(value)
    if n = 0 then return "0"
    sign = ""
    if n < 0
        sign = "-"
        n = 0& - n
    end if
    text = ""
    while n > 0
        d = n mod 10
        for k = 0 to 9
            if d = k
                text = digits[k] + text
                exit for
            end if
        end for
        n = n \ 10
    end while
    return sign + text
end function

function msArray(value as dynamic) as object
    if type(value) = "roArray" then return value
    return []
end function

function msMap(value as dynamic) as object
    if type(value) = "roAssociativeArray" then return value
    return {}
end function

' True only for a real boolean true. Synced values come from other apps, and comparing a string or
' number with true would stop the channel with a type mismatch.
function msTrue(value as dynamic) as boolean
    kind = type(value)
    if kind = "Boolean" or kind = "roBoolean" then return value
    return false
end function

' A synced on/off flag: a boolean, or the text "true" or "false" another app may send. Invalid
' when it is neither, so a caller can tell "not set" from off. Never compares across types.
function msFlag(value as dynamic) as dynamic
    kind = type(value)
    if kind = "Boolean" or kind = "roBoolean" then return value
    if kind = "String" or kind = "roString"
        text = lcase(value.trim())
        if text = "true" then return true
        if text = "false" then return false
    end if
    return invalid
end function

' The texts in a list, each once and in order, whatever else another app put in it.
function msTextList(value as dynamic) as object
    seen = {}
    out = []
    for each entry in msArray(value)
        text = msText(entry).trim()
        if text <> "" and not seen.doesExist(text)
            seen[text] = true
            out.push(text)
        end if
    end for
    out.sort()
    return out
end function

' Seconds, the unit Video nodes use.
function msSeconds(milliseconds as dynamic) as integer
    kind = type(milliseconds)
    if kind = "String" or kind = "roString" then return int(val(milliseconds) / 1000)
    if kind = "<uninitialized>" or kind = "Invalid" or kind = "roInvalid" then return 0
    return int(milliseconds / 1000)
end function

' A playlist name without the quality or language marks providers put in front of it: "4K | ",
' "[UHD] ", "HD - ", "EN - ", "FR | ". Only real marks go: a short word before a colon is part of
' the title ("Dune: Part Two", "Alien: Romulus", "CSI: Miami"). A language code counts only in
' capitals before a bar or a spaced dash. Repeated, for names like "EN - 4K | Title".
function msStripPrefix(raw as string) as string
    quality = CreateObject("roRegex", "^\s*[\[(]?(UHD|FHD|4K|HD|SD)\b[\])]?\s*([:|\-]\s*)?", "i")
    language = CreateObject("roRegex", "^\s*[A-Z]{2,3}(\s*\|\s*|\s+-\s+)", "")
    text = raw
    for pass = 1 to 4
        before = text
        text = language.replace(quality.replace(text, ""), "")
        if text = before then exit for
    end for
    return text
end function

' Accented Latin letters as their plain letter, so "Amélie" and "Amelie" are one name. Alternations,
' not character classes, so multi-byte letters match whole.
function msFoldAccents(text as string) as string
    if not CreateObject("roRegex", "[^\x00-\x7f]", "").isMatch(text) then return text
    folds = [["a", "à|á|â|ã|ä|å|ā|À|Á|Â|Ã|Ä|Å|Ā"], ["c", "ç|Ç"], ["e", "è|é|ê|ë|ē|È|É|Ê|Ë|Ē"], ["i", "ì|í|î|ï|Ì|Í|Î|Ï"], ["n", "ñ|Ñ"], ["o", "ò|ó|ô|õ|ö|ø|ō|Ò|Ó|Ô|Õ|Ö|Ø|Ō"], ["u", "ù|ú|û|ü|ū|Ù|Ú|Û|Ü|Ū"], ["y", "ý|ÿ|Ý"], ["ae", "æ|Æ"], ["oe", "œ|Œ"], ["ss", "ß"]]
    for each fold in folds
        text = CreateObject("roRegex", fold[1], "").replaceAll(text, fold[0])
    end for
    return text
end function

' A name reduced to what two catalogs agree on: no quality or language prefix, year, accents or
' punctuation.
function msCleanTitle(raw as string) as string
    text = msFoldAccents(lcase(msStripPrefix(raw)))
    text = CreateObject("roRegex", "[\(\[][^\)\]]*[\)\]]", "").replaceAll(text, " ")
    text = CreateObject("roRegex", "\s[-|]\s*(19|20)[0-9]{2}\s*$", "").replace(text, "")
    text = CreateObject("roRegex", "&", "").replaceAll(text, " and ")
    text = CreateObject("roRegex", "[^a-z0-9\x80-\xff]+", "").replaceAll(text, "")
    return text
end function

' A playlist title's year: its own, else the "(2026)" in its name, so it pairs with the Plex copy
' by name and year when the playlist has no TMDB id for it.
function msPlaylistYear(year as dynamic, name as string) as integer
    if msNumber(year) > 0 then return msNumber(year)
    found = CreateObject("roRegex", "\(((19|20)[0-9]{2})\)", "").match(name)
    if found.count() > 1 then return found[1].toInt()
    return 0
end function

' The same title: by TMDB id when both have one, else by name when the years do not differ.
function msSameTitle(left as object, right as object) as boolean
    if msText(left.tmdbId) <> "" and msText(right.tmdbId) <> ""
        return msText(left.tmdbId) = msText(right.tmdbId)
    end if
    if msCleanTitle(msText(left.title)) <> msCleanTitle(msText(right.title)) then return false
    return msNumber(left.year) = msNumber(right.year)
end function

function msMatch(items as object, wanted as object) as dynamic
    for each item in items
        if msText(item.tmdbId) <> "" and msText(item.tmdbId) = msText(wanted.tmdbId) then return item
    end for
    ' Then name and year, unless the ids show the name covers more than one film.
    year = msNumber(wanted.year)
    if year = 0 then return invalid
    name = msCleanTitle(msText(wanted.title))
    mine = msText(wanted.tmdbId)
    first = invalid
    seen = ""
    for each item in items
        if msCleanTitle(msText(item.title)) = name and msNumber(item.year) = year
            id = msText(item.tmdbId)
            if id <> ""
                if mine <> "" and id <> mine then return invalid
                if seen <> "" and id <> seen then return invalid
                seen = id
            end if
            if first = invalid then first = item
        end if
    end for
    return first
end function

' One title, whichever server it came from.
function msCard(values as object) as object
    card = {key: "", kind: "movie", title: "", year: 0, tmdbId: "", poster: "", overview: "", ratingKey: "", playlistId: "", status: 0, downloading: false, percent: -1, badge: "", progress: 0.0, subtitle: "", rating: 0.0, embyKey: "", jellyfinKey: ""}
    card.append(values)
    if card.key = ""
        if card.tmdbId <> ""
            card.key = card.kind + ":" + card.tmdbId
        else if card.ratingKey <> ""
            card.key = "plex:" + card.ratingKey
        else if msTaggedKey(card) <> ""
            card.key = msTaggedKey(card)
        else
            card.key = "playlist:" + card.playlistId
        end if
    end if
    return card
end function

' Request server media status: 2 pending, 3 processing, 4 partly available, 5 available, 6 blocklisted, 7 deleted.
function msBadge(card as object) as string
    status = msNumber(card.status)
    ' A title on its way says how far it is, wherever else it can already be played.
    if msDownloadTag(card) <> "" then return msDownloadTag(card)
    ' Where it can be played from comes first, named the same way everywhere.
    onServer = msOnServer(card)
    if msText(card.playlistId) <> ""
        if onServer then return msServerName() + " + Playlist"
        return "In Playlist"
    end if
    if status = 4 then return "Partly on " + msServerName()
    if onServer then return "On " + msServerName()
    if status = 2 then return "Requested"
    if status = 3 then return "Requested"
    if status = 6 then return ""
    if msText(card.tmdbId) <> "" then return "Request"
    return ""
end function

function msBadgeColor(badge as string) as string
    return msPosterBadge(badge).fill
end function

' Which of the other AerioTV apps' badge kinds a badge's text is, checked in their order.
function msBadgeKind(text as string) as string
    if text = "Request" then return "request"
    if text = "Requested" then return "requested"
    if text = "In Playlist" then return "playlist"
    if left(text, 11) = "Downloading" or right(text, 1) = "%" then return "downloading"
    if instr(1, text, "Plex") > 0 or instr(1, text, "Emby") > 0 or instr(1, text, "Jellyfin") > 0 or instr(1, text, "Media Server") > 0 or right(text, 9) = "Available" or text = "Ready" or left(text, 3) = "New" then return "available"
    return "other"
end function

' A poster's status pill: solid fill and its text color.
function msPosterBadge(text as string) as object
    kind = msBadgeKind(text)
    if kind = "request" then return {fill: "0x3B9BFFFF", ink: "0xFFFFFFFF"}
    if kind = "requested" then return {fill: "0xFFB020FF", ink: "0x231600FF"}
    if kind = "playlist" then return {fill: "0x0FB5AEFF", ink: "0x00201FFF"}
    if kind = "downloading" then return {fill: "0x8B5CF6FF", ink: "0xFFFFFFFF"}
    if kind = "available" then return {fill: "0x22A861FF", ink: "0xFFFFFFFF"}
    return {fill: "0x202733E6", ink: "0xFFFFFFFF"}
end function

' A title page badge: the hue at a fifth behind lighter text of the same hue. "Not on Plex yet"
' takes the request hue.
function msDetailBadge(text as string) as object
    kind = msBadgeKind(text)
    if left(text, 7) = "Not on " then kind = "request"
    if kind = "request" then return {fill: "0x3B9BFF33", ink: "0x8CC4FFFF"}
    if kind = "requested" then return {fill: "0xFFB02033", ink: "0xFFC24DFF"}
    if kind = "playlist" then return {fill: "0x0FB5AE33", ink: "0x5FE0D9FF"}
    if kind = "downloading" then return {fill: "0x8B5CF633", ink: "0xC4B0FFFF"}
    if kind = "available" then return {fill: "0x22A86133", ink: "0x5BE39AFF"}
    return {fill: "0xE8F3FA33", ink: "0xE8F3FAFF"}
end function

' "Downloading 31%" while the request server is fetching the title, else "".
function msDownloadTag(card as object) as string
    if msNumber(card.status) <> 3 or card.downloading <> true then return ""
    if msNumber(card.percent) >= 0 then return "Downloading " + msNumber(card.percent).toStr() + "%"
    return "Downloading"
end function

' Matches a library card, which carries no request state, to a requested one.
function msDownloadKey(card as object) as string
    return msText(card.kind) + "|" + msCleanTitle(msText(card.title)) + "|" + msNumber(card.year).toStr()
end function

' The request button on a title page, or "" when there is nothing to ask for.
function msRequestLabel(card as object, seasons as object) as string
    if msText(card.tmdbId) = "" then return ""
    status = msNumber(card.status)
    if card.kind = "series"
        missing = 0
        for each season in seasons
            if season.requestable then missing++
        end for
        if missing = 0 then return ""
        if missing = seasons.count() then return "Request All Seasons"
        return "Request Missing Seasons"
    end if
    if msHasCopy(card) then return ""
    ' With the playlist already playing it, the ask is to have it on the media server too.
    if status = 0 or status = 1 or status = 7
        names = msNames()
        if msText(card.playlistId) <> "" and (names.requestsNamed or not names.several) then return "Get on " + names.requests
        return "Request"
    end if
    return ""
end function

' A title page's badges: where it plays from, then how a request stands. The names match the posters.
function msPageBadges(card as object) as object
    badges = []
    status = msNumber(card.status)
    onServer = msOnServer(card)
    if msText(card.playlistId) <> ""
        if onServer then badges.push(msServerName() + " + Playlist") else badges.push("In Playlist")
    else if status = 4
        badges.push("Partly on " + msServerName())
    else if onServer
        badges.push("On " + msServerName())
    else if msText(card.tmdbId) <> "" and (status = 0 or status = 1 or status = 7)
        badges.push("Not on " + msServerName() + " yet")
    end if
    tag = msDownloadTag(card)
    if tag <> ""
        badges.push(tag)
    else if status = 2 or status = 3
        badges.push("Requested")
    end if
    return badges
end function

' "42 min left" or "1h 5m left" on a part-watched title, in seconds; "" when the length is unknown.
function msTimeLeft(offset as dynamic, duration as dynamic) as string
    position = msNumber(offset)
    length = msNumber(duration)
    if length <= 0 or position <= 0 or position >= length then return ""
    minutes = int((length - position + 59) / 60)
    if minutes < 1 then minutes = 1
    if minutes >= 60 then return int(minutes / 60).toStr() + "h " + (minutes mod 60).toStr() + "m left"
    return minutes.toStr() + " min left"
end function

function msStatusLine(card as object) as string
    status = msNumber(card.status)
    if status = 2 then return "Requested"
    if status = 3
        tag = msDownloadTag(card)
        if tag <> "" then return "Downloading to " + msRequestsName() + mid(tag, 12)
        return "Requested"
    end if
    if status = 5 and not msHasCopy(card) then return "On the request server. It will show up in " + msRequestsName() + " soon."
    return ""
end function

' ---- Plex ----

function msPlexPin(body as dynamic) as dynamic
    data = msMap(body)
    if msText(data.id) = "" or msText(data.code) = "" then return invalid
    return {id: msText(data.id), code: msText(data.code)}
end function

function msPlexServers(body as dynamic) as object
    out = []
    for each entry in msArray(body)
        if instr(1, "," + msText(entry.provides) + ",", ",server,") > 0 and msText(entry.accessToken) <> ""
            connections = []
            ' Home addresses first, then direct remote ones, then Plex's relay.
            for rank = 0 to 2
                for each c in msArray(entry.connections)
                    own = 1
                    if c.local = true then own = 0
                    if c.relay = true then own = 2
                    if own = rank and left(msText(c.uri), 4) = "http" then connections.push({uri: msText(c.uri), local: c.local = true, relay: c.relay = true})
                end for
            end for
            if connections.count() > 0 then out.push({id: msText(entry.clientIdentifier), name: msText(entry.name), token: msText(entry.accessToken), owned: entry.owned = true, connections: connections})
        end if
    end for
    return out
end function

function msPlexSections(body as dynamic) as object
    out = []
    for each entry in msArray(msMap(msMap(body).MediaContainer).Directory)
        kind = msText(entry.type)
        if kind = "movie" or kind = "show" then out.push({id: msText(entry.key), title: msText(entry.title), kind: kind})
    end for
    return out
end function

function msPlexTmdbId(item as object) as string
    for each field in [item.Guid, item.guid]
        if type(field) = "roArray"
            for each entry in field
                id = msText(msMap(entry).id)
                if left(id, 7) = "tmdb://" then return mid(id, 8)
            end for
        end if
    end for
    return ""
end function

function msPlexPlayable(media as object, part as object) as boolean
    container = lcase(msText(part.container))
    if container = "" then container = lcase(msText(media.container))
    video = lcase(msText(media.videoCodec))
    audio = lcase(msText(media.audioCodec))
    if instr(1, ",mp4,mkv,mov,m4v,", "," + container + ",") = 0 then return false
    if instr(1, ",h264,hevc,vp9,av1,", "," + video + ",") = 0 then return false
    return instr(1, ",aac,ac3,eac3,mp3,flac,alac,opus,", "," + audio + ",") > 0
end function

function msPlexItem(raw as dynamic) as dynamic
    item = msMap(raw)
    plexType = msText(item.type)
    if msText(item.ratingKey) = "" then return invalid
    if plexType <> "movie" and plexType <> "show" and plexType <> "episode" and plexType <> "season" then return invalid
    media = msMap(msArray(item.Media)[0])
    part = msMap(msArray(media.Part)[0])
    out = {ratingKey: msText(item.ratingKey), plexType: plexType, title: msText(item.title), year: msNumber(item.year), tmdbId: msPlexTmdbId(item), overview: msText(item.summary), thumb: msText(item.thumb), viewOffset: msSeconds(item.viewOffset), viewCount: msNumber(item.viewCount), seenAt: msNumber(item.lastViewedAt), duration: msSeconds(item.duration), partKey: msText(part.key), direct: msPlexPlayable(media, part), season: msNumber(item.parentIndex), episode: msNumber(item.index), showKey: msText(item.grandparentRatingKey), showTitle: msText(item.grandparentTitle), showThumb: msText(item.grandparentThumb), rating: msRatingValue(item.audienceRating), airDate: msText(item.originallyAvailableAt), addedAt: msNumber(item.addedAt)}
    if out.rating <= 0 then out.rating = msRatingValue(item.rating)
    out.intro = invalid
    for each marker in msArray(item.Marker)
        if msText(marker.type) = "intro" then out.intro = {start: msSeconds(marker.startTimeOffset), finish: msSeconds(marker.endTimeOffset)}
    end for
    return out
end function

function msPlexItems(body as dynamic) as object
    out = []
    for each raw in msArray(msMap(msMap(body).MediaContainer).Metadata)
        item = msPlexItem(raw)
        if item <> invalid then out.push(item)
    end for
    return out
end function

function msEncode(value as string) as string
    ' Also used on the render thread, where roUrlTransfer is not allowed.
    return value.encodeUriComponent()
end function

function msPlexPoster(uri as string, token as string, thumb as string) as string
    if thumb = "" or uri = "" then return ""
    return uri + "/photo/:/transcode?width=240&height=360&minSize=1&url=" + msEncode(thumb) + "&X-Plex-Token=" + msEncode(token)
end function

' An episode's still, 16:9, for the title page's strip.
function msPlexStill(uri as string, token as string, thumb as string) as string
    if thumb = "" or uri = "" then return ""
    return uri + "/photo/:/transcode?width=400&height=225&minSize=1&url=" + msEncode(thumb) + "&X-Plex-Token=" + msEncode(token)
end function

' An episode stands for its show on a poster row.
function msPlexCard(item as object, server as object) as object
    values = {ratingKey: item.ratingKey, title: item.title, year: item.year, tmdbId: item.tmdbId, overview: item.overview, rating: item.rating, poster: msPlexPoster(msText(server.uri), msText(server.token), item.thumb)}
    if item.plexType = "show" then values.kind = "series"
    if item.plexType = "episode" or item.plexType = "season"
        values.kind = "series"
        values.ratingKey = item.showKey
        values.tmdbId = ""
        values.year = 0
        values.title = item.showTitle
        values.rating = 0.0
        values.poster = msPlexPoster(msText(server.uri), msText(server.token), item.showThumb)
        if item.plexType = "episode" then values.subtitle = "S" + item.season.toStr() + " E" + item.episode.toStr()
    end if
    card = msCard(values)
    if item.duration > 0 and item.viewOffset > 0 then card.progress = item.viewOffset / item.duration
    ' What Continue Watching's menu plays: this movie or episode, from where it stopped.
    card.playKey = item.ratingKey
    card.playOffset = item.viewOffset
    ' What tells it from the playlist's copy in Continue Watching.
    card.playAt = {season: item.season, episode: item.episode, duration: item.duration, seenAt: msNumber(item.seenAt)}
    return card
end function

function msEpisodeAfter(left as object, right as object) as boolean
    return left.season > right.season or (left.season = right.season and left.episode > right.episode)
end function

' The episode a show's Play button starts.
function msNextEpisode(episodes as object) as dynamic
    if episodes.count() = 0 then return invalid
    ' The one played last decides: the episode after it once it is watched. Episodes marked together
    ' share one time, and the furthest of them counts.
    newest = invalid
    going = invalid
    for each e in episodes
        seenAt = msNumber(e.seenAt)
        if seenAt > 0 and (e.viewCount > 0 or e.viewOffset > 0)
            if newest = invalid
                newest = e
            else if seenAt > msNumber(newest.seenAt) or (seenAt = msNumber(newest.seenAt) and msEpisodeAfter(e, newest))
                newest = e
            end if
        end if
        if e.viewOffset > 0 and e.viewCount = 0
            if going = invalid
                going = e
            else if seenAt > msNumber(going.seenAt)
                going = e
            end if
        end if
    end for
    if newest <> invalid
        after = invalid
        if newest.viewCount > 0
            for each e in episodes
                if msEpisodeAfter(e, newest)
                    if after = invalid
                        after = e
                    else if msEpisodeAfter(after, e)
                        after = e
                    end if
                end if
            end for
        end if
        if after <> invalid then return after
    end if
    ' Else the one part way.
    if going <> invalid then return going
    lastWatched = -1
    for i = 0 to episodes.count() - 1
        if episodes[i].viewCount > 0 then lastWatched = i
    end for
    for i = lastWatched + 1 to episodes.count() - 1
        if episodes[i].viewCount = 0 then return episodes[i]
    end for
    return episodes[0]
end function

' ---- Request server ----

' File sizes are bytes, often past 2 GB, so they add up as long numbers.
function msSeerrPercent(media as object, is4k = false as boolean) as integer
    size = 0&
    remaining = 0&
    for each file in msArray(msSeerrDownloads(media, is4k))
        size = size + msTime(file.size)
        remaining = remaining + msTime(file.sizeLeft)
    end for
    if size <= 0 then return -1
    return msNumber(((size - remaining) * 100) \ size)
end function

'' The 4K copy of a title has its own status and download beside the usual one's: a 4K request
' goes by those.
function msSeerrStatus(media as object, is4k as boolean) as integer
    if is4k then return msNumber(media.status4k)
    return msNumber(media.status)
end function

function msSeerrDownloads(media as object, is4k as boolean) as dynamic
    if is4k then return media.downloadStatus4k
    return media.downloadStatus
end function

' A card for one of this profile's 4K requests, going by the 4K copy.
sub msSeerrUse4k(card as object, media as object)
    percent = msSeerrPercent(media, true)
    card.status = msSeerrStatus(media, true)
    card.downloading = percent >= 0
    card.percent = percent
    card.badge = msBadge(card)
end sub

function msSeerrCard(raw as dynamic, forced = "" as string) as dynamic
    o = msMap(raw)
    mediaType = forced
    if mediaType = "" then mediaType = msText(o.mediaType)
    if mediaType <> "movie" and mediaType <> "tv" then return invalid
    title = msText(o.title)
    date = msText(o.releaseDate)
    if mediaType = "tv"
        title = msText(o.name)
        date = msText(o.firstAirDate)
    end if
    if title = "" or msText(o.id) = "" then return invalid
    media = msMap(o.mediaInfo)
    poster = ""
    if msText(o.posterPath) <> "" then poster = "https://image.tmdb.org/t/p/w342" + msText(o.posterPath)
    kind = "movie"
    if mediaType = "tv" then kind = "series"
    percent = msSeerrPercent(media)
    card = msCard({kind: kind, tmdbId: msText(o.id), title: title, year: msNumber(left(date, 4)), poster: poster, overview: msText(o.overview), status: msNumber(media.status), downloading: percent >= 0, percent: percent, ratingKey: msText(media.ratingKey), rating: msRatingValue(o.voteAverage)})
    card.badge = msBadge(card)
    return card
end function

function msSeerrPage(body as dynamic, kind as string) as object
    out = []
    for each raw in msArray(msMap(body).results)
        card = msSeerrCard(raw)
        if card <> invalid
            if kind = "" or card.kind = kind then out.push(card)
        end if
    end for
    return out
end function

function msSeerrSeasons(show as dynamic) as object
    o = msMap(show)
    media = msMap(o.mediaInfo)
    states = {}
    for each s in msArray(media.seasons)
        states["s" + msText(s.seasonNumber)] = msNumber(s.status)
    end for
    asked = {}
    for each request in msArray(media.requests)
        ' A declined request (3) leaves its seasons open to ask for again, and one for the 4K copy
        ' leaves the usual one open to ask for too.
        if msNumber(request.status) <> 3 and not msTrue(request.is4k)
            for each s in msArray(request.seasons)
                asked["s" + msText(s.seasonNumber)] = true
            end for
        end if
    end for
    out = []
    for each s in msArray(o.seasons)
        number = msNumber(s.seasonNumber)
        if number > 0
            key = "s" + number.toStr()
            state = 0
            if states[key] <> invalid then state = states[key]
            available = state = 5
            requested = not available and state <> 7 and (asked[key] = true or state = 2 or state = 3)
            out.push({number: number, available: available, requested: requested, requestable: not available and not requested})
        end if
    end for
    return out
end function

' The studio and network rows.
function msBrands(kind as string) as object
    if kind = "movie" then return [{id: 2, label: "Disney"}, {id: 3, label: "Pixar"}, {id: 420, label: "Marvel Studios"}, {id: 174, label: "Warner Bros."}, {id: 33, label: "Universal"}, {id: 4, label: "Paramount"}, {id: 34, label: "Sony Pictures"}, {id: 127928, label: "20th Century Studios"}, {id: 521, label: "DreamWorks Animation"}, {id: 1, label: "Lucasfilm"}, {id: 41077, label: "A24"}, {id: 1632, label: "Lionsgate"}]
    return [{id: 213, label: "Netflix"}, {id: 1024, label: "Prime Video"}, {id: 2739, label: "Disney+"}, {id: 49, label: "HBO"}, {id: 453, label: "Hulu"}, {id: 2552, label: "Apple TV+"}, {id: 4330, label: "Paramount+"}, {id: 3353, label: "Peacock"}, {id: 6, label: "NBC"}, {id: 16, label: "CBS"}, {id: 2, label: "ABC"}, {id: 19, label: "FOX"}, {id: 174, label: "AMC"}, {id: 318, label: "Starz"}, {id: 71, label: "The CW"}, {id: 4, label: "BBC One"}]
end function

' The host of an address. A plex.direct name carries its LAN address, which Seerr may share.
function msHostOf(address as string) as string
    text = address.trim()
    at = instr(1, text, "://")
    if at > 0 then text = mid(text, at + 3)
    for each mark in ["/", "?", "#"]
        cut = instr(1, text, mark)
        if cut > 0 then text = left(text, cut - 1)
    end for
    if instr(1, text, "@") > 0 then return ""
    if left(text, 1) = "["
        endAt = instr(1, text, "]")
        if endAt = 0 then return ""
        return left(text, endAt)
    end if
    colon = instr(1, text, ":")
    if colon > 0 then text = left(text, colon - 1)
    text = lcase(text)
    if right(text, 12) = ".plex.direct"
        dot = instr(1, text, ".")
        parts = left(text, dot - 1).split("-")
        if parts.count() = 4 then text = parts[0] + "." + parts[1] + "." + parts[2] + "." + parts[3]
    end if
    return text
end function

' Whether a host stays on the home network, where plain http is usual and does no harm: a private
' or link-local address, a name only the home network knows (one word, or an ending routers give
' names at home), carrier-grade and mesh VPN addresses. As msHostOf gives it: IPv6 in brackets.
function msIsLocalHost(host as string) as boolean
    name = lcase(host)
    if name = "" then return false
    if name = "localhost" then return true
    for each ending in [".local", ".lan", ".home", ".home.arpa", ".internal", ".localdomain"]
        if len(name) > len(ending) and right(name, len(ending)) = ending then return true
    end for
    if instr(1, name, ":") > 0 then return CreateObject("roRegex", "^\[?(::1\]?$|fe[89ab][0-9a-f]:|f[cd][0-9a-f]{2}:)", "").isMatch(name)
    parts = CreateObject("roRegex", "^([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})$", "").match(name)
    if parts.count() = 0 then return instr(1, name, ".") = 0
    a = parts[1].toInt()
    b = parts[2].toInt()
    for i = 1 to 4
        if parts[i].toInt() > 255 then return false
    end for
    return a = 10 or a = 127 or (a = 192 and b = 168) or (a = 172 and b >= 16 and b <= 31) or (a = 169 and b = 254) or (a = 100 and b >= 64 and b <= 127)
end function

function msSeerrAddress(raw as string) as string
    text = raw.trim()
    if text = "" then return ""
    ' As msEmbyAddress: on the internet no scheme means https.
    if instr(1, text, "://") = 0 and msIsLocalHost(msHostOf(text)) then text = "http://" + text
    if instr(1, text, "://") = 0 then text = "https://" + text
    if not CreateObject("roRegex", "^https?://[^/?#\s@]+(/[^?#\s]*)?$", "i").isMatch(text) then return ""
    while right(text, 1) = "/"
        text = left(text, len(text) - 1)
    end while
    if lcase(right(text, 7)) = "/api/v1" then text = left(text, len(text) - 7)
    return text
end function

function msSessionCookie(headers as object) as string
    for each header in headers
        for each name in header
            if lcase(name) = "set-cookie"
                first = msText(header[name]).split(";")[0]
                if instr(1, first, "connect.sid=") = 1 then return first
            end if
        end for
    end for
    return ""
end function

' ---- Quality ----

function msQualities() as object
    return [{kbps: 0, label: "Original"}, {kbps: 8000, label: "High (8 Mbps)"}, {kbps: 4000, label: "Medium (4 Mbps)"}, {kbps: 1500, label: "Low (1.5 Mbps)"}]
end function

function msStallWatch() as object
    return {stalls: [], since: -1, played: false, ignoreUntil: 0}
end function

sub msStallReset(w as object, now as integer)
    w.stalls = []
    w.since = -1
    w.ignoreUntil = now + 8
end sub

' Call about once a second. True once when the quality should drop: repeated stalls, or one long one.
function msStallTick(w as object, now as integer, buffering as boolean, wantsToPlay as boolean) as boolean
    if not buffering or not wantsToPlay
        if not buffering and wantsToPlay then w.played = true
        w.since = -1
        return false
    end if
    if w.since < 0
        w.since = now
        if w.played and now >= w.ignoreUntil then w.stalls.push(now)
    end if
    while w.stalls.count() > 0
        if now - w.stalls[0] <= 120 then exit while
        w.stalls.shift()
    end while
    began = w.since
    if w.ignoreUntil > began then began = w.ignoreUntil
    limit = 25
    if w.played then limit = 12
    if w.stalls.count() < 3 and now - began < limit then return false
    msStallReset(w, now)
    return true
end function

' A rating out of ten with one decimal, or nothing.
function msRatingText(rating as dynamic) as string
    if rating = invalid then return ""
    value = rating * 1.0
    if value <= 0 then return ""
    tenths = int(value * 10 + 0.5)
    return (tenths \ 10).toStr() + "." + (tenths mod 10).toStr()
end function

function msRatingValue(value as dynamic) as float
    if value = invalid then return 0.0
    t = type(value)
    if t = "roString" or t = "String" then return val(value) * 1.0
    if t = "roInteger" or t = "Integer" or t = "roFloat" or t = "Float" or t = "roDouble" or t = "Double" or t = "LongInteger" then return value * 1.0
    return 0.0
end function

' A Browse tile's tint, picked by name so a tile keeps its color: the other AerioTV apps' eight.
function msTileHue(name as string) as string
    hues = ["0x7A2E2EFF", "0x2E5A7AFF", "0x5A3E7AFF", "0x2E6A55FF", "0x7A5A2EFF", "0x3E4D7AFF", "0x6E3E5EFF", "0x3E6E6EFF"]
    sum = 0
    for i = 1 to len(name)
        sum = (sum * 31 + asc(mid(name, i, 1))) mod 1000003
    end for
    return hues[sum mod hues.count()]
end function
