' The playlist's side of a title the media server screens play: its saved place on this Roku follows
' the server's copy, so the title resumes at one place wherever it is played next.

' Where the playlist's titles are, as openMediaHub gives them. None when Setup keeps the two apart.
function playlistPlaces() as object
    if m.top.config = invalid then return []
    return msArray(m.top.config.places)
end function

' The player says where it is every ten seconds, when paused and when it stops. The first one looks for
' the playlist's copy, so playing never waits for that.
sub onServerProgress(event as object)
    at = event.getData()
    if type(at) <> "roAssociativeArray" or m.top.config.shares <> true then return
    ' The one before, stopping as another starts.
    if at.play <> m.plays then return
    if m.copyFor <> invalid
        m.copyFor.at = at
        tellPlaylist()
        return
    end if
    if m.top.active <> true then return
    m.copyFor = {play: at.play, item: invalid, at: at, scope: m.top.config.scope, session: m.top.config.session}
    ' A Continue Watching card may not know its playlist copy yet; the task looks for it then.
    playlistId = ""
    if m.card <> invalid then playlistId = msText(m.card.playlistId)
    runTask("copy", {op: "playlistCopy", play: at.play, item: at.item, playlistId: playlistId})
end sub

sub onPlaylistCopy(result as object)
    if m.copyFor = invalid or m.copyFor.play <> result.play or not result.ok then return
    m.copyFor.item = result.item
    tellPlaylist()
end sub

sub tellPlaylist()
    book = m.copyFor
    if book = invalid or book.item = invalid then return
    ' Watched again since it was taken off Continue Watching here.
    if m.clearedProgress <> invalid then m.clearedProgress.delete(book.item.key)
    m.top.serverPlayed = {scope: book.scope, session: book.session, item: book.item, state: book.at.state, position: book.at.position, duration: book.at.duration}
end sub

' A playlist title's place is this Roku's own: the scene clears it, and the shelf drops it now.
sub clearPlaylistPlace(key as string)
    if key = "" then return
    if m.clearedProgress = invalid then m.clearedProgress = {}
    m.clearedProgress[key] = true
    for each entry in msArray(m.top.config.progress)
        if msText(entry.key) = key then m.top.progressCleared = entry
    end for
end sub

' Taken off Continue Watching on its page: the playlist's place goes too, or it would stand in for it.
sub clearPlaylistTitle(card as object)
    id = msText(card.playlistId)
    if id = "" or m.top.config.shares <> true then return
    for each entry in msArray(m.top.config.progress)
        same = card.kind = "movie" and entry.kind = "movie" and msText(entry.id) = id
        if card.kind = "series" then same = entry.kind = "episode" and msText(entry.seriesId) = id
        if same then clearPlaylistPlace(msText(entry.key))
    end for
end sub
