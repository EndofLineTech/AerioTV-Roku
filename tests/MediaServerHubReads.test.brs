' Reads the media server screens stop part way (components/MediaHub.brs): leaving a tab or the
' library while it loads must never leave an unfinished answer behind as the whole one.

sub main()
    homeTests()
    libraryTests()
    leaveTests()
    tDone("MediaServerHubReads")
end sub

' ---- The hub's own screens, stood in for ----

function hiddenTitles() as object
    return []
end function

function hiddenShown() as boolean
    return false
end function

function hiddenCards() as object
    return []
end function

function sortNow() as string
    return ""
end function

function categoryNow() as string
    return ""
end function

sub drawLibraryHeader()
end sub

sub focusHeader()
end sub

sub resetHub()
    tRegistryReset()
    tNodesReset()
    msStoreWrite({plexToken: "t", serverId: "s", serverUri: "http://plex.test:32400", serverToken: "st"})
    m.store = msStoreRead()
    m.top = {active: true, notice: "", config: {role: "adult", progress: []}}
    ' Not on screen while its rows are read, so nothing is drawn.
    m.view = "title"
    m.sub = "foryou"
    m.kind = "movie"
    m.query = ""
    m.listCard = invalid
    m.saved = []
    m.matchCache = {}
    m.tasks = {}
    m.generation = 0
    m.homeRows = {}
    m.homeAge = {}
    m.homeAsking = false
    m.quietHome = false
    m.libraries = {}
    m.shelfAge = {}
    m.plexIndex = {}
    m.providers = {}
    m.providerFor = {}
    m.wantContent = false
    m.wantLetter = invalid
    m.gridAt = 0
    m.gridFilling = false
    m.jumpNote = ""
    m.status = {text: ""}
    m.kinds = {active: false}
    m.subs = {active: false}
    m.categoryPicker = {visible: false}
    m.credit = {visible: false}
    m.creditText = {text: ""}
    m.rows = msNewNode("RowList")
    m.rows.content = invalid
    m.grid = msNewNode("MarkupGrid")
    m.grid.content = invalid
    m.grid.itemFocused = 0
    m.grid.hasFocus = function() as boolean
        return false
    end function
end sub

function asked(op as string) as integer
    count = 0
    for each task in tNodesOf("MediaServerTask")
        if task.request.op = op then count++
    end for
    return count
end function

' ---- For You ----

sub homeTests()
    resetHub()
    first = [{title: "Continue Watching", cards: [msCard({title: "Arrival", year: 2016, ratingKey: "7"})]}]
    showForYou()
    movies = m.tasks.home
    tEqual([movies.request.op, movies.request.kind, movies.control], ["home", "movie", "RUN"], "read")
    onTaskPartial(tEvent(movies, {rows: first, token: movies.request.token}))
    tEqual(m.homeRows.movie.count(), 1, "the first row is up while the rest is read")
    showForYou()
    tEqual(asked("home"), 1, "still being read: not asked twice")
    ' Over to TV Shows before it finished, and back.
    m.kind = "series"
    showForYou()
    shows = m.tasks.home
    tEqual([movies.cancelRequested, movies.observers.count()], [true, 0], "the unfinished read is stopped and no longer heard")
    onTaskResult(tEvent(movies, {op: "home", ok: true, rows: [], token: movies.request.token}))
    tEqual(m.homeRows.movie.count(), 1, "an answer already on its way empties nothing")
    tCheck(m.homeAge.movie = invalid and m.homeAge.series <> invalid, "and it does not count as read")
    onTaskResult(tEvent(shows, {op: "home", ok: true, rows: first, token: shows.request.token}))
    m.kind = "movie"
    showForYou()
    tEqual([m.tasks.home.request.kind, asked("home")], ["movie", 3], "so Movies is read again at once")
    ' A finished read stands for a minute.
    onTaskResult(tEvent(m.tasks.home, {op: "home", ok: true, rows: first, token: m.tasks.home.request.token}))
    m.kind = "series"
    showForYou()
    tEqual(asked("home"), 3, "TV Shows had finished: nothing to read again")
