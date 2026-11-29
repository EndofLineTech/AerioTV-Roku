sub main()
    base = guideEpoch("2024-01-01T00:00:00Z")
    newTag = chr(&h1D3A) + chr(&h1D31) + chr(&h1D42)
    liveTag = chr(&h1D38) + chr(&h1D35) + chr(&h1D5B) + chr(&h1D31)
    tagged = guideSplitTitleTag("Question Period " + newTag)
    assertEqual(tagged.title, "Question Period", "superscript NEW is removed from the title")
    assertEqual(tagged.tag, "NEW", "and reported as a NEW tag")
    assertEqual(guideSplitTitleTag("Rosemary Barton Live " + liveTag).tag, "LIVE", "superscript LIVE is reported as a LIVE tag")
    assertEqual(guideSplitTitleTag("Rosemary Barton Live " + liveTag).title, "Rosemary Barton Live", "LIVE is removed from the title")
    mixedNew = guideSplitTitleTag("Question Period " + chr(&h1D3A) + chr(&h1D49) + chr(&h2B7))
    assertEqual(mixedNew.tag, "NEW", "mixed-case superscript Nᵉʷ is a NEW tag")
    assertEqual(mixedNew.title, "Question Period", "and is removed from the title")
    mixedLive = guideSplitTitleTag("Rosemary Barton Live " + chr(&h1D38) + chr(&h1DA6) + chr(&h1D5B) + chr(&h1D49))
    assertEqual(mixedLive.tag, "LIVE", "mixed-case superscript Lⁱᵛᵉ is a LIVE tag")
    assertEqual(mixedLive.title, "Rosemary Barton Live", "and is removed from the title")
    unknown = guideSplitTitleTag("Show " + chr(&h1D2C) + chr(&h1D2E))
    assertEqual(unknown.title, "Show", "any modifier letters are removed")
    assertEqual(unknown.tag, "", "an unrecognized tag is dropped, not badged")
    plain = guideSplitTitleTag("Global News")
    assertEqual(plain.title, "Global News", "a plain title is untouched")
    assertEqual(plain.tag, "", "a plain title has no tag")
    assertEqual(guideSplitTitleTag("A" + chr(&h2B0) + "B").title, "AB", "modifier letters in the middle are removed too")
    stationKeys = guideDictionary()
    stationKeys["ABC"] = 1
    stationKeys["abc"] = 2
    assertEqual(stationKeys.count(), 2, "TVG identifiers remain case sensitive")
    assertEqual(guideEpoch("2024-01-01T00:00:00Z"), 1704067200, "UTC time")
    assertEqual(guideEpoch("2024-01-01T02:00:00+02:00"), 1704067200, "positive timezone")
    assertEqual(guideEpoch("2023-12-31T19:00:00-05:00"), 1704067200, "negative timezone")
    assertEqual(guideEpoch("2024-01-01T00:00:00.123Z"), 1704067200, "fractional seconds")
    assertEqual(guideEpoch("2024-03-10T03:30:00-04:00") - guideEpoch("2024-03-10T01:30:00-05:00"), 3600, "DST spring gap")
    assertEqual(guideEpoch("2024-11-03T01:30:00-05:00") - guideEpoch("2024-11-03T01:30:00-04:00"), 3600, "DST repeated hour")
    assertEqual(guideEpoch("not a date"), invalid, "malformed time")
    assertEqual(guideEpoch("2024-01-01T00:00:00"), invalid, "reject ambiguous timezone")
    assertEqual(guideEpoch("2024-02-31T00:00:00Z"), invalid, "reject impossible date")
    assertEqual(guideWindowStart(base - 1), 1704056400, "epoch window edge before midnight")
    assertEqual(guideWindowStart(base), 1704067200, "epoch window exact boundary")
    assertEqual(normalizeProgram({title: "Bad", start_time: "bad"}), invalid, "malformed program")
    assertEqual(normalizeProgram({start_time: 200, end_time: 100}), invalid, "reversed range")
    feed = normalizeProgram({id: 5, title: "Feed", tvg_id: "Station", start_time: 100, end_time: 200, custom_properties: "{""icon"":""https://art.example/feed.png""}"})
    assertEqual(feed.poster, "https://art.example/feed.png", "JSON-string dummy-program icon")
    detail = normalizeProgram({id: 5, title: "Detail", tvg_id: "Station", start_time: 100, end_time: 200, poster_url: "//bad.example/p.png", icon: "/art/detail.png", custom_properties: {icon: "/art/fallback.png"}})
    assertEqual(detail.poster, "/art/detail.png", "unusable poster does not hide a usable detail icon")
    assertEqual(mergeProgramFacts(feed, detail).poster, "/art/detail.png", "valid detail art wins")
    assertEqual(normalizeProgram({start_time: 100, end_time: 200, custom_properties: {icon: "/art/dummy.png"}}).poster, "/art/dummy.png", "object-shaped dummy-program icon")
    assertEqual(normalizeProgram({start_time: 100, end_time: 200, custom_properties: "[]"}).poster, "", "non-object properties have no icon")
    fallback = normalizeProgram({start_time: 100, end_time: 200, poster_url: "http://external.example/a.png", icon: "https://external.example/b.png"}, "https://provider.example")
    assertEqual(fallback.poster, "https://external.example/b.png", "unusable off-origin HTTP primary does not hide HTTPS icon")
    assertEqual(programArtworkUri("http://provider.example", "/art/dummy.png"), "http://provider.example/art/dummy.png", "same-origin relative artwork remains supported")
    assertEqual(programArtworkUri("https://provider.example", "https://provider.example@external.example/art.png"), "", "credentialed URLs are refused")
    detail.poster = ""
    assertEqual(mergeProgramFacts(feed, detail).poster, feed.poster, "no detail art retains feed icon")
    detail.poster = "https://image.tmdb.org/t/p/w342/mock.png"
    detail.artSource = "TMDB"
    assertEqual(mergeProgramFacts(feed, detail).poster, feed.poster, "feed icon beats fallback TMDB")
    assertEqual(textValue(mergeProgramFacts(feed, detail).artSource), "", "retained feed icon is not labeled TMDB")
    noArt = normalizeProgram({id: 5, tvg_id: "Station", start_time: 100, end_time: 200, icon: "http://public.example/invalid-for-off-origin.png"})
    assertEqual(mergeProgramFacts(noArt, detail, "https://provider.example").poster, detail.poster, "off-origin HTTP feed cannot suppress usable TMDB")
    assertEqual(mergeProgramFacts(feed, detail).title, "Detail", "matching detail can enrich title")
    detail.startsAt = 101
    assertEqual(mergeProgramFacts(feed, detail).title, "Feed", "reused ID at another airtime cannot replace selected program")
    detail.startsAt = 100
    detail.key = "station"
    assertEqual(mergeProgramFacts(feed, detail).title, "Feed", "reused ID with case-distinct TVG key cannot replace program")
    football = normalizeProgram({title: "College Football", sub_title: "  Ole Miss at Florida  ", description: "The Rebels visit the Gators.", start_time: 100, end_time: 500})
    assertEqual(football.subtitle, "Ole Miss at Florida", "source subtitle retained without title invention")
    assertEqual(guideProgramSecondary(football, {showSubtitles: true}), "Ole Miss at Florida", "selected program shows matchup")
    assertEqual(guideTileSecondary(football, {showSubtitles: true, guideDensity: "preview"}, 300), "Ole Miss at Florida", "wide preview tile shows matchup")
    assertEqual(guideTileSecondary(football, {showSubtitles: true, guideDensity: "preview"}, 180), "", "narrow tile keeps time legible")
    assertEqual(guideTileSecondary(football, {showSubtitles: true, guideDensity: "basic"}, 300), "", "basic density stays compact")
    assertEqual(guideProgramSecondary(football, {showSubtitles: false}), "", "viewer subtitle preference honored")
    assertEqual(guideProgramSecondary({title: "College Football", subtitle: " college FOOTBALL "}, {showSubtitles: true}), "", "duplicate main title suppressed")
    assertEqual(guideProgramSecondary({title: "College Football", description: "Matchup in description"}, {showSubtitles: true}), "", "description is not invented as subtitle")
    episodeSettings = {showSubtitles: true, guideDensity: "preview", badges: {episode: true}}
    episodeProgram = {title: "Young Sheldon", subtitle: "A Frankenstein's Monster", season: "7", episode: "5"}
    assertEqual(guideProgramSecondary(episodeProgram, episodeSettings), "S7E5  A Frankenstein's Monster", "episode and subtitle share header line")
    assertEqual(guideTileSecondary(episodeProgram, episodeSettings, 300), "S7E5  A Frankenstein's Monster", "episode precedes subtitle on wide tile")
    assertEqual(guideTileSecondary(episodeProgram, episodeSettings, 180), "", "narrow tile keeps secondary line hidden")
    assertEqual(guideEpisodeTitle(episodeProgram, episodeSettings, guideTileSecondary(episodeProgram, episodeSettings, 300)), "Young Sheldon", "no duplicate episode in title")
    assertEqual(guideEpisodeTitle(episodeProgram, episodeSettings, ""), "S7E5  Young Sheldon", "narrow tile keeps episode without badge row")
    episodeProgram.subtitle = ""
    assertEqual(guideProgramSecondary(episodeProgram, episodeSettings), "S7E5", "episode alone gets secondary line")
    episodeSettings.showSubtitles = false
    assertEqual(guideProgramSecondary(episodeProgram, episodeSettings), "", "subtitle Off preserves compact layout")
    assertEqual(guideEpisodeTitle(episodeProgram, episodeSettings, ""), "S7E5  Young Sheldon", "compact title keeps episode off LIVE/NEW row")
    episodeSettings.showSubtitles = true
    episodeSettings.badges.episode = false
    episodeProgram.subtitle = "A Frankenstein's Monster"
    assertEqual(guideProgramSecondary(episodeProgram, episodeSettings), "A Frankenstein's Monster", "episode preference hides code but retains subtitle")
    assertEqual(guideEpisodeTitle(episodeProgram, episodeSettings, ""), "Young Sheldon", "episode Off does not prefix title")
    longDescription = ""
    for i = 1 to 90
        longDescription += "A detailed episode synopsis. "
    end for
    pages = guideDescriptionPages(longDescription)
    assertEqual(pages.count() > 4, true, "long descriptions remain reachable in multiple pages")
    for each page in pages
        assertEqual(len(page) <= 300, true, "description page stays within visible label bounds")
    end for
    assertEqual(instr(1, pages[pages.count() - 1], "synopsis") > 0, true, "last page retains the ending")

    first = makeProgram("First", 100, 200)
    second = makeProgram("Second", 250, 350)
    cells = guideCells([second, first], 150, 400)
    assertEqual(cells.count(), 4, "clipped programs and real gaps")
    assertEqual(cells[0].startsAt, 150, "clip left")
    assertEqual(cells[0].program.startsAt, 100, "preserve original start")
    assertEqual(cells[1].program, invalid, "gap does not become fake program")
    assertEqual(cells[3].endsAt, 400, "trailing gap")
    assertEqual(guideCellAt(cells, 200).program, invalid, "half-open interval")
    assertEqual(guideCellAt(cells, 250).program.title, "Second", "exact start")
    assertEqual(guideCellAt(cells, 400), invalid, "window boundary")
    assertEqual(guideNavigate(base + 50, {startsAt: base, endsAt: base + 1800}, 1, base), 1704069000, "right lands exactly at next program")
    assertEqual(guideNavigate(base + 50, {startsAt: base, endsAt: base + 1800}, -1, base), 1704067199, "left lands in preceding program")
    assertEqual(guideNavigate(740800, {startsAt: 740800, endsAt: 741000}, -1, 1000000), 740800, "left cannot escape guide history")
    assertEqual(guideCellAt(guideCells([makeProgram("Different length", 100, 350)], 100, 400), 260).program.title, "Different length", "vertical navigation preserves time across different schedules")
    assertEqual(guideCells([], 100, 400).count(), 1, "empty guide still selectable")
    overlap = guideCells([makeProgram("A", 100, 300), makeProgram("B", 200, 350)], 100, 400)
    assertEqual(overlap[1].startsAt, 300, "overlap has nonoverlapping focus regions")
    assertEqual(guideCells([first, first], 100, 200).count(), 1, "duplicate programs")

    cache = guideNewCache()
    guideCachePut(cache, 0, {"station": [first]}, 10, 100)
    guideCachePut(cache, 10800, {}, 11, 100)
    guideCachePut(cache, 21600, {}, 12, 100)
    assertEqual(guideCacheHas(cache, 0, 15), true, "cached window")
    guideCacheTouch(cache, 0)
    guideCachePut(cache, 32400, {}, 13, 100)
    assertEqual(cache.entries.doesExist("10800"), false, "LRU eviction")
    assertEqual(cache.entries.count(), 3, "bounded cache")
    assertEqual(guideCacheHas(cache, 0, 500), false, "cache TTL")
    assertEqual(guideCachePrograms(cache, "station", 0, 1000)[0].title, "First", "stale data available during refresh")
    guideCachePrune(cache, 710)
    assertEqual(cache.entries.doesExist("0"), false, "stale display grace expires at its boundary")
    assertEqual(cache.entries.count(), 2, "newer coverage is retained")
    guideCachePrune(cache, 5)
    assertEqual(cache.entries.count(), 0, "clock rollback invalidates future-fetched memory entries")
    assertEqual(cache.order.count(), 0, "coverage order pruned with entries")
    cache = guideNewCache()
    guideCachePut(cache, 0, {"station": [first]}, 10)
    guideCachePut(cache, 10800, {}, 10)
    guideCachePut(cache, 21600, {}, 10)
    guideCacheRetain(cache, [0, 21600])
    assertEqual(cache.entries.count(), 2, "low-memory trimming frees unrelated windows")
    assertEqual(cache.order.count(), 2, "cache order tracks only retained windows")
    assertEqual(cache.entries.doesExist("0"), true, "now/next window survives trimming")
    assertEqual(cache.entries.doesExist("21600"), true, "selected guide window survives trimming")
    assertEqual(guideClamp(0, 1000000), 740800, "three days back")
    assertEqual(guideClamp(9999999, 1000000), 1604799, "seven days forward")

    channel = normalizeChannel({id: 1, uuid: "abc", name: "Old", effective_name: "New", channel_number: 3, effective_channel_number: "3.2", epg_data_id: 4, effective_epg_data_id: 9})
    assertEqual(channel.name, "New", "effective channel name")
    assertEqual(channel.number, "3.2", "effective decimal number")
    assertEqual(channel.epgId, "9", "effective EPG assignment")
    bindChannelGuide([channel], [{id: 9, tvg_id: "epg-station"}])
    assertEqual(channel.epgKey, "epg-station", "EPG bridge")
    assertEqual(guideChannelKey(channel, {"abc": []}), "abc", "dummy EPG uses channel UUID")
    bindChannelGuide([channel], [])
    assertEqual(channel.epgKey, "", "unresolved assignment does not attach wrong guide")

    ' Prefetch only the initially visible authorized rows, including a saved
    ' selection scrolled beyond the first page; never fetch invalid/logo URLs.
    logos = [{logoId: "1"}, {logoId: "2"}, {logoId: "2"}, {logoId: "https://private.invalid/logo"}, {logoId: "3"}]
    ids = guideInitialLogoIds(logos, 0, 3)
    assertEqual(ids.count(), 2, "initial batch deduplicates visible logos")
    assertEqual(ids[0], "1", "first authorized row prefetches first")
    ids = guideInitialLogoIds(logos, 4, 3)
    assertEqual(ids.count(), 2, "saved selection prefetches its visible page")
    assertEqual(ids[0], "2", "visible saved page starts at restored row")
    assertEqual(ids[1], "3", "logo URLs are not requested as server IDs")
    assertEqual(guideInitialLogoIds([], 0, 6).count(), 0, "empty lineup does not schedule artwork")

    ' Exercise the target lineup size, shared station mappings and bounded windows.
    large = {}
    for channelIndex = 0 to 1399
        key = "station-" + channelIndex.toStr()
        large[key] = []
        for slot = 0 to 5
            large[key].push(makeProgram(key + slot.toStr(), base + slot * 1800, base + 1800 + slot * 1800))
        end for
    end for
    guideCachePut(cache, base, large, 20)
    programs = guideCachePrograms(cache, "station-1399", base, base + 8928)
    assertEqual(programs.count(), 5, "1400-channel lookup restricts visible time")
    cells = guideCells(programs, base, base + 8928)
    assertEqual(cells.count(), 5, "large lineup renders only requested row")
    assertEqual(cells[4].endsAt, 1704076128, "partial last program clipped")
    settings = {badges: {live: true, new: true, premiere: true, finale: true, episode: true}}
    flags = programFlagPills({is_live: true, is_new: true}, settings, 300)
    if flags.count() <> 2 or flags[0].label <> "LIVE" or flags[1].label <> "NEW" then stop
    if flags[0].color <> "0xFF4757FF" or flags[1].color <> "0x27AE60FF" then stop
    if flags[1].x <> flags[0].width + 6 then stop
    if programFlagPills({is_live: true, is_new: true}, settings, 55).count() <> 0 then stop
    if programFlagPills({is_live: true, is_new: true}, settings, 56).count() <> 1 then stop
    if programFlagPills({startsAt: 0, endsAt: 2147480000}, settings, 300).count() <> 0 then stop
    settings.badges.live = false
    if programFlagPills({is_live: true, is_new: true}, settings, 300)[0].label <> "NEW" then stop
    flags = programFlagPills({is_premiere: true, is_finale: true}, settings, 300)
    if flags[0].color <> "0x9B59B6FF" or flags[1].color <> "0x9B59B6FF" then stop
    if programEpisodeText({season: "2", episode: "3"}, settings) <> "S2E3" then stop
    print "ALL TESTS PASSED"
end sub

function makeProgram(title as string, startsAt as integer, endsAt as integer) as object
    return normalizeProgram({id: title, title: title, start_time: startsAt, end_time: endsAt, tvg_id: "station"})
end function

sub assertEqual(actual as dynamic, expected as dynamic, label as string)
    if actual <> expected
        print "FAIL: "; label; " expected="; expected; " actual="; actual
        stop
    end if
end sub
