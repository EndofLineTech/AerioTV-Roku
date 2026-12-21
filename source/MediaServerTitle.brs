' The title page's words, the same as the other AerioTV apps: the meta line under the title, the
' play buttons' labels, the status card, the facts grid and the episode strip's lines.

function msMonthName(month as integer) as string
    names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    if month < 1 or month > 12 then return ""
    return names[month - 1]
end function

' "2021-10-22" as "Oct 22, 2021"; anything else as it came, or "".
function msDateText(iso as string) as string
    parts = left(iso, 10).split("-")
    if parts.count() <> 3 then return ""
    month = msMonthName(parts[1].toInt())
    if month = "" or parts[0].toInt() <= 0 then return ""
    return month + " " + parts[2].toInt().toStr() + ", " + parts[0]
end function

function msRuntimeText(minutes as integer) as string
    if minutes <= 0 then return ""
    if minutes < 60 then return minutes.toStr() + "m"
    text = (minutes \ 60).toStr() + "h"
    if minutes mod 60 > 0 then text = text + " " + (minutes mod 60).toStr() + "m"
    return text
end function

' "2021 · 2h 35m · Science Fiction ★ 7.9", leaving out what is not known.
function msTitleMeta(year as integer, minutes as integer, genres as object, rating as dynamic) as string
    parts = []
    if year > 0 then parts.push(year.toStr())
    if minutes > 0 then parts.push(msRuntimeText(minutes))
    if genres.count() > 0 then parts.push(genres[0])
    text = parts.join(" · ")
    stars = msRatingText(rating)
    if stars <> ""
        if text <> "" then text = text + " · "
        text = text + "★ " + stars
    end if
    return text
end function

function msEmptyDetails() as object
    return {backdrop: "", minutes: 0, genres: [], rating: 0.0, released: "", directors: [], cast: [], countries: [], seasons: 0, episodes: 0, trailer: "", nextEpisode: invalid, requestEnded: 0}
end function

' What the request server says about a title, from its movie or tv answer.
function msSeerrDetails(raw as dynamic) as object
    o = msMap(raw)
    out = msEmptyDetails()
    if msText(o.backdropPath) <> "" then out.backdrop = "https://image.tmdb.org/t/p/w1280" + msText(o.backdropPath)
    out.minutes = msNumber(o.runtime)
    if out.minutes = 0
        times = msArray(o.episodeRunTime)
        if times.count() > 0 then out.minutes = msNumber(times[0])
    end if
    for each genre in msArray(o.genres)
        if msText(genre.name) <> "" then out.genres.push(msText(genre.name))
    end for
    out.rating = msRatingValue(o.voteAverage)
    out.released = msText(o.releaseDate)
    if out.released = "" then out.released = msText(o.firstAirDate)
    credits = msMap(o.credits)
    for each person in msArray(credits.crew)
        if msText(person.job) = "Director" and out.directors.count() < 2 then out.directors.push(msText(person.name))
    end for
    for each person in msArray(o.createdBy)
        if out.directors.count() < 2 and msText(person.name) <> "" then out.directors.push(msText(person.name))
    end for
    for each person in msArray(credits.cast)
        if out.cast.count() >= 15 then exit for
        photo = ""
        if msText(person.profilePath) <> "" then photo = "https://image.tmdb.org/t/p/w185" + msText(person.profilePath)
        if msText(person.name) <> "" then out.cast.push({name: msText(person.name), role: msText(person.character), photo: photo})
    end for
    for each country in msArray(o.productionCountries)
        if msText(country.name) <> "" then out.countries.push(msText(country.name))
    end for
    out.seasons = msNumber(o.numberOfSeasons)
    out.episodes = msNumber(o.numberOfEpisodes)
    for each video in msArray(o.relatedVideos)
        if out.trailer = "" and msText(video.type) = "Trailer" and msText(video.site) = "YouTube" and msText(video.key) <> "" then out.trailer = msText(video.key)
    end for
    out.requestEnded = msRequestEnded(msMap(o.mediaInfo).requests)
    nextAir = msMap(o.nextEpisodeToAir)
    if msText(nextAir.airDate) <> "" then out.nextEpisode = {season: msNumber(nextAir.seasonNumber), episode: msNumber(nextAir.episodeNumber), airDate: msText(nextAir.airDate)}
    return out
