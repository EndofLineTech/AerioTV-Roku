' The Library over Emby beside Plex and a playlist: its letter rail and its sort orders. The real
' screen and server reads against the stand-in servers of tests/support/MediaHubScreen.brs.

sub main()
    m.playlistRows = []
    m.plexOrders = {title: []}
    m.embyRows = []
    allSourcesTests()
    embyAwayTests()
    embyOrderTests()
    withoutEmbyTests()
    pageTests()
    tDone("MediaHubLetterEmby")
end sub

' A letter 72,000 titles into the playlist, with Plex and Emby libraries that share a number.
sub allSourcesTests()
    m.withEmby = true
    m.plexOrders = {title: [plexRow("1", "Aardvark", 2001, 7.0), plexRow("2", "Title 0002", 2001, 7.0), plexRow("3", "Title 0004 Plex", 2001, 7.0), plexRow("4", "Title 0005 Both", 2001, 7.0)]}
    m.embyRows = [embyRow("1", "Aardvark", 2001), embyRow("2", "The Matrix", 1999), embyRow("3", "Title 0002", 2001), embyRow("4", "Title 0003 Emby", 2001), embyRow("5", "Title 0005 Both", 2001), embyRow("6", "Zulu", 2001)]
    openLetters("titleAsc", true)
    tEqual(shownAt("Aardvark") >= 0, true, "both servers in the library before a jump")
    pickLetter("T")
    tEqual(focusedTitle(), "The Matrix", "T starts with the title Emby files under M")
    at = shownAt("Title 0002")
    tEqual([m.shownGrid[at].ratingKey, m.shownGrid[at].embyKey, m.shownGrid[at].playlistId <> ""], ["2", "emby-8d3c:3", true], "one title for all three copies")
    tEqual(m.shownGrid[at].badge, "Media Server + Playlist", "badged as such")
    tEqual(m.shownGrid[shownAt("Title 0003") + 1].title, "Title 0003 Emby", "Emby's own title in its place")
    tEqual(m.shownGrid[shownAt("Title 0004") + 1].title, "Title 0004 Plex", "and Plex's")
    at = shownAt("Title 0005 Both")
    tEqual([m.shownGrid[at].ratingKey, m.shownGrid[at].embyKey], ["4", "emby-8d3c:5"], "one title for a copy on each server")
    scrollOnce(true)
    tEqual(m.shownGrid[shownAt("The Matrix") - 1].title, "Sitle 4000", "S comes before it")
    tCheck(noTitleTwice(), "no title twice")
    asked = [m.embyUrls.count(), m.plexUrls.count()]
    pickLetter("Z")
    tEqual(focusedTitle(), "Zulu", "a letter only Emby has")
    tEqual(m.plexUrls.count(), asked[1], "Plex's titles are read once")
    items = 0
    for each url in m.embyUrls
        if instr(1, url, "Limit=500") > 0 then items++
    end for
    tEqual(items, 1, "and Emby's")
    openLetters("titleDesc", true)
    pickLetter("T")
    tEqual(focusedTitle(), "Title 4000", "Z to A opens on the last T")
    scrollOnce(true)
    tEqual(m.shownGrid[shownAt("Title 4000") - 1].title, "Uitle 0001", "and meets the letter above")
end sub

' Emby's titles never go missing from a jump unsaid.
sub embyAwayTests()
    m.withEmby = true
    m.embyRows = [embyRow("1", "Tango", 2001)]
    for each part in ["items", "all"]
        openLetters("titleAsc")
        m.embyDown = part
        pickLetter("T")
        tEqual(focusedTitle(), "Title 0001", "the playlist still opens at the letter")
        tCheck(instr(1, m.libCount.text, "Emby did not answer") > 0, "and Emby is named, without its " + part)
    end for
end sub

