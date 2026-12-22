' The optional last step of setup (components/MediaServerSetupNavigation.brs), phase by phase:
' intro, Plex PIN, server, request server, same account, and every way out.

sub main()
    offerTests()
    skipTests()
    pinFlowTests()
    embyTests()
    jellyfinTests()
    alsoTests()
    failureTests()
    foundTests()
    sameAccountTests()
    closeTests()
    directTests()
    clockTests()
    profileTests()
    tDone("MediaServerSetupNavigation")
end sub

' ---- The app around the step, stood in for ----

function currentUserSettingsRole() as string
    return m.tRole
end function

function userProfileFullAccess(role as dynamic) as boolean
    return role = "admin" or role = "user"
end function

sub showNotice(text as string)
    m.tNotices.push(text)
end sub

sub handlePendingLaunch()
    m.tResumed = true
end sub

sub resetScene(role = "admin" as string)
    tRegistryReset()
    tNodesReset()
    m.global = invalid
    m.tRole = role
    m.tNotices = []
    m.tResumed = false
    m.pendingLaunch = {kind: "vod"}
    m.accountIdentity = "alice"
    m.baseUrl = "http://playlist.test"
    m.userProfileStore = {profiles: [{role: "admin"}, {role: "user"}, {role: "child"}]}
    m.msSetup = invalid
    m.msSetupDialog = invalid
    m.msSetupTask = invalid
    m.msSetupClock = invalid
    m.top = msNewNode("Scene")
    m.top.dialog = invalid
end sub

function dialog() as dynamic
    return m.msSetupDialog
end function

sub choose(index as integer)
    onMediaSetupChoice(tEvent(m.msSetupDialog, index))
end sub

' Another profile takes over while a server answers: the step was the last one's.
sub profileTests()
    for each late in ["answer", "tick", "press", "close"]
        resetScene()
        m.global = {activeusersession: "one"}
        offerMediaServerSetup()
        startMediaSetupSignIn("Plex")
        answer({op: "pinCreate", ok: true, pin: {id: "1", code: "C"}})
        tCheck(not mediaSetupLeft() and m.msSetup <> invalid, "the step goes on while the profile is the same")
        count = tNodesOf("MediaServerTask").count()
        m.global.activeusersession = "two"
        if late = "answer"
            answer({op: "pinCheck", ok: true})
        else if late = "tick"
            onMediaSetupTick()
        else
            m.msSetup.phase = "found"
            m.msSetup.seerrUrl = "http://requests.test"
            if late = "press" then choose(0) else onMediaSetupClosed(tEvent(m.msSetupDialog, true))
        end if
        tEqual([m.msSetup, m.msSetupDialog, tNodesOf("MediaServerTask").count()], [invalid, invalid, count], "the step ends at the late " + late + ", with nothing asked for the next profile")
    end for
    resetScene()
    offerMediaServerSetup()
    startMediaSetupSignIn("Plex")
    early = m.msSetupTask
    startMediaSetupSignIn("Emby")
    onMediaSetupResult(tEvent(early, {op: "pinCreate", ok: true, pin: {id: "1", code: "C"}}))
    tEqual([m.msSetup.phase, m.msSetup.pin], ["embyPin", invalid], "an answer to a question given up is left alone")
end sub

sub answer(result as object)
    if m.msSetup <> invalid and m.msSetupTask = invalid then runMediaSetupTask({op: result.op})
    onMediaSetupResult(tEvent(m.msSetupTask, result))
end sub

' ---- Tests ----

sub offerTests()
    resetScene()
    tCheck(offerMediaServerSetup(), "offered to an adult on a Roku with no server")
    tCheck(msHousehold().setupOffered = true, "only once per Roku")
    tEqual(dialog().title, "Movies and TV from your own servers", "the intro")
    tEqual(dialog().buttons, ["Sign In to Plex", "Sign In to Emby", "Sign In to Jellyfin", "Skip for Now"], "sign in to any, or skip")
    tCheck(dialog().focused, "focused")
    tCheck(m.top.dialog.isSameNode(dialog()), "shown")
    tEqual(dialog().observers, {buttonSelected: "onMediaSetupChoice", wasClosed: "onMediaSetupClosed"}, "its buttons are heard")
    tEqual(m.msSetup.phase, "intro", "the intro phase")
    tCheck(not offerMediaServerSetup(), "not a second time")
    resetScene()
    msHouseholdWrite({serverName: "Basement"})
    tCheck(offerMediaServerSetup(), "offered to finish on the household's server")
    tEqual(dialog().title, "Sign in to finish", "finish")
    tCheck(instr(1, dialog().message, "Basement") > 0, "naming the server")
    tEqual(dialog().buttons, ["Sign In to Plex", "Skip for Now"], "which is Plex's")
    choose(1)
    tEqual(m.msSetup, invalid, "so its second button skips")
