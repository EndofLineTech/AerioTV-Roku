sub main()
    scopes = {schema: 1, device: {}, accounts: {}}
    scopes.accounts[preferenceScope("old")] = {favoriteIds: ["old-own"]}
    scopes.accounts[preferenceScope("new")] = {favoriteIds: ["new-own"]}
    snapshot = FormatJson(scopes)
    move = userProfilePreferenceMovePlan(scopes, "old", "new")
    assertEqual(move.ok, false, "scope migration cannot overwrite conflicting destination data")
    assertEqual(FormatJson(scopes), snapshot, "refused migration does not mutate either saved scope")
    scopes.accounts.delete(preferenceScope("new"))
    move = userProfilePreferenceMovePlan(scopes, "old", "new")
    assertEqual(move.ok and move.moved and move.store.accounts[preferenceScope("new")].favoriteIds[0] = "old-own", true, "verified holder migration preserves its complete own data")
    assertEqual(scopes.accounts.doesExist(preferenceScope("old")), true, "successful migration plan owns its containers before atomic commit")
    extension = {FutureCase: {values: [1,2]}, OtherCase: 3}
    copied = copyPreferenceValue(extension)
    copied.FutureCase["values"].push(4)
    assertEqual(extension.FutureCase["values"].count(), 2, "preference clone owns nested mutable containers")
    assertEqual(copied.OtherCase, 3, "preference clone preserves unknown extensions")
    ' Host parser lacks Roku precision flags; production/native uses ParseJson(d).
    m.profilePreferenceDecoder = function(raw as string) as dynamic
        return ParseJson(raw)
    end function
    registry = {value: "not-json", read: function(key as string) as string
        return m.value
    end function, exists: function(key as string) as boolean
        return true
    end function}
    assertEqual(loadPreferenceStore(registry, true).readOnly, true, "strict cold load refuses malformed saved data without turning it into an empty writable root")
    registry.value = FormatJson({schema: 2, device: {}, accounts: {}})
    assertEqual(loadPreferenceStore(registry, true).readOnly, true, "strict cold load refuses a newer schema")
    registry.value = FormatJson({schema: 1, device: {}, accounts: {foreign: "unreadable-preserve-me"}})
    assertEqual(loadPreferenceStore(registry, true).readOnly, true, "strict cold load cannot replace a malformed foreign account with normalized defaults")
    registry.value = ""
    assertEqual(loadPreferenceStore(registry, true).readOnly, true, "present empty settings are corruption, not permission to migrate an empty writable root")
    registry.value = FormatJson({schema: 1, device: {}, accounts: {foreign: {guide: {groupSort: "future-sort"}}}})
    rawSettings = loadStrictPreferenceStore(registry)
    assertEqual(rawSettings.accounts.foreign.guide.groupSort, "future-sort", "raw precision reader never normalizes another account during cleanup")
    assertEqual(rawSettings.accounts.foreign.doesExist("favoriteIds"), false, "raw cleanup reader cannot add defaults to retained accounts")
    positions = normalizeDvrPositions({"12": 420, "13": -1, "14/15": 60, "16": 999999})
    if positions.count() <> 1 or positions["12"] <> 420 then stop
    store = defaultPreferenceStore()
    assertEqual(store.device.channelDirection, "apple", "approved new default")
    assertEqual(store.device.liveTransport, "auto", "prefer available HLS on a new server")
    assertEqual(normalizeDevicePreferences({liveTransport: "hls"}).liveTransport, "hls", "explicit HLS test choice persists")
    assertEqual(normalizeDevicePreferences({liveTransport: "bad"}).liveTransport, "auto", "invalid transport falls back to automatic")
    assertEqual(store.device.liveStartupRetries, 1, "existing startup retry budget remains the default")
    assertEqual(normalizeDevicePreferences({liveStartupRetries: 0}).liveStartupRetries, 0, "zero retries is an explicit choice")
    assertEqual(normalizeDevicePreferences({liveStartupRetries: 3}).liveStartupRetries, 3, "three retries persist")
    assertEqual(normalizeDevicePreferences({liveStartupRetries: 4}).liveStartupRetries, 1, "unbounded retry count is rejected")
    ' e3e.30: separate back/forward skips keep today's 60 s archive and 30 s recording defaults.
    assertEqual(store.device.archiveSkipBackSeconds, 60, "archive skip back default")
    assertEqual(store.device.archiveSkipForwardSeconds, 60, "archive skip forward default")
    assertEqual(store.device.recordingSkipBackSeconds, 30, "recording skip back default")
    assertEqual(store.device.recordingSkipForwardSeconds, 30, "recording skip forward default")
    assertEqual(store.device.doesExist("archiveSkipSeconds"), false, "legacy symmetric skip is not kept")
    migrated = normalizeDevicePreferences({archiveSkipSeconds: 120})
    assertEqual(migrated.archiveSkipBackSeconds, 120, "legacy skip migrates to skip back")
    assertEqual(migrated.archiveSkipForwardSeconds, 120, "legacy skip migrates to skip forward")
    assertEqual(migrated.recordingSkipBackSeconds, 30, "legacy archive skip leaves recordings alone")
    assertEqual(migrated.doesExist("archiveSkipSeconds"), false, "legacy key removed after migration")
    assertEqual(normalizeDevicePreferences({ARCHIVESKIPSECONDS: 300}).archiveSkipForwardSeconds, 300, "legacy case alias migrates")
    explicit = normalizeDevicePreferences({archiveSkipSeconds: 300, archiveSkipBackSeconds: 10})
    assertEqual(explicit.archiveSkipBackSeconds, 10, "explicit skip back wins over legacy")
    assertEqual(explicit.archiveSkipForwardSeconds, 300, "legacy fills the unset direction")
    for each seconds in [10, 15, 30, 60, 120, 300]
        assertEqual(normalizeDevicePreferences({recordingSkipForwardSeconds: seconds}).recordingSkipForwardSeconds, seconds, "supported skip survives")
    end for
    assertEqual(normalizeDevicePreferences({archiveSkipBackSeconds: 45}).archiveSkipBackSeconds, 60, "unsupported skip rejected")
    assertEqual(normalizeDevicePreferences({recordingSkipBackSeconds: "15"}).recordingSkipBackSeconds, 30, "malformed stored skip rejected")
    assertEqual(normalizeDevicePreferences({archiveskipbackseconds: 15}).archiveSkipBackSeconds, 15, "lowercased Settings alias survives reload")
    assertEqual(normalizeDevicePreferences({videoScale: "wrong"}).videoScale, "fit", "invalid scale fallback")
    device = normalizeDevicePreferences(invalid)
    assertEqual(resolveRemoteAction(device.remoteMap, "guide", "replay"), "jumpToNow", "guide replay default")
    assertEqual(resolveRemoteAction(device.remoteMap, "player", "replay"), "recentChannels", "player replay default")
    assertEqual(device.networkTimeoutSeconds, 20, "safe request timeout default")
    assertEqual(device.refreshSeconds, 300, "safe active refresh default")
    assertEqual(device.infoHints, true, "overlay hints default on")
    assertEqual(device.infoOnTune, true, "info card pops up on channel change by default")
    assertEqual(device.autoRecoverFrozen, true, "frozen-picture recovery is automatic by default")
    assertEqual(normalizeDevicePreferences({autoRecoverFrozen: false}).autoRecoverFrozen, false, "automatic recovery can be turned off")
    assertEqual(normalizeDevicePreferences({autorecoverfrozen: false}).autoRecoverFrozen, false, "lowercased Settings alias survives reload")
    assertEqual(normalizeDevicePreferences({autoRecoverFrozen: "false"}).autoRecoverFrozen, true, "malformed value keeps the default")
    assertEqual(normalizeDevicePreferences({infoOnTune: false}).infoOnTune, false, "info card pop-up can be turned off")
    assertEqual(device.guideTuneInMini, false, "Guide tunes go fullscreen by default")
    wrongCase = {}
    wrongCase.setModeCaseSensitive()
    wrongCase.audioGuide = false
    wrongCase.audioguide = true
    wrongCase.themePreset = "aerio"
    wrongCase.themepreset = "lavender"
    repaired = normalizeDevicePreferences(wrongCase)
    assertEqual(repaired.audioGuide, true, "displayed Audio Guide choice migrates to runtime field")
    assertEqual(repaired.themePreset, "lavender", "displayed theme choice migrates to runtime field")
    assertEqual(normalizeDevicePreferences({themePreset: "primetime"}).themePreset, "primetime", "the Primetime theme is a valid choice")
    assertEqual(normalizeDevicePreferences({themePreset: "neon"}).themePreset, "aerio", "an unknown theme falls back to the default")
    lowered = {}
    lowered.setModeCaseSensitive()
    lowered.infoontune = false
    assertEqual(normalizeDevicePreferences(lowered).infoOnTune, false, "info card pop-up choice survives a lowercased native reload")
    migratedRemote = normalizeDevicePreferences({guideReplayAction: "options", playerReplayAction: "rewind"})
    assertEqual(migratedRemote.guideReplayAction, invalid, "legacy guide preference removed")
    assertEqual(resolveRemoteAction(migratedRemote.remoteMap, "guide", "replay"), "openOptions", "legacy guide preference migrates")
    assertEqual(resolveRemoteAction(migratedRemote.remoteMap, "player", "replay"), "rewindHistory", "legacy player preference migrates")
    assertEqual(normalizeDevicePreferences({remoteMap: {version: 1, preset: "custom", player: {replay: "none"}}}).remoteMap.preset, "custom", "custom remote map persists")
    assertEqual(normalizeAccountPreferences({videoAspects: {a: "4:3", b: "invalid"}}).videoAspects.count(), 1, "only valid per-channel aspect overrides survive")
    assertEqual(normalizePreferenceStore({schema: 2}).schema, 2, "newer schema is not downgraded")
    assertEqual(normalizePreferenceStore("bad").schema, 1, "corrupt root fallback")
    legacy = {favoriteIds: [1, "2", "2"], group: "group:3", lastChannel: "a"}
    a = accountPreferences(store, "url|A", "url|A", legacy)
    assertEqual(a.favoriteIds.count(), 2, "legacy favorites dedup")
    assertEqual(a.group, "group:3", "legacy selected group")
    assertEqual(a.startupBehavior, "guide", "guide no-autoplay default")
    assertEqual(a.whatsNewVersion, "", "what's new starts unread")
    assertEqual(normalizeAccountPreferences({startupBehavior: "mini", whatsNewVersion: "0.3.29"}).startupBehavior, "mini", "valid mini startup survives")
    assertEqual(normalizeAccountPreferences({dvrPreRollMinutes: 10, dvrPostRollMinutes: 15}).dvrPostRollMinutes, 15, "bounded account DVR padding survives")
    assertEqual(normalizeAccountPreferences({dvrPreRollMinutes: 999}).dvrPreRollMinutes, 0, "invalid DVR padding rejected")
    wrongAccount = {}
    wrongAccount.setModeCaseSensitive()
    wrongAccount.startupBehavior = "guide"
    wrongAccount.startupbehavior = "mini"
    wrongAccount.vodEnabled = true
    wrongAccount.vodenabled = false
    repairedAccount = normalizeAccountPreferences(wrongAccount)
    assertEqual(repairedAccount.startupBehavior, "mini", "displayed startup choice migrates")
    assertEqual(repairedAccount.vodEnabled, false, "displayed VOD choice migrates")
    assertEqual(accountPreferences(store, "url|B", "url|A", legacy).favoriteIds.count(), 0, "legacy isolation")
    assertEqual(preferenceScope("url|A") <> preferenceScope("url|a"), true, "case sensitive identity")
    a = recordWatched(a, "a")
    a = recordWatched(a, "b")
    assertEqual(a.previous, "a", "actual previous channel")
    assertEqual(previousWatched(a, "b"), "a", "zap back")
    assertEqual(previousWatched(a, "failed-pending"), "b", "failed tune does not become watched")
    a = recordWatched(a, "b")
    assertEqual(a.previous, "a", "pause/resume does not overwrite previous")
    a = recordWatched(a, "a")
    assertEqual(a.previous, "b", "repeated zap toggles")
    assertEqual(a.recent.count(), 2, "recent dedup")
    for i = 1 to 40
        a = recordWatched(a, "c" + i.toStr())
    end for
    assertEqual(a.recent.count(), 25, "bounded recent ring")
    assertEqual(a.recent[0], "c40", "most recent first")
    a = reconcileWatchHistory(a, [{uuid: "c40"}, {uuid: "c37"}])
    assertEqual(a.recent.count(), 2, "removed/denied channels pruned")
    assertEqual(a.previous, "", "removed previous cleared")
    store.accounts[preferenceScope("url|A")] = a
    assertEqual(accountPreferences(store, "url|B").recent.count(), 0, "account separation")
    merged = mergeAccountPreferences(a, {group: "favorites"})
    assertEqual(merged.recent.count(), 2, "guide updates preserve history")
    assertEqual(a.group, "group:3", "merge does not mutate original")
    registry = {
        data: "original", failWrite: false, failFlush: false
        read: function(key as string) as string
            return m.data
        end function
        write: function(key as string, value as string) as boolean
            if m.failWrite then return false
            m.data = value
            return true
        end function
        flush: function() as boolean
            return not m.failFlush
        end function
    }
    assertEqual(savePreferenceStore(registry, store, 10), false, "quota fails before replacing data")
    assertEqual(registry.data, "original", "oversize leaves persisted record")
    registry.failWrite = true
    assertEqual(savePreferenceStore(registry, store), false, "write failure is visible")
    registry.failWrite = false
    registry.failFlush = true
    assertEqual(savePreferenceStore(registry, store), false, "flush failure is visible")
    assertEqual(registry.data, "original", "flush failure rolls back")
    registry.failFlush = false
    assertEqual(savePreferenceStore(registry, store), true, "valid save")
    assertEqual(loadPreferenceStore(registry).accounts[preferenceScope("url|A")].recent.count(), 2, "reload history")
    assertEqual(savePreferenceStore(registry, normalizePreferenceStore({schema: 2})), false, "future schema write refused")
    curatedStore = defaultPreferenceStore()
    curated = vodNormalize({id: 301, uuid: "saved", name: "Saved"}, "movie")
    curated.authorization = "A"
    entries = vodStateUpdate([], curated, {watchlist: true, hidden: true})
    for i = 1 to 30
        episode = vodNormalize({id: i, uuid: "ep-" + i.toStr(), name: "Episode"}, "episode")
        entries = vodStateUpdate(entries, episode, {position: 100, duration: 1000})
    end for
    curatedStore.accounts[preferenceScope("url|A")] = {vod: entries}
    other = vodNormalize({id: 302, uuid: "other", name: "Other"}, "movie")
    other.authorization = "B"
    curatedStore.accounts[preferenceScope("url|B")] = {vod: vodStateUpdate([], other, {watchlist: true})}
    assertEqual(savePreferenceStore(registry, curatedStore), true, "bounded curation saved to account registry")
    restored = loadPreferenceStore(registry)
    assertEqual(restored.accounts[preferenceScope("url|A")].vod.count(), 21, "curation and recent progress reload")
    assertEqual(vodStateEntry(restored.accounts[preferenceScope("url|A")].vod, curated).hidden, true, "older explicit choice survives relaunch")
    assertEqual(vodShelfEntries(restored.accounts[preferenceScope("url|A")].vod, "hidden", {movies: "allowed", series: "allowed", authorization: "A"}).count(), 1, "saved choice appears after relaunch")
    assertEqual(vodShelfEntries(restored.accounts[preferenceScope("url|B")].vod, "watchlist", {movies: "allowed", series: "allowed", authorization: "A"}).count(), 0, "another account cannot see this shelf")
    assertEqual(vodShelfEntries(restored.accounts[preferenceScope("url|B")].vod, "watchlist", {movies: "allowed", series: "allowed", authorization: "B"}).count(), 1, "second account sees its own shelf")
    assertEqual(vodStateEntry(restored.accounts[preferenceScope("url|B")].vod, curated).watchlist, false, "account choices isolated")
    replacement = vodNormalize({id: 303, uuid: "replace", name: "Replace"}, "movie")
    curatedStore.accounts[preferenceScope("url|A")].vod = vodStateUpdate(entries, replacement, {hidden: true})
    registry.failWrite = true
    assertEqual(savePreferenceStore(registry, curatedStore), false, "new curation write failure reported")
    registry.failWrite = false
    assertEqual(vodStateEntry(loadPreferenceStore(registry).accounts[preferenceScope("url|A")].vod, replacement).hidden, false, "failed write leaves prior choices")
    registry.failFlush = true
    assertEqual(savePreferenceStore(registry, curatedStore), false, "new curation flush failure reported")
    registry.failFlush = false
    assertEqual(vodStateEntry(loadPreferenceStore(registry).accounts[preferenceScope("url|A")].vod, replacement).hidden, false, "failed flush restores prior choices")
    assertEqual(savePreferenceStore(registry, curatedStore, 10), false, "curation quota failure reported")
    assertEqual(vodStateEntry(loadPreferenceStore(registry).accounts[preferenceScope("url|A")].vod, curated).watchlist, true, "quota failure leaves prior choices")
    policy = {
        values: {}, failFlush: false
        read: function(key as string) as string
            if m.values.doesExist(key) then return m.values[key]
            return ""
        end function
        write: function(key as string, value as string) as boolean
            m.values[key] = value
            return true
        end function
        delete: function(key as string) as boolean
            m.values.delete(key)
            return true
        end function
        flush: function() as boolean
            return not m.failFlush
        end function
    }
    assertEqual(loadRememberPolicy(policy), true, "legacy default preserves existing opt-in behavior")
    policy.values.apiKey = "test-key"
    assertEqual(saveRememberPolicy(policy, false), true, "save Off")
    assertEqual(policy.read("apiKey"), "", "Off deletes previously saved key immediately")
    assertEqual(loadRememberPolicy(policy), false, "Off survives independent reload")
    policy.values.rememberApiKey = "corrupt"
    assertEqual(loadRememberPolicy(policy), false, "malformed policy does not opt in")
    assertEqual(saveRememberPolicy(policy, true), true, "save On without credential")
    assertEqual(policy.read("apiKey"), "", "On does not persist unvalidated credentials")
    policy.failFlush = true
    assertEqual(saveRememberPolicy(policy, false), false, "policy flush failure surfaced")
    print "ALL TESTS PASSED"
end sub

sub assertEqual(actual as dynamic, expected as dynamic, label as string)
    if actual <> expected
        print "FAIL: "; label; " expected="; expected; " actual="; actual
        stop
    end if
end sub
