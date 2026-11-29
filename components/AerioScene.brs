sub init()
    ' Initialize closed, then enable the qualified Beta capabilities below.
    ' Per-account/PIN/Child/storage/request gates still own actual admission.
    m.profileChildAccessReady = false
    m.profilePhoneImportReady = false
    m.profileSwitchRosterReady = false
    m.profileDefaultRetirementReady = false
    m.profileSyncWriterReady = false
    m.profileSyncSchedulingReady = false
    m.profileSyncControlsReady = false
    m.profilePickerReady = false
    m.profileNativePinKeyboardReady = false
    ' Legacy internal name retained for shared controllers and probe compatibility.
    m.profileBaselineReady = userProfileReleaseFeaturesReady() or CreateObject("roAppInfo").getValue("aeriotv_profiles_baseline") = "1"
    if m.profileBaselineReady
        m.profilePhoneImportReady = true
        m.profileNativePinKeyboardReady = userProfileReleaseFeaturesReady() or CreateObject("roAppInfo").getValue("aeriotv_profile_voice_pin_test") = "1"
        if CreateObject("roAppInfo").getValue("aeriotv_profile_directions_test") = "1" then m.profileNativePinKeyboardReady = false
        m.profilePickerReady = true
        m.profileSwitchRosterReady = true
        m.profileChildAccessReady = true
        m.profileSyncControlsReady = true
        m.profileSyncWriterReady = true
        m.profileSyncSchedulingReady = true
        m.profileDefaultRetirementReady = true
    end if
    m.profileStartupDeferred = false
    m.profileStartupScreenReady = false
    m.profileStartupRoutingStarted = false
    m.startupGuideReady = false
    m.coldPlaybackClock = m.top.createChild("Timer")
    m.coldPlaybackClock.duration = 0.5
    m.coldPlaybackClock.repeat = true
    m.coldPlaybackClock.observeField("fire", "checkColdPlayback")
    m.profileLaunchPickerResolved = false
    m.profileLaunchPickerDeepLink = false
    m.profileStartupIdentityRefusals = {}
    m.top.observeField("networkLinkEvent", "onProfileSyncNetworkLink")
    m.global.addFields({activeusersession: "", profilegateclosed: false, profileswitchpending: false, profileownsigninpending: false, profileownsigninnonce: "", requestgaterecovery: "", profilesyncflush: ""})
    m.profileGateCover = m.top.findNode("profileGateCover")
    m.profileGateClock = m.top.findNode("profileGateClock")
    m.profileGateClock.observeField("fire", "onProfilePinTick")
    m.profilePinDialog = invalid
    m.profilePinContext = invalid
    m.profileUnlockGrant = invalid
    m.top.focusable = true
    if not userProfileRuntimeSupported(CreateObject("roDeviceInfo").getOSVersion())
        m.profileGateCover.visible = true
        m.global.profilegateclosed = true
        m.top.findNode("profileGateMessage").text = "AerioTV requires Roku OS 14.6 or later. Update your Roku software to continue. Back exits AerioTV."
        m.top.setFocus(true)
        return
    end if
    m.requestGate = CreateObject("roSGNode", "RequestGateTask")
    m.global.addFields({requestGate: m.requestGate, requestGateRequired: true})
    if m.requestGate <> invalid
        m.requestGate.observeField("snapshot", "onRequestGateSnapshot")
        m.requestGate.control = "RUN"
    end if
    m.requestGateBinding = invalid
    m.requestGatePrompt = invalid
    m.requestGateRecheck = invalid
    m.requestGateClock = m.top.createChild("Timer")
    m.requestGateClock.duration = 1
    m.requestGateClock.repeat = true
    m.requestGateClock.observeField("fire", "onRequestGateTick")
    m.requestGateClock.control = "start"
    m.global.addFields({metadataSession: CreateObject("roDeviceInfo").getRandomUUID(), cacheEpoch: CreateObject("roDeviceInfo").getRandomUUID(), networkTimeoutMs: 20000, appearance: {}, audioGuide: false, authHeaderMode: "x-api-key", httpUserAgent: dispatcharrUserAgent(""), httpReferer: ""})
    uiSetColor(m.top, "0x0A1628FF", "backgroundColor")
    m.top.backgroundUri = ""
    m.phoneSetup = m.top.findNode("phoneSetup")
    m.phoneClock = m.top.findNode("phoneSetupClock")
    m.phoneClock.observeField("fire", "onPhoneVerificationTick")
    m.phoneSetup.observeField("payload", "onPhoneSetupPayload")
    m.phoneSetup.observeField("closed", "onPhoneSetupClosed")
    m.phoneSetup.observeField("retryRequested", "onPhoneSetupRetry")
    m.phoneVerifyTask = invalid
    m.phoneDialog = invalid
    m.phonePending = invalid
    m.phoneOptions = invalid
    m.phoneCommittedId = ""
    m.phoneRecoveryRequired = false
    m.vod = m.top.findNode("vodLibrary")
    m.vod.observeField("playRequested", "onVodPlay")
    m.vod.observeField("stateChange", "onVodStateChange")
    m.vod.observeField("bookmark", "onVodBookmark")
    m.vod.observeField("exitRequested", "closeVodLibrary")
    m.vod.observeField("authRejected", "onXtreamVodAuthRejected")
    m.vod.observeField("destination", "onLibraryDestination")
    m.mediaPlayer = m.top.findNode("onDemandPlayer")
    m.mediaPlayer.observeField("closedContext", "onMediaClosed")
    m.mediaPlayer.observeField("progress", "onMediaProgress")
    m.mediaPlayer.observeField("diagnostic", "onMediaDiagnostic")
    m.mediaPlayer.observeField("archiveSeekContext", "onArchiveSeek")
    m.mediaPlayer.observeField("goLiveContext", "onArchiveGoLive")
    m.mediaPlayer.observeField("skipPreference", "onArchiveSkipPreference")
    m.screen = m.top.findNode("screen")
    m.guide = m.top.findNode("guide")
    m.dvr = m.top.findNode("dvrView")
    m.dvr.observeField("closed", "onDvrBack")
    m.dvr.observeField("playRequested", "onDvrPlayRequested")
    m.dvr.observeField("deleted", "onDvrDeleted")
    m.settingsHub = m.top.findNode("settingsHub")
    m.settingsHub.observeField("selection", "onSettingsHubSelection")
    m.settingsHub.observeField("closed", "onSettingsHubBack")
    m.video = m.top.findNode("video")
    m.playerOkDown = false
    m.playerOkTimer = m.top.findNode("playerOkTimer")
    m.playerOkTimer.observeField("fire", "onPlayerOkHold")
    m.video.observeField("optionsKeyPress", "onNativeVideoOptions")
    m.video.observeField("playerKey", "onNativePlayerKey")
    m.hiddenCaptionMode = false
    m.playerInput = m.top.findNode("playerInput")
    m.videoViewport = m.top.findNode("videoViewport")
    m.audioCheck = m.top.findNode("audioCheck")
    m.audioCheck.observeField("fire", "checkPlaybackAudio")
    m.reminderClock = m.top.findNode("reminderClock")
    m.reminderClock.observeField("fire", "checkReminders")
    m.refreshTask = invalid
    m.aacProfile = invalid
    m.ac3Profile = invalid
    m.aacDiscoveryState = "idle"
    m.aacDiscoveryMessage = ""
    m.pendingAacTune = invalid
    m.aacFailureDialog = invalid
    m.aacFailureRequest = invalid
    m.aacWaitTimer = m.top.findNode("aacWaitTimer")
    m.aacWaitTimer.observeField("fire", "processAacWait")
    m.activeAudioProfile = ""
    m.aacDecodeRetried = false
    m.sourceWatch = m.top.findNode("sourceWatch")
    m.sourceWatch.observeField("fire", "checkSourceVideo")
    m.sourceWatchState = invalid
    m.recoveryTask = invalid
    m.recoveryIssued = false
    m.recoveryPauseContent = invalid
    m.recoveryPausePending = false
    m.pendingScale = ""
    m.banner = m.top.findNode("playerBanner")
    m.bufferingIndicator = m.top.findNode("bufferingIndicator")
    m.bufferingSpinner = m.top.findNode("bufferingSpinner")
    m.bufferingSpinner.poster.width = 36
    m.bufferingSpinner.poster.height = 36
    m.transport = m.top.findNode("transport")
    m.transport.observeField("action", "onTransportAction")
    m.transport.observeField("dismissed", "onTransportDismissed")
    m.transport.observeField("infoFocus", "onTransportInfoFocus")
    m.browser = m.top.findNode("channelBrowser")
    m.browser.observeField("channelSelected", "onBrowserSelected")
    m.browser.observeField("closed", "onBrowserClosed")
    m.browser.observeField("infoRequest", "onBrowserInfoRequest")
    m.browser.observeField("historyRequest", "onRecentHistoryRequested")
    m.miniFrame = m.top.findNode("miniFrame")
    m.miniCaption = m.top.findNode("miniCaption")
    captionFont = m.miniCaption.font
    captionFont.size = 18
    m.miniCaption.font = captionFont
    m.mini = false
    m.userInfoOpen = false
    m.sleepDeadline = 0
    m.bannerTimer = m.top.findNode("bannerTimer")
    m.bannerTimer.observeField("fire", "onBannerTimeout")
    m.playerClock = m.top.findNode("playerClock")
    m.playerClock.observeField("fire", "onPlayerClock")
    m.playerOptions = m.top.findNode("playerOptions")
    m.playerOptions.observeField("selection", "onPlayerOption")
    m.playerOptions.observeField("closed", "onPlayerOptionsClosed")
    m.playerOptions.observeField("backRequested", "onPlayerOptionsBack")
    m.optionKind = "main"
    m.optionReturnAction = ""
    m.pictureCover = m.top.findNode("pictureCover")
    initRadioPresentation()
    m.pictureHint = m.top.findNode("pictureHint")
    m.pictureHintTimer = m.top.findNode("pictureHintTimer")
    m.pictureHintTimer.observeField("fire", "hidePictureHint")
    m.pictureWakeKey = ""
    m.connectionClock = m.top.findNode("connectionClock")
    m.setupWakeClock = invalid
    m.connectionClock.observeField("fire", "onConnectionTick")
    m.profileClock = m.top.findNode("profileClock")
    m.profileClock.observeField("fire", "onProfileTick")
    m.channelTuneTimer = m.top.findNode("channelTuneTimer")
    m.channelTuneTimer.observeField("fire", "commitChannelSwitch")
    m.heldZapTimer = m.top.findNode("heldZapTimer")
    m.heldZapTimer.observeField("fire", "repeatHeldZap")
    m.heldZap = ""
    m.playingChannel = invalid
    m.hlsSession = invalid
    m.hlsMintTask = invalid
    m.hlsMintClock = invalid
    m.hlsMintReplacesReader = false
    m.hlsPendingMints = []
    m.hlsStopTasks = []
    m.startupWatch = invalid
    m.startupRetryCount = 0
    m.startupRetryLimit = 1
    m.pendingChannel = invalid
    m.video.observeField("state", "onVideoState")
    m.video.enableDecoderStats = true
    print "[video] native fields="; FormatJson(m.video.getFields().keys())
    m.video.observeField("decoderStats", "onDecoderStats")
    m.streamReady = false
    m.decoderKeysReported = false
    m.decoderSnapshot = {}
    m.capabilities = normalizeCapabilities(invalid, invalid, invalid, 0)
    m.channelFacts = {}
    m.capabilityTask = invalid
    m.sourceTask = invalid
    m.streamInfoTask = invalid
    m.serverStreamInfo = invalid
    m.serverStreamMessage = ""
    m.sourceChoices = []
    m.sourceClientCount = 0
    m.serverAccountId = ""
    m.hlsAvailable = false
    m.capabilityClock = m.top.findNode("capabilityClock")
    m.capabilityClock.observeField("fire", "refreshCapabilities")
    m.guide.observeField("watchChannel", "onWatchChannel")
    m.guide.observeField("exitRequested", "showConnection")
    m.guide.observeField("archiveRequest", "onArchiveRequested")
    m.guide.observeField("recordRequest", "onRecordRequested")
    m.guide.observeField("metadataEvent", "onMetadataDiagnostic")
    m.guide.observeField("preferences", "onPreferences")
    m.guide.observeField("historyRequest", "onRecentHistoryRequested")
    m.guide.observeField("playbackInfo", "onPlaybackInfo")
    m.guide.observeField("playerRequest", "onGuidePlayerRequest")
    m.guide.observeField("searchVodSelection", "onUnifiedSearchVodSelection")
    m.guide.observeField("devicePreference", "onDevicePreference")
    m.registry = CreateObject("roRegistrySection", "AerioTV")
    applyDispatcharrSyncChoices()
    m.preferenceStore = loadPreferenceStore(m.registry, true)
    m.devicePreferences = m.preferenceStore.device
    m.global.addFields({clockFormat: "24", clockPreference: m.devicePreferences.clockFormat})
    applyClockFormat()
    applyDevicePreferences()
    m.accountPreferences = normalizeAccountPreferences(invalid)
    m.recordedChannel = ""
    m.notice = m.top.findNode("notice")
    m.noticeText = m.top.findNode("noticeText")
    m.noticeTimer = m.top.findNode("noticeTimer")
    m.noticeTimer.observeField("fire", "hideNotice")
    m.connectionStore = loadConnectionStore(m.registry)
    m.userProfileStore = invalid
    m.userProfileRecoveryRequired = false
    m.activeUserScope = invalid
    m.scopedPreferencesRequired = false
    m.selectedConnectionId = m.connectionStore.selected
    selectedConnection = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    launchRestoreReady = prepareUserProfileLaunchRestore(selectedConnection)
    m.baseUrl = ""
    m.guideUrl = ""
    m.xcUsername = ""
    m.xcPassword = ""
    m.xcTimezone = ""
    m.xcLiveFormat = ""
    m.remember = false
    m.apiKey = ""
    if selectedConnection <> invalid
        m.baseUrl = selectedConnection.url
        m.guideUrl = selectedConnection.epgUrl
        m.remember = selectedConnection.remember
        if m.remember and launchRestoreReady then m.apiKey = storedConnectionKey(m.registry, selectedConnection)
        if selectedConnection.provider = "xtream"
            savedXtream = storedXtreamCredentials(m.registry, selectedConnection)
            m.username = savedXtream.username
            m.password = savedXtream.password
        end if
        m.global.authHeaderMode = selectedConnection.authMode
        m.global.httpUserAgent = dispatcharrUserAgent(selectedConnection.userAgent)
        m.global.httpReferer = textValue(selectedConnection.referer)
    end if
    if selectedConnection = invalid or selectedConnection.provider <> "xtream"
        m.username = ""
        m.password = ""
    end if
    m.authMode = "key"
    m.rokuAccount = CreateObject("roSGNode", "ChannelStore")
    m.rokuAccount.observeField("userData", "onRokuUserData")
    m.rokuRfiPending = ""
    m.rokuRfiOffered = false
    m.setupIndex = 0
    m.busy = false
    m.task = invalid
    m.profileTask = invalid
    m.profileSlotId = ""
    m.selectedProfileName = ""
    m.accountIdentity = ""
    m.status = "Dispatcharr 0.31  |  Live TV and guide"
    if m.connectionStore.readOnly = true then m.status = "Saved connections use an unsupported or unreadable format. This build will not overwrite them."
    m.page = "setup"
    m.pendingLaunch = invalid
    welcome = connectionWelcomeNeeded(m.connectionStore)
    m.coldLaunchEligible = not welcome
    beginStartupBeacons(welcome)
    m.top.setFocus(true)
    if not welcome
        if deferUserProfileLaunch() then return
        launchGate = selectedUserProfileGate()
        if launchGate.reason = "pin"
            for each profile in m.userProfileStore.profiles
                if profile.id = m.userProfileStore.active
                    if beginProfilePinGate(profile, "connect") then return
                end if
            end for
            m.global.profilegateclosed = true
            m.top.findNode("profileGateMessage").text = "This profile's PIN requires approved access on this Roku. Back exits AerioTV."
            return
        else if launchGate.reason = "child"
            m.global.profilegateclosed = true
            m.top.findNode("profileGateMessage").text = "Could not reach your Dispatcharr server. Protected profile access is required. Back exits AerioTV."
            showUnavailableChildProfile()
            return
        end if
    end if
    if m.profileChildAccessReady = true and selectedUserProfileIsChild() and m.baseUrl <> "" and m.apiKey <> ""
        connectServer(true)
        return
    end if
    m.profileGateCover.visible = false
    if welcome
        m.page = "welcome"
        drawWelcome()
    else
        drawSetup()
    end if
    m.top.setFocus(true)
    if welcome then signalStartupComplete()
    if m.baseUrl <> "" and m.apiKey <> "" then connectServer(true)
    if selectedConnection <> invalid and selectedConnection.provider = "xtream" and m.baseUrl <> "" and m.username <> "" and m.password <> ""
        connectServer(true)
    end if
