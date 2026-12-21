' Emby and Jellyfin in the media server settings, for MediaHub: each section's lines and buttons,
' signing in with a code, a server on the home network or a typed address, and its libraries. The
' lists and keyboards are the hub's own. kind is "Emby" or "Jellyfin"; its buttons, lists and tasks
' are named after it ("embyStart", "jellyfinStart").

' ---- The section ----

function embySettingLines(store as object, kind = "Emby" as string) as object
    if not msHasAccount(store, kind) then return ["", kind, "Browse and play your " + kind + " libraries in AerioTV."]
    account = msAccount(store, kind)
    return ["", kind, "Signed in as " + msText(account.userName), msEmbyName(msText(account.name), kind) + " · " + msEmbyRoute(msText(account.address))]
end function

function embySettingActions(store as object, kind = "Emby" as string) as object
    id = lcase(kind)
    if not msHasAccount(store, kind) then return [{label: "Sign In to " + kind, id: id + "Signin"}]
    return [{label: "Sign Out of " + kind, id: id + "Signout"}, {label: "Reconnect to " + kind, id: id + "Reconnect"}, {label: "Change " + kind + " Server", id: id + "Signin"}]
end function

' Which server a button, list or task here belongs to, or "" for none.
function hubKind(name as string) as string
    for each kind in msOtherKinds()
        if left(lcase(name), len(kind)) = lcase(kind) then return kind
    end for
    return ""
end function

' One of MediaServerTask's sign-in requests, saying whose it is.
function hubRequest(op as string, kind as string) as object
    request = {op: op}
    if kind <> "Emby" then request.service = kind
    return request
end function

' One switch for each library, once the server has listed them. Asks for the list the first time.
function embyLibraryActions(store as object, kind = "Emby" as string) as object
    out = []
    if not msHasAccount(store, kind) then return out
    id = lcase(kind)
    if m[id + "Sections"] = invalid
        runTask(id + "Sections", hubRequest("embySections", kind))
        return out
    end if
    for each section in m[id + "Sections"]
        on = msEmbyViewsOn([section], msAccount(store, kind).libraries).count() = 1
        out.push({label: kind + " " + section.title + ": " + msOnOff(on), id: id + "Library", section: section.id})
    end for
    return out
end function

' Plex's buttons say whose they are only while another server has the same ones.
function plexActionLabel(store as object, label as string) as string
    if not msHasOther(store) then return label
    if label = "Sign Out" then return "Sign Out of Plex"
    if label = "Reconnect" then return "Reconnect to Plex"
    if label = "Choose Server" then return "Choose Plex Server"
    if label = "Change Server" then return "Change Plex Server"
    return label
end function

' The per-profile setting. With another server signed in it covers them all, so it no longer names
' Plex alone. The same words on the other AerioTV apps.
function msSeparateLabel(store as object, on as boolean) as string
    if msHasOther(store) then return "Separate media server account for each profile: " + msOnOff(on)
    return "Separate Plex account for each profile: " + msOnOff(on)
end function

' True when the button was one of these.
function onEmbySetting(id as string, action as dynamic) as boolean
    if left(id, 5) = "seerr"
        askSeerrPassword(m.store.seerrUrl, mid(id, 6))
        return true
    end if
    kind = hubKind(id)
    if kind = "" then return false
    server = lcase(kind)
    what = mid(id, len(kind) + 1)
    if what = "Signin"
        startEmbySignIn(kind)
    else if what = "Signout"
        m.store = msStoreRead()
        m.store = msStoreWrite(msSignOutChanges(m.store, kind, msTime(CreateObject("roDateTime").asSeconds()) * 1000))
        forgetEmbyLists()
        showSettings()
    else if what = "Reconnect"
        m.pageNote.text = "Connecting..."
        m[server + "Reconnecting"] = true
        runTask(server + "Sections", hubRequest("embySections", kind))
    else if what = "Library"
        account = msAccount(m.store, kind)
        account.libraries = msEmbyViewsToggle(m[server + "Sections"], account.libraries, msText(action.section))
        if account.libraries = invalid then account.delete("libraries")
        changes = {}
        changes[server] = account
        m.store = msStoreWrite(changes)
        ' Only the rows are out of date; what each server has is still known.
        m.homeRows = {}
        m.libraries = {}
        m.plexIndex = {}
        showSettings()
    else if what = "Password"
        ' The code is given up for the server's users.
        askEmbyServer(m.jellyfinCode.server.address, kind, true)
    else if what = "Cancel"
        showSettings()
    end if
    return true
