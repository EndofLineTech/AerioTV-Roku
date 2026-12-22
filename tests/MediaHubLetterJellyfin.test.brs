' The Library over Jellyfin beside Emby, Plex and a playlist, and alone: its letter rail and its sort
' orders. The real screen and server reads against the stand-in servers of
' tests/support/MediaHubScreen.brs.

sub main()
    m.playlistRows = []
    m.plexOrders = {title: []}
    m.embyRows = []
    allSourcesTests()
    awayTests()
    orderTests()
    aloneTests()
    tDone("MediaHubLetterJellyfin")
end sub

' Three servers whose libraries share a number, and a playlist too big to list.
sub allSourcesTests()
    m.withEmby = true
    m.withJellyfin = true
    m.plexOrders = {title: [plexRow("3", "Title 0004 Plex", 2001, 7.0), plexRow("4", "Title 0005 All", 2001, 7.0)]}
    m.embyRows = [embyRow("2", "Title 0003 Emby", 2001), embyRow("5", "Title 0005 All", 2001)]
    m.jellyfinRows = [embyRow("1", "The Matrix", 1999), embyRow("6", "Title 0002 Jellyfin", 2001), embyRow("7", "Title 0005 All", 2001), embyRow("8", "Zulu", 2001)]
    openLetters("titleAsc", true)
    pickLetter("T")
    tEqual(focusedTitle(), "The Matrix", "T starts with the title Jellyfin files under M")
    tEqual(m.shownGrid[shownAt("The Matrix")].jellyfinKey, "jellyfin-7c1d:1", "and it is Jellyfin's")
    order = []
    for each title in ["Title 0002 Jellyfin", "Title 0003 Emby", "Title 0004 Plex"]
        order.push(m.shownGrid[shownAt(title) - 1].title)
    end for
    tEqual(order, ["Title 0002", "Title 0003", "Title 0004"], "each server's titles in their places")
    at = shownAt("Title 0005 All")
    tEqual(msCardKeys(m.shownGrid[at]), ["emby-8d3c:5", "jellyfin-7c1d:7", "4"], "one title for a copy on each server")
    tCheck(noTitleTwice(), "no title twice")
    pickLetter("Z")
    tEqual(focusedTitle(), "Zulu", "a letter only Jellyfin has")
    whole = 0
    for each url in m.jellyfinUrls
        if instr(1, url, "Limit=500") > 0 then whole++
    end for
    tEqual(whole, 1, "its titles are read once for every letter")
    tEqual(serverRowsPath("jellyfin-7c1d:1"), "cachefs:/media-jellyfin-7c1d-1.json", "and kept in their own file")
end sub

sub awayTests()
    m.embyRows = [embyRow("1", "Tango", 2001)]
    m.jellyfinRows = [embyRow("1", "Tempo", 2001)]
    for each part in ["items", "all"]
        openLetters("titleAsc")
        m.jellyfinDown = part
        pickLetter("T")
        tEqual([focusedTitle(), shownAt("Tempo")], ["Tango", -1], "the others still open at the letter")
        tCheck(instr(1, m.libCount.text, "Jellyfin did not answer") > 0 and instr(1, m.libCount.text, "Emby") = 0, "and Jellyfin alone is named, without its " + part)
    end for
end sub

sub orderTests()
    m.playlistRows = [playlistRow(1, "Bravo", 1990, "5.0")]
    m.plexOrders = {title: [plexRow("1", "Charlie", 2000, 7.0)]}
    m.embyRows = [embyRow("1", "Alpha", 2005), embyRow("2", "Echo", 1980)]
    m.jellyfinRows = [embyRow("1", "Delta", 2010), embyRow("2", "Nameless", 0), embyRow("3", "Alpha", 2005)]
    wanted = {
        titleAsc: ["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Nameless"]
        titleDesc: ["Nameless", "Echo", "Delta", "Charlie", "Bravo", "Alpha"]
        yearDesc: ["Delta", "Alpha", "Charlie", "Bravo", "Echo", "Nameless"]
        yearAsc: ["Echo", "Bravo", "Charlie", "Alpha", "Delta", "Nameless"]
    }
    for each sort in ["titleAsc", "titleDesc", "yearDesc", "yearAsc"]
        openLibrary(sort, true)
        pump()
        scrollToEnd()
        tEqual(shownTitles(), wanted[sort], sort)
    end for
    openLibrary("ratingDesc", true)
    pump()
    scrollToEnd()
    tEqual(shownTitles(2), ["Charlie", "Bravo"], "rated titles first")
    tEqual(m.shownGrid.count(), 6, "and every title once")
    sources = [embySource("1", "ratingDesc"), embySource("1", "ratingDesc", "Jellyfin"), embySource("2", "ratingDesc", "Jellyfin")]
    tEqual(msSortNote(sources, "ratingDesc"), "Emby and Jellyfin titles shown A to Z, not by rating", "and it is said")
    tEqual(sources[1].id, "jellyfin-7c1d:1", "never another server's library")
    tEqual(instr(1, embySourcePath("movie", sources[1], "yearDesc"), "/Items?UserId=u&ParentId=1&"), 1, "asked Jellyfin's way")
end sub

' Jellyfin and nothing else.
sub aloneTests()
    m.withEmby = false
    m.playlistRows = []
    m.plexOrders = {title: []}
    m.jellyfinRows = []
    for each letter in ["A", "M", "S"]
        for i = 1 to 40
            m.jellyfinRows.push(embyRow(letter + i.toStr(), letter + "ape " + (100 + i).toStr(), 2001))
        end for
    end for
    openLibrary("titleAsc")
    m.top.playlist = invalid
    showLibrary()
    pump()
    pickLetter("N")
    tEqual(focusedTitle(), "Sape 101", "no N: the next letter that has titles")
    tEqual([m.embyUrls.count(), m.plexUrls.count()], [0, 0], "nobody else is asked")
end sub
