' Runs in GuideView's component scope.
sub handleOptionsShortcut()
    if not m.top.active then return
    cancelGuideHold()
    if m.searchView.active
        editProgramSearch()
    else if m.picker <> invalid
        closePicker()
        m.top.setFocus(true)
    else if not m.details.active
        m.navigator.active = false
        openOptions()
    end if
end sub

sub openNavigationLayout()
    if not guideProfileActionAllowed(m.userRole, "navigationLayout") then return
    m.settingField = "groupLayout"
    items = []
    for each choice in [{value: "modal", title: "Modal group list"}, {value: "pills", title: "Top group pills (always visible)"}, {value: "sidebar", title: "Docked group sidebar (always visible)"}]
        label = choice.title
        if m.settings.groupLayout = choice.value then label = "[Selected] " + label
        items.push({title: label, value: choice.value})
    end for
    openPicker("Group navigation layout", items, "settingValue")
end sub

sub refreshPresentation()
    if not m.ready then return
    if m.top.active then drawGuide()
    if m.details.active then updateRichDetails()
end sub

function currentGuideGeometry() as object
    return guidePresentationGeometry(m.settings.guideDensity, m.settings.showSubtitles, m.settings.guideDisplayScale)
end function

function applyHubGuideSetting(key as string, value as dynamic) as dynamic
    if not m.ready then return invalid
    if key = "channelLogoSize" or key = "roundedGuideLogos" or key = "roundedProgramCells" or key = "guideDisplayScale"
        m.settings[lcase(key)] = value
        m.settings = normalizeGuideSettings(m.settings)
        refreshPresentation()
        return m.settings
    end if
    if key <> "historyDays" and key <> "futureDays" and key <> "channelSort" and key <> "groupLayout" and key <> "sidebarLayout" and key <> "guideDensity" and key <> "showLogos" and key <> "showNumbers" and key <> "showNames" and key <> "showSubtitles" then return invalid
    m.settings[lcase(key)] = value
    m.settings = normalizeGuideSettings(m.settings)
    m.anchor = guideTimeClamp(m.anchor, uiNow(), m.settings)
    keepAnchorVisible()
    m.navigator.active = false
    m.navigator.callFunc("applyPresentation", {groups: m.groups, layout: m.settings.groupLayout, overlay: m.settings.sidebarLayout = "overlay", selected: m.groups[m.groupIndex].id})
    rebuildGuideGroups()
    return m.settings
end function

sub onGroupPreview(event as object)
    if not guideProfileActionAllowed(m.userRole, "groups") then return
    for i = 0 to m.groups.count() - 1
        if m.groups[i].id = event.getData() then m.groupIndex = i
    end for
    filterLineup()
    savePreferences()
    drawGuide()
    scheduleLoad()
end sub

sub onNavigatorClosed()
    m.guideLeftReleasePending = false
    if m.top.active
        drawGuide()
        m.top.setFocus(true)
    end if
end sub
sub rebuildGuideGroups(persist = true as boolean)
    old = m.groups[m.groupIndex].id
    m.groups = organizedGroups(m.serverGroups, m.collections, m.settings, false, m.channels)
    m.groupIndex = 0
    for i = 0 to m.groups.count() - 1
        if m.groups[i].id = old then m.groupIndex = i
    end for
    filterLineup()
    if persist then savePreferences()
    drawGuide()
    scheduleLoad()
end sub

sub updateHistory()
    if not m.ready then return
    m.recent = m.top.recentIds
    if m.groups[m.groupIndex].id = "recent"
        oldIndex = m.selected
        oldUuid = ""
        if m.filtered.count() > 0 then oldUuid = m.filtered[m.selected].uuid
        filterLineup()
        retained = false
        for each channel in m.filtered
            if channel.uuid = oldUuid then retained = true
        end for
        if not retained and m.filtered.count() > 0
            m.selected = oldIndex
            if m.selected >= m.filtered.count() then m.selected = m.filtered.count() - 1
        end if
        if m.top.active
            drawGuide()
            scheduleLoad()
        end if
    end if
end sub

