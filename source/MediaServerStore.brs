' Sign-ins for the media and request servers, kept on this Roku in their own registry sections.
' Profiles share one, except a profile whose own Plex account arrived through Dispatcharr Sync.

' Which profile is in use; "" for none.
sub msStoreOwner(identity as string)
    owner = ""
    if identity <> "" then owner = msOwnerKey(identity)
    registry = msRegistrySection("AerioTVMedia")
    registry.write("owner", owner)
    registry.flush()
    msDropUnfinishedSignIn()
end sub

' What this Roku knows about the household as a whole, whoever is signed in.
function msHousehold() as object
    registry = msRegistrySection("AerioTVMedia")
    data = invalid
    if registry.exists("household") then data = ParseJson(registry.read("household"))
    if type(data) <> "roAssociativeArray" then data = {}
    if type(data.dismissed) <> "roArray" then data.dismissed = []
    return data
end function

sub msHouseholdWrite(changes as object)
    data = msHousehold()
    data.append(changes)
    registry = msRegistrySection("AerioTVMedia")
    registry.write("household", FormatJson(data))
    registry.flush()
end sub

' Ask a profile to sign in: accounts are separate and it is still on the shared one.
function msPromptRule(separate as boolean, ownAccount as boolean, mainProfile as boolean, sharedSignIn as boolean, dismissed as boolean) as boolean
    return separate and sharedSignIn and not ownAccount and not mainProfile and not dismissed
end function

function msAsksForPlex() as boolean
    own = msOwnSection()
    if own = "" then return false
    household = msHousehold()
    dismissed = false
    for each name in household.dismissed
        if name = own then dismissed = true
    end for
    return msPromptRule(household.separate = true, msStoreSection() = own, household.main = own, msStoreRead().plexToken <> "", dismissed)
end function

sub msDismissPlexPrompt()
    household = msHousehold()
    household.dismissed.push(msOwnSection())
    msHouseholdWrite({dismissed: household.dismissed})
end sub

' A sign-in started from the card and given up: the profile goes back to the shared one.
sub msDropUnfinishedSignIn()
    own = msOwnSection()
    if own = "" or msStoreSection() <> own then return
    data = msStoreRead()
    if data.pendingOwn = true and data.plexToken = "" and not msHasEmby(data) then msStoreDropOwnAccount()
end sub

' The active profile's own section name, whether or not it exists yet.
function msOwnSection() as string
    registry = msRegistrySection("AerioTVMedia")
    if not registry.exists("owner") then return ""
    owner = registry.read("owner")
    if owner = "" then return ""
    return "AerioTVMedia." + owner
end function

function msStoreSection() as string
    own = msOwnSection()
    if own <> "" and msRegistrySection(own).exists("state") then return own
    return "AerioTVMedia"
end function

function msStoreRead() as object
    registry = msRegistrySection(msStoreSection())
    data = invalid
    if registry.exists("state") then data = ParseJson(registry.read("state"))
    if type(data) <> "roAssociativeArray" then data = {}
    for each name in ["clientId", "plexToken", "plexUser", "serverId", "serverName", "serverUri", "serverToken", "seerrUrl", "seerrCookie"]
        if data[name] = invalid then data[name] = ""
    end for
    if type(data.watchlist) <> "roArray" then data.watchlist = []
    if type(data.board) <> "roAssociativeArray" then data.board = {}
    if data.notify = invalid then data.notify = true
    ' Setup's "Update Plex from playlist playback", on unless turned off.
    if data.playlistWatch = invalid then data.playlistWatch = true
    msNamesUse(data)
    return data
end function

function msStoreWrite(changes as object) as object
    data = msStoreRead()
    for each name in changes
        if changes[name] = invalid then data.delete(name) else data[name] = changes[name]
    end for
    registry = msRegistrySection(msStoreSection())
    registry.write("state", FormatJson(data))
    registry.flush()
    msNamesUse(data)
    return data
end function

' Gives the active profile its own account, starting from nothing but this Roku's choices.
function msStoreOwnAccount(changes as object) as object
    own = msOwnSection()
    if own = "" then return msStoreRead()
    shared = msStoreRead()
    data = {clientId: shared.clientId, notify: shared.notify}
    data.append(changes)
    registry = msRegistrySection(own)
    registry.write("state", FormatJson(data))
    registry.flush()
    return msStoreRead()
end function

' The profile signed out elsewhere: it goes back to the shared sign-in.
sub msStoreDropOwnAccount()
    own = msOwnSection()
    if own = "" then return
    registry = msRegistrySection(own)
    registry.delete("state")
    registry.flush()
end sub

