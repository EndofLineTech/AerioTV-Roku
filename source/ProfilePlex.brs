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

' The active profile's Emby sign-in as another app sent it, from its own category, which an app from
' before Emby never reads or changes. Invalid when there is none, or when it lacks what a sign-in
' needs. It never holds a password. libraries is the list left on, or invalid for all of them.
function profileEmbyAccount(envelope as dynamic) as dynamic
    if type(envelope) <> "roAssociativeArray" then return invalid
    category = msMap(msMap(envelope["categories"])["mediaServerAccounts"])
    part = msMap(msMap(category["data"])["embyAccount"])
    if part.count() = 0 then return invalid
    changedAt = msTime(part["changedAt"])
    if msTrue(msFlag(part["removed"])) then return {removed: true, changedAt: changedAt}
    emby = {id: msText(part["serverId"]).trim(), name: msText(part["serverName"]).trim(), address: msText(part["address"]).trim(), token: msText(part["token"]).trim(), userId: msText(part["userId"]).trim(), userName: msText(part["userName"])}
    if emby.id = "" or emby.address = "" or emby.token = "" or emby.userId = "" then return invalid
    if emby.name = "" then emby.name = "Emby"
    if type(part["libraries"]) = "roArray" then emby.libraries = msTextList(part["libraries"])
    return {removed: false, changedAt: changedAt, emby: emby, seerrSession: msText(part["seerrSession"]).trim()}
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
    out = {plexServerId: invalid, plexServerName: invalid, seerrUrl: invalid, perProfile: invalid, embyServerId: invalid, embyServerName: invalid, embyLibraries: invalid, seerrKind: invalid}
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
    emby = msMap(shared["emby"])
    embyId = msText(emby["serverId"]).trim()
    if not msTrue(msFlag(emby["removed"])) and embyId <> ""
        out.embyServerId = embyId
        out.embyServerName = msText(emby["serverName"])
        out.embyLibraries = msTextList(emby["libraries"])
    end if
    ' Which server's account the request server was signed in with. An app from before Emby moves the
    ' request server without saying, so a kind older than the request server says nothing about it.
    signedInWith = msMap(shared["seerrSignIn"])
    kind = msText(signedInWith["kind"]).trim()
    if kind <> "" and msTime(signedInWith["changedAt"]) >= msTime(requests["changedAt"]) then out.seerrKind = kind
    return out
end function
