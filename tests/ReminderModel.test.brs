sub main()
    now = guideEpoch("2026-09-18T12:00:00Z")
    rows = [{id: "a|1", channelUuid: "a", title: "One", startsAt: now + 301, endsAt: now + 601, notified: false}]
    assertEqual(reminderTick(rows, now).alerts.count(), 0, "not early")
    fired = reminderTick(rows, now + 1)
    assertEqual(fired.alerts.count(), 1, "five-minute foreground threshold")
    assertEqual(reminderTick(fired.items, now + 10).alerts.count(), 0, "no duplicate alert")
    assertEqual(reminderTick(fired.items, now + 601).items.count(), 0, "expiry cleanup")
    assertEqual(hasReminder(rows, "a", "1"), true, "guide/detail reminder state")
    assertEqual(hasReminder(rows, "b", "1"), false, "channel identity distinct")
    rows[0].unavailable = true
    assertEqual(reminderTick(rows, now + 1).alerts.count(), 0, "removed schedule does not issue misleading alert")
    assertEqual(normalizeReminders([invalid, {}, {id: "bad", startsAt: "bad"}]).count(), 0, "malformed storage ignored")
    testLongXmltvReminderIdentity(now)
    testMovedPrograms()
    print "ALL TESTS PASSED"
end sub

sub testLongXmltvReminderIdentity(now as integer)
    ' M3U proxy channel IDs can be 64 characters; XMLTV uses up to 128
    ' characters for its channel key, followed by "-" and the start epoch.
    channelUuid = String(64, "c")
    guideKey = String(128, "g")
    firstId = guideKey + "-" + (now + 300).toStr()
    secondId = guideKey + "-" + (now + 900).toStr()
    rows = [
        {id: channelUuid + "|" + firstId, channelUuid: channelUuid, title: "First", startsAt: now + 300, endsAt: now + 900}
        {id: channelUuid + "|" + secondId, channelUuid: channelUuid, title: "Second", startsAt: now + 900, endsAt: now + 1500}
    ]
    restored = normalizeReminders(ParseJson(FormatJson(normalizeReminders(rows))))
    assertEqual(restored.count(), 2, "programs sharing a long XMLTV prefix survive storage")
    assertEqual(hasReminder(restored, channelUuid, firstId), true, "first details/Guide lookup survives storage")
    assertEqual(hasReminder(restored, channelUuid, secondId), true, "second details/Guide lookup survives storage")
    fired = reminderTick(restored, now)
    assertEqual(fired.alerts.count(), 1, "only the reminder entering its foreground lead time fires")
    assertEqual(fired.alerts[0].id, channelUuid + "|" + firstId, "alert retains full program identity")
    later = reminderTick(normalizeReminders(ParseJson(FormatJson(fired.items))), now + 600)
    assertEqual(later.alerts.count(), 1, "first reminder does not repeat after reload")
    assertEqual(later.alerts[0].id, channelUuid + "|" + secondId, "second reminder remains independently alertable")

    ' The cap also accommodates the stored 128-character Roku channel UUID.
    widestChannel = String(128, "c")
    widest = {id: widestChannel + "|" + firstId, channelUuid: widestChannel, startsAt: now + 300, endsAt: now + 900}
    assertEqual(hasReminder(normalizeReminders([widest]), widestChannel, firstId), true, "widest supported XMLTV identity survives storage")
    oversized = {id: widest.id + String(20, "x"), channelUuid: widestChannel, startsAt: now + 300, endsAt: now + 900}
    assertEqual(normalizeReminders([oversized]).count(), 0, "out-of-bounds IDs are rejected rather than turned into a different identity")
end sub

