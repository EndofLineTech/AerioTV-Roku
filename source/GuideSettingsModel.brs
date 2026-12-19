function normalizeGuideSettings(raw as dynamic) as object
    p = {}
    if type(raw) = "roAssociativeArray"
        ' ParseJson uses case-sensitive maps on device. Normalize schema keys
        ' into a fresh case-insensitive map; preserve nested ID/value data.
        for each key in raw
            p[lcase(key)] = copyGuideValue(raw[key])
        end for
        ' Recover a previous dynamic camel-case selection over an older default.
        for each key in ["groupSort", "channelSort", "groupLayout", "sidebarLayout", "startupGroup", "collectionsPosition", "historyDays", "futureDays", "hiddenGroups", "groupOrder", "favoriteOrder", "tmdbFallback"]
            if raw.doesExist(key) then p[lcase(key)] = copyGuideValue(raw[key])
        end for
    end if
    ' Drop retired category-color fields on read so old account preferences
    ' cannot restore the feature or keep obsolete rules in the registry.
    p.delete("categorycolors")
    p.delete("categoryrules")
    p.delete("palette")
    for each field in ["groupSort", "channelSort", "groupLayout", "sidebarLayout", "startupGroup", "collectionsPosition"]
        p[field] = textValue(p[field])
    end for
    p.historyDays = textValue(p.historyDays).toInt()
    p.futureDays = textValue(p.futureDays).toInt()
    if p.groupSort <> "alpha" and p.groupSort <> "manual" then p.groupSort = "default"
    if p.channelSort <> "name" and p.channelSort <> "id" then p.channelSort = "number"
    if p.groupLayout <> "pills" and p.groupLayout <> "sidebar" then p.groupLayout = "modal"
    if p.sidebarLayout <> "overlay" then p.sidebarLayout = "shift"
    if textValue(p.startupGroup) = "" then p.startupGroup = "all"
    p.hiddenGroups = compactIds(p.hiddenGroups, 300)
    p.groupOrder = compactIds(p.groupOrder, 300)
    p.favoriteOrder = compactIds(p.favoriteOrder, 2000)
    if p.collectionsPosition <> "last" then p.collectionsPosition = "first"
    if (p.historyDays < 1 or p.historyDays > 14) and p.historyDays <> 30 then p.historyDays = 3
    if (p.futureDays < 1 or p.futureDays > 14) and p.futureDays <> 30 then p.futureDays = 7
    if type(p.badges) <> "roAssociativeArray" then p.badges = {}
    for each key in ["new", "live", "premiere", "finale", "episode"]
        if type(p.badges[key]) <> "Boolean" and type(p.badges[key]) <> "roBoolean" then p.badges[key] = true
    end for
    if type(p.tmdbFallback) <> "Boolean" and type(p.tmdbFallback) <> "roBoolean" then p.tmdbFallback = false
    if p.guideDensity <> "preview" and p.guideDensity <> "basic" then p.guideDensity = "preview"
    p.guideDisplayScale = normalizeGuideDisplayScale(p.guideDisplayScale)
    if type(p.showLogos) <> "Boolean" and type(p.showLogos) <> "roBoolean" then p.showLogos = true
    if type(p.showNumbers) <> "Boolean" and type(p.showNumbers) <> "roBoolean" then p.showNumbers = true
    if type(p.showNames) <> "Boolean" and type(p.showNames) <> "roBoolean" then p.showNames = true
    if type(p.showSubtitles) <> "Boolean" and type(p.showSubtitles) <> "roBoolean" then p.showSubtitles = true
    p.channelLogoSize = normalizeChannelLogoSize(p.channelLogoSize)
    for each field in ["roundedGuideLogos", "roundedProgramCells"]
        if type(p[field]) <> "Boolean" and type(p[field]) <> "roBoolean" then p[field] = false
    end for
    ' Guide style: "classic" (the flat grid, default) or "broadcast" (rounded,
    ' gapped, accent-lit TV-listings look). Anything else falls back to classic.
    p.guideStyle = textValue(p.guideStyle)
    if p.guideStyle <> "broadcast" then p.guideStyle = "classic"
    ' Guide colors: "auto" (Studio with Broadcast, the app theme with Classic),
    ' "theme" (always the app theme) or "studio" (always Studio).
    p.guideColors = textValue(p.guideColors)
    if p.guideColors <> "theme" and p.guideColors <> "studio" then p.guideColors = "auto"
    return p
