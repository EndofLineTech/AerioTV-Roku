' Stands in for the media server file in suites that load playback without it: no Plex reports.
sub playlistPlexProgress(item as object, progress as object, identity as string, final as boolean)
end sub

function playlistOnServer(identity as string) as boolean
    return m.tOnServer = true
end function
