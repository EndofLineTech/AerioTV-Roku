' Recommended Settings for this TV. Pure: no roDeviceInfo, registry or node
' access, so tests can drive it with a synthetic profile.
'
' profile (see gatherDeviceProfile): every field may be invalid = unknown.
'   connectionType       "wired" | "wifi"
'   wifiSignal           "weak" | "good"   (Wi-Fi only)
'   surroundPassthrough  Boolean: HDMI/ARC sink accepts Dolby Digital (AC3/E-AC3)
'   systemAudioGuide     Boolean: Roku Audio Guide is on
'   systemClockFormat    "12h" | "24h"
' current: the device preference AA (normalizeDevicePreferences shape).
'
' Only device-local settings are covered. Synced settings (Dispatcharr sync
' appearance mappings: logo size, rounded logos/cells, True Black; account and
' guide scopes) are never recommended. An unknown signal never yields a change,
' and an entry is returned only when the recommended value differs.
function deviceRecommendations(profile as dynamic, current as dynamic) as object
    result = []
    if type(profile) <> "roAssociativeArray" or type(current) <> "roAssociativeArray" then return result

    ' Audio compatibility (Player > Audio compatibility).
    audioMode = textValue(current.audioMode)
    passthrough = profile.surroundPassthrough
    if passthrough = true and audioMode = "aac"
        deviceRecommendationPush(result, "audioMode", "Audio compatibility", audioMode, "auto", "This TV reports Dolby Digital passthrough over HDMI. Automatic keeps surround sound when an AC3 profile is available; Always AAC is stereo only. Surround depends on your receiver or soundbar being on.")
    else if passthrough = false and audioMode = "direct"
        deviceRecommendationPush(result, "audioMode", "Audio compatibility", audioMode, "auto", "This TV reports no Dolby Digital passthrough, so some channels' source audio may be silent. Automatic switches to a compatible audio profile. If you use a receiver or soundbar, check again with it on.")
    end if

    weakWifi = profile.connectionType = "wifi" and profile.wifiSignal = "weak"

    ' Network request timeout (General).
    timeout = current.networkTimeoutSeconds
    if weakWifi and deviceRecommendationIsNumber(timeout)
        if timeout < 30 then deviceRecommendationPush(result, "networkTimeoutSeconds", "Network request timeout", timeout, 30, "The Wi-Fi signal on this TV is weak. A longer timeout lets slow server responses arrive instead of failing.")
    end if

    ' Live startup retries (Player).
    retries = current.liveStartupRetries
    if weakWifi and deviceRecommendationIsNumber(retries)
        if retries < 2 then deviceRecommendationPush(result, "liveStartupRetries", "Live startup retries", retries, 2, "The Wi-Fi signal on this TV is weak. An extra retry recovers channels that fail to start on a dropped packet.")
    end if

    ' Audio Guide (General).
    if profile.systemAudioGuide = true and current.audioGuide <> true
        deviceRecommendationPush(result, "audioGuide", "Audio Guide (screen reader)", current.audioGuide = true, true, "Roku Audio Guide is on for this TV. AerioTV will read rows and settings aloud.")
    end if

    ' Clock format (General).
    clock = textValue(current.clockFormat)
    system = textValue(profile.systemClockFormat)
    if (clock = "12" and system = "24h") or (clock = "24" and system = "12h")
        hours = "24-hour"
        if system = "12h" then hours = "12-hour"
        deviceRecommendationPush(result, "clockFormat", "Clock format", clock, "system", "This TV uses a " + hours + " clock. Following the TV keeps AerioTV's clock the same as the Roku home screen.")
    end if
    return result
end function

sub deviceRecommendationPush(result as object, key as string, title as string, currentValue as dynamic, value as dynamic, reason as string)
    if currentValue = value then return
    result.push({id: key, title: title, key: key, value: value, reason: reason, currentLabel: deviceRecommendationLabel(key, currentValue), recommendedLabel: deviceRecommendationLabel(key, value)})
end sub

function deviceRecommendationIsNumber(value as dynamic) as boolean
    for each kind in ["Integer", "roInt", "roInteger", "LongInteger", "roLongInteger", "Float", "roFloat", "Double", "roDouble"]
        if type(value) = kind then return true
    end for
    return false
end function

function deviceRecommendationLabel(key as string, value as dynamic) as string
    if key = "audioMode"
        if value = "auto" then return "Automatic"
        if value = "direct" then return "Direct source audio"
        if value = "aac" then return "Always AAC"
    end if
    if key = "clockFormat"
        if value = "system" then return "Follow this TV"
        if value = "12" then return "12-hour"
        if value = "24" then return "24-hour"
    end if
    if key = "liveStartupRetries"
        if value = 0 then return "None"
        if value = 1 then return "1 retry"
        if deviceRecommendationIsNumber(value) then return value.toStr() + " retries"
    end if
    if key = "networkTimeoutSeconds" and deviceRecommendationIsNumber(value) then return value.toStr() + " seconds"
    if type(value) = "Boolean" or type(value) = "roBoolean"
        if value then return "On" else return "Off"
    end if
    return textValue(value)
end function
