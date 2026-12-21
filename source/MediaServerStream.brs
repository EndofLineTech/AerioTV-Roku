' How an Emby or Jellyfin title is asked for, played and reported: the headers, the stream's address
' and the reports' bodies. Shared by the player, on the render thread, and MediaServerTask.
' kind is "Emby" or "Jellyfin". Jellyfin grew out of Emby and still answers most of the same
' questions, at slightly different addresses.

' ---- Addresses and headers ----

function msServerRoot(kind as string, address as string) as string
    if kind = "Jellyfin" then return address
    return address + "/emby"
end function

function msServerHeaders(kind as string, clientId as string, version as string, token as string) as object
    if kind = "Jellyfin" then return msJellyfinHeaders(clientId, version, token)
    return msEmbyHeaders(clientId, version, token)
end function

' One of a user's lists: "Views", "Items", "Items/Resume", "Items/Latest", or "Items/<id>" for one
' title. Emby puts the user in the path, Jellyfin beside the question.
function msUserPath(kind as string, userId as string, list as string, query as string) as string
    if kind <> "Jellyfin" then return "/Users/" + msEncode(userId) + "/" + list + "?" + query
    if list = "Views" or list = "Items/Resume" then list = "User" + list
    path = "/" + list + "?UserId=" + msEncode(userId)
    if query <> "" then path += "&" + query
    return path
end function

' Where a title's watched mark ("PlayedItems") or favorite ("FavoriteItems") is posted or deleted.
function msMarkPath(kind as string, userId as string, list as string, id as string) as string
    if kind = "Jellyfin" then return "/User" + list + "/" + msEncode(id) + "?UserId=" + msEncode(userId)
    return "/Users/" + msEncode(userId) + "/" + list + "/" + msEncode(id)
end function

' Who is asking, as Emby's own apps say it. The token has a header of its own and is never put in
' an address.
function msEmbyHeaders(clientId as string, version as string, token as string) as object
    q = chr(34)
    who = "MediaBrowser Client=" + q + "AerioTV" + q + ", Device=" + q + "Roku" + q + ", DeviceId=" + q + msEncode(clientId) + q + ", Version=" + q + msEncode(version) + q
    headers = {"Accept": "application/json", "X-Emby-Authorization": who}
    if token <> "" then headers["X-Emby-Token"] = token
    return headers
end function

' Everything in the one header Jellyfin 12 takes; it refuses Emby's older ones. The token is never
' put in an address.
function msJellyfinHeaders(clientId as string, version as string, token as string) as object
    q = chr(34)
    who = "Client=" + q + "AerioTV" + q + ", Device=" + q + "Roku" + q + ", DeviceId=" + q + msEncode(clientId) + q + ", Version=" + q + msEncode(version) + q
    if token <> "" then who = "Token=" + q + msEncode(token) + q + ", " + who
    return {"Accept": "application/json", "Authorization": "MediaBrowser " + who}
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

' Which of a title's files to prepare. Jellyfin insists on one; a title's own id is its first.
function msJellyfinSource(item as object) as string
    at = instr(1, item.partKey, "&MediaSourceId=")
    if at > 0 then return mid(item.partKey, at + 15)
    return msEncode(msKeyId(item.ratingKey))
end function

' What the Video node needs: {url, format, headers, transcoding}. source is opItem's answer; kbps 0
' plays the file as it is unless this Roku cannot. The play session is the one the reports use, so
' stopping ends the server's work too.
function msEmbyStream(source as object, kbps as integer, forced as boolean) as object
    item = source.item
    kind = msKeyLabel(item.ratingKey)
    base = msServerRoot(kind, source.uri)
    out = {transcoding: forced or kbps > 0 or item.partKey = "", format: "hls", headers: msEmbyHeaderList(source)}
    if out.transcoding
        limit = kbps
        if limit = 0 then limit = 20000
        file = ""
        if kind = "Jellyfin" then file = "MediaSourceId=" + msJellyfinSource(item) + "&"
        out.url = base + "/Videos/" + msEncode(msKeyId(item.ratingKey)) + "/master.m3u8?" + file + "DeviceId=" + msEncode(source.clientId) + "&PlaySessionId=" + msEncode(source.session) + "&VideoCodec=h264&AudioCodec=aac&VideoBitRate=" + limit.toStr() + "000&AudioBitRate=192000&MaxAudioChannels=2&EnableAutoStreamCopy=true"
        return out
    end if
    out.url = base + item.partKey
    out.format = "mp4"
    if msText(item.container) = "mkv" then out.format = "mkv"
    return out
end function

' The headers as the Video node takes them.
function msEmbyHeaderList(source as object) as object
    kind = msKeyLabel(source.item.ratingKey)
    headers = msServerHeaders(kind, source.clientId, msText(source.version), source.serverToken)
    if kind = "Jellyfin" then return ["Authorization: " + headers["Authorization"]]
    return ["X-Emby-Authorization: " + headers["X-Emby-Authorization"], "X-Emby-Token: " + headers["X-Emby-Token"]]
end function

' A playback report's body. state is "started", "playing", "paused" or "stopped"; a start may be
' for a title that is not running, when a stop needs a session to close. Jellyfin's bodies leave out
' what it does not ask for.
function msEmbyReport(id as string, session as string, position as integer, transcoding as boolean, state as string, paused = false as boolean, kind = "Emby" as string) as string
    q = chr(34)
    method = "DirectPlay"
    if transcoding then method = "Transcode"
    body = "{" + q + "ItemId" + q + ":" + msJsonText(id) + "," + q + "PlaySessionId" + q + ":" + msJsonText(session) + "," + q + "PositionTicks" + q + ":" + msEmbyTicks(position)
    if kind = "Jellyfin" and state = "stopped" then return body + "}"
    body += "," + q + "PlayMethod" + q + ":" + q + method + q
    if state = "stopped" then return body + "}"
    still = "false"
    if paused or state = "paused" then still = "true"
    body += "," + q + "IsPaused" + q + ":" + still + "," + q + "CanSeek" + q + ":true"
    if state = "started" or kind = "Jellyfin" then return body + "}"
    event = "TimeUpdate"
    if state = "paused" then event = "Pause"
    return body + "," + q + "EventName" + q + ":" + q + event + q + "}"
end function