sub applyRefreshedLineup(data as object)
    m.userSessionId = userViewSession(data)
    suspendGuide()
    cancelMetadataLoads()
    m.global.cacheEpoch = CreateObject("roDeviceInfo").getRandomUUID()
    m.cacheScope = textValue(data.scope)
    m.lineupGeneration = textValue(data.generation)
    m.cacheGeneration = m.lineupGeneration
    m.metadataElapsed = CreateObject("roTimespan")
    m.metadataElapsed.mark()
    if type(data.preferences) = "roAssociativeArray"
        m.recent = data.preferences.recent
        m.reminders = data.preferences.reminders
        if type(data.preferences.favoriteIds) = "roArray" then m.savedFavoriteIds = copyPreferenceValue(data.preferences.favoriteIds)
    end if
    m.channels = data.channels
    m.favorites = guideFavoriteSelection(m.savedFavoriteIds, m.channels)
    if m.providerType = "xtream" then resetGuideLogos()
    m.guideLogoUrls = channelLogoRemoteUrls(m.channels)
    m.serverGroups = data.groups
    m.connectionWarning = data.warning
    m.allowedKeys = guideDictionary()
    for each channel in m.channels
        m.allowedKeys[channel.uuid] = true
        if channel.epgKey <> "" then m.allowedKeys[channel.epgKey] = true
    end for
    m.cache = guideNewCache()
    m.failures = {}
    m.detailCache = {}
    m.detailOrder = []
    loadMappings(true)
    rebuildGuideGroups(false)
    if m.top.active then onActive()
    if m.top.playbackChannel <> invalid then onPlaybackChannel()
end sub

sub openGuideSetting(kind as string, focusGroupId = "" as string)
    if not guideProfileActionAllowed(m.userRole, kind) then return
    items = []
    if kind = "guideSettings"
        items = [
            {title: "Group order: " + m.settings.groupSort, field: "groupSort", choices: ["default", "alpha", "manual"]}
            {title: "Channel sort: " + m.settings.channelSort, field: "channelSort", choices: ["number", "name", "id"]}
            {title: "Group navigation: " + m.settings.groupLayout, field: "groupLayout", choices: ["modal", "pills", "sidebar"]}
            {title: "Collections position: " + m.settings.collectionsPosition, field: "collectionsPosition", choices: ["first", "last"]}
            {title: "History days: " + m.settings.historyDays.toStr(), field: "historyDays", choices: guideDayChoices()}
            {title: "Future days: " + m.settings.futureDays.toStr(), field: "futureDays", choices: guideDayChoices()}
            {title: "All available (bounded to 30 days each way)", action: "allAvailable"}
            {title: "Startup group", action: "startup"}
            {title: "Badges", action: "badges"}
            {title: "Optional TMDB artwork fallback", action: "tmdb"}
        ]
    else if kind = "manageGroups" or kind = "startup"
        if kind = "startup" then items.push({title: "Last browsed group", groupId: "last"})
        hidden = {}
        for each id in m.settings.hiddenGroups
            hidden[id] = true
        end for
        for each g in organizedGroups(m.serverGroups, m.collections, m.settings, true, m.channels)
            title = g.name
            if hidden.doesExist(g.id) then title = "[Hidden] " + title
            items.push({title: title, groupId: g.id})
        end for
    else if kind = "collections"
        items.push({title: "Create collection", action: "newCollection"})
        for each c in m.collections
            items.push({title: c.name + " (" + c.channels.count().toStr() + ")", collectionId: c.id})
        end for
    else if kind = "reminders"
        for each reminder in m.reminders
            title = uiLocalDate(reminder.startsAt) + " " + uiTime(reminder.startsAt) + " " + reminder.title
            if reminder.unavailable = true then title = "[Schedule unavailable] " + title
            items.push({title: title, reminderId: reminder.id})
        end for
        if items.count() = 0 then items.push({title: "No saved reminders", action: "close"})
    else if kind = "favoriteOrder"
        for each c in organizedChannels(m.channels, "favorites", m.favorites, [], [], m.settings, "")
            items.push({title: channelHeading(c.number, c.name), favoriteId: c.id})
        end for
        if items.count() = 0 then items.push({title: "No favorites yet", action: "close"})
    else if kind = "badges"
        for each key in ["new", "live", "premiere", "finale", "episode"]
            value = "Off"
            if m.settings.badges[key] then value = "On"
            items.push({title: key + ": " + value, badge: key})
        end for
    else if kind = "tmdb"
        label = "Enable optional TMDB fallback"
        if m.settings.tmdbFallback then label = "Disable optional TMDB fallback"
        items = [{title: label, action: "toggleTmdb"}, {title: "Test and save TMDB API key on this Roku", action: "tmdbKey"}, {title: "Forget TMDB API key", action: "forgetTmdb"}]
    end if
    titles = {guideSettings: "Guide settings", manageGroups: "Manage groups", startup: "Startup group", collections: "Collections", favoriteOrder: "Favorite order", badges: "Program badges", tmdb: "Optional TMDB artwork", reminders: "Program reminders"}
    title = kind
    if titles.doesExist(kind) then title = titles[kind]
    openPicker(title, items, kind)
    ' Back from a group's Show / hide or Move: land on that group again rather
    ' than row 0, so repeated moves keep their place in a long list.
    if focusGroupId <> "" and m.pickerList <> invalid
        for i = 0 to items.count() - 1
            if items[i].groupId = focusGroupId
                m.pickerList.jumpToItem = i
                exit for
            end if
        end for
    end if