end function

' What Plex says about a title, from its metadata.
function msPlexDetails(raw as dynamic, server as object) as object
    o = msMap(raw)
    out = msEmptyDetails()
    art = msText(o.art)
    if art <> "" and msText(server.uri) <> "" then out.backdrop = msText(server.uri) + "/photo/:/transcode?width=1280&height=720&minSize=1&url=" + msEncode(art) + "&X-Plex-Token=" + msEncode(msText(server.token))
    out.minutes = msSeconds(o.duration) \ 60
    for each tag in msArray(o.Genre)
        if msText(tag.tag) <> "" then out.genres.push(msText(tag.tag))
    end for
    out.rating = msRatingValue(o.audienceRating)
    if out.rating <= 0 then out.rating = msRatingValue(o.rating)
    out.released = msText(o.originallyAvailableAt)
    for each tag in msArray(o.Director)
        if out.directors.count() < 2 and msText(tag.tag) <> "" then out.directors.push(msText(tag.tag))
    end for
    for each tag in msArray(o.Role)
        if out.cast.count() >= 15 then exit for
        if msText(tag.tag) <> "" then out.cast.push({name: msText(tag.tag), role: msText(tag.role), photo: msText(tag.thumb)})
    end for
    for each tag in msArray(o.Country)
        if msText(tag.tag) <> "" then out.countries.push(msText(tag.tag))
    end for
    out.seasons = msNumber(o.childCount)
    out.episodes = msNumber(o.leafCount)
    return out
end function

' The first answer wins; the second fills in what it lacks.
function msMergeDetails(first as object, second as object) as object
    out = msEmptyDetails()
    for each name in out
        value = first[name]
        other = second[name]
        empty = value = invalid
        if not empty
            t = type(value)
            if t = "roArray" then empty = value.count() = 0
            if t = "roString" or t = "String" then empty = value = ""
            if t = "roInteger" or t = "Integer" then empty = value = 0
            if t = "roFloat" or t = "Float" or t = "Double" or t = "roDouble" then empty = value <= 0
        end if
        if empty then out[name] = other else out[name] = value
        if out[name] = invalid and name <> "nextEpisode" then out[name] = msEmptyDetails()[name]
    end for
    return out
end function

' The Details grid under the cast: Genre, Released, Runtime, Director, Country; a series has its
' seasons and episodes in Runtime's place.
function msFacts(details as object, kind as string) as object
    out = []
    if details.genres.count() > 0
        shown = []
        for each genre in details.genres
            if shown.count() < 3 then shown.push(genre)
        end for
        out.push({label: "Genre", value: shown.join(", ")})
    end if
    ' Released only when it is a date, not a bare year.
    released = ""
    if len(msText(details.released)) > 4 then released = msDateText(details.released)
    if released <> "" then out.push({label: "Released", value: released})
    if kind = "series"
        if details.seasons > 0
            value = details.seasons.toStr() + " season"
            if details.seasons <> 1 then value = value + "s"
            if details.episodes > 0
                value = value + ", " + details.episodes.toStr() + " episode"
                if details.episodes <> 1 then value = value + "s"
            end if
            out.push({label: "Seasons", value: value})
        end if
    else if details.minutes > 0
        out.push({label: "Runtime", value: msRuntimeText(details.minutes)})
    end if
    if details.directors.count() > 0
        out.push({label: "Director", value: details.directors.join(", ")})
    end if
    ' The cast has its own strip above, so it is not repeated here.
    if details.countries.count() > 0 then out.push({label: "Country", value: details.countries[0]})
    return out
end function

