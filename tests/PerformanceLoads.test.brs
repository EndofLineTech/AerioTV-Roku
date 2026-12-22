' What loading live TV costs, in exact requests and saves, against canned answers: opening a Dispatcharr
' or Xtream playlist and one guide window. A number that changes here is a change someone waits for,
' so it is changed on purpose, with the reason in the pull request. See docs/Performance.md.

sub main()
    dispatcharrTests()
    xtreamTests()
    guideTests()
    print "ALL TESTS PASSED"
end sub

' ---- Dispatcharr's channel list ----

sub dispatcharrTests()
    openDispatcharr(300)
    costs("a first open", ["users/me/", "channels/summary/", "channels/groups/"], 1)
    check(m.top.result.channels.count() = 300, "every channel is there")

    ' Opened again with nothing changed: the same three reads, and nothing is saved.
    m.cached = {state: "fresh", payload: m.top.result.channels, fetched: 1}
    openDispatcharr(300)
    costs("an unchanged second open", ["users/me/", "channels/summary/", "channels/groups/"], 0)
    m.cached = {state: "miss"}

    ' More channels cost more pages, never a request for each channel.
    openDispatcharr(2500)
    costs("2,500 channels", ["users/me/", "channels/summary/", "channels/summary/", "channels/summary/", "channels/groups/"], 1)
    check(m.top.result.channels.count() = 2500, "every page is read")

    openDispatcharr(300, "3")
    costs("a channel profile", ["users/me/", "channels/summary/", "channels/profiles/", "channels/groups/"], 1)

    ' Nothing is asked before there is a server to ask.
    m.top = {baseUrl: "", apiKey: "k", username: "", cancelRequested: false}
    resetCounts()
    loadChannels()
    costs("no server address", [], 0)
end sub

sub openDispatcharr(channels as integer, profile = "" as string)
    m.channelCount = channels
    m.top = {baseUrl: "https://example.test", apiKey: "test-only", username: "", password: "", profileId: profile, cancelRequested: false}
    resetCounts()
    loadChannels()
    if not m.top.result.ok then print "FAIL: "; m.top.result.message : stop
end sub

' ---- Xtream's channel list ----

sub xtreamTests()
    for each channels in [50, 2000]
        m.channelCount = channels
        m.top = {baseUrl: "https://example.test", username: "viewer", password: "test-only", connectionId: "xc-test", cancelRequested: false}
        resetCounts()
        loadXtream()
        check(m.top.result.ok and m.top.result.channels.count() = channels, "Xtream opens with every channel")
        costs("Xtream with " + channels.toStr() + " channels", ["player_api.php?", "get_live_categories", "get_live_streams", "get_vod_categories", "get_series_categories"], 0)
    end for
end sub

' ---- One guide window ----

sub guideTests()
    for each programs in [20, 2000]
        openGuide(programs)
        costs("a guide window of " + programs.toStr() + " programmes", ["/api/epg/grid/"], 1)
        check(m.top.result.index.Station.count() = programs, "every programme is there")
    end for
    m.cached = {state: "fresh", payload: {Station: []}, fetched: 1700000000}
    openGuide(20)
    costs("a guide window already read", [], 0)
    m.cached = {state: "miss"}
end sub

sub openGuide(programs as integer)
    m.programCount = programs
    m.top = {baseUrl: "https://example.test", apiKey: "test-only", windowStart: "1700000000".toInt(), allowedKeys: {Station: true}, scope: "account", generation: "lineup", bypassCache: false, cancelRequested: false, providerType: "", guideUrl: ""}
    resetCounts()
    loadWindow()
    check(m.top.result.ok, "the guide window loads")
end sub

' ---- Counting ----

sub resetCounts()
    m.sent = []
    m.saves = 0
    m.failure = ""
    m.httpFailure = invalid
    m.timeout = invalid
    if m.cached = invalid then m.cached = {state: "miss"}
end sub

' Exactly these requests, in this order, and this many saves.
sub costs(what as string, wanted as object, saves as integer)
    same = m.sent.count() = wanted.count()
    if same
        for i = 0 to wanted.count() - 1
            if instr(1, m.sent[i], wanted[i]) = 0 then same = false
        end for
    end if
    if not same then print "FAIL: "; what; " should ask "; FormatJson(wanted); " and asked "; FormatJson(m.sent) : stop
    if m.saves <> saves then print "FAIL: "; what; " should save "; saves; " times and saved "; m.saves : stop
end sub

sub check(passed as boolean, message as string)
    if not passed then print "FAIL: "; message : stop
end sub

' ---- Stand-ins for the device ----

function requestJson(url as string, body = invalid as dynamic, bearer = "" as string, method = "GET" as string) as dynamic
    m.sent.push(url)
    if instr(1, url, "/users/me/") > 0 then return {id: 7, username: "viewer", user_level: 1}
    if instr(1, url, "/channels/summary/") > 0 then return summaryPage(url)
    if instr(1, url, "/channels/profiles/") > 0 then return [{id: 3, channels: [1, 2, 3]}]
    if instr(1, url, "/channels/groups/") > 0 then return [{id: 1, name: "News"}]
    if instr(1, url, "/api/epg/grid/") > 0 then return guideRows()
    if instr(1, url, "get_live_categories") > 0 then return [{category_id: 7, category_name: "TV"}]
    if instr(1, url, "get_live_streams") > 0
        rows = []
        for i = 1 to m.channelCount
            rows.push({stream_id: i, category_id: "7", name: "Channel " + i.toStr()})
        end for
        return rows
    end if
    if instr(1, url, "get_vod_categories") > 0 or instr(1, url, "get_series_categories") > 0 then return [{category_id: 3, category_name: "Films"}]
    return {user_info: {auth: 1, status: "Active", allowed_output_formats: ["ts"]}, server_info: {timezone: "UTC"}}
end function

' Dispatcharr's summary, a thousand channels to a page.
function summaryPage(url as string) as object
    page = 1
    at = instr(1, url, "page=")
    if at > 0 then page = val(mid(url, at + 5), 10)
    first = (page - 1) * 1000 + 1
    last = first + 999
    if last > m.channelCount then last = m.channelCount
    rows = []
    for i = first to last
        rows.push({id: i, uuid: "uuid-" + i.toStr(), name: "Channel " + i.toStr(), channel_number: i, channel_group_id: 1})
    end for
    nextPage = invalid
    if last < m.channelCount then nextPage = "https://example.test/api/channels/channels/summary/?page=" + (page + 1).toStr()
    return {results: rows, next: nextPage}
end function

function guideRows() as object
    rows = []
    for i = 1 to m.programCount
        rows.push({id: i, title: "Programme", tvg_id: "Station", start_time: "2023-11-14T22:13:20Z", end_time: "2023-11-14T23:13:20Z"})
    end for
    return rows
end function

function httpGuideWindowUrl(base, start, finish)
    return base + "/api/epg/grid/"
end function

function metadataCacheDigest(value as string) as string
    return "test-digest"
end function

function metadataCacheRead(scope, kind, key, generation, now, authorized)
    return m.cached
end function

function metadataCacheWrite(scope, kind, key, generation, now, payload)
    m.saves++
    return true
end function
