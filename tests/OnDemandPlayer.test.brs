sub main()
    checkColdVodPlayer()
    checkColdVodFailureFocus()
    checkSkipUnloadablePart()
    m.session = mediaSession("account", "session", "vod", "item", 1000)
    mediaObserve(m.session, "playing", 5, 100, invalid)
    m.top = {request: {apiKey: "private"}, setFocus: sub(value)
    end sub}
    m.video = {state: "buffering", position: 60, duration: 100, visible: true, errorCode: -1, errorStr: "HTTP 500 https://host/private", setFocus: sub(value)
    end sub}
    m.elapsed = {totalSeconds: function()
        return 2
    end function, mark: sub()
    end sub}
    m.message = {text: ""}
    m.clock = {control: "start"}
    m.opening = false
    m.finished = false
    m.closing = false
    reportProgress()
    if m.top.progress.position <> 5 then stop
    m.video.state = "error"
    onMediaState()
    if not m.mediaFailed or instr(1, m.message.text, "private") > 0 then stop
    m.video.state = "finished"
    onMediaState()
    if m.session = invalid or m.finished then stop
    m.session = mediaSession("account", "restart-session", "catchup", "program", 1000)
    m.top.request.restart = true
    m.mediaFailed = false
    m.video.state = "finished"
    onMediaState()
    if m.session = invalid or not m.finished then stop
    if m.clock.control <> "stop" or m.video.visible then stop
    if instr(1, m.message.text, "end of the available archive window") = 0 then stop
    m.video.state = "error"
    m.video.errorStr = "HTTP 503"
    onMediaState()
    if instr(1, m.message.text, "Archive not yet available") = 0 then stop
    m.video.errorStr = "HTTP 403"
    onMediaState()
    if instr(1, m.message.text, "Archive not yet available") > 0 then stop
    m.top.request = {account: "account", title: "Example", program: {id: "p", startsAt: 1000, endsAt: 1600}, offset: 0}
    m.top.skipIntervals = {archiveSkipBackSeconds: 60, archiveSkipForwardSeconds: 60, recordingSkipBackSeconds: 30, recordingSkipForwardSeconds: 30}
    m.top.archiveSeek = invalid
    m.video.state = "playing"
    m.video.position = 70
    m.video.visible = true
    m.session.position = 70
    m.scrub = invalid
    m.scrubTimer = {}
    m.archiveTrack = {}
    m.archiveFill = {}
    m.archivePreview = {}
    handleArchiveKey("fastforward", true)
    if m.top.archiveSeek <> invalid or m.scrub.target <> 120 then stop
    handleArchiveKey("fastforward", false)
    if m.top.archiveSeek <> 120 or m.scrub <> invalid then stop
    m.top.archiveSeek = invalid
    handleArchiveKey("rewind", true)
    repeatArchiveScrub()
    handleArchiveKey("rewind", false)
    if m.top.archiveSeek <> invalid or m.scrub.target <> 0 then stop
    handleArchiveKey("back", true)
    if m.scrub <> invalid or m.top.archiveSeek <> invalid or m.video.state <> "playing" then stop
    handleArchiveKey("fastforward", true)
    repeatArchiveScrub()
    repeatArchiveScrub()
    handleArchiveKey("fastforward", false)
    if m.top.archiveSeek <> invalid or m.scrub.target <> 240 then stop
    handleArchiveKey("OK", true)
    if m.top.archiveSeek <> 240 or m.scrub <> invalid then stop
    m.top.archiveSeek = invalid
    handleArchiveKey("fastforward", true)
    m.session.identity = "replacement"
    handleArchiveKey("fastforward", false)
    if m.top.archiveSeek <> invalid then stop
    ' e3e.30: back and forward use their own intervals. Provider archive offsets
    ' are whole minutes, so a short forward skip still moves one minute ahead.
    m.session.identity = "restart-session"
    m.top.skipIntervals = {archiveSkipBackSeconds: 120, archiveSkipForwardSeconds: 10}
    m.video.position = 70
    handleArchiveKey("fastforward", true)
    handleArchiveKey("fastforward", false)
    if m.top.archiveSeek <> 120 then stop
    m.top.archiveSeek = invalid
    m.video.position = 130
    handleArchiveKey("rewind", true)
    handleArchiveKey("rewind", false)
    if m.top.archiveSeek <> 0 then stop
    m.top.archiveSeek = invalid
    if archiveSkipSeconds("rewind") <> 120 or archiveSkipSeconds("fastforward") <> 10 then stop
    m.top.skipIntervals = {archiveSkipBackSeconds: 45}
    if archiveSkipSeconds("rewind") <> 60 or archiveSkipSeconds("fastforward") <> 60 then stop ' invalid or missing uses the default
    if recordingSkipSeconds("rewind") <> 30 or recordingSkipSeconds("fastforward") <> 30 then stop
    m.session = mediaSession("account", "recording-session", "recording", "recording-id", 1000)
    m.top.request = {account: "account", apiKey: "private", title: "Test recording", mode: "recording"}
    m.video = {state: "playing", position: 0, duration: 120, visible: true, seek: 0}
    m.startPaused = false
    m.pendingResume = 80
    onMediaState()
    if m.video.seek <> 80 or m.pendingResume <> 0 then stop
    m.video.position = 81
    reportProgress()
    if m.resumeTarget <> 0 then stop
    m.top.request.growing = true
    m.video.position = 60
    m.video.seek = 0
    m.recordingPanel = {visible: false}
    m.recordingTrack = {visible: false}
    m.recordingFill = {visible: false, width: 0}
    m.recordingPreview = {visible: false, translation: []}
    m.recordingMessage = {text: ""}
    m.recordingControls = {visible: false, active: false, paused: false, setFocus: sub(value as boolean)
    end sub}
    m.recordingTimer = {control: "stop"}
    m.top.skipIntervals = {recordingSkipBackSeconds: 15, recordingSkipForwardSeconds: 60}
    if not handleArchiveKey("rewind", true) or m.scrub.target <> 45 then stop
    handleArchiveKey("rewind", false)
    if m.video.seek <> 45 then stop
    m.video.position = 45
    m.video.seek = 0
    handleArchiveKey("fastforward", true)
    if m.scrub.target <> 105 then stop
    handleArchiveKey("back", true)
    m.top.skipIntervals = {}
    m.video.position = 60
    m.video.seek = 0
    if not handleArchiveKey("rewind", true) or m.scrub.target <> 30 then stop
    if m.video.seek <> 0 or m.session = invalid then stop ' preview never seeks
    handleArchiveKey("rewind", false)
    if m.video.seek <> 30 or m.scrub <> invalid or m.session = invalid then stop
    m.video.position = 120
    if not handleArchiveKey("fastforward", true) then stop
    handleArchiveKey("fastforward", false)
    if m.video.seek <> 30 then stop ' cannot seek beyond the growing edge
    m.video.position = 60
    if not handleArchiveKey("OK", true) or not m.recordingControls.active then stop
    if m.video.state <> "playing" then stop ' opening controls does not retune or pause
    m.recordingControls.active = false
    m.video.position = 60
    handleArchiveKey("rewind", true)
    repeatArchiveScrub()
    handleArchiveKey("rewind", false)
    if m.scrub = invalid or m.scrub.target <> 0 then stop
    handleArchiveKey("back", true)
    if m.scrub <> invalid or m.video.seek <> 30 or m.session = invalid then stop
    m.video.position = 60
    handleArchiveKey("fastforward", true)
    repeatArchiveScrub()
    handleArchiveKey("fastforward", false)
    if m.scrub = invalid or m.scrub.target <> 114 then stop
    handleArchiveKey("OK", true)
    if m.video.seek <> 114 or m.scrub <> invalid then stop
    onRecordingControlAction({getData: function() as string
        return "play"
    end function})
    if m.video.control <> "pause" or m.session = invalid then stop
    m.video.state = "buffering"
    onRecordingControlAction({getData: function() as string
        return "fastforward"
    end function})
    if m.video.seek <> 114 then stop ' buffering cannot accept another seek
    m.top.request.growing = false
    if handleArchiveKey("rewind", true) then stop ' completed recording retains native path
    checkPlaybackSpeed()
    print "ALL TESTS PASSED"
