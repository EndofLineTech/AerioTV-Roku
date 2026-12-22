' Sign-ins for the media and request servers, kept on this Roku in their own registry sections.
' Profiles share one, except a profile whose own Plex account arrived through Dispatcharr Sync.

' Which profile is in use; "" for none.
sub msStoreOwner(identity as string)
    m.msOwnerPin = invalid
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
    if data.pendingOwn = true and data.plexToken = "" and not msHasOther(data) then msStoreDropOwnAccount()
end sub

'' The active profile's own section name, whether or not it exists yet. A task keeps the profile
' it started for (msPinOwner), so an answer that arrives after a profile switch is never kept for
' the new profile.
function msOwnSection() as string
    if type(m.msOwnerPin) = "roAssociativeArray" then return m.msOwnerPin.section
    registry = msRegistrySection("AerioTVMedia")
    if not registry.exists("owner") then return ""
    owner = registry.read("owner")
    if owner = "" then return ""
    return "AerioTVMedia." + owner
end function

'' Holds this thread to the profile in use now; MediaServerTask calls it as each request starts.
sub msPinOwner()
    m.msOwnerPin = invalid
    m.msOwnerPin = {section: msOwnSection()}
end sub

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
    ' Setup's "Update Plex from playlist playback", on unless turned off. Off keeps
    ' the playlist's places and the servers' apart both ways.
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

