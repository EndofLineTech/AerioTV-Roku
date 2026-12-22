' Browse tile art, read on MediaServerTask's thread. Each find is kept on this Roku and sent
' at once, so tiles fill in as it goes; a miss is not kept, so it is tried again next time.

function opBrowseArt(request as object) as object
    key = msText(request.tmdbKey).trim()
    found = {}
    missed = []
    if key = "" then return {ok: false, art: found, missed: missed}
    for each tile in msArray(request.tiles)
        if m.top.cancelRequested then exit for
        url = ""
        if tile.path <> invalid
            url = msArtLogoUrl(tmdbGet(key, tile.path, ""))
        else
            ids = []
            for each name in msArray(tile.keywords)
                id = msArtKeywordId(tmdbGet(key, "/search/keyword", "query=" + msEncode(name)), name)
                if id <> "" then ids.push(id)
            end for
            if ids.count() > 0 then url = msArtBackdropUrl(tmdbGet(key, "/discover/movie", msArtDiscoverQuery(ids)))
        end if
        if url = ""
            missed.push(tile.key)
        else
            found[tile.key] = url
            msArtCacheWrite(tile.key, url)
            piece = {}
            piece[tile.key] = url
            if not m.top.cancelRequested then m.top.partial = {art: piece, token: request.token}
        end if
    end for
    return {ok: true, art: found, missed: missed}
end function

' A v3 key goes in the address; a longer read token goes in the header.
function tmdbGet(key as string, path as string, query as string) as dynamic
    url = "https://api.themoviedb.org/3" + path + "?" + query
    headers = {"Accept": "application/json"}
    if CreateObject("roRegex", "^[A-Fa-f0-9]{32}$", "").isMatch(key)
        if query <> "" then url = url + "&"
        url = url + "api_key=" + msEncode(key)
    else
        headers["Authorization"] = "Bearer " + key
    end if
    response = msHttp("GET", url, headers, "", 10000)
    if response.status < 200 or response.status > 299 then return invalid
    return response.data
end function
