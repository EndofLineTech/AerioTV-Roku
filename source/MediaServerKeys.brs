' Which server a title is on, and what the app calls "the media server". Shared by every media
' server screen and task.
'
' A title can be on Plex, Emby, Jellyfin and the playlist at once. A Plex key stays the bare rating
' key it always was (card.ratingKey). Any other server's key names its server, "emby-<server id>:<key>"
' or "jellyfin-<server id>:<key>", the form the other AerioTV apps use, and is kept in card.embyKey or
' card.jellyfinKey.

' The servers beside Plex, by name: the order copies and buttons go in, with Plex last.
function msOtherKinds() as object
    return ["Emby", "Jellyfin"]
end function

' The card field that holds a server's copy.
function msKeyField(kind as string) as string
    if kind = "Plex" then return "ratingKey"
    return lcase(kind) + "Key"
end function

function msServerTag(kind as string, serverId as string) as string
    return lcase(kind) + "-" + serverId
end function

function msServerKey(tag as string, key as string) as string
    if tag = "" or key = "" then return key
    return tag + ":" + key
end function

' The server a key belongs to: its tag, or "" for Plex.
function msKeyTag(key as string) as string
    if left(key, 5) <> "emby-" and left(key, 9) <> "jellyfin-" then return ""
    at = instr(1, key, ":")
    if at = 0 then return ""
    return left(key, at - 1)
end function

' The key as its own server knows it.
function msKeyId(key as string) as string
    tag = msKeyTag(key)
    if tag = "" then return key
    return mid(key, len(tag) + 2)
end function

' Whether a key names its server, so is not Plex's.
function msIsTaggedKey(key as dynamic) as boolean
    return msKeyTag(msText(key)) <> ""
end function

' "Plex", "Emby" or "Jellyfin", as buttons and messages name a key's server.
function msKeyLabel(key as string) as string
    tag = msKeyTag(key)
    if tag = "" then return "Plex"
    if left(tag, 5) = "emby-" then return "Emby"
    return "Jellyfin"
end function

' The first copy on a server other than Plex, or "".
function msTaggedKey(card as object) as string
    if msText(card.embyKey) <> "" then return msText(card.embyKey)
    return msText(card.jellyfinKey)
end function

' Every server copy a card is known to have, by server name.
function msCardKeys(card as object) as object
    out = []
    if msText(card.embyKey) <> "" then out.push(msText(card.embyKey))
    if msText(card.jellyfinKey) <> "" then out.push(msText(card.jellyfinKey))
    if msText(card.ratingKey) <> "" then out.push(msText(card.ratingKey))
    return out
end function

function msHasCopy(card as object) as boolean
    return msText(card.ratingKey) <> "" or msTaggedKey(card) <> ""
end function

' On a server: a copy is known, or the request server says it is there, whole or in part.
function msOnServer(card as object) as boolean
    status = msNumber(card.status)
    return status = 5 or status = 4 or msHasCopy(card)
end function

' Keeps a second listing's Emby and Jellyfin copies on the card already shown for the title. A title
' on several servers and not in the playlist is named and pictured by the first of them by name; its
' card keeps the key it has on a Plex home.
sub msTakeServerKeys(card as object, other as object)
    first = msText(card.embyKey) = ""
    after = msText(card.jellyfinKey) <> "" or msText(card.ratingKey) <> ""
    if first and msText(other.embyKey) <> ""
        card.embyKey = other.embyKey
        if after then msTakeNames(card, other)
        first = false
    end if
    if msText(card.jellyfinKey) = "" and msText(other.jellyfinKey) <> ""
        card.jellyfinKey = other.jellyfinKey
        if first and msText(card.ratingKey) <> "" then msTakeNames(card, other)
    end if
    if msIsTaggedKey(card.key) and msText(other.ratingKey) <> "" and msText(other.key) <> "" then card.key = other.key
    if msTrue(other.embyFav) then card.embyFav = true
end sub

sub msTakeNames(card as object, other as object)
    if msText(card.playlistId) <> "" then return
    for each name in ["title", "poster", "overview"]
        if card[name] <> invalid and msText(other[name]) <> "" then card[name] = other[name]
    end for
end sub

' ---- Names ----

' The server's name when one is set up, "Media Server" when several are; "Plex" until something is, so a
' Plex home and a new Roku read as they always did. Set from the sign-ins by msNamesUse.
function msNames() as object
    if m.msNames = invalid then return {name: "Plex", several: false, requests: "Plex", requestsNamed: false}
    return m.msNames
end function

function msServerName() as string
    return msNames().name
end function

function msRequestsName() as string
    return msNames().requests
end function

' ---- A server that did not answer ----

' With several servers, one that does not answer keeps the titles it last gave: they go back into
' the rows they were in, and a title still listed keeps the copy that server has. silent holds the
' tags of the servers that did not answer, "" for Plex.
function msKeepSilentRows(before as dynamic, now as object, silent as dynamic) as object
    if msArray(silent).count() = 0 then return now
    quiet = {}
    for each tag in silent
        quiet["t" + tag] = true
    end for
    out = []
    out.append(now)
    at = 0
    for each row in msArray(before)
        found = invalid
        for i = 0 to out.count() - 1
            if out[i].title = row.title
                found = out[i]
                at = i + 1
            end if
        end for
        kept = []
        for each card in msArray(row.cards)
            if msOnlySilent(card, quiet)
                same = invalid
                if found <> invalid then same = msSameCard(found.cards, card)
                if same = invalid then kept.push(card) else msTakeSilentKeys(same, card, quiet)
            else if found <> invalid
                same = msSameCard(found.cards, card)
                if same <> invalid then msTakeSilentKeys(same, card, quiet)
            end if
        end for
        if kept.count() > 0 and msServerRow(row.title)
            if found <> invalid
                found.cards.append(kept)
            else
                ' Back where it was, after the row it followed.
                rest = []
                while out.count() > at
                    rest.unshift(out.pop())
                end while
                out.push({title: row.title, cards: kept})
                out.append(rest)
                at++
            end if
        end if
    end for
    return out
end function

' The rows whose titles come from the media servers themselves.
function msServerRow(title as string) as boolean
    return title = "Continue Watching" or title = "Recommended for You" or title = "New in Your Library" or title = "Watchlist"
end function

function msOnlySilent(card as object, quiet as object) as boolean
    keys = msCardKeys(card)
    if keys.count() = 0 or msText(card.playlistId) <> "" then return false
    for each key in keys
        if quiet["t" + msKeyTag(key)] = invalid then return false
    end for
    return true
end function

function msSameCard(cards as object, wanted as object) as dynamic
    for each card in cards
        if card.key = wanted.key or (card.kind = wanted.kind and msSameTitle(card, wanted)) then return card
    end for
    return invalid
end function

sub msTakeSilentKeys(card as object, old as object, quiet as object)
    for each field in ["ratingKey", "embyKey", "jellyfinKey"]
        key = msText(old[field])
        if msText(card[field]) = "" and key <> "" and quiet["t" + msKeyTag(key)] <> invalid
            card[field] = key
            if msText(card.newTag) = "" then card.badge = msBadge(card)
        end if
    end for
end sub

' Whether a picture is the playlist server's own artwork, which takes the playlist's request headers.
function msPlaylistArt(url as string, base as string) as boolean
    root = lcase(base.trim())
    while right(root, 1) = "/"
        root = left(root, len(root) - 1)
    end while
    return root <> "" and left(lcase(url), len(root) + 9) = root + "/api/vod/"
end function
