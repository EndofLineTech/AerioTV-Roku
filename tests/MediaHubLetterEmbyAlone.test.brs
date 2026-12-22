' The Library's letter rail with Emby as the only server: the real screen and server reads against the
' stand-in servers of tests/support/MediaHubScreen.brs.

sub main()
    m.plexOrders = {title: []}
    embyAloneTests()
    tDone("MediaHubLetterEmbyAlone")
end sub

' Reads on both ways until the whole library is in.
sub readWholeLibrary()
    while not m.libraries.movie.done
        m.gridFilling = false
        m.grid.itemFocused = 0
        if msMergeMore(m.libraries.movie.merge) then m.grid.itemFocused = m.shownGrid.count() - 1
        onGridFocused()
        if m.pending = invalid then stop
        pump()
    end while
end sub

' More titles than one read holds, and an entry in the middle the app cannot use.
sub embyAloneTests()
    m.withEmby = true
    m.playlistRows = []
    m.embyRows = [embyRow("x", "Aaa Clip", 2001)]
    m.embyRows[0].Type = "Video"
    letters = ["A", "M", "S", "T"]
    for i = 0 to 559
        m.embyRows.push(embyRow((i + 1).toStr(), letters[i \ 140] + "ape " + (1000 + i).toStr(), 2001))
    end for
    for each sort in ["titleAsc", "titleDesc"]
        openLibrary(sort)
        m.top.playlist = invalid
        showLibrary()
        pump()
        pickLetter("S")
        first = "Sape 1280"
        if sort = "titleDesc" then first = "Sape 1419"
        tEqual(focusedTitle(), first, "S in " + sort)
        pickLetter("Q")
        tEqual(focusedTitle(), first, "no Q: the next letter that has titles")
        readWholeLibrary()
        tEqual([m.shownGrid.count(), noTitleTwice()], [560, true], "every title once")
        tEqual(m.libCount.text, "560", "and the count is whole")
    end for
end sub
