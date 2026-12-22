' Picking a Plex server address when every address is tried at once.
' states lists each address in preference order: "pending", "ok" or "failed".
' Returns the index to use, -1 while a better address may still answer, -2 when none did.
function msProbeWinner(states as object) as integer
    for i = 0 to states.count() - 1
        if states[i] = "ok" then return i
        if states[i] = "pending" then return -1
    end for
    return -2
end function

' The addresses to try, in preference order: a named server first, then owned, then shared.
function msProbeOrder(servers as object, wanted as string, limit = 24 as integer) as object
    ordered = []
    for pass = 0 to 2
        for each server in servers
            first = server.id = wanted
            if (pass = 0 and first) or (pass = 1 and not first and server.owned) or (pass = 2 and not first and not server.owned)
                for each connection in server.connections
                    if ordered.count() < limit then ordered.push({server: server, uri: connection.uri, local: msTrue(connection.local), relay: msTrue(connection.relay)})
                end for
            end if
        end for
    end for
    return ordered
end function