end function

' The rows and grids came from the servers as they were.
sub forgetEmbyLists()
    m.homeRows = {}
    m.libraries = {}
    m.plexIndex = {}
    m.embySections = invalid
    m.jellyfinSections = invalid
end sub

' ---- Signing in ----

' Emby Connect first: typing on a remote is slow. Servers on the home network join the list as they
' answer. Jellyfin has nothing like Emby Connect; its code comes once its server is known.
sub startEmbySignIn(kind = "Emby" as string)
    stopEmbyCode()
    m.pageNote.text = ""
    if kind = "Emby" then m.pageNote.text = "Emby Connect finds your servers through your emby.media account, including servers away from home."
    openPicker(lcase(kind) + "Start", "Sign In to " + kind, embyStartItems([], true, kind), 0)
    runTask(lcase(kind) + "Find", hubRequest("embyFind", kind))
end sub

function embyStartItems(found as object, looking as boolean, kind = "Emby" as string) as object
    items = [{label: "Enter Server Address", id: "address"}]
    if kind = "Emby" then items.unshift({label: "Sign In with Emby Connect", id: "connect"})
    for each server in found
        items.push({label: server.name + "  ·  Found on your network", id: "found", address: server.address})
    end for
    if looking then items.push({label: "Looking on your network...", id: "looking"})
    return items
end function

' A pick from one of the sign-in's lists.
sub onEmbyPicked(mode as string, item as object)
    kind = hubKind(mode)
    mode = mid(mode, len(kind) + 1)
    if mode = "Start"
        if item.id = "connect"
            m.pageNote.text = "Contacting Emby Connect..."
            runTask("embyPin", {op: "embyPin"})
        else if item.id = "address"
            m.signingInto = kind
            askText("Server Address. For example 192.168.1.20 or https://" + lcase(kind) + ".example.com. At home, port 8096 is used when none is given.", "", "onEmbyAddress")
        else if item.id = "found"
            askEmbyServer(item.address, kind)
        end if
    else if mode = "Servers"
        m.pageNote.text = "Connecting..."
        runTask("embyJoin", {op: "embyJoin", server: item.server, userId: m.embyConnectUser})
    else if mode = "Users"
        m.signingInto = kind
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
    if text <> "" then askEmbyServer(text, m.signingInto)
end sub

' password goes past Jellyfin's code to its users.
sub askEmbyServer(address as string, kind = "Emby" as string, password = false as boolean)
    stopEmbyCode()
    m.pageNote.text = "Connecting..."
    request = hubRequest("embyServer", kind)
    request.address = address
    if password then request.password = true
    runTask(lcase(kind) + "Server", request)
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
    kind = "Emby"
    if m.signingInto = "Jellyfin" then kind = m.signingInto
    request = hubRequest("embySignIn", kind)
    request.append({server: m.embyServer, userName: name, password: password})
    runTask(lcase(kind) + "SignIn", request)
end sub

' ---- The request server, with an Emby or Jellyfin account ----

sub askSeerrPassword(address as string, kind as string)
    m.seerrAddress = address
    m.seerrVia = kind
    askSecret(kind + " Password. It is sent to the request server once and never kept.", "onSeerrPassword")
end sub

