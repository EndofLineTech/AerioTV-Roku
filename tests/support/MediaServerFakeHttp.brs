' Stands in for components/MediaServerHttp.brs: canned answers keyed by method and part of the
' address, every request recorded, and a probe that answers for the addresses the test names.
' A request with no route fails like a network error: status 0.

sub tHttpReset()
    g = GetGlobalAA()
    g.tRoutes = []
    g.tRequests = []
    g.tAnswering = {}
    g.tProbes = []
    g.tBatches = []
    g.tReplies = []
    g.tFiles = {}
    ' What a request learned about servers that did not answer belongs to the network before.
    g.away = invalid
    g.silent = invalid
end sub

' times: how many requests the route answers; -1 for any number. A later route with the same
' address part wins, so a test can override one answer.
sub tRoute(method as string, fragment as string, status as integer, data as dynamic, headers = [] as object, times = -1 as integer)
    GetGlobalAA().tRoutes.unshift({method: method, fragment: fragment, status: status, data: data, headers: headers, times: times})
end sub

function tRequests(fragment = "" as string) as object
    out = []
    for each request in GetGlobalAA().tRequests
        if fragment = "" or instr(1, request.url, fragment) > 0 then out.push(request)
    end for
    return out
end function

function msHttp(method as string, url as string, headers as object, body = "" as string, timeoutMs = 12000 as integer) as object
    failed = {status: 0, data: invalid, headers: [], body: ""}
    if m.top.cancelRequested = true then return failed
    g = GetGlobalAA()
    ' A copy: the caller may change its headers for a retry after this request.
    sent = {}
    sent.append(headers)
    g.tRequests.push({method: method, url: url, headers: sent, body: body, timeoutMs: timeoutMs})
    ' What happens on the screen while this request is on its way, once.
    if g.tMeanwhile <> invalid
        meanwhile = g.tMeanwhile
        g.tMeanwhile = invalid
        meanwhile()
    end if
    for each route in g.tRoutes
        if route.times <> 0 and (route.method = "*" or route.method = method) and instr(1, url, route.fragment) > 0
            if route.times > 0 then route.times = route.times - 1
            text = ""
            data = invalid
            if route.data <> invalid
                text = FormatJson(route.data)
                data = ParseJson(text)
            end if
            return {status: route.status, data: data, headers: route.headers, body: text}
        end if
    end for
    return failed
end function

' Requests sent together. tBatches holds how many each call sent, so a test can tell "at once" from
' "one after another".
function msHttpAll(jobs as object, timeoutMs = 12000 as integer) as object
    GetGlobalAA().tBatches.push(jobs.count())
    out = []
    for each job in jobs
        out.push(msHttp(job.method, job.url, job.headers, msText(job.body), timeoutMs))
    end for
    return out
end function

function msTransfer(job as object, port as object) as dynamic
    return invalid
end function

function msAppVersion() as string
    return "0.3.1"
end function

function msEmbyReplies(question as string, timeoutMs as integer) as object
    GetGlobalAA().tAsked = question
    return GetGlobalAA().tReplies
end function

' Every address is tried at once; the most preferred one in tAnswering wins, as msProbeWinner picks.
function probeAll(ordered as object, timeoutMs as integer) as integer
    g = GetGlobalAA()
    states = []
    for each entry in ordered
        g.tProbes.push(entry.uri)
        if g.tAnswering[entry.uri] = true then states.push("ok") else states.push("failed")
    end for
    winner = msProbeWinner(states)
    if winner < 0 then return -1
    return winner
end function

function msReadFile(path as string) as string
    text = GetGlobalAA().tFiles[path]
    if text = invalid then return ""
    return text
end function

function msWriteFile(path as string, text as string) as boolean
    GetGlobalAA().tFiles[path] = text
    return true
end function
