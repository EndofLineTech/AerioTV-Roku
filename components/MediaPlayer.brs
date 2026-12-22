' Plays a Plex, Emby or Jellyfin title: the original file when this Roku can, else a stream the server prepares.
' Reports progress back, offers Skip Intro, and lowers quality when playback keeps stalling.

sub init()
    m.video = m.top.findNode("video")
    m.skip = m.top.findNode("skip")
    m.note = m.top.findNode("note")
    m.clock = m.top.findNode("clock")
    m.noteClock = m.top.findNode("noteClock")
    m.video.observeField("state", "onState")
    m.clock.observeField("fire", "onTick")
    m.noteClock.observeField("fire", "onNoteDone")
    m.playing = false
end sub

sub openItem()
    stopMedia()
    m.note.text = "Loading..."
    m.task = CreateObject("roSGNode", "MediaServerTask")
    tagTaskForCurrentUser(m.task)
    m.task.request = {op: "item", ratingKey: m.top.request.ratingKey}
    m.task.observeField("result", "onItem")
    m.task.control = "RUN"
end sub

sub onItem(event as object)
    result = event.getData()
    if not m.top.visible then return
    if not result.ok
        m.note.text = result.message
        return
    end if
    m.source = result
    ' In a home with Emby or Jellyfin every server that has the title hears about it, in order.
    m.book = invalid
    if result.session <> invalid then m.book = playbackBook(result)
    m.quality = 0
    m.watch = msStallWatch()
    m.elapsed = 0
    m.lastPosition = m.top.request.start
    m.forceTranscode = not result.item.direct
    m.playing = true
    m.shown = false
    m.play = m.top.request.play
    start(m.top.request.start)
    m.clock.control = "start"
end sub

sub start(position as integer)
    endPlexStream()
    item = m.source.item
    kbps = msQualities()[m.quality].kbps
    content = CreateObject("roSGNode", "ContentNode")
    if msIsTaggedKey(item.ratingKey)
        stream = msEmbyStream(m.source, kbps, m.forceTranscode)
        m.transcoding = stream.transcoding
        content.url = stream.url
        content.streamFormat = stream.format
        playContent(content, stream.headers, item, position)
        return
    end if
    headers = ["X-Plex-Token: " + m.source.serverToken, "X-Plex-Client-Identifier: " + m.source.clientId, "X-Plex-Product: AerioTV", "X-Plex-Platform: Roku"]
    m.transcoding = m.forceTranscode or kbps > 0 or item.partKey = ""
    if m.transcoding
        limit = kbps
        if limit = 0 then limit = 20000
        session = m.source.clientId + "-" + CreateObject("roDateTime").asSeconds().toStr()
        m.plexSession = session
        content.url = m.source.uri + "/video/:/transcode/universal/start.m3u8?hasMDE=1&path=" + msEncode("/library/metadata/" + item.ratingKey) + "&mediaIndex=0&partIndex=0&protocol=hls&fastSeek=1&directPlay=0&directStream=1&videoQuality=100&maxVideoBitrate=" + limit.toStr() + "&session=" + msEncode(session) + "&X-Plex-Platform=Roku&X-Plex-Product=AerioTV&X-Plex-Client-Identifier=" + msEncode(m.source.clientId)
        content.streamFormat = "hls"
    else
        content.url = m.source.uri + item.partKey
        format = "mp4"
        if lcase(right(item.partKey, 4)) = ".mkv" then format = "mkv"
        content.streamFormat = format
    end if
    playContent(content, headers, item, position)
end sub

' Tells Plex to end the stream it was converting, on a change of quality and when playback ends. It
' would go on for a while by itself. Emby's and Jellyfin's end with their own reports.
sub endPlexStream()
    if msText(m.plexSession) = "" then return
    task = CreateObject("roSGNode", "MediaServerTask")
    tagTaskForCurrentUser(task)
    task.request = {op: "endTranscode", session: m.plexSession}
    task.control = "RUN"
    m.plexSession = ""
    ' Kept until the next one, so it is not let go before it runs.
    m.ender = task
