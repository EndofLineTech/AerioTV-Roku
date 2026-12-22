' A title that is only on a media server opens the same full title page as a playlist title: the hero
' with its play button, season pills and episode cards from the server, Watchlist and Start Over, marks
' that go to the server alone, and episodes that play from it. Android and Apple once sent such a title
' to a plain list of episodes; this pins that Roku has the one page for both.

sub main()
    showTests()
    seasonTests()
    markTests()
    playTests()
    movieTests()
    playlistTests()
    tDone("MediaHubServerTitle")
end sub

' ---- Seams the page reaches outside MediaHubTitle.brs ----

sub runTask(slot as string, request as object)
    m.asked = request
    m.askedSlot = slot
end sub

sub openPicker(mode as string, title as string, items as object, at as integer)
    m.picker = {mode: mode, title: title, items: items}
end sub

sub drawBadges(badges as object, rowId = "pageBadges" as string)
    m.badges = badges
end sub

function requestsOn() as boolean
    return false
end function

function onWatchlist(card as object) as boolean
    return false
end function

sub toggleWatchlist(card as object)
    m.watchlistToggled = card
end sub

sub cardNode(parent as object, card as object)
end sub

sub dismissReady(card as object)
end sub

sub play(ratingKey as string, start as integer)
    m.played = {ratingKey: ratingKey, start: start}
end sub

sub saveVodChange(item as object, patch as object, played = false as boolean)
    m.localSaved = {item: item, patch: patch}
end sub

function stub() as object
    return {visible: false, text: "", uri: "", translation: [0, 0], content: invalid, jumpToRowItem: invalid, setFocus: sub(on as boolean)
    end sub, hasFocus: function() as boolean
        return false
    end function, localBoundingRect: function() as object
        return {width: 100, height: 30}
    end function}
end function

' The page's nodes, as plain objects that keep what is set on them.
sub pageNodes()
    m.view = "title"
    for each id in ["titlePage", "titleBody", "heroArt", "heroPoster", "heroTitle", "heroMeta", "heroRating", "heroText", "titleNote", "seasonPills", "episodeRow", "castTitle", "castRow", "relatedTitle", "relatedRow", "titleCredit"]
        m[id] = stub()
    end for
    m.facts = stub()
    m.facts.children = []
    m.facts.getChildCount = function() as integer
        return 0
    end function
    m.buttons = {active: false, items: [], bottom: 80, focusIndex: 0}
    m.player = {visible: false}
    m.categoryPicker = {visible: false}
    m.top = {config: {progress: [], tmdbKey: "", scope: "a"}}
    m.titleStops = ["buttons"]
    m.stopAt = 0
    m.titleStack = []
    m.seasonNow = invalid
    m.seasonCard = invalid
    m.homeRows = {}
    m.asked = invalid
    m.played = invalid
    m.localSaved = invalid
    m.picker = invalid
end sub

function serverEpisode(season as integer, number as integer, views as integer, offset as integer) as object
    return {season: season, episode: number, title: "Episode " + number.toStr(), ratingKey: "s" + season.toStr() + "e" + number.toStr(), viewCount: views, viewOffset: offset, seenAt: 0, duration: 2700, still: "https://plex.test/still/" + season.toStr() + "/" + number.toStr(), airDate: ""}
end function

' A Plex show that is not in the playlist: season 1 watched, season 2 episode 1 part way.
function serverShow() as object
    card = msCard({kind: "series", title: "Server Show", year: 2021, ratingKey: "900", tmdbId: "", overview: "Only on Plex."})
    episodes = [serverEpisode(1, 1, 1, 0), serverEpisode(1, 2, 1, 0), serverEpisode(2, 1, 0, 600), serverEpisode(2, 2, 0, 0)]
    return {card: card, details: msEmptyDetails(), episodes: episodes, nextUp: episodes[2], seasons: [], related: []}
end function

sub openServerShow()
    pageNodes()
    m.card = serverShow().card
    onTitle(serverShow())
end sub

function buttonLabels() as object
    out = []
    for each item in m.buttons.items
        out.push(item.label)
    end for
    return out
end function

' ---- The hero and its buttons ----

sub showTests()
    openServerShow()
    tCheck(m.card.playlistId = "", "the show is only on Plex")
    tEqual(m.buttons.items[0], {id: "plex", label: "Resume S2 E1 from Plex · 35 min left", kind: "primary"}, "the hero's first button resumes the episode part way, from Plex")
    tEqual(buttonLabels(), ["Resume S2 E1 from Plex · 35 min left", "Watchlist", "More"], "Play, Watchlist and More, as on a playlist title's page")
    for each item in m.buttons.items
        tCheck(item.id <> "playlistEpisodes" and item.id <> "playlist", "no way off to a separate episode list")
    end for
    more = []
    for each item in moreItems()
        more.push(item.label)
    end for
    tEqual(more, ["Start Over", "Remove from Continue Watching"], "Start Over is under More")
    tEqual(m.heroText.text, "Only on Plex.", "the overview in the hero")
