' Plex watch state from playlist playback: when a title counts as watched, when two copies are the
' same cut, the held reports Plex has not taken yet, and when Plex's newer position wins here.

sub main()
    watchedTests()
    sameLengthTests()
    pendingTests()
    staleTests()
    seenTests()
    markPatchTests()
    tDone("MediaServerWatch")
end sub

sub watchedTests()
    tCheck(msWatchedAt(90, 100), "watched at 90 percent")
    tCheck(not msWatchedAt(89, 100), "not at 89 percent")
    tCheck(msWatchedAt(7200, 7200), "at the end")
    tCheck(not msWatchedAt(50, 0), "an unknown length is never watched")
    tCheck(not msWatchedAt(0, 100), "not started")
end sub

sub sameLengthTests()
    tCheck(msSameLength(6000, 6100), "within two minutes")
    tCheck(not msSameLength(2000, 2200), "past two minutes on a short title")
    tCheck(msSameLength(10000, 10450), "five percent on a long title")
    tCheck(not msSameLength(10000, 10600), "past five percent")
    tCheck(not msSameLength(0, 6000), "unknown playing length")
    tCheck(not msSameLength(6000, 0), "unknown Plex length")
    tCheck(msSameLength(6120, 6000), "either way round")
end sub

sub pendingTests()
    one = {server: "srv-1", key: "101", position: 60, duration: 6000, watched: "", at: 100}
    list = msPendingAdd([], one)
    tEqual(list.count(), 1, "a report is held")
    newer = {server: "srv-1", key: "101", position: 120, duration: 6000, watched: "", at: 200}
    list = msPendingAdd(list, newer)
    tEqual(list.count(), 1, "the newest report per title replaces the old")
    tEqual(list[0].position, 120, "the newer position is kept")
    list = msPendingAdd(list, {server: "srv-2", key: "101", at: 300})
    tEqual(list.count(), 2, "the same key on another server is another title")
    tEqual(msPendingWithout(list, "srv-1", "101").count(), 1, "one title's reports go")
    tEqual(msPendingWithout(list, "srv-1", "999").count(), 2, "an unknown title changes nothing")
    tEqual(msPendingWithout("x", "a", "b").count(), 0, "a held list of the wrong type is empty")
    tEqual(msPendingAdd(invalid, one).count(), 1, "no list yet")
    many = []
    for i = 1 to 55
        many = msPendingAdd(many, {server: "s", key: i.toStr(), at: i})
    end for
    tEqual(many.count(), 50, "fifty reports at most")
    tEqual(many[0].key, "6", "the oldest go first")
    tEqual(many[49].key, "55", "the newest is last")
    ' Two were sent on their way; meanwhile one was replaced and a third was held.
    first = {server: "s", key: "1", position: 5, watched: "", at: 10}
    second = {server: "s", key: "2", position: 5, watched: "", at: 10}
    again = {server: "s", key: "1", position: 9, watched: "", at: 20}
    third = {server: "s", key: "3", watched: "yes", at: 20}
    tEqual(msPendingSettle([second, again, third], [first, second], []), [again, third], "what came meanwhile is kept")
    tEqual(msPendingSettle([first, second], [first, second], [second]), [second], "and what was not taken")
    tEqual(msPendingSettle(invalid, [first], []), [], "nothing held any more")
    tCheck(msPendingHas([first], first) and not msPendingHas([first], again), "the same report, not only the same title")
    tCheck(not msPendingHas([{server: "s", key: "1", on: true}], {server: "s", key: "1", on: false}), "a favorite and its removal are two changes")
end sub

' Report times are seconds here, but a held report may come from a build that kept milliseconds;
' read as 32-bit numbers those wrapped and a fresh report could look 30 days old, or never stale.
sub staleTests()
    now = 1797600 * 1000
    tCheck(not msPendingStale({at: now - 60}, 0, now), "a fresh report is kept")
    tCheck(msPendingStale({at: now - 31 * 86400}, 0, now), "a report over 30 days old is dropped")
    tCheck(not msPendingStale({at: now - 29 * 86400}, 0, now), "29 days is kept")
    tCheck(msPendingStale({at: now - 60}, now - 10, now), "Plex saw the title after the report")
    tCheck(not msPendingStale({at: now - 60}, now - 120, now), "Plex saw it before the report")
    tCheck(not msPendingStale({at: "1797599990"}, 0, now), "a time as text")
    tCheck(msPendingStale({at: invalid}, 0, now), "a report with no time is old")
    tCheck(not msPendingStale({at: 1797600000000&}, 0, now), "a millisecond time reads as later, not wrapped into the past")
    tCheck(not msPendingStale({at: 1797599000&}, 0, now), "a long seconds time compares as a number")
    ' 4294967296000 is 1000 * 2^32: wrapped to 32 bits it was 0, older than anything Plex saw.
    tCheck(not msPendingStale({at: 4294967296000&}, now, now), "a time past 32 bits does not wrap to 0")
end sub

sub seenTests()
    seen = msSeenKeep(invalid, "movie:1", 100)
    tEqual(seen, {"movie:1": 100}, "the first title seen")
    seen = msSeenKeep(seen, "movie:2", 200)
    seen = msSeenKeep(seen, "movie:1", 300)
    tEqual(seen["movie:1"], 300, "seeing a title again moves it on")
    tEqual(seen.count(), 2, "each title once")
    ' Times of one width: the test interpreter's sortBy orders numbers as text.
    many = {}
    for i = 1 to 210
        many["t" + i.toStr()] = 1000 + i
    end for
    kept = msSeenKeep(many, "new", 5000)
    tEqual(kept.count(), 200, "two hundred titles at most")
    tCheck(kept.doesExist("new"), "the title just played is kept")
    tCheck(kept.doesExist("t210"), "the most recent are kept")
    tCheck(not kept.doesExist("t11"), "the oldest go")
    tEqual(msSeenKeep({a: "50"}, "b", 60)["a"], 50, "a time as text")
end sub

sub markPatchTests()
    tEqual(msPlexMarkPatch({seenAt: 100, offset: 600, duration: 6000, viewCount: 0}, 200, 6000), invalid, "this Roku played it after Plex did")
    tEqual(msPlexMarkPatch({seenAt: 300, offset: 0, duration: 6000, viewCount: 1}, 200, 6000), {watched: true, position: 0}, "Plex finished it later")
    tEqual(msPlexMarkPatch({seenAt: 300, offset: 0, duration: 6000, viewCount: 0}, 200, 6000), invalid, "Plex has nothing to say")
    tEqual(msPlexMarkPatch({seenAt: 300, offset: 600, duration: 6000, viewCount: 0}, 200, 6050), {position: 600, duration: 6050, watched: false}, "Plex's position on the same cut")
    tEqual(msPlexMarkPatch({seenAt: 300, offset: 600, duration: 9000, viewCount: 0}, 200, 6000), invalid, "a different cut keeps this Roku's position")
    tEqual(msPlexMarkPatch({seenAt: 300, offset: 600, duration: 9000, viewCount: 0}, 0, 0), {position: 600, duration: 9000, watched: false}, "no length here takes Plex's")
    tEqual(msPlexMarkPatch({seenAt: "300", offset: "600", duration: "6000", viewCount: "0"}, 0, 6000), {position: 600, duration: 6000, watched: false}, "values as text")
end sub
