sub init()
    m.top.focusable = true
    m.list = m.top.findNode("list")
    m.heading = m.top.findNode("heading")
    m.note = m.top.findNode("note")
    m.reason = m.top.findNode("detailReason")
    uiSetColor(m.top.findNode("background"), "0x0A1628FF")
    uiSetColor(m.top.findNode("detailSurface"), "0x0D1E35FF")
    uiSetColor(m.heading, "0xE8F3FAFF")
    uiSetColor(m.top.findNode("railTitle"), "0xE8F3FAFF")
    uiSetColor(m.note, "0x9EB5C9FF")
    uiSetColor(m.reason, "0x9EB5C9FF")
    uiSetColor(m.list, "0xE8F3FAFF")
    uiSetColor(m.list, "0xE8F3FAFF", "focusedColor")
    uiSetColor(m.list, "0x365163FF", "focusBitmapBlendColor")
    m.list.observeField("itemSelected", "onSettingSelected")
    m.list.observeField("itemFocused", "onSettingFocused")
    m.page = ""
    m.stack = []
    m.choice = invalid
    resetSettingsTools()
    m.top.visible = false
    buildSettingsRail()
    uiSetFont(m.heading, uiTypeSize("section"))
    uiSetFont(m.note, uiTypeSize("secondary"), "font", true)
    uiSetFont(m.reason, uiTypeSize("secondary"), "font", true)
    uiSetFont(m.list, uiTypeSize("body"), "font", false, 68)
    uiSetFont(m.list, uiTypeSize("body"), "focusedFont", false, 68)
    for each entry in [{id: "railTitle", role: "heading"}]
        label = m.top.findNode(entry.id)
        uiSetFont(label, uiTypeSize(entry.role))
    end for
end sub

sub onActive()
    m.top.visible = m.top.active
    if not m.top.active then return
    m.railItems = settingsRailEntries(m.top.model)
    ' Search Settings sits above the categories; open on the first category.
    m.railSelected = 0
    if m.railItems.count() > 1 and m.railItems[0].page = "search" then m.railSelected = 1
    m.page = m.railItems[m.railSelected].page
    m.stack = []
    m.choice = invalid
    resetSettingsTools()
    renderSettings()
    focusSettingsRail()
end sub

