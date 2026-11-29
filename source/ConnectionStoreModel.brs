' Non-secret roster only. Keys live in separate registry values and provider
' passwords live on Dispatcharr, never in connectionsV1 or settingsV1.
function defaultConnectionStore() as object
    return {schema: 1, selected: "", entries: []}
end function

function connectionHasProfileSelection(entry as object) as boolean
    if textValue(entry.profileId) <> "" then return true
    if type(entry.channelProfileIds) = "roArray" then return entry.channelProfileIds.count() > 0
    return false
end function

' Only a genuinely empty first-run roster gets onboarding. A newer/corrupt
' roster must reach setup's recovery message rather than look like a new install.
function connectionWelcomeNeeded(store as object) as boolean
    return store.readOnly <> true and store.schema = 1 and store.entries.count() = 0
end function

function connectionRegistryKey(id as string) as string
    if not CreateObject("roRegex", "^[A-Za-z0-9-]{1,40}$", "").isMatch(id) then return ""
    return "connKey_" + id
end function

' Direct Xtream secrets stay separate from connectionsV1 and are bound to the
' saved server URL so a changed endpoint can never inherit old credentials.
function connectionXtreamCredentialsKey(id as string) as string
    if not CreateObject("roRegex", "^[A-Za-z0-9-]{1,40}$", "").isMatch(id) then return ""
    return "connXC_" + id
end function

function storedXtreamCredentials(registry as object, entry as object) as object
    empty = {username: "", password: ""}
    if entry = invalid or entry.provider <> "xtream" or entry.rememberXtream <> true then return empty
    key = connectionXtreamCredentialsKey(entry.id)
    if key = "" then return empty
    raw = registry.read(key)
    if raw = "" then return empty
    saved = ParseJson(raw)
    if type(saved) <> "roAssociativeArray" or saved.schema <> 1 or saved.url <> entry.url then return empty
    username = textValue(saved.username)
    password = textValue(saved.password)
    if username = "" or password = "" or len(username) > 64 or len(password) > 64 then return empty
    printable = CreateObject("roRegex", "^[\x21-\x7E]{1,64}$", "")
    if not printable.isMatch(username) or not printable.isMatch(password) then return empty
    return {username: username, password: password}
end function

function saveXtreamCredentials(registry as object, entry as object, username as string, password as string) as boolean
    if entry = invalid or entry.provider <> "xtream" or entry.rememberXtream <> true or entry.url = "" then return false
    if username = "" or password = "" or len(username) > 64 or len(password) > 64 then return false
    printable = CreateObject("roRegex", "^[\x21-\x7E]{1,64}$", "")
    if not printable.isMatch(username) or not printable.isMatch(password) then return false
    key = connectionXtreamCredentialsKey(entry.id)
    if key = "" then return false
    previous = registry.read(key)
    serialized = FormatJson({schema: 1, url: entry.url, username: username, password: password})
    if not registry.write(key, serialized) then return false
    if registry.flush() then return true
    if previous = "" then registry.delete(key) else registry.write(key, previous)
    registry.flush()
    return false
end function

function deleteStoredXtreamCredentials(registry as object, entry as object) as boolean
    if entry = invalid then return false
    key = connectionXtreamCredentialsKey(entry.id)
    if key = "" then return false
    removed = true
    if registry.read(key) <> "" then removed = registry.delete(key)
    return registry.flush() and removed
end function

function connectionNameValid(name as string) as boolean
    if name = "" or len(name) > 48 then return false
    return not CreateObject("roRegex", "[\x00-\x1F<>]", "").isMatch(name)
end function

