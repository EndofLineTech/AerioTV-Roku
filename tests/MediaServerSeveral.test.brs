' A title on Plex, on Emby and on the playlist at once: its keys, what the badges and messages call
' "the media server", and the rows a server that does not answer keeps. With Plex alone every word
' and every key is what it was before there was a second server.

sub main()
    keyTests()
    nameTests()
    plexAloneTests()
    copyTests()
    keepRowsTests()
    tDone("MediaServerSeveral")
end sub

function plexSetup() as object
    return {plexToken: "fake-account-token", serverId: "srv-1", serverName: "Basement", serverUri: "http://plex.test:32400", serverToken: "fake-server-token"}
end function

function embySetup() as object
    return {emby: {id: "8d3c", name: "Home Emby", address: "http://emby.test:8096", token: "fake-emby-token", userId: "user-1", userName: "alex"}}
end function

function both() as object
    store = plexSetup()
    store.append(embySetup())
    return store
end function

sub useStore(changes as object)
    tRegistryReset()
    msStoreWrite(changes)
end sub

sub keyTests()
    tag = msServerTag("Emby", "8d3c")
    tEqual(tag, "emby-8d3c", "an Emby server's tag")
    tEqual(msServerKey(tag, "101"), "emby-8d3c:101", "a title's key names its server")
    tEqual(msServerKey("", "101"), "101", "a Plex key stays bare")
    tEqual(msServerKey(tag, ""), "", "no key")
    tEqual(msKeyTag("emby-8d3c:101"), tag, "the server from a key")
    tEqual(msKeyTag("101"), "", "Plex has no tag")
    tEqual(msKeyTag("emby-8d3c"), "", "a tag is not a key")
    tEqual(msKeyId("emby-8d3c:101"), "101", "the server's own id")
    tEqual(msKeyId("101"), "101", "Plex's is the key itself")
    tCheck(msIsTaggedKey("emby-8d3c:101") and not msIsTaggedKey("101") and not msIsTaggedKey(invalid), "whose key it is")
    tEqual([msKeyLabel("emby-8d3c:101"), msKeyLabel("101")], ["Emby", "Plex"], "the server's name")
    card = msCard({title: "Arrival", ratingKey: "7", embyKey: "emby-8d3c:101"})
    tEqual(msCardKeys(card), ["emby-8d3c:101", "7"], "every copy, by server name")
    tEqual(card.key, "plex:7", "a title Plex has keeps its key")
    tEqual(msCard({title: "Arrival", embyKey: "emby-8d3c:101"}).key, "emby-8d3c:101", "one only Emby has goes by Emby's")
    tEqual(msCard({title: "Arrival", tmdbId: "329865", embyKey: "emby-8d3c:101"}).key, "movie:329865", "a TMDB id still comes first")
    tCheck(msHasCopy(card) and not msHasCopy(msCard({playlistId: "1"})), "a copy is known")
    tCheck(msOnServer(msCard({status: 4})) and not msOnServer(msCard({status: 3})), "or the request server says so")
end sub