sub renderSettings()
    m.userSessionId = userViewSession(m.top.model)
    if m.top.model = invalid then return
    focused = m.list.itemFocused
    model = m.top.model
    refreshSettingsRailModel(model)
    if not settingsHubPageAllowed(model, m.page)
        m.page = ""
        m.choice = invalid
        m.stack = []
    end if
    if settingsHubRestricted(model) and m.choice <> invalid
        if m.choice.action = "remoteSlot" or m.choice.action = "resetRemoteMapConfirm" then m.choice = invalid
    end if
    if m.choice <> invalid and m.choice.action <> "remoteSlot" and m.choice.action <> "resetRemoteMapConfirm" and m.choice.action <> "resetAppearanceConfirm"
        currentValue = settingsHubValue(model, m.choice.scope, m.choice.key)
        if not settingsHubChangeAllowed(model, m.choice.scope, m.choice.key, currentValue)
            m.choice = invalid
            if m.stack.count() > 0
                previous = m.stack.pop()
                m.page = previous.page
                focused = previous.index
            end if
        end if
    end if
    m.heading.text = "Settings"
    titles = {search: "Search Settings", recommended: "Recommended Settings", live: "Live TV", player: "Player", movies: "Movies & TV Shows", dvr: "DVR", remote: "Remote control", remotePlayer: "While watching", remoteGuide: "In the TV Guide", appearance: "Appearance", general: "General", connection: "Connection", about: "About", whatsNew: "What's New", licenses: "License notices"}
    if titles.doesExist(m.page) then m.heading.text = titles[m.page]
    if m.page = "recommended" then m.heading.text = "Recommended Settings  —  Tuned for this TV"
    if m.page = "manage-profiles" then m.heading.text = "Manage Profiles"
    if m.page = "profiles-baseline" then m.heading.text = "Profiles (baseline)"
    if m.page = "profiles" then m.heading.text = "Profiles"
    m.note.text = "Changes are saved on this Roku. Back returns to the previous page without moving the guide."
    if m.page = "player" then m.note.text = "Provider archives move in whole minutes, so short skips round to the next minute. Live startup retries apply on the next tune; each Dispatcharr attempt may wait up to 60 seconds."
    if m.page = "appearance" then m.note.text = "Appearance changes apply on this Roku without interrupting playback. Reset restores the default colors."
    if m.page = "general" then m.note.text = "Guide startup never plays automatically. Mini startup resumes only the last available channel after it starts."
    if m.page = "movies" then m.note.text = "Library and artwork preferences apply to this account. Display scale applies on this Roku."
    if m.page = "dvr" then m.note.text = "Recording padding applies to new schedules for this account."
    if m.page = "about" then m.note.text = "This is an independent Roku client. License and attribution text is included in the installed package."
    if m.page = "manage-profiles" then m.note.text = "Switch profiles, Admin PIN. Enter a PIN from an Admin or Standard profile to switch profiles."
    if m.page = "profiles" then m.note.text = "Profiles for the selected Dispatcharr connection. Each profile signs in with its own account."
    if m.page = "whatsNew" then m.note.text = "Release notes describe implemented Roku features. Marking read only dismisses this version's startup notice."
    if m.page = "licenses" then m.note.text = "License and attribution notices included with this Roku package. Back returns to About."
    if m.page = "search" then m.note.text = "Find a setting by name. Choose a result to open the page where it lives."
    if m.page = "recommended" then m.note.text = "Suggestions for settings that stay on this TV. Nothing changes until you apply."
    m.items = []
    if m.choice <> invalid and m.choice.action = "remoteSlot"
        m.heading.text = m.choice.title
        m.note.text = "Applies immediately in this context. Roku system keys cannot be reassigned."
        if m.choice.slot = "backShort" then m.note.text = "While browsing the guide. Back still closes menus and cancels a pending tune first."
        current = resolveRemoteAction(model.device.remoteMap, m.choice.context, m.choice.slot)
        for each value in m.choice.values
            title = remoteSlotActionText(m.choice.slot, value)
            if value = current then title = "[Selected] " + title
            m.items.push({title: title, value: value})
        end for
    else if m.choice <> invalid and (m.choice.action = "resetRemoteMapConfirm" or m.choice.action = "resetAppearanceConfirm")
        m.heading.text = m.choice.title
        m.note.text = "Restore defaults? Other preferences are retained."
        m.items = [{title: "Reset to defaults", value: "reset"}, {title: "Cancel", value: "cancel"}]
    else if m.choice <> invalid
        m.heading.text = m.choice.title
        if m.choice.key = "vodTmdbEnabled" then m.note.text = "Uses the key saved in Guide options > Guide settings > Optional TMDB artwork fallback. Optional: playback does not depend on TMDB."
        if m.choice.key = "vodDisplayScale" then m.note.text = "Changes library text size on this Roku without a restart. 100% keeps the usual size."
        current = settingsHubValue(model, m.choice.scope, m.choice.key)
        for each value in m.choice.values
            title = settingsValueText(value, m.choice.key)
            if value = current then title = "[Selected] " + title
            m.items.push({title: title, value: value})
        end for
    else
        m.items = settingsHubEntries(m.page, model)
        if m.page = "search" then m.items = settingsSearchItems(model)
        if m.page = "recommended" then m.items = settingsRecommendationItems(model)
        if m.page = "licenses"
            m.items = []
            for each path in ["pkg:/images/LICENSE.txt", "pkg:/images/NOTICE.txt", "pkg:/images/material-icons-LICENSE.txt"]
                for each line in CreateObject("roRegex", "\r?\n", "").split(ReadAsciiFile(path))
                    text = line.trim()
                    if text <> "" then m.items.push({title: left(text, 220)})
                end for
            end for
        end if
    end if
    content = CreateObject("roSGNode", "ContentNode")
    for each item in m.items
        label = item.title
        if item.action = "customAccent"
            accent = textValue(model.device.customAccent)
            if accent = "" then accent = "Preset"
            label += ": " + accent
        end if
        if item.action = "remoteSlot" then label += ": " + remoteSlotActionText(item.slot, resolveRemoteAction(model.device.remoteMap, item.context, item.slot))
        if item.key <> invalid then label += ": " + settingsValueText(settingsHubValue(model, item.scope, item.key), item.key)
        child = content.createChild("ContentNode")
        child.title = label
        action = m.choice <> invalid or item.page <> invalid or item.action <> invalid or item.values <> invalid
        child.addFields({pillAction: action})
    end for
    m.list.content = content
    if focused >= 0 and focused < m.items.count() then m.list.jumpToItem = focused
    updateRecommendationReason(focused)
    drawSettingsRail()
