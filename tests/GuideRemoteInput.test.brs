sub main()
    bindings = [{key: "OK", slot: "okShort"}, {key: "left", slot: "leftShort"}, {key: "right", slot: "rightShort"}, {key: "rewind", slot: "rewind"}, {key: "fastforward", slot: "fastForward"}, {key: "replay", slot: "replay"}, {key: "play", slot: "playPause"}]
    for each binding in bindings
        for each action in remoteActionChoices("guide", binding.slot)
            setupGuide()
            m.top.remotePreferences.remoteMap = setRemoteAction(defaultRemoteMap(), "guide", binding.slot, action)
            check(handleGuideMappedKey(binding.key), "mapped key consumed")
            if binding.key = "left"
                check(m.observed = "" and m.selected = 10, "custom Left waits for short/long decision")
                check(handleGuideHeldKey("left", false), "short Left release handled")
            end if
            if action = "pageUp"
                check(m.selected = 4, "page up")
            else if action = "pageDown"
                check(m.selected = 16, "page down")
            else if action = "jumpToTop"
                check(m.selected = 0, "jump to top")
            else if action = "openGroups"
                check(m.navigator.active, "open groups")
            else if action = "resumePlayer"
                check(m.top.playerRequest = "expandPlayer", "resume same mini-player")
            else if action = "none"
                check(m.observed = "" and m.selected = 10 and m.top.playerRequest = "", "none has no action")
            else
                check(m.observed = action, binding.key + " executes " + action)
            end if
            check(m.draws = 1 and m.loads = 1, "mapped action refreshes once")
        end for
    end for
    ' Every short mapping must leave BOTH hold choices reachable, with no short
    ' action leaking on native repeats or the eventual release.
    for each shortAction in remoteActionChoices("guide", "leftShort")
        for each longAction in remoteActionChoices("guide", "leftLong")
            setupGuide()
            map = setRemoteAction(defaultRemoteMap(), "guide", "leftShort", shortAction)
            m.top.remotePreferences.remoteMap = setRemoteAction(map, "guide", "leftLong", longAction)
            handleGuideMappedKey("left")
            repeatGuideHold()
            check(m.navigator.active = (longAction = "openGroups"), "long Left executes independently of short map")
            check(handleGuideHeldKey("left", true), "native repeat suppressed after hold")
            check(handleGuideHeldKey("left", false), "release suppressed after hold")
            check(m.observed = "" and m.selected = 10, "hold never fires short action")
            check(m.holdTimer.control = "stop", "hold timer stops")
        end for
    end for
    setupGuide()
    m.settings.groupLayout = "modal"
    executeGuideRemoteAction("openGroups")
    check(m.observed = "groupsPicker" and not m.navigator.active, "modal groups opens visible picker, not hidden navigator")
    setupGuide()
    m.settings.groupLayout = "pills"
    executeGuideRemoteAction("openGroups")
    check(m.navigator.active, "pills groups opens navigator")
    setupGuide()
    m.selected = 1
    handleGuideMappedKey("rewind")
    check(m.selected = 0, "page up clamps")
    m.selected = 19
    handleGuideMappedKey("fastforward")
    check(m.selected = 19, "page down clamps")
    for each scale in [90, 100, 110, 120]
        setupGuide()
        geometry = guidePresentationGeometry("basic", false, scale)
        m.rowCount = geometry.rowCount
        m.selected = 1
        handleGuideMappedKey("fastforward")
        check(m.selected = 1 + geometry.rowCount, "page down follows scaled visible row count")
        handleGuideMappedKey("rewind")
        check(m.selected = 1, "page up follows scaled visible row count")
    end for
    m.top.miniActive = false
    handleGuideMappedKey("play")
    check(m.top.playerRequest = "" and m.observed = "programDetails", "Play opens program details when no mini-player exists")
    check(instr(1, guideRemoteHint(), "Play  Details") > 0, "direct details shortcut is visible in guide hints")
    for each key in ["back", "home", "options", "up", "down"]
        check(not handleGuideMappedKey(key), "fixed navigation is not remapped")
    end for
    setupGuide()
    handleGuideMappedKey("left")
    m.picker = {}
    repeatGuideHold()
    check(m.holdKey = "" and not m.navigator.active, "picker cancels delayed guide action")
    setupGuide()
    handleGuideMappedKey("fastforward")
    check(m.selected = 16 and m.holdKey = "fastforward", "FF pages once and begins held paging")
    m.holdClock = {totalMilliseconds: function() as integer
        return 1000
    end function}
    repeatGuideHold()
    check(m.selected = 19, "held FF continues paging to end")
    check(handleGuideHeldKey("fastforward", false) and m.holdKey = "", "release stops held FF")
    setupGuide()
    handleGuideMappedKey("rewind")
    check(m.selected = 4 and m.holdKey = "rewind", "REW pages once and begins held paging")
    m.holdClock = {totalMilliseconds: function() as integer
        return 1000
    end function}
    repeatGuideHold()
    check(m.selected = 0, "held REW continues paging to beginning")
    setupGuide()
    map = setRemoteAction(defaultRemoteMap(), "guide", "okShort", "programDetails")
    map = setRemoteAction(map, "guide", "leftLong", "none")
    m.top.remotePreferences.remoteMap = setRemoteAction(map, "guide", "playPause", "none")
    hint = guideRemoteHint()
    check(instr(1, hint, "OK  Details") > 0 and instr(1, hint, "Hold Left  None") > 0, "custom guide hints")
    check(instr(1, hint, "Play  None") > 0 and instr(1, hint, "Back  Stop playback") > 0, "mini Back advertises stop instead of duplicating Play")
    m.top.miniActive = false
    check(instr(1, guideRemoteHint(), "Back  Top") > 0 and instr(1, guideRemoteHint(), "Back  Top menu") = 0, "guide Back below the first channel advertises the jump to the top")
    m.selected = 0
    check(instr(1, guideRemoteHint(), "Back  Top menu") > 0, "guide Back on the first channel advertises top-level navigation")
    m.selected = 10
    for each action in remoteActionChoices("guide", "backShort")
        setupGuide()
        m.anchor = 18000
        m.top.remotePreferences.remoteMap = setRemoteAction(defaultRemoteMap(), "guide", "backShort", action)
        executeGuideBack()
        if action = "backLadder"
            check(m.top.playerRequest = "stopPlayer", "default Back stops only an active mini-player")
        else if action = "resumePlayer"
            check(m.top.playerRequest = "expandPlayer", "Back expands without tuning")
        else if action = "pageUp"
            check(m.selected = 4, "Back pages up")
        else if action = "pageDown"
            check(m.selected = 16, "Back pages down")
        else if action = "jumpToTop"
            check(m.selected = 0, "Back jumps to top")
        else if action = "openGroupSidebar"
            check(m.navigator.active, "Back opens group navigation")
        else if action = "timelineBack"
            check(m.jumpEpoch = 9000, "Back jumps 2.5 hours earlier")
        else if action = "timelineForward"
            check(m.jumpEpoch = 27000, "Back jumps 2.5 hours later")
        else if action = "none"
            check(m.selected = 10 and m.observed = "" and m.top.playerRequest = "", "Back is unassigned")
        else
            check(m.observed = action, "Back executes " + action)
        end if
    end for
    setupGuide()
    m.top.miniActive = false
    executeGuideBack()
    check(m.selected = 0 and m.observed = "", "default Back below the first channel jumps to the first channel")
    executeGuideBack()
    check(m.observed = "topMenu", "default Back on the first channel focuses top navigation")
    m.filtered = []
    m.observed = ""
    m.top.remotePreferences.remoteMap = setRemoteAction(defaultRemoteMap(), "guide", "backShort", "play")
    executeGuideBack()
    check(m.observed = "" and instr(1, guideRemoteHint(), "Back  ") = 0, "empty grid does not advertise or dispatch a tune")
    setupGuide()
    m.ready = true
    m.settings.showSubtitles = true
    m.currentCell = {program: {title: "College Football", subtitle: "Ole Miss at Florida"}}
    m.global = {audioGuide: true}
    m.audioGuide = {spoken: "", say: sub(text as string, interrupt as boolean, queued as boolean)
        m.spoken = text
    end sub}
    announceGuidePosition()
    check(instr(1, m.audioGuide.spoken, "Ole Miss at Florida") > 0, "screen reader announces matchup")
    m.settings.showSubtitles = false
    announceGuidePosition()
    check(instr(1, m.audioGuide.spoken, "Ole Miss at Florida") = 0, "hidden subtitle not announced")
    print "ALL TESTS PASSED"