end sub

function signalStartupComplete() as boolean
    if m.profileBaselineReady = true then refreshUserProfileChrome()
    recordUserProfileLaunchResolution()
    if m.profilePickerReady = true and m.activeUserScope <> invalid then m.profileLaunchPickerResolved = true
    completeStartupDialog()
    ' A later authenticated guide still resolves links without a second beacon.
    if m.page = "guide" then m.startupGuideReady = true
    linkedLiveTune = handlePendingLaunch()
    ' Roku: a valid cold media link completes launch once its playback starts
    ' and responds. settleColdPlayback completes it for any other outcome.
    if m.coldPlayback = invalid then completeStartupBeacons()
    if m.profileBaselineReady = true and m.profileBaselinePendingAdd = true
        m.profileBaselinePendingAdd = false
        openSettingsHub()
        beginProfileBaselineAdd()
    end if
    return linkedLiveTune
end function

sub onLaunchRequest()
    raw = m.top.launchRequest
    cold = m.top.launchFromMain = true and m.coldLaunchEligible = true
    if m.profileStartupDeferred = true then return
    if m.profileSwitcher <> invalid
        if launchRequestHasMediaIntent(raw) then closeUserProfileSwitcher()
    end if
    if m.profileOwnSignInContext <> invalid
        if m.profileOwnSignInContext.startupRecovery = true and launchRequestHasMediaIntent(raw)
            m.startupVodIntent = launchRequestHasVodIntent(raw)
            m.pendingLaunch = normalizeLaunchRequest(raw)
            bindStartupVodDeepLink(m.pendingLaunch, m.profileStartupLaunchConnection)
            cancelUserProfileOwnSignIn()
            dismissStartupPickerForDeepLink()
        end if
        return
    end if
    if m.profileSwitchContext <> invalid then return
    if not launchRequestHasMediaIntent(raw) then return
    beforeGuide = m.startupGuideReady <> true
    if beforeGuide then m.startupVodIntent = launchRequestHasVodIntent(raw)
    ' onDemand cannot dispatch the new input yet. Keep the old renderer's
    ' fallback until it actually becomes ready, closes, or loses ownership.
    if not coldVodRendererOwnsPage() then retireColdPlayback("replaced")
    cancelVodDeepLink(true)
    m.pendingLaunch = coldPlaybackLaunchRequest(raw, cold and beforeGuide)
    if m.pendingLaunch <> invalid
        if m.pendingLaunch.kind <> "live"
            if beforeGuide
                ' Published scope may still be provisional. A pre-guide input
                ' replaces the cold intent, not the saved holder it targets.
                entry = m.profileStartupLaunchConnection
                if entry = invalid and m.startupVodFallbackHolder <> invalid then entry = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
                bindStartupVodDeepLink(m.pendingLaunch, entry)
            else
                m.pendingLaunch.session = currentUserSessionId()
            end if
        else if not beforeGuide and m.page = "onDemand"
            m.pendingLaunch.liveHolder = m.accountIdentity
            m.pendingLaunch.liveSession = currentUserSessionId()
            m.pendingLaunch.livePlaylist = m.selectedConnectionId
        end if
    end if
    if m.profilePickerReady = true
        if m.profilePickerContext <> invalid or m.profileStartupSelectionContext <> invalid
            dismissStartupPickerForDeepLink()
            return
        end if
    end if
    if m.pendingLaunch = invalid
        if m.page = "guide" and not beforeGuide then showNotice("This link is not available. Browse your guide instead.")
        return
    end if
    handlePendingLaunch()
end sub

' Return true only when an authorized live link owns the tune, including
' when startPlayback hands it off to AAC discovery or the HLS startup task.
function handlePendingLaunch() as boolean
    if userProfileUiClosed() then return false
    if m.pendingLaunch = invalid or m.startupGuideReady <> true then return false
    if m.page <> "guide" and m.page <> "player" then return false
    request = m.pendingLaunch
    if request.kind <> "live"
        if m.phoneProfileOnboarding <> invalid
            ' The flow may temporarily open other forms. Keep the link pending,
            ' bound to this adopted session, until the onboarding continuation.
            if textValue(request.session) = "" then request.session = currentUserSessionId()
            return false
        end if
    end if
    m.pendingLaunch = invalid
    coldToken = textValue(request.coldToken)
    if coldToken <> "" then beginColdPlayback(request)
    if request.kind <> "live"
        beginVodDeepLink(request)
        return false
    end if
    if request.liveSession <> invalid
        if request.liveSession <> currentUserSessionId() or request.liveHolder <> m.accountIdentity or request.livePlaylist <> m.selectedConnectionId then return false
    end if
    channel = m.guide.callFunc("channelByUuid", request.id)
    if channel = invalid
        showNotice("This channel is not available to your current connection.")
        settleColdPlayback(coldToken, "unavailable")
        return false
    end if
    m.startMiniAfterPlayback = false
    startPlayback(channel, false, false, false, 0, coldToken)
    return true
end function

sub requestRokuEmail(nextAction as string)
    if m.rokuRfiPending <> "" then return
    m.rokuRfiPending = nextAction
    m.rokuRfiOffered = true
    info = CreateObject("roSGNode", "ContentNode")
    info.addFields({context: "signin"})
    m.rokuAccount.requestedUserDataInfo = info
    m.rokuAccount.requestedUserData = "email"
    m.rokuAccount.command = "getUserData"
end sub

sub onRokuUserData(event as object)
    if userProfileGateClosed() then return
    if m.rokuRfiPending = "" or not m.rokuAccount.isSameNode(event.getRoSGNode()) then return
    nextAction = m.rokuRfiPending
    m.rokuRfiPending = ""
    data = event.getData()
    if data <> invalid
        email = rokuSharedEmail({email: data.email})
        if email <> "" and m.username = "" and m.authMode = "password" then m.username = email
    end if
    ' Refusal is a valid choice: continue with the viewer-entered credentials.
    if nextAction = "edit" then editSetupField()
    if nextAction = "connect" then connectServer(true)
end sub

sub onMemoryPressure()
    if m.guide <> invalid then m.guide.callFunc("trimTransientGuideMemory")
    if m.browser <> invalid and not m.browser.active then m.browser.callFunc("invalidateLogos")
end sub

sub drawWelcome()
    m.screen.removeChildrenIndex(m.screen.getChildCount(), 0)
    uiLabel(m.screen, "Welcome to AerioTV", 160, 170, 1600, 96, 64)
    uiLabel(m.screen, "Your TV guide, movies and shows in one place.", 164, 310, 1550, 56, 34, "0x1AC4D8FF")
    description = "AerioTV does not provide channels or subscriptions. Choose manual setup with the Roku remote, or receive a saved playlist from another AerioTV device. Secure phone setup must be supported by this build."
    message = uiLabel(m.screen, description, 164, 396, 1480, 160, 29, "0xE8F3FAFF")
    message.wrap = true
    labels = ["MANUAL SETUP", "SET UP FROM PHONE"]
    for i = 0 to 1
        color = "0x17344AFF"
        textColor = "0xE8F3FAFF"
        if m.setupIndex = i
            color = "0x1AC4D8FF"
            textColor = "0x0A1629FF"
        end if
        uiButton(m.screen, labels[i], 160 + i * 800, 675, 760, 92, 31, color, textColor)
    end for
    hints = uiRemoteHints(m.screen, 164, 799, 1550, 52, 24)
    hints.text = "Left/Right  Choose     OK  Continue     Back  Manual setup"
end sub

sub drawSetup()
    if selectedUserProfileIsChild()
        if drawChildProfileLoading() then return
        if m.profileChildAccessReady = true and m.childConnectionLoading = true and m.busy <> true then resetConnectionRuntime()
        if showUnavailableChildProfile() then return
        m.page = "profile-unavailable"
        m.screen.visible = false
        m.guide.active = false
        m.guide.visible = false
        m.global.profilegateclosed = true
        m.profileGateCover.visible = true
        m.top.findNode("profileGateMessage").text = "Could not reach your Dispatcharr server. Back exits AerioTV."
        return
    end if
    m.screen.removeChildrenIndex(m.screen.getChildCount(), 0)
    uiLabel(m.screen, "AerioTV", 160, 70, 1600, 86, 64)
    selectedConnection = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    directM3u = selectedConnection <> invalid and selectedConnection.provider = "m3u"
    directXtream = selectedConnection <> invalid and selectedConnection.provider = "xtream"
    subtitle = "Dispatcharr Direct Connect"
    if directM3u then subtitle = "Direct M3U and XMLTV"
    if directXtream then subtitle = "Xtream Codes Live TV"
    uiLabel(m.screen, subtitle, 164, 171, 1500, 50, 34, "0x1AC4D8FF")
    uiLabel(m.screen, "Your Live TV guide. Three days back, seven days ahead.", 164, 233, 1500, 42, 26, "0x9EB5C9FF")
    method = "API key"
    if m.authMode = "password" then method = "Dashboard username and password"
    urlText = m.baseUrl
    if urlText = "" then urlText = "http://your-dispatcharr-server:9191"
    chosenName = "Add a connection"
    if selectedConnection <> invalid then chosenName = selectedConnection.name + " (" + m.connectionStore.entries.count().toStr() + " saved)"
    m.setupRows = [
        {field: "connection", title: "Connection", value: chosenName}
        {field: "url", title: "Server URL", value: urlText}
    ]
    if directM3u
        m.setupRows[1].title = "M3U URL"
        if m.baseUrl = "" then m.setupRows[1].value = "http://your-server/output/m3u/playlist"
        guideText = m.guideUrl
        if guideText = "" then guideText = "Optional: http://your-server/output/epg/playlist"
        m.setupRows.push({field: "epg", title: "XMLTV URL", value: guideText})
    else if directXtream
        m.setupRows[1].title = "Xtream server"
        if m.baseUrl = "" then m.setupRows[1].value = "http://your-dispatcharr-server:9191"
        m.setupRows.push({field: "username", title: "XC username", value: m.username})
        passwordText = "Select to enter"
        if m.password <> "" then passwordText = "****************"
        m.setupRows.push({field: "password", title: "XC password", value: passwordText})
        rememberXtream = "Off — this session only"
        if selectedConnection.rememberXtream then rememberXtream = "On — stored in this Roku's app registry"
        m.setupRows.push({field: "rememberXtream", title: "Remember XC credentials", value: rememberXtream})
    else
        m.setupRows.push({field: "method", title: "Sign-in method", value: method})
        guideText = m.guideUrl
        if guideText = "" then guideText = "Server guide (default); select for optional XMLTV URL"
        m.setupRows.push({field: "epg", title: "Guide override", value: guideText})
    end if
    if not directM3u and not directXtream
        if m.authMode = "password"
            m.setupRows.push({field: "username", title: "Username", value: m.username})
            value = "Select to enter"
            if m.password <> "" then value = "****************"
            m.setupRows.push({field: "password", title: "Dashboard password", value: value})
        else
            value = "Select to enter"
            if m.apiKey <> "" then value = "****************"
            m.setupRows.push({field: "key", title: "API key", value: value})
        end if
    end if
    if not directM3u and not directXtream
        remember = "Off — this session only"
        if m.remember then remember = "On — stored in this Roku's app registry"
        m.setupRows.push({field: "remember", title: "Remember API key", value: remember})
        profileText = "Server-authorized default"
        if selectedConnection <> invalid
            if selectedConnection.profileId <> "" then profileText = "Profile #" + selectedConnection.profileId
            if type(selectedConnection.channelProfileIds) = "roArray"
                if selectedConnection.channelProfileIds.count() > 0 then profileText = "Profiles " + profileSelectionIdentity(selectedConnection.channelProfileIds, "")
            end if
        end if
        if m.selectedProfileName <> "" then profileText = m.selectedProfileName
        m.setupRows.push({field: "profile", title: "Channel profile", value: profileText})
    end if
    connect = "CONNECT TO DISPATCHARR"
    if directM3u then connect = "OPEN M3U PLAYLIST"
    if directXtream then connect = "OPEN XTREAM LIVE TV"
    if m.busy then connect = "CONNECTING..."
    m.setupRows.push({field: "connect", title: "Connect", value: connect})
    m.setupRows.push({field: "forget", title: "Forget selected", value: "Remove this connection's saved key and account preferences"})
    visibleRows = []
    for each row in m.setupRows
        defaultField = row.field = "method" or row.field = "username" or row.field = "password" or row.field = "key" or row.field = "profile"
        if not defaultField or userProfileSetupFieldAllowed(row.field) then visibleRows.push(row)
    end for
    m.setupRows = visibleRows
    if m.setupIndex >= m.setupRows.count() then m.setupIndex = m.setupRows.count() - 1
    spacing = 78
    if m.setupRows.count() > 8 then spacing = 68
    for i = 0 to m.setupRows.count() - 1
        row = m.setupRows[i]
        if row.field = "connect" or row.field = "forget" then exit for
        y = 310 + i * spacing
        border = "0x17344AFF"
        fill = "0x0D1E35FF"
        if i = m.setupIndex
            border = "0x1AC4D8FF"
            fill = "0x10344AFF"
        end if
        if row.field = "connection" or row.field = "method" or row.field = "remember" or row.field = "profile"
            uiSurface(m.screen, 160, y, 1600, 68, 34, border)
            uiSurface(m.screen, 162, y + 2, 1596, 64, 32, fill)
            uiButtonLabel(m.screen, row.title + ": " + row.value, 160, y, 1600, 68, 25)
        else
            uiRect(m.screen, 160, y, 1600, 68, border)
            uiRect(m.screen, 162, y + 2, 1596, 64, fill)
            uiLabel(m.screen, row.title, 186, y + 18, 380, 40, 25, "0x1AC4D8FF")
            uiLabel(m.screen, row.value, 570, y + 18, 1155, 40, 25)
        end if
    end for
    actionY = 310 + (m.setupRows.count() - 2) * spacing + 22
    uiRect(m.screen, 160, actionY - 12, 1600, 1, "0x17344AFF")
    focusedConnect = m.setupIndex = m.setupRows.count() - 2
    focusedForget = m.setupIndex = m.setupRows.count() - 1
    connectBorder = "0x1AC4D8FF"
    connectFill = "0x1A8FA8FF"
    if focusedConnect
        connectBorder = "0xFFFFFFFF"
        connectFill = "0x1AC4D8FF"
    end if
    uiSurface(m.screen, 160, actionY, 990, 90, 45, connectBorder)
    uiSurface(m.screen, 164, actionY + 4, 982, 82, 41, connectFill)
    uiButtonLabel(m.screen, connect, 160, actionY, 990, 90, 30, "0x0A1628FF")
    forgetBorder = "0xAA7381FF"
    forgetFill = "0x291E30FF"
    if focusedForget
        forgetBorder = "0xFFFFFFFF"
        forgetFill = "0x704151FF"
    end if
    uiSurface(m.screen, 1182, actionY, 578, 90, 45, forgetBorder)
    uiSurface(m.screen, 1186, actionY + 4, 570, 82, 41, forgetFill)
    uiButtonLabel(m.screen, "FORGET CONNECTION", 1182, actionY, 578, 90, 25, "0xFFE3E8FF")
    hint = "Connect opens your guide. Forget removes saved credentials and preferences."
    if m.busy then hint = "Connecting to your server. Press Back to cancel."
    uiLabel(m.screen, hint, 164, actionY + 106, 1590, 42, 23, "0x9EB5C9FF")
    m.statusLabel = uiLabel(m.screen, m.status, 164, actionY + 164, 1590, 100, 24, "0x9EB5C9FF")
    m.statusLabel.wrap = true
end sub

sub editSetupField()
    if type(m.setupRows) <> "roArray" then return
    if m.setupIndex < 0 or m.setupIndex >= m.setupRows.count() then return
    field = m.setupRows[m.setupIndex].field
    if not userProfileSetupFieldAllowed(field) then return
    if field = "connect"
        connectServer()
        return
    else if field = "connection"
        openConnectionPicker()
        return
    else if field = "remember"
        changeConnectionRemember(not m.remember)
        drawSetup()
        return
    else if field = "rememberXtream"
        changeXtreamRemember()
        drawSetup()
        return
    else if field = "profile"
        openPermittedProfiles()
        return
    else if field = "method"
        if m.authMode = "key" then m.authMode = "password" else m.authMode = "key"
        drawSetup()
        return
    else if field = "forget"
        forgetConnection()
        return
    end if
    if (field = "username" or field = "key") and not m.rokuRfiOffered
        entry = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
        if entry <> invalid and entry.provider <> "m3u"
            requestRokuEmail("edit")
            return
        end if
    end if
    m.editingField = field
    m.setupEditNonce = CreateObject("roDeviceInfo").getRandomUUID()
    m.setupEditContext = captureUserProfileSetupEdit(field, m.setupEditNonce)
    if m.setupEditContext = invalid then return
    dialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    dialog.buttons = ["Save", "Cancel"]
    dialog.title = m.setupRows[m.setupIndex].title
    dialog.textEditBox.voiceEnabled = true
    if field = "url" then dialog.text = m.baseUrl
    if field = "username" then dialog.text = m.username
    if field = "password" then dialog.text = m.password
    if field = "key" then dialog.text = m.apiKey
    if field = "epg" then dialog.text = m.guideUrl
    if field = "username" then dialog.keyboardDomain = "email"
    if field = "password" or field = "key"
        dialog.keyboardDomain = "password"
        uiSecureTextInput(dialog.textEditBox)
    end if
    dialog.observeField("buttonSelected", "onKeyboardButton")
    dialog.observeField("wasClosed", "onDialogClosed")
    m.top.dialog = dialog
