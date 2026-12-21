' The Library's letter rail with two sources, names out of place and hidden titles: the real screen and
' server reads against the stand-in servers of tests/support/MediaHubScreen.brs.

sub main()
    m.playlistRows = []
    m.plexOrders = {title: []}
    twoSourceLetterTests()
    namesOutOfPlaceTests()
    hiddenLetterTests()
    tDone("MediaHubLetterSources")
end sub

' Plex files its titles by its own rules, so its order is not relied on.
sub twoSourceLetterTests()
    m.plexOrders = {title: []}
    for each title in ["Alpha", "The Matrix", "Sitle 4000 Extra", "Title 0002", "Title 0003 Extra", "Zulu"]
        m.plexOrders.title.push(plexRow("p" + m.plexOrders.title.count().toStr(), title, 2001, 7.0))
    end for
    for each sort in ["titleAsc", "titleDesc"]
        openLetters(sort, true)
        pickLetter("T")
        if sort = "titleDesc" then tEqual(focusedTitle(), "Title 4000", "the last T of both")
        scrollOnce(true)
        keys = {}
        for each card in m.shownGrid
            if keys[card.key] <> invalid then tCheck(false, "a title twice: " + card.title)
            keys[card.key] = true
        end for
        first = shownAt("Title 0002")
        if sort = "titleDesc" then first = -1
        if sort = "titleAsc"
            tEqual(m.shownGrid[first].badge, "Plex + Playlist", "one title for both copies")
            tEqual(m.shownGrid[first + 2].title, "Title 0003 Extra", "Plex's own title in its place after")
            at = shownAt("Title 0001")
            tEqual([m.shownGrid[at - 2].title, m.shownGrid[at - 1].title], ["Sitle 4000 Extra", "The Matrix"], "T starts with the title Plex files under M")
        else
            tEqual(m.shownGrid[shownAt("Title 4000") - 1].title, "Uitle 0001", "Z to A meets the letter above")
        end if
        pickLetter("Z")
        tEqual(focusedTitle(), "Zulu", "a letter only Plex has")
        pickLetter("A")
        tEqual(focusedTitle().split(" ")[0] <> "", true, "and back")
        asked = m.plexUrls.count()
        pickLetter("K")
        tEqual(m.plexUrls.count(), asked, "Plex is read once")
    end for
end sub

' Small letters come after Z in one server's order and among the capitals in another's.
sub namesOutOfPlaceTests()
    kept = m.playlistRows
    names = ["12 Men", "9 Lives"]
    for each letter in ["A", "M", "T", "Z"]
        for i = 1 to 70
            names.push(letter + "ape " + (100 + i).toStr())
        end for
    end for
    plain = []
    plain.append(names)
    plain.append(["mad", "tiny", "zed", "Édith"])
    folded = []
    for each name in names
        folded.push(name)
        if name = "Mape 101" then folded.push("mape 101b")
        if name = "Tape 159" then folded.push("'Tape 159b")
        if name = "Tape 160" then folded.push("tape 160b")
    end for
    for each order in [plain, folded]
        m.playlistRows = []
        for i = 0 to order.count() - 1
            m.playlistRows.push(playlistRow(i + 1, order[i], 2001, ""))
        end for
        for each sort in ["titleAsc", "titleDesc"]
            openLibrary(sort)
            pump()
            for each letter in ["Z", "T", "M"]
                pickLetter(letter)
                tEqual(ucase(left(focusedTitle(), 1)), letter, letter + " in " + sort)
            end for
            while not m.libraries.movie.done
                m.gridFilling = false
                m.grid.itemFocused = 0
                if msMergeMore(m.libraries.movie.merge) then m.grid.itemFocused = m.shownGrid.count() - 1
                onGridFocused()
                if m.pending = invalid then stop
                pump()
            end while
            tEqual(m.shownGrid.count(), order.count(), "every title once from M outwards")
            if order.count() = plain.count() and sort = "titleAsc" then tEqual(shownAt("tiny"), shownAt("Zape 101") - 1, "a small letter in its place")
            tEqual(m.libCount.text, order.count().toStr(), "and the count is whole")
        end for
    end for
    m.playlistRows = kept
end sub

sub hiddenLetterTests()
    openLetters("titleAsc")
    hidden = []
    for i = 1 to 3
        id = (18 * 4000 + i).toStr()
        hidden.push({key: "playlist:" + id, kind: "movie", title: "Title 000" + i.toStr(), year: 2001, tmdbId: "", ratingKey: "", playlistId: id, poster: ""})
    end for
    m.store = msStoreWrite({hiddenTitles: {movie: hidden}})
    pickLetter("T")
    tEqual(focusedTitle(), "Title 0004", "the first T that is not hidden")
    scrollOnce(true)
    tEqual(shownAt("Title 0001"), -1, "hidden titles stay out")
end sub