function normalizeConnectionEntry(raw as dynamic) as dynamic
    if type(raw) <> "roAssociativeArray" then return invalid
    id = textValue(raw.id)
    if connectionRegistryKey(id) = "" then return invalid
    name = textValue(raw.name)
    if not connectionNameValid(name) then return invalid
    if raw.provider <> "dispatcharr" and raw.provider <> "m3u" and raw.provider <> "xtream" then return invalid
    url = textValue(raw.url)
    if len(url) > 256 then return invalid
    if url <> "" and normalizeBaseUrl(url) = "" then return invalid
    storedUrl = normalizeBaseUrl(url)
    if raw.provider = "m3u" then storedUrl = url
    epgUrl = textValue(raw.epgUrl)
    if len(epgUrl) > 256 then return invalid
    normalizedEpgUrl = normalizeBaseUrl(epgUrl)
    if epgUrl <> "" and normalizedEpgUrl = "" then return invalid
    ' An explicit Xtream XMLTV feed is an endpoint, not a server base.
    if raw.provider = "xtream" then normalizedEpgUrl = epgUrl.trim()
    localUrl = textValue(raw.localUrl)
    if len(localUrl) > 256 then return invalid
    if localUrl <> "" and normalizeBaseUrl(localUrl) = "" then return invalid
    agent = textValue(raw.userAgent)
    if len(agent) > 80 or CreateObject("roRegex", "[\x00-\x1F]", "").isMatch(agent) then return invalid
    if agent <> "" and dispatcharrUserAgent(agent) <> agent then return invalid
    referer = textValue(raw.referer)
    if raw.provider <> "m3u" then referer = ""
    if len(referer) > 256 then return invalid
    if referer <> ""
        if normalizeBaseUrl(referer) <> referer or urlOrigin(referer) <> referer then return invalid
    end if
    mode = textValue(raw.authMode)
    mode = dispatcharrHeaderMode(mode)
    accountId = textValue(raw.accountId)
    if not CreateObject("roRegex", "^[1-9][0-9]{0,9}$", "").isMatch(accountId) then accountId = ""
    profileId = textValue(raw.profileId)
    if not CreateObject("roRegex", "^[1-9][0-9]{0,9}$", "").isMatch(profileId) then profileId = ""
    ids = []
    if raw.channelProfileIds <> invalid
        if type(raw.channelProfileIds) <> "roArray" then return invalid
        for each profileValue in raw.channelProfileIds
            value = textValue(profileValue)
            if not CreateObject("roRegex", "^[1-9][0-9]{0,9}$", "").isMatch(value) then return invalid
            ids.push(value)
        end for
    end if
    days = 7
    if raw.guideDays <> invalid
        if GetInterface(raw.guideDays, "ifInt") = invalid then return invalid
        if raw.guideDays < 0 or raw.guideDays > 14 then return invalid
        days = raw.guideDays
    end if
    offset = 0
    if raw.catchupOffsetMinutes <> invalid
        if GetInterface(raw.catchupOffsetMinutes, "ifInt") = invalid then return invalid
        offset = raw.catchupOffsetMinutes
    end if
    sourceDigest = textValue(raw.sourceDigest)
    if sourceDigest <> "" and not CreateObject("roRegex", "^[0-9a-f]{64}$", "").isMatch(sourceDigest) then return invalid
    return {
        id: id, name: name, provider: raw.provider, url: storedUrl
        epgUrl: normalizedEpgUrl
        localUrl: normalizeBaseUrl(localUrl), userAgent: agent, referer: referer, authMode: mode
        accountId: accountId, profileId: profileId, remember: raw.remember = true and raw.provider = "dispatcharr"
        channelProfileIds: ids, guideDays: days, catchupOffsetMinutes: offset, vodEnabled: raw.vodEnabled <> false
        accountUsername: textValue(raw.accountUsername), sourceDigest: sourceDigest, sessionUrl: raw.sessionUrl = true and raw.provider = "m3u"
        rememberXtream: raw.rememberXtream <> false and raw.provider = "xtream"
    }
end function

function normalizeConnectionStore(raw as dynamic) as object
    ' This path is reached only for a non-empty saved roster. Malformed JSON or
    ' an unexpected root is not a new install: preserve the original registry
    ' value rather than showing Welcome and allowing an Add to overwrite it.
    if type(raw) <> "roAssociativeArray" then return {schema: 1, selected: "", entries: [], readOnly: true}
    if raw.schema <> 1 then return {schema: textValue(raw.schema).toInt(), selected: "", entries: [], readOnly: true}
    if type(raw.entries) <> "roArray" then return {schema: 1, selected: "", entries: [], readOnly: true}
    if raw.entries.count() > 4 then return {schema: 1, selected: "", entries: [], readOnly: true}
    result = defaultConnectionStore()
    ids = {}
    for each candidate in raw.entries
        entry = normalizeConnectionEntry(candidate)
        if entry = invalid then return {schema: 1, selected: "", entries: [], readOnly: true}
        if ids.doesExist(entry.id) then return {schema: 1, selected: "", entries: [], readOnly: true}
        result.entries.push(entry)
        ids[entry.id] = true
    end for
    result.selected = textValue(raw.selected)
    if result.entries.count() > 0 and not ids.doesExist(result.selected) then result.selected = result.entries[0].id
    return result
end function

function loadConnectionStore(registry as object) as object
    saved = registry.read("connectionsV1")
    if saved <> "" then return normalizeConnectionStore(ParseJson(saved))
    legacyUrl = normalizeBaseUrl(registry.read("serverUrl"))
    if legacyUrl = "" then return defaultConnectionStore()
    entry = normalizeConnectionEntry({id: "legacy", name: "Main", provider: "dispatcharr", url: legacyUrl, remember: loadRememberPolicy(registry)})
    return {schema: 1, selected: "legacy", entries: [entry]}
end function

