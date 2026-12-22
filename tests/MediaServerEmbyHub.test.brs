' Emby in the media server settings (components/MediaServerEmbyHub.brs): the section, the three ways
' to sign in, its libraries, and passwords that are never kept.

sub main()
    sectionTests()
    settingTests()
    startTests()
    codeTests()
    addressTests()
    passwordTests()
    libraryTests()
    requestServerTests()
    jellyfinSectionTests()
    jellyfinSignInTests()
    tDone("MediaServerEmbyHub")
end sub

' ---- The hub around it, stood in for ----

sub runTask(slot as string, request as object)
    task = msNewNode("MediaServerTask")
    task.request = request
    m.tasks[slot] = task
    m.tRun.push(request)
end sub

sub openPicker(mode as string, title as string, items as object, focusAt as integer)
    m.pickerMode = mode
    m.tPicker = {mode: mode, title: title, items: items, at: focusAt}
    m.categoryPicker.visible = true
end sub

sub askText(title as string, value as string, callback as string)
    m.tAsked = {title: title, callback: callback}
end sub

function takeText() as string
    return m.tTyped
end function

sub setActions(actions as object)
    m.actionList = actions
end sub

sub showSettings()
    m.tShown++
    stopEmbyCode()
    m.pageNote.text = ""
end sub

sub resetHub(store as object)
    tRegistryReset()
    tNodesReset()
    if store.count() > 0 then msStoreWrite(store)
    m.store = msStoreRead()
    m.view = "settings"
    m.tasks = {}
    m.tRun = []
    m.tShown = 0
    m.tPicker = invalid
    m.tAsked = invalid
    m.tTyped = ""
    m.categoryPicker = {visible: false}
    m.categoryList = {itemFocused: 1}
    m.pickerMode = ""
    m.pageNote = {text: ""}
    m.pinClock = {control: ""}
    m.actions = msNewNode("LabelList")
    m.secretDialog = invalid
    m.embySections = invalid
    m.jellyfinSections = invalid
    m.jellyfinCode = invalid
    m.signingInto = invalid
    m.embyPin = invalid
    m.embyReconnecting = false
    m.tScene = {dialog: invalid}
    m.top = {scene: m.tScene, getScene: function() as object
        return m.scene
    end function}
end sub

function embyStore() as object
    return {clientId: "client-1", emby: {id: "8d3c", name: "Home Emby", address: "http://192.168.1.20:8096", token: "token-secret", userId: "user-1", userName: "alex"}}
end function

function labels(items as object) as object
    out = []
    for each item in items
        out.push(item.label)
    end for
    return out
end function

function lastRun() as object
    return m.tRun[m.tRun.count() - 1]
end function

' Picks the row with an id from the list on screen.
sub pick(id as string)
    for each item in m.tPicker.items
        if item.id = id
            m.categoryPicker.visible = false
            onEmbyPicked(m.tPicker.mode, item)
            return
        end if
    end for
    tCheck(false, "a row to pick: " + id)
end sub

' ---- The section ----

sub sectionTests()
    resetHub({})
    tEqual(embySettingLines(m.store), ["", "Emby", "Browse and play your Emby libraries in AerioTV."], "what it is for")
    tEqual(labels(embySettingActions(m.store)), ["Sign In to Emby"], "one button")
    tEqual(embyLibraryActions(m.store), [], "no libraries")
    tEqual(m.tRun.count(), 0, "and nothing asked")
    tEqual([plexActionLabel(m.store, "Sign Out"), plexActionLabel(m.store, "Change Server")], ["Sign Out", "Change Server"], "Plex's buttons read as they did")
    resetHub(embyStore())
    tEqual(embySettingLines(m.store), ["", "Emby", "Signed in as alex", "Home Emby · Home network"], "who and where")
    tEqual(labels(embySettingActions(m.store)), ["Sign Out of Emby", "Reconnect to Emby", "Change Emby Server"], "its buttons")
    ' The per-profile setting names every server only while Emby is signed in.
    tEqual([msSeparateLabel({plexToken: "t"}, true), msSeparateLabel({plexToken: ""}, false)], ["Separate Plex account for each profile: On", "Separate Plex account for each profile: Off"], "without Emby it reads as it did")
    for each token in ["t", ""]
        store = embyStore()
        store.plexToken = token
        tEqual([msSeparateLabel(store, true), msSeparateLabel(store, false)], ["Separate media server account for each profile: On", "Separate media server account for each profile: Off"], "with Emby, with Plex or without")
    end for
    named = []
    for each label in ["Sign Out", "Reconnect", "Choose Server", "Change Server", "Other"]
        named.push(plexActionLabel(m.store, label))
    end for
    tEqual(named, ["Sign Out of Plex", "Reconnect to Plex", "Choose Plex Server", "Change Plex Server", "Other"], "beside Emby's, Plex's say whose they are")
