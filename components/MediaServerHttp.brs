' MediaServerTask's transport: the only code here that talks to the network or the device's files.
' Kept on its own so the tests can stand a fake in for it (tests/support/MediaServerFakeHttp.brs)
' and run every op in MediaServerTask.brs against canned answers.

function msHttp(method as string, url as string, headers as object, body = "" as string, timeoutMs = 12000 as integer) as object
    return msHttpAll([{method: method, url: url, headers: headers, body: body}], timeoutMs)[0]
end function

' Several requests at once, so a slow server never holds up another one's answer. Each job is
' {method, url, headers, body}; the answers come back in the same order, status 0 for one that
' failed, ran out of time or was cancelled.
function msHttpAll(jobs as object, timeoutMs = 12000 as integer) as object
    answers = []
    for i = 0 to jobs.count() - 1
        answers.push({status: 0, data: invalid, headers: [], body: ""})
    end for
    if m.top.cancelRequested then return answers
    port = CreateObject("roMessagePort")
    pending = {}
    for i = 0 to jobs.count() - 1
        transfer = msTransfer(jobs[i], port)
        if transfer <> invalid then pending[transfer.getIdentity().toStr()] = {index: i, transfer: transfer}
    end for
    clock = CreateObject("roTimespan")
    clock.mark()
    while pending.count() > 0 and clock.totalMilliseconds() < timeoutMs and not m.top.cancelRequested
        event = wait(200, port)
        if type(event) = "roUrlEvent" and event.getInt() = 1
            id = event.getSourceIdentity().toStr()
            entry = pending[id]
            if entry <> invalid
                pending.delete(id)
                text = event.getString()
                data = invalid
                first = left(text.trim(), 1)
                if first = "{" or first = "[" then data = ParseJson(text)
                answers[entry.index] = {status: event.getResponseCode(), data: data, headers: event.getResponseHeadersArray(), body: text}
            end if
        end if
    end while
    for each id in pending
        pending[id].transfer.asyncCancel()
    end for
    return answers
end function

' One request on its way, or invalid when it could not start.
function msTransfer(job as object, port as object) as dynamic
    transfer = CreateObject("roUrlTransfer")
    transfer.setMessagePort(port)
    transfer.setUrl(job.url)
    if lcase(left(job.url, 8)) = "https://"
        transfer.setCertificatesFile("common:/certs/ca-bundle.crt")
        transfer.initClientCertificates()
    end if
    transfer.setHeaders(job.headers)
    transfer.retainBodyOnError(true)
    transfer.enableEncodings(true)
    if job.method = "POST" or job.method = "PUT"
        transfer.setRequest(job.method)
        started = transfer.asyncPostFromString(msText(job.body))
    else
        if job.method = "DELETE" then transfer.setRequest("DELETE")
        started = transfer.asyncGetToString()
    end if
    if not started then return invalid
    return transfer
end function

' This app's version, which Emby and Jellyfin list beside the device.
function msAppVersion() as string
    return CreateObject("roAppInfo").getVersion()
end function

' What answers "who is EmbyServer?", or Jellyfin's own question, on the home network, asked the way
' the servers' own apps ask it. Empty when nothing does, or when this network does not pass
' broadcasts on.
function msEmbyReplies(question as string, timeoutMs as integer) as object
    out = []
    socket = CreateObject("roDatagramSocket")
    if socket = invalid then return out
    port = CreateObject("roMessagePort")
    socket.setMessagePort(port)
    everyone = CreateObject("roSocketAddress")
    if not everyone.setAddress("255.255.255.255:7359") or not socket.setBroadcast(true) or not socket.setSendToAddress(everyone)
        socket.close()
        return out
    end if
    socket.notifyReadable(true)
    if socket.sendStr(question) > 0
        clock = CreateObject("roTimespan")
        clock.mark()
        while clock.totalMilliseconds() < timeoutMs and out.count() < 24 and not m.top.cancelRequested
            event = wait(100, port)
            if type(event) = "roSocketEvent" and socket.isReadable()
                text = socket.receiveStr(4096)
                if text <> "" then out.push(text)
            end if
        end while
    end if
    socket.close()
    return out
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
