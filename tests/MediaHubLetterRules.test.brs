' The letter rail's rules and its reads of each source, one at a time, against the stand-in servers of
' tests/support/MediaHubScreen.brs.

sub main()
    m.playlistRows = []
    m.plexOrders = {title: []}
    nameRuleTests()
    choiceTests()
    gridRuleTests()
    playlistReadTests()
    manySmallLetterTests()
    unsortedTests()
    keptRowTests()
    xtreamTests()
    mergeTests()
    tDone("MediaHubLetterRules")
end sub

sub nameRuleTests()
    tEqual(msLetterPage(), 60, "a page")
    tEqual([msNameCode("Tom", false), msNameCode("tom", false), msNameCode("tom", true), msNameCode("'Tis", true), msNameCode("'Tis", false), msNameCode("", false)], [84, 116, 84, 0, 39, 0], "a name's place by its first character")
    tCheck(msNamesInOrder(["12 Men", "Alpha", "Zulu", "alpha"], false), "capitals before small letters is order of code")
    tCheck(not msNamesInOrder(["Mike", "mike", "Nina"], false), "a small letter between capitals is not")
    tCheck(msNamesInOrder(["Mike", "mike", "'Mid", "Nina"], true), "but it is the order people use")
    tCheck(not msNamesInOrder(["Nina", "Mike"], true), "and this is none")
    tEqual(msPageEnd(["Tom", "'Tis"], true), "Tom", "the last name that says something")
    tEqual(msPageEnd(["Tom", "'Tis"], false), "'Tis", "by code they all do")
    tEqual(msPageEnd([], false), "", "none")
    tEqual([msLetterEdge(84, false), msLetterEdge(84, true), msLetterEdge(0, true), msLetterEdge(0, false)], [84, 85, 65, 1], "where a letter starts either way")
    tEqual([msPastEdge(84, 84, false), msPastEdge(83, 84, false), msPastEdge(84, 85, true), msPastEdge(85, 85, true), msPastEdge(0, 84, false)], [true, false, true, false, false], "past the edge")
    last = -1.0
    for each name in ["12 Men", "Aa", "Az", "Ma", "The", "Zz"]
        guess = msNameGuess(name)
        tCheck(guess > last or name = "12 Men", "guesses run with the alphabet: " + name)
        tCheck(guess >= 0 and guess <= 1, "between start and end")
        last = guess
    end for
    tEqual(msNameGuess(""), 0.0, "no name")
    low = {page: 10, guess: 0.4}
    for looks = 0 to 5
        for each wanted in [0.0, 0.41, 0.59, 1.0]
            page = msNextLook(low, {page: 20, guess: 0.6}, wanted, looks)
            if page <= 10 or page >= 20 then tCheck(false, "a look outside what is left")
        end for
    end for
    tEqual(msNextLook(low, {page: 12, guess: 0.6}, 0.9, 0), 11, "the one page between")
    tEqual([msRailCode("tom"), msRailCode(" Tom"), msRailCode("12"), msRailCode("[x]"), msRailCode("Édith")], [84, 84, 0, 0, -1], "rail letters as codes")
    tEqual([msRailLetter(84), msRailLetter(0)], ["T", "#"], "and back")
    tEqual([capitalCode(84), capitalCode(39), capitalCode(100)], [84, 0, -1], "the playlist's own")
    tCheck(outOfPlace({code: 70}, {code: 80}, {code: 0}, false), "before what came first")
    tCheck(not outOfPlace({code: 70}, {code: 60}, {code: 80}, false), "in between")
    tCheck(outOfPlace({code: 90}, {code: 80}, {code: 0}, true), "the same Z to A")
end sub

sub choiceTests()
    tEqual(msLetterChoice(84, [84, 90], [83], false), {code: 84, again: false}, "one source has it")
    tEqual(msLetterChoice(81, [82, 90], [80], false), {code: 82, again: false}, "the next letter, already ahead")
    tEqual(msLetterChoice(81, [80], [82, 90], true), {code: 82, again: true}, "Z to A it starts further up")
    tEqual(msLetterChoice(90, [-1], [87, 65], false), {code: 87, again: true}, "none after: the one before")
    tEqual(msLetterChoice(0, [-1], [65], true), {code: 65, again: true}, "no # reads as A")
    tEqual(msLetterChoice(84, [], [], false).again, false, "an empty library")
    cards = [msCard({title: "Mike"}), msCard({title: "Tom"})]
    tEqual(msLetterSpot(cards, "T", true, true), 1, "started on screen")
    tEqual(msLetterSpot(cards, "M", true, true), -1, "M may start above")
    tEqual(msLetterSpot(cards, "M", false, true), 0, "unless this is the top")
    tEqual(msLetterSpot(cards, "Q", false, false), 1, "a whole library: the next letter")
    tEqual(msLetterSpot(cards, "Z", false, false), 1, "or the one before")
    tEqual(msLetterSpot(cards, "#", false, false), 0, "or the first")
    tEqual(msLetterSpot([], "Q", false, false), -1, "nothing shown")