end sub

' ---- The library ----

sub libraryTests()
    resetHub()
    m.sub = "library"
    showLibrary()
    movies = m.tasks.list
    tEqual([movies.request.op, movies.request.kind, m.status.text], ["library", "movie", "Loading..."], "read")
    ' Left before it answered: nothing is kept, so it is read again rather than shown as empty.
    m.sub = "foryou"
    onTaskResult(tEvent(movies, {op: "library", ok: true, sources: [], token: movies.request.token}))
    tEqual(m.libraries.movie, invalid, "an answer for a page that was left is not kept")
    m.sub = "library"
    showLibrary()
    tEqual([asked("library"), m.status.text], [2, "Loading..."], "asked again, not empty")
    onTaskResult(tEvent(movies, {op: "library", ok: true, sources: [], token: movies.request.token}))
    tEqual([m.libraries.movie, m.status.text], [invalid, "Loading..."], "the replaced read's answer is not taken either")
    ' Left between the first answer and the first titles.
    source = {id: "1", offset: 60, page: 1, done: false, buffer: []}
    m.libraries.movie = {all: [], sort: "", partial: false, merge: {seen: {}, sources: [source]}, done: false}
    showLibrary()
    tEqual([asked("library"), m.status.text], [3, "Loading..."], "it reads on instead of saying there are no movies")
    ' Another tab's page still on its way is not put on this one's shelf.
    shelf = {sort: "", partial: false, all: [msCard({kind: "series", title: "Dark", year: 2017, ratingKey: "9"})], merge: {seen: {}, sources: []}, done: true}
    m.libraries.series = shelf
    m.shelfAge.series = CreateObject("roTimespan")
    late = m.tasks.list
    m.kind = "series"
    showLibrary()
    tEqual([late.cancelRequested, m.tasks.list], [true, invalid], "the movies being read are stopped")
    film = msCard({title: "Arrival", year: 2016, ratingKey: "7"})
    onTaskResult(tEvent(late, {op: "library", ok: true, sources: [{id: "1", offset: 60, page: 1, done: true, buffer: [film]}], token: late.request.token}))
    tEqual([m.libraries.series.all.count(), m.shownGrid.count()], [1, 1], "TV Shows holds only its own")
    ' A server that did not answer is not an empty library, and is asked again next time.
    resetHub()
    m.sub = "library"
    showLibrary()
    task = m.tasks.list
    onTaskResult(tEvent(task, {op: "library", ok: true, sources: [], sort: sortNow(), first: true, back: false, silent: [""], token: task.request.token}))
    tEqual([m.status.text, m.libraries.movie, m.shelfAge.movie], ["The media server did not answer. Open Library again to try once more.", invalid, invalid], "said, and not kept")
    showLibrary()
    tEqual(asked("library"), 2, "asked again")
    ' Every server answered and none has a title: that library is empty, and kept.
    task = m.tasks.list
    onTaskResult(tEvent(task, {op: "library", ok: true, sources: [], sort: sortNow(), first: true, back: false, token: task.request.token}))
    tEqual([m.status.text, m.libraries.movie.done], ["No Movies", true], "an empty library that answered")
    showLibrary()
    tEqual(asked("library"), 2, "not asked again")
end sub

' ---- Leaving altogether ----

sub leaveTests()
    resetHub()
    showForYou()
    task = m.tasks.home
    cancelTasks()
    tEqual([task.cancelRequested, task.observers.count(), m.tasks.count()], [true, 0, 0], "every read stops")
    onTaskResult(tEvent(task, {op: "home", ok: true, rows: [], token: task.request.token}))
    tEqual(m.homeRows.movie, invalid, "and none is kept")
    stopTask("home")
    tEqual(m.tasks.count(), 0, "nothing to stop")
end sub