end sub

function selectedCell() as dynamic
    return m.currentCell
end function

sub setupGuide()
    m.top = {active: true, miniActive: true, playerRequest: "", remotePreferences: {remoteMap: defaultRemoteMap()}}
    m.navigator = {active: false}
    m.primaryNavigation = {active: false}
    m.settings = {groupLayout: "sidebar"}
    m.groups = [{name: "All channels"}]
    m.searchView = {active: false}
    m.details = {active: false}
    m.picker = invalid
    m.holdKey = ""
    m.guideLeftReleasePending = false
    m.holdTimer = {control: "stop"}
    m.saveDelay = {control: "stop"}
    m.loadDelay = {control: "stop"}
    m.filtered = []
    for i = 0 to 19
        m.filtered.push({uuid: i.toStr(), name: "Channel " + i.toStr(), number: i.toStr()})
    end for
    m.selected = 10
    m.rowCount = 6
    m.observed = ""
    m.draws = 0
    m.loads = 0
end sub

sub drawGuide()
    m.draws++
end sub

sub scheduleLoad()
    m.loads++
end sub

sub jumpTo(epoch as integer)
    m.jumpEpoch = epoch
    m.observed = "jumpToNow"
end sub

sub focusPrimaryNavigation()
    m.observed = "topMenu"
end sub

sub watchLive()
    m.observed = "play"
end sub

sub moveGuideTime(key as string)
    m.observed = "navigate"
end sub

sub openOptions()
    m.observed = "openOptions"
end sub

sub openPicker(title as string, items as object, kind as string)
    check(title = "Channel groups" and items.count() = 1 and kind = "groups", "group picker contract")
    m.observed = "groupsPicker"
end sub

sub showDetails()
    m.observed = "programDetails"
end sub

sub openProgramSearchPicker()
    m.observed = "openSearch"
end sub

sub openDatePicker()
    m.observed = "jumpToDay"
end sub

sub activateGuideSelection()
    m.observed = "activateSelection"
end sub

sub check(value as boolean, label as string)
    if not value then print "FAIL: " + label : stop
end sub
