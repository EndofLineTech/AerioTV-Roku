sub main()
    assertEqual(chr(233), "é", "BrightScript emits Unicode code points")
    exactUtc = xmltvEpoch("20231114221500 +0000")
    assertEqual(GetInterface(exactUtc, "ifInt") <> invalid, true, "XMLTV epochs must remain integer; Float rounds native Unix timestamps")
    assertEqual(exactUtc, 1700000100, "UTC XMLTV timestamps retain exact seconds")
    start = guideEpoch("2026-09-23T18:00:00Z")
    assertEqual(xmltvEpoch("20260923133000 -0500"), guideEpoch("2026-09-23T18:30:00Z"), "XMLTV negative timezone offset")
    assertEqual(xmltvEpoch("20260923204500 +0230"), guideEpoch("2026-09-23T18:15:00Z"), "XMLTV positive timezone offset")
    assertEqual(xmltvEpoch("20260923183000"), invalid, "missing timezone rejected")
    assertEqual(xmltvEpoch("20260923183000 +2560"), invalid, "invalid timezone rejected")
    fast = xmltvFastFields("<programme><title lang=""en"">News &amp; Weather</title><desc>Caf&#xE9; updates</desc><category>News</category><new/><icon src=""https://example.test/icon.jpg""/></programme>")
    assertEqual(fast.title, "News & Weather", "named entity decoded without whole XML tree")
    assertEqual(fast.description, "Café updates", "hexadecimal Unicode entity decoded")
    assertEqual(fast.categories[0], "News", "XMLTV category retained")
    assertEqual(fast.is_new, true, "XMLTV new flag retained")
    assertEqual(fast.icon, "https://example.test/icon.jpg", "XMLTV icon URI retained only in volatile metadata")
    assertEqual(xmltvFastFields("<programme><title>Missing closing tag</programme>"), invalid, "malformed fragment needs native validation")
    ' An entity is decoded once: what comes out of it is text, never another entity.
    assertEqual(xmltvDecodedText("AT&amp;amp;T"), "AT&amp;T", "an escaped entity is decoded once")
    assertEqual(xmltvDecodedText("Use &amp;lt;i&amp;gt; here"), "Use &lt;i&gt; here", "escaped markup does not become markup")
    assertEqual(xmltvDecodedText("&#38;lt;i&#x26;gt;"), "&lt;i&gt;", "a numeric ampersand does not start an entity")
    assertEqual(xmltvDecodedText("&amp;#65;"), "&#65;", "an escaped numeric entity stays text")
    assertEqual(xmltvDecodedText("A & B &lt; C; D"), "A & B < C; D", "a lone ampersand before a later entity is kept")
    assertEqual(xmltvDecodedText("Q&"), "Q&", "an ampersand at the end is kept")
    assertEqual(xmltvDecodedText("&#65"), invalid, "an unfinished numeric entity needs the native validator")
    allowed = guideDictionary()
    allowed["station.alpha"] = true
    parser = function(fragment as string) as object
        return {title: "News & Weather", description: "Local updates", categories: ["News"], is_new: true, icon: "https://example.test/icon.jpg"}
    end function
    state = xmltvWindowState(start, start + 10800, allowed, parser)
    fragment = "<programme start=""20260923133000 -0500"" stop=""20260923140000 -0500"" channel=""station.alpha""><title lang=""en"">News &amp; Weather</title><desc>Local updates</desc><category>News</category><new/><icon src=""https://example.test/icon.jpg""/></programme>"
    ' Split inside the first programme attribute, then complete it.
    xmltvConsumeChunk(state, "<tv>" + left(fragment, 62))
    xmltvConsumeChunk(state, mid(fragment, 63) + "</tv>")
    assertEqual(state.error, "", "chunked programme parsed")
    assertEqual(state.count, 1, "one permitted programme indexed")
    assertEqual(state.index["station.alpha"][0].title, "News & Weather", "parsed title mapped")
    assertEqual(state.index["station.alpha"][0].startsAt, start + 1800, "XMLTV timezone converted to UTC")
    assertEqual(state.index["station.alpha"][0].id, "station.alpha-" + (start + 1800).toStr(), "stable reminder identity without provider URL")
    assertEqual(state.index["station.alpha"][0].categories[0], "News", "category retained")
    assertEqual(state.index["station.alpha"][0].is_new, true, "new badge retained")
    assertEqual(state.index["station.alpha"][0].poster, "https://example.test/icon.jpg", "program artwork retained only in volatile response")
    assertEqual(len(state.tail) <= 9, true, "no raw programme retained after completed record")
    xmltvConsumeChunk(state, "<programme start=""20260923133000 -0500"" stop=""20260923140000 -0500"" channel=""foreign""><title>Ignore</title></programme>")
    assertEqual(state.count, 1, "other account/channel not indexed")
    xmltvConsumeChunk(state, "<programme start=""20260922133000 -0500"" stop=""20260922140000 -0500"" channel=""station.alpha""><title>Old</title></programme>")
    assertEqual(state.count, 1, "outside requested window not indexed")
    testEncodedChannelIds(start)
    bad = xmltvWindowState(start, start + 10800, allowed)
    xmltvConsumeChunk(bad, "<programme " + string(17000, "X"))
    assertEqual(bad.error <> "", true, "oversized record fails within bounded buffer")
    print "ALL TESTS PASSED"
end sub

sub testEncodedChannelIds(start as integer)
    times = "start=""20260923133000 -0500"" stop=""20260923140000 -0500"" "
    body = "><title>News</title></programme>"
    allowed = guideDictionary()
    allowed["A&E.us"] = true
    allowed["raw&amp;id"] = true
    state = xmltvWindowState(start, start + 10800, allowed)
    program = xmltvProgramFragment("<programme " + times + "channel=""A&amp;E.us""" + body, state)
    assertEqual(program <> invalid, true, "an encoded channel id matches the channel's own id")
    assertEqual(program.key, "A&E.us", "the program is filed under the channel's own id")
    assertEqual(program.id, "A&E.us-" + (start + 1800).toStr(), "the reminder identity uses the same id")
    program = xmltvProgramFragment("<programme " + times + "channel=""A&#38;E.us""" + body, state)
    assertEqual(program <> invalid, true, "a numeric entity in the channel id matches too")
    program = xmltvProgramFragment("<programme " + times + "channel=""A&E.us""" + body, state)
    assertEqual(program <> invalid, true, "an id with a plain ampersand still matches")
    program = xmltvProgramFragment("<programme " + times + "channel=""raw&amp;id""" + body, state)
    assertEqual(program <> invalid, true, "a playlist that writes the id encoded still matches")
    assertEqual(program.key, "raw&amp;id", "and keeps the id that the playlist uses")
    assertEqual(xmltvProgramFragment("<programme " + times + "channel=""B&amp;E.us""" + body, state), invalid, "another encoded channel is still skipped")
    assertEqual(xmltvProgramFragment("<programme " + times + "channel=""A&bogus;E.us""" + body, state), invalid, "an unreadable id is skipped")
end sub

sub assertEqual(actual as dynamic, expected as dynamic, label as string)
    if actual <> expected
        print "FAIL "; label; " expected="; expected; " actual="; actual
        stop
    end if
end sub