end sub

sub onSettingSelected(event as object)
    if not m.top.active or not m.list.isSameNode(event.getRoSGNode()) then return
    selectSetting(event.getData())
end sub

sub onSettingFocused(event as object)
    if not m.top.active or m.focusRegion <> "detail" then return
    index = event.getData()
    if index < 0 or index >= m.items.count() then return
    label = m.items[index].title
    updateRecommendationReason(index)
    if m.items[index].rec <> invalid
        rec = m.items[index].rec
        state = "Selected"
        if m.recommendUnchecked.doesExist(rec.id) then state = "Not selected"
        label = state + ", " + rec.title + ", currently " + rec.currentLabel + ", recommended " + rec.recommendedLabel + ". " + rec.reason
    end if
    if m.choice = invalid
        item = m.items[index]
        if item.key <> invalid then label += ", " + settingsValueText(settingsHubValue(m.top.model, item.scope, item.key), item.key)
    end if
    uiAnnounce(label)
end sub

sub selectSetting(index as integer)
    if not m.top.active then return
    if index < 0 or index >= m.items.count() then return
    item = m.items[index]
    ' Informational About/license/What's New rows are not choice editors.
    if m.choice = invalid and item.page = invalid and item.action = invalid and item.values = invalid then return
    if m.choice <> invalid and m.choice.action = "remoteSlot"
        choice = m.choice
        m.top.selection = userViewEvent({account: m.top.model.account, action: "setRemoteAction", context: choice.context, slot: choice.slot, value: item.value}, m.userSessionId)
        goBackSettings()
    else if m.choice <> invalid and (m.choice.action = "resetRemoteMapConfirm" or m.choice.action = "resetAppearanceConfirm")
        action = "resetRemoteMap"
        if m.choice.action = "resetAppearanceConfirm" then action = "resetAppearance"
        if item.value = "reset" then m.top.selection = userViewEvent({account: m.top.model.account, action: action}, m.userSessionId)
        goBackSettings()
    else if m.choice <> invalid
        choice = m.choice
        m.top.selection = userViewEvent({account: m.top.model.account, scope: choice.scope, key: choice.key, value: item.value}, m.userSessionId)
        goBackSettings()
    else if item.action = "connection"
        m.top.selection = userViewEvent({account: m.top.model.account, action: "connection"}, m.userSessionId)
    else if item.action = "profiles-manage" or item.action = "profiles-baseline" or item.action = "profiles-add" or item.action = "profiles-ask" or item.action = "refreshPermissions"
        m.top.selection = userViewEvent({account: m.top.model.account, action: item.action}, m.userSessionId)
    else if item.action = "profile-edit"
        m.top.selection = userViewEvent({account: m.top.model.account, action: item.action, profileId: item.profileId}, m.userSessionId)
    else if item.action = "customAccent"
        m.accentDialog = CreateObject("roSGNode", "StandardKeyboardDialog")
        m.accentDialogSession = m.userSessionId
        m.accentDialog.title = "Accent: 6 hex digits (empty = preset)"
        m.accentDialog.textEditBox.voiceEnabled = true
        m.accentDialog.text = textValue(m.top.model.device.customAccent)
        m.accentDialog.buttons = ["Save", "Cancel"]
        m.accentDialog.observeField("buttonSelected", "onAccentChoice")
        m.accentDialog.observeField("wasClosed", "onAccentClosed")
        m.top.getScene().dialog = m.accentDialog
    else if item.action = "recommendToggle"
        if m.recommendUnchecked.doesExist(item.rec.id)
            m.recommendUnchecked.delete(item.rec.id)
        else
            m.recommendUnchecked[item.rec.id] = true
        end if
        m.recommendNotice = ""
        renderSettings()
        m.list.jumpToItem = index
    else if item.action = "recommendApply"
        changes = []
        for each row in m.items
            if row.rec <> invalid
                if not m.recommendUnchecked.doesExist(row.rec.id) then changes.push({key: row.rec.key, value: row.rec.value})
            end if
        end for
        if changes.count() = 0
            m.recommendNotice = "Select at least one setting to apply."
            updateRecommendationReason(index)
            uiAnnounce(m.recommendNotice)
            return
        end if
        m.top.selection = userViewEvent({account: m.top.model.account, action: "applyRecommendations", changes: changes}, m.userSessionId)
    else if item.action = "searchOpen"
        openSettingsSearchKeyboard()
    else if item.action = "searchResult"
        openSettingsSearchResult(item.result, index)
    else if item.action = "about" or item.action = "whatsNew" or item.action = "licenses"
        m.stack.push({page: m.page, index: index})
        m.page = item.action
        renderSettings()
        m.list.jumpToItem = 0
    else if item.action = "markWhatsNew"
        m.top.selection = userViewEvent({account: m.top.model.account, action: "markWhatsNew", value: m.top.model.version}, m.userSessionId)
        goBackSettings()
    else if item.action = "resetRemoteMap" or item.action = "resetAppearance"
        m.stack.push({page: m.page, index: index})
        m.choice = {title: item.title + "?", action: item.action + "Confirm"}
        renderSettings()
        m.list.jumpToItem = 0
    else
        m.stack.push({page: m.page, index: index})
        if item.page <> invalid then m.page = item.page else m.choice = item
        renderSettings()
        m.list.jumpToItem = 0
    end if