end sub

sub onKeyboardButton(event as object)
    if userProfileUiClosed() then return
    if not userProfileSetupFieldAllowed(textValue(m.editingField)) then return
    dialog = event.getRoSGNode()
    if m.top.dialog = invalid then return
    if not m.top.dialog.isSameNode(dialog) then return
    if not userProfileSetupEditCurrent(m.setupEditContext) then return
    if m.setupEditContext.field <> m.editingField then return
    if event.getData() = 0
        if m.editingField = "url"
            base = normalizeBaseUrl(dialog.text)
            if base = ""
                m.status = "Enter an http:// or https:// URL without credentials or query parameters."
            else
                updateConnectionUrl(base)
            end if
        else if m.editingField = "epg"
            base = normalizeBaseUrl(dialog.text)
            if dialog.text.trim() <> "" and base = ""
                m.status = "Enter an http:// or https:// XMLTV URL without credentials or query parameters."
            else
                updateConnectionGuideUrl(base)
            end if
        else if m.editingField = "username"
            m.username = dialog.text.trim()
        else if m.editingField = "password"
            m.password = dialog.text
        else if m.editingField = "key"
            m.apiKey = dialog.text.trim()
        end if
    end if
    dialog.close = true
    m.setupEditContext = invalid
    drawSetup()
end sub

sub onDialogClosed()
    if m.page = "setup" then m.top.setFocus(true)
    if m.page = "guide" then m.guide.setFocus(true)
    if m.page = "player" then focusPlaybackInput()
end sub

sub connectServer(skipRfi = false as boolean)
    if userProfileGateClosed() then return
    if m.busy then return
    entry = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    if entry = invalid
        m.status = "Add or select a connection before signing in."
        drawSetup()
        return
    end if
    profileGate = selectedUserProfileGate()
    if not profileGate.allowed
        if m.registry.exists(userProfileImportKey(entry.id))
            if showIncompletePhoneImportRecovery() then return
        end if
        if profileGate.reason = "pin"
            for each profile in m.userProfileStore.profiles
                if profile.id = m.userProfileStore.active
                    if beginProfilePinGate(profile, "connect") then return
                end if
            end for
        end if
        m.status = userProfileGateMessage(profileGate)
        m.password = ""
        drawSetup()
        return
    end if
    cancelProfileTask()
    resetMediaNavigation()
    cancelPlaybackFailure()
    if m.playingChannel <> invalid then stopPlayback()
    cancelCapabilityRefresh()
    clearGuideRecordings()
    m.capabilities = normalizeCapabilities(invalid, invalid, invalid, 0)
    m.channelFacts = {}
    validCredential = m.apiKey <> ""
    if m.authMode = "password" then validCredential = m.username <> "" and m.password <> ""
    if entry.provider = "m3u" then validCredential = true
    if entry.provider = "xtream" then validCredential = m.username <> "" and m.password <> ""
    validUrl = normalizeBaseUrl(m.baseUrl) <> ""
    if entry.provider = "m3u" then validUrl = m3uStreamUrl(m.baseUrl) <> ""
    if not validUrl or not validCredential
        m.status = "Enter a valid server URL and credentials for the selected sign-in method."
        if entry.provider = "m3u" then m.status = "Enter a valid M3U playlist URL before connecting."
        if entry.provider = "xtream" then m.status = "Enter a valid Xtream server URL, username and password."
        drawSetup()
        return
    end if
    if not skipRfi and not m.rokuRfiOffered and entry.provider <> "m3u"
        requestRokuEmail("connect")
        return
    end if
    rosterReady = false
    rosterGrant = m.profileRosterGrant
    if entry.provider = "dispatcharr" then rosterReady = consumeProfileRosterGrant(entry)
    if not rosterReady
        m.activeUserScope = invalid
        m.global.activeusersession = ""
    end if
    m.scopedPreferencesRequired = entry.provider = "dispatcharr"
    m.busy = true
    m.guide.callFunc("cancelMetadataLoads")
    m.global.cacheEpoch = CreateObject("roDeviceInfo").getRandomUUID()
    m.connectionStage = "Starting connection"
    m.connectionElapsed = CreateObject("roTimespan")
    m.connectionElapsed.mark()
    m.status = "Starting connection..."
    drawSetup()
    if entry.provider = "m3u"
        m.task = CreateObject("roSGNode", "M3uTask")
        tagTaskForCurrentUser(m.task)
        m.task.url = m.baseUrl
        m.task.connectionId = entry.id
        m.task.observeField("result", "onChannelsLoaded")
        m.task.observeField("progress", "onConnectionProgress")
        m.connectionClock.control = "start"
        m.task.control = "RUN"
        return
    end if
    if entry.provider = "xtream"
        m.task = CreateObject("roSGNode", "XtreamTask")
        tagTaskForCurrentUser(m.task)
        m.task.baseUrl = m.baseUrl
        m.task.username = m.username
        m.task.password = m.password
        m.task.connectionId = entry.id
        m.task.observeField("result", "onChannelsLoaded")
        m.task.observeField("progress", "onConnectionProgress")
        m.connectionClock.control = "start"
        m.task.control = "RUN"
        return
    end if
    m.task = CreateObject("roSGNode", "DispatcharrTask")
    m.task.verifyOnly = not rosterReady
    tagTaskForCurrentUser(m.task)
    if rosterReady
        m.task.expectedAuthorizationSignature = rosterGrant.authorizationSignature
        m.task.expectedUserId = m.activeUserScope.accountId
        for each profile in m.userProfileStore.profiles
            if profile.id = m.userProfileStore.active then m.task.expectedUsername = profile.username
        end for
    else if type(m.userProfileStore) = "roAssociativeArray"
        for each profile in m.userProfileStore.profiles
            if profile.id = m.userProfileStore.active and not profile.isDefault
                m.task.expectedUserId = profile.userId.toStr()
                m.task.expectedUsername = profile.username
            end if
        end for
    end if
    m.task.cacheEpoch = m.global.cacheEpoch
    m.task.baseUrl = m.baseUrl
    m.task.apiKey = m.apiKey
    m.task.authMode = entry.authMode
    if not configureUserProfileConnectionTask(m.task, entry, rosterReady)
        cancelNetworkTask(m.task)
        m.task = invalid
        m.busy = false
        m.status = "Saved profile authority changed. Reconnect before continuing."
        drawSetup()
        return
    end if
    if m.authMode = "password"
        m.task.username = m.username
        m.task.password = m.password
        if not rosterReady
            if beginProfileSetupCredential(m.task, entry)
                retireProfileRequestBinding()
                closeConnectionDialog()
                m.top.setFocus(true)
            end if
        end if
    end if
    m.task.observeField("result", "onChannelsLoaded")
    m.task.observeField("progress", "onConnectionProgress")
    m.connectionClock.control = "start"
    m.task.control = "RUN"
end sub

sub onChannelsLoaded(event as object)
    if not isCurrentTaskEvent(event, m.task) then return
    completeConnection(event.getData())
end sub

sub onConnectionProgress(event as object)
    if not isCurrentTaskEvent(event, m.task) then return
    m.connectionStage = event.getData()
    updateConnectionStatus()
end sub

sub updateConnectionStatus()
    m.status = m.connectionStage + "..." + chr(10) + m.connectionElapsed.totalSeconds().toStr() + " seconds elapsed. Back to cancel."
    m.statusLabel.text = m.status
end sub

sub onConnectionTick()
    if not m.busy or m.task = invalid then return
    if not profileRosterConnectionCallbackCurrent(m.task) then return
    ' Read terminal state as well as observing results: a task that exits without
    ' publishing must not strand the screen in its busy state.
    if m.task.state = "done" or m.task.state = "stop"
        if type(m.task.result) = "roAssociativeArray"
            completeConnection(m.task.result)
        else
            failConnection("Connection task stopped during: " + m.connectionStage + ". Please retry.")
        end if
        return
    end if
    if connectionTimedOut(m.connectionElapsed.totalSeconds())
        failConnection("Connection exceeded 120 seconds during: " + m.connectionStage + ". Please retry.")
        return
    end if
    updateConnectionStatus()
end sub

sub failConnection(message as string)
    retireProfileSetupCredential()
    recordDiagnostic("connect", -1, message)
    m.connectionClock.control = "stop"
    if m.task <> invalid
        m.task.unobserveField("result")
        m.task.unobserveField("progress")
        cancelNetworkTask(m.task)
        m.task = invalid
    end if
    m.busy = false
    m.password = ""
    m.status = message
    drawSetup()
end sub

sub completeConnection(result as dynamic)
    if userProfileGateClosed() then return
    if m.task <> invalid
        if not profileRosterConnectionCallbackCurrent(m.task) then return
    end if
    if resolveProfileSetupCredential(result)
        if m.profileSetupCredentialHold <> invalid
            if m.task <> invalid
                m.task.unobserveField("result")
                m.task.unobserveField("progress")
            end if
            m.task = invalid
            m.password = ""
        end if
        return
    end if
    if not acceptProfileRosterLineupAuthority(result, m.task) then return
    m.connectionClock.control = "stop"
    if m.task <> invalid
        m.task.unobserveField("result")
        m.task.unobserveField("progress")
    end if
    m.task = invalid
    m.busy = false
    if type(result) <> "roAssociativeArray"
        m.password = ""
        m.status = "Unexpected connection result. Please retry."
        drawSetup()
        return
    end if
    if not result.ok
        m.password = ""
        recordDiagnostic("connect", -1, result.message)
        if result.relogin = true or result.identityChanged = true
            requireConnectionRelogin(result.message)
            return
        end if
        m.status = result.message
        selected = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
        if selected <> invalid
            if selected.provider = "dispatcharr" then m.status = dispatcharrConnectionError(result.message, selected.authMode)
        end if
        drawSetup()
        return
    end if
    entry = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    if entry <> invalid
        if entry.provider = "m3u"
            completeDirectConnection(result, entry)
            return
        end if
        if entry.provider = "xtream"
            credentialsSaved = true
            if entry.rememberXtream then credentialsSaved = saveXtreamCredentials(m.registry, entry, m.username, m.password)
            completeDirectConnection(result, entry, m.username, m.password)
            if entry.rememberXtream and not credentialsSaved then showNotice("Connected, but XC credentials could not be saved. Check Roku app storage.")
            return
        end if
    end if
    m.password = ""
    if result.phase = "verified"
        beginAuthenticatedRosterRead(result)
        return
    end if
    if not ensureConnectedUserProfile(result)
        m.apiKey = ""
        drawSetup()
        return
    end if
    m.apiKey = result.apiKey
    m.serverAccountId = result.accountId
    m.hlsAvailable = result.hlsAvailable = true
    m.authMode = "key"
    connection = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    if connection = invalid
        m.status = "The selected connection was removed during sign-in. Select a connection and retry."
        drawSetup()
        return
    end if
    applyVerifiedHeaderMode(textValue(result.authModeUsed))
    print "[profile-connected] selected="; connection.profileId; " task="; textValue(result.profileId); " channels="; result.channels.count()
    m.accountIdentity = connectionPreferenceIdentity(connection, result.accountId)
    recordDiagnostic("connect", 0, "Authorized lineup ready", m.connectionElapsed.totalMilliseconds())
    m.global.cacheEpoch = CreateObject("roDeviceInfo").getRandomUUID()
    ' ensureConnectedUserProfile already reconciled the proven legacy owner in
    ' the roster transaction. Never import unscoped bytes during rendering.
    prefs = accountPreferences(m.preferenceStore, m.accountIdentity)
    m.accountPreferences = prefs
    if not connectionHasProfileSelection(connection) then m.accountPreferences = reconcileWatchHistory(prefs, result.channels)
    m.accountPreferences = takePhoneSetupPreferences(m.accountPreferences, connection)
    if not prepareUserProfileConnectionSettings(connection, result)
        m.status = "Could not safely load or save this account's settings. Existing preferences were retained; restart if local storage needs recovery."
        drawSetup()
        return
    end if
    prefs = m.accountPreferences
    m.profileAuthorizationSignature = dispatcharrAuthorizationSignature(result.verifiedUser)
    m.guide.historyAccount = m.accountIdentity
    ' Unscoped legacy data may belong to another slot. Retain it until its own
    ' verified migration can remove it atomically with the canonical data write.
    if m.phoneCommittedId = connection.id
        m.phoneCommittedId = ""
    else
        if not rememberConnectedUserProfileAccount(result.accountId, textValue(result.accountUsername)) then result.warning = "Could not save this connection. Check Roku app storage and reconnect before exiting."
    end if
    m.guide.config = {
        aeriosession: currentUserSessionId()
        userRole: currentUserSettingsRole()
        channels: result.channels, groups: result.groups, warning: result.warning
        baseUrl: m.baseUrl, apiKey: m.apiKey, accountId: m.serverAccountId, preferences: prefs
        providerType: "dispatcharr", guideUrl: connection.epgUrl
        tmdbKey: m.registry.read("tmdbApiKey")
        scope: result.scope, generation: result.generation
    }
    m.banner.session = {baseUrl: m.baseUrl, apiKey: m.apiKey}
    m.banner.preferences = m.devicePreferences
    m.guide.remotePreferences = m.devicePreferences
    m.page = "guide"
    m.screen.visible = false
    m.guide.visible = true
    m.guide.active = true
    if m.childConnectionLoading = true
        m.childConnectionLoading = false
        m.profileGateCover.visible = false
        m.global.profileswitchpending = false
    end if
    linkedLiveTune = signalStartupComplete()
    print "[startup] authorized lineup ms="; m.connectionElapsed.totalMilliseconds(); " channels="; result.channels.count()
    refreshCapabilities()
    m.capabilityClock.control = "start"
    m.reminderClock.control = "start"
    version = CreateObject("roAppInfo").getValue("major_version") + "." + CreateObject("roAppInfo").getValue("minor_version") + "." + CreateObject("roAppInfo").getValue("build_version")
    if m.accountPreferences.whatsNewVersion <> version then showNotice("What's New in " + version + ". Open Settings > About > What's New.")
    if m.profileRefreshReload <> true then startConfiguredMiniPlayback(result.channels, linkedLiveTune)
    m.startupVodIntent = false
    m.startupVodFallbackHolder = invalid
    m.profileRefreshReload = false
    activateProfileSyncScheduling()
    if m.phoneProfileOnboarding <> invalid then continuePhoneProfileOnboarding()
end sub

sub startConfiguredMiniPlayback(channels as object, linkedLiveTune = false as boolean)
    if linkedLiveTune then return
    m.startMiniAfterPlayback = false
    if m.startupVodIntent = true then return
    if m.accountPreferences.startupBehavior <> "mini" then return
    if m.accountPreferences.lastChannel = "" then return
    for each channel in channels
        if channel.uuid = m.accountPreferences.lastChannel
            m.startMiniAfterPlayback = true
            startPlayback(channel)
            return
        end if
    end for
    showNotice("The saved startup channel is no longer available. Opened the guide instead.")
end sub

sub cancelCapabilityRefresh()
    cancelAacWait()
    cancelAacFailure()
    m.aacDiscoveryState = "idle"
    if m.refreshTask <> invalid
        m.refreshTask.unobserveField("result")
        cancelNetworkTask(m.refreshTask)
        m.refreshTask = invalid
    end if
    m.aacProfile = invalid
    m.ac3Profile = invalid
    m.capabilityClock.control = "stop"
    if m.capabilityTask <> invalid
        m.capabilityTask.unobserveField("profileResult")
        m.capabilityTask.unobserveField("result")
        cancelNetworkTask(m.capabilityTask)
        m.capabilityTask = invalid
    end if
end sub

