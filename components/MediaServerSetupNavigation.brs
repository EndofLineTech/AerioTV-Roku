' The optional last step of setup: "Movies and TV from your own servers". One Plex sign-in, the
' server picked for you, and the request server found without typing; or Emby, with an Emby Connect
' code; or Jellyfin, found on the home network, with its Quick Connect code. The last page offers the
' servers not signed in to yet. Skip for Now always works.

' Shown once per Roku, after phone setup's profiles. Returns false when there is nothing to show.
function offerMediaServerSetup() as boolean
    if userProfileGateClosed() then return false
    msStoreOwner(textValue(m.accountIdentity))
    household = msHousehold()
    stepName = msSetupStep(currentUserSettingsRole(), msConfigured(), household.setupOffered = true, msText(household.serverName))
    if stepName = "skip" then return false
    msHouseholdWrite({setupOffered: true})
    m.msSetup = {phase: "intro", emby: stepName = "offer", session: currentUserSessionId()}
    copy = msSetupCopy(stepName, msText(household.serverName))
    showMediaSetupDialog(copy.title, copy.message, copy.buttons)
    return true
end function

sub showMediaSetupDialog(title as string, message as string, buttons as object)
    closeMediaSetupDialog()
    dialog = msNewNode("AerioDialog")
    dialog.title = title
    dialog.message = message
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onMediaSetupChoice")
    dialog.observeField("wasClosed", "onMediaSetupClosed")
    m.msSetupDialog = dialog
    m.top.dialog = dialog
    dialog.setFocus(true)
end sub

sub closeMediaSetupDialog()
    dialog = m.msSetupDialog
    m.msSetupDialog = invalid
    if dialog = invalid then return
    dialog.unobserveField("buttonSelected")
    dialog.unobserveField("wasClosed")
    dialog.close = true
    if m.top.dialog <> invalid
        if m.top.dialog.isSameNode(dialog) then m.top.dialog = invalid
    end if
end sub

sub onMediaSetupChoice(event as object)
    if m.msSetup = invalid or m.msSetupDialog = invalid then return
    if not m.msSetupDialog.isSameNode(event.getRoSGNode()) then return
    if mediaSetupLeft() then return
    index = event.getData()
    phase = m.msSetup.phase
    if phase = "intro"
        if index = 0
            startMediaSetupSignIn("Plex")
        else if index = 1 and m.msSetup.emby
            startMediaSetupSignIn("Emby")
        else if index = 2 and m.msSetup.emby
            startMediaSetupSignIn("Jellyfin")
        else
            finishMediaServerSetup()
        end if
    else if phase = "embyPin" and index = 0
        ' Typing an address, finding a server at home and picking a user are Settings' own screens.
        finishMediaServerSetup()
        openMediaHub("movie", "emby")
    else if left(phase, 8) = "jellyfin"
        onMediaSetupJellyfinChoice(phase, index)
    else if phase = "embyServers" and index < m.msSetup.servers.count()
        m.msSetup.phase = "embyJoin"
        showMediaSetupDialog("Sign in to Emby", "Connecting...", ["Cancel"])
        runMediaSetupTask({op: "embyJoin", server: m.msSetup.servers[index], userId: m.msSetup.connectUser})
    else if (phase = "found" or phase = "done") and index >= mediaSetupAlsoFrom()
        startMediaSetupSignIn(m.msSetup.also[index - mediaSetupAlsoFrom()])
    else if phase = "found"
        if index = 0 and m.msSetup.seerrUrl <> ""
            m.msSetup.phase = "seerr"
            showMediaSetupDialog("Request server", "Connecting...", ["Cancel"])
            runMediaSetupTask({op: "seerrSignIn", address: m.msSetup.seerrUrl})
        else
            askMediaSetupSameAccount()
        end if
    else if phase = "same"
        msHouseholdWrite({separate: index = 1, main: msOwnSection()})
        finishMediaServerSetup()
    else
        ' Cancel while signing in or connecting.
        finishMediaServerSetup()
    end if
end sub