sub nameTests()
    tRegistryReset()
    m.msNames = invalid
    tEqual(msServerName(), "Plex", "Plex before anything is read")
    tEqual(msNamesFor(msStoreRead()).name, "Plex", "and with nothing set up")
    useStore(embySetup())
    tCheck(msHasAccount(msStoreRead(), "Emby") and msHasServer(msStoreRead()) and msConfigured(), "Emby alone is a media server")
    tEqual(msServerName(), "Emby", "Emby alone")
    card = msCard({title: "Arrival", tmdbId: "329865", embyKey: "emby-8d3c:101"})
    tEqual(msBadge(card), "On Emby", "one server names itself")
    card.playlistId = "5"
    tEqual(msBadge(card), "Emby + Playlist", "with the playlist")
    tEqual(msPageBadges(card), ["Emby + Playlist"], "the same on its page")
    tEqual(msPageBadges(msCard({tmdbId: "1"})), ["Not on Emby yet"], "not there yet")
    useStore(both())
    tEqual(msServerName(), "Media Server", "both")
    card = msCard({title: "Arrival", tmdbId: "329865", embyKey: "emby-8d3c:101"})
    tEqual(msBadge(card), "On Media Server", "several servers share one name")
    card.playlistId = "5"
    tEqual(msBadge(card), "Media Server + Playlist", "never both servers")
    tEqual(msBadge(msCard({status: 4})), "Partly on Media Server", "in part")
    for each text in ["On Emby", "Emby + Playlist", "On Media Server", "Media Server + Playlist"]
        tEqual(msBadgeKind(text), "available", "colored as available: " + text)
    end for
    ' Requests: plain until the request server says where it adds titles.
    asked = msCard({kind: "movie", title: "A", tmdbId: "1", playlistId: "5"})
    tEqual(msRequestLabel(asked, []), "Request", "several servers, no server named")
    store = both()
    store.seerrUrl = "http://seerr.test:5055"
    store.seerrCookie = "connect.sid=s"
    useStore(store)
    tEqual(msSeerrKind(msStoreRead()), "Plex", "a request server signed in with Plex")
    tEqual(msRequestLabel(asked, []), "Get on Plex", "named after its server")
    store.seerrKind = "Emby"
    useStore(store)
    tEqual(msRequestsName(), "Emby", "signed in with Emby")
    tEqual(msRequestLabel(asked, []), "Get on Emby", "so requests go there")
    tEqual(msStatusCard(msCard({status: 2})).title, "Requested for Emby", "the status card")
    tEqual(msStatusCard(msCard({status: 5})).note, "It shows up here once Emby has read it in", "its note")
    tEqual(msStatusLine(msCard({status: 3, downloading: true, percent: 31})), "Downloading to Emby 31%", "the status line")
    tEqual(msRequestNote(2, msCard({status: 5})), "Not in Emby yet", "My Requests")
    tEqual(msRequestNote(2, msCard({status: 5, embyKey: "emby-8d3c:1"})), "Ready", "there once Emby has it")
    tEqual(msRequestLabel(msCard({tmdbId: "1", embyKey: "emby-8d3c:1"}), []), "", "nothing to request that a server has")
    msNamesUse({serverUri: "", serverToken: "", seerrUrl: "", seerrCookie: ""})
    tEqual(msNames(), {name: "Plex", several: false, requests: "Plex", requestsNamed: false}, "signed out again")
end sub

' Everything a Plex home sees and keeps, unchanged.
sub plexAloneTests()
    useStore(plexSetup())
    tEqual(msServerName(), "Plex", "Plex alone")
    tEqual(msAccount(msStoreRead(), "Emby"), {}, "no Emby setup")
    card = msCard({title: "Dune", year: 2021, tmdbId: "438631", ratingKey: "7"})
    tEqual(msBadge(card), "On Plex", "the badge")
    tCheck(not msWatchEntry(card).doesExist("embyKey"), "the kept watchlist gains nothing")
    tCheck(not msHiddenEntry(card).doesExist("embyKey"), "nor do hidden titles")
    tCheck(not msStoreRead().doesExist("emby"), "nor the sign-ins")
    rows = [{title: "Continue Watching", cards: []}]
    tEqual(msKeepSilentRows([{title: "Continue Watching", cards: [card]}], rows, []), rows, "rows are replaced whole, as before")
    msStoreWrite({emby: embySetup().emby})
    msStoreWrite({emby: invalid})
    tCheck(not msStoreRead().doesExist("emby"), "signing out of Emby leaves nothing behind")
end sub

