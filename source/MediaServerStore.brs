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
    if data.pendingOwn = true and data.plexToken = "" then msStoreDropOwnAccount()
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
    return data
end function

function msStoreWrite(changes as object) as object
    data = msStoreRead()
    for each name in changes
        data[name] = changes[name]
    end for
    registry = msRegistrySection(msStoreSection())
    registry.write("state", FormatJson(data))
    registry.flush()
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

function msConfigured() as boolean
    store = msStoreRead()
    return msHasPlex(store) or msHasSeerr(store)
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
