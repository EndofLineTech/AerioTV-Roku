' A title page's options for a season and its episodes, on one server and on several: what the menus
' offer and what is asked when one is picked.

sub main()
    menuTests()
    pickTests()
    entryTests()
    tDone("MediaHubSeason")
end sub

sub runTask(slot as string, request as object)
    m.asked = request
end sub

sub openPicker(mode as string, title as string, items as object, at as integer)
    m.picker = {title: title, items: items}
end sub

function rowNode(focused as boolean) as object
    return {
        visible: true
        focused: focused
        rowItemFocused: [0, 0]
        hasFocus: function() as boolean
            return m.focused
        end function
    }
end function

function episode(number as integer, key as string, views as integer, seenAt = 0 as integer) as object
    return {season: 1, episode: number, title: "E" + number.toStr(), ratingKey: key, viewCount: views, viewOffset: 0, seenAt: seenAt, duration: 100}
end function

' Season 1 on Emby, Jellyfin and Plex: Emby is behind on episode 1 and Plex has no episode 2.
sub openShow()
    e = [episode(1, "emby-8d3c:1", 0), episode(2, "emby-8d3c:2", 0)]
    j = [episode(1, "jellyfin-7c1d:1", 1, 50), episode(2, "jellyfin-7c1d:2", 0)]
    p = [episode(1, "1", 1, 40)]
    m.view = "title"
    m.card = msCard({kind: "series", title: "Show"})
    m.title = {card: m.card, episodes: msEpisodesTogether(e, msEpisodesTogether(j, p))}
    m.titlePage = {}
    m.categoryPicker = {visible: false}
    m.buttons = {active: false}
    m.titleNote = {text: ""}
    m.shownEpisodes = m.title.episodes
    m.episodeRow = rowNode(true)
    m.seasonPills = rowNode(false)
    m.relatedRow = rowNode(false)
    m.asked = invalid
    m.picker = invalid
end sub

function labels() as object
    out = []
    for each item in m.picker.items
        out.push(item.label)
    end for
    return out
end function

sub menuTests()
    openShow()
    tCheck(titleKey("options"), "* on an episode")
    tEqual(labels(), ["Mark as Unwatched", "Play from Emby", "Play from Jellyfin", "Play from Plex"], "every server's copy")
    m.seasonPills.visible = false
    titleKey("options")
    tEqual(labels()[4], "Mark Season 1 as Watched", "with one season its mark is here too")
end sub

sub pickTests()
    openShow()
    m.seasonPills.visible = false
    titleKey("options")
    onTitleMore(m.picker.items[0])
    tEqual([m.asked.mark, m.asked.keys, m.asked.season], ["unwatched", ["emby-8d3c:1", "jellyfin-7c1d:1", "1"], invalid], "one episode, on all three")
    onTitleMore(m.picker.items[4])
    tEqual([m.asked.op, m.asked.mark, m.asked.keys], ["plexMark", "watched", ["emby-8d3c:1", "jellyfin-7c1d:1", "1", "emby-8d3c:2", "jellyfin-7c1d:2"]], "the season: every copy of the episodes not watched everywhere")
    ' Clearing a season is asked about first.
    for each e in m.title.episodes
        e.viewCount = 1
        e.marksDiffer = false
    end for
    m.asked = invalid
    onTitleMore(msSeasonMark(m.title.episodes, 1))
    tEqual([m.asked, m.picker.title, m.picker.items[0].label], [invalid, "Clear all Season 1 progress?", "Cancel"], "asked first")
    onTitleMore(m.picker.items[1])
    tEqual([m.asked.mark, m.asked.keys.count()], ["unwatched", 5], "then cleared, on all three")
    ' Plex alone keeps its one request for one episode.
    m.title.episodes = [episode(1, "1", 0)]
    m.shownEpisodes = m.title.episodes
    titleKey("options")
    onTitleMore(m.picker.items[0])
    tEqual([m.asked.ratingKey, type(m.asked["keys"]) = "roArray"], ["1", false], "as before the others")
end sub

sub entryTests()
    openShow()
    tEqual(msEpisodeEntry(m.title.episodes), 1, "entered after the one watched last, on whichever server that was")
end sub
