sub refreshSettingsHub()
    info = CreateObject("roAppInfo")
    version = info.getValue("major_version") + "." + info.getValue("minor_version") + "." + info.getValue("build_version")
    model = {account: m.accountIdentity, version: version, device: m.devicePreferences, guide: m.accountPreferences.guide, vodEnabled: m.accountPreferences.vodEnabled <> false, vodTmdbEnabled: m.accountPreferences.vodTmdbEnabled = true, startupBehavior: m.accountPreferences.startupBehavior, dvrPreRollMinutes: m.accountPreferences.dvrPreRollMinutes, dvrPostRollMinutes: m.accountPreferences.dvrPostRollMinutes, whatsNewVersion: m.accountPreferences.whatsNewVersion, movies: m.capabilities.movies, series: m.capabilities.series, catchup: m.capabilities.catchup, dvr: m.capabilities.dvr}
    model.userRole = currentUserSettingsRole()
    entry = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    model.permissionsAvailable = entry <> invalid and m.serverAccountId <> ""
    if model.permissionsAvailable then model.permissionsAvailable = entry.provider = "dispatcharr"
    model.capabilityLevel = m.capabilities.level
    model.serverVersion = m.capabilities.version
    model.capabilityFetchedAt = m.capabilities.fetchedAt
    model.now = CreateObject("roDateTime").asSeconds()
    model.profileRows = []
    if m.profileBaselineReady = true
        context = profileBaselineContext()
        model.profilesBaseline = context <> invalid
        if context <> invalid
            model.profilesAskAtLaunch = context.store.askAtLaunch
            for each profile in userProfileSorted(context.store.profiles)
                title = profile.displayName
                if profile.id = context.store.active then title += " (Active)"
                label = "Standard"
                if profile.role = "admin" then label = "Admin"
                if profile.role = "child" then label = "Child"
                title += " — " + label
                if profile.pinType <> "none" then title += " — PIN"
                model.profileRows.push({id: profile.id, title: title})
            end for
        end if
    end if
    m.settingsHub.model = userViewEvent(model, currentUserSessionId())
end sub

function currentUserSettingsRole() as string
    if m.scopedPreferencesRequired <> true then return "user"
    if type(m.userProfileStore) <> "roAssociativeArray" or type(m.activeUserScope) <> "roAssociativeArray" then return "restricted"
    if m.userProfileStore.readOnly = true or type(m.userProfileStore.profiles) <> "roArray" then return "restricted"
    if m.userProfileStore.active <> m.activeUserScope.profileId or m.activeUserScope.playlistId <> m.selectedConnectionId then return "restricted"
    for each profile in m.userProfileStore.profiles
        if profile.id = m.userProfileStore.active
            if type(profile.userId) <> "Integer" and type(profile.userId) <> "roInt" and type(profile.userId) <> "roInteger" and type(profile.userId) <> "LongInteger" and type(profile.userId) <> "roLongInteger" then return "restricted"
            if profile.userId.toStr() <> m.activeUserScope.accountId then return "restricted"
            if profile.role = "user" or profile.role = "admin" or profile.role = "child" then return profile.role
        end if
    end for
    return "restricted"
end function

sub openSettingsHub()
    if userProfileUiClosed() then return
    if m.page <> "guide" then return
    m.guide.active = false
    m.page = "settings"
    refreshSettingsHub()
    m.settingsHub.active = true
end sub

sub closeSettingsHub()
    m.settingsHub.active = false
    if m.page <> "settings" then return
    m.page = "guide"
    m.guide.visible = true
    m.guide.active = true
    resumePendingVodDeepLink()
end sub

' Two-step Back: the Settings root returns to its tab before the Live TV grid.
sub onSettingsHubBack()
    if m.page <> "settings" then return
    closeSettingsHub()
    if m.page = "guide" then m.guide.focusTab = "settings"
end sub