end sub

sub skipTests()
    resetScene("child")
    tCheck(not offerMediaServerSetup(), "never for a child")
    resetScene()
    msStoreWrite({plexToken: "t", serverId: "s", serverUri: "http://plex.test", serverToken: "st"})
    tCheck(not offerMediaServerSetup(), "not once set up")
    resetScene()
    m.global = {profilegateclosed: true}
    tCheck(not offerMediaServerSetup(), "not while the profile gate is closed")
    resetScene()
    offerMediaServerSetup()
    first = dialog()
    choose(3)
    tEqual(m.msSetup, invalid, "Skip for Now ends the step")
    tEqual(m.msSetupDialog, invalid, "the dialog goes")
    tCheck(first.close, "closed")
    tEqual(first.observers, {}, "and no longer heard")
    tEqual(m.top.dialog, invalid, "nothing shown")
    tCheck(m.tResumed, "a waiting deep link carries on")
end sub

sub pinFlowTests()
    resetScene()
    offerMediaServerSetup()
    choose(0)
    tEqual(m.msSetup.phase, "pin", "signing in")
    tEqual(dialog().message, "Contacting Plex...", "while a PIN is made")
    tEqual(m.msSetupTask.request, {op: "pinCreate"}, "a PIN is asked for")
    tEqual(m.msSetupTask.control, "RUN", "at once")
    tEqual(m.msSetupTask.observers.result, "onMediaSetupResult", "its answer is heard")
    answer({op: "pinCreate", ok: true, pin: {id: "4242", code: "MOCK"}})
    tEqual(dialog().message, "On a phone or computer, go to plex.tv/link and enter MOCK", "the code to enter")
    clock = m.msSetupClock
    tEqual([clock.duration, clock.repeat, clock.control], [2, true, "start"], "checked every two seconds")
    tEqual(m.top.children.count(), 1, "the clock is on the scene")
    pinTask = m.msSetupTask
    onMediaSetupTick()
    tEqual(m.msSetupTask.request, {op: "pinCheck", pin: {id: "4242", code: "MOCK"}}, "a tick checks the PIN")
    tCheck(pinTask.cancelRequested, "the PIN task is let go")
    tEqual(pinTask.observers, {}, "and no longer heard")
    m.msSetupTask.state = "run"
    checking = m.msSetupTask
    onMediaSetupTick()
    tCheck(m.msSetupTask.isSameNode(checking), "no second check while one runs")
    answer({op: "pinCheck", ok: false})
    tEqual(m.msSetup.phase, "pin", "not linked yet keeps waiting")
    answer({op: "pinCheck", ok: true, user: "testuser"})
    tEqual(clock.control, "stop", "linked stops the clock")
    tEqual(dialog().message, "Finding your server...", "then finds the server")
    tEqual(m.msSetupTask.request, {op: "plexServers"}, "picked for you")
    msHouseholdWrite({seerrUrl: "http://seerr.test:5055"})
    answer({op: "plexServers", ok: true, name: "Basement"})
    tEqual(m.msSetup.serverName, "Basement", "the server")
    tEqual(m.msSetupTask.request, {op: "seerrFind", synced: "http://seerr.test:5055", playlistUrl: "http://playlist.test"}, "then looks for a request server")
    answer({op: "seerrFind", ok: true, address: "http://seerr.test:5055"})
    tEqual(m.msSetup.phase, "found", "found")
    tEqual(dialog().title, "You're set up", "set up")
    tEqual(dialog().buttons, ["Use It", "Not Now", "Also Sign In to Emby", "Also Sign In to Jellyfin"], "use the request server or not")
    choose(0)
    tEqual(m.msSetup.phase, "seerr", "connecting")
    tEqual(m.msSetupTask.request, {op: "seerrSignIn", address: "http://seerr.test:5055"}, "signed in with the Plex account")
    answer({op: "seerrSignIn", ok: true})
    tEqual(m.msSetup.phase, "same", "two adults are asked about accounts")
    tEqual(dialog().buttons, ["Same Account", "Each Profile Signs In"], "same or each")
