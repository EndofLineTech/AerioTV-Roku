' Looks now and then for requests that have arrived, and says so without taking focus.

sub init()
    m.banner = m.top.findNode("banner")
    m.clock = m.top.findNode("clock")
    m.hide = m.top.findNode("hide")
    m.clock.observeField("fire", "onDue")
    m.hide.observeField("fire", "onHide")
    m.clock.control = "start"
end sub

sub onDue()
    ' The first look waits for the app to settle; after that, every ten minutes.
    m.clock.duration = 600
    m.clock.control = "start"
    m.top.due = true
end sub

' Something is playing: look again in a minute rather than ten, so the notice is not long late.
sub later()
    m.clock.duration = 60
    m.clock.control = "start"
end sub

sub check()
    store = msStoreRead()
    if not store.notify or not msHasSeerr(store) then return
    if m.task <> invalid and m.task.state = "run" then return
    m.task = CreateObject("roSGNode", "MediaServerTask")
    tagTaskForCurrentUser(m.task)
    m.task.request = {op: "ready"}
    m.task.observeField("result", "onReady")
    m.task.control = "RUN"
end sub

sub onReady(event as object)
    ' Not the next profile's news.
    if not isCurrentTaskEvent(event, m.task) then return
    announce(msText(event.getData().message))
end sub

sub announce(message as string)
    if message = "" then return
    m.top.findNode("text").text = message
    m.banner.visible = true
    m.hide.control = "start"
end sub

sub onHide()
    m.banner.visible = false
end sub