' One window is three hours. Times below are minutes from the start of window A.
sub testMovedPrograms()
    a = guideWindowStart(guideEpoch("2026-09-18T12:00:00Z"))
    b = a + 10800

    r = reminderCase(a, 60, [[a, [["News", 60]]]], a)
    assertEqual(r.changed, false, "a program that stays is left alone")

    r = reminderCase(a, 60, [[a, [["News", 65], ["Film", 95]]]], a)
    assertEqual(r.unavailable, false, "a program moved by five minutes keeps its reminder")
    assertEqual(r.startsAt, a + 65 * 60, "the reminder takes the new time")
    assertEqual(r.id, "c|g-" + (a + 65 * 60).toStr(), "the reminder takes the new program id")
    assertEqual(r.alerts, 1, "the reminder alerts at the new time")

    r = reminderCase(a, 60, [[a, [["Film", 60], ["News", 90]]]], a)
    assertEqual(r.title, "News", "a new program in the old slot does not take the reminder")
    assertEqual(r.startsAt, a + 90 * 60, "the reminder follows its own title instead")

    r = reminderCase(a, 60, [[a, [["News at Six", 60]]]], a)
    assertEqual(r.title, "News at Six", "a corrected title in the same slot still updates the reminder")

    r = reminderCase(a, 70, [[a, [["News", 121]]]], a)
    assertEqual(r.startsAt, a + 121 * 60, "just inside the hour is followed")
    r = reminderCase(a, 60, [[a, [["News", 121]]]], a)
    assertEqual(r.unavailable, true, "more than an hour away is not the same showing")
    r = reminderCase(a, 60, [[a, [["Film", 65]]]], a)
    assertEqual(r.unavailable, true, "another title is not followed")

    ' Repeats of one title.
    r = reminderCase(a, 60, [[a, [["News", 40], ["News", 70], ["News", 100]]]], a)
    assertEqual(r.startsAt, a + 70 * 60, "of several showings the nearest is taken")
    r = reminderCase(a, 60, [[a, [["News", 50], ["News", 70]]]], a)
    assertEqual(r.unavailable, true, "two equally near showings are not guessed between")
    assertEqual(r.startsAt, a + 60 * 60, "and the saved time is kept")
    r = reminderCase(a, 60, [[a, [["News", 60], ["News", 65]]]], a)
    assertEqual(r.changed, false, "a repeat nearby does not move a reminder whose program is still there")

    ' A server can give the same showing a new id.
    index = guideDictionary()
    index["c"] = [{id: "991", title: "News", startsAt: a + 3600, endsAt: a + 5400}]
    cache = guideNewCache()
    guideCachePut(cache, a, index, a)
    rows = [{id: "c|7", channelUuid: "c", title: "News", startsAt: a + 3600, endsAt: a + 5400, notified: true, unavailable: false}]
    assertEqual(reconcileReminders(rows, [{uuid: "c", epgKey: "g"}], cache, a), true, "a new server id changes the reminder")
    assertEqual(rows[0].id, "c|991", "the reminder takes the new server id")
    assertEqual(rows[0].unavailable, false, "and stays available")
    assertEqual(reminderTick(rows, a + 3500).alerts.count(), 0, "a reminder that has alerted does not alert again")
    assertEqual(reminderTick(rows, a + 3500).items[0].notified, true, "and is still marked as alerted")

    ' Two reminders never end on one program.
    rows = [
        {id: "c|g-1", channelUuid: "c", title: "News", startsAt: a + 3600, endsAt: a + 5400, notified: false, unavailable: false}
        {id: "c|991", channelUuid: "c", title: "News", startsAt: a + 3600, endsAt: a + 5400, notified: false, unavailable: false}
    ]
    reconcileReminders(rows, [{uuid: "c", epgKey: "g"}], cache, a)
    assertEqual(rows[0].id, "c|g-1", "a program that already has a reminder is not taken")
    assertEqual(rows[0].unavailable, true, "the reminder without a program says so")
    assertEqual(rows[1].unavailable, false, "the other one is untouched")

    ' Moves across the edge between two windows.
    r = reminderCase(a, 175, [[a, []]], a)
    assertEqual(r.unavailable, true, "unavailable while the next window is not loaded")
    r = reminderCase(a, 175, [[a, []], [b, [["News", 185]]]], b)
    assertEqual(r.startsAt, a + 185 * 60, "found again when the next window arrives")
    assertEqual(r.unavailable, false, "and available again")
    r = reminderCase(a, 175, [[b, [["News", 185]]]], b)
    assertEqual(r.changed, false, "no decision while the reminder's own window is not loaded")
    r = reminderCase(a, 175, [[a, [["News", 130]]]], a)
    assertEqual(r.startsAt, a + 175 * 60, "a far showing is not taken while a nearer one may be in the next window")
    r = reminderCase(a, 175, [[a, [["News", 175]]], [b, [["News", 185]]]], b)
    assertEqual(r.changed, false, "the next window does not take a reminder whose program is still there")
    r = reminderCase(a, 175, [[a, [["Film", 175]]]], a)
    assertEqual(r.title, "News", "a new title in the slot waits for the next window before it takes over")
    ' The next window still holds an old copy of a program that has gone.
    r = reminderCase(a, 175, [[b, [["News", 175]]], [a, []]], a)
    assertEqual(r.unavailable, true, "an old copy in another window does not count")
end sub

' One reminder for "News" at a minute, windows as [start, [[title, minute], ...]], and the window that just loaded.
function reminderCase(a as integer, minute as integer, windows as object, loaded as integer) as object
    cache = guideNewCache()
    for each window in windows
        index = guideDictionary()
        index["g"] = []
        for each item in window[1]
            at = a + item[1] * 60
            index["g"].push({id: "g-" + at.toStr(), title: item[0], startsAt: at, endsAt: at + 1800})
        end for
        guideCachePut(cache, window[0], index, a)
    end for
    at = a + minute * 60
    rows = [{id: "c|g-" + at.toStr(), channelUuid: "c", title: "News", startsAt: at, endsAt: at + 1800, notified: false, unavailable: false}]
    result = {changed: reconcileReminders(rows, [{uuid: "c", epgKey: "g"}], cache, loaded)}
    result.append(rows[0])
    result.alerts = reminderTick(rows, rows[0].startsAt - 60).alerts.count()
    return result
end function

sub assertEqual(actual as dynamic, expected as dynamic, label as string)
    if actual <> expected
        print "FAIL: "; label; " expected="; expected; " actual="; actual
        stop
    end if
end sub