end sub

sub settingTests()
    store = embyStore()
    store.append({seerrUrl: "http://seerr.test:5055", seerrCookie: "c", seerrKind: "Emby", watchlist: [{kind: "movie", title: "Arrival"}], embyHidden: {a: 1}, pendingReports: [{server: "emby-8d3c", key: "emby-8d3c:1"}]})
    resetHub(store)
    tCheck(onEmbySetting("embySignout", {}), "one of Emby's buttons")
    store = msStoreRead()
    tCheck(not msHasAccount(store, "Emby") and store.embyHidden = invalid, "signed out")
    tCheck(msTime(store.embyAt) > 0, "and when, so an older sign-in stays away")
    tEqual([store.seerrUrl, store.seerrKind, store.watchlist, store.pendingReports], ["", invalid, [], []], "what came with it goes")
    tEqual(instr(1, FormatJson(store), "token-secret"), 0, "no token is left")
    tCheck(m.tShown = 1, "the page is drawn again")
    tCheck(not onEmbySetting("signin", {}), "Plex's button is not one of these")
    ' Beside Plex, only Emby's own part goes.
    store = embyStore()
    store.append({plexToken: "t", serverId: "s", serverUri: "u", serverToken: "st", seerrUrl: "http://seerr.test:5055", seerrCookie: "c", watchlist: [{kind: "movie", title: "Arrival"}]})
    resetHub(store)
    onEmbySetting("embySignout", {})
    store = msStoreRead()
    tEqual([store.plexToken, store.seerrCookie, store.watchlist.count()], ["t", "c", 1], "Plex's stay")
    ' Reconnect asks Emby and says how it went.
    resetHub(embyStore())
    onEmbySetting("embyReconnect", {})
    tEqual([m.pageNote.text, lastRun().op], ["Connecting...", "embySections"], "asked")
    onEmbyResult("embySections", {op: "embySections", ok: true, sections: []})
    tEqual(m.pageNote.text, "Connected", "there")
    onEmbySetting("embyReconnect", {})
    onEmbyResult("embySections", {op: "embySections", ok: false, sections: []})
    tEqual(m.pageNote.text, "Could not reach Home Emby. Check that it is on, then try again.", "not there")
end sub

' ---- Signing in ----

sub startTests()
    tEqual(labels(embyStartItems([], true)), ["Sign In with Emby Connect", "Enter Server Address", "Looking on your network..."], "a code first, since typing is slow")
    resetHub({})
    onEmbySetting("embySignin", {})
    tEqual([m.tPicker.mode, lastRun().op], ["embyStart", "embyFind"], "looks for servers while it asks")
    onEmbyResult("embyFind", {op: "embyFind", ok: true, servers: [{id: "8d3c", name: "Home Emby", address: "http://192.168.1.20:8096"}]})
    tEqual(labels(m.tPicker.items), ["Sign In with Emby Connect", "Enter Server Address", "Home Emby  ·  Found on your network"], "found")
    tEqual(m.tPicker.at, 1, "the focus stays put")
    pick("found")
    tEqual(lastRun(), {op: "embyServer", address: "http://192.168.1.20:8096"}, "no typing needed")
    ' Found too late: the list is gone.
    m.tPicker = invalid
    onEmbyResult("embyFind", {op: "embyFind", ok: true, servers: []})
    tEqual(m.tPicker, invalid, "it does not come back")
    m.view = "browse"
    onEmbyResult("embyServer", {op: "embyServer", ok: false, message: "x"})
    tEqual(m.pageNote.text, "Connecting...", "nor after leaving the page")
end sub

