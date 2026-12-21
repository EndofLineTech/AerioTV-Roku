' The media server cases shared with AerioTV-Android and AerioTV-Apple
' (tests/fixtures/media-server/title-match-cases.json and sync-cases.json, copied unchanged).
' Every case runs through the code this Roku uses. A case this Roku does not yet agree with is
' named in knownDifferences() with its reason; a listed case that starts passing fails the suite,
' so the list cannot go stale.

sub main()
    titleCases()
    syncReadCases()
    syncMergeCases()
    syncEmbyCases()
    syncAccountCases()
    tDone("MediaServerSharedCases")
end sub

' name -> reason. Empty: this Roku agrees with every shared case.
function knownDifferences() as object
    return {}
end function

sub sharedCase(name as string, agrees as boolean, detail as string)
    known = knownDifferences()
    if known.doesExist(name)
        tCheck(not agrees, "known difference '" + name + "' now passes; remove it from knownDifferences")
        print "known difference: "; name; " ("; known[name]; ")"
        return
    end if
    if not agrees then print "  "; detail
    tCheck(agrees, "shared case: " + name)
end sub

' Playlist rows are linked to Plex titles by msPlexLink, the pairing For You, Library and the
' category rows use. A null year comes from the name, as the playlist catalog reads it.
sub titleCases()
    data = tFixture("title-match-cases")
    tEqual(data.version, 1, "title cases version")
    tCheck(data.cases.count() >= 20, "title cases are all there")
    for each entry in data.cases
        cards = []
        for each row in entry.playlist
            title = msText(row.title)
            cards.push(msCard({kind: "movie", title: title, year: msPlaylistYear(row.year, title), tmdbId: msText(row.tmdbId), playlistId: msText(row.id), key: "playlist:" + msText(row.id)}))
        end for
        items = []
        for each row in entry.server
            items.push({title: msText(row.title), year: msNumber(row.year), tmdbId: msText(row.tmdbId), ratingKey: msText(row.id)})
        end for
        msPlexLink(cards, msPlexIndex(items))
        links = {}
        for each card in cards
            if card.ratingKey <> "" then links[card.playlistId] = card.ratingKey
        end for
        sharedCase(entry.name, tText(links) = tText(entry.links), "expected " + tText(entry.links) + ", got " + tText(links))
    end for
end sub

' What this Roku reads from the household setup: msSyncedSetup, which opAdoptAccount uses. It does
' not read the Plex library list, ready notices or playlist watch setting from sync, so those are
' skipped.
function syncReadMatches(doc as dynamic, expect as object) as object
    setup = msSyncedSetup(doc)
    mismatches = []
    for each field in ["plexServerId", "plexServerName", "seerrUrl", "perProfile", "embyServerId", "embyServerName", "embyLibraries", "jellyfinServerId", "jellyfinServerName", "jellyfinLibraries", "seerrKind"]
        if expect.doesExist(field) and tText(setup[field]) <> tText(expect[field]) then mismatches.push(field + " expected " + tText(expect[field]) + ", got " + tText(setup[field]))
    end for
    return mismatches
end function

sub syncReadCases()
    data = tFixture("sync-cases")
    tEqual(data.version, 1, "sync cases version")
    for each group in [data.reads, data.tolerance]
        for each entry in group
            mismatches = syncReadMatches(entry.doc, entry.expect)
            sharedCase(entry.name, mismatches.count() = 0, mismatches.join("; "))
        end for
    end for
end sub

' This Roku never merges two devices' setups; it only reads one. What it shares with a merge is
' comparing changedAt, epoch milliseconds past 32 bits. So each part is picked here by msTime, the
' newer change winning, and the result read as above.
sub syncMergeCases()
    syncMerges(tFixture("sync-cases").merges)
end sub

' The Emby and Jellyfin parts and which account the request server uses, all in parts older apps skip.
sub syncEmbyCases()
    data = tFixture("sync-cases")
    tCheck(data.emby.count() >= 7, "Emby cases are all there")
    tCheck(data.jellyfin.count() >= 6, "Jellyfin cases are all there")
    tEqual(tFixture("emby/views").Items.count() > 0 and tFixture("jellyfin/views").Items.count() > 0, true, "both servers' recorded answers are readable")
    for each group in [data.emby, data.jellyfin]
        merges = []
        for each entry in group
            if entry.doc = invalid
                merges.push(entry)
            else
                mismatches = syncReadMatches(entry.doc, entry.expect)
                sharedCase(entry.name, mismatches.count() = 0, mismatches.join("; "))
            end if
        end for
        tCheck(merges.count() > 0, "and one of them is a merge")
        syncMerges(merges)
    end for
end sub

sub syncMerges(entries as object)
    for each entry in entries
        for each order in [[entry.a, entry.b], [entry.b, entry.a]]
            merged = {}
            for each doc in order
                for each part in doc
                    mine = msMap(merged[part])
                    theirs = msMap(doc[part])
                    if mine.count() = 0 or msTime(theirs.changedAt) > msTime(mine.changedAt) then merged[part] = theirs
                end for
            end for
            mismatches = syncReadMatches(merged, entry.expect)
            sharedCase(entry.name, mismatches.count() = 0, mismatches.join("; "))
        end for
    end for
end sub

' The profile's own Plex sign-in beside the setup: read, and taken only when newer.
sub syncAccountCases()
    data = tFixture("sync-cases")
    doc = invalid
    for each entry in data.tolerance
        if entry.name = "a Plex sign-in beside the setup is not part of it" then doc = entry.doc
    end for
    tCheck(doc <> invalid, "the sign-in case is in the shared file")
    part = profilePlexAccount({categories: {mediaServers: {data: doc}}})
    tEqual(part.token, "fake-token-not-real", "the synced sign-in's token")
    tEqual(part.name, "Someone", "the synced sign-in's name")
    tEqual(part.changedAt, 1766000000000&, "changedAt keeps all its digits")
    tCheck(profilePlexIsNews(part, 1765999999999&), "a sign-in one millisecond newer is news")
    tCheck(not profilePlexIsNews(part, 1766000000000&), "the same sign-in is not news")
    tCheck(not profilePlexIsNews(part, "1766000000001"), "an older sign-in is not news, whatever type the time was kept as")
    ' Before the fix, int() wrapped both times to 32 bits; these two then compared backwards.
    later = {removed: false, changedAt: 4294967296001&}
    tCheck(profilePlexIsNews(later, 4294967296000&), "times 2^32 apart still compare")
    tCheck(not profilePlexIsNews({removed: false, changedAt: 4294967295000&}, 4294967296000&), "and the older one loses")
end sub
