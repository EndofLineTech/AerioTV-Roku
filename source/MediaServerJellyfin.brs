' What is Jellyfin's own to read: Quick Connect and intros (its streams are in MediaServerStream). The
' titles, libraries, users and sign-in answers have Emby's shape, so MediaServerEmby.brs reads both.
' Free of nodes and requests, so the tests can run every rule. The shapes are the ones in
' tests/fixtures/media-server/jellyfin (see its README for what was checked against real servers).

' ---- Quick Connect ----

' A new code: {code, secret}, or invalid. The secret stands for the sign-in: it is never shown,
' stored or logged.
function msJellyfinCode(body as dynamic) as dynamic
    data = msMap(body)
    if msText(data.Code) = "" or msText(data.Secret) = "" then return invalid
    return {code: msText(data.Code), secret: msText(data.Secret)}
end function

' "approved", "gone" (it ran out, or the server restarted) or "waiting". No answer is waiting: the
' person may still be typing.
function msJellyfinCodeState(status as integer, body as dynamic) as string
    if status = 404 or status = 401 then return "gone"
    if status >= 200 and status <= 299 and msTrue(msMap(body).Authenticated) then return "approved"
    return "waiting"
end function

' ---- Titles ----

' The intro in a title's media segments, as an item keeps it, or invalid.
function msJellyfinIntro(body as dynamic) as dynamic
    for each raw in msArray(msMap(body).Items)
        segment = msMap(raw)
        if msText(segment.Type) = "Intro"
            from = msEmbySeconds(segment.StartTicks)
            finish = msEmbySeconds(segment.EndTicks)
            if finish <= from then return invalid
            return {start: from, finish: finish}
        end if
    end for
    return invalid
end function