sub refreshCapabilities()
    if userProfileUiClosed() then return
    if m.page = "setup" or m.apiKey = "" or m.serverAccountId = "" then return
    if m.capabilityTask <> invalid then return
    m.aacDiscoveryState = "pending"
    m.capabilityTask = CreateObject("roSGNode", "CapabilityTask")
    tagTaskForCurrentUser(m.capabilityTask)
    m.capabilityTask.baseUrl = m.baseUrl
    m.capabilityTask.apiKey = m.apiKey
    m.capabilityTask.accountId = m.serverAccountId
    if type(m.userProfileStore) = "roAssociativeArray"
        for each profile in m.userProfileStore.profiles
            if profile.id = m.userProfileStore.active then m.capabilityTask.expectedUsername = profile.username
        end for
    end if
    m.capabilityTask.observeField("result", "onCapabilities")
    m.capabilityTask.observeField("profileResult", "onAacProfileDiscovered")
    m.capabilityTask.control = "RUN"
end sub

sub onAacProfileDiscovered(event as object)
    if not isCurrentTaskEvent(event, m.capabilityTask) then return
    result = event.getData()
    if result.accountId <> m.serverAccountId then return
    m.aacProfile = result.profile
    m.ac3Profile = result.ac3Profile
    m.aacDiscoveryState = result.state
    m.aacDiscoveryMessage = result.message
    print "[aac-profile] discovery="; result.state
    processAacWait()
end sub

sub onCapabilities(event as object)
    if not isCurrentTaskEvent(event, m.capabilityTask) then return
    result = event.getData()
    m.capabilityTask.unobserveField("profileResult")
    m.capabilityTask.unobserveField("result")
    m.capabilityTask = invalid
    if userProfileUiClosed() then return
    if result.ok
        if m.scopedPreferencesRequired = true
            if not refreshActiveUserProfileAuthority(result, CreateObject("roDateTime").asSeconds())
                m.capabilities = normalizeCapabilities(invalid, invalid, invalid, 0)
                m.userProfileRecoveryRequired = true
                m.global.profilegateclosed = true
                m.profileGateCover.visible = true
                m.top.findNode("profileGateMessage").text = "Could not safely save current profile permissions. Saved data was retained. Back exits AerioTV."
                requestGateFenceRenderers(m.top)
                return
            end if
            nextAuthority = dispatcharrAuthorizationSignature(result.verifiedUser)
            changedAuthority = textValue(m.profileAuthorizationSignature) <> "" and nextAuthority <> m.profileAuthorizationSignature
            m.profileAuthorizationSignature = nextAuthority
            if changedAuthority
                preserveSubmittedRecording()
                cancelRecordFlow()
                if not persistCurrentUserProfilePreferences()
                    m.userProfileRecoveryRequired = true
                    m.global.profilegateclosed = true
                    m.profileGateCover.visible = true
                    m.top.findNode("profileGateMessage").text = "Could not preserve this profile before updating permissions. Back exits AerioTV."
                    requestGateFenceRenderers(m.top)
                    return
                end if
                ' Retire the old authorization/session before loading newly
                ' assigned channels, VOD and DVR under this holder's own key.
                m.profileRefreshReload = true
                connectServer(true)
                return
            end if
        end if
        m.capabilities = result.capabilities
        m.aacProfile = result.audioProfile
        m.ac3Profile = result.ac3Profile
        if m.aacProfile <> invalid
            m.aacDiscoveryState = "ready"
        else if m.aacDiscoveryState = "pending"
            m.aacDiscoveryState = "unavailable"
            m.aacDiscoveryMessage = "No active copy-video/AAC output profile is available for this account."
        end if
        if m.playingChannel <> invalid then m.audioCheck.control = "start"
        m.channelFacts = result.channelFacts
        if m.accountPreferences.archiveBookmarks <> invalid
            lineup = m.guide.callFunc("playerBrowserData")
            if lineup <> invalid then reconcileArchiveBookmarks(lineup.channels, result.factsAvailable = true)
        end if
        print "[capabilities] level="; m.capabilities.level; " source-switch="; m.capabilities.switchStreams; " version="; m.capabilities.version
    else
        m.capabilities = normalizeCapabilities(invalid, invalid, invalid, 0)
        m.aacProfile = invalid
        m.ac3Profile = invalid
        m.aacDiscoveryState = "error"
        m.aacDiscoveryMessage = result.message
        m.channelFacts = {}
        if result.identityChanged = true or result.relogin = true
            requireConnectionRelogin(result.message)
            return
        end if
    end if
    m.guide.channelFacts = m.channelFacts
    captureLiveRadioDetail()
    applyLivePresentation()
    m.guide.catchupPermission = m.capabilities.catchup
    m.guide.dvrPermission = m.capabilities.dvr
    if m.capabilities.dvr <> "manage" then cancelRecordFlow()
    refreshGuideRecordings()
    updateLibraryPermissions()
    enforceMediaCapabilities()
    processAacWait()
    if m.page = "settings" then refreshSettingsHub()
end sub

sub onPreferences(event as object)
    if not m.guide.isSameNode(event.getRoSGNode()) then return
    if m.accountIdentity = "" then return
    if not userEventCurrent(event.getData()) then return
    m.accountPreferences = mergeAccountPreferences(m.accountPreferences, userEventData(event.getData()))
    persistAccountPreferences()
end sub

function persistAccountPreferences() as boolean
    if m.accountIdentity = "" then return false
    m.guide.historyAccount = m.accountIdentity
    m.preferenceStore.accounts[preferenceScope(m.accountIdentity)] = m.accountPreferences
    return persistPreferences()
end function

function persistPreferences() as boolean
    if m.scopedPreferencesRequired = true
        if persistCurrentUserProfilePreferences() then return true
        showNotice("Could not safely save this profile's settings. Other accounts and device settings were retained.")
        return false
    end if
    m.preferenceStore.device = m.devicePreferences
    if savePreferenceStore(m.registry, m.preferenceStore) then return true
    showNotice("Your change is active for this session but could not be saved. Local storage is full, unavailable, or uses a newer settings format.")
    return false
end function

sub showNotice(message as string)
    m.noticeText.text = message
    m.notice.visible = true
    m.noticeTimer.control = "stop"
    m.noticeTimer.control = "start"
end sub

sub hideNotice()
    m.notice.visible = false
end sub

sub showAacUnavailable(request as object, message as string)
    if request.account <> m.accountIdentity then return
    cancelAacFailure()
    m.aacFailureRequest = request
    dialog = CreateObject("roSGNode", "AerioDialog")
    dialog.title = "AAC compatibility unavailable"
    dialog.message = sanitizePlaybackDiagnostic(message, m.apiKey) + chr(10) + "No direct stream was started for this request. Choose another audio mode for this Roku, or Cancel to keep Always AAC."
    dialog.buttons = ["Use Automatic", "Use Direct", "Cancel"]
    dialog.observeField("buttonSelected", "onAacFailureChoice")
    dialog.observeField("wasClosed", "onAacFailureClosed")
    m.aacFailureDialog = dialog
    m.top.dialog = dialog
end sub

sub cancelAacFailure()
    if m.aacFailureDialog <> invalid
        m.aacFailureDialog.unobserveField("buttonSelected")
        m.aacFailureDialog.unobserveField("wasClosed")
        m.aacFailureDialog.close = true
    end if
    m.aacFailureDialog = invalid
    m.aacFailureRequest = invalid
end sub

sub onAacFailureChoice(event as object)
    if m.aacFailureDialog = invalid then return
    if not m.aacFailureDialog.isSameNode(event.getRoSGNode()) then return
    request = m.aacFailureRequest
    choice = event.getData()
    if choice < 0 or choice > 2 then return
    cancelAacFailure()
    onDialogClosed()
    if request = invalid or choice = 2 then return
    if request.account <> m.accountIdentity then return
    if choice = 0 then m.devicePreferences.audioMode = "auto" else m.devicePreferences.audioMode = "direct"
    persistPreferences()
    startPlayback(request.channel, true, false, false, request.tuneStartedAt, "", request.presentation)
end sub

sub onAacFailureClosed(event as object)
    if m.aacFailureDialog = invalid or event.getData() <> true then return
    if not m.aacFailureDialog.isSameNode(event.getRoSGNode()) then return
    cancelAacFailure()
    onDialogClosed()
end sub

sub showConnection()
    if not userProfileConnectionSetupAllowed() then return
    if m.profileSwitchContext <> invalid then return
    if userProfileGateClosed() then return
    closeRecentHistoryDialog()
    cancelDiagnosticShare()
    resetMediaNavigation()
    cancelRecordFlow()
    cancelDvrPlayback()
    if m.dvr <> invalid
        m.dvr.active = false
        m.dvr.config = invalid
    end if
    m.guide.active = false
    m.guide.visible = false
    entry = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    if entry <> invalid
        if entry.provider = "xtream" and m.xcPassword <> ""
            m.username = m.xcUsername
            m.password = m.xcPassword
        end if
    end if
    m.screen.visible = true
    m.page = "setup"
    ' The OK that selected Settings > Connection can reach the Scene after
    ' the pane closes. It must not open the connection picker a second time.
    m.setupWakeClock = CreateObject("roTimespan")
    m.setupWakeClock.mark()
    m.rokuRfiOffered = false
    m.status = "Edit connection settings, or select Connect to reload."
    drawSetup()
    m.top.setFocus(true)
end sub

sub forgetConnection()
    openRemoveConnectionConfirmation()
end sub

sub onWatchChannel(event as object)
    if not userEventCurrent(event.getData()) then return
    if not m.guide.isSameNode(event.getRoSGNode()) or m.page <> "guide" then return
    channel = event.getData()
    intent = "auto"
    if channel.watchVideo = true then intent = "video"
    sameChannel = false
    if m.playingChannel <> invalid then sameChannel = m.playingChannel.uuid = channel.uuid
    startPlayback(channel, false, false, false, 0, "", intent)
    ' Play Channels In: Mini Player. Selecting the playing channel again still
    ' expands it; Radio Mode keeps its own screen.
    if m.devicePreferences.guideTuneInMini <> true or sameChannel then return
    if radioPresentationActive() then return
    if m.page = "player" and m.playingChannel <> invalid
        if m.playingChannel.uuid = channel.uuid
            minimizePlayback()
            return
        end if
    end if
    ' A deferred tune (for example AAC discovery) minimizes once it plays.
    m.startMiniAfterPlayback = true
end sub

sub startPlayback(channel as object, forceRetune = false as boolean, useAac = false as boolean, preserveStartupBudget = false as boolean, tuneStartedAt = 0 as integer, coldToken = "" as string, presentation = "auto" as string)
    if userProfileGateClosed() then return
    if coldToken = "" then retireColdPlayback("replaced")
    ' A same-channel automatic recovery is not a newer viewer tune.
    if not preserveStartupBudget
        if m.vodDeepLinkTask <> invalid then cancelVodDeepLink()
    end if
    if m.settingsHub <> invalid
        if m.settingsHub.active then closeSettingsHub()
    end if
    cancelPlaybackFailure()
    cancelAacWait()
    cancelAacFailure()
    cancelPlayerOkHold()
    cancelHeldZap()
    m.audioCheck.control = "stop"
    restorePicture()
    cancelSourceOperation()
    m.channelTuneTimer.control = "stop"
    m.pendingChannel = invalid
    if m.playingChannel <> invalid
        if m.playingChannel.uuid = channel.uuid
            if forceRetune and presentation = "auto" and m.livePresentationIntent <> invalid then presentation = m.livePresentationIntent
            if not forceRetune and m.video.state <> "error" and m.video.state <> "finished"
                m.radioBackDown = false
                m.livePresentationIntent = presentation
                expandPlayback()
                settleColdPlayback(coldToken, "replaced")
                return
            end if
        end if
    end if
    transport = dispatcharrLiveTransport(m.devicePreferences.liveTransport, m.hlsAvailable)
    descriptor = livePlaybackDescriptor(m.baseUrl, channel, transport)
    connection = invalid
    if m.connectionStore <> invalid then connection = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    directM3u = connection <> invalid and connection.provider = "m3u"
    directXtream = connection <> invalid and connection.provider = "xtream"
    if directM3u or directXtream
        streamUrl = m3uStreamUrl(textValue(channel.streamUrl))
        if directXtream then streamUrl = xtreamLiveUrl(m.baseUrl, m.xcUsername, m.xcPassword, textValue(channel.streamId), textValue(m.xcLiveFormat))
        descriptor = invalid
        if streamUrl <> ""
            descriptor = {url: streamUrl, streamFormat: directLiveStreamFormat(streamUrl), live: true, title: textValue(channel.name), programId: textValue(channel.uuid)}
        end if
    end if
    if descriptor = invalid
        showPlaybackFailure(-4, "Channel or server information is missing or invalid.")
        settleColdPlayback(coldToken, "unavailable")
        return
    end if
    cancelStartupWatch()
    if deferRequiredAacTune(channel, forceRetune, useAac, preserveStartupBudget, tuneStartedAt, coldToken, presentation) then return
    ' Both automatic AAC recovery paths replace the reader, not the tune.
    ' Keep Radio input alive through Back-up only for that same live owner.
    keepRadioBack = false
    if forceRetune and useAac and preserveStartupBudget and m.page = "player" and m.radioBackDown = true and radioPresentationActive() and m.liveSession <> invalid
        keepRadioBack = m.liveSession.item = channel.uuid and m.liveSession.account = m.accountIdentity and m.liveSession.aeriosession = currentUserSessionId()
    end if
    if not keepRadioBack then clearRadioPresentation()
    m.guide.active = false
    m.guide.visible = false
    m.screen.visible = false
    m.browser.active = false
    m.playerOptions.active = false
    m.transport.active = false
    m.transport.visible = false
    m.userInfoOpen = false
    m.mini = false
    m.miniFrame.visible = false
    m.guide.miniActive = false
    cancelStartupWatch()
    if not preserveStartupBudget
        m.startupRetryCount = 0
        m.startupRetryLimit = m.devicePreferences.liveStartupRetries
    end if
    if not preserveStartupBudget then m.aacDecodeRetried = false
    if not preserveStartupBudget then m.liveRetryCount = 0
    m.liveBufferWatch = invalid
    replacesReader = m.video.content <> invalid and (m.hlsMintTask = invalid or m.hlsMintReplacesReader = true)
    cancelHlsMint()
    m.video.control = "stop"
    closeOwnedHlsSession()
    m.streamReady = false
    m.decoderKeysReported = false
    m.decoderSnapshot = {}
    m.playingChannel = channel
    captureLiveRadioDetail()
    m.livePresentationIntent = presentation
    m.liveSession = mediaSession(m.accountIdentity, CreateObject("roDeviceInfo").getRandomUUID(), "live", channel.uuid, uiNow())
    m.liveSession.aeriosession = currentUserSessionId()
    if tuneStartedAt > 0 and tuneStartedAt <= uiNow() then m.liveSession.openedAt = tuneStartedAt
    applyVideoLayout()
    m.recordedChannel = ""
    if not forceRetune then m.guide.callFunc("selectPlayingChannel", channel.uuid)
    m.guide.playbackChannel = channel
    content = CreateObject("roSGNode", "ContentNode")
    content.setFields(descriptor)
    m.activeAudioProfile = ""
    if m.devicePreferences.audioMode = "aac" then useAac = true
    if m.devicePreferences.audioMode = "auto"
        for each id in m.accountPreferences.aacChannels
            if id = channel.uuid then useAac = true
        end for
    end if
    audioProfile = m.aacProfile
    if m.devicePreferences.audioMode = "auto" then audioProfile = preferredAutoAudioProfile(m.aacProfile, m.ac3Profile)
    if not directM3u and not directXtream and useAac and audioProfile <> invalid
        m.activeAudioProfile = audioProfile.id
        content.url += "&output_profile=" + m.activeAudioProfile
    else if not directM3u and not directXtream and m.devicePreferences.audioMode = "direct"
        content.url += "&output_profile=0"
    end if
    content.httpCertificatesFile = "common:/certs/ca-bundle.crt"
    mode = "x-api-key"
    userAgent = ""
    if connection <> invalid
        mode = connection.authMode
        userAgent = connection.userAgent
    end if
    content.httpHeaders = dispatcharrHeaderLines("", mode, userAgent)
    if directM3u and connection <> invalid
        if textValue(connection.referer) <> ""
            headers = dispatcharrHeaderLines("", mode, userAgent)
            headers.push("Referer: " + connection.referer)
            content.httpHeaders = headers
        end if
    end if
    if not directM3u and not directXtream
        ' Proxy playback can forward Authorization to the source. The safe
        ' Dispatcharr-only key remains available even in API auth-only mode.
        playbackMode = mode
        if playbackMode = "authorization" then playbackMode = "x-api-key"
        content.httpHeaders = dispatcharrHeaderLines(m.apiKey, playbackMode, userAgent)
    end if
    m.video.content = content
    playbackKey = ""
    if not directM3u and not directXtream then playbackKey = m.apiKey
    if not requestGateTrackRenderer(m.video, content.url, playbackKey)
        m.video.content = invalid
        settleColdPlayback(coldToken, "denied")
        stopPlayback()
        showNotice("Requests are paused for this account or server.")
        return
    end if
    m.page = "player"
    m.video.visible = not radioPresentationActive()
    bindColdLiveReader(coldToken, content)
    applyLivePresentation()
    ' AerioVideo forwards keys to the Scene instead of native transport actions.
    print "[playback] tuning channel "; channel.number; " requested reader="; content.streamFormat
    focusPlaybackInput()
    ownedHls = content.streamFormat = "hls" and connection <> invalid and connection.provider = "dispatcharr"
    if ownedHls
        beginOwnedHlsPlayback(content, replacesReader)
    else
        beginStartupWatch(content, false, connection <> invalid and connection.provider = "dispatcharr")
        m.video.control = "play"
    end if
    m.playerClock.control = "start"
    showTuneBanner(channel)