end sub

' ---- Season pills and episode cards ----

sub seasonTests()
    openServerShow()
    tEqual(m.seasonChoices, [{number: 1, label: "Season 1", state: "plex"}, {number: 2, label: "Season 2", state: "plex"}], "a pill for each of the server's seasons")
    tCheck(m.seasonPills.visible, "the season pills show")
    tEqual(m.seasonNow, 2, "opened on the season of the episode to resume")
    tCheck(m.episodeRow.visible, "the episode cards show")
    keys = []
    for each e in m.shownEpisodes
        keys.push(e.ratingKey)
    end for
    tEqual(keys, ["s2e1", "s2e2"], "the cards are that season's episodes, from the server")
    tEqual(m.shownEpisodes[0].still, "https://plex.test/still/2/1", "each card carries the server's still")
    tEqual(m.shownEpisodes[0].viewOffset, 600, "and its progress")
    tEqual(m.episodeAt, 0, "focus starts on the episode to resume")
    tEqual(m.titleStops, ["buttons", "seasonPills", "episodeRow"], "down from the hero reaches the pills, then the cards")
    ' Picking Season 1 shows its episodes.
    m.seasonPills.rowItemSelected = [0, 0]
    onSeasonPicked()
    tEqual(m.seasonNow, 1, "a pill changes the season")
    tEqual(m.shownEpisodes.count(), 2, "to its two episodes")
end sub

' ---- Watched marks go to the server, never to local progress ----

sub markTests()
    openServerShow()
    menu = msEpisodeMenu(m.shownEpisodes[0])
    tEqual(menu[0].label, "Mark as Watched", "an episode part way can be marked watched")
    onTitleMore(menu[0])
    tEqual([m.asked.op, m.asked.mark, m.asked.ratingKey], ["plexMark", "watched", "s2e1"], "the mark is asked of Plex")
    tCheck(m.localSaved = invalid, "and nothing is saved to the playlist's progress, so Dispatcharr Sync never sees it")
    onMarked({ok: true, mark: "watched"})
    tCheck(m.view = "title" and m.card.ratingKey = "900", "the page reads the show again for the new marks")
end sub

' ---- Episodes play from the server ----

sub playTests()
    openServerShow()
    m.buttons.selection = "plex"
    onButton()
    tEqual(m.played, {ratingKey: "s2e1", start: 600}, "the hero's button resumes the episode on Plex")
    m.played = invalid
    m.episodeRow.rowItemSelected = [0, 1]
    onEpisodePicked()
    tEqual(m.played, {ratingKey: "s2e2", start: 0}, "an episode card plays that episode on Plex")
    m.played = invalid
    onTitleMore({id: "restart"})
    tEqual(m.played, {ratingKey: "s2e1", start: 0}, "Start Over plays the episode from its beginning")
    m.buttons.selection = "watchlist"
    onButton()
    tEqual(m.watchlistToggled.ratingKey, "900", "Watchlist works on the show")
end sub

' ---- A movie only on the server ----

sub movieTests()
    pageNodes()
    card = msCard({kind: "movie", title: "Server Movie", year: 2020, ratingKey: "700"})
    m.card = card
    onTitle({card: card, details: msEmptyDetails(), episodes: [], movie: {ratingKey: "700", viewOffset: 0, duration: 6000, viewCount: 0, seenAt: 0}, seasons: [], related: []})
    tEqual(m.buttons.items[0], {id: "plex", label: "Play from Plex", kind: "primary"}, "the movie's page plays it from Plex")
    tEqual(buttonLabels(), ["Play from Plex", "Watchlist"], "with Watchlist beside it")
    tCheck(not m.seasonPills.visible and not m.episodeRow.visible, "and no seasons")
    m.buttons.selection = "plex"
    onButton()
    tEqual(m.played, {ratingKey: "700", start: 0}, "from Plex")
end sub

' ---- The playlist's own show, for comparison: the same page, one more button ----

sub playlistTests()
    pageNodes()
    title = serverShow()
    title.card.playlistId = "55"
    m.card = title.card
    onTitle(title)
    tEqual(buttonLabels(), ["Episodes in Playlist", "Resume S2 E1 from Plex · 35 min left", "Watchlist", "More"], "a show on both adds the playlist's button to the same page")
    tCheck(m.seasonPills.visible and m.episodeRow.visible, "with the same seasons and episodes")
end sub
