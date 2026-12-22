sub main()
    m.top = {closed: false, setFocus: sub(value as boolean)
        m.focused = value
    end sub}
    m.list = {jumpToItem: -1, setFocus: sub(value as boolean)
        m.focused = value
    end sub}
    m.railItems = settingsHubEntries("", {})
    m.railCells = []
    for each item in m.railItems
        m.railCells.push({fill: {translation: [98, 213 + m.railCells.count() * 78]}, icon: {}, label: {font: {size: 24}, localBoundingRect: function() as object
            return {width: len(m.text) * 14}
        end function}})
    end for
    m.railSelected = 0
    m.railIndex = 0
    m.focusRegion = "rail"
    m.page = "connection"
    m.renders = 0
    m.choice = {value: "old"}
    m.stack = [{page: "old"}]
    drawSettingsRail()
    if m.list.focusBitmapBlendColor <> "0x00000000" then stop
    handleSettingsRailKey("up", true)
    if m.railIndex <> 0 then stop
    handleSettingsRailKey("down", true)
    if m.railIndex <> 1 or m.page <> "live" then stop ' focus follows rail and updates pane
    if m.railSelected <> 1 or m.renders <> 1 then stop
    if m.railCells[1].icon.uri <> "pkg:/images/ui-icon-live.png" then stop
    handleSettingsRailKey("right", true)
    if m.page <> "live" or m.focusRegion <> "detail" or not m.list.focused then stop
    if m.list.focusBitmapBlendColor = "0x00000000" then stop
    if m.stack.count() <> 0 or m.choice <> invalid or m.list.jumpToItem <> 0 then stop
    if handleSettingsRailKey("down", true) then stop ' detail keeps its own input
    focusSettingsRail()
    if m.railIndex <> 1 or not m.top.focused or m.list.focused then stop
    handleSettingsRailKey("down", true)
    handleSettingsRailKey("OK", true)
    if m.page <> "player" or m.renders <> 2 then stop
    if m.railSelected <> 2 then stop
    focusSettingsRail()
    if handleSettingsRailKey("home", true) or handleSettingsRailKey("options", true) then stop
    handleSettingsRailKey("back", true)
    if not m.top.closed then stop
    before = m.page
    selectSettingsCategory(99)
    if m.page <> before then stop
    m.railItems = settingsHubEntries("", {userRole: "child"})
    drawSettingsRail()
    if m.railCells[4].icon.uri <> "pkg:/images/ui-icon-settings.png" then stop
    m.railItems = settingsHubEntries("", {userRole: "user"})
    m.railSelected = 0
    m.railIndex = 8
    refreshSettingsRailModel({userRole: "child"})
    if m.railItems.count() <> 6 or m.railItems[0].page <> "search" or m.railIndex <> 0 or m.railSelected <> 0 then stop
    m.railItems = settingsHubEntries("", {profilesBaseline: true, movies: "allowed", dvr: "manage"})
    while m.railCells.count() < 9
        m.railCells.push({fill: {translation: [98, 213 + m.railCells.count() * 78]}, icon: {}, label: {font: {size: 24}, localBoundingRect: function() as object
            return {width: len(m.text) * 14}
        end function}})
    end while
    drawSettingsRail()
    if m.railItems.count() <> 9 or m.railCells[8].fill.translation[1] + 70 >= 974 then stop
    if m.railItems[0].page <> "connection" then stop
    print "ALL TESTS PASSED"
end sub

sub renderSettings()
    m.renders++
end sub
