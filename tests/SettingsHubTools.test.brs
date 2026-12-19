' Search Settings and Recommended Settings in the Settings hub, driven with
' plain-object stand-ins for the SceneGraph nodes.
sub main()
    device = normalizeDevicePreferences(invalid)
    device.audioMode = "aac"
    model = {account: "example-account", version: "1.0.0", device: device, guide: {}, movies: "allowed", series: "allowed", dvr: "manage", catchup: "allowed"}
    m.top = {active: true, closed: false, model: model, setFocus: sub(value as boolean)
        m.focused = value
    end sub}
    m.list = {itemFocused: 0, jumpToItem: -1, setFocus: sub(value as boolean)
        m.focused = value
    end sub}
    m.heading = {text: ""}
    m.note = {text: ""}
    m.reason = {text: "", visible: false}
    m.railCells = []
    m.railItems = settingsRailEntries(model)
    m.railIndex = 1
    m.railSelected = 1
    m.focusRegion = "rail"
    m.page = "connection"
    m.stack = []
    m.choice = invalid
    resetSettingsTools()

    ' Search: results list title and page; selecting opens the owning page.
    m.searchQuery = "while watching"
    m.page = "search"
    m.railSelected = 0
    renderSettings()
    check(m.heading.text = "Search Settings" and m.items[0].action = "searchOpen", "search page leads with the search row")
    check(m.items.count() >= 2 and m.items[1].action = "searchResult", "search page lists results")
    m.searchQuery = "timeout"
    renderSettings()
    check(instr(1, m.items[1].title, "Network request timeout") = 1 and instr(1, m.items[1].title, "General") > 0, "result shows the title and page name")
    m.focusRegion = "detail"
    selectSetting(1)
    check(m.page = "general" and m.railItems[m.railSelected].page = "general" and m.focusRegion = "detail", "selecting a result opens its page")
    check(m.items[m.list.jumpToItem].key = "networkTimeoutSeconds", "the matching row is focused")
    goBackSettings()
    check(m.page = "search" and m.railSelected = 0 and m.list.jumpToItem = 1, "Back returns to the results")
    m.searchQuery = "play/pause"
    renderSettings()
    selectSetting(1)
    check(m.page = "remotePlayer" and m.railItems[m.railSelected].page = "remote" and m.stack.count() = 2, "sub-page results open under their category")
    check(m.items[m.list.jumpToItem].slot = "playPause", "the remote slot row is focused")
    goBackSettings()
    check(m.page = "remote" and m.items[m.list.jumpToItem].page = "remotePlayer", "Back walks up to the category")
    goBackSettings()
    check(m.page = "search", "then back to the results")
    m.searchQuery = "zzzz"
    renderSettings()
    check(m.items.count() = 2 and m.items[1].action = invalid, "no-match state is informational")

    ' Recommended Settings.
    m.deviceProfile = {connectionType: "wifi", wifiSignal: "weak", surroundPassthrough: true, systemAudioGuide: invalid, systemClockFormat: invalid}
    m.page = "recommended"
    m.stack = []
    renderSettings()
    check(m.heading.text = "Recommended Settings  —  Tuned for this TV" and m.note.text = "Suggestions for settings that stay on this TV. Nothing changes until you apply.", "recommended page intro")
    check(m.items.count() = 4 and m.items[3].title = "Apply Selected", "three recommendations and Apply Selected")
    check(left(m.items[0].title, 4) = "[x] " and instr(1, m.items[0].title, "Always AAC") > 0 and instr(1, m.items[0].title, "Automatic") > 0, "rows are checked and show current and recommended")
    check(m.reason.visible, "reason area is shown on the recommended page")
    m.list.itemFocused = 0
    updateRecommendationReason(0)
    check(instr(1, m.reason.text, "receiver or soundbar") > 0, "focused row shows its reason")
    selectSetting(1)
    check(left(m.items[1].title, 4) = "[  ]" and m.recommendUnchecked.doesExist("networkTimeoutSeconds"), "OK toggles a recommendation off")
    selectSetting(3)
    changes = m.top.selection.changes
    check(m.top.selection.action = "applyRecommendations" and changes.count() = 2 and changes[0].key = "audioMode" and changes[1].key = "liveStartupRetries", "Apply sends only checked recommendations")
    recommendationsApplied(2)
    check(m.reason.text = "Applied 2 recommended settings." or instr(1, m.reason.text, "Applied 2") = 1, "confirmation after applying")
    m.top.model.device.audioMode = "auto"
    m.top.model.device.liveStartupRetries = 2
    m.top.model.device.networkTimeoutSeconds = 30
    renderSettings()
    check(m.items.count() = 1 and m.items[0].title = "This TV already uses the recommended settings.", "empty state")
    selectSetting(0)
    selectSetting(1)
    print "ALL TESTS PASSED"
end sub

sub check(passed as boolean, message as string)
    if not passed then print "FAIL: "; message : stop
end sub