end sub

sub onRequestGateSnapshot()
    rememberHeldRequestGateBinding()
    if m.video <> invalid
        if not requestGateRendererAllowed(m.video) then stopPlayback()
    end if
    requestGateFenceRenderers(m.top)
end sub

' Automatic info card after a tune, channel commit or mini-player expand.
' With the pop-up off it appears only when the viewer opens the player info.
sub showTuneBanner(channel as object)
    if m.devicePreferences.infoOnTune = false
        m.bannerTimer.control = "stop"
        hideBanner()
        return
    end if
    showChannelBanner(channel, playerInfoHint())
end sub

sub showChannelBanner(channel as object, hint as string)
    if m.mini or m.pictureCover.visible or radioPresentationActive() then return
    m.banner.channel = channel
    m.banner.info = m.guide.callFunc("cachedPlaybackInfo", channel, uiNow())
    m.banner.playhead = invalid
    if m.pendingChannel = invalid then updateLivePresentation()
    m.banner.hint = hint
    m.banner.playbackState = m.video.state
    if m.pendingChannel <> invalid then m.banner.playbackState = "preview"
    m.banner.visible = true
    m.banner.now = uiNow()
    m.bannerTimer.control = "stop"
    if not m.transport.active and not m.userInfoOpen then m.bannerTimer.control = "start"
    updateBufferingIndicator()
end sub

' The native live Video UI is disabled. Keep a small status outside the info
' banner so a dismissed/expired banner stays dismissed during rebuffering.
sub updateBufferingIndicator()
    if m.bufferingIndicator = invalid or m.bufferingSpinner = invalid then return
    show = m.playingChannel <> invalid and m.video.state = "buffering"
    if m.page <> "player" and not (m.page = "guide" and m.mini) then show = false
    if m.banner.visible or m.pictureCover.visible or radioPresentationActive() or m.pendingChannel <> invalid then show = false
    if m.browser.active or m.playerOptions.active then show = false
    if show
        m.bufferingIndicator.translation = [1536, 146]
        m.bufferingIndicator.scale = [1.0, 1.0]
        if m.mini
            m.bufferingIndicator.translation = [1590, 180]
            m.bufferingIndicator.scale = [0.72, 0.72]
        end if
    end if
    if m.bufferingIndicator.visible = show then return
    m.bufferingIndicator.visible = show
    if show then m.bufferingSpinner.control = "start" else m.bufferingSpinner.control = "stop"
end sub

function playerInfoHint() as string
    hint = playerRemoteHint(m.userInfoOpen = true)
    if m.video.state = "buffering"
        stage = "Buffering... "
        if m.startupWatch <> invalid then stage = "Starting stream (" + m.startupWatch.clock.totalSeconds().toStr() + "s)... "
        if m.liveBufferWatch <> invalid then stage = "Buffering (" + m.liveBufferWatch.clock.totalSeconds().toStr() + "s)... "
        hint = stage + hint
    end if
    remaining = sleepTimerRemaining(m.sleepDeadline, uiNow())
    if remaining > 0 then hint += "    Sleep " + ((remaining + 59) \ 60).toStr() + "m"
    return hint
end function

sub onPlaybackInfo(event as object)
    if not m.guide.isSameNode(event.getRoSGNode()) then return
    if m.page <> "player" or m.playingChannel = invalid or m.pendingChannel <> invalid then return
    info = event.getData()
    if type(info) <> "roAssociativeArray" then return
    if info.channelUuid <> m.playingChannel.uuid then return
    ' Never reopen a dismissed overlay or steal focus when metadata arrives.
    m.banner.info = info
    updateLivePresentation()
    m.banner.now = uiNow()
end sub

sub onPlayerClock()
    m.guide.sleepActive = m.sleepDeadline > uiNow()
    if not radioPresentationActive() then applyLivePresentation()
    updateLivePresentation()
    if m.page = "player" then m.banner.now = uiNow()
    if radioPresentationActive() then refreshRadioPresentation()
    if m.playingChannel <> invalid
        if sleepTimerRemaining(m.sleepDeadline, uiNow()) = 0
            m.sleepDeadline = 0
            stopPlayback()
            showNotice("Sleep timer finished. Playback stopped.")
            print "[player] sleep timer expired"
        else if m.banner.visible
            m.banner.hint = playerInfoHint()
        end if
    end if
    checkStartupPlayback()
    checkHlsMint()
    checkLivePlayback()
end sub

sub updateLivePresentation()
    if m.liveSession = invalid or m.playingChannel = invalid then return
    if m.pendingChannel <> invalid then return
    now = uiNow()
    clock = mediaLiveClock(m.liveSession, m.video.state, m.video.position, m.video.positionInfo, m.video.clipId, now, m.video.pauseBufferOverflow)
    m.banner.playhead = clock
    playbackEpoch = 0
    if clock.known
        if clock.delayed or m.video.state = "paused"
            playbackEpoch = clock.epoch
            m.banner.info = m.guide.callFunc("cachedPlaybackInfo", m.playingChannel, clock.epoch)
        end if
    end if
    m.guide.playbackEpoch = playbackEpoch
end sub

sub togglePlayerInfo()
    if m.pendingChannel <> invalid then return
    if m.userInfoOpen
        m.bannerTimer.control = "stop"
        hideBanner()
    else if m.playingChannel <> invalid
        m.transport.active = false
        m.userInfoOpen = true
        m.transport.visible = true
        showChannelBanner(m.playingChannel, playerInfoHint())
        focusPlaybackInput()
    end if
end sub

sub queueChannelSwitch(direction as integer)
    if m.playingChannel = invalid then return
    current = m.playingChannel
    if m.pendingChannel <> invalid then current = m.pendingChannel
    selection = m.guide.callFunc("adjacentPlayingChannel", current.uuid, direction)
    if selection = invalid
        showNotice("This channel is outside the guide's current filter. Use Channels or change the guide group to continue browsing.")
        return
    end if
    if not selection.changed
        hint = "First channel in this list"
        if direction > 0 then hint = "Last channel in this list"
        showChannelBanner(selection.channel, hint)
        return
    end if
    m.pendingChannel = selection.channel
    showChannelBanner(m.pendingChannel, "Switching channel...  |  Up/Down to choose  |  Back to guide")
    ' Coalesce key repeats so rapidly browsing doesn't open every intermediate stream.
    m.channelTuneTimer.control = "stop"
    m.channelTuneTimer.control = "start"
end sub

sub commitChannelSwitch()
    if m.heldZap <> "" then return
    if m.page <> "player" or m.pendingChannel = invalid then return
    channel = m.pendingChannel
    m.pendingChannel = invalid
    if m.playingChannel <> invalid
        if m.playingChannel.uuid = channel.uuid
            showTuneBanner(channel)
            return
        end if
    end if
    startPlayback(channel)
end sub

sub onBannerTimeout()
    ' Explicitly summoned chrome belongs to the viewer, not the tune-in timer.
    ' Also guard an expiry event already queued before the timer was stopped.
    if m.userInfoOpen or m.transport.active or radioPresentationActive() then return
    hideBanner()
end sub

sub enterPlayerControls()
    cancelPlayerOkHold()
    m.bannerTimer.control = "stop"
    m.userInfoOpen = true
    m.banner.visible = true
    m.transport.visible = true
    m.transport.active = true
    updateBufferingIndicator()
    ' Reassert focus even when active was already true after an interrupted handoff.
    m.transport.setFocus(true)
end sub

sub hideBanner()
    if m.transport.active then return
    m.banner.visible = false
    m.userInfoOpen = false
    m.transport.visible = false
    updateBufferingIndicator()
end sub

sub stopPlayback(preserveGuideVod = false as boolean)
    if m.coldPlayback <> invalid
        if m.coldPlayback.failing <> true and (coldLiveReaderToken() <> "" or coldAacToken() <> "") then retireColdPlayback("cancelled")
    end if
    if not preserveGuideVod and m.vodDeepLinkTask <> invalid then cancelVodDeepLink()
    cancelHlsMint()
    if m.settingsHub <> invalid then m.settingsHub.active = false
    m.startMiniAfterPlayback = false
    if m.liveSession <> invalid then mediaEnd(m.liveSession)
    cancelPlaybackFailure()
    m.liveBufferWatch = invalid
    cancelAacWait()
    cancelAacFailure()
    cancelStartupWatch()
    cancelPlayerOkHold()
    cancelHeldZap()
    m.audioCheck.control = "stop"
    restorePicture()
    clearRadioPresentation()
    m.livePresentationIntent = "auto"
    cancelSourceOperation()
    wasSetup = m.page = "setup"
    m.browser.active = false
    m.transport.active = false
    m.transport.visible = false
    m.userInfoOpen = false
    m.mini = false
    m.miniFrame.visible = false
    m.guide.miniActive = false
    m.sleepDeadline = 0
    m.playerOptions.active = false
    m.guide.sleepActive = false
    m.playerClock.control = "stop"
    m.channelTuneTimer.control = "stop"
    m.pendingChannel = invalid
    m.playingChannel = invalid
    m.streamReady = false
    m.decoderSnapshot = {}
    m.page = "guide"
    m.video.control = "stop"
    closeOwnedHlsSession()
    m.video.visible = false
    m.video.content = invalid
    m.bannerTimer.control = "stop"
    m.banner.visible = false
    m.banner.channel = invalid
    m.banner.info = invalid
    updateBufferingIndicator()
    m.guide.playbackChannel = invalid
    m.guide.playbackEpoch = 0
    m.guide.visible = true
    m.guide.active = true
    if wasSetup
        m.guide.active = false
        m.guide.visible = false
        m.page = "setup"
        m.screen.visible = true
        m.top.setFocus(true)
    end if
end sub

sub minimizePlayback(fromRemote = false as boolean)
    cancelPlayerOkHold()
    cancelHeldZap()
    restorePicture()
    if m.playingChannel = invalid then return
    if radioPresentationActive()
        stopPlayback()
        return
    end if
    if coldLiveReaderToken() <> "" then retireColdPlayback("cancelled")
    m.channelTuneTimer.control = "stop"
    m.pendingChannel = invalid
    m.playerOptions.active = false
    m.browser.active = false
    m.transport.active = false
    hideBanner()
    m.bannerTimer.control = "stop"
    m.mini = true
    m.page = "guide"
    applyVideoLayout()
    m.miniCaption.text = m.playingChannel.name
    m.miniFrame.visible = true
    m.guide.miniActive = true
    m.screen.visible = false
    m.guide.visible = true
    if fromRemote then m.guide.callFunc("beginEpgLaunch")
    m.guide.active = true
    updateBufferingIndicator()
    print "[player] minimized without retune"
end sub

sub expandPlayback()
    restorePicture()
    if m.playingChannel = invalid then return
    m.mini = false
    m.page = "player"
    m.miniFrame.visible = false
    m.guide.miniActive = false
    m.guide.active = false
    m.guide.visible = false
    m.screen.visible = false
    applyVideoLayout()
    m.userInfoOpen = false
    if not radioForCurrentTune() then clearRadioPresentation(true)
    applyLivePresentation()
    focusPlaybackInput()
    showTuneBanner(m.playingChannel)
    print "[player] expanded without retune"
end sub

function currentVideoAspect() as string
    if m.playingChannel = invalid then return ""
    if m.accountPreferences.videoAspects.doesExist(m.playingChannel.uuid) then return m.accountPreferences.videoAspects[m.playingChannel.uuid]
    return ""
end function

sub applyVideoLayout()
    m.video.allowOptionsKeyOverride = m.mini
    width = 1920.0
    height = 1080.0
    origin = [0, 0]
    if m.mini
        width = 400.0
        height = 225.0
        origin = [1424, 16]
    end if
    layout = videoGeometry(width, height, m.devicePreferences.videoScale, currentVideoAspect())
    m.videoViewport.translation = origin
    m.videoViewport.clippingRect = [0, 0, width, height]
    m.video.width = layout.width
    m.video.height = layout.height
    m.video.scale = layout.scale
    m.video.translation = layout.translation
end sub

sub onGuidePlayerRequest(event as object)
    if userProfileUiClosed() then return
    if not m.guide.isSameNode(event.getRoSGNode()) then return
    if event.getData() = "searchMovies" or event.getData() = "searchSeries"
        kind = "movie"
        if event.getData() = "searchSeries" then kind = "series"
        openVodLibrary(kind)
        if m.page = "library" then m.vod.callFunc("openVodSearch")
        return
    end if
    if event.getData() = "settingsHub"
        openSettingsHub()
        return
    end if
    if event.getData() = "profiles"
        openUserProfileSwitcher()
        return
    end if
    if event.getData() = "exitApp"
        m.top.exitRequested = true
        return
    end if
    if event.getData() = "dvrHome"
        openDvrLibrary()
        return
    end if
    if event.getData() = "vodHome"
        if m.capabilities.movies = "allowed" then openVodLibrary("movie") else if m.capabilities.series = "allowed" then openVodLibrary("series")
        return
    end if
    if event.getData() = "toggleVod"
        m.accountPreferences.vodEnabled = m.accountPreferences.vodEnabled = false
        persistAccountPreferences()
        updateLibraryPermissions()
        return
    end if
    if event.getData() = "diagnostics"
        showDiagnostics()
        return
    end if
    if event.getData() = "movies" or event.getData() = "series"
        kind = "movie"
        if event.getData() = "series" then kind = "series"
        openVodLibrary(kind)
        return
    end if
    if event.getData() = "cancelPendingTune"
        if m.vodDeepLinkTask <> invalid then cancelVodDeepLink()
        cancelAacWait()
        showNotice("Pending channel tune cancelled.")
        return
    end if
    if event.getData() = "cancelSleep"
        cancelSleepTimer()
        return
    end if
    if event.getData() = "refreshChannels"
        entry = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
        if entry <> invalid
            if entry.provider = "m3u" or entry.provider = "xtream"
                if m.playingChannel <> invalid then stopPlayback()
                if entry.provider = "xtream"
                    m.username = m.xcUsername
                    m.password = m.xcPassword
                end if
                showConnection()
                connectServer()
                return
            end if
        end if
        refreshChannelLineup()
        return
    end if
    if event.getData() = "expandPlayer" then expandPlayback()
    if event.getData() = "stopPlayer" then stopPlayback()
    if event.getData() = "optionsPlayer"
        expandPlayback()
        openPlayerOptions()
    end if
end sub

sub openChannelBrowser(mode = "channels" as string)
    cancelPlayerOkHold()
    cancelHeldZap()
    if m.playingChannel = invalid then return
    m.channelTuneTimer.control = "stop"
    m.pendingChannel = invalid
    m.transport.active = false
    hideBanner()
    m.playerOptions.active = false
    model = m.guide.callFunc("playerBrowserData")
    model.mode = mode
    model.recent = m.accountPreferences.recent
    model.historyAccount = m.accountIdentity
    model.baseUrl = m.baseUrl
    model.apiKey = m.apiKey
    m.browser.playingUuid = m.playingChannel.uuid
    m.browser.model = userViewEvent(model, currentUserSessionId())
    m.browser.active = true
    updateBufferingIndicator()
end sub

sub onBrowserSelected(event as object)
    if not userEventCurrent(event.getData()) then return
    if m.page <> "player" then return
    m.browser.active = false
    startPlayback(event.getData())
end sub

sub onBrowserClosed()
    if m.page = "player" and not m.browser.active and not m.playerOptions.active and not m.transport.active
        canRestore = not userProfileUiClosed()
        if m.top.dialog <> invalid then canRestore = canRestore and m.top.dialog.wasClosed = true
        if canRestore
            if radioPresentationActive() then m.banner.visible = true
            focusPlaybackInput()
        end if
    end if
    updateBufferingIndicator()
end sub

sub onBrowserInfoRequest(event as object)
    if not m.browser.active then return
    m.browser.nowTitles = m.guide.callFunc("browserNowTitles", event.getData())
end sub

sub zapPreviousChannel()
    if m.playingChannel = invalid then return
    id = previousWatched(m.accountPreferences, m.playingChannel.uuid)
    channel = m.guide.callFunc("channelByUuid", id)
    if channel = invalid
        showNotice("No previous channel is available in this account.")
        return
    end if
    startPlayback(channel)