sub startMediaSetupSignIn(kind as string)
    m.msSetup.append({pin: invalid, embyPin: invalid, jellyfinCode: invalid, tries: 0})
    if kind = "Plex"
        m.msSetup.phase = "pin"
        showMediaSetupDialog("Sign in to Plex", "Contacting Plex...", ["Cancel"])
        runMediaSetupTask({op: "pinCreate"})
    else if kind = "Emby"
        m.msSetup.phase = "embyPin"
        showMediaSetupDialog("Sign in to Emby", "Contacting Emby Connect...", ["Enter Server Address", "Cancel"])
        runMediaSetupTask({op: "embyPin"})
    else
        m.msSetup.phase = "jellyfinFind"
        showMediaSetupDialog("Sign in to Jellyfin", "Looking on your network...", ["Enter Server Address", "Cancel"])
        runMediaSetupTask({op: "embyFind", service: "Jellyfin"})
    end if
end sub

' Where the last page's "Also Sign In to ..." buttons start.
function mediaSetupAlsoFrom() as integer
    return m.msSetupDialog.buttons.count() - msArray(m.msSetup.also).count()
end function

sub onMediaSetupClosed(event as object)
    if m.msSetupDialog = invalid then return
    if not m.msSetupDialog.isSameNode(event.getRoSGNode()) then return
    if m.msSetup <> invalid and mediaSetupLeft() then return
    if m.msSetup <> invalid and m.msSetup.phase = "found"
        askMediaSetupSameAccount()
    else
        finishMediaServerSetup()
    end if
end sub

sub runMediaSetupTask(request as object)
    if m.msSetupTask <> invalid
        m.msSetupTask.unobserveField("result")
        m.msSetupTask.cancelRequested = true
    end if
    task = msNewNode("MediaServerTask")
    task.observeField("result", "onMediaSetupResult")
    task.request = request
    tagTaskForCurrentUser(task)
    task.control = "RUN"
    m.msSetupTask = task
end sub

' The step belongs to the profile it was offered to, and ends when another takes over.
function mediaSetupLeft() as boolean
    if m.msSetup.session = currentUserSessionId() then return false
    finishMediaServerSetup()
    return true
end function

sub onMediaSetupResult(event as object)
    if m.msSetup = invalid then return
    if mediaSetupLeft() or not isCurrentTaskEvent(event, m.msSetupTask) then return
    result = event.getData()
    op = result.op
    if left(m.msSetup.phase, 8) = "jellyfin"
        onMediaSetupJellyfin(result)
    else if left(op, 4) = "emby"
        onMediaSetupEmby(op, result)
    else if op = "pinCreate"
        if not result.ok
            showMediaSetupDialog("Sign in to Plex", result.message + " You can sign in later in Settings.", ["Done"])
            m.msSetup.phase = "failed"
            return
        end if
        m.msSetup.pin = result.pin
        m.msSetup.tries = 0
        showMediaSetupDialog("Sign in to Plex", msSetupPinText(result.pin.code), ["Cancel"])
        startMediaSetupClock()
    else if op = "pinCheck"
        if result.ok
            stopMediaSetupClock()
            showMediaSetupDialog("Sign in to Plex", "Finding your server...", ["Cancel"])
            runMediaSetupTask({op: "plexServers"})
        end if
    else if op = "plexServers"
        if not result.ok
            showMediaSetupDialog("Sign in to Plex", result.message + " You can pick a server later in Settings.", ["Done"])
            m.msSetup.phase = "failed"
            return
        end if
        m.msSetup.serverName = msText(result.name)
        findMediaSetupRequests("Plex")
    else if op = "seerrFind"
        m.msSetup.seerrUrl = msText(result.address)
        showMediaSetupDone()
    else if op = "seerrSignIn"
        if not result.ok then showNotice(result.message + " You can add it later in Settings.")
        askMediaSetupSameAccount()
    end if
end sub

sub findMediaSetupRequests(kind as string)
    showMediaSetupDialog("Sign in to " + kind, "Looking for a request server...", ["Cancel"])
    runMediaSetupTask({op: "seerrFind", synced: msText(msHousehold().seerrUrl), playlistUrl: textValue(m.baseUrl)})