sub codeTests()
    resetHub({})
    startEmbySignIn()
    pick("connect")
    tEqual(lastRun(), {op: "embyPin"}, "a code is asked for")
    pin = {code: "48213", deviceId: "client-1"}
    onEmbyResult("embyPin", {op: "embyPin", ok: true, pin: pin})
    tEqual(m.pageNote.text, msEmbyCodeText("48213"), "shown")
    tEqual(msEmbyCodeText("1"), "On a phone or computer, go to emby.media/pin and enter this code: 1", "in the other apps' words")
    tEqual(m.pinClock.control, "start", "and waited for")
    count = m.tRun.count()
    tCheck(onEmbyCodeTick(), "Emby's tick")
    tEqual(m.tRun.count(), count, "not asked at once")
    onEmbyCodeTick()
    tEqual(lastRun(), {op: "embyPinCheck", pin: pin}, "asked every other tick")
    m.tasks.embyPin.state = "run"
    count = m.tRun.count()
    onEmbyCodeTick()
    onEmbyCodeTick()
    tEqual(m.tRun.count(), count, "never twice at once")
    onEmbyResult("embyPin", {op: "embyPinCheck", ok: false, message: ""})
    tCheck(m.embyPin <> invalid, "not entered yet")
    onEmbyResult("embyPin", {op: "embyPinCheck", ok: true, servers: [{name: "Home Emby", id: "1"}, {name: "Cabin", id: "2"}], userId: "c7"})
    tEqual(labels(m.tPicker.items), ["Home Emby", "Cabin"], "several servers")
    tEqual(m.pinClock.control, "stop", "the code is done with")
    pick("server")
    tEqual([lastRun().op, lastRun().server.name, lastRun().userId], ["embyJoin", "Home Emby", "c7"], "the one picked is joined")
    onEmbyResult("embyJoin", {op: "embyJoin", ok: true, name: "Home Emby"})
    tEqual(m.pageNote.text, "Connected", "signed in")
    ' One server is joined by the check itself.
    m.embyPin = pin
    onEmbyCode({op: "embyPinCheck", ok: true, name: "Home Emby"})
    tEqual([m.embyPin, m.pageNote.text], [invalid, "Connected"], "signed in at once")
    onEmbyCode({op: "embyPinCheck", ok: false, message: "late"})
    tEqual(m.pageNote.text, "Connected", "a late answer changes nothing")
    m.embyPin = pin
    onEmbyCode({op: "embyPinCheck", ok: false, message: "That code expired. Start again for a new one."})
    tEqual([m.embyPin, m.pageNote.text], [invalid, "That code expired. Start again for a new one."], "expired")
    onEmbyCode({op: "embyPin", ok: false, message: "Could not reach Emby Connect."})
    tEqual(m.pageNote.text, "Could not reach Emby Connect.", "no code to be had")
    tCheck(not onEmbyCodeTick(), "without a code the tick is Plex's")
    m.embyPin = pin
    m.view = "browse"
    onEmbyCodeTick()
    tEqual(m.embyPin, invalid, "leaving the page stops waiting")
end sub

sub addressTests()
    resetHub({})
    startEmbySignIn()
    pick("address")
    tEqual(m.tAsked.callback, "onEmbyAddress", "typed")
    m.tTyped = "192.168.1.20"
    onEmbyAddress()
    tEqual(lastRun(), {op: "embyServer", address: "192.168.1.20"}, "asked who is there")
    onEmbyResult("embyServer", {op: "embyServer", ok: false, message: "No Emby server answered at that address. Check it and try again."})
    tEqual(m.pageNote.text, "No Emby server answered at that address. Check it and try again.", "nobody")
    count = m.tRun.count()
    m.tTyped = ""
    onEmbyAddress()
    tEqual(m.tRun.count(), count, "cancelled")
    askEmbyServer("x")
    server = {id: "8d3c", name: "Home Emby", address: "http://192.168.1.20:8096"}
    onEmbyServer({ok: true, server: server, users: [{id: "1", name: "alex", hasPassword: true}, {id: "2", name: "kids", hasPassword: false}]})
    tEqual(labels(m.tPicker.items), ["alex  ·  Password needed", "kids  ·  No password", "Another User"], "its users")
    onEmbyPicked("embyUsers", m.tPicker.items[1])
    tEqual(lastRun(), {op: "embySignIn", server: server, userName: "kids", password: ""}, "no password, no question")
    onEmbyPicked("embyUsers", m.tPicker.items[0])
    tCheck(m.secretDialog <> invalid and instr(1, m.secretDialog.title, "alex") > 0, "a password is asked for")
    pick("another")
    tEqual(m.tAsked.callback, "onEmbyName", "or a name typed")
    m.tTyped = "guest"
    onEmbyName()
    tEqual(m.embyUser, "guest", "and then its password")
    ' A server that hides its users.
    m.tAsked = invalid
    onEmbyServer({ok: true, server: server, users: []})
    tEqual(m.tAsked.callback, "onEmbyName", "signs in by name")
    askEmbyName()
    tEqual(m.tAsked.title, "User Name", "which it asks for")
