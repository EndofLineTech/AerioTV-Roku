' The playlist's side of a title playing in the media server screens (components/MediaServerHubPlay.brs):
' its playlist copy is looked for once per playback, and the scene is told where the title is.

sub main()
    playTests()
    lateTests()
    clearTests()
    tDone("MediaServerHubPlay")
end sub

sub runTask(slot as string, request as object)
    m.asked.push({slot: slot, request: request})
end sub

sub resetHub(shares = true as boolean)
    entry = {key: "episode:b", kind: "episode", id: "7", seriesId: "601"}
    m.top = {active: true, serverPlayed: invalid, progressCleared: invalid, config: {scope: "alice", session: "s1", shares: shares, places: [entry], progress: [entry, {key: "movie:a", kind: "movie", id: "501"}]}}
    m.card = msCard({kind: "series", title: "Prairie Doctors", playlistId: "601"})
    m.copyFor = invalid
    m.plays = 1
    m.clearedProgress = invalid
    m.asked = []
end sub

function progressEvent(state as string, position as integer, play = 1 as integer) as object
    return {
        data: {play: play, item: {ratingKey: "2010201", plexType: "episode"}, state: state, position: position, duration: 2700}
        getData: function() as dynamic
            return m.data
        end function
    }
end function

sub playTests()
    resetHub()
    onServerProgress(progressEvent("playing", 10))
    onServerProgress(progressEvent("playing", 20))
    tEqual(m.asked, [{slot: "copy", request: {op: "playlistCopy", play: 1, item: {ratingKey: "2010201", plexType: "episode"}, playlistId: "601"}}], "the playlist's copy is looked for once")
    tEqual(m.top.serverPlayed, invalid, "nothing told before it is found")
    m.clearedProgress = {"episode:b": true}
    onPlaylistCopy({ok: true, play: 1, item: {key: "episode:b"}})
    tEqual(m.top.serverPlayed, {scope: "alice", session: "s1", item: {key: "episode:b"}, state: "playing", position: 20, duration: 2700}, "then where the title is by now")
    tEqual(m.clearedProgress.count(), 0, "and it may show in Continue Watching again")
    onServerProgress(progressEvent("stopped", 30))
    tEqual([m.top.serverPlayed.state, m.top.serverPlayed.position], ["stopped", 30], "and where it stopped")
    resetHub(false)
    onServerProgress(progressEvent("playing", 10))
    tEqual(m.asked.count(), 0, "not when Setup keeps the two apart")
    m.top.config = {}
    tEqual(playlistPlaces(), [], "and no places")
end sub

sub lateTests()
    ' Stopped before the copy was found: its last place is saved when it is.
    resetHub()
    onServerProgress(progressEvent("playing", 10))
    onServerProgress(progressEvent("stopped", 15))
    ' Another profile's screen since.
    m.top.config = {scope: "bob", session: "s2", shares: true}
    onPlaylistCopy({ok: true, play: 1, item: {key: "episode:b"}})
    tEqual([m.top.serverPlayed.state, m.top.serverPlayed.scope, m.top.serverPlayed.session], ["stopped", "alice", "s1"], "for the profile that watched it")
    resetHub()
    m.plays = 2
    onServerProgress(progressEvent("stopped", 10, 1))
    tEqual(m.asked.count(), 0, "the title before, stopping as this one starts")
    onServerProgress(progressEvent("playing", 10, 2))
    onPlaylistCopy({ok: true, play: 1, item: {key: "episode:b"}})
    onPlaylistCopy({ok: false, play: 2})
    tEqual(m.top.serverPlayed, invalid, "not another playback's answer, nor none")
    tellPlaylist()
    tEqual(m.top.serverPlayed, invalid, "nothing without a copy")
    resetHub()
    m.top.active = false
    onServerProgress(progressEvent("stopped", 10))
    tEqual(m.asked.count(), 0, "a closed screen looks for nothing")
end sub

sub clearTests()
    resetHub()
    clearPlaylistTitle(m.card)
    tEqual([m.top.progressCleared.key, m.clearedProgress["episode:b"]], ["episode:b", true], "a show's episode is taken off with it")
    resetHub()
    clearPlaylistTitle(msCard({kind: "movie", playlistId: "501"}))
    tEqual(m.top.progressCleared.key, "movie:a", "and a movie")
    resetHub(false)
    clearPlaylistTitle(m.card)
    clearPlaylistPlace("")
    tEqual(m.top.progressCleared, invalid, "not when the two are kept apart")
end sub
