sub main()
    baseline = {profilesBaseline: true, movies: "allowed", series: "allowed", dvr: "manage"}
    baselineRoot = settingsHubEntries("", baseline)
    if baselineRoot.count() <> 9 then stop
    if baselineRoot[3].page <> "movies" then stop
    for each entry in baselineRoot
        if type(entry.page) <> "String" and type(entry.page) <> "roString" then stop
    end for
    if settingsHubEntries("connection", baseline)[1].page <> "profiles" then stop
    baseline.profileRows = [{id: "local-profile", title: "Example (Active) — Standard"}]
    profilesPage = settingsHubEntries("profiles", baseline)
    if profilesPage.count() <> 3 or profilesPage[0].action <> "profile-edit" or profilesPage[0].profileId <> "local-profile" then stop
    if profilesPage[1].action <> "profiles-add" or profilesPage[2].action <> "profiles-ask" then stop
    model = {device: normalizeDevicePreferences(invalid), guide: normalizeGuideSettings(invalid), vodEnabled: true, startupBehavior: "guide", whatsNewVersion: "", version: "0.3.29", movies: "denied", series: "unknown", catchup: "allowed"}
    root = settingsHubEntries("", model)
    if root.count() <> 7 or root[0].page <> "connection" or root[1].page <> "live" or root[2].page <> "player" or root[6].page <> "about" then stop
    if root[3].page <> "appearance" or root[5].page <> "remote" then stop
    general = settingsHubEntries("general", model)
    if general.count() <> 5 then stop
    model.movies = "allowed"
    root = settingsHubEntries("", model)
    if root.count() <> 8 or root[3].page <> "movies" then stop
    if settingsHubEntries("general", model).count() <> 5 then stop
    movies = settingsHubEntries("movies", model)
    if movies.count() <> 3 then stop
    scale = movies[2]
    if scale.key <> "vodDisplayScale" or scale.scope <> "device" then stop
    if FormatJson(scale.values) <> "[85,100,115,125,135,150]" then stop
    if settingsHubValue(model, "device", scale.key) <> 100 then stop
    for each value in scale.values
        if not settingsHubChangeAllowed(model, "device", scale.key, value) then stop
    end for
    if settingsValueText(115, scale.key) <> "115%" then stop
    if settingsHubChangeAllowed(model, "device", scale.key, 92) then stop
    if settingsHubChangeAllowed(model, "device", scale.key, "115") then stop
    if settingsHubChangeAllowed(model, "account", scale.key, 115) then stop
    if settingsHubChangeAllowed({userRole: "child", movies: "allowed"}, "device", scale.key, 115) then stop
    if settingsHubChangeAllowed({movies: "denied", series: "unknown"}, "device", scale.key, 115) then stop
    if not settingsHubChangeAllowed({movies: "denied", series: "allowed"}, "device", scale.key, 115) then stop
    store = defaultPreferenceStore()
    store.device = setCanonicalPreference({textSize: 120, subtextSize: 110}, scale.key, 135)
    restored = normalizePreferenceStore(ParseJson(FormatJson(store)))
    if restored.device[scale.key] <> 135 or restored.device.textSize <> 120 or restored.device.subtextSize <> 110 then stop
    restored.device.setModeCaseSensitive()
    restored.device[scale.key] = 135
    if settingsHubValue({device: restored.device}, "device", scale.key) <> 135 then stop
    if normalizeDevicePreferences({vodDisplayScale: 120})[scale.key] <> 100 then stop
    if normalizeDevicePreferences({vodDisplayScale: "135"})[scale.key] <> 100 then stop
    if normalizeDevicePreferences({vodDisplayScale: true})[scale.key] <> 100 then stop
    model.dvr = "manage"
    root = settingsHubEntries("", model)
    if root.count() <> 9 or root[4].page <> "dvr" then stop
    if settingsHubEntries("dvr", model).count() <> 2 then stop
    if settingsHubEntries("general", model).count() <> 5 then stop
    player = settingsHubEntries("player", model)
    skipKeys = ["archiveSkipBackSeconds", "archiveSkipForwardSeconds", "recordingSkipBackSeconds", "recordingSkipForwardSeconds"]
    for i = 0 to 3
        if player[i].key <> skipKeys[i] or player[i].values.count() <> 6 or player[i].values[0] <> 10 or player[i].values[5] <> 300 then stop
        if not settingsHubChangeAllowed(model, "device", skipKeys[i], 15) or settingsHubChangeAllowed(model, "device", skipKeys[i], 45) then stop
    end for
    if settingsValueText(10, "archiveSkipBackSeconds") <> "10 seconds" or settingsValueText(60, "recordingSkipForwardSeconds") <> "1 minute" then stop
    if settingsValueText(300, "archiveSkipForwardSeconds") <> "5 minutes" then stop
    if player[5].key <> "liveTransport" or not settingsHubChangeAllowed(model, "device", "liveTransport", "hls") then stop
    if player[6].key <> "liveStartupRetries" or not settingsHubChangeAllowed(model, "device", "liveStartupRetries", 3) then stop
    if player[7].key <> "radioDefault" or player[7].scope <> "device" then stop
    sidebarStyle = invalid
    for each entry in settingsHubEntries("appearance", model)
        if entry.key = "sidebarLayout" then sidebarStyle = entry
    end for
    if sidebarStyle = invalid or sidebarStyle.scope <> "guide" or sidebarStyle.values[0] <> "shift" or sidebarStyle.values[1] <> "overlay" then stop
    if settingsValueText("overlay", "sidebarLayout") <> "Overlay the guide" or settingsValueText("shift", "sidebarLayout") <> "Shift the guide" then stop
    if player[9].key <> "autoRecoverFrozen" or not settingsHubChangeAllowed(model, "device", "autoRecoverFrozen", false) then stop
    if settingsHubValue(model, "device", "radioDefault") <> false then stop
    if not settingsHubChangeAllowed(model, "device", "radioDefault", true) then stop
    if settingsHubChangeAllowed(model, "device", "radioDefault", "true") then stop
    if not settingsHubChangeAllowed(model, "device", "liveStartupRetries", 0) then stop
    if settingsHubChangeAllowed(model, "device", "liveStartupRetries", 4) then stop
    if settingsValueText(0, "liveStartupRetries") <> "No automatic retries" then stop
    if settingsValueText(3, "liveStartupRetries") <> "3 retries" then stop
    if settingsHubChangeAllowed(model, "device", "liveTransport", "unsupported") then stop
    if settingsHubChangeAllowed(model, "device", "archiveSkipSeconds", 120) then stop ' legacy key is not writable
    if settingsHubChangeAllowed(model, "device", "apiKey", "private") then stop
    theme = normalizeDevicePreferences(invalid)
    theme["themePreset"] = "midnight"
    if normalizeDevicePreferences(theme).themePreset <> "midnight" then stop
    if settingsHubValue({device: theme}, "device", "themePreset") <> "midnight" then stop
    if not settingsHubChangeAllowed(model, "device", "themePreset", "midnight") then stop
    if settingsHubChangeAllowed(model, "guide", "categoryColors", true) then stop
    for each entry in settingsHubEntries("appearance", model)
        if entry.key = "categoryColors" then stop
    end for
    oldDevice = ParseJson("{" + chr(34) + "themePreset" + chr(34) + ":" + chr(34) + "aerio" + chr(34) + "," + chr(34) + "themepreset" + chr(34) + ":" + chr(34) + "aerio" + chr(34) + "}")
    updatedDevice = setCanonicalPreference(oldDevice, "themePreset", "midnight")
    if normalizeDevicePreferences(updatedDevice).themePreset <> "midnight" then stop
    if updatedDevice.keys().count() <> 1 or updatedDevice["themePreset"] <> "midnight" then stop
    accountAlias = ParseJson("{" + chr(34) + "vodEnabled" + chr(34) + ":true," + chr(34) + "vodenabled" + chr(34) + ":true}")
    account = setCanonicalPreference(accountAlias, "vodEnabled", false)
    if account.keys().count() <> 1 or account["vodEnabled"] <> false then stop
    if settingsHubChangeAllowed(model, "guide", "historyDays", 365) then stop
    for days = 1 to 14
        if not settingsHubChangeAllowed(model, "guide", "futureDays", days) then stop
        if not settingsHubChangeAllowed(model, "guide", "historyDays", days) then stop
    end for
    if not settingsHubChangeAllowed(model, "guide", "futureDays", 30) then stop
    if settingsHubChangeAllowed(model, "guide", "futureDays", 0) then stop
    live = settingsHubEntries("live", model)
    if live[3].key <> "guideDensity" or live[4].key <> "guideDisplayScale" or live[4].scope <> "guide" then stop
    if FormatJson(live[4].values) <> "[90,100,110,120]" then stop
    if settingsValueText(90, live[4].key) <> "90%" then stop
    if not settingsHubChangeAllowed(model, "guide", live[4].key, 120) then stop
    if settingsHubChangeAllowed(model, "guide", live[4].key, 115) then stop
    if settingsHubChangeAllowed(model, "device", live[4].key, 120) then stop
    if live[8].key <> "showSubtitles" or live[8].values[0] <> true or live[8].values[1] <> false then stop
    if instr(1, live[8].title, "Preview") = 0 then stop
    if settingsValueText(25, "channelLogoSize") <> "2.5%" or settingsValueText(100, "channelLogoSize") <> "10%" then stop
    if not settingsHubChangeAllowed(model, "guide", "channelLogoSize", 250) then stop
    if settingsHubChangeAllowed(model, "guide", "channelLogoSize", 125) then stop
    if not settingsHubChangeAllowed(model, "guide", "roundedGuideLogos", true) then stop
    if not settingsHubChangeAllowed(model, "guide", "roundedProgramCells", true) then stop
    if not settingsHubChangeAllowed(model, "guide", "guideStyle", "broadcast") then stop
    if settingsHubChangeAllowed(model, "guide", "guideStyle", "neon") then stop
    if not settingsHubChangeAllowed(model, "device", "trueBlack", true) then stop
    if settingsHubChangeAllowed(model, "device", "trueBlack", "true") then stop
    remote = settingsHubEntries("remote", model)
    if remote.count() <> 4 or remote[0].page <> "remotePlayer" then stop
    if remote[2].key <> "guideTuneInMini" or remote[2].scope <> "device" or remote[2].values[0] <> false then stop
    if settingsValueText(true, "guideTuneInMini") <> "Mini-player (OK again for full screen)" or settingsValueText(false, "guideTuneInMini") <> "Full screen" then stop
    if not settingsHubChangeAllowed(model, "device", "guideTuneInMini", true) then stop
    remotePlayer = settingsHubEntries("remotePlayer", model)
    if remotePlayer.count() <> 9 or remotePlayer[0].slot <> "okShort" then stop
    remoteGuide = settingsHubEntries("remoteGuide", model)
    if remoteGuide.count() <> 9 or remoteGuide[0].slot <> "okShort" then stop
    if remoteGuide[8].slot <> "backShort" or remoteGuide[8].title <> "Back" or remoteGuide[8].values[0] <> "backLadder" then stop
    if settingsHubEntries("remotePlayer", model)[0].values[0] <> "toggleInfo" then stop
    if not settingsHubChangeAllowed(model, "account", "startupBehavior", "mini") then stop
    if not settingsHubChangeAllowed(model, "device", "networkTimeoutSeconds", 30) then stop
    general = settingsHubEntries("general", model)
    if general[general.count() - 1].key <> "audioGuide" then stop
    if settingsHubEntries("about", model).count() < 3 then stop
    model.movies = "denied"
    model.series = "denied"
    if settingsHubChangeAllowed(model, "account", "vodEnabled", true) then stop
    if settingsHubChangeAllowed(model, "account", "dvrPreRollMinutes", 5) <> true then stop
    model.dvr = "denied"
    if settingsHubChangeAllowed(model, "account", "dvrPreRollMinutes", 5) then stop
    model.catchup = "denied"
    if settingsHubEntries("player", model).count() <> 6 then stop
    if settingsHubChangeAllowed(model, "device", "archiveSkipBackSeconds", 120) then stop
    if settingsHubChangeAllowed(model, "device", "recordingSkipBackSeconds", 120) then stop
    model.dvr = "view"
    if not settingsHubChangeAllowed(model, "device", "recordingSkipBackSeconds", 120) then stop
    if settingsHubChangeAllowed(model, "device", "archiveSkipBackSeconds", 120) then stop
    model.dvr = "denied"
    model.catchup = "allowed"
    model.movies = "allowed"
    model.dvr = "manage"
    seen = {}
    for each category in settingsHubEntries("", model)
        for each setting in settingsHubEntries(category.page, model)
            if setting.key <> invalid
                id = setting.scope + ":" + setting.key
                if seen.doesExist(id) then stop ' a setting must have one canonical category
                seen[id] = true
                for each value in setting.values
                    if not settingsHubChangeAllowed(model, setting.scope, setting.key, value) then stop
                end for
            end if
        end for
    end for
    for each required in ["guide:historyDays", "device:audioMode", "account:vodEnabled", "account:dvrPreRollMinutes", "device:textSize", "device:networkTimeoutSeconds"]
        if not seen.doesExist(required) then stop
    end for
    m.devicePreferences = normalizeDevicePreferences(invalid)
    m.preferenceStore = {device: m.devicePreferences}
    m.saveOk = true
    m.applyCount = 0
    custom = setRemoteAction(defaultRemoteMap(), "guide", "replay", "openOptions")
    custom = setRemoteAction(custom, "guide", "backShort", "resumePlayer")
    if not persistRemoteMap(custom) then stop
    if resolveRemoteAction(m.published.remoteMap, "guide", "replay") <> "openOptions" then stop
    if resolveRemoteAction(normalizeDevicePreferences(ParseJson(FormatJson(m.preferenceStore.device))).remoteMap, "guide", "backShort") <> "resumePlayer" then stop
    if m.applyCount <> 1 then stop
    m.saveOk = false
    if persistRemoteMap(resetRemoteMap()) then stop
    if resolveRemoteAction(m.published.remoteMap, "guide", "replay") <> "openOptions" then stop
    if resolveRemoteAction(m.preferenceStore.device.remoteMap, "guide", "replay") <> "openOptions" then stop
    m.saveOk = true
    if not persistRemoteMap(resetRemoteMap()) then stop
    if resolveRemoteAction(m.published.remoteMap, "guide", "replay") <> "jumpToNow" then stop
    if resolveRemoteAction(m.published.remoteMap, "guide", "backShort") <> "backLadder" then stop
    if m.applyCount <> 3 then stop
    m.preferenceStore.device = normalizeDevicePreferences({themePreset: "sunset"})
    m.devicePreferences = normalizeDevicePreferences({themePreset: "forest"})
    m.saveOk = false
    if persistRemoteMap(custom) then stop
    if m.preferenceStore.device.themePreset <> "sunset" or m.devicePreferences.themePreset <> "forest" then stop
    checkPermissionsPage()
    print "ALL TESTS PASSED"