end function

function normalizeGuideDisplayScale(value as dynamic) as integer
    kind = type(value)
    if kind <> "Integer" and kind <> "roInt" and kind <> "roInteger" and kind <> "LongInteger" and kind <> "roLongInteger" and kind <> "Float" and kind <> "roFloat" and kind <> "Double" and kind <> "roDouble" then return 100
    for each choice in [90, 100, 110, 120]
        if value = choice then return choice
    end for
    return 100
end function

function guideScalePixels(pixels as integer, scale as integer) as integer
    return int(pixels * scale / 100.0 + 0.5)
end function

function guideChannelGeometry(row as object, settings as object) as object
    stockWidth = 58
    stockHeight = 58
    logoY = 40
    maxWidth = 98
    maxHeight = row.tileHeight - 8
    nameY = 40
    nameHeight = 62
    nameLines = 2
    if row.basic
        stockWidth = 32
        stockHeight = 30
        logoY = 27
        maxWidth = 66
        nameY = 26
        nameHeight = 32
        nameLines = 1
    end if
    indicatorY = guideScalePixels(4, row.scale)
    indicatorHeight = guideScalePixels(27, row.scale)
    indicatorBottom = indicatorY + indicatorHeight
    logoY = guideScalePixels(logoY, row.scale)
    stockWidth = guideScalePixels(stockWidth, row.scale)
    stockHeight = guideScalePixels(stockHeight, row.scale)
    nameY = guideScalePixels(nameY, row.scale)
    nameHeight = guideScalePixels(nameHeight, row.scale)
    ' Keep the indicator lane reserved even when the number is hidden.
    if (not settings.showNumbers or row.scale <> 100) and nameY < indicatorBottom then nameY = indicatorBottom
    if nameY + nameHeight > row.tileHeight then nameHeight = row.tileHeight - nameY
    layout = {textX: 12, numberX: 12, numberWidth: 170, nameY: nameY, nameHeight: nameHeight, nameLines: nameLines, indicatorY: indicatorY, indicatorHeight: indicatorHeight}
    if settings.showLogos
        layout.logo = boundedChannelLogo(12, row.tileHeight, settings.channelLogoSize, stockWidth, stockHeight, maxWidth, maxHeight)
        if settings.channelLogoSize <= 100
            layout.logo.y = logoY
            if logoY + layout.logo.h > row.tileHeight then layout.logo.y = row.tileHeight - layout.logo.h
        end if
        layout.textX = layout.logo.x + layout.logo.w + 10
        if settings.channelLogoSize > 100 and layout.logo.y < indicatorBottom
            layout.numberX = layout.textX
            layout.numberWidth = 182 - layout.numberX
        end if
    end if
    layout.nameWidth = 230 - layout.textX
    if settings.showLogos and settings.channelLogoSize = 100 and row.scale = 100 then layout.nameWidth = 150
    if settings.guideStyle = "broadcast" then layout = guideBroadcastRail(row, settings, layout)
    return layout
end function