end sub

sub openProfilesPage(focusId = "" as string)
    if not m.top.active or settingsHubRestricted(m.top.model) then return
    if m.top.model.profilesBaseline <> true then return
    m.page = "profiles"
    m.choice = invalid
    m.stack = [{page: "connection", index: 1}]
    renderSettings()
    m.focusRegion = "detail"
    selected = 0
    for i = 0 to m.items.count() - 1
        if m.items[i].profileId = focusId and focusId <> "" then selected = i
    end for
    m.list.jumpToItem = selected
    m.list.setFocus(true)
    drawSettingsRail()
end sub

sub onAccentChoice(event as object)
    if m.accentDialog = invalid then return
    if not m.accentDialog.isSameNode(event.getRoSGNode()) then return
    if event.getData() = 0
        value = ucase(m.accentDialog.text.trim())
        if not settingsHubChangeAllowed(m.top.model, "device", "customAccent", value)
            m.accentDialog.title = "Use exactly 6 hex digits, or leave empty"
            return
        end if
        m.top.selection = userViewEvent({account: m.top.model.account, scope: "device", key: "customAccent", value: value}, m.accentDialogSession)
    end if
    m.accentDialog.close = true
end sub

sub onAccentClosed(event as object)
    if m.accentDialog = invalid then return
    if not m.accentDialog.isSameNode(event.getRoSGNode()) then return
    m.accentDialog = invalid
    if m.top.active then m.list.setFocus(true)