end sub

sub onTransportAction(event as object)
    action = event.getData()
    if action = "play"
        togglePause()
    else if action = "playonly"
        setManualPlaybackPaused(false)
    else if action = "channels"
        openChannelBrowser()
    else if action = "recent"
        openChannelBrowser("recent")
    else if action = "minimize"
        minimizePlayback()
    else if action = "options"
        openPlayerOptions()
    else if action = "stop"
        stopPlayback()
    end if
end sub

sub onTransportDismissed()
    hideBanner()
    if m.page = "player" then focusPlaybackInput()
end sub

sub onTransportInfoFocus()
    if m.page <> "player" then return
    m.transport.active = false
    m.transport.visible = true
    m.banner.visible = true
    m.userInfoOpen = true
    updateBufferingIndicator()
    focusPlaybackInput()
    m.bannerTimer.control = "stop"
end sub

sub togglePause()
    paused = m.video.state = "paused"
    if pictureRecoveryReplacementCurrent()
        paused = m.recoveryPausePending
    else if pictureRecoveryBridgeCurrent()
        paused = m.recoveryPaused
    end if
    setManualPlaybackPaused(not paused)
end sub

sub setManualPlaybackPaused(paused as boolean)
    ' During a guarded restart, the command is authoritative even if the old
    ' reader has not yet reported its pause/resume acknowledgement.
    if pictureRecoveryReplacementCurrent()
        m.recoveryPausePending = paused
        return ' Do not replace the pending reader's play command.
    end if
    supersedes = false
    if pictureRecoveryBridgeCurrent()
        supersedes = paused <> m.recoveryPaused
        m.recoveryPaused = paused
    end if
    if m.video.state = "playing" and (paused or supersedes)
        if paused then m.video.control = "pause" else m.video.control = "resume"
    else if m.video.state = "paused" and (not paused or supersedes)
        if paused then m.video.control = "pause" else m.video.control = "resume"
    end if
end sub

function pictureRecoveryReplacementCurrent() as boolean
    if m.recoveryPauseContent = invalid or m.video.content = invalid then return false
    return m.recoveryPauseContent.isSameNode(m.video.content)
end function

function pictureRecoveryBridgeCurrent() as boolean
    if m.recoveryTask = invalid or m.recoveryIssued or m.recoveryContent = invalid or m.video.content = invalid then return false
    return m.recoveryContent.isSameNode(m.video.content) and taskUserSessionCurrent(m.recoveryTask)
end function

sub openPlayerOptions(kind = "main" as string)
    cancelPlayerOkHold()
    cancelHeldZap()
    previousKind = m.optionKind
    previousFocus = m.playerOptions.focusedIndex
    m.optionKind = kind
    if kind <> "aspect" then m.pendingScale = ""
    m.transport.active = false
    m.browser.active = false
    m.channelTuneTimer.control = "stop"
    m.pendingChannel = invalid
    m.bannerTimer.control = "stop"
    hideBanner()
    title = "AerioTV player options"
    note = "Back returns to the parent menu."
    if kind = "main" then note = "Up/Down scroll all choices. Back returns to playback."
    items = [
        {title: "Audio track", action: "audioMenu"}
        {title: "Audio compatibility: " + m.devicePreferences.audioMode, action: "audioModeMenu"}
        {title: "Captions: " + m.video.globalCaptionMode, action: "captionsMenu"}
        {title: "Subtitle track", action: "subtitleMenu"}
        {title: "Stream Info", action: "streamInfo"}
        {title: "Video scale preference: " + m.devicePreferences.videoScale, action: "scaleMenu"}
        {title: "Channels", action: "channels"}
        {title: "Recently Watched", action: "recent"}
        {title: "Last channel", action: "last"}
        {title: "Minimize to guide", action: "minimize"}
        {title: "Hide picture (foreground listening)", action: "hidePicture"}
        {title: "Sleep timer: " + sleepTimerLabel(m.sleepDeadline, uiNow()), action: "sleepMenu"}
        {title: "Channel direction", action: "directionMenu"}
        {title: "Clock format: " + m.devicePreferences.clockFormat, action: "clockMenu"}
        {title: "Stop playback", action: "stop"}
        {title: "Close", action: "close"}
    ]
    if m.serverAccountId <> "" then items.unshift({title: "Live transport: " + m.devicePreferences.liveTransport, action: "liveTransportMenu"})
    if radioPresentationActive()
        for i = items.count() - 1 to 0 step -1
            if items[i].action = "minimize" or items[i].action = "hidePicture" then items.delete(i)
        end for
    else
        items.unshift({title: "Radio Mode (foreground listening)", action: "radioMode"})
    end if
    if m.sleepDeadline > 0 then items.unshift({title: "Cancel sleep timer", action: "cancelSleep"})
    if m.playingChannel <> invalid and m.capabilities.catchup = "allowed"
        if catchupChannelDays(m.capabilities.catchup, m.channelFacts, textValue(m.playingChannel.id)) > 0 then items.unshift({title: "Rewind history (provider)", action: "rewindHistory"})
    end if
    if m.capabilities.switchStreams = "allowed"
        if pictureRecoveryAvailable() then items.unshift({title: "Recover frozen picture (this player)", action: "recoverPicture"})
        role = currentUserSettingsRole()
        if not radioPresentationActive() and (role = "user" or role = "admin") then items.unshift({title: "Switch stream source", action: "sourceMenu"})
    else if m.capabilities.switchStreams = "unknown"
        items.unshift({title: "Refresh source-switch permissions", action: "refreshCapabilities"})
    end if
    if kind = "main" and not radioPresentationActive() and m.capabilities.dvr = "manage" and m.playingChannel <> invalid
        items.unshift({title: "Record current program on server", action: "recordCurrent"})
    end if
    if kind = "clock"
        title = "Clock format"
        items = []
        for each mode in ["system", "12", "24"]
            items.push({title: mode, action: "clock", value: mode})
        end for
    else if kind = "audioMode"
        title = "Audio compatibility"
        note = "Automatic uses an existing AC3 profile, or AAC if none is available."
        items = []
        for each choice in [{value: "auto", title: "Automatic compatible audio"}, {value: "direct", title: "Direct source audio"}, {value: "aac", title: "Always use AAC compatibility"}]
            label = choice.title
            if choice.value = m.devicePreferences.audioMode then label = "[Selected] " + label
            items.push({title: label, action: "audioMode", value: choice.value})
        end for
    else if kind = "liveTransport"
        title = "Dispatcharr live transport"
        note = "Automatic: MPEG-TS. HLS requires a compatible server."
        items = []
        for each choice in [{value: "auto", title: "Automatic (MPEG-TS)"}, {value: "ts", title: "MPEG-TS"}, {value: "hls", title: "HLS (test server)"}]
            label = choice.title
            if choice.value = m.devicePreferences.liveTransport then label = "[Selected] " + label
            items.push({title: label, action: "liveTransport", value: choice.value})
        end for
    else if kind = "scale"
        title = "Video scale"
        aspect = currentVideoAspect()
        note = "Source aspect for this channel: " + aspect + ". Transforms keep the same player session."
        if aspect = "" then note = "Source aspect unknown: using native Fit. Fill/Stretch require a per-channel aspect setting."
        items = []
        for each mode in ["fit", "fill", "stretch"]
            label = mode
            if mode = "fit" then label = "Fit — preserve native aspect"
            if mode = "fill" then label = "Fill — crop edges (preview)"
            if mode = "stretch" then label = "Stretch — distortion (preview)"
            if mode = m.devicePreferences.videoScale then label = "[Preferred] " + label
            items.push({title: label, action: "scale", value: mode})
        end for
        items.push({title: "Set this channel's source aspect", action: "aspectMenu"})
    else if kind = "aspect"
        title = "Source aspect for this channel"
        note = "Use the full encoded picture's aspect, including baked-in black bars. Saved only for this account/channel."
        items = [{title: "Automatic / unknown — native Fit", action: "aspect", value: ""}]
        for each aspect in ["4:3", "16:9", "21:9"]
            label = aspect
            if aspect = currentVideoAspect() then label = "[Selected] " + aspect
            items.push({title: label, action: "aspect", value: aspect})
        end for
    else if kind = "streamInfo"
        title = "Stream Info"
        note = "Native and server-reported snapshots. OK refreshes; Back returns to options."
        if m.serverStreamInfo = invalid then loadServerStreamInfo()
        if m.serverStreamMessage <> "" then note = m.serverStreamMessage
        snapshot = invalid
        if m.streamReady
            snapshot = {videoFormat: m.video.videoFormat, audioFormat: m.video.audioFormat, streamInfo: m.video.streamInfo, bufferingStatus: m.video.bufferingStatus, decoderStats: m.decoderSnapshot}
        end if
        facts = nativeStreamDetails(snapshot, m.apiKey)
        items = []
        for each entry in [{label: "Video codec", key: "video"}, {label: "Audio codec", key: "audio"}, {label: "Decoded resolution", key: "resolution"}, {label: "Frame rate", key: "frameRate"}, {label: "Stream bitrate", key: "bitrate"}, {label: "Network estimate", key: "network"}, {label: "Buffering progress", key: "buffering"}]
            items.push({title: entry.label + ": " + facts[entry.key], action: "streamInfo"})
        end for
        transport = "MPEG-TS"
        if m.video.content <> invalid
            if m.video.content.streamFormat = "hls" then transport = "HLS"
        end if
        items.push({title: "State: " + m.video.state + "  |  Requested transport: " + transport, action: "streamInfo"})
        for each entry in [{label: "Rendered frames", key: "rendered"}, {label: "Dropped frames", key: "dropped"}, {label: "Repeated frames", key: "repeated"}, {label: "Stream errors", key: "errors"}]
            items.push({title: entry.label + ": " + facts[entry.key], action: "streamInfo"})
        end for
        server = m.serverStreamInfo
        if server = invalid then server = serverStreamDetails(invalid)
        for each entry in [{label: "Server resolution", key: "resolution"}, {label: "Server source frame rate", key: "frameRate"}, {label: "Server video codec", key: "video"}, {label: "Server audio codec", key: "audio"}, {label: "Server pixel format", key: "pixels"}]
            items.push({title: entry.label + ": " + server[entry.key], action: "streamInfo"})
        end for
    else if kind = "sleep"
        title = "Sleep timer"
        items = []
        remaining = sleepTimerRemaining(m.sleepDeadline, uiNow())
        if remaining >= 0
            note = ((remaining + 59) \ 60).toStr() + " minutes remaining"
            items.push({title: "Cancel timer", action: "sleep", minutes: 0})
        else
            note = "Stops playback; continues across channel changes and mini-player."
        end if
        for each minutes in [30, 60, 90, 120]
            items.push({title: minutes.toStr() + " minutes", action: "sleep", minutes: minutes})
        end for
    else if kind = "direction"
        title = "Channel direction"
        note = "Saved device preference; full remote customization is tracked separately."
        items = []
        for each choice in [{value: "apple", title: "Up next / Down previous (Apple TV)"}, {value: "guide", title: "Up previous / Down next (guide order)"}]
            titleText = choice.title
            if choice.value = m.devicePreferences.channelDirection then titleText = "[Selected] " + titleText
            items.push({title: titleText, action: "direction", value: choice.value})
        end for
    else if kind = "audio"
        title = "Audio track"
        items = playbackTrackChoices(m.video.availableAudioTracks, "audio", m.video.audioTrack)
        if items.count() = 0 then items.push({title: "No audio tracks reported by this stream", action: "close"})
    else if kind = "subtitle"
        title = "Subtitle track"
        note = "Current caption mode: " + m.video.globalCaptionMode
        items = playbackTrackChoices(m.video.availableSubtitleTracks, "subtitle", m.video.subtitleTrack)
        if items.count() = 0 then items.push({title: "No subtitle tracks reported by this stream", action: "close"})
    else if kind = "captions"
        title = "Captions"
        note = "This changes Roku's system-wide caption mode."
        items = []
        for each mode in ["Off", "On", "Instant replay"]
            text = mode
            if mode = m.video.globalCaptionMode then text = "[Selected] " + mode
            items.push({title: text, action: "captions", mode: mode})
        end for
    end if
    focusIndex = 0
    if kind = "streamInfo" and previousKind = kind and previousFocus <> invalid then focusIndex = previousFocus
    if kind = "main"
        for i = 0 to items.count() - 1
            if items[i].action = m.optionReturnAction then focusIndex = i
        end for
    end if
    m.playerOptions.menu = {title: title, note: note, items: items, focusIndex: focusIndex}
    m.playerOptions.active = true
    updateBufferingIndicator()
end sub

sub onPlayerOption(event as object)
    if userProfileUiClosed() then return
    if m.page <> "player" then return
    item = event.getData()
    if item.action = "sourceMenu" or item.action = "source" or item.action = "sourceConfirm"
        if radioPresentationActive() then return
        role = currentUserSettingsRole()
        if role <> "user" and role <> "admin" then return
    end if
    if m.optionKind = "main" then m.optionReturnAction = item.action
    if item.action = "rewindHistory"
        m.playerOptions.active = false
        onPlayerOptionsClosed()
        openLiveRewind()
        return
    end if
    if item.action = "recordCurrent"
        if radioPresentationActive() then return
        m.playerOptions.active = false
        onPlayerOptionsClosed()
        requestPlayerRecording()
        return
    end if
    if item.action = "clockMenu"
        openPlayerOptions("clock")
        return
    else if item.action = "clock"
        m.devicePreferences.clockFormat = item.value
        applyClockFormat()
        persistPreferences()
    else if item.action = "audioModeMenu"
        openPlayerOptions("audioMode")
        return
    else if item.action = "liveTransportMenu"
        openPlayerOptions("liveTransport")
        return
    else if item.action = "liveTransport"
        m.devicePreferences.liveTransport = item.value
        if not persistPreferences() then showNotice("Live transport could not be saved; this tune uses the selected transport.")
        m.playerOptions.active = false
        startPlayback(m.playingChannel, true)
        return
    else if item.action = "audioMode"
        if item.value = "aac" and m.aacProfile = invalid and m.aacDiscoveryState <> "pending"
            showNotice("No active copy-video/AAC output profile is available. Refresh the connection or choose Automatic/Direct.")
            return
        end if
        m.devicePreferences.audioMode = item.value
        persistPreferences()
        m.playerOptions.active = false
        startPlayback(m.playingChannel, true)
        return
    else if item.action = "scaleMenu"
        openPlayerOptions("scale")
        return
    else if item.action = "aspectMenu"
        openPlayerOptions("aspect")
        return
    else if item.action = "scale"
        if item.value <> "fit" and currentVideoAspect() = ""
            m.pendingScale = item.value
            openPlayerOptions("aspect")
            return
        end if
        m.devicePreferences.videoScale = item.value
        applyVideoLayout()
        persistPreferences()
    else if item.action = "aspect"
        id = m.playingChannel.uuid
        if item.value = ""
            m.accountPreferences.videoAspects.delete(id)
        else
            if not m.accountPreferences.videoAspects.doesExist(id) and m.accountPreferences.videoAspects.count() >= 100
                showNotice("The 100-channel aspect limit is reached. Clear an existing channel's aspect before adding another.")
                return
            end if
            m.accountPreferences.videoAspects[id] = item.value
            if m.pendingScale <> "" then m.devicePreferences.videoScale = m.pendingScale
        end if
        m.pendingScale = ""
        applyVideoLayout()
        persistAccountPreferences()
    else if item.action = "streamInfo"
        m.serverStreamInfo = invalid
        openPlayerOptions("streamInfo")
        return
    else if item.action = "sleepMenu"
        openPlayerOptions("sleep")
        return
    else if item.action = "directionMenu"
        openPlayerOptions("direction")
        return
    else if item.action = "sourceMenu"
        loadStreamSources()
        return
    else if item.action = "sourceSelect"
        m.optionKind = "sourceConfirm"
        note = "Shared upstream: affects ALL viewers (" + m.sourceClientCount.toStr() + " clients reported). Roku stays connected."
        m.playerOptions.menu = {title: "Switch shared stream source?", note: note, items: [{title: "Switch to " + item.title, action: "sourceConfirm", id: item.id}, {title: "Cancel", action: "sourceMenu"}]}
        return
    else if item.action = "sourceConfirm"
        beginSourceOperation("switch", item.id)
        return
    else if item.action = "audioMenu"
        openPlayerOptions("audio")
        return
    else if item.action = "subtitleMenu"
        openPlayerOptions("subtitle")
        return
    else if item.action = "captionsMenu"
        openPlayerOptions("captions")
        return
    else if item.action = "audio"
        m.video.audioTrack = item.track
    else if item.action = "subtitle"
        m.video.subtitleTrack = item.track
    else if item.action = "captions"
        m.video.globalCaptionMode = item.mode
    else if item.action = "sleep"
        m.sleepDeadline = 0
        if item.minutes > 0 then m.sleepDeadline = uiNow() + item.minutes * 60
        m.guide.sleepActive = m.sleepDeadline > 0
        if item.minutes = 0 then showNotice("Sleep timer cancelled.")
    else if item.action = "cancelSleep"
        cancelSleepTimer()
    else if item.action = "direction"
        m.devicePreferences.channelDirection = item.value
        persistPreferences()
    end if
    m.playerOptions.active = false
    onPlayerOptionsClosed()
    if item.action = "channels" then openChannelBrowser()
    if item.action = "recent" then openChannelBrowser("recent")
    if item.action = "last" then zapPreviousChannel()
    if item.action = "minimize" then minimizePlayback()
    if item.action = "stop" then stopPlayback()
    if item.action = "recoverPicture" then recoverFrozenPicture()
    if item.action = "radioMode" and m.playingChannel <> invalid
        m.livePresentationIntent = "radio"
        applyLivePresentation()
    end if
    if item.action = "hidePicture"
        hidePicture()
        ' LabelList selection can transfer focus during the initiating OK event.
        ' Consume that press/repeats/release before allowing a new wake gesture.
        m.pictureWakeKey = "OK"
    end if
    if item.action = "refreshCapabilities"
        refreshCapabilities()
        showNotice("Refreshing account permissions. Reopen player options shortly.")
    end if