end sub

function handleGuideSetting(kind as string, item as object) as boolean
    if not guideProfileActionAllowed(m.userRole, kind) then return true
    if kind = "guideSettings"
        if item.field <> invalid
            if item.field = "groupLayout"
                openNavigationLayout()
                return true
            end if
            m.settingField = item.field
            items = []
            for each value in item.choices
                items.push({title: textValue(value), value: value})
            end for
            openPicker(item.title, items, "settingValue")
        else if item.action = "allAvailable"
            m.settings.historyDays = guideAllAvailableDays()
            m.settings.futureDays = guideAllAvailableDays()
            rebuildGuideGroups()
        else
            openGuideSetting(item.action)
        end if
    else if kind = "settingValue"
        m.settings[lcase(m.settingField)] = item.value
        if m.settingField = "groupLayout"
            ' A layout switch must replace the current presentation even when
            ' the old navigator still owns active state. Ordinary redraws avoid
            ' reconfiguring an active navigator to preserve its preview focus.
            m.navigator.active = false
            m.navigator.callFunc("applyPresentation", {groups: m.groups, layout: item.value, overlay: m.settings.sidebarLayout = "overlay", selected: m.groups[m.groupIndex].id})
        end if
        m.anchor = guideTimeClamp(m.anchor, uiNow(), m.settings)
        keepAnchorVisible()
        rebuildGuideGroups()
    else if kind = "startup"
        m.settings.startupGroup = item.groupId
        unhideStartupGroup()
        rebuildGuideGroups()
        savePreferences()
    else if kind = "manageGroups"
        m.editGroup = item.groupId
        openPicker(item.title, [{title: "Show / hide", action: "visibility"}, {title: "Move earlier", delta: -1}, {title: "Move later", delta: 1}, {title: "Use at startup", action: "default"}], "groupEdit")
    else if kind = "groupEdit"
        if item.action = "default"
            m.settings.startupGroup = m.editGroup
            unhideStartupGroup()
        else if item.action = "visibility"
            hidden = []
            wasHidden = false
            for each id in m.settings.hiddenGroups
                if id = m.editGroup then wasHidden = true else hidden.push(id)
            end for
            if not wasHidden and m.groups.count() > 1 then hidden.push(m.editGroup)
            m.settings.hiddenGroups = hidden
        else
            if left(m.editGroup, 11) = "collection:"
                for i = 0 to m.collections.count() - 1
                    target = i + item.delta
                    if "collection:" + m.collections[i].id = m.editGroup and target >= 0 and target < m.collections.count()
                        collection = m.collections[i]
                        m.collections[i] = m.collections[target]
                        m.collections[target] = collection
                        exit for
                    end if
                end for
            else
                ids = []
                for each g in organizedGroups(m.serverGroups, m.collections, m.settings, true, m.channels)
                    ids.push(g.id)
                end for
                m.settings.groupOrder = moveGuideId(ids, m.editGroup, item.delta)
                m.settings.groupSort = "manual"
            end if
        end if
        rebuildGuideGroups()
        openGuideSetting("manageGroups", m.editGroup)
    else if kind = "reminders"
        if item.action = "close" then return true
        m.editReminder = item.reminderId
        openPicker(item.title, [{title: "Cancel reminder", action: "cancel"}, {title: "Keep reminder", action: "keep"}], "reminderEdit")
    else if kind = "reminderEdit"
        if item.action = "cancel"
            rows = []
            for each reminder in m.reminders
                if reminder.id <> m.editReminder then rows.push(reminder)
            end for
            m.reminders = rows
            savePreferences()
        end if
        openGuideSetting("reminders")
    else if kind = "collections"
        if item.action = "newCollection"
            m.editCollection = ""
            openGuideKeyboard("collectionName", "New collection name (up to 20 collections)", "")
        else
            m.editCollection = item.collectionId
            openPicker(item.title, [{title: "Add / remove selected channel", action: "membership"}, {title: "Rename", action: "rename"}, {title: "Reorder members", action: "members"}, {title: "Move collection earlier", action: "earlier"}, {title: "Move collection later", action: "later"}, {title: "Delete collection", action: "delete"}], "collectionEdit")
        end if
    else if kind = "collectionEdit"
        at = collectionIndex()
        if at < 0 then return true
        c = m.collections[at]
        if item.action = "rename"
            openGuideKeyboard("collectionName", "Rename collection", c.name)
            return true
        else if item.action = "delete"
            m.collections.delete(at)
        else if item.action = "membership"
            if m.filtered.count() > 0
                id = m.filtered[m.selected].id
                ids = []
                found = false
                for each member in c.channels
                    if member = id then found = true else ids.push(member)
                end for
                if not found then ids.push(id)
                m.collections[at].channels = ids
            end if
        else if item.action = "members"
            items = []
            for each id in c.channels
                channel = collectionChannel(id)
                if channel <> invalid then items.push({title: channel.name, memberId: id})
            end for
            if items.count() = 0 then items.push({title: "Empty collection", action: "close"})
            openPicker("Select member to move", items, "collectionMember")
            return true
        else
            nextAt = at - 1
            if item.action = "later" then nextAt = at + 1
            if nextAt >= 0 and nextAt < m.collections.count()
                m.collections[at] = m.collections[nextAt]
                m.collections[nextAt] = c
            end if
        end if
        rebuildGuideGroups()
        openGuideSetting("collections")
    else if kind = "collectionMember" or kind = "favoriteOrder"
        if item.action = "close" then return true
        m.editMember = item.memberId
        if kind = "favoriteOrder" then m.editMember = item.favoriteId
        m.memberKind = kind
        openPicker(item.title, [{title: "Move earlier", delta: -1}, {title: "Move later", delta: 1}], "memberMove")
    else if kind = "memberMove"
        if m.memberKind = "favoriteOrder"
            ids = []
            for each c in organizedChannels(m.channels, "favorites", m.favorites, [], [], m.settings, "")
                ids.push(c.id)
            end for
            m.settings.favoriteOrder = moveGuideId(ids, m.editMember, item.delta)
        else
            at = collectionIndex()
            if at >= 0 then m.collections[at].channels = moveGuideId(m.collections[at].channels, m.editMember, item.delta)
        end if
        rebuildGuideGroups()
    else if kind = "badges"
        m.settings.badges[item.badge] = not m.settings.badges[item.badge]
        savePreferences()
        drawGuide()
        openGuideSetting("badges")
    else if kind = "tmdb"
        if item.action = "tmdbKey"
            openGuideKeyboard("tmdbKey", "TMDB API key — test and save in this Roku's registry", "")
            return true
        else if item.action = "forgetTmdb"
            m.tmdbKey = ""
            m.settings.tmdbFallback = false
            m.top.devicePreference = userViewEvent({tmdbKey: ""}, m.userSessionId)
        else
            m.settings.tmdbFallback = not m.settings.tmdbFallback
        end if
        m.detailCache = {}
        m.detailOrder = []
        savePreferences()
    else
        return false
    end if
    return true
