' Rules for the Library's letter rail over a library too big to hold: which letter a pick lands on,
' where a letter starts in a server's own name order, and how the part on screen meets its rows.

' How many titles a page of the playlist holds while a letter is looked for and read around.
function msLetterPage() as integer
    return 60
end function

' The first character of a name as a server files it. By character code capitals come before small
' letters. A server that sorts as people do (mixed) files small letters with capitals and skips
' marks and accents, so those say nothing about where the name stands: 0.
function msNameCode(name as string, mixed as boolean) as integer
    if name = "" then return 0
    code = asc(left(name, 1))
    if not mixed then return code
    if code >= 97 and code <= 122 then return code - 32
    if (code >= 65 and code <= 90) or (code >= 48 and code <= 57) then return code
    return 0
end function

' Whether names listed A to Z are in order, by character code or as people sort (mixed).
function msNamesInOrder(names as object, mixed as boolean) as boolean
    last = 0
    for each name in names
        code = msNameCode(name, mixed)
        if code > 0
            if code < last then return false
            last = code
        end if
    end for
    return true
end function

' The last name on a page that says where the page stands, or "".
function msPageEnd(names as object, mixed as boolean) as string
    for i = names.count() - 1 to 0 step -1
        if msNameCode(names[i], mixed) > 0 then return names[i]
    end for
    return ""
end function

' Whether a name is at or past the edge, in the order the list is read.
function msPastEdge(code as integer, edge as integer, down as boolean) as boolean
    if code = 0 then return false
    if down then return code < edge
    return code >= edge
end function

' The edge a letter starts at: its own code, or the next one when read Z to A. "#" comes below "A".
function msLetterEdge(letter as integer, down as boolean) as integer
    if letter < 65
        if down then return 65
        return 1
    end if
    if down then return letter + 1
    return letter
end function

' About how far into a library a name comes, 0 to 1. Rough shares of film titles by first letter,
' used only to choose which page to look at next, never to decide where a letter is.
function msNameGuess(name as string) as float
    shares = [3.0, 7.5, 7.5, 7.5, 6.5, 3.0, 4.5, 4.0, 5.0, 4.0, 3.0, 3.0, 6.0, 7.0, 3.5, 2.5, 5.0, 0.4, 4.5, 9.5, 12.0, 1.5, 2.0, 4.0, 0.4, 1.2, 1.3]
    text = ucase(left(name, 2))
    if text = "" then return 0.0
    at = asc(left(text, 1)) - 64
    if at > 26 then return 1.0
    inside = 0.0
    if at < 0 then at = 0
    if at > 0 and len(text) > 1
        second = asc(right(text, 1)) - 65
        if second > 0 and second < 26 then inside = second / 26.0
    end if
    before = 0.0
    total = 0.0
    for i = 0 to 26
        if i < at then before += shares[i]
        total += shares[i]
    end for
    return (before + inside * shares[at]) / total
end function

' The next page to look at between two whose places are known. Two guesses
' close in on it; after them the middle is surer.
function msNextLook(low as object, high as object, wanted as float, looks as integer) as integer
    room = high.page - low.page
    middle = low.page + room \ 2
    if looks > 1 or high.guess = low.guess then return middle
    at = low.page + cint(room * (wanted - low.guess) / (high.guess - low.guess))
    if at <= low.page then at = low.page + 1
    if at >= high.page then at = high.page - 1
    return at
end function

' The rail letter a listed title stands under, as a code: 65 to 90, 0 for "#" before "A", and -1 for
' names filed after "Z", which no letter leads to.
function msRailCode(title as string) as integer
    code = asc(left(lcase(title).trim() + " ", 1))
    if code > 122 then return -1
    if code < 97 then return 0
    return code - 32
end function

function msRailLetter(code as integer) as string
    if code < 65 then return "#"
    return chr(code)
end function

' Which letter a pick lands on. ahead and behind are the letters on either side of where the picked
' one would start, one of each per source. A letter with no titles gives way to the next that has
' some, else to the one before, as on Android. again = that letter starts somewhere else.
function msLetterChoice(letter as integer, ahead as object, behind as object, down as boolean) as object
    following = 999
    before = -1
    for each code in ahead
        if code = letter then return {code: letter, again: false}
    end for
    for each list in [ahead, behind]
        for each code in list
            if code > letter and code < following then following = code
            if code < letter and code > before then before = code
        end for
    end for
    ' Read A to Z the next letter is already ahead; read Z to A the one before is.
    if following < 999 then return {code: following, again: down}
    if before >= 0 then return {code: before, again: not down}
    return {code: letter, again: false}
end function

' Where a pick lands among the titles shown, or -1 when they cannot tell. above and below say
' whether the library goes on past either end.
function msLetterSpot(cards as object, letter as string, above as boolean, below as boolean) as integer
    at = msLetterIndex(cards, letter)
    if at > 0 or (at = 0 and not above) then return at
    if above or below then return -1
    ahead = []
    for each card in cards
        code = msRailCode(card.title)
        if code >= 0 then ahead.push(code)
    end for
    wanted = 0
    if letter <> "#" then wanted = asc(letter)
    return msLetterIndex(cards, msRailLetter(msLetterChoice(wanted, ahead, [], false).code))
end function

function msCardIndex(cards as object, key as string) as integer
    for i = 0 to cards.count() - 1
        if cards[i].key = key then return i
    end for
    return -1
end function

' How many titles at the top to keep back so the title that led the grid keeps its column while more
' are put above it. None once the top is reached.
function msWindowSkip(cards as object, topKey as string, above as boolean, columns = 7 as integer) as integer
    if not above then return 0
    at = msCardIndex(cards, topKey)
    if at < 0 then return 0
    return at mod columns
end function

' The part before the window is read away from it, so it goes in reversed.
function msWindowCards(prev as object, following as object) as object
    out = []
    for i = prev.count() - 1 to 0 step -1
        out.push(prev[i])
    end for
    out.append(following)
    return out
end function

' The other title order.
function msOppositeSort(sort as string) as string
    if sort = "titleDesc" then return "titleAsc"
    return "titleDesc"
end function