end sub

sub gridRuleTests()
    cards = []
    for i = 0 to 19
        cards.push(msCard({title: i.toStr(), key: "k" + i.toStr()}))
    end for
    tEqual([msCardIndex(cards, "k9"), msCardIndex(cards, "no")], [9, -1], "a card by key")
    tEqual([msWindowSkip(cards, "k9", true), msWindowSkip(cards, "k14", true), msWindowSkip(cards, "k9", false), msWindowSkip(cards, "no", true)], [2, 0, 0, 0], "whole rows above")
    joined = msWindowCards([cards[1], cards[0]], [cards[2]])
    tEqual([joined[0].key, joined[1].key, joined[2].key], ["k0", "k1", "k2"], "the part above is turned round")
    tEqual([msOppositeSort("titleAsc"), msOppositeSort("titleDesc")], ["titleDesc", "titleAsc"], "the other way")
    m.grid = {itemFocused: 0}
    tCheck(not moreAbove(invalid) and not moreAbove({}), "nothing above a library read from its top")
    tEqual(landingKey({landing: "T", next: [], merge: {sources: []}}, []), "", "nothing to open on")
end sub

function newKnown() as object
    return {marks: {}, strays: invalid, stamps: {}, mixed: false}
end function

sub playlistReadTests()
    openLibrary("titleAsc")
    m.letterRows = true
    readyPlaylist()
    tEqual(m.maxResponseBytes, 4194304, "a limit on every page")
    page = namePage("movie", "titleDesc", 1)
    tEqual(page[0].title, "Witle 4000", "a page of Z to A")
    tEqual(cardNames(page, "titleDesc")[59], "Witle 4000", "names always A to Z")
    known = newKnown()
    tCheck(playlistStrays("movie", known), "the end of the list answers")
    tEqual([known.total, known.strays.count()], [88000, 0], "no small letters")
    m.jumpClock = invalid
    m.playlistUrls = []
    edge = playlistEdge("movie", "titleAsc", 84, known)
    tEqual([edge.failure, edge.cards[edge.at].title, edge.at], ["", "Title 0001", 0], "where T starts")
    tCheck(m.playlistUrls.count() <= 14, "found in " + m.playlistUrls.count().toStr() + " looks at 1,467 pages")
    m.playlistUrls = []
    playlistEdge("movie", "titleAsc", 85, known)
    tCheck(m.playlistUrls.count() <= 9, "the next letter in fewer: " + m.playlistUrls.count().toStr())
    spot = playlistSpot("movie", "titleAsc", 84, known)
    tEqual([spot.ahead, spot.behind, spot.next.page - spot.prev.page], [84, 83, 2], "its letters and the pages either side")
    m.playlistDown = true
    tEqual(playlistSpot("movie", "titleAsc", 70, known).failure, "Playlist did not answer", "no answer")
    tCheck(not playlistStrays("movie", newKnown()), "nor for the end of the list")
    source = {id: "playlist", window: true, page: 3, pages: 9, buffer: [], done: false}
    fillSources("movie", [source], "titleAsc")
    tCheck(source.done and source.partial, "a page that fails ends that way")
    missed = []
    readers = letterReaders("movie", newKnown(), missed)
    tEqual([readers.count(), missed], [0, ["Playlist did not answer"]], "named")
    m.playlistDown = false
    m.playlistRows = []
    m.letterRows = invalid
    m.sorted = {}
    result = opLetter({kind: "movie", sort: "titleAsc", letter: "T"})
    tCheck(result.ok and result.next.count() = 2, "an empty playlist is not a failure")
    tEqual(withoutStrays([msCard({playlistId: "1"}), msCard({playlistId: "2"})], {"1": true}).count(), 1, "a small-letter name is listed once")
end sub

' More accented names after the small letters than a look at the end of the list finds.
sub manySmallLetterTests()
    openLibrary("titleAsc")
    m.playlistRows = []
    for i = 1 to 100
        m.playlistRows.push(playlistRow(i, "Tape " + (100 + i).toStr(), 2001, ""))
    end for
    m.playlistRows.push(playlistRow(200, "tiny", 2001, ""))
    for i = 1 to 300
        m.playlistRows.push(playlistRow(300 + i, "Édith " + (100 + i).toStr(), 2001, ""))
    end for
    m.sorted = {}
    known = newKnown()
    playlistStrays("movie", known)
    tEqual([known.strays.count(), known.mixed], [1, false], "the small letters are looked for")
    ' A server that sorts as people do.
    m.playlistRows = [playlistRow(1, "Mike", 2001, ""), playlistRow(2, "mild", 2001, ""), playlistRow(3, "Nina", 2001, "")]
    m.sorted = {}
    known = newKnown()
    tCheck(playlistStrays("movie", known) and known.mixed, "told apart by its last page")
    known = newKnown()
    known.total = 3
    edge = mixedEdge("movie", "titleAsc", 78, known)
    tEqual([edge.cards[edge.at].title, known.mixed], ["Nina", true], "and read its way")