end sub

' The last page, naming every server signed in to so far.
sub showMediaSetupDone()
    store = msStoreRead()
    names = {Plex: msText(m.msSetup.serverName), Emby: msText(m.msSetup.embyName), Jellyfin: msText(m.msSetup.jellyfinName)}
    for each kind in msOthersOn(store)
        if names[kind] = "" then names[kind] = msText(msAccount(store, kind).name)
        if names[kind] = "" then names[kind] = "signed in"
    end for
    m.msSetup.phase = "done"
    if names.Plex <> "" then m.msSetup.phase = "found"
    copy = msSetupDoneCopy(names, msText(m.msSetup.seerrUrl))
    m.msSetup.also = copy.also
    showMediaSetupDialog(copy.title, copy.message, copy.buttons)
end sub

' Emby or Jellyfin is signed in. With Plex signed in too, one more place to look for its request
' server is known now.
sub mediaSetupServerDone(kind as string, name as string)
    m.msSetup[lcase(kind) + "Name"] = name
    if msText(m.msSetup.serverName) <> "" and msText(m.msSetup.seerrUrl) = ""
        m.msSetup.phase = "found"
        findMediaSetupRequests(kind)
    else
        showMediaSetupDone()
    end if
end sub

' Jellyfin's side of the step: the servers on the home network, then the code. A typed address and a
' password are Settings' own screens.
sub onMediaSetupJellyfin(result as object)
    phase = m.msSetup.phase
    title = "Sign in to Jellyfin"
    if phase = "jellyfinFind"
        m.msSetup.servers = []
        buttons = []
        for each server in msArray(result.servers)
            ' As many as the dialog has room for; Settings lists them all.
            if buttons.count() < 4
                m.msSetup.servers.push(server)
                buttons.push(server.name)
            end if
        end for
        message = "Found on your network"
        if buttons.count() = 0 then message = "No Jellyfin server answered on your network. Enter its address instead."
        buttons.append(["Enter Server Address", "Cancel"])
        m.msSetup.phase = "jellyfinServers"
        showMediaSetupDialog(title, message, buttons)
    else if result.op = "embyServer" and not result.ok
        m.msSetup.phase = "failed"
        showMediaSetupDialog(title, result.message + " You can sign in later in Settings.", ["Done"])
    else if result.op = "embyServer" and result.code = invalid
        ' No code to be had from this server: its users are picked in Settings.
        openMediaSetupHub()
    else if result.ok and result.op = "jellyfinCode"
        stopMediaSetupClock()
        mediaSetupServerDone("Jellyfin", msText(result.name))
    else if result.code <> invalid
        if result.server <> invalid then m.msSetup.jellyfinServer = result.server
        m.msSetup.jellyfinCode = result.code
        m.msSetup.codes = msNumber(m.msSetup.codes) + 1
        m.msSetup.tries = 0
        showMediaSetupDialog(title, msJellyfinCodeText(result.code.code), ["Use a Password Instead", "Cancel"])
        startMediaSetupClock()
    else if msText(result.message) <> ""
        ' Out of codes.
        stopMediaSetupClock()
        m.msSetup.phase = "jellyfinCode"
        m.msSetup.jellyfinCode = invalid
        showMediaSetupDialog(title, result.message, ["Use a Password Instead", "Cancel"])
    end if
end sub

sub onMediaSetupJellyfinChoice(phase as string, index as integer)
    servers = 0
    if phase = "jellyfinServers" then servers = m.msSetup.servers.count()
    if index < servers
        m.msSetup.phase = "jellyfinCode"
        m.msSetup.codes = 0
        showMediaSetupDialog("Sign in to Jellyfin", "Connecting...", ["Use a Password Instead", "Cancel"])
        runMediaSetupTask({op: "embyServer", service: "Jellyfin", address: m.msSetup.servers[index].address})
    else if index = servers
        openMediaSetupHub()
    else
        finishMediaServerSetup()
    end if
end sub

sub openMediaSetupHub()
    finishMediaServerSetup()
    openMediaHub("movie", "jellyfin")
end sub

