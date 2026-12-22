function normalizeReminders(raw as dynamic) as object
    result = []
    seen = {}
    if type(raw) <> "roArray" then return result
    for each entry in raw
        if type(entry) = "roAssociativeArray"
            id = textValue(entry.id)
            start = guideEpoch(entry.startsAt)
            finish = guideEpoch(entry.endsAt)
            ' Keep the whole lookup key: 128-char channel UUID + "|" +
            ' 128-char XMLTV channel key + "-" + an 11-char signed epoch.
            if id <> "" and len(id) <= 269 and start <> invalid and finish <> invalid
                if finish > start and not seen.doesExist(id) and result.count() < 50
                    notified = false
                    if type(entry.notified) = "Boolean" or type(entry.notified) = "roBoolean" then notified = entry.notified
                    unavailable = false
                    if type(entry.unavailable) = "Boolean" or type(entry.unavailable) = "roBoolean" then unavailable = entry.unavailable
                    result.push({id: id, channelUuid: left(textValue(entry.channelUuid), 128), title: left(textValue(entry.title), 180), startsAt: start, endsAt: finish, notified: notified, unavailable: unavailable})
                    seen[id] = true
                end if
            end if
        end if
    end for
    return result
end function

function reminderTick(raw as object, now as integer) as object
    result = {items: [], alerts: []}
    for each entry in normalizeReminders(raw)
        if entry.endsAt > now
            if not entry.notified and not entry.unavailable and entry.startsAt <= now + 300
                entry.notified = true
                result.alerts.push(entry)
            end if
            result.items.push(entry)
        end if
    end for
    return result
end function

function hasReminder(reminders as object, channelUuid as string, programId as string) as boolean
    for each entry in reminders
        if entry.id = channelUuid + "|" + programId then return true
    end for
    return false
end function

' Bring saved reminders in line with the guide window that just loaded. Returns
' true when a reminder changed.
'
' A program id is not enough: XMLTV ids contain the start time and a server may
' give the same showing a new id. So a reminder whose program is gone follows
' the same title on its channel, up to an hour from its saved time. An alert
' that was already given is not given again.
function reconcileReminders(reminders as object, channels as object, cache as object, windowStart as integer) as boolean
    changed = false
    for each reminder in reminders
        ownWindow = reminder.startsAt >= windowStart and reminder.startsAt < windowStart + 10800
        program = invalid
        missing = ownWindow
        channel = invalid
        for each candidate in channels
            if candidate.uuid = reminder.channelUuid then channel = candidate
        end for
        if channel <> invalid
            program = reminderProgramById(reminder, channel, cache, windowStart)
            sameTitle = false
            if program <> invalid then sameTitle = (left(program.title, 180) = left(reminder.title, 180))
            if not sameTitle
                moved = reminderMovedProgram(reminder, channel, cache, windowStart, reminders)
                ' With no other showing, the same slot under a new title is a correction.
                if moved.state = "found"
                    program = moved.program
                else if program <> invalid and moved.state <> "none"
                    program = invalid
                    if moved.state = "wait" then missing = false
                end if
            end if
        end if
        if program <> invalid
            id = channel.uuid + "|" + program.id
            title = left(program.title, 180)
            if reminder.unavailable = true or reminder.id <> id or reminder.startsAt <> program.startsAt or reminder.endsAt <> program.endsAt or reminder.title <> title
                reminder.unavailable = false
                reminder.id = id
                reminder.startsAt = program.startsAt
                reminder.endsAt = program.endsAt
                reminder.title = title
                changed = true
            end if
        else if missing and reminder.unavailable <> true
            reminder.unavailable = true
            changed = true
        end if
    end for
    return changed
end function

function reminderProgramById(reminder as object, channel as object, cache as object, windowStart as integer) as dynamic
    entry = cache.entries[windowStart.toStr()]
    if entry = invalid then return invalid
    key = guideChannelKey(channel, entry.index)
    if not entry.index.doesExist(key) then return invalid
    for each program in entry.index[key]
        if reminder.id = channel.uuid + "|" + program.id then return program
    end for
    return invalid
end function

' The nearest showing of the reminder's title. States:
' found  - program is set
' none   - no showing within an hour
' unsure - two are equally near, or the nearest already has a reminder
' wait   - a window that could hold a nearer one is not loaded
function reminderMovedProgram(reminder as object, channel as object, cache as object, windowStart as integer, reminders as object) as object
    nearest = invalid
    distance = 3601
    tied = false
    ownKey = guideWindowStart(reminder.startsAt).toStr()
    for each window in cache.entries
        index = cache.entries[window].index
        key = guideChannelKey(channel, index)
        if index.doesExist(key)
            for each program in index[key]
                fresh = (window = windowStart.toStr())
                if reminder.id = channel.uuid + "|" + program.id
                    ' Its own window still lists it, so this window has no say.
                    if not fresh and window = ownKey then return {state: "wait"}
                else if left(program.title, 180) = left(reminder.title, 180)
                    ' Another window can hold an old copy of what this one now shows differently.
                    old = not fresh and program.endsAt > windowStart and program.startsAt < windowStart + 10800
                    ' Abs returns a Float, which would round the times below.
                    away = program.startsAt - reminder.startsAt
                    if away < 0 then away = -away
                    if not old and away < distance
                        nearest = program
                        distance = away
                        tied = false
                    else if not old and away = distance and nearest <> invalid
                        if program.startsAt <> nearest.startsAt then tied = true
                    end if
                end if
            end for
        end if
    end for
    if nearest = invalid then distance = 3600
    window = guideWindowStart(reminder.startsAt - distance)
    while window <= reminder.startsAt + distance
        if not cache.entries.doesExist(window.toStr()) then return {state: "wait"}
        window += 10800
    end while
    if nearest = invalid then return {state: "none"}
    if tied or hasReminder(reminders, channel.uuid, nearest.id) then return {state: "unsure"}
    return {state: "found", program: nearest}
end function
