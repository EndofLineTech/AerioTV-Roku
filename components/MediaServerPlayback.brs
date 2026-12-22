' Watch reports in the order they happened, for the player and for playlist playback in a home with
' Emby or Jellyfin. Each report runs in a task of its own, and a slow "playing" could otherwise arrive after the
' "stopped" that followed it and leave the title looking like it is still on. So one report runs at
' a time and the next waits for its answer.

' book is what one playback has learned so far, such as each server's copy. It is sent with every
' report and brought up to date by the answer.
sub tellInOrder(play as string, state as string, position as integer, request as object, book as object)
    if m.msTellWaiting = invalid then m.msTellWaiting = []
    ' Made now, so it belongs to whoever is watching, even if the profile changes before it is sent.
    task = msNewNode("MediaServerTask")
    tagTaskForCurrentUser(task)
    msReportAdd(m.msTellWaiting, {play: play, state: state, position: position, request: request, book: book, task: task})
    tellNext()
end sub

sub tellNext()
    if m.msTelling <> invalid or m.msTellWaiting = invalid or m.msTellWaiting.count() = 0 then return
    entry = m.msTellWaiting.shift()
    m.msTelling = entry
    request = {}
    request.append(entry.request)
    request.append(entry.book)
    request.state = entry.state
    request.position = entry.position
    entry.task.request = request
    entry.task.observeField("result", "onTold")
    entry.task.control = "RUN"
end sub

sub onTold(event as object)
    entry = m.msTelling
    if entry = invalid or not entry.task.isSameNode(event.getRoSGNode()) then return
    result = event.getData()
    if type(result) = "roAssociativeArray"
        for each name in ["copy", "others", "marked", "target"]
            if result[name] <> invalid then entry.book[name] = result[name]
        end for
    end if
    entry.task.unobserveField("result")
    m.msTelling = invalid
    tellNext()
end sub

' What the player keeps for a title it opened, from opItem's answer.
function playbackBook(source as object) as object
    return {copy: {key: source.item.ratingKey, duration: source.item.duration, session: source.session, started: false, transcoding: false}, item: source.item, marked: false, who: source.who}
end function
