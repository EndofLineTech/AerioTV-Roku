' The Library's letter rail over a library far too big to load: the real screen and server reads against
' the stand-in servers of tests/support/MediaHubScreen.brs.

sub main()
    m.playlistRows = []
    m.plexOrders = {title: []}
    farLetterTests()
    emptyLetterTests()
    descendingLetterTests()
    tDone("MediaHubLetters")
end sub

sub farLetterTests()
    openLetters("titleAsc")
    asked = m.playlistUrls.count()
    pickLetter("T")
    tEqual(focusedTitle(), "Title 0001", "the first T, 72,000 titles in")
    tCheck(m.wantLetter = invalid and m.status.text = "", "and done looking")
    tCheck(m.playlistUrls.count() - asked <= 16, "in a few small reads: " + (m.playlistUrls.count() - asked).toStr())
    tCheck(m.shownGrid.count() < 300, "with little of the library held")
    tEqual(m.grid.itemFocused mod 7, 0, "at the start of a row")
    tCheck(right(m.libCount.text, 1) = "+", "the count says there is more")
    scrollOnce(true)
    scrollOnce(true)
    tCheck(instr(1, m.shownGrid[0].title, "Sitle 3") = 1, "scrolling up reads the titles before it")
    scrollOnce(false)
    checkUnbroken("none missing or twice where pages meet")
    tCheck(m.shownGrid.count() > 200, "on both sides")
    ' A letter already read moves there without asking; the next far one needs fewer looks.
    asked = m.playlistUrls.count()
    pickLetter("T")
    tEqual([focusedTitle(), m.playlistUrls.count()], ["Title 0001", asked], "back to T at once")
    pickLetter("S")
    tEqual(focusedTitle(), "Sitle 0001", "S starts far above what is read")
    pickLetter("#")
    tEqual(m.shownGrid[0].title, "Aitle 0001", "# is the top of the library")
    tCheck(not moreAbove(m.libraries.movie), "with nothing above it")
    pickLetter("A")
    tEqual(m.grid.jumpToItem, 0, "A is there")
    ' The up key stays in the grid while there is more above.
    pickLetter("M")
    no = m.grid.hasFocus
    m.grid.hasFocus = function() as boolean
        return true
    end function
    m.genres.hasFocus = no
    m.tasks = {}
    tCheck(libraryKey("up") and m.pending <> invalid and m.pending.request.back = true, "up reads on instead of leaving")
    m.pending = invalid
    m.grid.itemFocused = 0
    m.gridFilling = true
    onGridFocused()
    tCheck(m.pending = invalid, "a grid being filled again is not the viewer at the top")
    ' Drawn again, as after a title page, the place stays.
    m.grid.itemFocused = 21
    title = focusedTitle()
    showLibrary()
    m.grid.itemFocused = m.grid.jumpToItem
    tEqual([focusedTitle(), m.pending = invalid], [title, true], "the same place on coming back")
end sub

sub emptyLetterTests()
    openLetters("titleAsc")
    pickLetter("Q")
    tEqual(focusedTitle(), "Ritle 0001", "no Q: the next letter that has titles, as on Android")
    pickLetter("Z")
    tEqual(focusedTitle(), "Witle 0001", "none after Z: the one before")
    scrollOnce(false)
    checkUnbroken("with W in order")
end sub

sub descendingLetterTests()
    openLetters("titleDesc")
    pickLetter("D")
    tEqual(focusedTitle(), "Ditle 4000", "Z to A opens on the last D")
    scrollOnce(true)
    scrollOnce(false)
    checkUnbroken("unbroken in Z to A", true)
    pickLetter("Q")
    tEqual(focusedTitle(), "Ritle 4000", "no Q: still R")
    pickLetter("Z")
    tEqual(focusedTitle(), "Witle 4000", "none after Z: W")
    pickLetter("#")
    tEqual(focusedTitle(), "Aitle 4000", "no #: A")
end sub