' Broadcast guide style: the channel number is its own column beside the logo
' and name (number | logo | name), vertically centered in the tile, the way a
' printed listings grid reads. Classic keeps the number in the top lane above
' the logo. FAV sits under the number and the catch-up icon above it.
function guideBroadcastRail(row as object, settings as object, base as object) as object
    layout = base
    columnX = 8
    columnWidth = 36
    layout.numberX = columnX
    layout.numberWidth = columnWidth
    layout.numberY = 0
    layout.numberHeight = row.tileHeight
    layout.numberVAlign = "center"
    layout.numberHAlign = "center"
    layout.badgeX = columnX
    layout.badgeWidth = columnWidth
    layout.badgeY = row.tileHeight - base.indicatorHeight - 2
    layout.badgeHAlign = "center"
    layout.catchupX = columnX + int((columnWidth - 20) / 2)
    layout.catchupY = 4
    left = columnX + columnWidth + 4
    layout.textX = left
    rightEdge = guideRailWidth(settings) - 8
    if settings.showLogos
        logoSide = 60
        logoHeight = row.tileHeight - 16
        if logoHeight > logoSide then logoHeight = logoSide
        layout.logo = boundedChannelLogo(left, row.tileHeight, settings.channelLogoSize, logoSide, logoSide, logoSide, logoHeight)
        layout.textX = left + layout.logo.w + 8
    end if
    layout.nameWidth = rightEdge - layout.textX
    nameHeight = base.nameHeight
    ' Two lines at about 19 px so a full channel name wraps instead of being cut off.
    if not row.basic then nameHeight = guideScalePixels(52, row.scale)
    if nameHeight > row.tileHeight - 8 then nameHeight = row.tileHeight - 8
    layout.nameHeight = nameHeight
    layout.nameY = int((row.tileHeight - nameHeight) / 2)
    layout.nameVAlign = "center"
    return layout
end function

function browserChannelGeometry(size as integer, showLogo as boolean) as object
    if not showLogo then return {textX: 10}
    logo = boundedChannelLogo(10, 84, size, 76, 54, 112, 72)
    if size = 100 then logo.y = 14
    return {logo: logo, textX: logo.x + logo.w + 19}
end function

function boundedChannelLogo(x as integer, rowHeight as integer, size as integer, stockWidth as integer, stockHeight as integer, maxWidth as integer, maxHeight as integer) as object
    w = int(stockWidth * size / 100.0 + 0.5)
    h = int(stockHeight * size / 100.0 + 0.5)
    if w > maxWidth then w = maxWidth
    if h > maxHeight then h = maxHeight
    return {x: x, y: int((rowHeight - h) / 2), w: w, h: h}
end function

function guideRowPoolSize() as integer
    ' The largest visible count is eleven Basic rows at 90%.
    return 11
end function

function guidePresentationGeometry(density as string, showSubtitles = true as boolean, rawScale = 100 as dynamic, style = "classic" as string) as object
    scale = normalizeGuideDisplayScale(rawScale)
    if density = "basic"
        row = {basic: true, rowHeight: 64, tileHeight: 60, titleY: 3, titleHeight: 27, timeY: 32, timeHeight: 24, badgeY: 34}
        viewport = 640
    else
        ' Both Preview modes occupy the same 672px guide viewport.
        row = {basic: false, rowHeight: 96, tileHeight: 95, titleY: 14, titleHeight: 37, timeY: 55, timeHeight: 29, badgeY: 57}
        if showSubtitles
            row = {basic: false, rowHeight: 112, tileHeight: 111, titleY: 14, titleHeight: 37, timeY: 74, timeHeight: 25, badgeY: 75, withSubtitle: {titleY: 8, titleHeight: 31, subtitleY: 43, subtitleHeight: 27, timeY: 78, timeHeight: 23, badgeY: 77}}
        end if
        ' Broadcast: slimmer rows so the guide shows eight channels, not six or
        ' seven. Basic density is already slim and is left as it is.
        if style = "broadcast"
            ' One line per cell (title, episode inline, a small NEW/LIVE flag): the
            ' time lives in the header and the summary, not in every cell. Nine
            ' channels fit. The subtitle setting does not apply to this layout.
            row = {basic: false, oneLine: true, rowHeight: 72, tileHeight: 68, titleY: 14, titleHeight: 40, timeY: 50, timeHeight: 18, badgeY: 44}
        end if
        viewport = 672
    end if
    for each field in ["rowHeight", "tileHeight", "titleY", "titleHeight", "timeY", "timeHeight", "badgeY"]
        row[field] = guideScalePixels(row[field], scale)
    end for
    if row.tileHeight >= row.rowHeight then row.tileHeight = row.rowHeight - 1
    if row.withSubtitle <> invalid
        for each field in row.withSubtitle
            row.withSubtitle[field] = guideScalePixels(row.withSubtitle[field], scale)
        end for
    end if
    row.badgeHeight = guideScalePixels(24, scale)
    row.scale = scale
    row.rowCount = viewport \ row.rowHeight
    return row