end sub

sub goBackSettings()
    if m.stack.count() = 0
        if m.focusRegion = "detail" then focusSettingsRail() else m.top.closed = true
        return
    end if
    previous = m.stack.pop()
    m.page = previous.page
    m.choice = invalid
    ' Search results remember the rail row they were opened from.
    if previous.rail <> invalid
        m.railSelected = previous.rail
        m.railIndex = previous.rail
    end if
    renderSettings()
    m.list.jumpToItem = previous.index
    m.list.setFocus(true)
    m.focusRegion = "detail"
    drawSettingsRail()
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    return handleSettingsKey(key, press)
end function

function handleSettingsKey(key as string, press as boolean) as boolean
    if not m.top.active then return false
    ' Choosing Search Settings in the rail opens the keyboard straight away.
    if press and m.focusRegion = "rail" and (key = "OK" or key = "right") and m.railItems <> invalid
        if m.railIndex >= 0 and m.railIndex < m.railItems.count()
            if m.railItems[m.railIndex].page = "search"
                selectSettingsCategory(m.railIndex)
                if m.searchQuery = "" then openSettingsSearchKeyboard()
                return true
            end if
        end if
    end if
    if handleSettingsRailKey(key, press) then return true
    if press and (key = "back" or key = "left")
        goBackSettings()
        return true
    end if
    return false
end function

' --- Search Settings and Recommended Settings -------------------------------

sub resetSettingsTools()
    m.searchQuery = ""
    m.searchBefore = ""
    m.deviceProfile = invalid
    m.recommendUnchecked = {}
    m.recommendNotice = ""
end sub

function settingsSearchItems(model as object) as object
    items = []
    if m.searchQuery = ""
        items.push({title: "Search settings...", action: "searchOpen"})
        return items
    end if
    items.push({title: "Search: " + m.searchQuery + " (change)", action: "searchOpen"})
    results = settingsSearch(m.searchQuery, model)
    if results.count() = 0 then items.push({title: "No settings match " + chr(34) + m.searchQuery + chr(34) + "."})
    for each result in results
        where = result.pageTitle
        if result.key = invalid and result.action = invalid
            root = settingsSearchRootPage(result.page)
            where = "Settings"
            if root <> result.page then where = settingsSearchPageTitle(root)
        end if
        items.push({title: result.title + "  —  " + where, action: "searchResult", result: result})
    end for
    return items
end function

sub openSettingsSearchKeyboard()
    if m.searchDialog <> invalid or not m.top.active then return
    m.searchBefore = m.searchQuery
    m.searchDialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    m.searchDialogSession = m.userSessionId
    m.searchDialog.title = "Search Settings"
    m.searchDialog.textEditBox.voiceEnabled = true
    m.searchDialog.text = m.searchQuery
    m.searchDialog.buttons = ["Search", "Cancel"]
    m.searchDialog.observeField("text", "onSettingsSearchText")
    m.searchDialog.observeField("buttonSelected", "onSettingsSearchChoice")
    m.searchDialog.observeField("wasClosed", "onSettingsSearchClosed")
    m.top.getScene().dialog = m.searchDialog
end sub

' Live filtering: results behind the keyboard follow each keystroke.
sub onSettingsSearchText(event as object)
    if m.searchDialog = invalid or not m.searchDialog.isSameNode(event.getRoSGNode()) then return
    m.searchQuery = textValue(m.searchDialog.text)
    if m.page = "search" and m.choice = invalid then renderSettings()
end sub

sub onSettingsSearchChoice(event as object)
    if m.searchDialog = invalid or not m.searchDialog.isSameNode(event.getRoSGNode()) then return
    if event.getData() = 0
        m.searchQuery = textValue(m.searchDialog.text)
    else
        m.searchQuery = m.searchBefore
    end if
    m.searchDialog.close = true
end sub