sub onSeerrPassword()
    password = takeSecret()
    m.actions.setFocus(true)
    if password = invalid then return
    m.pageNote.text = "Connecting..."
    runTask("seerr", {op: "seerrSignIn", address: m.seerrAddress, kind: m.seerrVia, password: password})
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
    kind = hubKind(slot)
    server = lcase(kind)
    what = mid(slot, len(kind) + 1)
    if what = "SignIn" then m.tasks.delete(slot)
    if m.view <> "settings" or what = "Watch" then return
    if what = "Find"
        ' Only while the list is still up; picking something else has moved on.
        if not m.categoryPicker.visible or m.pickerMode <> server + "Start" then return
        found = msArray(result.servers)
        openPicker(m.pickerMode, "Sign In to " + kind, embyStartItems(found, false, kind), m.categoryList.itemFocused)
        if kind = "Jellyfin" and found.count() = 0 then m.pageNote.text = "No Jellyfin server answered on your network. Enter its address instead."
    else if what = "Pin"
        onEmbyCode(result)
    else if what = "Code"
        onJellyfinCode(result)
    else if what = "Server"
        onEmbyServer(result, kind)
    else if what = "SignIn" or what = "Join"
        if result.ok then embyConnected() else m.pageNote.text = result.message
    else if what = "Sections"
        note = ""
        if m[server + "Reconnecting"] = true
            note = "Connected"
            if not result.ok then note = "Could not reach " + msEmbyName(msText(msAccount(m.store, kind).name), kind) + ". Check that it is on, then try again."
        end if
        m[server + "Reconnecting"] = false
        m[server + "Sections"] = msArray(result.sections)
        showSettings()
        if note <> "" then m.pageNote.text = note
    end if
end sub

sub onEmbyServer(result as object, kind = "Emby" as string)
    if not result.ok
        m.pageNote.text = result.message
        return
    end if
    if result.code <> invalid
        m.jellyfinCode = {server: result.server, tries: 0}
        showJellyfinCode(result.code)
        return
    end if
    m.pageNote.text = ""
    showEmbyUsers(result, kind)
end sub

sub showEmbyUsers(result as object, kind as string)
    m.embyServer = result.server
    m.signingInto = kind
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
    openPicker(lcase(kind) + "Users", msEmbyName(result.server.name, kind), items, 0)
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

' ---- The Jellyfin code ----

' The code in the page's note, over the two ways on.
sub showJellyfinCode(code as object)
    m.jellyfinCode.code = code
    m.jellyfinCode.tries++
    m.embyTicks = 0
    m.pageNote.text = msJellyfinCodeText(code.code)
    setActions([{label: "Use a Password Instead", id: "jellyfinPassword"}, {label: "Cancel", id: "jellyfinCancel"}])
    m.actions.setFocus(true)
    m.pinClock.control = "start"
end sub

' Back while a code shows goes to the settings it came from.
function leaveJellyfinCode() as boolean
    if m.jellyfinCode = invalid then return false
    showSettings()
    return true
end function

sub onJellyfinCode(result as object)
    if result.ok
        ' Signed in, even when the code had just been given up for a password.
        stopEmbyCode()
        embyConnected()
        return
    end if
    if m.jellyfinCode = invalid then return
    if result.code <> invalid
        showJellyfinCode(result.code)
    else if result.server <> invalid
        ' Out of codes: the password instead, saying why.
        showSettings()
        m.pageNote.text = result.message
        showEmbyUsers(result, "Jellyfin")
    end if
end sub

sub stopEmbyCode()
    m.embyPin = invalid
    m.jellyfinCode = invalid
    m.pinClock.control = "stop"
end sub

' The hub's code clock ticked: true when it is an Emby Connect or Jellyfin code that is waiting. The
' server is asked on every second tick, about the five seconds Emby asks for.
function onEmbyCodeTick() as boolean
    if m.embyPin = invalid and m.jellyfinCode = invalid then return false
    m.embyTicks++
    ' The server says when a code expires; this is for one that stops answering.
    if m.view <> "settings" or m.embyTicks > 300
        stopEmbyCode()
        return true
    end if
    if m.embyTicks mod 2 = 1 then return true
    if m.jellyfinCode <> invalid
        if m.tasks.jellyfinCode <> invalid and m.tasks.jellyfinCode.state = "run" then return true
        runTask("jellyfinCode", {op: "jellyfinCode", server: m.jellyfinCode.server, code: m.jellyfinCode.code, tries: m.jellyfinCode.tries})
        return true
    end if
    if m.tasks.embyPin <> invalid and m.tasks.embyPin.state = "run" then return true
    runTask("embyPin", {op: "embyPinCheck", pin: m.embyPin})
    return true
end function