end sub

' 0451: Up/Down opens Player options with Playback speed for movies, episodes
' and completed recordings. OS 16 applies speed only via pause -> set -> resume.
sub checkPlaybackSpeed()
    labels = []
    for each speed in playbackSpeedChoices()
        labels.push(playbackSpeedText(speed))
    end for
    if labels.join(",") <> "0.75x,1x,1.25x,1.5x,2x" then stop
    m.video = {state: "playing", playbackSpeed: 1.0, control: "", visible: true, fields: {playbackSpeed: true}, hasField: function(name as string) as boolean
        return m.fields.doesExist(name)
    end function, setFocus: sub(value as boolean)
    end sub}
    m.top.request = {account: "account", mode: "recording", growing: false}
    m.session = mediaSession("account", "recording-session", "recording", "recording-id", 1000)
    if not playbackSpeedAllowed() then stop ' completed recording
    m.top.request.growing = true
    if playbackSpeedAllowed() then stop ' in-progress recordings keep app skip controls
    m.session = mediaSession("account", "catchup-session", "catchup", "program", 1000)
    if playbackSpeedAllowed() then stop ' provider archive is not offered speed
    m.session = mediaSession("account", "vod-session", "vod", "movie", 1000)
    m.top.request = {account: "account", mode: "vod"}
    if not playbackSpeedAllowed() then stop
    if playerOptionsButtons()[0] <> "Playback speed: 1x" then stop
    if not handleArchiveKey("down", true) or not handleArchiveKey("up", true) then stop
    if handleArchiveKey("down", false) then stop ' release stays native
    selectPlaybackSpeed(3)
    if m.video.playbackSpeed <> 1.5 or m.video.control <> "resume" or m.playbackSpeed <> 1.5 then stop
    if playerOptionsButtons()[0] <> "Playback speed: 1.5x" then stop
    m.video.state = "paused"
    m.video.control = ""
    selectPlaybackSpeed(0)
    if m.video.playbackSpeed <> 0.75 or m.video.control <> "" then stop ' stays paused until the viewer resumes
    selectPlaybackSpeed(9)
    if m.video.playbackSpeed <> 0.75 then stop ' out-of-range choice ignored
    resetPlaybackSpeed()
    if m.video.playbackSpeed <> 1.0 or m.playbackSpeed <> 1.0 then stop ' new media starts at 1x
    m.video.fields = {}
    if playbackSpeedAllowed() then stop ' firmware without playbackSpeed hides the option
    if handleArchiveKey("down", true) then stop
    resetPlaybackSpeed() ' safe without the field