end function

sub unhideStartupGroup()
    visible = []
    for each id in m.settings.hiddenGroups
        if id <> m.settings.startupGroup then visible.push(id)
    end for
    m.settings.hiddenGroups = visible
end sub

function moveGuideId(ids as object, id as string, delta as integer) as object
    result = []
    result.append(ids)
    for i = 0 to result.count() - 1
        target = i + delta
        if result[i] = id and target >= 0 and target < result.count()
            result[i] = result[target]
            result[target] = id
            exit for
        end if
    end for
    return result
end function

function collectionIndex() as integer
    for i = 0 to m.collections.count() - 1
        if m.collections[i].id = m.editCollection then return i
    end for
    return -1
end function

sub openGuideKeyboard(kind as string, title as string, text as string)
    if not guideProfileActionAllowed(m.userRole, kind) then return
    m.guideKeyboardKind = kind
    dialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    dialog.title = title
    dialog.text = text
    dialog.textEditBox.voiceEnabled = true
    if kind = "number" then dialog.keyboardDomain = "numeric"
    if kind = "tmdbKey"
        dialog.keyboardDomain = "password"
        dialog.textEditBox.secureMode = true
    end if
    dialog.buttons = ["Save", "Cancel"]
    if kind = "number" then dialog.buttons = ["Go", "Cancel"]
    if kind = "tmdbKey" then dialog.buttons = ["Test and save", "Cancel"]
    dialog.observeField("buttonSelected", "onGuideKeyboard")
    dialog.observeField("wasClosed", "onDialogClosed")
    m.top.getScene().dialog = dialog