end sub

function persistPreferences() as boolean
    m.preferenceStore.device = m.devicePreferences
    return m.saveOk
end function

sub applyDevicePreferences()
    m.published = copyJson(m.devicePreferences)
    m.applyCount++
end sub

' e3e.32: read-only Dispatcharr permission facts with a manual refresh.
sub checkPermissionsPage()
    model = {permissionsAvailable: true, capabilityLevel: 1, movies: "allowed", series: "denied", catchup: "unknown", dvr: "view", serverVersion: "0.31.0", capabilityFetchedAt: 1000, now: 1000 + 600}
    connection = settingsHubEntries("connection", model)
    if connection[connection.count() - 1].page <> "permissions" then stop
    rows = settingsHubEntries("permissions", model)
    titles = []
    for each row in rows
        titles.push(row.title)
    end for
    if FormatJson(titles) <> FormatJson(["Role: Standard user", "Movies: Allowed", "TV Shows: Not allowed", "Catch-up: Unknown", "DVR: View recordings", "Server: Dispatcharr 0.31.0", "Last checked: 10 minutes ago", "Refresh permissions"]) then stop
    if rows[rows.count() - 1].action <> "refreshPermissions" then stop
    model.capabilityLevel = 10
    model.dvr = "manage"
    model.capabilityFetchedAt = 0
    rows = settingsHubEntries("permissions", model)
    if rows[0].title <> "Role: Administrator" or rows[4].title <> "DVR: Manage recordings" or rows[6].title <> "Last checked: Not yet" then stop
    model.permissionsAvailable = false
    for each entry in settingsHubEntries("connection", model)
        if entry.page = "permissions" then stop ' direct M3U/Xtream connections have no Dispatcharr role
    end for
end sub