end sub

' ---- Passwords ----

sub passwordTests()
    resetHub({})
    m.embyServer = {id: "8d3c", name: "Home Emby", address: "http://192.168.1.20:8096"}
    askEmbyPassword("alex")
    dialog = m.secretDialog
    tEqual([dialog.textEditBox.secureMode, dialog.textEditBox.voiceEnabled], [true, false], "hidden, and never spoken")
    tCheck(m.tScene.dialog.isSameNode(dialog), "on screen")
    dialog.text = " pa ss "
    dialog.buttonSelected = 0
    onEmbyPassword()
    tEqual(lastRun().password, " pa ss ", "sent as typed")
    tEqual([dialog.text, dialog.close, m.secretDialog], ["", true, invalid], "and the keyboard forgets it")
    tCheck(m.tasks.embySignIn <> invalid, "on its way")
    onEmbyResult("embySignIn", {op: "embySignIn", ok: false, message: "Emby did not accept that name and password. Check them and try again."})
    tEqual(m.tasks.embySignIn, invalid, "the task that carried it is let go")
    tCheck(left(m.pageNote.text, 19) = "Emby did not accept", "refused")
    sendEmbySignIn("alex", "right")
    onEmbyResult("embySignIn", {op: "embySignIn", ok: true, name: "Home Emby"})
    tEqual(m.pageNote.text, "Connected", "accepted")
    tEqual(instr(1, FormatJson(msStoreRead()), "right"), 0, "never kept")
    askSecret("x", "onEmbyPassword")
    m.secretDialog.buttonSelected = 1
    m.secretDialog.text = "typed"
    count = m.tRun.count()
    onEmbyPassword()
    tEqual(m.tRun.count(), count, "cancelled")
    tEqual(takeSecret(), invalid, "nothing open, nothing typed")
end sub

' ---- Libraries ----

sub libraryTests()
    resetHub(embyStore())
    tEqual(embyLibraryActions(m.store), [], "not listed yet")
    tEqual(lastRun(), {op: "embySections"}, "asked for")
    onEmbyResult("embySections", {op: "embySections", ok: true, sections: [{id: "lib-movies", title: "Movies", kind: "movie"}, {id: "lib-shows", title: "TV Shows", kind: "show"}]})
    tEqual(m.pageNote.text, "", "without a word")
    actions = embyLibraryActions(m.store)
    tEqual(labels(actions), ["Emby Movies: " + msOnOff(true), "Emby TV Shows: " + msOnOff(true)], "all on")
    onEmbySetting("embyLibrary", actions[0])
    tEqual(msAccount(msStoreRead(), "Emby").libraries, ["lib-shows"], "one off")
    tEqual(labels(embyLibraryActions(m.store))[0], "Emby Movies: " + msOnOff(false), "says so")
    onEmbySetting("embyLibrary", actions[0])
    tCheck(msAccount(msStoreRead(), "Emby").libraries = invalid, "all on is kept as nothing at all")
    tCheck(m.embySections <> invalid, "the list is not asked for again")
    forgetEmbyLists()
    tEqual(m.embySections, invalid, "until the server changes")
    embyConnected()
    tEqual(m.pageNote.text, "Connected", "drawn again")
end sub

' ---- The request server ----

sub requestServerTests()
    store = embyStore()
    store.append({seerrUrl: "http://seerr.test:5055", seerrCookie: "", seerrKind: "Emby"})
    resetHub(store)
    onEmbySetting("seerrEmby", {})
    m.secretDialog.text = "pass"
    m.secretDialog.buttonSelected = 0
    onSeerrPassword()
    tEqual(lastRun(), {op: "seerrSignIn", address: "http://seerr.test:5055", kind: "Emby", password: "pass"}, "signed in again with the Emby password")
    count = m.tRun.count()
    onSeerrPassword()
    tEqual(m.tRun.count(), count, "cancelled")
end sub

' ---- Jellyfin, by the same screens ----

function jellyfinStore() as object
    return {clientId: "client-1", jellyfin: {id: "7c1d", name: "Home Jellyfin", address: "http://192.168.1.20:8096", token: "token-secret", userId: "a001", userName: "alex"}}
end function