end sub

sub stopPlayback()
end sub

function connectionStoreEntry(store as dynamic, id as dynamic) as dynamic
    return invalid
end function

function vodState(value as dynamic) as object
    return []
end function

' What the settings page needs of the app around it.
sub sceneWithHub()
    hub = msNewNode("MediaHub")
    m.top.hub = hub
    m.top.findNode = function(id as string) as dynamic
        return m.hub
    end function
    m.guide = {}
    m.screen = {}
    m.mediaHub = invalid
    m.accountPreferences = {vod: invalid}
    m.registry = {read: function(key as string) as dynamic
        return ""
    end function}
    m.capabilities = {movies: "allowed", series: "allowed"}
    m.connectionStore = {}
    m.selectedConnectionId = ""
    m.apiKey = "fake-playlist-key"
end sub

sub embyTests()
    resetScene()
    offerMediaServerSetup()
    choose(1)
    tEqual(m.msSetup.phase, "embyPin", "signing in to Emby")
    tEqual(m.msSetupTask.request, {op: "embyPin"}, "a code is asked for first")
    tEqual(dialog().buttons, ["Enter Server Address", "Cancel"], "typing is the other way")
    answer({op: "embyPin", ok: true, pin: {code: "48213", deviceId: "client-1"}})
    tEqual(dialog().message, "On a phone or computer, go to emby.media/pin and enter this code: 48213", "the code")
    code = m.msSetupTask
    onMediaSetupTick()
    onMediaSetupTick()
    tCheck(m.msSetupTask.isSameNode(code), "not asked too soon")
    onMediaSetupTick()
    tEqual(m.msSetupTask.request, {op: "embyPinCheck", pin: {code: "48213", deviceId: "client-1"}}, "asked every six seconds")
    answer({op: "embyPinCheck", ok: false, message: ""})
    tEqual(m.msSetup.phase, "embyPin", "still waiting")
    answer({op: "embyPinCheck", ok: true, servers: [{name: "Home Emby"}, {name: "Cabin"}], userId: "c7"})
    tEqual(dialog().buttons, ["Home Emby", "Cabin", "Cancel"], "several servers to pick from")
    tEqual(m.msSetupClock.control, "stop", "the code is done")
    choose(1)
    tEqual(m.msSetupTask.request, {op: "embyJoin", server: {name: "Cabin"}, userId: "c7"}, "the one picked")
    answer({op: "embyJoin", ok: true, name: "Cabin"})
    tCheck(instr(1, dialog().message, "Emby: Cabin") = 1, "set up")
    choose(0)
    tEqual(m.msSetup, invalid, "done")
    ' Only one server joins on its own; a code that ran out says so.
    resetScene()
    offerMediaServerSetup()
    choose(1)
    onMediaSetupEmby("embyPinCheck", {op: "embyPinCheck", ok: false, message: "That code expired. Start again for a new one."})
    tEqual([m.msSetup.phase, dialog().buttons.count()], ["failed", 1], "expired")
    choose(0)
    tEqual(m.msSetup, invalid, "Done ends the step")
    resetScene()
    offerMediaServerSetup()
    choose(1)
    answer({op: "embyPin", ok: false, message: "Could not reach Emby Connect."})
    tEqual(m.msSetup.phase, "failed", "no code")
    resetScene()
    offerMediaServerSetup()
    choose(1)
    answer({op: "embyPin", ok: true, pin: {code: "1", deviceId: "d"}})
    choose(1)
    tEqual(m.msSetup, invalid, "Cancel ends the step")
    resetScene()
    offerMediaServerSetup()
    sceneWithHub()
    choose(1)
    choose(0)
    tEqual([m.msSetup, m.mediaHub.config.open], [invalid, "emby"], "an address is typed in Settings, where the sign-in opens")
end sub

