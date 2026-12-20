' The active profile's Plex account as another app sent it through Dispatcharr Sync. This Roku
' only receives it. Invalid when the synced copy holds none. changedAt is epoch milliseconds, past
' 32 bits, so it is read as a long number.
function profilePlexAccount(envelope as dynamic) as dynamic
    if type(envelope) <> "roAssociativeArray" then return invalid
    category = msMap(msMap(envelope["categories"])["mediaServers"])
    data = msMap(category["data"])
    part = msMap(data["plexAccount"])
    if part.count() = 0 then return invalid
    removed = msTrue(part["removed"])
    token = msText(part["token"])
    if not removed and token = "" then return invalid
    return {removed: removed, token: token, name: msText(part["name"]), serverId: msText(part["serverId"]), changedAt: msTime(part["changedAt"]), seerrUrl: msText(msMap(data["seerr"])["url"])}
end function

' Whether what arrived is news to this profile; "ownAt" is invalid when it has no account here.
' Both times are compared as long numbers, never as 32-bit ones that wrap.
function profilePlexIsNews(part as object, ownAt as dynamic) as boolean
    if ownAt = invalid then return not part.removed
    return msTime(part.changedAt) > msTime(ownAt)
end function

' The household setup the main profile's synced data carries, as this Roku reads it. Each field is
' invalid when it is not set: a removed part, a blank server id, a part of the wrong type, or a
' flag that is neither a boolean nor "true"/"false". Parts this version does not know are ignored.
function msSyncedSetup(data as dynamic) as object
    out = {plexServerId: invalid, plexServerName: invalid, seerrUrl: invalid, perProfile: invalid}
    shared = msMap(data)
    plex = msMap(shared["plex"])
    if not msTrue(msFlag(plex["removed"]))
        id = msText(plex["serverId"]).trim()
        if id <> ""
            out.plexServerId = id
            out.plexServerName = msText(plex["serverName"])
        end if
    end if
    requests = msMap(shared["seerr"])
    url = msText(requests["url"]).trim()
    if not msTrue(msFlag(requests["removed"])) and url <> "" then out.seerrUrl = url
    out.perProfile = msFlag(msMap(shared["perProfile"])["on"])
    return out
end function
