' Emby's answers, addresses and streams, against the samples the other AerioTV apps use
' (tests/fixtures/media-server/emby).

sub main()
    addressTests()
    serverTests()
    itemTests()
    goingTests()
    streamTests()
    reportTests()
    connectTests()
    tDone("MediaServerEmby")
end sub

function embyTag() as string
    return "emby-8d3c2f6a9b1e4c7d"
end function

sub addressTests()
    cases = [
        ["192.168.1.20", "http://192.168.1.20:8096"]
        [" emby.example.com/ ", "https://emby.example.com"]
        ["emby.example.com:8920", "https://emby.example.com:8920"]
        ["http://emby.example.com", "http://emby.example.com"]
        ["nas.lan", "http://nas.lan:8096"]
        ["nas", "http://nas:8096"]
        ["https://emby.example.com", "https://emby.example.com"]
        ["HTTPS://Emby.Example.com/emby/", "https://emby.example.com"]
        ["http://192.168.1.20:8097/emby", "http://192.168.1.20:8097"]
        ["tower.local:9000", "http://tower.local:9000"]
        ["https://example.com/media/emby", "https://example.com/media"]
        ["[fd00::5]", "http://[fd00::5]:8096"]
        ["", ""]
        ["/emby", ""]
        ["my server", ""]
        ["ftp://emby.example.com", ""]
        ["http://user@emby.example.com", ""]
    ]
    for each c in cases
        tEqual(msEmbyAddress(c[0]), c[1], "the address typed as '" + c[0] + "'")
    end for
    for each address in ["http://192.168.1.20:8096", "http://10.0.0.5", "http://172.20.0.2:8096", "http://127.0.0.1", "http://localhost:8096", "http://tower.local", "http://[fd00::5]:8096", "http://[fe80::1]", "http://nas.lan:8096", "http://box.home.arpa", "http://100.100.1.2:8096", "http://nas:8096"]
        tEqual(msEmbyRoute(address), "Home network", address)
    end for
    for each address in ["https://emby.example.com", "http://172.32.0.2", "http://8.8.8.8", "http://10.example.com", "http://[2001:db8::1]"]
        tEqual(msEmbyRoute(address), "Away from home", address)
    end for
    headers = msEmbyHeaders("client 1", "0.3", "token-secret")
    q = chr(34)
    tEqual(headers["X-Emby-Authorization"], "MediaBrowser Client=" + q + "AerioTV" + q + ", Device=" + q + "Roku" + q + ", DeviceId=" + q + "client%201" + q + ", Version=" + q + "0.3" + q, "who is asking")
    tEqual(headers["X-Emby-Token"], "token-secret", "the token has its own header")
    tCheck(not msEmbyHeaders("c", "1", "").doesExist("X-Emby-Token"), "none before a sign-in")
end sub

sub serverTests()
    tEqual(msEmbyInfo(tFixture("emby/system-info-public")), {id: "8d3c2f6a9b1e4c7d", name: "Home Emby"}, "an Emby server")
    tEqual(msEmbyInfo({ServerName: "x"}), invalid, "something else")
    tEqual(msEmbyName(invalid), "Emby", "a server with no name")
    users = msEmbyUsers(tFixture("emby/users-public"))
    tEqual(users, [{id: "user-1", name: "alex", hasPassword: true}, {id: "user-2", name: "kids", hasPassword: false}], "the users to pick from")
    tEqual(msEmbyUsers({}), [], "a hidden list")
    signedIn = msEmbySignedIn(tFixture("emby/authenticate"))
    tEqual(signedIn, {token: "token-secret", userId: "user-1", userName: "alex", serverId: "8d3c2f6a9b1e4c7d"}, "a sign-in")
    tEqual(msEmbySignedIn({User: {Id: "u"}}), invalid, "no token")
    views = msEmbyViews(tFixture("emby/views"))
    tEqual(views, [{id: "lib-movies", title: "Movies", kind: "movie"}, {id: "lib-shows", title: "TV Shows", kind: "show"}], "movie and show libraries only")
    tEqual(msEmbyViewsOn(views, invalid).count(), 2, "all on unless chosen")
    tEqual(msEmbyViewsOn(views, ["lib-shows"])[0].id, "lib-shows", "the ones chosen")
    tEqual(msEmbyViewsOn(views, []).count(), 0, "all off")
    tEqual(msEmbyViewsToggle(views, invalid, "lib-movies"), ["lib-shows"], "one turned off")
    tEqual(msEmbyViewsToggle(views, ["lib-shows"], "lib-movies"), invalid, "all on again is kept as nothing")
    login = ParseJson(msEmbyLogin("al" + chr(34) + "ex", "p\q" + chr(10)))
    tEqual(msJsonText("a"), chr(34) + "a" + chr(34), "plain text")
    tEqual([login.Username, login.Pw], ["al" + chr(34) + "ex", "p\q" + chr(10)], "a sign-in's body, whatever is typed")
