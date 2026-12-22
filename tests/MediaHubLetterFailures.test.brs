' A letter jump when a source does not answer, or answers with what the app cannot use: the real screen
' and server reads against the stand-in servers of tests/support/MediaHubScreen.brs.

sub main()
    m.playlistRows = []
    m.plexOrders = {title: []}
    letterFailureTests()
    plexMissingTests()
    tDone("MediaHubLetterFailures")
end sub

sub letterFailureTests()
    openLetters("titleAsc")
    before = m.shownGrid.count()
    m.playlistDown = true
    pickLetter("T")
    tEqual([m.shownGrid.count(), m.shownGrid[0].title, m.grid.jumpToItem], [before, "Aitle 0001", -1], "the grid stays where it was")
    tEqual(m.libCount.text, "60+   ·   Could not reach T: Playlist did not answer", "and the screen says why")
    tCheck(m.wantLetter = invalid and m.status.text = "", "it is not left looking")
    ' One source of two missing.
    m.plexOrders = {title: [plexRow("p1", "Tango", 2001, 7.0)]}
    openLetters("titleAsc", true)
    m.plexDown = true
    pickLetter("T")
    tEqual(focusedTitle(), "Title 0001", "the other source still opens at the letter")
    tCheck(instr(1, m.libCount.text, "Plex did not answer") > 0, "and Plex is named")
    ' A page that fails on the way up ends there, said by the count.
    openLetters("titleAsc")
    pickLetter("T")
    m.playlistDown = true
    scrollOnce(true)
    tCheck(not moreAbove(m.libraries.movie) and m.libraries.movie.partial, "a failed page is not called the top")
end sub

' Plex's titles may not go missing from a jump unsaid.
sub plexMissingTests()
    m.plexOrders = {title: [plexRow("p1", "Tango", 2001, 7.0)]}
    ' Not even when its list of libraries does not come.
    openLetters("titleAsc", true)
    m.plexListDown = true
    pickLetter("T")
    tCheck(instr(1, m.libCount.text, "Plex did not answer") > 0, "no list of libraries is said too")
    ' An entry the app cannot use, in a full page, is not the end of Plex's list.
    m.plexOrders = {title: [{ratingKey: "x", type: "clip"}]}
    for i = 1 to 520
        m.plexOrders.title.push(plexRow("p" + i.toStr(), "Aitle Plex " + (1000 + i).toStr(), 2001, 7.0))
    end for
    m.plexOrders.title.push(plexRow("p999", "Zulu", 2001, 7.0))
    openLetters("titleAsc", true)
    pickLetter("Z")
    tEqual(focusedTitle(), "Zulu", "the page after it is read as well")
end sub