sub jellyfinTests()
    resetScene()
    offerMediaServerSetup()
    choose(2)
    tEqual([m.msSetup.phase, m.msSetupTask.request], ["jellyfinFind", {op: "embyFind", service: "Jellyfin"}], "looks for it at home first")
    tEqual(dialog().buttons, ["Enter Server Address", "Cancel"], "typing is the other way")
    found = [{id: "7c", name: "Home Jellyfin", address: "http://192.168.1.20:8096"}, {id: "8d", name: "Cabin", address: "http://192.168.1.21:8096"}]
    answer({op: "embyFind", ok: true, servers: found})
    tEqual(dialog().buttons, ["Home Jellyfin", "Cabin", "Enter Server Address", "Cancel"], "the ones that answered")
    choose(0)
    tEqual(m.msSetupTask.request, {op: "embyServer", service: "Jellyfin", address: "http://192.168.1.20:8096"}, "the one picked")
    code = {code: "868726", secret: "s1", device: "d1"}
    answer({op: "embyServer", ok: true, server: found[0], users: [], code: code})
    tEqual(dialog().message, "In a signed-in Jellyfin app, open Quick Connect from the user menu and enter 868 726", "its code")
    tEqual(dialog().buttons, ["Use a Password Instead", "Cancel"], "or a password")
    onMediaSetupTick()
    onMediaSetupTick()
    onMediaSetupTick()
    tEqual(m.msSetupTask.request, {op: "jellyfinCode", server: found[0], code: code, tries: 1}, "asked every six seconds")
    answer({op: "jellyfinCode", ok: false, message: ""})
    tEqual(m.msSetup.jellyfinCode, code, "not entered yet")
    answer({op: "jellyfinCode", ok: false, message: "", code: {code: "111222", secret: "s2", device: "d2"}})
    tCheck(instr(1, dialog().message, "111 222") > 0 and m.msSetup.codes = 2, "a new code when one runs out")
    answer({op: "jellyfinCode", ok: true, name: "Home Jellyfin"})
    tEqual(m.msSetupClock.control, "stop", "no more questions")
    tCheck(instr(1, dialog().message, "Jellyfin: Home Jellyfin") = 1, "set up")
    tEqual(dialog().buttons, ["Done", "Also Sign In to Plex", "Also Sign In to Emby"], "and the others offered")
    choose(0)
    tEqual(m.msSetup, invalid, "done")
    ' Out of codes, nobody at home, no answer, and a server without codes.
    resetScene()
    sceneWithHub()
    offerMediaServerSetup()
    choose(2)
    onMediaSetupJellyfin({op: "embyFind", ok: true, servers: []})
    tEqual([dialog().message, dialog().buttons], ["No Jellyfin server answered on your network. Enter its address instead.", ["Enter Server Address", "Cancel"]], "none at home")
    onMediaSetupJellyfinChoice("jellyfinServers", 1)
    tEqual(m.msSetup, invalid, "Cancel ends the step")
    for each late in [{op: "jellyfinCode", ok: false, message: "That code expired."}, {op: "embyServer", ok: true, server: found[0], users: []}]
        resetScene()
        sceneWithHub()
        offerMediaServerSetup()
        startMediaSetupSignIn("Jellyfin")
        answer({op: "embyFind", ok: true, servers: found})
        choose(1)
        answer(late)
        if late.op = "jellyfinCode"
            tEqual(dialog().message, "That code expired.", "says why")
            choose(0)
        end if
        tEqual([m.msSetup, m.mediaHub.config.open], [invalid, "jellyfin"], "a password is typed in Settings")
    end for
    resetScene()
    offerMediaServerSetup()
    choose(2)
    answer({op: "embyFind", ok: true, servers: found})
    choose(1)
    answer({op: "embyServer", ok: false, message: "No Jellyfin server answered at that address. Check it and try again."})
    tEqual([m.msSetup.phase, dialog().buttons], ["failed", ["Done"]], "gone since")
    resetScene()
    sceneWithHub()
    offerMediaServerSetup()
    openMediaSetupHub()
    tEqual(m.mediaHub.config.open, "jellyfin", "where the sign-in opens")
end sub