sub jellyfinSectionTests()
    tEqual([hubKind("embyStart"), hubKind("jellyfinCode"), hubKind("plex"), hubKind("")], ["Emby", "Jellyfin", "", ""], "whose it is")
    tEqual([hubRequest("embyFind", "Emby"), hubRequest("embyFind", "Jellyfin")], [{op: "embyFind"}, {op: "embyFind", service: "Jellyfin"}], "Emby's requests are as they were")
    resetHub({})
    tEqual(embySettingLines(m.store, "Jellyfin"), ["", "Jellyfin", "Browse and play your Jellyfin libraries in AerioTV."], "what it is for")
    tEqual(labels(embySettingActions(m.store, "Jellyfin")), ["Sign In to Jellyfin"], "one button")
    resetHub(jellyfinStore())
    tEqual(embySettingLines(m.store, "Jellyfin"), ["", "Jellyfin", "Signed in as alex", "Home Jellyfin · Home network"], "who and where")
    tEqual(labels(embySettingActions(m.store, "Jellyfin")), ["Sign Out of Jellyfin", "Reconnect to Jellyfin", "Change Jellyfin Server"], "its buttons")
    tEqual([plexActionLabel(m.store, "Sign Out"), msSeparateLabel(m.store, true)], ["Sign Out of Plex", "Separate media server account for each profile: On"], "Plex's buttons say whose they are")
    embyLibraryActions(m.store, "Jellyfin")
    tEqual(lastRun(), {op: "embySections", service: "Jellyfin"}, "its libraries are asked for")
    onEmbyResult("jellyfinSections", {op: "embySections", ok: true, sections: [{id: "b001", title: "Movies", kind: "movie"}, {id: "b002", title: "Shows", kind: "show"}]})
    actions = embyLibraryActions(m.store, "Jellyfin")
    tEqual(labels(actions), ["Jellyfin Movies: On", "Jellyfin Shows: On"], "one switch each")
    onEmbySetting("jellyfinLibrary", actions[0])
    tEqual(msAccount(msStoreRead(), "Jellyfin").libraries, ["b002"], "one off")
    onEmbySetting("jellyfinReconnect", {})
    onEmbyResult("jellyfinSections", {op: "embySections", ok: false, sections: []})
    tEqual(m.pageNote.text, "Could not reach Home Jellyfin. Check that it is on, then try again.", "not there")
    store = jellyfinStore()
    store.emby = embyStore().emby
    store.append({seerrUrl: "http://seerr.test:5055", seerrCookie: "c", seerrKind: "Emby"})
    resetHub(store)
    onEmbySetting("jellyfinSignout", {})
    store = msStoreRead()
    tEqual([store.jellyfin, msHasAccount(store, "Emby"), store.seerrCookie], [invalid, true, "c"], "only Jellyfin's part goes")
    tCheck(msTime(store.jellyfinAt) > 0, "and when")
    onEmbySetting("seerrJellyfin", {})
    tEqual(m.secretDialog.title, "Jellyfin Password. It is sent to the request server once and never kept.", "the request server's sign-in")
    m.secretDialog.text = "pass"
    m.secretDialog.buttonSelected = 0
    onSeerrPassword()
    tEqual(lastRun(), {op: "seerrSignIn", address: "http://seerr.test:5055", kind: "Jellyfin", password: "pass"}, "with the Jellyfin account")
    askSeerrPassword("http://other.test", "Emby")
    tEqual([m.seerrAddress, m.seerrVia], ["http://other.test", "Emby"], "whichever it uses")
end sub