end sub

' A movie frozen on a part that will not load jumps ahead by itself and says so.
sub checkSkipUnloadablePart()
    m.session = mediaSession("account", "session", "vod", "item", 1000)
    mediaObserve(m.session, "playing", 600, 3600, invalid)
    m.top = {request: {apiKey: "private"}}
    m.video = {state: "buffering", position: 600, duration: 3600, visible: true, bufferingStatus: {percentage: 20}}
    m.elapsed = {waited: 5, totalSeconds: function() as integer
        return m.waited
    end function, mark: sub()
        m.waited = 0
    end sub}
    m.message = {text: ""}
    m.clock = {control: "start"}
    m.finished = false
    m.closing = false
    m.mediaFailed = false
    m.pendingResume = 0
    reportProgress()
    if m.video.seek <> invalid then stop
    m.elapsed.waited = 20
    reportProgress()
    if m.video.seek <> 610 then stop
    if m.session.position <> 600 then stop ' the jump is not saved until it plays
    m.elapsed.waited = 50
    m.video.bufferingStatus.percentage = 60
    reportProgress()
    if m.mediaFailed then stop
    m.video.state = "playing"
    m.video.position = 610
    reportProgress()
    if instr(1, m.message.text, "Skipped a part") = 0 or m.session.position <> 610 then stop
    m.skipNoticeUntil = 1
    reportProgress()
    if m.message.text <> "" then stop
    m.skipNoticeUntil = invalid
    m.session = invalid
end sub