sub onSettingsHubSelection(event as object)
    if userProfileGateClosed() then return
    if not m.settingsHub.isSameNode(event.getRoSGNode()) or m.page <> "settings" then return
    item = event.getData()
    if not userEventCurrent(item) then return
    if item.account <> m.accountIdentity then return
    roleModel = {userRole: currentUserSettingsRole()}
    if not settingsHubActionAllowed(roleModel, item.action) then return
    if item.action = "profiles-manage"
        openUserProfileManagement()
        return
    end if
    if item.action = "profiles-baseline"
        m.settingsHub.callFunc("openProfilesPage")
        return
    end if
    if item.action = "profiles-add"
        beginProfileBaselineAdd()
        return
    end if
    if item.action = "profile-edit"
        if profileBaselineContext() = invalid then return
        openUserProfileManagement()
        showProfileManagementEditor(textValue(item.profileId))
        return
    end if
    if item.action = "profiles-ask"
        context = profileBaselineContext()
        if context = invalid then return
        candidate = setCanonicalPreference(context.store, "askAtLaunch", not context.store.askAtLaunch)
        if commitUserProfileStore(m.registry, context.store, candidate, {}, context.connection.remember).ok
            m.userProfileStore = candidate
            refreshSettingsHub()
        else
            showNotice("Could not save the launch choice.")
        end if
        return
    end if
    if item.action = "connection"
        closeSettingsHub()
        showConnection()
        return
    end if
    if item.action = "refreshPermissions"
        if m.capabilityTask <> invalid
            showNotice("Already checking permissions...")
            return
        end if
        refreshCapabilities()
        if m.capabilityTask <> invalid then showNotice("Checking permissions...") else showNotice("Permissions can't be checked right now.")
        return
    end if
    if item.action = "markWhatsNew"
        m.accountPreferences.whatsNewVersion = textValue(item.value)
        if not persistAccountPreferences() then showNotice("What's New will be shown again because this choice could not be saved.")
        refreshSettingsHub()
        return
    end if
    if item.action = "applyRecommendations"
        m.settingsHub.callFunc("recommendationsApplied", applyRecommendedSettings(item.changes))
        return
    end if
    if item.action = "setRemoteAction"
        persistRemoteMap(setRemoteAction(m.devicePreferences.remoteMap, item.context, item.slot, item.value))
        refreshSettingsHub()
        return
    end if
    if item.action = "resetRemoteMap"
        persistRemoteMap(resetRemoteMap())
        refreshSettingsHub()
        return
    end if
    if item.action = "resetAppearance"
        before = copyJson(m.devicePreferences)
        beforeStore = copyJson(m.preferenceStore)
        defaults = {themePreset: "aerio", appearanceMode: "dark", trueBlack: false, customAccent: "", panelStyle: "translucent", textSize: 100, subtextSize: 100, contrastMode: "standard"}
        for each field in defaults
            m.devicePreferences = setCanonicalPreference(m.devicePreferences, field, defaults[field])
        end for
        m.devicePreferences = normalizeDevicePreferences(m.devicePreferences)
        if not persistPreferences()
            m.devicePreferences = before
            m.preferenceStore = beforeStore
        end if
        applyDevicePreferences()
        refreshSettingsHub()
        return
    end if
    if type(item.scope) <> "String" and type(item.scope) <> "roString" then return
    if type(item.key) <> "String" and type(item.key) <> "roString" then return
    admissionModel = m.settingsHub.model
    if type(admissionModel) <> "roAssociativeArray" then return
    admissionModel = setCanonicalPreference(admissionModel, "userRole", currentUserSettingsRole())
    allowed = settingsHubChangeAllowed(admissionModel, item.scope, item.key, item.value)
    if not allowed then return
    if item.scope = "device"
        before = copyJson(m.devicePreferences)
        beforeStore = copyJson(m.preferenceStore)
        m.devicePreferences = normalizeDevicePreferences(setCanonicalPreference(m.devicePreferences, item.key, item.value))
        if not persistPreferences()
            m.devicePreferences = before
            m.preferenceStore = beforeStore
            applyDevicePreferences()
            refreshSettingsHub()
            return
        end if
        applyDevicePreferences()
        if item.key = "clockFormat" then applyClockFormat()
        if item.key = "videoScale" and m.playingChannel <> invalid then applyVideoLayout()
    else if item.scope = "guide"
        before = copyJson(m.accountPreferences.guide)
        settings = m.guide.callFunc("applyHubGuideSetting", item.key, item.value)
        if settings <> invalid then m.accountPreferences.guide = settings
        if not persistAccountPreferences()
            m.accountPreferences.guide = before
            m.guide.callFunc("applyHubGuideSetting", item.key, before[lcase(item.key)])
            m.preferenceStore.accounts[preferenceScope(m.accountIdentity)] = m.accountPreferences
            refreshSettingsHub()
            return
        end if
    else if item.scope = "account"
        before = copyJson(m.accountPreferences)
        m.accountPreferences = setCanonicalPreference(m.accountPreferences, item.key, item.value)
        if not persistAccountPreferences()
            m.accountPreferences = before
            m.preferenceStore.accounts[preferenceScope(m.accountIdentity)] = before
            refreshSettingsHub()
            return
        end if
        updateLibraryPermissions()
    end if
    refreshSettingsHub()
end sub

function persistRemoteMap(map as object) as boolean
    before = copyJson(m.devicePreferences)
    beforeStore = copyJson(m.preferenceStore)
    m.devicePreferences.remoteMap = map
    m.devicePreferences = normalizeDevicePreferences(m.devicePreferences)
    saved = persistPreferences()
    if not saved
        m.devicePreferences = before
        m.preferenceStore = beforeStore
    end if
    ' SceneGraph fields are copies: Guide must receive the effective map again,
    ' including the restored map after a failed write.
    applyDevicePreferences()
    return saved
end function

' Recommended Settings: device-scope values only, each re-admitted against the
' current Settings model, saved in one write. Returns the applied count, or 0
' when nothing was valid or the write failed (preferences are restored).
function applyRecommendedSettings(changes as dynamic) as integer
    if type(changes) <> "roArray" then return 0
    admissionModel = m.settingsHub.model
    if type(admissionModel) <> "roAssociativeArray" then return 0
    admissionModel = setCanonicalPreference(admissionModel, "userRole", currentUserSettingsRole())
    before = copyJson(m.devicePreferences)
    beforeStore = copyJson(m.preferenceStore)
    candidate = m.devicePreferences
    applied = 0
    clockChanged = false
    for each change in changes
        if type(change) = "roAssociativeArray"
            key = change.key
            if (type(key) = "String" or type(key) = "roString") and deviceRecommendationKeyAllowed(key)
                if settingsHubChangeAllowed(admissionModel, "device", key, change.value)
                    candidate = setCanonicalPreference(candidate, key, change.value)
                    applied++
                    if key = "clockFormat" then clockChanged = true
                end if
            end if
        end if
    end for
    if applied = 0 then return 0
    m.devicePreferences = normalizeDevicePreferences(candidate)
    if not persistPreferences()
        m.devicePreferences = before
        m.preferenceStore = beforeStore
        applyDevicePreferences()
        refreshSettingsHub()
        return 0
    end if
    applyDevicePreferences()
    if clockChanged then applyClockFormat()
    refreshSettingsHub()
    return applied
end function

' Only the device-local settings the recommender can suggest.
function deviceRecommendationKeyAllowed(key as string) as boolean
    for each allowed in ["audioMode", "networkTimeoutSeconds", "liveStartupRetries", "audioGuide", "clockFormat"]
        if key = allowed then return true
    end for
    return false
end function
