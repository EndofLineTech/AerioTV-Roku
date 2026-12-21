' The optional last step of setup: "Movies and TV from your own servers". One Plex sign-in, the
' server picked for you, and the request server found without typing; or Emby, with an Emby Connect
' code. Skip for Now always works.

' Shown once per Roku, after phone setup's profiles. Returns false when there is nothing to show.
function offerMediaServerSetup() as boolean
    if userProfileGateClosed() then return false
    msStoreOwner(textValue(m.accountIdentity))
    household = msHousehold()
    stepName = msSetupStep(currentUserSettingsRole(), msConfigured(), household.setupOffered = true, msText(household.serverName))
    if stepName = "skip" then return false
    msHouseholdWrite({setupOffered: true})
    m.msSetup = {phase: "intro", emby: stepName = "offer"}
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
    index = event.getData()
    phase = m.msSetup.phase
    if phase = "intro"
        if index = 0
            m.msSetup.phase = "pin"
            showMediaSetupDialog("Sign in to Plex", "Contacting Plex...", ["Cancel"])
            runMediaSetupTask({op: "pinCreate"})
        else if index = 1 and m.msSetup.emby
            m.msSetup.phase = "embyPin"
            showMediaSetupDialog("Sign in to Emby", "Contacting Emby Connect...", ["Enter Server Address", "Cancel"])
            runMediaSetupTask({op: "embyPin"})
        else
            finishMediaServerSetup()
        end if
    else if phase = "embyPin" and index = 0
        ' Typing an address, finding a server at home and picking a user are Settings' own screens.
        finishMediaServerSetup()
        openMediaHub("movie", "emby")
    else if phase = "embyServers" and index < m.msSetup.servers.count()
        m.msSetup.phase = "embyJoin"
        showMediaSetupDialog("Sign in to Emby", "Connecting...", ["Cancel"])
        runMediaSetupTask({op: "embyJoin", server: m.msSetup.servers[index], userId: m.msSetup.connectUser})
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

sub onMediaSetupClosed(event as object)
    if m.msSetupDialog = invalid then return
    if not m.msSetupDialog.isSameNode(event.getRoSGNode()) then return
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
    task.control = "RUN"
    m.msSetupTask = task
end sub

sub onMediaSetupResult(event as object)
    if m.msSetup = invalid then return
    result = event.getData()
    op = result.op
    if left(op, 4) = "emby"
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
        showMediaSetupDialog("Sign in to Plex", "Looking for a request server...", ["Cancel"])
        runMediaSetupTask({op: "seerrFind", synced: msText(msHousehold().seerrUrl), playlistUrl: textValue(m.baseUrl)})
    else if op = "seerrFind"
        m.msSetup.phase = "found"
        m.msSetup.seerrUrl = msText(result.address)
        copy = msSetupFoundCopy(m.msSetup.serverName, m.msSetup.seerrUrl)
        showMediaSetupDialog(copy.title, copy.message, copy.buttons)
    else if op = "seerrSignIn"
        if not result.ok then showNotice(result.message + " You can add it later in Settings.")
        askMediaSetupSameAccount()
    end if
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
        m.msSetup.phase = "done"
        showMediaSetupDialog("You're set up", "Emby: " + msText(result.name) + chr(10) + "You can add a request server later in Settings.", ["Done"])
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
    copy = msSetupSameAccountCopy()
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
    if m.msSetup = invalid or (m.msSetup.pin = invalid and m.msSetup.embyPin = invalid) then stopMediaSetupClock() : return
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
