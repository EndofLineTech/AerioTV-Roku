' Workloads that construct regexes per channel / per programme field (the cost being hunted).
' Prints "BENCH <name> <ms> <hash>": the hash covers the OUTPUT, so scripts/bench-regex.mjs can
' prove a baseline ref and the working tree produce the same results while timing differs.
function benchMix(hash as integer, text as string) as integer
    for i = 1 to len(text)
        hash = (hash * 31 + asc(mid(text, i, 1))) mod 1000003
    end for
    return hash
end function

' The hash covers every output's length plus every 53rd output in full, and is computed AFTER the
' timer stops so hashing never counts as workload time.
sub benchReport(name as string, elapsed as integer, outputs as object)
    hash = outputs.count()
    for i = 0 to outputs.count() - 1
        hash = (hash * 31 + len(outputs[i])) mod 1000003
        if i mod 53 = 0 then hash = benchMix(hash, outputs[i])
    end for
    print "BENCH " + name + " " + elapsed.toStr() + " " + hash.toStr()
end sub

sub main()
    clock = CreateObject("roTimespan")
    quote = chr(34)

    ' 1. Dispatcharr channel normalisation + logo ids, 2,000 channels (one validator regex each).
    channels = []
    for i = 0 to 1999
        channels.push({id: (i + 1).toStr(), uuid: "0b6f1c2e-" + right("0000" + i.toStr(), 4) + "-4a5b-9c8d-0123456789ab", name: "Channel " + i.toStr() + " HD", channel_number: (i + 1).toStr(), channel_group_id: (i mod 40).toStr(), tvg_id: "ch" + i.toStr() + ".us", epg_data_id: (i * 2).toStr(), logo_id: (i mod 5 + 1).toStr()})
    end for
    outputs = []
    clock.mark()
    for each raw in channels
        c = normalizeChannel(raw)
        c.logoUrl = "https://logos.example.test/logo/" + c.id + ".png"
        outputs.push(c.id + c.uuid + c.name + c.number + c.groupId + c.logoId + channelLogoCacheId(c) + channelLogoUrl(c.logoUrl))
    end for
    elapsed = clock.totalMilliseconds()
    benchReport("dispatcharr-normalize-2000", elapsed, outputs)

    ' 2. M3U playlist (1,500 channels).
    body = "#EXTM3U" + chr(10)
    for i = 0 to 1499
        body += "#EXTINF:-1 tvg-id=" + quote + "ch" + i.toStr() + ".us" + quote + " tvg-chno=" + quote + (i + 1).toStr() + quote + " group-title=" + quote + "Group " + (i mod 25).toStr() + quote + ",Channel " + i.toStr() + " HD" + chr(10)
        body += "http://panel.example.test:8080/live/user/pass/" + i.toStr() + ".ts" + chr(10)
    end for
    clock.mark()
    result = m3uParsePlaylist(body)
    elapsed = clock.totalMilliseconds()
    outputs = []
    for each c in result.channels
        outputs.push(c.id + c.name + c.number + c.groupId + c.tvgId + c.streamUrl)
    end for
    benchReport("m3u-parse-1500", elapsed, outputs)

    ' 3. XMLTV programme fields: titles/descriptions mostly contain no entity, a few do.
    fragments = []
    for i = 0 to 4999
        title = "Show " + (i mod 977).toStr()
        if i mod 50 = 0 then title = "News &amp; Weather " + i.toStr()
        fragments.push("<programme start=" + quote + "20260923133000 -0500" + quote + " stop=" + quote + "20260923140000 -0500" + quote + " channel=" + quote + "ch" + (i mod 300).toStr() + ".us" + quote + "><title lang=" + quote + "en" + quote + ">" + title + "</title><sub-title>Episode " + (i mod 24).toStr() + "</sub-title><desc>A short synopsis of the programme that is long enough to look like guide data.</desc><category>News</category></programme>")
    end for
    outputs = []
    clock.mark()
    for each fragment in fragments
        fields = xmltvFastFields(fragment)
        outputs.push(fields.title + "|" + fields.sub_title + "|" + fields.description + "|" + fields.categories[0])
    end for
    elapsed = clock.totalMilliseconds()
    benchReport("xmltv-fields-5000", elapsed, outputs)
end sub