sub checkColdVodPlayer()
    m.global = {activeusersession: "holder"}
    m.top = {visible: true, request: userViewEvent({coldToken: "cold-token", identity: "identity", mode: "vod"}, "holder")}
    m.userSessionId = "holder"
    m.session = mediaSession("account", "identity", "vod", "movie", 1000)
    content = {serial: 1, isSameNode: function(other as dynamic) as boolean
        return other <> invalid and m.serial = other.serial
    end function}
    m.video = {state: "playing", position: 0, duration: 600, visible: true, content: content, focused: true, hasFocus: function() as boolean
        return m.focused
    end function}
    m.opening = false
    m.startPaused = false
    m.message = {}
    m.coldVodContent = content
    m.pendingResume = 0
    m.coldVodResumeTarget = 0
    if checkColdVodPlayback("cold-token", "identity", false) <> "" then stop
    m.video.position = 1
    if checkColdVodPlayback("cold-token", "identity", false) <> "ready" then stop
    m.pendingResume = 85
    m.coldVodPosition = invalid
    if checkColdVodPlayback("old", "identity", true) <> "" then stop
    if checkColdVodPlayback("cold-token", "identity", false) <> "" then stop
    onMediaState()
    if m.video.seek <> 85 or m.coldVodResumeTarget <> 85 then stop
    m.video.position = 1
    if checkColdVodPlayback("cold-token", "identity", false) <> "" then stop
    m.video.position = 85
    if checkColdVodPlayback("cold-token", "identity", false) <> "" then stop
    m.video.position = 86
    m.video.focused = false
    if checkColdVodPlayback("cold-token", "identity", false) <> "" then stop
    m.video.focused = true
    if checkColdVodPlayback("cold-token", "identity", false) <> "" then stop
    m.video.position = 87
    if checkColdVodPlayback("cold-token", "identity", false) <> "ready" then stop
    m.video.state = "buffering"
    m.clock = {control: "start"}
    m.elapsed = {totalSeconds: function() as integer
        return 0
    end function}
    if checkColdVodPlayback("other-token", "identity", true) <> "" or m.session = invalid then stop
    m.video.content = {serial: 2}
    if checkColdVodPlayback("cold-token", "identity", true) <> "replaced" or m.video.content.serial <> 2 then stop
    m.video.content = content
    m.global.profilegateclosed = true
    if checkColdVodPlayback("cold-token", "identity", true) <> "" or m.session = invalid then stop
    m.global.profilegateclosed = false
    checkColdVodPlayback("cold-token", "identity", true)
    if m.top.closedContext.coldResult <> "timeout" or m.top.closedContext.identity <> "identity" or m.top.visible then stop
    ' A cold request whose session never started must still settle at its deadline.
    m.top.closedContext = invalid
    m.top.visible = true
    m.top.request = userViewEvent({coldToken: "cold-token", identity: "identity", mode: "vod"}, "holder")
    m.video.content = content
    m.coldVodContent = content
    if checkColdVodPlayback("cold-token", "identity", false) <> "" or m.top.closedContext <> invalid then stop
    checkColdVodPlayback("cold-token", "identity", true)
    if m.top.closedContext = invalid then stop
    if m.top.closedContext.coldResult <> "timeout" or m.top.closedContext.identity <> "identity" or m.top.visible then stop
    m.session = invalid
    m.video.hasField = function(field as string) as boolean
        return true
    end function
    m.global.requestGateRequired = true
    m.top.request = userViewEvent({coldToken: "cold-token", identity: "identity", mode: "vod"}, "holder")
    m.top.request.url = "https://example.test/movie"
    m.top.request.apiKey = ""
    m.clock = {}
    openMedia()
    if m.top.closedContext.identity <> "identity" or m.top.closedContext.coldResult <> "denied" or m.top.visible then stop
    m.global = invalid
    m.session = invalid
    m.coldVodContent = invalid
end sub

' Native Roku 16 keeps focus on a focused Video child when only its parent
' Group requests focus. Model that so failure must explicitly hand off focus.
function coldFocusNode(name as string, focus as object) as object
    return {name: name, focus: focus, visible: true, setFocus: sub(value as boolean)
        if value
            if m.name = "video" or m.focus.owner <> "video" then m.focus.owner = m.name
        else if m.focus.owner = m.name
            m.focus.owner = ""
        end if
    end sub, hasFocus: function() as boolean
        return m.focus.owner = m.name
    end function}
end function

sub checkColdVodFailureFocus()
    for each failure in ["native", "startup"]
        focus = {owner: "video"}
        m.global = {activeusersession: "holder"}
        m.userSessionId = "holder"
        m.top = coldFocusNode("top", focus)
        m.top.request = userViewEvent({coldToken: "cold-token", identity: "identity", mode: "vod", apiKey: "private"}, "holder")
        m.session = mediaSession("account", "identity", "vod", "movie", 1000)
        content = {serial: 1, isSameNode: function(other as dynamic) as boolean
            return other <> invalid and m.serial = other.serial
        end function}
        m.video = coldFocusNode("video", focus)
        m.video.content = content
        m.video.state = "buffering"
        m.video.position = 0
        m.video.duration = 600
        m.video.errorCode = -5
        m.video.errorStr = "Image width too high"
        m.coldVodContent = content
        m.coldVodResumeTarget = 0
        m.pendingResume = 0
        m.opening = false
        m.startPaused = false
        m.mediaFailed = false
        m.message = {text: ""}
        m.clock = {control: "start"}
        if failure = "native"
            m.video.state = "error"
            onMediaState()
            if instr(1, m.message.text, "Retrying won't help") = 0 or instr(1, m.message.text, "Choose source version") = 0 then stop
            if instr(1, m.message.text, "OK Retry") > 0 then stop ' a known format refusal does not advertise retry
        else
            m.elapsed = {totalSeconds: function() as integer
                return 45
            end function}
            reportProgress()
        end if
        if not m.mediaFailed or m.video.visible then stop
        if focus.owner <> "top" then stop ' failure text owns the remote, not the hidden Video
        if checkColdVodPlayback("cold-token", "identity", false) <> "failed" then stop
    end for
    m.global = invalid
    m.session = invalid
    m.coldVodContent = invalid
end sub