sub embyOrderTests()
    m.withEmby = true
    m.playlistRows = [playlistRow(1, "Bravo", 1990, "5.0"), playlistRow(2, "Delta", 2010, "6.0")]
    m.plexOrders = {title: [plexRow("1", "Charlie", 2000, 7.0)]}
    m.embyRows = [embyRow("1", "Alpha", 2005), embyRow("2", "Nameless", 0), embyRow("3", "Echo", 1980), embyRow("4", "The Bravo Two", 1995)]
    wanted = {
        yearDesc: ["Delta", "Alpha", "Charlie", "The Bravo Two", "Bravo", "Echo", "Nameless"]
        yearAsc: ["Echo", "Bravo", "The Bravo Two", "Charlie", "Alpha", "Delta", "Nameless"]
    }
    for each sort in ["titleAsc", "titleDesc", "yearDesc", "yearAsc"]
        openLibrary(sort, true)
        pump()
        scrollToEnd()
        titles = shownTitles()
        if left(sort, 5) = "title"
            ' Emby files "The Bravo Two" under B, so the merge meets it there.
            found = {}
            for each title in titles
                found[title] = true
            end for
            tEqual([titles.count(), found.count()], [7, 7], "every title once in " + sort)
        else
            tEqual(titles, wanted[sort], sort)
        end if
    end for
    openLibrary("ratingDesc", true)
    pump()
    scrollToEnd()
    tEqual(shownTitles(3), ["Charlie", "Delta", "Bravo"], "rated titles first")
    tEqual(m.shownGrid.count(), 7, "Emby's after them")
    openLibrary("ratingDesc", true)
    pump()
    tEqual(msSortNote([embySource("1", "ratingDesc")], "ratingDesc"), "Emby titles shown A to Z, not by rating", "and it is said")
    tEqual([msEmbySort("titleDesc"), msEmbySort("")], ["SortName&SortOrder=Descending", "SortName&SortOrder=Ascending"], "the order Emby is asked for")
end sub

sub pageTests()
    source = {offset: 0, buffer: [], done: false}
    dated = msCard({title: "Arrival", year: 2016})
    undated = msCard({title: "Nameless"})
    takeBatch(source, [undated, dated], "yearDesc", false)
    tEqual([source.buffer.count(), source.held.count(), source.offset, source.done], [1, 1, 60, false], "a title with no year waits")
    takeBatch(source, [], "yearDesc", true)
    tEqual([source.buffer[0].title, source.held.count(), source.done], ["Nameless", 0, true], "for the end")
    source = {offset: 60, buffer: [], done: false}
    takeBatch(source, [msCard({title: "A", year: 1990}), dated], "yearDesc", true)
    tEqual([source.last, source.offset, source.buffer.count(), source.done], [true, 0, 0, false], "a server that did not sort is read again A to Z")
    m.withEmby = true
    openLibrary("yearDesc", true)
    source = embySource("1", "yearDesc")
    tEqual(source.id, "emby-8d3c:1", "never a Plex library's id")
    path = embySourcePath("movie", source, "yearDesc")
    tCheck(instr(1, path, "ParentId=1&") > 0 and instr(1, path, "SortBy=ProductionYear,SortName&SortOrder=Descending") > 0, "asked by year")
    source.last = true
    tCheck(instr(1, embySourcePath("movie", source, "yearDesc"), "SortBy=SortName&SortOrder=Ascending") > 0, "or A to Z when it cannot")
    ' What is asked ahead is what the reads after it take, so nothing is asked twice.
    sources = [embySource("1", "yearDesc"), {id: "1", offset: 0, page: 1, done: false, buffer: []}]
    askSourcesTogether("movie", sources, "yearDesc")
    asked = m.embyUrls.count() + m.plexUrls.count()
    fillSources("movie", sources, "yearDesc")
    tEqual([m.ahead.count(), asked], [0, 2], "both asked once, together")
    m.embyRows = [embyRow("1", "Arrival", 2016)]
    m.embySorted = {}
    page = serverPage("movie", "emby-8d3c:1", 0)
    tEqual([page.items[0].ratingKey, page.ended], ["emby-8d3c:1", true], "a whole small library")
    m.embyDown = "all"
    tEqual(serverPage("movie", "emby-8d3c:1", 0), invalid, "no answer")
    tEqual([serverRowsPath("emby-8d3c:1"), serverRowsPath("1")], ["cachefs:/media-emby-8d3c-1.json", "cachefs:/media-plex-1.json"], "each kept in its own file")
end sub

' A home with Plex alone or a playlist alone asks what it always has.
sub withoutEmbyTests()
    m.withEmby = false
    m.plexOrders = {title: [plexRow("1", "Title 0002", 2001, 7.0)]}
    for each withPlex in [true, false]
        openLetters("titleAsc", withPlex)
        pickLetter("T")
        tEqual(focusedTitle(), "Title 0001", "the letter opens")
        badge = "In Playlist"
        if withPlex then badge = "Plex + Playlist"
        tEqual(m.shownGrid[shownAt("Title 0002")].badge, badge, "named as before")
        tEqual(m.embyUrls.count(), 0, "nothing is asked of Emby")
    end for
end sub