' The card shown where Request was, while a request is on its way. Invalid when there is none.
function msStatusCard(card as object) as dynamic
    status = msNumber(card.status)
    if msHasCopy(card) and status <> 3 then return invalid
    server = msRequestsName()
    if status = 3 and msTrue(card.downloading)
        note = ""
        if msNumber(card.percent) >= 0 then note = msNumber(card.percent).toStr() + "%"
        if msNumber(card.minutesLeft) > 0
            if note <> "" then note = note + ", "
            note = note + "about " + msEtaText(msNumber(card.minutesLeft)) + " left"
        end if
        return {title: "Downloading to " + server, note: note, percent: msNumber(card.percent)}
    end if
    if status = 2 or status = 3 then return {title: "Requested for " + server, note: "Waiting to be picked up", percent: -1}
    if status = 5 and not msHasCopy(card) then return {title: "Ready on " + server, note: "It shows up here once " + server + " has read it in", percent: -1}
    return invalid
end function

' A play button's label: "Play from Plex", "Resume from Plex · 42 min left",
' "Resume S2 E5 from Playlist".
function msPlayLabel(source as string, offset as integer, duration as integer, season as integer, episode as integer) as string
    what = ""
    if season > 0 or episode > 0 then what = " S" + season.toStr() + " E" + episode.toStr()
    if offset > 0
        label = "Resume" + what + " from " + source
        remaining = msTimeLeft(offset, duration)
        if remaining <> "" then label = label + " · " + remaining
        return label
    end if
    return "Play" + what + " from " + source
end function

' "Next episode (S2 E5) tomorrow" or "... on Dec 21", or "" once it has aired.
function msNextAirText(upcoming as dynamic, nowIso as string) as string
    if upcoming = invalid or msText(upcoming.airDate) = "" then return ""
    what = "Next episode (S" + msNumber(upcoming.season).toStr() + " E" + msNumber(upcoming.episode).toStr() + ")"
    air = left(upcoming.airDate, 10)
    if air < left(nowIso, 10) then return ""
    if air = left(nowIso, 10) then return what + " today"
    tomorrow = CreateObject("roDateTime")
    tomorrow.fromISO8601String(left(nowIso, 10) + "T12:00:00Z")
    tomorrow.fromSeconds(tomorrow.asSeconds() + 86400)
    stamp = tomorrow.toISOString()
    if air = left(stamp, 10) then return what + " tomorrow"
    return what + " on " + msDateText(air)
end function

' The episode strip's second line: "42m · Mar 3, 2021".
function msEpisodeLine(minutes as integer, airDate as string) as string
    parts = []
    if minutes > 0 then parts.push(msRuntimeText(minutes))
    date = msDateText(airDate)
    if date <> "" then parts.push(date)
    return parts.join(" · ")
end function

' The season numbers with episodes, in order.
function msEpisodeSeasons(episodes as object) as object
    seen = {}
    out = []
    for each e in episodes
        key = "s" + e.season.toStr()
        if seen[key] = invalid
            seen[key] = true
            out.push(e.season)
        end if
    end for
    out.sort()
    return out
end function

' Time left on a download: "12 min" under an hour, else "1h 15m".
function msEtaText(minutes as integer) as string
    if minutes < 60 then return minutes.toStr() + " min"
    return msRuntimeText(minutes)
end function

' 1 when this title's requests all ended without arriving (declined 3 or failed 4), so My
' Requests can let it go; 0 while any is still waiting or approved.
function msRequestEnded(requests as dynamic) as integer
    ended = 0
    for each request in msArray(requests)
        status = msNumber(msMap(request).status)
        if status = 3 or status = 4
            ended = 1
        else if status = 1 or status = 2
            return 0
        end if
    end for
    return ended
end function

' Where a show's episodes are entered: the one after the episode watched last, or that one while it is
' unfinished, whatever is unwatched before it. Episodes marked together share one time, and the
' furthest of them counts. -1 when none has been watched.
function msEpisodeEntry(episodes as object) as integer
    newest = -1
    for i = 0 to episodes.count() - 1
        e = episodes[i]
        if e.viewCount > 0 or e.viewOffset > 0
            if newest < 0
                newest = i
            else if msNumber(e.seenAt) >= msNumber(episodes[newest].seenAt)
                newest = i
            end if
        end if
    end for
    if newest < 0 then return -1
    if episodes[newest].viewOffset = 0 and newest < episodes.count() - 1 then return newest + 1
    return newest
end function