' Emby's side of the step. A request server is added later in Settings, since signing in to it with
' Emby takes the Emby password.
sub onMediaSetupEmby(op as string, result as object)
    if op = "embyPin" and result.ok
        m.msSetup.embyPin = result.pin
        m.msSetup.tries = 0
        showMediaSetupDialog("Sign in to Emby", msEmbyCodeText(result.pin.code), ["Enter Server Address", "Cancel"])
        startMediaSetupClock()
        return
    end if
    ' No message means nobody has entered the code yet.
    if not result.ok and msText(result.message) = "" then return
    stopMediaSetupClock()
    if not result.ok
        m.msSetup.phase = "failed"
        showMediaSetupDialog("Sign in to Emby", result.message + " You can sign in later in Settings.", ["Done"])
    else if type(result.servers) = "roArray"
        m.msSetup.phase = "embyServers"
        m.msSetup.connectUser = msText(result.userId)
        m.msSetup.servers = []
        buttons = []
        for each server in result.servers
            ' As many as the dialog has room for; Settings lists them all.
            if buttons.count() < 5
                m.msSetup.servers.push(server)
                buttons.push(server.name)
            end if
        end for
        buttons.push("Cancel")
        showMediaSetupDialog("Sign in to Emby", "Choose a server", buttons)
    else
        mediaSetupServerDone("Emby", msText(result.name))
    end if
end sub

sub askMediaSetupSameAccount()
    adults = 0
    store = m.userProfileStore
    if type(store) = "roAssociativeArray" and type(store.profiles) = "roArray"
        for each profile in store.profiles
            if userProfileFullAccess(profile.role) then adults++
        end for
    end if
    if not msSetupAsksSameAccount(adults)
        finishMediaServerSetup()
        return
    end if
    m.msSetup.phase = "same"
    copy = msSetupSameAccountCopy(msHasOther(msStoreRead()))
    showMediaSetupDialog(copy.title, copy.message, copy.buttons)
end sub

sub startMediaSetupClock()
    if m.msSetupClock = invalid
        m.msSetupClock = msNewNode("Timer")
        m.msSetupClock.duration = 2
        m.msSetupClock.repeat = true
        m.msSetupClock.observeField("fire", "onMediaSetupTick")
        m.top.appendChild(m.msSetupClock)
    end if
    m.msSetupClock.control = "start"
end sub

sub stopMediaSetupClock()
    if m.msSetupClock <> invalid then m.msSetupClock.control = "stop"
end sub

sub onMediaSetupTick()
    if m.msSetup = invalid or (m.msSetup.pin = invalid and m.msSetup.embyPin = invalid and m.msSetup.jellyfinCode = invalid) then stopMediaSetupClock() : return
    if mediaSetupLeft() then return
    m.msSetup.tries++
    ' Plex codes last about fifteen minutes.
    if m.msSetup.tries > 450
        stopMediaSetupClock()
        finishMediaServerSetup()
        return
    end if
    if m.msSetupTask <> invalid and m.msSetupTask.state = "run" then return
    if m.msSetup.embyPin <> invalid
        ' Emby asks for about five seconds between checks; the clock ticks every two.
        if m.msSetup.tries mod 3 = 0 then runMediaSetupTask({op: "embyPinCheck", pin: m.msSetup.embyPin})
        return
    end if
    if m.msSetup.jellyfinCode <> invalid
        if m.msSetup.tries mod 3 = 0 then runMediaSetupTask({op: "jellyfinCode", server: m.msSetup.jellyfinServer, code: m.msSetup.jellyfinCode, tries: m.msSetup.codes})
        return
    end if
    runMediaSetupTask({op: "pinCheck", pin: m.msSetup.pin})
end sub

sub finishMediaServerSetup()
    stopMediaSetupClock()
    if m.msSetupTask <> invalid
        m.msSetupTask.unobserveField("result")
        m.msSetupTask.cancelRequested = true
        m.msSetupTask = invalid
    end if
    closeMediaSetupDialog()
    m.msSetup = invalid
    msDropUnfinishedSignIn()
    resumePendingVodDeepLink()
end sub