end sub

sub playContent(content as object, headers as object, item as object, position as integer)
    content.httpHeaders = headers
    content.httpCertificatesFile = "common:/certs/ca-bundle.crt"
    content.title = item.title
    if item.showTitle <> "" then content.title = item.showTitle + "  S" + item.season.toStr() + " E" + item.episode.toStr()
    content.playStart = position
    m.video.content = content
    m.video.control = "play"
    if not m.skip.visible then m.video.setFocus(true)
end sub

sub focusPlayer()
    m.video.setFocus(true)
end sub

sub onState()
    if not m.playing then return
    state = m.video.state
    if state = "playing"
        if m.note.text = "Loading..." then m.note.text = ""
    else if state = "paused"
        tellServers("paused")
    else if state = "finished"
        close()
    else if state = "error"
        if not m.transcoding
            m.forceTranscode = true
            start(m.lastPosition)
        else
            m.note.text = msKeyLabel(m.source.item.ratingKey) + " would not play this title. Check that this account can watch it on this server."
        end if
    end if
end sub

sub tellServers(state as string)
    if not m.playing then return
    ' The playlist's copy moves along (MediaServerHubPlay), once there was something to see.
    if m.shown then m.top.progress = {play: m.play, item: m.source.item, state: state, position: m.lastPosition, duration: m.source.item.duration}
    if m.book <> invalid
        tellInOrder(m.source.session, state, m.lastPosition, {op: "playReport", transcoding: m.transcoding and msIsTaggedKey(m.source.item.ratingKey)}, m.book)
        return
    end if
    m.reporter = CreateObject("roSGNode", "MediaServerTask")
    tagTaskForCurrentUser(m.reporter)
    m.reporter.request = {op: "timeline", who: m.source.who, ratingKey: m.source.item.ratingKey, state: state, position: m.lastPosition, duration: m.source.item.duration}
    m.reporter.control = "RUN"
end sub

sub onTick()
    if not m.playing then return
    state = m.video.state
    position = int(m.video.position)
    if state = "playing" and position > 0
        m.lastPosition = position
        m.shown = true
    end if
    ' A seek is not a slow connection.
    if m.previous <> invalid and abs(position - m.previous) > 3 then msStallReset(m.watch, m.elapsed)
    m.previous = position
    m.elapsed++
    if m.elapsed mod 10 = 0 and state = "playing" then tellServers("playing")
    if msStallTick(m.watch, m.elapsed, state = "buffering", state = "playing" or state = "buffering")
        if m.quality < msQualities().count() - 1
            m.quality++
            m.note.text = "Playback kept stalling. Quality: " + msQualities()[m.quality].label
            m.noteClock.control = "start"
            start(m.lastPosition)
        end if
    end if
    intro = m.source.item.intro
    inIntro = intro <> invalid and position >= intro.start and position < intro.finish - 1
    if inIntro <> m.skip.visible
        m.skip.visible = inIntro
        if inIntro then m.skip.setFocus(true) else m.video.setFocus(true)
    end if
end sub

sub onNoteDone()
    m.note.text = ""
end sub

sub stopMedia()
    if m.playing
        tellServers("stopped")
        m.playing = false
    end if
    m.clock.control = "stop"
    m.video.control = "stop"
    endPlexStream()
    m.skip.visible = false
    m.note.text = ""
    m.previous = invalid
    if m.task <> invalid
        m.task.unobserveField("result")
        m.task.cancelRequested = true
        m.task = invalid
    end if
end sub

sub close()
    stopMedia()
    m.top.closed = true
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.skip.visible and m.skip.hasFocus()
        if key = "OK"
            m.video.seek = m.source.item.intro.finish
            msStallReset(m.watch, m.elapsed)
        end if
        if key <> "back"
            ' Any other key belongs to the player.
            m.video.setFocus(true)
            return true
        end if
    end if
    if key = "back"
        close()
        return true
    end if
    return false
end function