end sub

sub cancelSourceOperation()
    m.sourceWatch.control = "stop"
    m.sourceWatchState = invalid
    cancelPictureRecovery()
    clearServerStreamInfo()
    if m.sourceTask <> invalid
        m.sourceTask.unobserveField("result")
        cancelNetworkTask(m.sourceTask)
        m.sourceTask = invalid
    end if
end sub

sub cancelPictureRecovery()
    m.recoveryContent = invalid
    m.recoveryColdAttempt = invalid
    m.recoveryIssued = false
    clearPictureRecoveryPause()
    if m.recoveryTask <> invalid
        m.recoveryTask.unobserveField("ready")
        m.recoveryTask.unobserveField("result")
        m.recoveryTask.release = true
        m.recoveryTask = invalid
    end if
end sub

sub clearPictureRecoveryPause()
    m.recoveryPauseContent = invalid
    m.recoveryPausePending = false
end sub

sub clearServerStreamInfo()
    if m.streamInfoTask <> invalid
        m.streamInfoTask.unobserveField("result")
        cancelNetworkTask(m.streamInfoTask)
        m.streamInfoTask = invalid
    end if
    m.serverStreamInfo = invalid
    m.serverStreamMessage = ""
end sub

sub loadServerStreamInfo()
    if m.streamInfoTask <> invalid or m.playingChannel = invalid then return
    if m.capabilities.switchStreams <> "allowed"
        m.serverStreamMessage = "Server diagnostics require verified Dispatcharr admin access. Native metrics remain available."
        m.serverStreamInfo = serverStreamDetails(invalid)
        return
    end if
    m.serverStreamMessage = "Loading server metadata; native facts remain available."
    m.streamInfoTask = CreateObject("roSGNode", "StreamInfoTask")
    tagTaskForCurrentUser(m.streamInfoTask)
    m.streamInfoTask.baseUrl = m.baseUrl
    m.streamInfoTask.apiKey = m.apiKey
    m.streamInfoTask.channelUuid = m.playingChannel.uuid
    m.streamInfoTask.observeField("result", "onServerStreamInfo")
    m.streamInfoTask.control = "RUN"
end sub

sub onServerStreamInfo(event as object)
    if not isCurrentTaskEvent(event, m.streamInfoTask) then return
    result = event.getData()
    m.streamInfoTask.unobserveField("result")
    m.streamInfoTask = invalid
    if m.playingChannel = invalid then return
    if result.channelUuid <> m.playingChannel.uuid then return
    m.serverStreamInfo = result.details
    m.serverStreamMessage = "Server values describe upstream metadata, which may be cached. OK refreshes."
    if not result.ok then m.serverStreamMessage = "Server diagnostics unavailable. " + result.message
    if m.playerOptions.active and m.optionKind = "streamInfo" then openPlayerOptions("streamInfo")
end sub

sub loadStreamSources()
    beginSourceOperation("list", "")
end sub

sub beginSourceOperation(operation as string, streamId as string)
    role = currentUserSettingsRole()
    if role <> "user" and role <> "admin" then return
    if m.playingChannel = invalid or m.capabilities.switchStreams <> "allowed"
        showNotice("Stream source changes require verified admin permission.")
        return
    end if
    m.optionKind = "source"
    note = "Checking current permission and source state..."
    if operation = "switch" then note = "Switching shared source. Closing this menu does not undo the request."
    m.playerOptions.menu = {title: "Stream sources", note: note, items: [{title: "Close", action: "close"}]}
    m.playerOptions.active = true
    if m.sourceTask <> invalid then return
    if operation = "switch" then clearServerStreamInfo()
    m.sourceTask = CreateObject("roSGNode", "StreamSourceTask")
    tagTaskForCurrentUser(m.sourceTask)
    m.sourceTask.baseUrl = m.baseUrl
    m.sourceTask.apiKey = m.apiKey
    m.sourceTask.accountId = m.serverAccountId
    m.sourceTask.channelId = m.playingChannel.id
    m.sourceTask.channelUuid = m.playingChannel.uuid
    m.sourceTask.streamId = streamId
    m.sourceTask.operation = operation
    m.sourceTask.observeField("result", "onSourceResult")
    m.sourceTask.control = "RUN"
end sub

sub onSourceResult(event as object)
    if not isCurrentTaskEvent(event, m.sourceTask) then return
    result = event.getData()
    m.sourceTask.unobserveField("result")
    m.sourceTask = invalid
    if m.playingChannel = invalid then return
    if result.channelUuid <> m.playingChannel.uuid then return
    if not result.ok
        showNotice(result.message)
        if m.playerOptions.active and m.playerOptions.menu.title = "Stream sources"
            m.playerOptions.menu = {title: "Stream sources", note: result.message, items: [{title: "Refresh", action: "sourceMenu"}, {title: "Close", action: "close"}]}
        end if
        return
    end if
    if result.operation = "switch"
        print "[source-switch] confirmed id="; result.streamId; " clients="; result.clientCountBefore; "->"; result.clientCountAfter
        continuity = result.continuity.state
        print "[source-switch] client identity snapshot="; continuity
        message = "Source changed. Server client continuity could not be verified."
        if continuity = "preserved" then message = "Source changed. All original clients are still listed by the server."
        if continuity = "changed" then message = "Source changed, but some original clients are no longer listed by the server."
        if result.unchanged = true then message = "This source is already active. No source-change request was sent."
        if result.unchanged <> true
            m.sourceWatchState = {content: m.video.content, previous: m.video.positionInfo, ticks: 0, stalls: 0}
            m.sourceWatch.control = "start"
        end if
        showNotice(message)
        clearServerStreamInfo()
        if m.playerOptions.active and m.optionKind = "streamInfo" then openPlayerOptions("streamInfo")
        if m.playerOptions.active and m.playerOptions.menu.title = "Stream sources" then loadStreamSources()
        return
    end if
    m.sourceChoices = result.choices
    m.sourceClientCount = result.clientCount
    items = []
    for each choice in result.choices
        items.push({title: choice.title + "  (#" + choice.id + ")", action: "sourceSelect", id: choice.id})
    end for
    if items.count() = 0 then items.push({title: "No sources returned", action: "close"})
    if m.playerOptions.active and m.playerOptions.menu.title = "Stream sources"
        m.playerOptions.menu = {title: "Stream sources", note: "Active = URL-confirmed. Reported active = server ID (may lag). Changes affect ALL viewers.", items: items}
    end if
end sub

sub onPlayerOptionsClosed()
    cancelPlayerOkHold()
    applyLivePresentation()
    if m.page = "player" then focusPlaybackInput()
    updateBufferingIndicator()
end sub

sub focusPlaybackInput()
    ' Give the Video override an actual input owner. The hidden Video cannot
    ' receive focus, so foreground listening uses the separate input Group.
    if m.pictureCover.visible or radioPresentationActive()
        m.playerInput.setFocus(true)
    else
        m.video.setFocus(true)
    end if
end sub

sub onNativePlayerKey(event as object)
    input = event.getData()
    onKeyEvent(input.key, input.press)
end sub

sub onPlayerOptionsBack()
    if m.page <> "player" then return
    if m.optionKind = "main"
        onPlayerOptionsClosed()
    else if m.optionKind = "aspect"
        openPlayerOptions("scale")
    else if m.optionKind = "sourceConfirm"
        loadStreamSources()
    else
        openPlayerOptions()
    end if
end sub

sub hidePicture()
    cancelPlayerOkHold()
    if m.playingChannel = invalid or m.mini then return
    if m.pictureCover.visible or radioPresentationActive() then return
    cancelHeldZap()
    m.channelTuneTimer.control = "stop"
    m.pendingChannel = invalid
    m.browser.active = false
    m.playerOptions.active = false
    m.transport.active = false
    hideBanner()
    m.bannerTimer.control = "stop"
    ' Opaque graphics alone do not suppress every device's hardware video plane.
    ' Visibility/caption suppression changes rendering, not the playback session.
    m.hiddenCaptionMode = m.video.suppressCaptions
    m.video.suppressCaptions = true
    m.video.alwaysShowVideoPlanes = false
    m.video.visible = false
    m.pictureCover.visible = true
    updateBufferingIndicator()
    m.pictureHint.visible = true
    m.pictureHintTimer.control = "stop"
    m.pictureHintTimer.control = "start"
    focusPlaybackInput()
end sub

sub hidePictureHint()
    m.pictureHint.visible = false
end sub

sub restorePicture()
    m.pictureWakeKey = ""
    m.pictureHintTimer.control = "stop"
    wasHidden = m.pictureCover.visible
    if m.pictureCover.visible
        m.video.suppressCaptions = m.hiddenCaptionMode
        if m.playingChannel <> invalid then m.video.visible = true
    end if
    m.pictureCover.visible = false
    updateBufferingIndicator()
    if wasHidden and m.page = "player" and m.playingChannel <> invalid then focusPlaybackInput()
end sub

sub onNativeVideoOptions(event as object)
    if not event.getData() or m.page <> "guide" then return
    if m.top.dialog <> invalid
        if not m.top.dialog.wasClosed then return
    end if
    m.guide.callFunc("handleOptionsShortcut")
end sub

sub onDecoderStats()
    if not m.streamReady then return
    stats = m.video.decoderStats
    if type(stats) <> "roAssociativeArray" then return
    if stats.count() = 0 then return
    m.decoderSnapshot = stats
    if m.decoderKeysReported then return
    ' Schema discovery only: no URLs, headers, or arbitrary native values logged.
    print "[decoder] available keys="; FormatJson(stats.keys())
    m.decoderKeysReported = true
end sub

sub onVideoState()
    if m.playingChannel = invalid then return
    ' No reader owns the pending entry yet. A queued terminal event from the
    ' reader we just stopped must not fail the replacement before mint completes.
    if m.hlsMintTask <> invalid then return
    if ignoreOutgoingOwnedHlsFinish() then return
    pauseOnReady = false
    if m.recoveryPauseContent <> invalid
        state = m.video.state
        if not pictureRecoveryReplacementCurrent()
            clearPictureRecoveryPause()
        else if state = "playing" or state = "paused" or state = "error" or state = "finished"
            pauseOnReady = state = "playing" and m.recoveryPausePending
            clearPictureRecoveryPause()
        end if
    end if
    if m.video.state = "buffering" and m.startupWatch <> invalid
        m.startupWatch.guardOwnedHlsFinish = false
    end if
    if m.liveSession <> invalid then mediaObserve(m.liveSession, m.video.state, m.video.position, m.video.duration, invalid)
    if m.video.state = "playing" or m.video.state = "paused" then updateLivePresentation()
    if m.video.state <> "buffering" then m.liveBufferWatch = invalid
    if m.video.state = "playing" or m.video.state = "paused" then completeStartupWatch()
    if m.video.state = "playing" then m.streamReady = true
    m.transport.paused = m.video.state = "paused"
    refreshRadioPresentation()
    print "[playback] state="; m.video.state
    recordDiagnostic("playback", 0, m.video.state)
    if m.pendingChannel = invalid then m.banner.playbackState = m.video.state
    updateBufferingIndicator()
    if m.video.state = "error"
        code = m.video.errorCode
        ' Collect diagnostics before stop/content reset. Do not log media URLs.
        detail = m.video.errorStr
        if detail = "" then detail = m.video.errorMsg
        detail = sanitizePlaybackDiagnostic(detail, m.apiKey)
        print "[playback] code="; code; " detail="; detail
        recordDiagnostic("playback", code, detail)
        if m.pendingChannel <> invalid or m.heldZap <> "" then return
        if retryUnsupportedAacDecode(code, detail) then return
        if handleStartupFailure(code, detail) then return
        if retryInterruptedLive("error", code, detail) then return
        if m.startupWatch <> invalid and m.startupRetryCount > 0 then detail += chr(10) + m.startupRetryCount.toStr() + " of " + m.startupRetryLimit.toStr() + " startup retries used."
        failLivePlayback(code, detail)
    else if m.video.state = "finished"
        if m.pendingChannel <> invalid or m.heldZap <> "" then return
        if ignoreOutgoingAacFinish() then return
        if retryInterruptedLive("finished", 0, "") then return
        failLivePlayback(-1, "The live stream ended unexpectedly. Automatic recovery is unavailable or already used.")
    else if m.video.state = "buffering" or m.video.state = "paused"
        ' Update existing chrome, but do not reopen info the viewer dismissed
        ' (or whose tune-in timer expired) on every rebuffer/pause transition.
        if m.pendingChannel = invalid and m.banner.visible
            m.banner.hint = playerInfoHint()
            m.bannerTimer.control = "stop"
        end if
    else if m.video.state = "playing"
        if m.recoveryTask <> invalid and m.recoveryIssued then m.recoveryTask.release = true
        if pauseOnReady then m.video.control = "pause"
        m.audioCheck.control = "start"
        if m.playingChannel <> invalid
            if m.recordedChannel <> m.playingChannel.uuid
                m.accountPreferences = recordWatched(m.accountPreferences, m.playingChannel.uuid)
                m.guide.recentIds = m.accountPreferences.recent
                m.recordedChannel = m.playingChannel.uuid
                persistAccountPreferences()
            end if
        end if
        if m.banner.visible
            m.bannerTimer.control = "stop"
            if not m.transport.active and not m.userInfoOpen then m.bannerTimer.control = "start"
        end if
        if m.startMiniAfterPlayback = true
            m.startMiniAfterPlayback = false
            minimizePlayback()
        end if
    end if
end sub

sub checkSourceVideo()
    if m.sourceWatchState = invalid or m.playingChannel = invalid
        m.sourceWatch.control = "stop"
        return
    end if
    state = m.sourceWatchState
    if not state.content.isSameNode(m.video.content)
        m.sourceWatch.control = "stop"
        m.sourceWatchState = invalid
        return
    end if
    state.ticks++
    if m.video.state = "playing" and not m.pictureCover.visible and not radioPresentationActive()
        if sourceVideoStalled(state.previous, m.video.positionInfo, channelDeclaredRadio(m.playingChannel, m.channelFacts)) then state.stalls++ else state.stalls = 0
    else
        state.stalls = 0
    end if
    state.previous = m.video.positionInfo
    if state.stalls >= 2
        m.sourceWatch.control = "stop"
        m.sourceWatchState = invalid
        if m.devicePreferences.autoRecoverFrozen = false
            showNotice("The picture looks frozen. Hold OK, then choose Recover frozen picture.")
        else
            recoverFrozenPicture()
        end if
    else if state.ticks >= 10
        m.sourceWatch.control = "stop"
        m.sourceWatchState = invalid
    end if
end sub

function pictureRecoveryAvailable() as boolean
    if radioPresentationActive() then return false
    if m.hlsMintTask <> invalid or m.playingChannel = invalid or m.video.content = invalid then return false
    if m.hlsSession <> invalid
        if userProfileGateClosed() or m.hlsSession.userSession <> currentUserSessionId() then return false
        if m.video.content.url <> m.hlsSession.url then return false
    end if
    return not channelDeclaredRadio(m.playingChannel, m.channelFacts)
end function

