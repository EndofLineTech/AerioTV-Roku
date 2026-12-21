' Emby in the media server settings, for MediaHub: the section's lines and buttons, signing in with
' an Emby Connect code, a server on the home network or a typed address, and its libraries. The
' lists and keyboards are the hub's own.

' ---- The section ----

function embySettingLines(store as object) as object
    if not msHasEmby(store) then return ["", "Emby", "Browse and play your Emby libraries in AerioTV."]
    emby = msEmby(store)
    return ["", "Emby", "Signed in as " + msText(emby.userName), msEmbyName(msText(emby.name)) + " · " + msEmbyRoute(msText(emby.address))]
end function

function embySettingActions(store as object) as object
    if not msHasEmby(store) then return [{label: "Sign In to Emby", id: "embySignin"}]
    return [{label: "Sign Out of Emby", id: "embySignout"}, {label: "Reconnect to Emby", id: "embyReconnect"}, {label: "Change Emby Server", id: "embySignin"}]
end function

' One switch for each library, once Emby has listed them. Asks for the list the first time.
function embyLibraryActions(store as object) as object
    out = []
    if not msHasEmby(store) then return out
    if m.embySections = invalid
        runTask("embySections", {op: "embySections"})
        return out
    end if
    for each section in m.embySections
        on = msEmbyViewsOn([section], msEmby(store).libraries).count() = 1
        out.push({label: "Emby " + section.title + ": " + msOnOff(on), id: "embyLibrary", section: section.id})
    end for
    return out
end function

' Plex's buttons say whose they are only while Emby has the same ones.
function plexActionLabel(store as object, label as string) as string
    if not msHasEmby(store) then return label
    if label = "Sign Out" then return "Sign Out of Plex"
    if label = "Reconnect" then return "Reconnect to Plex"
    if label = "Choose Server" then return "Choose Plex Server"
    if label = "Change Server" then return "Change Plex Server"
    return label
end function

' The per-profile setting. With Emby signed in it covers every media server, so it no longer names
' Plex alone. The same words on the other AerioTV apps.
function msSeparateLabel(store as object, on as boolean) as string
    if msHasEmby(store) then return "Separate media server account for each profile: " + msOnOff(on)
    return "Separate Plex account for each profile: " + msOnOff(on)
end function

' True when the button was one of these.
function onEmbySetting(id as string, action as dynamic) as boolean
    if id = "embySignin"
        startEmbySignIn()
    else if id = "embySignout"
        m.store = msStoreRead()
        m.store = msStoreWrite(msSignOutChanges(m.store, "Emby", msTime(CreateObject("roDateTime").asSeconds()) * 1000))
        forgetEmbyLists()
        showSettings()
    else if id = "embyReconnect"
        m.pageNote.text = "Connecting..."
        m.embyReconnecting = true
        runTask("embySections", {op: "embySections"})
    else if id = "embyLibrary"
        emby = msEmby(m.store)
        emby.libraries = msEmbyViewsToggle(m.embySections, emby.libraries, msText(action.section))
        if emby.libraries = invalid then emby.delete("libraries")
        m.store = msStoreWrite({emby: emby})
        sections = m.embySections
        forgetEmbyLists()
        m.embySections = sections
        showSettings()
    else if id = "seerrEmby"
        m.seerrAddress = m.store.seerrUrl
        askSecret("Emby Password. It is sent to the request server once and never kept.", "onSeerrPassword")
    else
        return false
    end if
    return true
end function

' The rows and grids came from the servers as they were.
sub forgetEmbyLists()
    m.homeRows = {}
    m.libraries = {}
    m.plexIndex = {}
    m.embySections = invalid
end sub

' ---- Signing in ----

' Emby Connect first: typing on a remote is slow. Servers on the home network join the list as they
' answer.
sub startEmbySignIn()
    stopEmbyCode()
    m.pageNote.text = "Emby Connect finds your servers through your emby.media account, including servers away from home."
    openPicker("embyStart", "Sign In to Emby", embyStartItems([], true), 0)
    runTask("embyFind", {op: "embyFind"})
end sub

function embyStartItems(found as object, looking as boolean) as object
    items = [{label: "Sign In with Emby Connect", id: "connect"}, {label: "Enter Server Address", id: "address"}]
    for each server in found
        items.push({label: server.name + "  ·  Found on your network", id: "found", address: server.address})
    end for
    if looking then items.push({label: "Looking on your network...", id: "looking"})
    return items
end function

' A pick from one of the sign-in's lists.
sub onEmbyPicked(mode as string, item as object)
    if mode = "embyStart"
        if item.id = "connect"
            m.pageNote.text = "Contacting Emby Connect..."
            runTask("embyPin", {op: "embyPin"})
        else if item.id = "address"
            askText("Server Address. For example 192.168.1.20 or https://emby.example.com. Port 8096 is used when none is given.", "", "onEmbyAddress")
        else if item.id = "found"
            askEmbyServer(item.address)
        end if
    else if mode = "embyServers"
        m.pageNote.text = "Connecting..."
        runTask("embyJoin", {op: "embyJoin", server: item.server, userId: m.embyConnectUser})
    else if mode = "embyUsers"
        if item.id = "another"
            askEmbyName()
        else if item.hasPassword
            askEmbyPassword(item.name)
        else
            sendEmbySignIn(item.name, "")
        end if
    end if
end sub

sub onEmbyAddress()
    text = takeText()
    m.actions.setFocus(true)
    if text <> "" then askEmbyServer(text)
end sub

sub askEmbyServer(address as string)
    m.pageNote.text = "Connecting..."
    runTask("embyServer", {op: "embyServer", address: address})
end sub