end sub

sub onGuideKeyboard(event as object)
    dialog = event.getRoSGNode()
    if not guideProfileActionAllowed(m.userRole, m.guideKeyboardKind)
        dialog.text = ""
        dialog.close = true
        return
    end if
    text = dialog.text.trim()
    if event.getData() = 0
        if m.guideKeyboardKind = "number"
            index = channelNumberIndex(m.filtered, text)
            if index >= 0
                m.selected = index
                m.message = ""
            else
                m.message = "No matching channel number in the current list."
            end if
        else if m.guideKeyboardKind = "tmdbKey" and text <> ""
            m.tmdbTask = CreateObject("roSGNode", "TmdbKeyTask")
            tagTaskForCurrentUser(m.tmdbTask)
            m.tmdbTask.token = text
            m.tmdbTask.observeField("result", "onTmdbKeyTest")
            m.tmdbTask.control = "RUN"
            m.message = "Testing TMDB API key..."
        else if m.guideKeyboardKind = "collectionName" and text <> ""
            at = collectionIndex()
            if at >= 0
                m.collections[at].name = left(text, 50)
            else if m.collections.count() < 20
                m.collections.push({id: CreateObject("roDeviceInfo").getRandomUUID(), name: left(text, 50), channels: []})
            else
                m.message = "Collection limit reached (20). Delete a collection before adding another."
            end if
            rebuildGuideGroups()
        end if
        drawGuide()
        scheduleLoad()
    end if
    dialog.close = true
end sub

function collectionChannel(id as string) as dynamic
    for each channel in m.channels
        if channel.id = id or channel.uuid = id then return channel
    end for
    return invalid
end function

sub onTmdbKeyTest(event as object)
    if not isCurrentTaskEvent(event, m.tmdbTask) then return
    result = event.getData()
    m.tmdbTask.unobserveField("result")
    m.tmdbTask = invalid
    if result.ok
        m.tmdbKey = result.token
        m.top.devicePreference = userViewEvent({tmdbKey: result.token}, m.userSessionId)
        m.settings.tmdbFallback = true
        m.message = "TMDB key verified. Optional artwork enabled. TMDB data is not endorsed or certified by TMDB."
        m.detailCache = {}
        m.detailOrder = []
        savePreferences()
    else
        m.message = "TMDB test failed. " + result.message
    end if
    drawGuide()
end sub

' e3e.34: holding OK on a group pill offers to make it the startup group.
function groupDefaultPrompt(groupId as string) as dynamic
    for each group in m.groups
        if group.id = groupId then return {title: "Default group", message: "Start the Guide on " + group.name + "?", buttons: ["Set as default", "Cancel"]}
    end for
    return invalid
end function

sub onGroupDefaultRequested(event as object)
    groupId = textValue(event.getData())
    prompt = groupDefaultPrompt(groupId)
    if prompt = invalid then return
    dialog = CreateObject("roSGNode", "AerioDialog")
    if dialog = invalid then return
    m.groupDefaultId = groupId
    dialog.title = prompt.title
    dialog.message = prompt.message
    dialog.buttons = prompt.buttons
    dialog.observeField("buttonSelected", "onGroupDefaultButton")
    dialog.observeField("wasClosed", "onGroupDefaultClosed")
    m.top.getScene().dialog = dialog
end sub

sub onGroupDefaultButton(event as object)
    m.groupDefaultConfirmed = event.getData() = 0
    event.getRoSGNode().close = true
end sub

sub onGroupDefaultClosed()
    groupId = textValue(m.groupDefaultId)
    m.groupDefaultId = ""
    if groupId <> "" then finishGroupDefault(groupId, m.groupDefaultConfirmed = true)
    m.groupDefaultConfirmed = false
end sub

sub finishGroupDefault(groupId as string, confirmed as boolean)
    if confirmed
        m.settings.startupGroup = groupId
        unhideStartupGroup()
        rebuildGuideGroups()
    end if
    if m.navigator.active = true then m.navigator.setFocus(true) else m.navigator.active = true
end sub
