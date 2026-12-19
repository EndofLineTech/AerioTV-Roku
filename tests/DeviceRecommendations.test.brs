sub main()
    defaults = normalizeDevicePreferences(invalid)
    unknown = {connectionType: invalid, wifiSignal: invalid, surroundPassthrough: invalid, systemAudioGuide: invalid, systemClockFormat: invalid}
    check(deviceRecommendations(unknown, defaults).count() = 0, "unknown signals never recommend a change")
    check(deviceRecommendations(invalid, defaults).count() = 0 and deviceRecommendations(unknown, invalid).count() = 0, "malformed inputs return no recommendations")

    ' Audio compatibility.
    current = copyJson(defaults)
    current.audioMode = "aac"
    recs = deviceRecommendations({surroundPassthrough: true}, current)
    check(recs.count() = 1, "surround passthrough recommends leaving Always AAC")
    rec = recs[0]
    check(rec.id = "audioMode" and rec.key = "audioMode" and rec.value = "auto", "Always AAC with passthrough recommends Automatic")
    check(rec.currentLabel = "Always AAC" and rec.recommendedLabel = "Automatic" and rec.title = "Audio compatibility", "audio labels are readable")
    check(instr(1, rec.reason, "receiver or soundbar being on") > 0, "passthrough reason notes the receiver must be on")
    check(deviceRecommendations({surroundPassthrough: false}, current).count() = 0, "stereo-only TV keeps Always AAC")
    current.audioMode = "direct"
    recs = deviceRecommendations({surroundPassthrough: false}, current)
    check(recs.count() = 1 and recs[0].value = "auto" and recs[0].currentLabel = "Direct source audio", "no passthrough moves Direct source audio to Automatic")
    check(instr(1, recs[0].reason, "receiver or soundbar") > 0, "no-passthrough reason mentions the receiver")
    check(deviceRecommendations({surroundPassthrough: true}, current).count() = 0, "passthrough keeps Direct source audio")
    current.audioMode = "auto"
    check(deviceRecommendations({surroundPassthrough: true}, current).count() = 0 and deviceRecommendations({surroundPassthrough: false}, current).count() = 0, "Automatic is already recommended")

    ' Weak Wi-Fi: timeout and retries.
    current = copyJson(defaults)
    recs = deviceRecommendations({connectionType: "wifi", wifiSignal: "weak"}, current)
    check(recs.count() = 2, "weak Wi-Fi recommends timeout and retries")
    check(recs[0].key = "networkTimeoutSeconds" and recs[0].value = 30 and recs[0].currentLabel = "20 seconds" and recs[0].recommendedLabel = "30 seconds", "weak Wi-Fi recommends a 30 second timeout")
    check(recs[1].key = "liveStartupRetries" and recs[1].value = 2 and recs[1].currentLabel = "1 retry" and recs[1].recommendedLabel = "2 retries", "weak Wi-Fi recommends two startup retries")
    current.networkTimeoutSeconds = 30
    current.liveStartupRetries = 3
    check(deviceRecommendations({connectionType: "wifi", wifiSignal: "weak"}, current).count() = 0, "already generous network settings are never lowered")
    current = copyJson(defaults)
    check(deviceRecommendations({connectionType: "wifi", wifiSignal: "good"}, current).count() = 0, "good Wi-Fi keeps defaults")
    check(deviceRecommendations({connectionType: "wifi"}, current).count() = 0, "unknown Wi-Fi signal keeps defaults")
    check(deviceRecommendations({connectionType: "wired", wifiSignal: "weak"}, current).count() = 0, "wired connections ignore a stale Wi-Fi signal")

    ' Audio Guide.
    recs = deviceRecommendations({systemAudioGuide: true}, current)
    check(recs.count() = 1 and recs[0].key = "audioGuide" and recs[0].value = true and recs[0].currentLabel = "Off" and recs[0].recommendedLabel = "On", "system Audio Guide recommends the app screen reader")
    check(deviceRecommendations({systemAudioGuide: false}, current).count() = 0, "Audio Guide off never forces the app setting")
    current.audioGuide = true
    check(deviceRecommendations({systemAudioGuide: true}, current).count() = 0 and deviceRecommendations({systemAudioGuide: false}, current).count() = 0, "an enabled app screen reader is kept")

    ' Clock format.
    current = copyJson(defaults)
    current.clockFormat = "12"
    recs = deviceRecommendations({systemClockFormat: "24h"}, current)
    check(recs.count() = 1 and recs[0].value = "system" and recs[0].recommendedLabel = "Follow this TV" and recs[0].currentLabel = "12-hour", "a 12-hour override on a 24-hour TV follows the TV")
    check(deviceRecommendations({systemClockFormat: "12h"}, current).count() = 0, "a matching override is kept")
    current.clockFormat = "system"
    check(deviceRecommendations({systemClockFormat: "24h"}, current).count() = 0, "following the TV is already recommended")

    ' Everything together, in a stable order, and only device-local keys.
    current = copyJson(defaults)
    current.audioMode = "aac"
    current.clockFormat = "24"
    recs = deviceRecommendations({connectionType: "wifi", wifiSignal: "weak", surroundPassthrough: true, systemAudioGuide: true, systemClockFormat: "12h"}, current)
    check(recs.count() = 5, "all five recommendations can apply together")
    order = ["audioMode", "networkTimeoutSeconds", "liveStartupRetries", "audioGuide", "clockFormat"]
    for r = 0 to recs.count() - 1
        check(recs[r].key = order[r], "recommendations keep a stable order")
        check(recs[r].id <> "" and recs[r].title <> "" and recs[r].reason <> "" and recs[r].currentLabel <> recs[r].recommendedLabel, "recommendations are complete and differ")
        for each synced in dispatcharrSyncAppearanceKeysForTest()
            check(recs[r].key <> synced, "synced settings are never recommended")
        end for
    end for

    ' Gatherer.
    fake = fakeDeviceInfo("WiFiConnection", {signal: -78}, true, false, true, "24h")
    profile = gatherDeviceProfile(fake)
    check(profile.connectionType = "wifi" and profile.wifiSignal = "weak", "weak dBm signal is weak Wi-Fi")
    check(profile.surroundPassthrough = true and profile.systemAudioGuide = true and profile.systemClockFormat = "24h", "passthrough, Audio Guide and clock are read")
    profile = gatherDeviceProfile(fakeDeviceInfo("WiFiConnection", {expectedThroughput: 80000}, false, false, false, "12h"))
    check(profile.wifiSignal = "good" and profile.surroundPassthrough = false and profile.systemAudioGuide = false, "throughput fallback and no passthrough")
    profile = gatherDeviceProfile(fakeDeviceInfo("WiFiConnection", {}, invalid, invalid, invalid, ""))
    check(profile.wifiSignal = invalid and profile.surroundPassthrough = invalid and profile.systemAudioGuide = invalid and profile.systemClockFormat = invalid, "missing answers stay unknown")
    profile = gatherDeviceProfile(fakeDeviceInfo("WiredConnection", {signal: -90}, false, true, false, "12h"))
    check(profile.connectionType = "wired" and profile.wifiSignal = invalid and profile.surroundPassthrough = true, "wired ignores Wi-Fi details; E-AC3 alone is passthrough")
    print "ALL TESTS PASSED"
end sub

function dispatcharrSyncAppearanceKeysForTest() as object
    return ["channelLogoSize", "roundedGuideLogos", "roundedProgramCells", "trueBlack", "radioDefault", "remoteMap"]
end function

function fakeDeviceInfo(kind as string, connection as object, ac3 as dynamic, eac3 as dynamic, guide as dynamic, clock as string) as object
    return {kind: kind, connection: connection, ac3: ac3, eac3: eac3, guide: guide, clock: clock
        GetConnectionType: function() as string
            return m.kind
        end function
        GetConnectionInfo: function() as object
            return m.connection
        end function
        CanDecodeAudio: function(format as object) as dynamic
            answer = m.ac3
            if format.Codec = "eac3" then answer = m.eac3
            if answer = invalid then return invalid
            return {result: answer}
        end function
        IsAudioGuideEnabled: function() as dynamic
            return m.guide
        end function
        GetClockFormat: function() as string
            return m.clock
        end function
    }
end function

sub check(passed as boolean, message as string)
    if not passed then print "FAIL: "; message : stop
end sub