sub copyTests()
    useStore(both())
    emby = msCard({title: "Dune", year: 2021, tmdbId: "438631", embyKey: "emby-8d3c:9"})
    tEqual(msWatchEntry(emby).embyKey, "emby-8d3c:9", "the watchlist keeps the Emby copy")
    tEqual(msHiddenEntry(emby).embyKey, "emby-8d3c:9", "and so do hidden titles")
    plex = msCard({title: "Dune", year: 2021, tmdbId: "438631", ratingKey: "7"})
    merge = {seen: {}, sources: [{buffer: [plex], done: true}, {buffer: [emby], done: true}]}
    all = []
    tEqual(msMergeStep(merge, all), 1, "one Dune in the library")
    tEqual(msCardKeys(all[0]), ["emby-8d3c:9", "7"], "on both servers")
    ' The first server by name names and pictures it, whichever was listed first.
    named = msCard({title: "Dune", year: 2021, ratingKey: "7", poster: "plex.jpg"})
    msTakeServerKeys(named, msCard({title: "Dune: Part One", year: 2021, embyKey: "emby-8d3c:9", poster: "emby.jpg"}))
    tEqual([named.title, named.poster, named.key], ["Dune: Part One", "emby.jpg", "plex:7"], "Emby's, under the key it has on a Plex home")
    named = msCard({title: "Dune", year: 2021, embyKey: "emby-8d3c:9", poster: "emby.jpg"})
    msTakeServerKeys(named, msCard({title: "Dune", year: 2021, ratingKey: "7", poster: "plex.jpg"}))
    tEqual([named.poster, named.key], ["emby.jpg", "plex:7"], "either way round")
    msTakeServerKeys(all[0], {embyKey: "emby-8d3c:10"})
    tEqual(all[0].embyKey, "emby-8d3c:9", "the first copy found stays")
    ' A server's index marks its own field and leaves the other server's alone.
    cards = [msCard({title: "Dune", year: 2021, tmdbId: "438631", ratingKey: "7"})]
    index = msPlexIndex([{title: "Dune", year: 2021, tmdbId: "438631", ratingKey: "emby-8d3c:9"}])
    tEqual(msPlexLink(cards, index, "embyKey"), 1, "linked to Emby")
    tEqual([cards[0].ratingKey, cards[0].embyKey], ["7", "emby-8d3c:9"], "beside Plex")
    tEqual(msPlexLink(cards, index, "embyKey"), 0, "once")
    tCheck(msRowsNeedPlexMatch([{cards: [msCard({title: "Heat", year: 1995, ratingKey: "8"})]}], "embyKey"), "a Plex title may still be on Emby")
    tCheck(not msRowsNeedPlexMatch([{cards: [plex]}]), "and needs no look at Plex")
end sub

sub keepRowsTests()
    useStore(both())
    onEmby = msCard({title: "Arrival", year: 2016, tmdbId: "329865", embyKey: "emby-8d3c:101"})
    onBoth = msCard({title: "Dune", year: 2021, tmdbId: "438631", ratingKey: "7", embyKey: "emby-8d3c:9"})
    onPlex = msCard({title: "Heat", year: 1995, tmdbId: "949", ratingKey: "8"})
    inPlaylist = msCard({title: "Up", year: 2009, playlistId: "3", embyKey: "emby-8d3c:4"})
    before = [{title: "Continue Watching", cards: [onEmby, onBoth, inPlaylist]}, {title: "Trending Movies", cards: [onEmby]}, {title: "New in Your Library", cards: [onEmby]}, {title: "Watchlist", cards: [onPlex]}]
    duneNow = msCard({title: "Dune", year: 2021, tmdbId: "438631", ratingKey: "7"})
    now = [{title: "Continue Watching", cards: [duneNow]}, {title: "Trending Movies", cards: [msCard({title: "New", tmdbId: "5"})]}, {title: "Watchlist", cards: [onPlex]}]
    kept = msKeepSilentRows(before, now, ["emby-8d3c"])
    titles = []
    for each row in kept
        titles.push(row.title)
    end for
    tEqual(titles, ["Continue Watching", "Trending Movies", "New in Your Library", "Watchlist"], "a lost row goes back to its place")
    tEqual(kept[0].cards.count(), 2, "the Emby title stays; the playlist's own left by itself does not")
    tEqual(kept[0].cards[0].embyKey, "emby-8d3c:9", "a title on both keeps its Emby copy")
    tEqual(kept[0].cards[1].title, "Arrival", "the title only Emby has")
    tEqual(kept[1].cards.count(), 1, "request server rows are not the media server's")
    tEqual(msKeepSilentRows(before, now, []).count(), 3, "every server answered: nothing is kept back")
    tEqual(msKeepSilentRows(invalid, now, ["emby-8d3c"]).count(), 3, "nothing shown before")
    quiet = {}
    quiet["temby-8d3c"] = true
    tCheck(msOnlySilent(onEmby, quiet) and not msOnlySilent(onBoth, quiet) and not msOnlySilent(inPlaylist, quiet), "only on the silent server")
    tCheck(msServerRow("Watchlist") and not msServerRow("My Requests"), "the servers' own rows")
    tEqual(msSameCard([onPlex, onBoth], duneNow).title, "Dune", "the same title")
    tEqual(msSameCard([onPlex], duneNow), invalid, "or none")
    card = msCard({title: "Heat", year: 1995})
    msTakeSilentKeys(card, onPlex, {t: true})
    tEqual([card.ratingKey, card.badge], ["8", "On Media Server"], "a silent Plex keeps its copies too")
end sub
