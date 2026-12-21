' The optional last step of setup: sign in to Plex, then find the request server without typing.
' Kept free of nodes so the tests can run every rule.

' "skip", "offer", or "finish" when another device already set the household up on a server.
function msSetupStep(role as string, configured as boolean, offered as boolean, householdServer as string) as string
    if role <> "admin" and role <> "user" then return "skip"
    if configured or offered then return "skip"
    if householdServer <> "" then return "finish"
    return "offer"
end function

function msSetupCopy(stepName as string, serverName as string) as object
    if stepName = "finish"
        buttons = ["Sign In to Plex", "Skip for Now"]
        return {title: "Sign in to finish", message: "Your home uses Plex on " + serverName + ". Sign in to finish.", buttons: buttons}
    end if
    return {title: "Movies and TV from your own servers", message: "Sign in to Plex, Emby or Jellyfin to watch your own libraries next to your playlist, and to request movies and shows. You can do this later in Settings.", buttons: ["Sign In to Plex", "Sign In to Emby", "Sign In to Jellyfin", "Skip for Now"]}
end function

function msSetupPinText(code as string) as string
    return "On a phone or computer, go to plex.tv/link and enter " + code
end function

function msEmbyCodeText(code as string) as string
    return "On a phone or computer, go to emby.media/pin and enter this code: " + code
end function

' "482913" to "482 913".
function msJellyfinCodeShown(code as string) as string
    if len(code) <> 6 then return code
    return left(code, 3) + " " + mid(code, 4)
end function

function msJellyfinCodeText(code as string) as string
    return "In a signed-in Jellyfin app, open Quick Connect from the user menu and enter " + msJellyfinCodeShown(code)
end function

' The last page: every server signed in to, the request server when Plex is one of them, and a way
' to sign in to the rest. names is {Plex, Emby, Jellyfin}, "" where not signed in. also lists the
' servers the last buttons are for.
function msSetupDoneCopy(names as object, seerrUrl as string) as object
    lines = []
    also = []
    for each kind in ["Plex", "Emby", "Jellyfin"]
        if msText(names[kind]) <> "" then lines.push(kind + ": " + names[kind]) else also.push(kind)
    end for
    copy = {title: "You're set up", message: lines.join(chr(10)) + chr(10) + "You can add a request server later in Settings.", buttons: ["Done"]}
    if msText(names.Plex) <> "" then copy = msSetupFoundCopy(lines.join(chr(10)), seerrUrl)
    for each kind in also
        copy.buttons.push("Also Sign In to " + kind)
    end for
    copy.also = also
    return copy
end function

function msSetupFoundCopy(servers as string, seerrUrl as string) as object
    if seerrUrl <> ""
        return {title: "You're set up", message: servers + chr(10) + "Request server found at " + seerrUrl + ". Use it to find and request movies and shows?", buttons: ["Use It", "Not Now"]}
    end if
    return {title: "You're set up", message: servers + chr(10) + "No request server found. You can add it later from your phone, or in Settings.", buttons: ["Done"]}
end function

' Only a home with two or more adult profiles is asked.
function msSetupAsksSameAccount(adults as integer) as boolean
    return adults >= 2
end function

' The answer covers every media server, so with one other than Plex it does not name Plex alone.
function msSetupSameAccountCopy(others = false as boolean) as object
    account = "Plex account"
    if others then account = "media server account"
    return {title: "Does everyone use the same " + account + "?", message: "Pick Each Profile Signs In if people here have their own " + account + "s.", buttons: ["Same Account", "Each Profile Signs In"]}
end function

' The host of an address. A plex.direct name carries its LAN address, which Seerr may share.
function msHostOf(address as string) as string
    text = address.trim()
    at = instr(1, text, "://")
    if at > 0 then text = mid(text, at + 3)
    for each mark in ["/", "?", "#"]
        cut = instr(1, text, mark)
        if cut > 0 then text = left(text, cut - 1)
    end for
    if instr(1, text, "@") > 0 then return ""
    if left(text, 1) = "["
        endAt = instr(1, text, "]")
        if endAt = 0 then return ""
        return left(text, endAt)
    end if
    colon = instr(1, text, ":")
    if colon > 0 then text = left(text, colon - 1)
    text = lcase(text)
    if right(text, 12) = ".plex.direct"
        dot = instr(1, text, ".")
        parts = left(text, dot - 1).split("-")
        if parts.count() = 4 then text = parts[0] + "." + parts[1] + "." + parts[2] + "." + parts[3]
    end if
    return text
end function

' Where to look, in order: the address another device uses, then the usual port on the Plex, the
' other media servers' (others, their addresses) and the playlist's hosts. Each address appears once.
function msSeerrCandidates(synced as string, plexUri as string, playlistUrl as string, others = [] as object) as object
    out = []
    seen = {}
    picks = [msSeerrAddress(synced)]
    origins = [plexUri]
    origins.append(others)
    origins.push(playlistUrl)
    for each origin in origins
        host = msHostOf(origin)
        if host <> "" then picks.push("http://" + host + ":5055")
    end for
    for each address in picks
        if address <> "" and seen[address] = invalid
            seen[address] = true
            out.push(address)
        end if
    end for
    return out
end function

' A Seerr or Overseerr answers /api/v1/status with its version.
function msLooksLikeSeerr(data as dynamic) as boolean
    if type(data) <> "roAssociativeArray" then return false
    return msText(data.version) <> ""
end function