' Emby's or Jellyfin's sign-in, a small map of its own beside Plex's fields (store.emby,
' store.jellyfin): {id, name, address, token, userId, userName, libraries (the ones left on; none for
' all)}. Never a password. An empty map when that server is not set up.
function msAccount(store as object, kind as string) as object
    return msMap(store[lcase(kind)])
end function

function msHasAccount(store as object, kind as string) as boolean
    account = msAccount(store, kind)
    return msText(account.id) <> "" and msText(account.address) <> "" and msText(account.token) <> "" and msText(account.userId) <> ""
end function

' The servers set up beside Plex, by name.
function msOthersOn(store as object) as object
    out = []
    for each kind in msOtherKinds()
        if msHasAccount(store, kind) then out.push(kind)
    end for
    return out
end function

' Any server but Plex: a home with only Plex works exactly as it did before there were others.
function msHasOther(store as object) as boolean
    return msHasAccount(store, "Emby") or msHasAccount(store, "Jellyfin")
end function

' Every server set up, by name.
function msKindsOn(store as object) as object
    out = msOthersOn(store)
    if msHasPlex(store) then out.push("Plex")
    return out
end function

' Any media server, whichever it is.
function msHasServer(store as object) as boolean
    return msHasPlex(store) or msHasOther(store)
end function

' Whose account the request server was signed in with: "Plex", "Emby" or "Jellyfin".
function msSeerrKind(store as object) as string
    for each kind in msOtherKinds()
        if msText(store.seerrKind) = kind then return kind
    end for
    return "Plex"
end function

' The server whose password signs in to the request server, or "" when Plex's sign-in does it
' without one.
function msSeerrPasswordKind(store as object) as string
    others = msOthersOn(store)
    if others.count() = 0 then return ""
    if msSeerrAsksKind(store)
        kind = msSeerrKind(store)
        if msHasAccount(store, kind) then return kind
    end if
    if msText(store.plexToken) <> "" then return ""
    return others[0]
end function

' With Jellyfin beside another server either account could be the right one, so the request server is
' asked which kind it uses.
function msSeerrAsksKind(store as object) as boolean
    return msHasAccount(store, "Jellyfin") and (msText(store.plexToken) <> "" or msHasAccount(store, "Emby"))
end function

' The other servers' part of a sign-in, to carry along when Plex's is replaced.
function msOthersPart(store as object) as object
    out = {}
    for each kind in msOtherKinds()
        for each name in [lcase(kind), lcase(kind) + "At", lcase(kind) + "Hidden"]
            if store[name] <> invalid then out[name] = store[name]
        end for
    end for
    if out.count() > 0 and msSeerrKind(store) <> "Plex"
        if store.seerrUrl <> invalid then out.seerrUrl = store.seerrUrl
        if store.seerrCookie <> invalid then out.seerrCookie = store.seerrCookie
        if store.seerrLocal <> invalid then out.seerrLocal = store.seerrLocal
        if store.seerrKind <> invalid then out.seerrKind = store.seerrKind
    end if
    ' What waits for a server that is away still waits for it.
    reports = msHeldOffKind(store.pendingReports, "Plex")
    if reports.count() > 0 then out.pendingReports = reports
    favorites = msHeldOffKind(store.pendingFavorites, "Plex")
    if favorites.count() > 0 then out.pendingFavorites = favorites
    return out
end function

' A store put back after another Plex account could not be taken: Plex's part as it was before, and the
' other servers' as it is now, so a sign-out or a sign-in made meanwhile stands.
function msPlexPutBack(before as object, now as object) as object
    out = {}
    out.append(before)
    for each kind in msOtherKinds()
        for each name in [lcase(kind), lcase(kind) + "At", lcase(kind) + "Hidden"]
            out.delete(name)
        end for
    end for
    if msSeerrKind(before) <> "Plex"
        out.seerrUrl = ""
        out.seerrCookie = ""
        out.seerrLocal = invalid
        out.seerrKind = invalid
    end if
    others = msOthersPart(now)
    out.append(others)
    out.pendingReports = msHeldFor(before.pendingReports, "Plex")
    out.pendingReports.append(msArray(others.pendingReports))
    out.pendingFavorites = msHeldFor(before.pendingFavorites, "Plex")
    out.pendingFavorites.append(msArray(others.pendingFavorites))
    return out
end function

' Whose sign-in to one kind of server this is. For telling two apart in memory only: Plex's holds its
' token, so it is never stored or printed. A renewed Emby or Jellyfin sign-in is still the same person's.
function msSignedInAs(store as object, kind as string) as string
    if kind = "Plex" then return msText(store.plexToken) + "|" + msText(store.serverId)
    account = msAccount(store, kind)
    return msText(account.id) + "|" + msText(account.userId)
end function

' Everyone signed in now, and for which profile. A playback keeps it and sends it with its reports, so
' one whose turn comes after a sign-out is never told as the next person.
function msAccountsNow(store as object) as object
    who = {owner: msOwnSection(), plex: msSignedInAs(store, "Plex")}
    for each kind in msOtherKinds()
        who[lcase(kind)] = msSignedInAs(store, kind)
    end for
    return who
end function

function msStillSignedIn(who as object, store as object, kind as string) as boolean
    return msText(who[lcase(kind)]) = msSignedInAs(store, kind)
end function

' The changes that let go of what was not sent for a sign-in that ends or is replaced. The next person
' can sign in to the same server, where its titles have the same keys.
function msLetGo(store as object, kind as string) as object
    ' Named with a dot, not by text in brackets: a Roku stores these names in lower case, and only the
    ' dot finds them again. The test interpreter finds both.
    out = {}
    reports = msHeldOffKind(store.pendingReports, kind)
    if reports.count() <> msArray(store.pendingReports).count() then out.pendingReports = reports
    favorites = msHeldOffKind(store.pendingFavorites, kind)
    if favorites.count() <> msArray(store.pendingFavorites).count() then out.pendingFavorites = favorites
    return out
end function

' What is held for one kind of server.
function msHeldFor(list as dynamic, kind as string) as object
    out = []
    for each entry in msArray(list)
        if msKeyLabel(msText(msMap(entry).key)) = kind then out.push(entry)
    end for
    return out
end function

' What is held for the other kinds of server.
function msHeldOffKind(list as dynamic, kind as string) as object
    kept = []
    for each entry in msArray(list)
        if msKeyLabel(msText(msMap(entry).key)) <> kind then kept.push(entry)
    end for
    return kept
end function

function msNoSeerr() as object
    return {seerrUrl: "", seerrCookie: "", seerrLocal: "", seerrKind: invalid}
end function

' What signing out of one server clears. A request server goes with the account it was signed in
' with; the watchlist and the board go only with the last server. nowMs marks an Emby or Jellyfin
' sign-out, so an older sign-in from another device does not bring it back.
function msSignOutChanges(store as object, kind as string, nowMs as dynamic) as object
    if kind <> "Plex"
        out = {}
        out[lcase(kind)] = invalid
        out[lcase(kind) + "Hidden"] = invalid
        out[lcase(kind) + "At"] = nowMs
        last = store.plexToken = ""
        for each other in msOthersOn(store)
            if other <> kind then last = false
        end for
    else
        out = {plexToken: "", plexUser: "", serverId: "", serverName: "", serverUri: "", serverToken: "", serverRoute: ""}
        last = not msHasOther(store)
    end if
    out.append(msLetGo(store, kind))
    if msSeerrKind(store) = kind then out.append(msNoSeerr())
    if last
        out.watchlist = []
        out.board = {}
    end if
    return out
end function

' The name for "the media server" in badges and messages: the server's own when one is set up,
' "Media Server" when several are. With none it stays "Plex", so a Plex home and a new Roku read as
' they always did. "requests" is the server the request server adds titles to.
function msNamesFor(store as object) as object
    kinds = msKindsOn(store)
    names = {name: "Plex", several: kinds.count() > 1, requests: "Plex", requestsNamed: false}
    if kinds.count() > 0 then names.name = kinds[0]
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
