' Settings search. The index is hand-maintained: add a row here whenever a
' Settings row is added (tests/SettingsSearch.test.brs fails on a missing one).
' Each entry names the page it lives on and, for rows, the key/action/page
' that identifies the row there. Results honor the same gating as the rail.
function settingsSearchIndex() as object
    i = []
    ' Pages (rail categories and their sub-pages).
    i.push({title: "Connection", page: "connection", keywords: "server dispatcharr account playlist"})
    i.push({title: "Live TV", page: "live", keywords: "guide epg channels"})
    i.push({title: "Player", page: "player", keywords: "playback video audio"})
    i.push({title: "Movies & TV Shows", page: "movies", keywords: "vod library series"})
    i.push({title: "DVR", page: "dvr", keywords: "recordings record"})
    i.push({title: "Appearance", page: "appearance", keywords: "theme colors look"})
    i.push({title: "General", page: "general", keywords: "clock network"})
    i.push({title: "Recommended Settings", page: "recommended", keywords: "tuned for this tv suggest optimize recommend device"})
    i.push({title: "Remote control", page: "remote", keywords: "buttons keys remap"})
    i.push({title: "While watching", page: "remotePlayer", keywords: "remote buttons player keys"})
    i.push({title: "In the TV Guide", page: "remoteGuide", keywords: "remote buttons guide keys"})
    i.push({title: "About", page: "about", keywords: "version info"})
    i.push({title: "What's New", page: "whatsNew", keywords: "release notes changes"})
    i.push({title: "License notices", page: "licenses", keywords: "attribution legal open source"})
    i.push({title: "Profiles", page: "profiles", keywords: "users people who is watching"})
    i.push({title: "Account permissions", page: "permissions", keywords: "role capabilities access"})
    i.push({title: "Manage Profiles", page: "manage-profiles", keywords: "switch profile pin"})

    ' Connection.
    i.push({title: "Open connection settings (edit / forget / reconnect)", page: "connection", action: "connection", keywords: "server url sign out log out forget reconnect m3u xtream"})
    i.push({title: "Add Profile", page: "profiles", action: "profiles-add", keywords: "new user"})
    i.push({title: "Ask who is watching at launch", page: "profiles", action: "profiles-ask", keywords: "startup profile picker"})
    i.push({title: "Refresh permissions", page: "permissions", action: "refreshPermissions", keywords: "role reload"})

    ' Live TV.
    i.push({title: "Guide history days", page: "live", key: "historyDays", keywords: "past epg catch-up"})
    i.push({title: "Guide future days", page: "live", key: "futureDays", keywords: "ahead epg schedule"})
    i.push({title: "Channel sort", page: "live", key: "channelSort", keywords: "order number name"})
    i.push({title: "Guide density", page: "live", key: "guideDensity", keywords: "preview basic compact layout"})
    i.push({title: "Guide display scale", page: "live", key: "guideDisplayScale", keywords: "size zoom"})
    i.push({title: "Show channel logos", page: "live", key: "showLogos", keywords: "icons images"})
    i.push({title: "Show channel numbers", page: "live", key: "showNumbers"})
    i.push({title: "Show channel names", page: "live", key: "showNames"})
    i.push({title: "Program subtitles / taller Preview", page: "live", key: "showSubtitles", keywords: "episode title"})
    i.push({title: "Logo Size", page: "live", key: "channelLogoSize", keywords: "icons"})
    i.push({title: "Rounded Guide Logos", page: "live", key: "roundedGuideLogos", keywords: "corners"})
    i.push({title: "Rounded Program Cells", page: "live", key: "roundedProgramCells", keywords: "corners"})
    i.push({title: "Guide style", page: "live", key: "guideStyle", keywords: "classic broadcast look"})
    i.push({title: "Guide colors", page: "live", key: "guideColors", keywords: "theme studio"})

    ' Player.
    i.push({title: "Rewind & archive: Skip Back", page: "player", key: "archiveSkipBackSeconds", keywords: "catch-up seek jump"})
    i.push({title: "Rewind & archive: Skip Forward", page: "player", key: "archiveSkipForwardSeconds", keywords: "catch-up seek jump"})
    i.push({title: "In-progress recordings: Skip Back", page: "player", key: "recordingSkipBackSeconds", keywords: "dvr seek jump"})
    i.push({title: "In-progress recordings: Skip Forward", page: "player", key: "recordingSkipForwardSeconds", keywords: "dvr seek jump"})
    i.push({title: "Audio compatibility (next tune)", page: "player", key: "audioMode", keywords: "aac ac3 dolby surround passthrough sound"})
    i.push({title: "Dispatcharr live transport (next tune)", page: "player", key: "liveTransport", keywords: "hls mpeg-ts stream"})
    i.push({title: "Live startup retries (next tune)", page: "player", key: "liveStartupRetries", keywords: "buffering network"})
    i.push({title: "Radio Mode by Default (next tune)", page: "player", key: "radioDefault", keywords: "audio only music"})
    i.push({title: "Video scale", page: "player", key: "videoScale", keywords: "fit fill stretch zoom aspect"})
    i.push({title: "Recover frozen picture automatically", page: "player", key: "autoRecoverFrozen", keywords: "stuck freeze decoder"})

    ' Movies & TV Shows, DVR.
    i.push({title: "VOD libraries for this account", page: "movies", key: "vodEnabled", keywords: "movies series on demand"})
    i.push({title: "Optional TMDB VOD enrichment", page: "movies", key: "vodTmdbEnabled", keywords: "artwork metadata posters"})
    i.push({title: "Movies & TV Shows display scale", page: "movies", key: "vodDisplayScale", keywords: "size text zoom"})
    i.push({title: "DVR start early (minutes)", page: "dvr", key: "dvrPreRollMinutes", keywords: "padding pre-roll recording"})
    i.push({title: "DVR end late (minutes)", page: "dvr", key: "dvrPostRollMinutes", keywords: "padding post-roll recording"})

    ' Appearance.
    i.push({title: "Color theme", page: "appearance", key: "themePreset", keywords: "colour palette"})
    i.push({title: "Appearance mode", page: "appearance", key: "appearanceMode", keywords: "dark light"})
    i.push({title: "True Black Background", page: "appearance", key: "trueBlack", keywords: "oled dark"})
    i.push({title: "Custom accent (hex RGB)", page: "appearance", action: "customAccent", keywords: "color colour highlight"})
    i.push({title: "Panel style", page: "appearance", key: "panelStyle", keywords: "translucent solid"})
    i.push({title: "Text size", page: "appearance", key: "textSize", keywords: "font larger accessibility"})
    i.push({title: "Secondary text size", page: "appearance", key: "subtextSize", keywords: "font larger accessibility"})
    i.push({title: "Contrast", page: "appearance", key: "contrastMode", keywords: "high contrast accessibility"})
    i.push({title: "Reset appearance", page: "appearance", action: "resetAppearance", keywords: "defaults restore"})
    i.push({title: "Group navigation", page: "appearance", key: "groupLayout", keywords: "pills sidebar modal categories"})
    i.push({title: "Sidebar style", page: "appearance", key: "sidebarLayout", keywords: "shift overlay"})
    i.push({title: "Pop up info card on channel change", page: "appearance", key: "infoOnTune", keywords: "banner overlay"})
    i.push({title: "Show player logo", page: "appearance", key: "infoLogo", keywords: "info card"})
    i.push({title: "Show player channel", page: "appearance", key: "infoChannel", keywords: "info card"})
    i.push({title: "Show player title", page: "appearance", key: "infoTitle", keywords: "info card"})
    i.push({title: "Show player time and progress", page: "appearance", key: "infoTime", keywords: "info card clock"})
    i.push({title: "Show player description", page: "appearance", key: "infoDescription", keywords: "info card synopsis"})
    i.push({title: "Show player next program", page: "appearance", key: "infoNext", keywords: "info card up next"})
    i.push({title: "Show player remote hints", page: "appearance", key: "infoHints", keywords: "info card buttons help"})

    ' General.
    i.push({title: "Clock format", page: "general", key: "clockFormat", keywords: "12-hour 24-hour time"})
    i.push({title: "Startup behavior", page: "general", key: "startupBehavior", keywords: "launch autoplay resume"})
    i.push({title: "Network request timeout", page: "general", key: "networkTimeoutSeconds", keywords: "wi-fi slow connection"})
    i.push({title: "Active session refresh", page: "general", key: "refreshSeconds", keywords: "permissions interval"})
    i.push({title: "Audio Guide (screen reader)", page: "general", key: "audioGuide", keywords: "accessibility speech voice"})

    ' Remote control.
    i.push({title: "Play channels from the Guide in", page: "remote", key: "guideTuneInMini", keywords: "mini-player full screen"})
    i.push({title: "Reset remote controls", page: "remote", action: "resetRemoteMap", keywords: "buttons defaults restore"})
    for each context in [{page: "remotePlayer", name: "player", keywords: "remote button while watching"}, {page: "remoteGuide", name: "guide", keywords: "remote button guide"}]
        for each slot in remoteSlotEntries(context.name)
            i.push({title: slot.title + " button", page: context.page, action: "remoteSlot", slot: slot.slot, keywords: context.keywords})
        end for
    end for

    ' About.
    i.push({title: "License notices and third-party attribution", page: "about", action: "licenses", keywords: "legal open source"})
    i.push({title: "Mark this version read", page: "whatsNew", action: "markWhatsNew", keywords: "release notes dismiss"})
    i.push({title: "Manage Profiles", page: "manage-profiles", action: "profiles-manage", keywords: "switch profile pin"})
    return i