end sub

' A server that does not sort by name is said so, not guessed at.
sub unsortedTests()
    openLibrary("titleAsc")
    m.playlistRows = []
    for i = 0 to 599
        m.playlistRows.push(playlistRow(i + 1, chr(65 + (i * 7 + i \ 60) mod 26) + " " + i.toStr(), 2001, ""))
    end for
    m.sorted = {}
    result = opLetter({kind: "movie", sort: "titleAsc", letter: "M"})
    tEqual([result.ok, result.missed], [false, ["Playlist is not in name order"]], "no letter to go to")
end sub

sub keptRowTests()
    openLibrary("titleAsc", true)
    m.plexOrders = {title: []}
    for i = 1 to 620
        m.plexOrders.title.push(plexRow("p" + i.toStr(), "Film " + (1000 - i).toStr(), 2001, 7.0))
    end for
    known = newKnown()
    m.plexUrls = []
    tCheck(serverRowsReady("movie", "1", known), "Plex's titles read whole")
    tEqual(m.plexUrls.count(), 2, "in pages of 500")
    kept = serverKept("1")
    tEqual([kept.rows.count(), kept.whole, kept.rows[0][0]], [620, true, "Film 380"], "in the app's order")
    tCheck(instr(1, m.files[serverRowsPath("1")], "http://plex.test") = 0, "no server address or token is kept with them")
    m.serverKept = invalid
    serverRowsReady("movie", "1", known)
    tEqual(m.plexUrls.count(), 2, "read again from this Roku")
    serverRowsReady("movie", "1", newKnown())
    tEqual(m.plexUrls.count(), 4, "but not for another screen")
    tEqual(windowRows("movie", "1", "old"), invalid, "nor for a list since replaced")
    card = serverRowCard(kept.rows[0])
    tEqual([card.title, card.badge, card.ratingKey], ["Film 380", "On Plex", "p620"], "a card like any other")
    source = {id: "1", window: true, back: true, offset: 70, buffer: [], done: false}
    windowBatch("movie", source, "titleAsc")
    tEqual([source.buffer.count(), source.buffer[0].title, source.offset], [60, "Film 449", 10], "read upwards")
    source.buffer = []
    windowBatch("movie", source, "titleAsc")
    tEqual([source.buffer.count(), source.done], [10, true], "to the top")
    source = {id: "1", window: true, stamp: "old", offset: 0, buffer: [], done: false}
    windowBatch("movie", source, "titleAsc")
    tCheck(source.done and source.partial, "a replaced list ends there")
    spot = letterSpot("movie", {id: "1"}, "titleAsc", 70, known)
    tEqual([spot.next.offset, spot.ahead, spot.behind], [0, 70, -1], "where F starts")
end sub

sub xtreamTests()
    openLibrary("titleAsc")
    m.top.playlist = {xtream: true, baseUrl: "http://x.test", username: "u", password: "p", scope: "s"}
    rows = []
    for each name in ["12 men", "alpha", "tango", "tiny", "zulu"]
        rows.push([name, name, 2001, name, "", "", 0])
    end for
    m.xtreamRows = {movie: rows}
    tEqual(windowTitle("playlist", rows[1]), "alpha", "its name")
    for each pick in [["T", "tango", "alpha"], ["Q", "tango", "alpha"], ["Z", "zulu", "tiny"]]
        result = opLetter({kind: "movie", sort: "titleAsc", letter: pick[0]})
        fillSources("movie", result.prev, "titleAsc")
        tEqual([result.ok, result.next[0].buffer[0].title, result.prev[0].buffer[0].title], [true, pick[1], pick[2]], "Xtream opens at " + pick[0])
    end for
    result = opLetter({kind: "movie", sort: "titleDesc", letter: "T"})
    fillSources("movie", result.prev, "titleDesc")
    tEqual([result.next[0].buffer[0].title, result.prev[0].buffer[0].title], ["tiny", "zulu"], "and in Z to A")
end sub

sub mergeTests()
    ' In the app's own order small letters need no holding back, and a copy on the other side is one title.
    seen = {}
    below = []
    above = []
    down = {seen: seen, sort: "titleDesc", folded: true, sources: [{done: true, buffer: [msCard({title: "tiny", playlistId: "1"}), msCard({title: "Tango", playlistId: "2"})]}, {done: true, buffer: [msCard({title: "Tim", ratingKey: "3"})]}]}
    msMergeStep(down, below)
    tEqual([below[0].title, below[1].title, below[2].title], ["tiny", "Tim", "Tango"], "Z to A without regard to case")
    up = {seen: seen, sort: "titleAsc", folded: true, sources: [{done: true, buffer: [msCard({title: "Tim", playlistId: "9"})]}]}
    tEqual([msMergeStep(up, above), below[1].badge], [0, "Plex + Playlist"], "the copy joins the title already listed")
end sub