end function

function copyGuideValue(value as dynamic) as dynamic
    if type(value) = "roAssociativeArray" or type(value) = "roArray" then return copyPreferenceValue(value)
    return value
end function

function orderGuideIds(preferred as object, available as object) as object
    result = []
    seen = {}
    allowed = {}
    for each id in available
        allowed[id] = true
    end for
    all = []
    all.append(preferred)
    all.append(available)
    for each id in all
        if allowed.doesExist(id) and not seen.doesExist(id)
            result.push(id)
            seen[id] = true
        end if
    end for
    return result
end function

function organizedGroups(server as object, collections as object, settings as object, includeHidden = false as boolean, channels = invalid as dynamic) as object
    groups = [{id: "all", name: "All Channels"}, {id: "favorites", name: "Favorites"}, {id: "recent", name: "Recently Watched"}]
    extras = []
    for each c in collections
        extras.push({id: "collection:" + c.id, name: c.name})
    end for
    if settings.collectionsPosition = "first" then groups.append(extras)
    orderedServer = server
    if settings.groupSort = "default" and type(channels) = "roArray" then orderedServer = channelOrderedGroups(server, channels)
    for each g in orderedServer
        groups.push({id: "group:" + g.id, name: g.name})
    end for
    if settings.collectionsPosition = "last" then groups.append(extras)
    if settings.groupSort = "alpha"
        for each g in groups
            g.sortName = lcase(g.name) + "|" + g.id
        end for
        groups.sortBy("sortName")
    end if
    ids = []
    byId = {}
    hidden = {}
    for each id in settings.hiddenGroups
        hidden[id] = true
    end for
    for each g in groups
        ids.push(g.id)
        byId[g.id] = g
    end for
    if settings.groupSort = "manual" then ids = orderGuideIds(settings.groupOrder, ids)
    normalIds = []
    collectionIds = []
    for each id in ids
        if left(id, 11) <> "collection:" then normalIds.push(id)
    end for
    for each c in collections
        collectionIds.push("collection:" + c.id)
    end for
    ids = []
    if settings.collectionsPosition = "first" then ids.append(collectionIds)
    ids.append(normalIds)
    if settings.collectionsPosition = "last" then ids.append(collectionIds)
    result = []
    for each id in ids
        if includeHidden or not hidden.doesExist(id) then result.push(byId[id])
    end for
    if result.count() = 0 then result.push({id: "all", name: "All Channels"})
    return result
end function

function channelOrderedGroups(groups as object, channels as object) as object
    minima = {}
    numeric = CreateObject("roRegex", "^[0-9]+([.][0-9]+)?$", "")
    for each channel in channels
        number = textValue(channel.number).trim()
        if numeric.isMatch(number)
            key = channelNumberSortKey(number)
            id = textValue(channel.groupId)
            if not minima.doesExist(id)
                minima[id] = key
            else if key < minima[id]
                minima[id] = key
            end if
        end if
    end for
    rows = []
    for each group in groups
        key = "1|"
        id = textValue(group.id)
        if minima.doesExist(id) then key = "0|" + minima[id] + "|"
        rows.push({group: group, sortKey: key + lcase(group.name) + "|" + id})
    end for
    rows.sortBy("sortKey")
    result = []
    for each row in rows
        result.push(row.group)
    end for
    return result
end function

function guideHoldStep(elapsedMs as integer) as integer
    if elapsedMs >= 3000 then return 7
    if elapsedMs >= 1500 then return 3
    return 1