end function

function settingsSearchPageTitle(page as string) as string
    titles = {search: "Search Settings", connection: "Connection", live: "Live TV", player: "Player", movies: "Movies & TV Shows", dvr: "DVR", appearance: "Appearance", general: "General", recommended: "Recommended Settings", remote: "Remote control", remotePlayer: "While watching", remoteGuide: "In the TV Guide", about: "About", whatsNew: "What's New", licenses: "License notices", profiles: "Profiles", permissions: "Account permissions"}
    titles["manage-profiles"] = "Manage Profiles"
    if titles.doesExist(page) then return titles[page]
    return page
end function

' Rail category that owns a page.
function settingsSearchRootPage(page as string) as string
    if page = "remotePlayer" or page = "remoteGuide" then return "remote"
    if page = "profiles" or page = "permissions" then return "connection"
    if page = "whatsNew" or page = "licenses" then return "about"
    return page
end function

' The row that opens a sub-page from its root category matches by page or action.
function settingsSearchRowMatches(row as object, entry as object) as boolean
    if entry.key <> invalid then return row.key = entry.key
    if entry.action <> invalid
        if row.action <> entry.action then return false
        if entry.slot <> invalid then return row.slot = entry.slot
        return true
    end if
    return row.page = entry.page or row.action = entry.page
