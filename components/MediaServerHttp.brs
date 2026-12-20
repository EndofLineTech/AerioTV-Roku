' MediaServerTask's transport: the only code here that talks to the network or the device's files.
' Kept on its own so the tests can stand a fake in for it (tests/support/MediaServerFakeHttp.brs)
' and run every op in MediaServerTask.brs against canned answers.

function msHttp(method as string, url as string, headers as object, body = "" as string, timeoutMs = 12000 as integer) as object
    failed = {status: 0, data: invalid, headers: [], body: ""}
    if m.top.cancelRequested then return failed
    port = CreateObject("roMessagePort")
    transfer = CreateObject("roUrlTransfer")
    transfer.setMessagePort(port)
    transfer.setUrl(url)
    if lcase(left(url, 8)) = "https://"
        transfer.setCertificatesFile("common:/certs/ca-bundle.crt")
        transfer.initClientCertificates()
    end if
    transfer.setHeaders(headers)
    transfer.retainBodyOnError(true)
    transfer.enableEncodings(true)
    started = false
    if method = "POST" or method = "PUT"
        transfer.setRequest(method)
        started = transfer.asyncPostFromString(body)
    else
        started = transfer.asyncGetToString()
    end if
    if not started then return failed
    clock = CreateObject("roTimespan")
    clock.mark()
    while clock.totalMilliseconds() < timeoutMs and not m.top.cancelRequested
        event = wait(200, port)
        if type(event) = "roUrlEvent" and event.getInt() = 1
            text = event.getString()
            data = invalid
            first = left(text.trim(), 1)
            if first = "{" or first = "[" then data = ParseJson(text)
            return {status: event.getResponseCode(), data: data, headers: event.getResponseHeadersArray(), body: text}
        end if
    end while
    transfer.asyncCancel()
    return failed
end function

' Tries every address at once, so a shared server that never answers costs no extra time.
' Returns the most preferred address that answered, or -1.
function probeAll(ordered as object, timeoutMs as integer) as integer
    port = CreateObject("roMessagePort")
    states = []
    transfers = {}
    for i = 0 to ordered.count() - 1
        transfer = CreateObject("roUrlTransfer")
        transfer.setMessagePort(port)
        transfer.setUrl(ordered[i].uri + "/")
        if lcase(left(ordered[i].uri, 8)) = "https://"
            transfer.setCertificatesFile("common:/certs/ca-bundle.crt")
            transfer.initClientCertificates()
        end if
        transfer.setHeaders(plexHeaders(ordered[i].server.token))
        if transfer.asyncGetToString()
            states.push("pending")
            transfers[transfer.getIdentity().toStr()] = {index: i, transfer: transfer}
        else
            states.push("failed")
        end if
    end for
    clock = CreateObject("roTimespan")
    clock.mark()
    winner = msProbeWinner(states)
    while winner = -1 and clock.totalMilliseconds() < timeoutMs and not m.top.cancelRequested
        event = wait(200, port)
        if type(event) = "roUrlEvent" and event.getInt() = 1
            entry = transfers[event.getSourceIdentity().toStr()]
            if entry <> invalid
                code = event.getResponseCode()
                if code >= 200 and code <= 299 then states[entry.index] = "ok" else states[entry.index] = "failed"
            end if
        end if
        winner = msProbeWinner(states)
    end while
    ' At the time limit, any address that answered beats waiting on a better one.
    if winner < 0
        winner = -1
        for i = 0 to states.count() - 1
            if winner < 0 and states[i] = "ok" then winner = i
        end for
    end if
    for each id in transfers
        transfers[id].transfer.asyncCancel()
    end for
    return winner
end function

' The task's own files (the Xtream title index), read and written here for the same reason.
function msReadFile(path as string) as string
    return ReadAsciiFile(path)
end function

function msWriteFile(path as string, text as string) as boolean
    return WriteAsciiFile(path, text)
end function
