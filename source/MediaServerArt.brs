' Art for the Browse tiles from TMDB: a studio's or network's logo, or a holiday collection's
' backdrop from its most popular movie. Rules only; MediaServerTask does the reading.
' TMDB's terms allow its images in apps that credit it, which the TMDB line on these screens does.

function msArtLogoBase() as string
    return "https://image.tmdb.org/t/p/w300"
end function

function msArtBackdropBase() as string
    return "https://image.tmdb.org/t/p/w780"
end function

' A studio's or network's logo drawn in white, as the other AerioTV apps draw them, through TMDB's own
' image filter (Roku can only darken a picture, not lighten it). Warner Bros. and ABC are solid shapes
' that would turn into a blank plate, so they keep their colors.
function msArtWhite(url as dynamic, key as string) as dynamic
    if type(url) <> "roString" and type(url) <> "String" then return url
    if left(key, 6) <> "brand:" or key = "brand:studio:174" or key = "brand:network:2" then return url
    plain = msArtLogoBase() + "/"
    if left(url, len(plain)) <> plain then return url
    return msArtLogoBase() + "_filter(duotone,ffffff,ffffff)/" + mid(url, len(plain) + 1)
end function

' The tile's key: "brand:studio:2", "brand:network:213" or "collection:christmas", else "".
function msArtKey(card as object, mediaKind as string) as string
    if card.kind = "collection" then return "collection:" + msText(card.ratingKey)
    if card.kind <> "brand" then return ""
    if mediaKind = "series" then return "brand:network:" + msText(card.ratingKey)
    return "brand:studio:" + msText(card.ratingKey)
end function

' What to ask TMDB for each tile not yet known: a logo path, or a collection's keyword names.
function msArtWanted(rows as object, mediaKind as string, known as object) as object
    out = []
    for each row in rows
        for each card in row.cards
            key = msArtKey(card, mediaKind)
            if key <> "" and not known.doesExist(key)
                if card.kind = "brand"
                    kind = "company"
                    if mediaKind = "series" then kind = "network"
                    out.push({key: key, path: "/" + kind + "/" + msText(card.ratingKey)})
                else
                    collection = msCollection(msText(card.ratingKey))
                    if collection <> invalid then out.push({key: key, keywords: collection.keywords})
                end if
            end if
        end for
    end for
    return out
end function

' TMDB's /company/{id} or /network/{id}: the logo, or "" when it has none.
function msArtLogoUrl(data as dynamic) as string
    path = msText(msMap(data).logo_path)
    if left(path, 1) <> "/" then return ""
    return msArtLogoBase() + path
end function

' The id of the keyword named exactly name in a /search/keyword answer, or "".
function msArtKeywordId(data as dynamic, name as string) as string
    for each item in msArray(msMap(data).results)
        if lcase(msText(msMap(item).name)) = lcase(name) then return msText(msMap(item).id)
    end for
    return ""
end function

' The /discover/movie query for any of the keyword ids, most popular first.
function msArtDiscoverQuery(ids as object) as string
    return "with_keywords=" + ids.join("%7C") + "&include_adult=false&sort_by=popularity.desc&page=1"
end function

' The first backdrop in a /discover/movie answer, or "".
function msArtBackdropUrl(data as dynamic) as string
    for each item in msArray(msMap(data).results)
        path = msText(msMap(item).backdrop_path)
        if left(path, 1) = "/" then return msArtBackdropBase() + path
    end for
    return ""
end function

' The rows with each tile's art as its picture. Copies, so the rows stay as they were.
function msArtApply(rows as object, art as object, mediaKind as string) as object
    out = []
    for each row in rows
        cards = []
        for each card in row.cards
            key = msArtKey(card, mediaKind)
            url = msArtWhite(art[key], key)
            if url <> invalid and url <> ""
                copy = {}
                copy.append(card)
                copy.poster = url
                card = copy
            end if
            cards.push(card)
        end for
        out.push({title: row.title, cards: cards})
    end for
    return out
end function

' TMDB's own line always; the line asking for a key only while none is set.
function msTmdbCredit(keySet as boolean) as string
    text = "This product uses the TMDB API but is not endorsed or certified by TMDB."
    if not keySet then text = text + chr(10) + "TMDB art is used only after saving a TMDB API key in Guide options > Guide settings > Optional TMDB artwork."
    return text
end function

' The credit sits under titles, never under a loading or empty message.
function msTmdbCreditShown(status as string, items as integer) as boolean
    return status = "" and items > 0
end function

' True when the pick over Library is the holiday in season, which its own lit pill clears.
function msSeasonPicked(listCard as dynamic, query as string, season as dynamic) as boolean
    if listCard = invalid or season = invalid then return false
    return listCard.kind = "collection" and listCard.ratingKey = season.id and query = listCard.title
end function

' ---- Cache: art for a studio or a holiday rarely changes, so it is kept on this Roku ----

function msArtCacheRead() as object
    section = msRegistrySection("AerioTVBrowseArt")
    out = {}
    for each key in section.getKeyList()
        out[key] = section.read(key)
    end for
    return out
end function

sub msArtCacheWrite(key as string, url as string)
    section = msRegistrySection("AerioTVBrowseArt")
    section.write(key, url)
    section.flush()
end sub