sub recoverFrozenPicture()
    if m.recoveryTask <> invalid or not pictureRecoveryAvailable() then return
    m.recoveryColdAttempt = invalid
    attempt = m.coldPlayback
    if attempt <> invalid
        if attempt.reader <> invalid
            if attempt.reader.isSameNode(m.video.content)
                if coldLiveReaderToken() = "" then return
                m.recoveryColdAttempt = attempt
                attempt.position = invalid
            end if
        end if
    end if
    clearPictureRecoveryPause()
    m.sourceWatch.control = "stop"
    m.sourceWatchState = invalid
    m.recoveryContent = m.video.content
    m.recoveryPaused = m.video.state = "paused"
    m.recoveryIssued = false
    if m.playbackBridgeTaskFactory <> invalid
        m.recoveryTask = m.playbackBridgeTaskFactory()
    else
        m.recoveryTask = CreateObject("roSGNode", "PlaybackBridgeTask")
    end if
    tagTaskForCurrentUser(m.recoveryTask)
    m.recoveryTask.url = m.video.content.url
    m.recoveryTask.baseUrl = m.baseUrl
    m.recoveryTask.channelUuid = m.playingChannel.uuid
    m.recoveryTask.apiKey = m.apiKey
    if m.hlsSession <> invalid
        m.recoveryTask.baseUrl = m.hlsSession.baseUrl
        m.recoveryTask.apiKey = m.hlsSession.apiKey
    end if
    m.recoveryTask.observeField("ready", "onRecoveryReady")
    m.recoveryTask.observeField("result", "onRecoveryFinished")
    m.recoveryTask.control = "RUN"
    showNotice("Recovering this player's picture while retaining the shared source...")
end sub

sub onRecoveryReady(event as object)
    if not isCurrentTaskEvent(event, m.recoveryTask) then return
    if not event.getData() or not m.recoveryTask.ready or m.recoveryIssued then return
    ' The ownership/reader state or radio classification can change while
    ' the bridge is starting; do not restart a replaced or unowned reader.
    if userProfileUiClosed() or not requestGateRendererAllowed(m.video) or not pictureRecoveryAvailable() or m.recoveryContent = invalid or not m.recoveryContent.isSameNode(m.video.content)
        cancelPictureRecovery()
        return
    end if
    ' If this reader was the cold owner, a holder change must not turn its
    ' stale bridge callback into an ordinary (untracked) restart.
    if m.recoveryColdAttempt <> invalid
        if not coldPlaybackAuthorityCurrent(m.recoveryColdAttempt)
            cancelPictureRecovery()
            return
        end if
    end if
    replacement = m.video.content.clone(false)
    bindColdLiveReader(coldLiveReaderToken(), replacement)
    m.recoveryIssued = true
    m.recoveryPauseContent = replacement
    m.recoveryPausePending = m.recoveryPaused
    m.video.control = "stop"
    m.streamReady = false
    m.decoderSnapshot = {}
    m.video.content = replacement
    m.video.control = "play"
    print "[picture-recovery] local decoder restarted"
end sub

sub onRecoveryFinished(event as object)
    if not isCurrentTaskEvent(event, m.recoveryTask) then return
    result = event.getData()
    m.recoveryTask.unobserveField("ready")
    m.recoveryTask.unobserveField("result")
    m.recoveryTask = invalid
    m.recoveryContent = invalid
    m.recoveryColdAttempt = invalid
    if result.ok <> true then clearPictureRecoveryPause()
    if m.recoveryIssued
        print "[picture-recovery] source="; result.source; " clients="; result.beforeCount; "->"; result.afterCount
        message = "This player's decoder was restarted. No shared-source change was requested."
        if result.source = "same" then message = "This player's decoder restarted; the server reports the same upstream source."
        if result.source = "changed" then message = "Decoder restarted, but the server source changed. Refresh the source list."
        showNotice(message)
    else
        print "[picture-recovery] unavailable: "; result.message
        showNotice("Could not safely restart the decoder. " + result.message)
    end if
end sub

sub checkPlaybackAudio()
    if m.playingChannel = invalid or m.video.state <> "playing" then return
    if m.page = "setup" then return
    if m.activeAudioProfile <> ""
        if m.video.audioFormat <> "none" and m.video.audioFormat <> ""
            if m.devicePreferences.audioMode = "auto"
                known = false
                for each id in m.accountPreferences.aacChannels
                    if id = m.playingChannel.uuid then known = true
                end for
                if not known
                    m.accountPreferences.aacChannels.unshift(m.playingChannel.uuid)
                    m.accountPreferences.aacChannels = compactIds(m.accountPreferences.aacChannels, 100)
                    persistAccountPreferences()
                end if
            end if
        end if
        return
    end if
    if m.devicePreferences.audioMode = "aac"
        if m.aacProfile = invalid then return
    else if preferredAutoAudioProfile(m.aacProfile, m.ac3Profile) = invalid
        return
    end if
    if m.devicePreferences.audioMode <> "auto" and m.devicePreferences.audioMode <> "aac" then return
    if m.video.audioFormat = "none" or m.devicePreferences.audioMode = "aac"
        busy = m.playerOptions.active or m.browser.active or m.transport.active or m.pendingChannel <> invalid or m.heldZap <> ""
        if m.top.dialog <> invalid
            if not m.top.dialog.wasClosed then busy = true
        end if
        if busy
            m.audioCheck.control = "start"
            return
        end if
        wasMini = m.mini
        wasHidden = m.pictureCover.visible
        wasInfo = m.userInfoOpen
        channel = m.playingChannel
        startPlayback(channel, true, true, true, 0, coldLiveReaderToken())
        if wasMini then minimizePlayback()
        if wasHidden then hidePicture()
        if wasInfo then togglePlayerInfo()
    end if
end sub

sub refreshChannelLineup()
    if userProfileUiClosed() then return
    cancelAacWait()
    if m.refreshTask <> invalid then return
    showNotice("Refreshing authorized channels; current playback continues.")
    m.refreshTask = CreateObject("roSGNode", "DispatcharrTask")
    tagTaskForCurrentUser(m.refreshTask)
    m.refreshTask.cacheEpoch = m.global.cacheEpoch
    m.refreshTask.baseUrl = m.baseUrl
    m.refreshTask.apiKey = m.apiKey
    selected = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    if selected <> invalid
        m.refreshTask.authMode = selected.authMode
    end if
    profileReady = false
    if selected <> invalid then profileReady = configureUserProfileConnectionTask(m.refreshTask, selected, true)
    if not profileReady
        cancelNetworkTask(m.refreshTask)
        m.refreshTask = invalid
        showNotice("Saved profile authority changed. Reconnect before refreshing channels.")
        return
    end if
    m.refreshTask.observeField("result", "onLineupRefresh")
    m.refreshTask.control = "RUN"
end sub

sub onLineupRefresh(event as object)
    if not isCurrentTaskEvent(event, m.refreshTask) then return
    result = event.getData()
    m.refreshTask.unobserveField("result")
    m.refreshTask = invalid
    if handleManualProfileRefreshAuthority(result) then return
    if not result.ok
        showNotice("Channel refresh failed: " + result.message)
        return
    end if
    if result.accountId <> m.serverAccountId
        cancelRecordFlow()
        showNotice("Account changed. Reconnect to load the new account.")
        return
    end if
    applyVerifiedHeaderMode(textValue(result.authModeUsed))
    ' Do not detach an already submitted Task: its result must remain observable
    ' so a lineup refresh cannot allow a second submission before server review.
    if m.recordTask = invalid then cancelRecordFlow()
    cancelPlaybackFailure()
    selected = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    if selected = invalid then return
    history = {ok: true, changed: false}
    if not connectionHasProfileSelection(selected)
        history = lineupHistoryReconciliationPlan(m.accountPreferences, result.channels)
        if history.ok then m.accountPreferences = history.preferences
    end if
    removedPlaying = false
    if m.playingChannel <> invalid
        current = invalid
        for each channel in result.channels
            if channel.uuid = m.playingChannel.uuid then current = channel
        end for
        if current = invalid
            removedPlaying = true
            stopPlayback()
        else
            m.playingChannel = refreshedActiveLiveChannel(current)
            m.guide.playbackChannel = m.playingChannel
            m.banner.channel = m.playingChannel
            m.miniCaption.text = current.name
        end if
    end if
    reconcileArchiveBookmarks(result.channels, false)
    result.preferences = m.accountPreferences
    result.aeriosession = currentUserSessionId()
    m.guide.callFunc("applyRefreshedLineup", result)
    m.browser.callFunc("invalidateLogos")
    m.guide.recentIds = m.accountPreferences.recent
    ' A no-op refresh must not rewrite sparse raw device/other-profile roots.
    if history.changed then persistAccountPreferences()
    showNotice("Channel lineup refreshed.")
    if not history.ok then showNotice("Channel lineup refreshed. Conflicting saved history was retained.")
    if removedPlaying then showNotice("The playing channel is no longer in the authorized lineup; playback stopped.")
end sub

sub checkReminders()
    if m.accountIdentity = "" then return
    result = reminderTick(m.accountPreferences.reminders, uiNow())
    if FormatJson(result.items) <> FormatJson(m.accountPreferences.reminders)
        m.accountPreferences.reminders = result.items
        m.guide.reminderState = result.items
        persistAccountPreferences()
    end if
    message = ""
    for each reminder in result.alerts
        if message <> "" then message += " | "
        message += reminder.title + " at " + uiTime(reminder.startsAt)
    end for
    if message <> "" then showNotice("Reminder: " + message)
end sub

sub closeMessage(event as object)
    event.getRoSGNode().close = true
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if m.profileStartupSelectionContext <> invalid
        if press and key = "back"
            cancelStartupProfileTask()
            closeUserProfileLaunchPicker()
            m.top.exitRequested = true
        end if
        return true
    end if
    if m.profileSetupCredentialContext <> invalid
        if press and key = "back" then failConnection("Connection cancelled.")
        return true
    end if
    if m.childConnectionLoading = true
        if press and key = "back" then failConnection("Connection cancelled.")
        return true
    end if
    if m.profileSwitchContext <> invalid and (m.profileSwitchTask <> invalid or m.profileSyncWriteTask <> invalid)
        if press and key = "back" then rollbackUserProfileSwitch("Switch cancelled. The previous profile was retained.")
        return true
    end if
    if userProfileGateClosed()
        if press and key = "back" then m.top.exitRequested = true
        return true
    end if
    if key = "home" then return false
    if m.page = "archiveLoading" and key = "back" and press
        cancelArchiveLoad()
        releaseArchive()
        hideNotice()
        m.page = "guide"
        m.guide.callFunc("suppressGuideBackForHandoff")
        m.guide.active = true
        return true
    end if
    if key = m.heldZap and not press
        cancelHeldZap()
        m.channelTuneTimer.control = "stop"
        m.channelTuneTimer.control = "start"
        return true
    end if
    if press and m.heldZap <> ""
        if key = m.heldZap then return true
        cancelHeldZap()
        m.channelTuneTimer.control = "stop"
        m.pendingChannel = invalid
    end if
    ' A held wake key must not turn into a channel change after uncovering video.
    if m.pictureWakeKey <> "" and key = m.pictureWakeKey
        if not press then m.pictureWakeKey = ""
        return true
    end if
    if m.top.dialog <> invalid
        ' Some dialog types have no readable wasClosed value until closure.
        ' Let the dialog own input rather than applying not to Invalid.
        if m.top.dialog.wasClosed <> true
            if key = "back" and m.page = "guide" then m.guide.callFunc("onGuideDialogBack", press)
            return false
        end if
    end if
    if m.page = "phoneSetup" then return true
    if m.page = "welcome"
        if press and (key = "left" or key = "right" or key = "up" or key = "down")
            m.setupIndex = 1 - m.setupIndex
            drawWelcome()
            return true
        end if
        if press and (key = "OK" or key = "back")
            if key = "OK" and m.setupIndex = 1
                openPhoneSetup()
                return true
            end if
            m.page = "setup"
            m.setupIndex = 0
            drawSetup()
        end if
        return true
    end if
    if handleRadioKey(key, press) then return true
    if m.page = "player"
        if key = "back" and press and m.pendingAacTune <> invalid
            if m.vodDeepLinkTask <> invalid then cancelVodDeepLink()
            cancelAacWait()
            showNotice("Pending channel tune cancelled.")
            return true
        end if
    end if
    if handlePlayerOkKey(key, press) then return true
    if not press then return false
    if m.page = "player"
        if key = "options" then return false
        if m.pictureCover.visible
            if key = "play"
                togglePause()
            else if key = "playonly"
                setManualPlaybackPaused(false)
            else
                restorePicture()
                m.pictureWakeKey = key
            end if
            return true
        end if
        if m.playerOptions.active or m.browser.active then return false
        if m.transport.active
            ' A key reaching the Scene instead of active controls means focus
            ' was displaced. Repair it and dispatch to the intended owner.
            enterPlayerControls()
            return m.transport.callFunc("handlePlayerKey", key, press)
        end if
        if key = "back"
            if m.userInfoOpen
                hideBanner()
            else
                minimizePlayback(true)
                if m.page = "guide" then m.guide.callFunc("suppressGuideBackForHandoff")
            end if
            return true
        end if
        if key = "play"
            return handlePlayerMappedKey(key)
        else if key = "playonly"
            setManualPlaybackPaused(false)
            return true
        end if
        if key = "rewind"
            return handlePlayerMappedKey(key)
        end if
        if m.userInfoOpen
            if key = "down" or key = "up"
                enterPlayerControls()
            end if
            return true
        end if
        return handlePlayerMappedKey(key)
    end if
    if m.page <> "setup" then return false
    if m.setupWakeClock <> invalid
        if setupTransitionConsumesKey(m.setupWakeClock, key) then return true
        if m.setupWakeClock.totalMilliseconds() >= 450 then m.setupWakeClock = invalid
    end if
    if m.busy
        if key = "back"
            failConnection("Connection cancelled.")
        end if
        return true
    end if
    if key = "up"
        if m.setupIndex > 0 then m.setupIndex--
    else if key = "down"
        if m.setupIndex < m.setupRows.count() - 1 then m.setupIndex++
    else if key = "left" or key = "right"
        if m.setupIndex < m.setupRows.count() - 2 then return false
        if key = "left" then m.setupIndex = m.setupRows.count() - 2 else m.setupIndex = m.setupRows.count() - 1
    else if key = "OK"
        editSetupField()
        return true
    else
        return false
    end if
    drawSetup()
    return true
end function

sub cancelHeldZap()
    m.heldZap = ""
    m.heldZapTimer.control = "stop"
end sub

sub cancelSleepTimer()
    m.sleepDeadline = 0
    m.guide.sleepActive = false
    showNotice("Sleep timer cancelled.")
end sub

sub repeatHeldZap()
    if m.page <> "player" or m.userInfoOpen or m.playerOptions.active or m.browser.active
        cancelHeldZap()
        return
    end if
    if m.heldZap = "" then return
    if m.heldZapClock.totalMilliseconds() >= 10000
        cancelHeldZap()
        commitChannelSwitch()
        return
    end if
    m.heldZapTimer.duration = 0.15
    queueChannelSwitch(m.heldZapDirection)
end sub

sub applyClockFormat()
    mode = m.devicePreferences.clockFormat
    if mode = "system"
        mode = "24"
        if CreateObject("roDeviceInfo").getClockFormat() = "12h" then mode = "12"
    end if
    m.global.clockFormat = mode
    m.global.clockPreference = m.devicePreferences.clockFormat
end sub

sub applyDevicePreferences()
    m.global.appearance = m.devicePreferences
    m.global.audioGuide = m.devicePreferences.audioGuide = true
    if type(m.top) <> "roAssociativeArray"
        uiSetColor(m.top.findNode("miniBorder"), "0x1AC4D8FF")
        uiSetColor(m.top.findNode("miniCaption"), "0x1AC4D8FF")
        uiSetColor(m.top.findNode("noticeBackground"), "0x172D43F5")
        uiSetColor(m.top.findNode("noticeText"), "0xE8F3FAFF")
        uiSetFont(m.top.findNode("noticeText"), 24)
        uiSetFont(m.top.findNode("miniCaption"), 22)
        uiApplyAppearanceTree(m.top)
    end if
    m.global.networkTimeoutMs = m.devicePreferences.networkTimeoutSeconds * 1000
    if m.capabilityClock <> invalid then m.capabilityClock.duration = m.devicePreferences.refreshSeconds
    if m.guide <> invalid then m.guide.remotePreferences = m.devicePreferences
    if m.banner <> invalid then m.banner.preferences = m.devicePreferences
end sub

sub onDevicePreference(event as object)
    if not m.guide.isSameNode(event.getRoSGNode()) then return
    change = event.getData()
    if not userEventCurrent(change) then return
    if change.tmdbKey <> invalid
        written = true
        if change.tmdbKey = ""
            if m.registry.read("tmdbApiKey") <> "" then written = m.registry.delete("tmdbApiKey")
        else
            written = m.registry.write("tmdbApiKey", change.tmdbKey)
        end if
        flushed = m.registry.flush()
        if not written or not flushed then showNotice("Could not persist the optional TMDB key.")
    end if
    if change.clockFormat <> invalid
        m.devicePreferences.clockFormat = change.clockFormat
        applyClockFormat()
        m.guide.callFunc("refreshPresentation")
        persistPreferences()
    end if
end sub