end function

' Index of the row for entry on page, or -1.
function settingsSearchRowIndex(rows as object, entry as object) as integer
    for r = 0 to rows.count() - 1
        if settingsSearchRowMatches(rows[r], entry) then return r
    end for
    return -1
end function

' True when the entry is reachable for this model: its rail category is shown
' and, for rows and sub-pages, the row exists on that page right now.
function settingsSearchEntryAvailable(entry as object, model as dynamic) as boolean
    root = settingsSearchRootPage(entry.page)
    if not settingsHubPageAllowed(model, entry.page) then return false
    found = false
    for each rail in settingsRailEntries(model)
        if rail.page = root then found = true
    end for
    if not found then return false
    if entry.page <> root
        if settingsSearchRowIndex(settingsHubEntries(root, model), {page: entry.page}) < 0 then return false
    end if
    if entry.key = invalid and entry.action = invalid then return true
    return settingsSearchRowIndex(settingsHubEntries(entry.page, model), entry) >= 0
end function

' Case-insensitive match on title, page name and keywords. Rank: title prefix,
' then a title word prefix, title substring, page name, keywords, and finally
' every query word found somewhere. Ties keep index order.
function settingsSearchRank(query as string, entries as object) as object
    q = lcase(query.trim())
    if q = "" then return []
    words = CreateObject("roRegex", "\s+", "").split(q)
    scored = []
    for each entry in entries
        title = lcase(entry.title)
        pageName = lcase(settingsSearchPageTitle(entry.page))
        keywords = ""
        if entry.keywords <> invalid then keywords = lcase(entry.keywords)
        score = -1
        if left(title, len(q)) = q
            score = 0
        else if instr(1, " " + title, " " + q) > 0
            score = 1
        else if instr(1, title, q) > 0
            score = 2
        else if instr(1, pageName, q) > 0
            score = 3
        else if instr(1, keywords, q) > 0
            score = 4
        else if words.count() > 1
            all = true
            haystack = title + " " + pageName + " " + keywords
            for each word in words
                if word <> "" and instr(1, haystack, word) = 0 then all = false
            end for
            if all then score = 5
        end if
        if score >= 0
            ' Stable insertion: after every entry with a lower or equal score.
            at = scored.count()
            while at > 0 and scored[at - 1].score > score
                at--
            end while
            item = {score: score, entry: entry}
            if at = scored.count()
                scored.push(item)
            else
                tail = []
                while scored.count() > at
                    tail.unshift(scored.pop())
                end while
                scored.push(item)
                scored.append(tail)
            end if
        end if
    end for
    result = []
    for each item in scored
        result.push(item.entry)
    end for
    return result
end function

' Ranked, gated results: {title, page, pageTitle, key, action, slot}.
function settingsSearch(query as string, model as dynamic, limit = 30 as integer) as object
    available = []
    for each entry in settingsSearchIndex()
        if settingsSearchEntryAvailable(entry, model) then available.push(entry)
    end for
    result = []
    for each entry in settingsSearchRank(query, available)
        if result.count() >= limit then exit for
        result.push({title: entry.title, page: entry.page, pageTitle: settingsSearchPageTitle(entry.page), key: entry.key, action: entry.action, slot: entry.slot})
    end for
    return result
end function