sub jellyfinSignInTests()
    server = {id: "7c1d", name: "Home Jellyfin", address: "http://192.168.1.20:8096"}
    resetHub({})
    onEmbySetting("jellyfinSignin", {})
    tEqual(labels(m.tPicker.items), ["Enter Server Address", "Looking on your network..."], "no Emby Connect")
    tEqual([m.tPicker.mode, m.tPicker.title, lastRun()], ["jellyfinStart", "Sign In to Jellyfin", {op: "embyFind", service: "Jellyfin"}], "looks at home")
    onEmbyResult("jellyfinFind", {op: "embyFind", ok: true, servers: []})
    tEqual(m.pageNote.text, "No Jellyfin server answered on your network. Enter its address instead.", "nobody")
    onEmbyResult("jellyfinFind", {op: "embyFind", ok: true, servers: [server]})
    pick("found")
    tEqual(lastRun(), {op: "embyServer", service: "Jellyfin", address: server.address}, "the one found")
    startEmbySignIn("Jellyfin")
    pick("address")
    tCheck(instr(1, m.tAsked.title, "https://jellyfin.example.com") > 0, "or typed")
    m.tTyped = "192.168.1.20"
    onEmbyAddress()
    tEqual(lastRun(), {op: "embyServer", service: "Jellyfin", address: "192.168.1.20"}, "asked who is there")
    code = {code: "868726", secret: "code-secret", device: "d1"}
    onEmbyResult("jellyfinServer", {op: "embyServer", ok: true, server: server, users: [], code: code})
    tEqual(m.pageNote.text, "In a signed-in Jellyfin app, open Quick Connect from the user menu and enter 868 726", "its code")
    tEqual([labels(m.actionList), m.pinClock.control], [["Use a Password Instead", "Cancel"], "start"], "and two ways on")
    tCheck(instr(1, FormatJson(m.actionList) + m.pageNote.text + FormatJson(msStoreRead()), "code-secret") = 0, "the secret is never shown nor stored")
    count = m.tRun.count()
    tCheck(onEmbyCodeTick(), "its tick")
    tEqual(m.tRun.count(), count, "not at once")
    onEmbyCodeTick()
    tEqual(lastRun(), {op: "jellyfinCode", server: server, code: code, tries: 1}, "asked every other tick")
    m.tasks.jellyfinCode.state = "run"
    count = m.tRun.count()
    onEmbyCodeTick()
    onEmbyCodeTick()
    tEqual(m.tRun.count(), count, "never twice at once")
    onEmbyResult("jellyfinCode", {op: "jellyfinCode", ok: false, message: ""})
    tCheck(m.jellyfinCode <> invalid, "not entered yet")
    onEmbyResult("jellyfinCode", {op: "jellyfinCode", ok: false, message: "", code: {code: "111222", secret: "x", device: "d2"}})
    tEqual([m.jellyfinCode.tries, right(m.pageNote.text, 7)], [2, "111 222"], "a new code")
    ' A password instead.
    onEmbySetting("jellyfinPassword", {})
    tEqual([m.jellyfinCode, lastRun()], [invalid, {op: "embyServer", service: "Jellyfin", address: server.address, password: true}], "the code is given up")
    onEmbyResult("jellyfinServer", {op: "embyServer", ok: true, server: server, users: [{id: "a001", name: "alex", hasPassword: true}]})
    tEqual([m.tPicker.mode, labels(m.tPicker.items)], ["jellyfinUsers", ["alex  ·  Password needed", "Another User"]], "its users")
    pick("user")
    m.secretDialog.text = "p"
    m.secretDialog.buttonSelected = 0
    onEmbyPassword()
    tEqual(lastRun(), {op: "embySignIn", service: "Jellyfin", server: server, userName: "alex", password: "p"}, "signed in to Jellyfin")
    onEmbyResult("jellyfinSignIn", {op: "embySignIn", ok: true, name: "Home Jellyfin"})
    tEqual([m.pageNote.text, m.tasks.jellyfinSignIn], ["Connected", invalid], "and the password let go")
    ' Out of codes, approved, approved late, and leaving.
    onEmbyServer({ok: true, server: server, users: [], code: code}, "Jellyfin")
    onJellyfinCode({op: "jellyfinCode", ok: false, message: "That code expired.", server: server, users: []})
    tEqual([m.pageNote.text, m.jellyfinCode, m.tAsked.callback], ["That code expired.", invalid, "onEmbyName"], "on to a password, saying why")
    showEmbyUsers({server: server, users: [{id: "a001", name: "alex", hasPassword: false}]}, "Jellyfin")
    tEqual(m.tPicker.items[0].label, "alex  ·  No password", "its users")
    m.jellyfinCode = {server: server, tries: 0}
    showJellyfinCode(code)
    onJellyfinCode({op: "jellyfinCode", ok: true, name: "Home Jellyfin"})
    tEqual([m.pageNote.text, m.jellyfinCode, m.pinClock.control], ["Connected", invalid, "stop"], "signed in")
    onJellyfinCode({op: "jellyfinCode", ok: false, message: "late"})
    tEqual(m.pageNote.text, "Connected", "a late answer changes nothing")
    tCheck(not leaveJellyfinCode(), "Back is the page's own again")
    m.jellyfinCode = {server: server, tries: 0}
    showJellyfinCode(code)
    tCheck(leaveJellyfinCode(), "Back leaves the code")
    tEqual(m.jellyfinCode, invalid, "for the settings")
    m.jellyfinCode = {server: server, tries: 0}
    showJellyfinCode(code)
    onEmbySetting("jellyfinCancel", {})
    tEqual(m.jellyfinCode, invalid, "so does Cancel")
end sub