sub askEmbyName()
    askText("User Name", "", "onEmbyName")
end sub

sub onEmbyName()
    name = takeText()
    m.actions.setFocus(true)
    if name <> "" then askEmbyPassword(name)
end sub

sub askEmbyPassword(name as string)
    m.embyUser = name
    askSecret("Password for " + name + ". It is sent to your server once and never kept.", "onEmbyPassword")
end sub

sub onEmbyPassword()
    password = takeSecret()
    m.actions.setFocus(true)
    if password <> invalid then sendEmbySignIn(m.embyUser, password)
end sub

sub sendEmbySignIn(name as string, password as string)
    m.pageNote.text = "Signing in..."
    runTask("embySignIn", {op: "embySignIn", server: m.embyServer, userName: name, password: password})
end sub

' ---- The request server, with the Emby account ----

sub onSeerrPassword()
    password = takeSecret()
    m.actions.setFocus(true)
    if password = invalid then return
    m.pageNote.text = "Connecting..."
    runTask("seerr", {op: "seerrSignIn", address: m.seerrAddress, kind: "Emby", password: password})
end sub

' ---- Passwords ----

' A keyboard that hides what is typed, and takes no speech.
sub askSecret(title as string, callback as string)
    dialog = msNewNode("StandardKeyboardDialog")
    dialog.title = title
    dialog.textEditBox.voiceEnabled = false
    dialog.textEditBox.secureMode = true
    dialog.text = ""
    dialog.buttons = ["OK", "Cancel"]
    dialog.observeField("buttonSelected", callback)
    m.secretDialog = dialog
    m.top.getScene().dialog = dialog
end sub

' What was typed, spaces and all, or invalid when it was cancelled. The keyboard forgets it here.
function takeSecret() as dynamic
    dialog = m.secretDialog
    m.secretDialog = invalid
    if dialog = invalid then return invalid
    text = invalid
    if dialog.buttonSelected = 0 then text = dialog.text
    dialog.text = ""
    dialog.close = true
    return text
end function

' ---- Answers ----

' An answer to one of the tasks above. A task that carried a password is let go at once.
sub onEmbyResult(slot as string, result as object)
    if slot = "embySignIn" then m.tasks.delete(slot)
    if m.view <> "settings" or slot = "embyWatch" then return
    if slot = "embyFind"
        ' Only while the list is still up; picking something else has moved on.
        if m.categoryPicker.visible and m.pickerMode = "embyStart" then openPicker("embyStart", "Sign In to Emby", embyStartItems(msArray(result.servers), false), m.categoryList.itemFocused)
    else if slot = "embyPin"
        onEmbyCode(result)
    else if slot = "embyServer"
        onEmbyServer(result)
    else if slot = "embySignIn" or slot = "embyJoin"
        if result.ok then embyConnected() else m.pageNote.text = result.message
    else if slot = "embySections"
        note = ""
        if m.embyReconnecting = true
            note = "Connected"
            if not result.ok then note = "Could not reach " + msEmbyName(msText(msEmby(m.store).name)) + ". Check that it is on, then try again."
        end if
        m.embyReconnecting = false
        m.embySections = msArray(result.sections)
        showSettings()
        if note <> "" then m.pageNote.text = note
    end if
end sub

sub onEmbyServer(result as object)
    if not result.ok
        m.pageNote.text = result.message
        return
    end if
    m.embyServer = result.server
    m.pageNote.text = ""
    if result.users.count() = 0
        ' The server hides its users: sign in by name.
        askEmbyName()
        return
    end if
    items = []
    for each user in result.users
        note = "No password"
        if user.hasPassword then note = "Password needed"
        items.push({label: user.name + "  ·  " + note, id: "user", name: user.name, hasPassword: user.hasPassword})
    end for
    items.push({label: "Another User", id: "another"})
    openPicker("embyUsers", msEmbyName(result.server.name), items, 0)
end sub

sub embyConnected()
    m.store = msStoreRead()
    forgetEmbyLists()
    showSettings()
    m.pageNote.text = "Connected"
end sub

' ---- The Emby Connect code ----

sub onEmbyCode(result as object)
    if result.op = "embyPin"
        if not result.ok
            m.pageNote.text = result.message
            return
        end if
        m.embyPin = result.pin
        m.embyTicks = 0
        m.pageNote.text = msEmbyCodeText(result.pin.code)
        m.pinClock.control = "start"
        return
    end if
    if m.embyPin = invalid then return
    if not result.ok
        ' No message means nobody has entered it yet.
        if msText(result.message) = "" then return
        stopEmbyCode()
        m.pageNote.text = result.message
    else if type(result.servers) = "roArray"
        stopEmbyCode()
        m.embyConnectUser = msText(result.userId)
        items = []
        for each server in result.servers
            items.push({label: server.name, id: "server", server: server})
        end for
        openPicker("embyServers", "Choose Server", items, 0)
    else
        stopEmbyCode()
        embyConnected()
    end if
end sub

sub stopEmbyCode()
    m.embyPin = invalid
    m.pinClock.control = "stop"
end sub

' The hub's code clock ticked: true when it is an Emby Connect code that is waiting. Emby is asked on
' every second tick, about the five seconds it asks for.
function onEmbyCodeTick() as boolean
    if m.embyPin = invalid then return false
    m.embyTicks++
    ' The server says when a code expires; this is for one that stops answering.
    if m.view <> "settings" or m.embyTicks > 300
        stopEmbyCode()
        return true
    end if
    if m.embyTicks mod 2 = 1 then return true
    if m.tasks.embyPin <> invalid and m.tasks.embyPin.state = "run" then return true
    runTask("embyPin", {op: "embyPinCheck", pin: m.embyPin})
    return true
end function
