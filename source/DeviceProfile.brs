' Builds the deviceRecommendations() profile from roDeviceInfo. Kept apart
' from the pure recommender; pass a stand-in object to test it. Any API that
' returns an unexpected shape leaves its signal invalid (unknown).
function gatherDeviceProfile(info = invalid as dynamic) as object
    if info = invalid then info = CreateObject("roDeviceInfo")
    profile = {connectionType: invalid, wifiSignal: invalid, surroundPassthrough: invalid, systemAudioGuide: invalid, systemClockFormat: invalid}
    if info = invalid then return profile

    kind = info.GetConnectionType()
    if kind = "WiredConnection" then profile.connectionType = "wired"
    if kind = "WiFiConnection"
        profile.connectionType = "wifi"
        profile.wifiSignal = deviceProfileWifiSignal(info.GetConnectionInfo())
    end if

    ' Passthrough probes the HDMI/ARC sink's EDID: it is only true while the
    ' receiver or soundbar reporting Dolby Digital is on.
    ac3 = deviceProfileDecodes(info.CanDecodeAudio({Codec: "ac3", PassThru: 1}))
    eac3 = deviceProfileDecodes(info.CanDecodeAudio({Codec: "eac3", PassThru: 1}))
    if ac3 = true or eac3 = true
        profile.surroundPassthrough = true
    else if ac3 = false and eac3 = false
        profile.surroundPassthrough = false
    end if

    guide = info.IsAudioGuideEnabled()
    if type(guide) = "Boolean" or type(guide) = "roBoolean" then profile.systemAudioGuide = guide

    clock = info.GetClockFormat()
    if clock = "12h" or clock = "24h" then profile.systemClockFormat = clock
    return profile
end function

function deviceProfileDecodes(answer as dynamic) as dynamic
    if type(answer) <> "roAssociativeArray" then return invalid
    if type(answer.result) = "Boolean" or type(answer.result) = "roBoolean" then return answer.result
    return invalid
end function

' Wi-Fi quality from GetConnectionInfo(): signal in dBm when the firmware
' reports it, otherwise expectedThroughput (Kbps). Unknown stays invalid.
function deviceProfileWifiSignal(connection as dynamic) as dynamic
    if type(connection) <> "roAssociativeArray" then return invalid
    signal = connection.signal
    if deviceRecommendationIsNumber(signal)
        if signal < 0
            if signal < -70 then return "weak"
            return "good"
        end if
    end if
    throughput = connection.expectedThroughput
    if deviceRecommendationIsNumber(throughput)
        if throughput > 0
            if throughput < 20000 then return "weak"
            return "good"
        end if
    end if
    return invalid
end function