function msHasPlex(store as object) as boolean
    return store.serverUri <> "" and store.serverToken <> ""
end function

function msHasSeerr(store as object) as boolean
    return store.seerrUrl <> "" and store.seerrCookie <> ""
end function

' Emby's sign-in, a small map of its own beside Plex's fields:
' {id, name, address, token, userId, userName, libraries (the ones left on; none for all)}.
' Never a password. An empty map when Emby is not set up.
function msEmby(store as object) as object
    return msMap(store.emby)
end function

function msHasEmby(store as object) as boolean
    emby = msEmby(store)
    return msText(emby.id) <> "" and msText(emby.address) <> "" and msText(emby.token) <> "" and msText(emby.userId) <> ""
end function

' Any media server, whichever it is.
function msHasServer(store as object) as boolean
    return msHasPlex(store) or msHasEmby(store)
end function

' Whose account the request server was signed in with: "Plex" or "Emby".
function msSeerrKind(store as object) as string
    if msText(store.seerrKind) = "Emby" then return "Emby"
    return "Plex"
end function

' The request server is signed in to with Emby when that is the only media server there is.
function msSeerrViaEmby(store as object) as boolean
    return msHasEmby(store) and store.plexToken = ""
end function

' Emby's part of a sign-in, to carry along when Plex's is replaced.
function msEmbyPart(store as object) as object
    out = {}
    for each name in ["emby", "embyAt", "embyHidden"]
        if store[name] <> invalid then out[name] = store[name]
    end for
    if out.count() > 0 and msSeerrKind(store) = "Emby"
        for each name in ["seerrUrl", "seerrCookie", "seerrLocal", "seerrKind"]
            if store[name] <> invalid then out[name] = store[name]
        end for
    end if
    return out
end function

function msNoSeerr() as object
    return {seerrUrl: "", seerrCookie: "", seerrLocal: "", seerrKind: invalid}
end function

' What signing out of one server clears. A request server goes with the account it was signed in
' with; the watchlist and the board go only with the last server. nowMs marks Emby's sign-out, so an
' older sign-in from another device does not bring it back.
function msSignOutChanges(store as object, kind as string, nowMs as dynamic) as object
    if kind = "Emby"
        out = {emby: invalid, embyHidden: invalid, embyAt: nowMs}
        last = store.plexToken = ""
        held = []
        for each report in msArray(store.pendingReports)
            if not msIsEmbyKey(msMap(report).key) then held.push(report)
        end for
        if held.count() <> msArray(store.pendingReports).count() then out.pendingReports = held
    else
        out = {plexToken: "", plexUser: "", serverId: "", serverName: "", serverUri: "", serverToken: "", serverRoute: ""}
        last = not msHasEmby(store)
    end if
    if msSeerrKind(store) = kind then out.append(msNoSeerr())
    if last
        out.watchlist = []
        out.board = {}
    end if
    return out
end function

' The name for "the media server" in badges and messages: "Plex" or "Emby" when one is set up,
' "Media Server" when both are. With none it stays "Plex", so a Plex home and a new Roku read as
' they always did. "requests" is the server the request server adds titles to.
function msNamesFor(store as object) as object
    plex = msHasPlex(store)
    emby = msHasEmby(store)
    names = {name: "Plex", several: plex and emby, requests: "Plex", requestsNamed: false}
    if emby then names.name = "Emby"
    if names.several then names.name = "Media Server"
    names.requests = names.name
    if msHasSeerr(store)
        ' Signed in with Plex unless it says otherwise: until Emby that was the only way.
        names.requests = msSeerrKind(store)
        names.requestsNamed = true
    end if
    return names
end function

' Set by msStoreRead and msStoreWrite, so the names always follow the sign-ins last read.
sub msNamesUse(store as object)
    m.msNames = msNamesFor(store)
end sub

function msConfigured() as boolean
    store = msStoreRead()
    return msHasServer(store) or msHasSeerr(store)
end function

' Setup's "Separate Plex account for each profile".
function msSeparateAccounts() as boolean
    return msTrue(msHousehold().separate)
end function

sub msSetSeparateAccounts(on as boolean)
    msHouseholdWrite({separate: on})
end sub

' Setup's "Apply to All Profiles": this profile's sign-in becomes the shared one and every
' profile's own sign-in is dropped, so all of them use it.
sub msApplyToAllProfiles()
    data = msStoreRead()
    shared = msRegistrySection("AerioTVMedia")
    shared.write("state", FormatJson(data))
    shared.flush()
    registry = msRegistryRoot()
    for each name in registry.getSectionList()
        if left(name, 13) = "AerioTVMedia."
            registry.delete(name)
        end if
    end for
    registry.flush()
end sub