sub onSettingsSearchClosed(event as object)
    if m.searchDialog = invalid or not m.searchDialog.isSameNode(event.getRoSGNode()) then return
    m.searchDialog = invalid
    if not m.top.active or m.searchDialogSession <> m.userSessionId then return
    if m.page <> "search" then return
    renderSettings()
    m.focusRegion = "detail"
    target = 0
    if m.items.count() > 1 and m.items[1].action = "searchResult" then target = 1
    m.list.jumpToItem = target
    m.list.setFocus(true)
    drawSettingsRail()
end sub

' Opens the page that owns a result and focuses its row. Back returns to the
' results, then to the rail.
sub openSettingsSearchResult(result as object, resultIndex as integer)
    if result = invalid then return
    model = m.top.model
    if not settingsSearchEntryAvailable(result, model) then return
    root = settingsSearchRootPage(result.page)
    railIndex = -1
    for r = 0 to m.railItems.count() - 1
        if m.railItems[r].page = root then railIndex = r
    end for
    if railIndex < 0 then return
    m.stack = [{page: m.page, index: resultIndex, rail: m.railSelected}]
    m.choice = invalid
    m.railSelected = railIndex
    m.railIndex = railIndex
    m.page = root
    if root <> result.page
        parentIndex = settingsSearchRowIndex(settingsHubEntries(root, model), {page: result.page})
        if parentIndex < 0 then parentIndex = 0
        m.stack.push({page: root, index: parentIndex})
        m.page = result.page
    end if
    renderSettings()
    target = 0
    if result.key <> invalid or result.action <> invalid
        target = settingsSearchRowIndex(m.items, result)
        if target < 0 then target = 0
    end if
    m.focusRegion = "detail"
    m.list.jumpToItem = target
    m.list.setFocus(true)
    drawSettingsRail()
end sub

function settingsRecommendationItems(model as object) as object
    if m.deviceProfile = invalid then m.deviceProfile = gatherDeviceProfile()
    items = []
    for each rec in deviceRecommendations(m.deviceProfile, model.device)
        if settingsHubChangeAllowed(model, "device", rec.key, rec.value)
            mark = "[x] "
            if m.recommendUnchecked.doesExist(rec.id) then mark = "[  ] "
            items.push({title: mark + rec.title + ":  " + rec.currentLabel + "  »  " + rec.recommendedLabel, action: "recommendToggle", rec: rec})
        end if
    end for
    if items.count() = 0 then return [{title: "This TV already uses the recommended settings."}]
    items.push({title: "Apply Selected", action: "recommendApply"})
    return items
end function

' The reason for the focused recommendation sits below the list; the
' confirmation after Apply replaces it.
sub updateRecommendationReason(index as integer)
    if m.reason = invalid then return
    m.reason.visible = m.page = "recommended" and m.choice = invalid
    if not m.reason.visible then return
    text = m.recommendNotice
    if m.focusRegion = "detail" and index >= 0 and index < m.items.count()
        if m.items[index].rec <> invalid
            if text <> "" then text += " "
            text += "Why: " + m.items[index].rec.reason
        end if
    end if
    m.reason.text = text
end sub

' Called by the Scene after an Apply Selected request is saved (count > 0)
' or rejected (0).
function recommendationsApplied(count as dynamic) as boolean
    if type(count) <> "Integer" and type(count) <> "roInt" and type(count) <> "roInteger" then count = 0
    if count = 1
        m.recommendNotice = "Applied 1 recommended setting."
    else if count > 1
        m.recommendNotice = "Applied " + count.toStr() + " recommended settings."
    else
        m.recommendNotice = "Could not save the recommended settings. Nothing was changed."
    end if
    m.recommendUnchecked = {}
    if m.top.active and m.page = "recommended"
        renderSettings()
        m.list.jumpToItem = 0
        updateRecommendationReason(-1)
        uiAnnounce(m.recommendNotice)
    end if
    return true
end function
