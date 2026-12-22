' The library's sort orders, the letter rail, a show's episodes and season marks in every mix of a
' playlist, Plex, Emby and Jellyfin. A home with no Emby and no Jellyfin must ask exactly what it
' asked before there were either: tests/fixtures/media-server/requests-plex-only.json was recorded on
' the version before them, with the same requests.

sub main()
    m.wholeLists = true
    before = tFixture("requests-plex-only")
    for each home in homes()
        name = homeName(home)
        lines = requestsOf(home, libraryAsks(home))
        if not home.emby and not home.jellyfin
            tEqual(lines, before[name], name + ": the same requests as before Emby and Jellyfin")
        end if
        ownServersTests(home, name)
        seasonTests(home, name)
    end for
    tDone("MediaServerLibraryMixes")
end sub

function libraryAsks(home as object) as object
    out = []
    for each kind in ["movie", "series"]
        for each sort in ["titleAsc", "titleDesc", "yearDesc", "yearAsc", "ratingDesc"]
            out.push({op: "library", kind: kind, sort: sort})
        end for
        out.push({op: "letter", kind: kind, sort: "titleAsc", letter: "B"})
        out.push({op: "letter", kind: kind, sort: "titleDesc", letter: "B"})
        out.push({op: "home", kind: kind})
    end for
    out.push({op: "title", card: msCard({kind: "series", title: "Breaking Bad", year: 2008, tmdbId: "1396"})})
    if home.plex
        out.push({op: "plexMark", mark: "watched", ratingKey: "2010201"})
        out.push({op: "plexMark", mark: "unwatched", ratingKey: "2010201"})
        for each mark in ["watched", "unwatched"]
            out.push({op: "plexMark", mark: mark, ratingKey: "", keys: ["2010101", "2010102", "2010201"], season: true})
        end for
    end if
    return out
end function

' Season 1 of the show, opened and marked: each server that has it is told about its own episodes, and
' only those its copy has differently. Emby has episode 1 watched and 2 part way, Plex has both
' watched, and Jellyfin has 1 watched, 2 part way and 3 not started.
sub seasonTests(home as object, name as string)
    if not home.plex and not home.emby and not home.jellyfin then return
    useHome(home)
    card = {kind: "series", title: "Breaking Bad", year: 2008, tmdbId: "1396"}
    if home.plex then card.ratingKey = "201"
    if home.emby then card.embyKey = "emby-8d3c:200"
    if home.jellyfin then card.jellyfinKey = jellyfinId("0200")
    result = runOp({op: "title", card: msCard(card)})
    mark = msSeasonMark(result.episodes, 1)
    ' Plex alone has both of its episodes watched; the others have one to finish.
    wanted = "watched"
    if home.plex and not home.jellyfin and not home.emby then wanted = "seasonClear"
    tEqual(mark.id, wanted, name + ": what the season's menu offers")
    keys = {}
    for each key in mark.keys
        keys[key] = true
    end for
    tEqual([keys["2010201"], keys["2010202"], keys["emby-8d3c:299"], keys[jellyfinId("0221")]], [invalid, invalid, invalid, invalid], name + ": nothing outside the season")
    if wanted = "watched"
        tEqual([keys["emby-8d3c:212"] = true, keys["emby-8d3c:211"] = true], [home.emby, false], name + ": Emby's unfinished episode, not the watched one")
        tEqual([keys[jellyfinId("0212")] = true, keys[jellyfinId("0213")] = true, keys[jellyfinId("0211")] = true], [home.jellyfin, home.jellyfin, false], name + ": and Jellyfin's two")
        ' An episode one server has not finished is marked on every server that has it.
        tEqual([keys["2010101"] = true, keys["2010102"] = true], [false, home.plex], name + ": Plex's copy of the unfinished one, not of the one watched everywhere")
    end if
    before = tRequests().count()
    mark.id = "watched"
    freshTask()
    tCheck(runOp({op: "plexMark", mark: mark.id, keys: mark.keys, season: true}).ok, name + ": told")
    tEqual(tRequests().count() - before, mark.keys.count(), name + ": one request for each")
end sub

function jellyfinId(id as string) as string
    return "jellyfin-7c1d:0000000000000000000000000000" + id
end function