' Signing in to one server after another from the last page.
sub alsoTests()
    resetScene()
    offerMediaServerSetup()
    m.msSetup.serverName = "Basement"
    findMediaSetupRequests("Plex")
    answer({op: "seerrFind", ok: false, address: ""})
    tEqual(mediaSetupAlsoFrom(), 1, "after Done")
    choose(2)
    tEqual(m.msSetup.phase, "jellyfinFind", "Jellyfin too")
    m.msSetup.phase = "jellyfinCode"
    answer({op: "jellyfinCode", ok: true, name: "Home Jellyfin"})
    tEqual(m.msSetupTask.request.op, "seerrFind", "one more place a request server could be")
    answer({op: "seerrFind", ok: true, address: "http://seerr.test:5055"})
    tEqual(dialog().buttons, ["Use It", "Not Now", "Also Sign In to Emby"], "one left")
    tCheck(instr(1, dialog().message, "Plex: Basement" + chr(10) + "Jellyfin: Home Jellyfin" + chr(10)) = 1, "both named")
    choose(2)
    tEqual(m.msSetup.phase, "embyPin", "and Emby")
    mediaSetupServerDone("Emby", "Home Emby")
    tEqual(dialog().buttons, ["Use It", "Not Now"], "none left")
    tEqual(m.msSetup.phase, "found", "the request server is still offered")
    tEqual(msSetupSameAccountCopy(true).title, "Does everyone use the same media server account?", "asked about them all")
    showMediaSetupDone()
    tEqual(dialog().title, "You're set up", "the last page")
end sub

sub failureTests()
    resetScene()
    offerMediaServerSetup()
    choose(0)
    answer({op: "pinCreate", ok: false, message: "Plex could not be reached."})
    tEqual(m.msSetup.phase, "failed", "failed")
    tEqual(dialog().message, "Plex could not be reached. You can sign in later in Settings.", "with a way on")
    choose(0)
    tEqual(m.msSetup, invalid, "Done ends the step")
    resetScene()
    offerMediaServerSetup()
    choose(0)
    answer({op: "pinCreate", ok: true, pin: {id: "1", code: "C"}})
    answer({op: "pinCheck", ok: true})
    answer({op: "plexServers", ok: false, message: "No Plex server answered."})
    tEqual(dialog().message, "No Plex server answered. You can pick a server later in Settings.", "no server")
    tEqual(m.msSetup.phase, "failed", "failed")
    ' The request server refuses: a notice, then the same-account question.
    resetScene()
    offerMediaServerSetup()
    m.msSetup.phase = "found"
    m.msSetup.seerrUrl = "http://seerr.test:5055"
    choose(0)
    answer({op: "seerrSignIn", ok: false, message: "The server did not accept this Plex account."})
    tEqual(m.tNotices, ["The server did not accept this Plex account. You can add it later in Settings."], "a notice")
    tEqual(m.msSetup.phase, "same", "and on")
    ' Cancel while signing in drops a sign-in that never finished.
    resetScene()
    msStoreOwner("alice")
    msStoreOwnAccount({pendingOwn: true})
    tEqual(msStoreSection(), msOwnSection(), "a profile signing in to its own account")
    offerMediaServerSetup()
    choose(0)
    choose(0)
    tEqual(m.msSetup, invalid, "Cancel ends the step")
    tEqual(msStoreSection(), "AerioTVMedia", "the unfinished sign-in is dropped")
    ' Answers after the step ended change nothing.
    onMediaSetupResult(tEvent(invalid, {op: "pinCreate", ok: true, pin: {id: "1", code: "C"}}))
    tEqual(m.msSetupDialog, invalid, "nothing shown")
    onMediaSetupChoice(tEvent(invalid, 0))
    tEqual(m.msSetup, invalid, "a stale button is ignored")
end sub

sub foundTests()
    resetScene()
    offerMediaServerSetup()
    m.msSetup.serverName = "Basement"
    answer({op: "seerrFind", ok: false, address: ""})
    tEqual(dialog().buttons, ["Done", "Also Sign In to Emby", "Also Sign In to Jellyfin"], "no request server found")
    m.userProfileStore = {profiles: [{role: "admin"}, {role: "child"}]}
    choose(0)
    tEqual(m.msSetup, invalid, "one adult is not asked about accounts")
    resetScene()
    offerMediaServerSetup()
    m.msSetup.phase = "found"
    m.msSetup.seerrUrl = "http://seerr.test:5055"
    choose(1)
    tEqual(m.msSetup.phase, "same", "Not Now goes on to the accounts question")
    resetScene()
    offerMediaServerSetup()
    m.userProfileStore = invalid
    m.msSetup.phase = "found"
    m.msSetup.seerrUrl = ""
    choose(0)
    tEqual(m.msSetup, invalid, "no profiles, no question")
