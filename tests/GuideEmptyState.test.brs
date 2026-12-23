sub main()
    m.subtitle = {text: "S2E7 old episode", visible: true}
    m.description = {translation: [96, 233], height: 29, wrap: false, maxLines: 1}
    clearGuideProgramSummary()
    if m.subtitle.visible or m.subtitle.text <> "" then stop
    if m.description.translation[1] <> 205 or m.description.height <> 57 or not m.description.wrap or m.description.maxLines <> 2 then stop
    testGuideCellScaleRedraw()
    print "ALL TESTS PASSED"
end sub

sub testGuideCellScaleRedraw()
    m.global = {appearance: {textSize: 120, subtextSize: 120}, clockFormat: "12"}
    m.settings = normalizeGuideSettings({guideDensity: "preview", showSubtitles: true})
    m.top = {active: false}
    m.ready = true
    m.details = {active: false}
    m.primaryNavigation = {active: false}
    m.navigator = {active: false}
    m.searchView = {active: false}
    m.initialProgramReported = true
    m.viewStart = 43200
    m.span = 7200
    m.anchor = m.viewStart
    m.failures = {}
    m.cache = {entries: {}}
    m.reminders = []
    label = {font: {size: 20}, localBoundingRect: function() as object
        return {width: len(m.text) * m.font.size * 0.6}
    end function}
    badge = {root: {}, surface: {}, label: {font: {size: 16}}}
    tile = {root: {}, border: {}, fill: {}, now: {}, title: {font: {size: 25}}, subtitle: {font: {size: 21}}, time: label, badges: [badge], corners: []}
    row = {uuid: "fixture", tiles: [tile]}
    program = {id: "1", startsAt: 43200, endsAt: 86400, title: "Test airing", subtitle: "Episode subtitle", is_live: true}
    cell = {startsAt: 43200, endsAt: 43200 + 1320, program: program}
    geometry = currentGuideGeometry()
    renderCells(row, [cell], true, geometry, 1.0)
    if tile.time.visible or not badge.root.visible or instr(1, tile.time.text, "M - ") = 0 then stop
    cell.endsAt = 43200 + 4200
    renderCells(row, [cell], true, geometry, 1.0)
    if not tile.time.visible or tile.title.font.size <> 27 or tile.time.font.size <> 20 then stop
    if tile.subtitle.font.size <> 24 or badge.label.font.size <> 17 then stop
    if tile.root.translation[0] <> 240 or tile.root.clippingRect[3] <> 111 then stop
    program.subtitle = ""
    renderCells(row, [cell], true, geometry, 1.0)
    if tile.subtitle.visible or tile.title.font.size <> 30 or tile.time.font.size <> 22 then stop
    program.subtitle = "Episode subtitle"
    applyHubGuideSetting("guideDisplayScale", 120)
    geometry = currentGuideGeometry()
    cell.endsAt = 43200 + 1320
    renderCells(row, [cell], true, geometry, 1.2)
    if tile.time.visible or not badge.root.visible then stop
    cell.endsAt = 43200 + 4200
    renderCells(row, [cell], true, geometry, 1.2)
    if tile.root.translation[0] <> 240 or tile.root.clippingRect[3] <> 133 then stop
    if not tile.time.visible or tile.title.font.size <= 27 or tile.time.font.size <= 20 then stop
    if tile.time.translation[0] <= badge.root.translation[0] + badge.surface.width then stop
    if tile.time.translation[0] + tile.time.width > tile.root.clippingRect[2] then stop
    measured = tile.timeMeasuredWidth
    ' Keep the subtitle lane and font, but reduce room after the badge.
    cell.endsAt = 43200 + 1740
    renderCells(row, [cell], true, geometry, 1.2)
    if tile.time.visible or tile.timeMeasuredWidth <> measured or not badge.root.visible then stop
    cell.endsAt = 43200 + 4200
    applyHubGuideSetting("guideDisplayScale", 100)
    renderCells(row, [cell], true, currentGuideGeometry(), 1.0)
    if tile.title.font.size <> 27 or tile.time.font.size <> 20 or tile.root.clippingRect[3] <> 111 then stop
    testGuideNowLine(row, tile)
end sub

' The now line is the cell's own node: only the cell that holds now shows it, at now's offset, and
' it is created after the fill and before the title so text is drawn over it.
sub testGuideNowLine(row as object, tile as object)
    if tile.now.visible then stop
    geometry = currentGuideGeometry()
    m.viewStart = uiNow() - 600
    m.anchor = m.viewStart
    airing = {startsAt: m.viewStart, endsAt: m.viewStart + 3600, program: invalid}
    renderCells(row, [airing], false, geometry, 1.0)
    if tile.now.visible then stop ' now is outside the visible window until drawGuide says otherwise
    m.nowInView = true
    renderCells(row, [airing], false, geometry, 1.0)
    if not tile.now.visible or tile.now.translation[0] < 99 or tile.now.translation[0] > 101 then stop
    if tile.now.height <> tile.root.clippingRect[3] then stop
    later = {startsAt: m.viewStart + 3600, endsAt: m.viewStart + 7200, program: invalid}
    renderCells(row, [later], false, geometry, 1.0)
    if tile.now.visible then stop
    fresh = {uuid: "fixture", root: fakeGuideGroup(), tiles: []}
    renderCells(fresh, [airing], false, geometry, 1.0)
    made = fresh.tiles[0]
    if made.now.order <= made.fill.order then stop
    if made.now.order >= made.title.order or made.now.order >= made.time.order then stop
    if not made.now.visible then stop
end sub

function fakeGuideGroup() as object
    return {made: 0, createChild: function(kind as string) as object
        m.made++
        if kind = "Group"
            node = fakeGuideGroup()
        else
            node = {font: {size: 20}, localBoundingRect: function() as object
                return {width: 10}
            end function}
        end if
        node.order = m.made
        return node
    end function}
end function