end sub

sub itemTests()
    items = msEmbyItems(tFixture("emby/movies-page-1"), embyTag())
    tEqual(items.count(), 2, "a page of movies")
    movie = items[0]
    tEqual([movie.ratingKey, movie.plexType, movie.title], [embyTag() + ":101", "movie", "Arrival"], "its key names the server")
    tEqual([movie.year, movie.tmdbId], [2016, "329865"], "year and TMDB id")
    tEqual([movie.duration, movie.viewOffset, movie.viewCount], [6942, 1200, 0], "ticks become seconds")
    stamp = CreateObject("roDateTime")
    stamp.fromSeconds(movie.seenAt)
    tEqual(left(stamp.toISOString(), 19), "2026-12-18T20:30:00", "when it was last played")
    tEqual(movie.thumb, "/Items/101/Images/Primary?tag=tag-101", "its poster")
    tEqual([items[1].viewOffset, items[1].viewCount], [0, 2], "a watched title is not part way")
    home = msEmbyItems(tFixture("emby/movies-page-2"), embyTag())[0]
    tEqual([home.year, home.tmdbId, home.thumb, home.seenAt], [0, "", "", 0], "a title with little known")
    full = msEmbyItem(tFixture("emby/item-movie"), embyTag())
    tEqual(full.partKey, "/Videos/101/stream?Static=true&MediaSourceId=ms-101", "the file")
    tEqual([full.container, full.direct], ["mkv", true], "which this Roku plays as it is")
    tEqual(full.intro, {start: 30, finish: 120}, "the intro")
    tEqual(msEmbyIntro({}), invalid, "no intro")
    tCheck(not msEmbyPlayable({Container: "avi", MediaStreams: [{Type: "Video", Codec: "mpeg4"}, {Type: "Audio", Codec: "mp3"}]}), "a file it cannot play")
    tEqual([msEmbyContainer({Container: "MP4,m4a"}), msEmbyContainer({})], ["mp4", ""], "the container's first name")
    show = msEmbyItems(tFixture("emby/series-page"), embyTag())[0]
    tEqual([show.plexType, show.title], ["show", "Breaking Bad"], "a show")
    episodes = msEmbyEpisodes(tFixture("emby/episodes"), embyTag())
    order = []
    for each e in episodes
        order.push(e.title)
    end for
    tEqual(order, ["Special", "Episode 1", "Episode 2"], "episodes in order, specials first")
    tEqual([episodes[2].showKey, episodes[2].showTitle, episodes[2].season, episodes[2].episode], [embyTag() + ":200", "Breaking Bad", 1, 2], "an episode knows its show")
    tEqual(msEmbyItem({Id: "1", Name: "Song", Type: "Audio"}, embyTag()), invalid, "other kinds are skipped")
    tEqual(msEmbyItem({Id: "1", Type: "Movie"}, embyTag()), invalid, "and rows with no name")
    tEqual(msEmbyDate("0001-01-01T00:00:00.0000000Z"), 0, "Emby's never")
    tEqual(msEmbyTmdbId({TMDB: 12}), "12", "the id under any spelling")
    tEqual(msEmbyImage("1", ""), "", "no picture")
    card = msEmbyCard(movie, "http://emby.test:8096")
    tEqual([card.key, card.ratingKey, card.embyKey], ["movie:329865", "", embyTag() + ":101"], "a card for it")
    tEqual(card.poster, "http://emby.test:8096/emby/Items/101/Images/Primary?tag=tag-101&MaxWidth=240&Quality=90", "its poster, with no token")
    tEqual([card.playKey, card.playOffset], [embyTag() + ":101", 1200], "what Continue Watching plays")
    card = msEmbyCard(episodes[2], "http://emby.test:8096")
    tEqual([card.kind, card.title, card.subtitle, card.key], ["series", "Breaking Bad", "S1 E2", embyTag() + ":200"], "an episode stands for its show")
    tCheck(instr(1, card.poster, "/Items/200/") > 0, "with the show's poster")
    tEqual(msEmbyPicture("", "x", 1), "", "no server, no picture")
end sub

sub goingTests()
    resume = msEmbyItems(tFixture("emby/resume"), embyTag())
    upNext = msEmbyItems(tFixture("emby/nextup"), embyTag())
    going = msEmbyGoing(resume, upNext)
    tEqual(going.count(), 2, "an episode in both lists shows once")
    tEqual([going[0].episode, going[1].episode], [2, 3], "part way first, then up next")
    tEqual(msEmbyItems(tFixture("emby/latest-episodes"), embyTag()).count(), 1, "the latest come as a bare list")
end sub

