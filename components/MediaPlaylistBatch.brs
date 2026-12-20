' Several playlist searches at once. The playlist has no lookup by TMDB id and its search is
' slow, so one search after another left For You and the holiday collections waiting for minutes.
' Each search still asks the request gate first and reports back to it, like requestJson.

' jobs = [{kind, query, pageSize, page}]. Returns, in the same order, {cards, more} for each;
' a search that failed or ran out of time has no cards.
function playlistSearchBatch(jobs as object, timeoutMs = 12000 as integer) as object
    results = []
    for each job in jobs
        results.push({cards: [], more: false, answered: false})
    end for
    source = m.top.playlist
    if source = invalid or msText(source.baseUrl) = "" then return results
    if source.xtream = true
        for i = 0 to jobs.count() - 1
            if jobs[i].page = 1
                results[i].cards = xtreamIndexSearch(jobs[i].kind, jobs[i].query)
                results[i].answered = true
            end if
        end for
        return results
    end if
    base = normalizeBaseUrl(source.baseUrl)
    m.base = base
    m.key = source.apiKey
    mode = "x-api-key"
    agent = ""
    if m.global <> invalid
        mode = textValue(m.global.authHeaderMode)
        agent = textValue(m.global.httpUserAgent)
    end if
    headers = dispatcharrRequestHeaders(m.key, mode, agent)
    headers["Accept"] = "application/json"
    port = CreateObject("roMessagePort")
    pending = {}
    for i = 0 to jobs.count() - 1
        path = "movies"
        if jobs[i].kind = "series" then path = "series"
        url = base + "/api/vod/" + path + "/?page_size=" + jobs[i].pageSize.toStr() + "&page=" + jobs[i].page.toStr() + "&search=" + msEncode(left(jobs[i].query, 120))
        permit = requestGateAcquire(url, m.key)
        if permit.allowed
            transfer = CreateObject("roUrlTransfer")
            transfer.setMessagePort(port)
            transfer.setCertificatesFile("common:/certs/ca-bundle.crt")
            transfer.setUrl(url)
            transfer.setHeaders(headers)
            transfer.enableEncodings(true)
            if transfer.asyncGetToString()
                pending[transfer.getIdentity().toStr()] = {index: i, transfer: transfer, permit: permit}
            else
                requestGateRelease(permit)
            end if
        end if
    end for
    clock = CreateObject("roTimespan")
    clock.mark()
    while pending.count() > 0 and clock.totalMilliseconds() < timeoutMs and not m.top.cancelRequested
        event = wait(100, port)
        if type(event) = "roUrlEvent" and event.getInt() = 1
            id = event.getSourceIdentity().toStr()
            entry = pending[id]
            if entry <> invalid
                pending.delete(id)
                body = event.getString()
                requestGateReportEvent(entry.permit, event)
                if event.getResponseCode() >= 200 and event.getResponseCode() <= 299 and len(body) < 4194304
                    data = ParseJson(body)
                    results[entry.index].cards = playlistCardsFrom(jobs[entry.index].kind, data)
                    results[entry.index].answered = type(data) = "roAssociativeArray"
                    if type(data) = "roAssociativeArray" then results[entry.index].more = msText(data.next) <> ""
                end if
            end if
        end if
    end while
    for each id in pending
        pending[id].transfer.asyncCancel()
        requestGateRelease(pending[id].permit)
    end for
    return results
end function

' cards = titles to look for. Returns, in the same order, the playlist card for each or invalid.
function playlistMatchBatch(cards as object, timeoutMs = 8000 as integer) as object
    jobs = []
    for each card in cards
        name = CreateObject("roRegex", "\s*\([0-9]{4}\)\s*$", "").replace(card.title, "")
        jobs.push({kind: card.kind, query: name, pageSize: 20, page: 1})
    end for
    found = playlistSearchBatch(jobs, timeoutMs)
    out = []
    ' Which searches answered, so a miss can be told from a search that failed.
    m.batchAnswered = []
    for i = 0 to cards.count() - 1
        out.push(msMatch(found[i].cards, cards[i]))
        m.batchAnswered.push(found[i].answered = true)
    end for
    return out
end function
