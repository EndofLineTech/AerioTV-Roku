' Work on a long list grows with the list and no faster. Each job is timed at one size and at four
' times that size, on the same machine a moment apart, so a slow machine changes nothing. Four times
' the data takes about four times as long; a loop inside a loop takes sixteen. The limit is five.
' See docs/Performance.md.

sub main()
    grows("reading an M3U", 400, playlistOf, sub(body as object)
        if m3uParsePlaylist(body.text).channels.count() <> body.size then stop
    end sub)
    grows("reading an XMLTV guide", 100, guideOf, sub(guide as object)
        state = xmltvWindowState(guide.start, guide.start + 10800, guide.allowed)
        for each chunk in guide.chunks
            xmltvConsumeChunk(state, chunk)
        end for
        if state.error <> "" or state.count <> guide.size then print "FAIL: "; state.error; state.count : stop
    end sub)
    grows("reading Dispatcharr's channels", 500, channelRowsOf, sub(list as object)
        for each raw in list.rows
            if normalizeChannel(raw) = invalid then stop
        end for
    end sub)
    grows("matching channels to the guide", 200, channelsOf, sub(list as object)
        bindChannelGuide(list.channels, list.guide)
        if list.channels[list.size - 1].epgKey <> "station." + list.size.toStr() then stop
    end sub)
    grows("filtering channels to a group", 1000, channelsOf, sub(list as object)
        if filterChannels(list.channels, "group:1", {}).count() <> list.size / 2 then stop
    end sub)
    print "ALL TESTS PASSED"
end sub

sub grows(what as string, size as integer, build as function, job as function)
    small = build(size)
    large = build(size * 4)
    ' Once unmeasured, so neither size pays for a cold start.
    job(small)
    for attempt = 1 to 3
        one = spent(job, small)
        four = spent(job, large)
        ' A job that did no work would pass anything.
        if one < 5 or four <= one then print "FAIL: "; what; " was too quick to measure: "; one; " ms and "; four; " ms" : stop
        ratio = four / one
        print what; ": "; size; " in "; one; " ms, "; size * 4; " in "; four; " ms"
        if ratio <= 5 then return
        ' A busy machine can spoil one run, so a near miss is timed again. This far out is no accident.
        if ratio > 10 then exit for
    end for
    print "FAIL: "; what; " takes "; ratio; " times as long for four times the data" : stop
end sub

function spent(job as function, input as object) as integer
    clock = CreateObject("roTimespan")
    clock.mark()
    job(input)
    return clock.totalMilliseconds()
end function

' ---- The lists ----

' The shortest lines the reader takes: this interpreter is slow on each line, and long lines would
' hide work that grows with the list.
function playlistOf(size as integer) as object
    lines = ["#EXTM3U"]
    for i = 1 to size
        n = i.toStr()
        lines.push("#EXTINF:-1,Channel " + n)
        lines.push("http://a.test/" + n)
    end for
    return {size: size, text: lines.join(chr(10))}
end function

' In pieces, as the guide is read from a file.
function guideOf(size as integer) as object
    allowed = guideDictionary()
    chunks = []
    chunk = "<tv>"
    for i = 1 to size
        key = "station." + (i mod 40).toStr()
        allowed[key] = true
        chunk += "<programme start=""20260923183000 +0000"" stop=""20260923190000 +0000"" channel=""" + key + """><title lang=""en"">Show " + i.toStr() + "</title><desc>A synopsis long enough to look real.</desc><category>News</category></programme>"
        if i mod 25 = 0
            chunks.push(chunk)
            chunk = ""
        end if
    end for
    chunks.push(chunk + "</tv>")
    return {size: size, start: guideEpoch("2026-09-23T18:00:00Z"), allowed: allowed, chunks: chunks}
end function

function channelRowsOf(size as integer) as object
    rows = []
    for i = 1 to size
        rows.push({id: i, uuid: "uuid-" + i.toStr(), name: "Channel " + i.toStr(), channel_number: i, channel_group_id: i mod 40, tvg_id: "station." + i.toStr()})
    end for
    return {size: size, rows: rows}
end function

function channelsOf(size as integer) as object
    channels = []
    guide = []
    for i = 1 to size
        n = i.toStr()
        channels.push({uuid: "uuid-" + n, groupId: (i mod 2).toStr(), tvgId: "", epgId: n, epgKey: ""})
        guide.push({id: i, tvg_id: "station." + n})
    end for
    return {size: size, channels: channels, guide: guide}
end function