sub streamTests()
    source = {item: msEmbyItem(tFixture("emby/item-movie"), embyTag()), uri: "http://emby.test:8096", serverToken: "token-secret", clientId: "client-1", version: "0.3", session: "abc123"}
    file = msEmbyStream(source, 0, false)
    tEqual(file.url, "http://emby.test:8096/emby/Videos/101/stream?Static=true&MediaSourceId=ms-101", "the original file")
    tEqual([file.format, file.transcoding], ["mkv", false], "as it is")
    tEqual(file.headers[1], "X-Emby-Token: token-secret", "signed in by header")
    made = msEmbyStream(source, 4000, false)
    tEqual(made.url, "http://emby.test:8096/emby/Videos/101/master.m3u8?DeviceId=client-1&PlaySessionId=abc123&VideoCodec=h264&AudioCodec=aac&VideoBitRate=4000000&AudioBitRate=192000&MaxAudioChannels=2&EnableAutoStreamCopy=true", "a stream the server prepares")
    tEqual([made.format, made.transcoding], ["hls", true], "as HLS")
    tCheck(instr(1, msEmbyStream(source, 0, true).url, "VideoBitRate=20000000") > 0, "a file this Roku cannot play")
    for each stream in [file, made]
        tCheck(instr(1, stream.url, "token-secret") = 0, "never the token in an address")
    end for
    tEqual(msEmbyHeaderList(source).count(), 2, "both headers")
end sub

sub reportTests()
    started = ParseJson(msEmbyReport("101", "abc", 1200, false, "started"))
    tEqual(started, {ItemId: "101", PlaySessionId: "abc", PositionTicks: 12000000000&, PlayMethod: "DirectPlay", IsPaused: false, CanSeek: true}, "a start")
    tEqual(ParseJson(msEmbyReport("101", "abc", 1200, false, "started", true)).IsPaused, true, "a start only so a stop has something to close")
    paused = ParseJson(msEmbyReport("101", "abc", 1200, true, "paused"))
    tEqual([paused.PlayMethod, paused.IsPaused, paused.EventName], ["Transcode", true, "Pause"], "a pause")
    tEqual(ParseJson(msEmbyReport("101", "abc", 1, false, "playing")).EventName, "TimeUpdate", "still playing")
    tEqual(ParseJson(msEmbyReport("101", "abc", 6942, false, "stopped")), {ItemId: "101", PlaySessionId: "abc", PositionTicks: 69420000000&, PlayMethod: "DirectPlay"}, "a stop")
    tEqual([msEmbyTicks(6942), msEmbySeconds(69420000000&)], ["69420000000", 6942], "past 32 bits both ways")
end sub

sub connectTests()
    tEqual(msEmbyFound(FormatJson(tFixture("emby/discovery-reply"))), {id: "8d3c2f6a9b1e4c7d", name: "Home Emby", address: "http://192.168.1.20:8096"}, "a server on the home network")
    tEqual(msEmbyFound("who is EmbyServer?"), invalid, "our own question echoed back")
    tEqual(msEmbyFound("{}"), invalid, "an empty reply")
    tEqual(msEmbyPin(tFixture("emby/connect-pin-created")), {code: "48213", deviceId: "device-1"}, "a code")
    tEqual(msEmbyPin(invalid), invalid, "no answer")
    tEqual(msEmbyPinState(tFixture("emby/connect-pin-waiting")), "waiting", "not entered yet")
    tEqual(msEmbyPinState(tFixture("emby/connect-pin-confirmed")), "confirmed", "entered")
    tEqual(msEmbyPinState(tFixture("emby/connect-pin-expired")), "expired", "too late")
    tEqual(msEmbyPinState(invalid), "waiting", "no answer keeps waiting")
    tEqual(msEmbyConnectAccount(tFixture("emby/connect-pin-authenticate")), {userId: "connect-user-7", token: "connect-token-secret"}, "the account behind it")
    tEqual(msEmbyConnectAccount({}), invalid, "or none")
    servers = msEmbyConnectServers(tFixture("emby/connect-servers"))
    tEqual(servers.count(), 2, "a server with no address is left out")
    tEqual(servers[0], {id: "8d3c2f6a9b1e4c7d", name: "Home Emby", addresses: ["http://192.168.1.20:8096", "https://emby.example.net:8920"], key: "access-key-secret"}, "home first, then away")
    tEqual(msEmbyExchanged(tFixture("emby/connect-exchange")), {userId: "user-1", token: "server-token-secret"}, "the server's own sign-in")
    tEqual(msEmbyExchanged({}), invalid, "refused")
    tEqual(msSeerrRefusal(1), "This request server uses Plex. Sign in to Plex to use it.", "a Plex request server")
    tEqual(msSeerrRefusal(2), "This request server uses Jellyfin, not Emby.", "a Jellyfin one")
    tEqual(msSeerrRefusal(3), "The server did not accept this Emby account.", "the account itself")
    tEqual(msSeerrRefusal(4), "Finish setting up the request server first.", "one not set up")
    tEqual(msSeerrRefusal(0), "This request server cannot sign in with Emby. It needs Seerr or Jellyseerr.", "one with no Emby sign-in")
end sub