end function

function guideProfileActionAllowed(role as dynamic, action as dynamic) as boolean
    if role = invalid then return true ' Legacy/direct-provider configuration.
    if type(role) <> "String" and type(role) <> "roString" then return false
    if role = "user" or role = "admin" then return true
    if role <> "child" then return false
    if type(action) <> "String" and type(action) <> "roString" then return false
    for each blocked in ["groups", "groupList", "manageGroups", "groupEdit", "startup", "collections", "collectionEdit", "collectionMembers", "collectionName", "guideSettings", "settingValue", "navigationLayout", "settings", "toggleVod", "diagnostics", "clock", "tmdb", "tmdbKey", "badges", "sourceMenu", "sourceConfirm", "source", "markRadio"]
        if action = blocked then return false
    end for
    return true
end function

function guideOptionItems(items as object, advanced as boolean) as object
    result = []
    if advanced then result.push({title: "Back to common actions", action: "mainOptions"})
    for each item in items
        action = textValue(item.action)
        common = action = "details" or action = "favorite" or action = "groups" or action = "search" or action = "programSearch" or action = "now" or action = "expandPlayer" or action = "stopPlayer" or action = "cancelPendingTune"
        if action = "recentHistory" or action = "watchVideo" then common = true
        if common <> advanced then result.push(item)
    end for
    if not advanced then result.push({title: "More guide actions", action: "moreOptions"})
    return result
end function

function organizedChannels(channels as object, group as string, favorites as object, recent as object, collections as object, settings as object, query as string) as object
    if query <> "" then group = "all"
    rows = playerBrowserChannels(channels, group, favorites, recent, collections)
    hidden = {}
    for each id in settings.hiddenGroups
        if left(id, 6) = "group:" then hidden[id] = true
    end for
    visible = []
    for each channel in rows
        if not hidden.doesExist("group:" + textValue(channel.groupId)) then visible.push(channel)
    end for
    rows = visible
    if group = "favorites" and settings.favoriteOrder.count() > 0
        ids = []
        index = {}
        for each channel in rows
            ids.push(channel.id)
            index[channel.id] = channel
            index[channel.uuid] = channel
        end for
        preferred = []
        for each id in settings.favoriteOrder
            if index.doesExist(id) then preferred.push(index[id].id)
        end for
        ordered = []
        for each id in orderGuideIds(preferred, ids)
            ordered.push(index[id])
        end for
        rows = ordered
    else if group <> "recent" and left(group, 11) <> "collection:"
        wrapped = []
        for i = 0 to rows.count() - 1
            key = lcase(rows[i].name)
            if settings.channelSort = "number" then key = channelNumberSortKey(rows[i].number)
            if settings.channelSort = "id" then key = right("0000000000" + rows[i].id, 10)
            wrapped.push({channel: rows[i], sortName: key + "|" + right("000000" + i.toStr(), 6)})
        end for
        wrapped.sortBy("sortName")
        rows = []
        for each row in wrapped
            rows.push(row.channel)
        end for
    end if
    result = []
    for each channel in rows
        if query = "" or instr(1, lcase(channel.name + " " + channel.number), lcase(query)) > 0 then result.push(channel)
    end for
    return result
end function

function normalizeCollections(raw as dynamic) as object
    result = []
    if type(raw) <> "roArray" then return result
    seen = {}
    for each c in raw
        if type(c) = "roAssociativeArray"
            id = textValue(c.id)
            name = left(textValue(c.name).trim(), 50)
            if id <> "" and name <> "" and not seen.doesExist(id) and result.count() < 20
                result.push({id: left(id, 64), name: name, channels: compactIds(c.channels, 1500)})
                seen[id] = true
            end if
        end if
    end for
    return result
end function

function guideTimeClamp(epoch as integer, now as integer, settings as object) as integer
    low = now - settings.historyDays * 86400
    high = now + settings.futureDays * 86400 - 1
    if epoch < low then return low
    if epoch > high then return high
    return epoch