end sub

sub sameAccountTests()
    resetScene()
    msStoreOwner("alice")
    offerMediaServerSetup()
    m.msSetup.phase = "same"
    choose(1)
    household = msHousehold()
    tCheck(household.separate = true, "each profile signs in")
    tEqual(household.main, "AerioTVMedia.owner-alice", "set by this profile")
    tEqual(m.msSetup, invalid, "and done")
    resetScene()
    offerMediaServerSetup()
    m.msSetup.phase = "same"
    choose(0)
    tCheck(msHousehold().separate = false, "everyone uses the same account")
    ' A button from a dialog no longer shown is ignored.
    resetScene()
    offerMediaServerSetup()
    old = dialog()
    showMediaSetupDialog("Other", "x", ["OK"])
    onMediaSetupChoice(tEvent(old, 0))
    tEqual(m.msSetup.phase, "intro", "a stale dialog's button does nothing")
end sub

sub closeTests()
    resetScene()
    offerMediaServerSetup()
    m.msSetup.phase = "found"
    onMediaSetupClosed(tEvent(dialog(), true))
    tEqual(m.msSetup.phase, "same", "Back on the found page goes on to the accounts question")
    onMediaSetupClosed(tEvent(dialog(), true))
    tEqual(m.msSetup, invalid, "Back elsewhere ends the step")
    onMediaSetupClosed(tEvent(invalid, true))
    tEqual(m.msSetupDialog, invalid, "nothing open")
    resetScene()
    offerMediaServerSetup()
    other = msNewNode("AerioDialog")
    onMediaSetupClosed(tEvent(other, true))
    tEqual(m.msSetup.phase, "intro", "another dialog closing changes nothing")
    m.top.dialog = other
    closeMediaSetupDialog()
    tCheck(m.top.dialog.isSameNode(other), "another dialog on screen is left alone")
end sub

sub directTests()
    ' Each step on its own: a new task lets the old one go, the question needs two adults, and
    ' finishing tidies everything.
    resetScene()
    offerMediaServerSetup()
    runMediaSetupTask({op: "pinCreate"})
    first = m.msSetupTask
    runMediaSetupTask({op: "plexServers"})
    tCheck(first.cancelRequested, "the earlier task is cancelled")
    tEqual(m.msSetupTask.request.op, "plexServers", "the new one runs")
    askMediaSetupSameAccount()
    tEqual(m.msSetup.phase, "same", "two adults are asked")
    m.userProfileStore = {profiles: [{role: "admin"}]}
    askMediaSetupSameAccount()
    tEqual(m.msSetup, invalid, "one adult finishes")
    finishMediaServerSetup()
    tEqual([m.msSetup, m.msSetupDialog, m.msSetupTask], [invalid, invalid, invalid], "finishing twice is fine")
end sub

sub clockTests()
    resetScene()
    offerMediaServerSetup()
    choose(0)
    answer({op: "pinCreate", ok: true, pin: {id: "1", code: "C"}})
    clock = m.msSetupClock
    startMediaSetupClock()
    tEqual(tNodesOf("Timer").count(), 1, "one clock")
    m.msSetup.tries = 450
    m.msSetupTask.state = "run"
    setup = m.msSetup
    onMediaSetupTick()
    tEqual(setup.tries, 451, "counted")
    tEqual(m.msSetup, invalid, "after about fifteen minutes the code is given up on")
    tEqual(clock.control, "stop", "the clock stops")
    m.msSetup = {phase: "pin"}
    clock.control = "start"
    onMediaSetupTick()
    tEqual(clock.control, "stop", "no PIN, no checks")
    m.msSetup = invalid
    clock.control = "start"
    onMediaSetupTick()
    tEqual(clock.control, "stop", "no step, no checks")
    stopMediaSetupClock()
    m.msSetupClock = invalid
    stopMediaSetupClock()
    tCheck(true, "stopping with no clock is fine")
end sub