function saveConnectionStore(registry as object, store as object) as boolean
    if store.readOnly = true or store.schema <> 1 then return false
    cleaned = normalizeConnectionStore(store)
    if cleaned.readOnly = true or cleaned.entries.count() <> store.entries.count() then return false
    serialized = FormatJson(cleaned)
    if preferenceByteBudget(serialized) > 5000 then return false
    previous = registry.read("connectionsV1")
    if not registry.write("connectionsV1", serialized) then return false
    if registry.flush() then return true
    if previous = "" then registry.delete("connectionsV1") else registry.write("connectionsV1", previous)
    registry.flush()
    return false
end function

function connectionStoreEntry(store as object, id as string) as dynamic
    for each entry in store.entries
        if entry.id = id then return entry
    end for
    return invalid
end function

function connectionStoreSelect(store as object, id as string) as dynamic
    if connectionStoreEntry(store, id) = invalid then return invalid
    result = copyJson(store)
    result.selected = id
    return result
end function

function connectionStoreAdd(store as object, id as string, name as string, provider = "dispatcharr" as string) as dynamic
    if store.readOnly = true or store.entries.count() >= 4 or connectionStoreEntry(store, id) <> invalid then return invalid
    entry = normalizeConnectionEntry({id: id, name: name, provider: provider, url: "", remember: provider = "dispatcharr", rememberXtream: provider = "xtream"})
    if entry = invalid then return invalid
    result = copyJson(store)
    result.entries.push(entry)
    result.selected = id
    return result
end function

function connectionStoreRename(store as object, id as string, name as string) as dynamic
    name = name.trim()
    if not connectionNameValid(name) or connectionStoreEntry(store, id) = invalid then return invalid
    result = copyJson(store)
    for each entry in result.entries
        if entry.id = id then entry.name = name
    end for
    return result
end function

function connectionStoreUpdate(store as object, id as string, patch as object) as dynamic
    previous = connectionStoreEntry(store, id)
    if previous = invalid or store.readOnly = true then return invalid
    ' Patch a fresh case-insensitive row, not the native case-sensitive JSON
    ' copy. Merging a normalized row back into that copy can leave the old
    ' camel-case key beside the replacement and read the old choice on Save.
    entry = normalizeConnectionEntry(previous)
    if entry = invalid then return invalid
    result = copyJson(store)
    for i = 0 to result.entries.count() - 1
        if result.entries[i].id = id
            for each key in ["url", "epgUrl", "localUrl", "userAgent", "referer", "authMode", "accountId", "profileId", "remember", "channelProfileIds", "guideDays", "catchupOffsetMinutes", "vodEnabled", "accountUsername", "sourceDigest", "sessionUrl", "rememberXtream"]
                if patch.doesExist(key) then entry[key] = patch[key]
            end for
            if patch.doesExist("profileId") and not patch.doesExist("channelProfileIds") then entry.channelProfileIds = []
            if entry.url <> previous.url
                ' No key can belong to an empty first-run URL. Keep the new
                ' connection's Remember choice; changing a real server clears it.
                if previous.url <> "" then entry.remember = false
                entry.accountId = ""
                entry.profileId = ""
                entry.channelProfileIds = []
                entry.accountUsername = ""
                entry.sourceDigest = ""
                entry.sessionUrl = false
                entry.localUrl = ""
                entry.referer = ""
                if not patch.doesExist("epgUrl") then entry.epgUrl = ""
            end if
            normalized = normalizeConnectionEntry(entry)
            if normalized = invalid then return invalid
            result.entries[i] = normalized
            return result
        end if
    end for
    return invalid
end function

function connectionStoreMove(store as object, id as string, direction as integer) as dynamic
    if direction <> -1 and direction <> 1 then return invalid
    result = copyJson(store)
    for i = 0 to result.entries.count() - 1
        if result.entries[i].id = id
            target = i + direction
            if target < 0 or target >= result.entries.count() then return result
            other = result.entries[target]
            result.entries[target] = result.entries[i]
            result.entries[i] = other
            return result
        end if
    end for
    return invalid
end function

function connectionStoreRemove(store as object, id as string) as dynamic
    if connectionStoreEntry(store, id) = invalid then return invalid
    result = copyJson(store)
    kept = []
    for each entry in result.entries
        if entry.id <> id then kept.push(entry)
    end for
    result.entries = kept
    if result.selected = id
        result.selected = ""
        if kept.count() > 0 then result.selected = kept[0].id
    end if
    return result
end function

function connectionPreferenceIdentity(entry as object, accountId as string) as string
    if entry.provider = "m3u" and entry.sessionUrl = true and textValue(entry.sourceDigest) <> "" and accountId <> "" then return "m3u|" + entry.sourceDigest + "|" + accountId + "|" + entry.id
    if normalizeBaseUrl(entry.url) = "" or accountId = "" then return ""
    return entry.url + "|" + accountId + "|" + entry.id
end function