end function

function guideResumeAnchor(anchor as integer, followNow as boolean, now as integer, settings as object) as integer
    if followNow then return now
    return guideTimeClamp(anchor, now, settings)
end function

function channelNumberIndex(channels as object, number as string) as integer
    numeric = CreateObject("roRegex", "^[0-9]+(\.[0-9]+)?$", "")
    if not numeric.isMatch(number.trim()) then return -1
    for i = 0 to channels.count() - 1
        if numeric.isMatch(channels[i].number)
            if channelNumberSortKey(channels[i].number) = channelNumberSortKey(number.trim()) then return i
        end if
    end for
    return -1
end function

function channelNumberSortKey(number as string) as string
    parts = CreateObject("roRegex", "^([0-9]+)(\.([0-9]+))?$", "").match(number.trim())
    if parts.count() = 0 then return "z" + number
    whole = parts[1]
    while len(whole) > 1 and left(whole, 1) = "0"
        whole = mid(whole, 2)
    end while
    fraction = ""
    if parts.count() > 3 then fraction = textValue(parts[3])
    return right("0000000000" + whole, 10) + "." + left(fraction + "0000000000", 10)
end function

' e3e.34: a shifting sidebar moves the grid right; an overlay sidebar draws
' over the full-width grid only while it has focus.
function guideGridX(settings as object) as integer
    if settings.groupLayout = "sidebar" and settings.sidebarLayout <> "overlay" then return 400
    return 96
end function

' STUDIO GUIDE PALETTE. Four lifted layers derived from the app theme's own
' background and accent, so it follows every preset (and Custom accent) and
' never clashes: rail, cell, airing cell and a near-white focus cell with dark
' ink. Dark appearance only; light mode keeps the app theme.
function guideStudioActive(settings as object, lightMode as boolean) as boolean
    if lightMode then return false
    choice = textValue(settings.guideColors)
    if choice = "studio" then return true
    if choice = "theme" then return false
    return textValue(settings.guideStyle) = "broadcast"
end function

function guideHexByte(text as string, index as integer) as integer
    digits = "0123456789ABCDEF"
    high = instr(1, digits, ucase(mid(text, 3 + index * 2, 1))) - 1
    low = instr(1, digits, ucase(mid(text, 4 + index * 2, 1))) - 1
    if high < 0 then high = 0
    if low < 0 then low = 0
    return high * 16 + low
end function

function guideMixColor(base as string, top as string, amount as float) as string
    digits = "0123456789ABCDEF"
    result = "0x"
    for i = 0 to 2
        a = guideHexByte(base, i)
        b = guideHexByte(top, i)
        v = int(a + (b - a) * amount + 0.5)
        if v < 0 then v = 0
        if v > 255 then v = 255
        result += mid(digits, int(v / 16) + 1, 1) + mid(digits, (v mod 16) + 1, 1)
    end for
    return result + "FF"
end function

function guideStudioPalette(background as string, accent as string) as object
    white = "0xFFFFFFFF"
    cell = guideMixColor(background, white, 0.11)
    return {
        rail: guideMixColor(background, white, 0.06)
        cell: cell
        airing: guideMixColor(cell, accent, 0.26)
        focus: "0xF1F5F9FF"
        ink: "0x0B0F14FF"
        inkSecondary: "0x3B4A5AFF"
        text: "0xE9EEF3FF"
        secondary: "0x9FB0C0FF"
        time: "0x8FA1B4FF"
    }
end function

' Width of the channel rail. Broadcast widens it (the rail carries a number column, a
' bigger logo and a full channel name); the time grid gives up the difference, about
' six minutes of the visible window.
function guideRailWidth(settings as object) as integer
    if textValue(settings.guideStyle) = "broadcast" then return 300
    return 240
end function

' Broadcast guide style: one corner radius for program tiles and rail cells,
' about three times the 4 px gutter so the gaps read clean where tiles meet.
function guideBroadcastCornerRadius() as integer
    return 12
end function
