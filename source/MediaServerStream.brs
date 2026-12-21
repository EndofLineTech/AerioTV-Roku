' How an Emby title is asked for, played and reported: the headers, the stream's address and the
' reports' bodies. Shared by the player, on the render thread, and MediaServerTask.

' Who is asking, as Emby's own apps say it. The token has a header of its own and is never put in
' an address.
function msEmbyHeaders(clientId as string, version as string, token as string) as object
    q = chr(34)
    who = "MediaBrowser Client=" + q + "AerioTV" + q + ", Device=" + q + "Roku" + q + ", DeviceId=" + q + msEncode(clientId) + q + ", Version=" + q + msEncode(version) + q
    headers = {"Accept": "application/json", "X-Emby-Authorization": who}
    if token <> "" then headers["X-Emby-Token"] = token
    return headers
end function

' Emby counts in ticks, 10,000 to a millisecond.
function msEmbyTicks(seconds as integer) as string
    return msLongText(msTime(seconds) * 10000000)
end function

' A text as JSON writes it, quotes included.
function msJsonText(value as string) as string
    q = chr(34)
    text = value.replace("\", "\\").replace(q, "\" + q)
    text = text.replace(chr(10), "\n").replace(chr(13), "\r").replace(chr(9), "\t")
    return q + text + q
end function

' What the Video node needs: {url, format, headers, transcoding}. source is opItem's answer; kbps 0
' plays the file as it is unless this Roku cannot. The play session is the one the reports use, so
' stopping ends the server's work too.
function msEmbyStream(source as object, kbps as integer, forced as boolean) as object
    item = source.item
    base = source.uri + "/emby"
    out = {transcoding: forced or kbps > 0 or item.partKey = "", format: "hls", headers: msEmbyHeaderList(source)}
    if out.transcoding
        limit = kbps
        if limit = 0 then limit = 20000
        out.url = base + "/Videos/" + msEncode(msKeyId(item.ratingKey)) + "/master.m3u8?DeviceId=" + msEncode(source.clientId) + "&PlaySessionId=" + msEncode(source.session) + "&VideoCodec=h264&AudioCodec=aac&VideoBitRate=" + limit.toStr() + "000&AudioBitRate=192000&MaxAudioChannels=2&EnableAutoStreamCopy=true"
        return out
    end if
    out.url = base + item.partKey
    out.format = "mp4"
    if msText(item.container) = "mkv" then out.format = "mkv"
    return out
end function

' The headers as the Video node takes them.
function msEmbyHeaderList(source as object) as object
    headers = msEmbyHeaders(source.clientId, msText(source.version), source.serverToken)
    return ["X-Emby-Authorization: " + headers["X-Emby-Authorization"], "X-Emby-Token: " + headers["X-Emby-Token"]]
end function

' A playback report's body. state is "started", "playing", "paused" or "stopped"; a start may be
' for a title that is not running, when a stop needs a session to close.
function msEmbyReport(id as string, session as string, position as integer, transcoding as boolean, state as string, paused = false as boolean) as string
    q = chr(34)
    method = "DirectPlay"
    if transcoding then method = "Transcode"
    body = "{" + q + "ItemId" + q + ":" + msJsonText(id) + "," + q + "PlaySessionId" + q + ":" + msJsonText(session) + "," + q + "PositionTicks" + q + ":" + msEmbyTicks(position) + "," + q + "PlayMethod" + q + ":" + q + method + q
    if state = "stopped" then return body + "}"
    still = "false"
    if paused or state = "paused" then still = "true"
    body += "," + q + "IsPaused" + q + ":" + still + "," + q + "CanSeek" + q + ":true"
    if state = "started" then return body + "}"
    event = "TimeUpdate"
    if state = "paused" then event = "Pause"
    return body + "," + q + "EventName" + q + ":" + q + event + q + "}"
end function
