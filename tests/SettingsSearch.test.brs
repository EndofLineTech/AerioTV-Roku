sub main()
    full = {version: "1.0.0", movies: "allowed", series: "allowed", dvr: "manage", catchup: "allowed", profilesBaseline: true, permissionsAvailable: true, profileRows: []}

    ' Rail: Search first, Recommended right after General.
    rail = settingsRailEntries(full)
    check(rail[0].page = "search" and rail[0].title = "Search Settings", "Search Settings is the first rail row")
    general = -1
    for r = 0 to rail.count() - 1
        if rail[r].page = "general" then general = r
    end for
    check(general > 0 and rail[general + 1].page = "recommended" and rail[general + 1].title = "Recommended Settings" and rail[general + 1].subtitle = "Tuned for this TV", "Recommended Settings follows General")
    check(rail.count() = settingsHubEntries("", full).count() + 2, "the rail adds exactly two rows")
    child = settingsRailEntries({userRole: "child"})
    check(child.count() = 6 and child[0].page = "search", "Child rail gains only Search")
    for each row in child
        check(row.page <> "recommended", "Recommended Settings follows the General gating")
    end for

    ' Every row on every page has an index entry (keep the index current).
    index = settingsSearchIndex()
    pages = ["connection", "profiles", "permissions", "live", "player", "movies", "dvr", "appearance", "general", "remote", "remotePlayer", "remoteGuide", "about", "whatsNew"]
    for each page in pages
        check(indexHasPage(index, page), "every page name is indexed: " + page)
        for each row in settingsHubEntries(page, full)
            if row.key <> invalid or row.action <> invalid or row.page <> invalid
                if row.action <> "profile-edit"
                    found = false
                    for each entry in index
                        if entry.page = page and (entry.key <> invalid or entry.action <> invalid) and settingsSearchRowMatches(row, entry) then found = true
                        if row.key = invalid and entry.key = invalid and entry.action = invalid and (entry.page = row.page or entry.page = row.action) then found = true
                    end for
                    check(found, "row is indexed: " + page + " / " + row.title)
                end if
            end if
        end for
    end for
    for each page in ["recommended", "licenses", "manage-profiles"]
        check(indexHasPage(index, page), "page is indexed: " + page)
    end for
    restricted = settingsHubEntries("manage-profiles", {userRole: "child"})
    check(settingsSearchRowIndex(restricted, index[index.count() - 1]) = 0, "Manage Profiles row is indexed")

    ' Ranking: case-insensitive, title prefix first.
    entries = [{title: "Show channel logos", page: "live"}, {title: "Logo Size", page: "live"}, {title: "Rounded Guide Logos", page: "live", keywords: "corners"}, {title: "Color theme", page: "appearance", keywords: "palette"}]
    ranked = settingsSearchRank("LOGO", entries)
    check(ranked.count() = 3 and ranked[0].title = "Logo Size", "title prefix ranks first")
    check(ranked[1].title = "Show channel logos" and ranked[2].title = "Rounded Guide Logos", "word prefixes keep index order")
    check(settingsSearchRank("  ", entries).count() = 0, "an empty query has no results")
    check(settingsSearchRank("palette", entries)[0].title = "Color theme", "keywords match")
    check(settingsSearchRank("appearance", entries)[0].title = "Color theme", "page names match")
    check(settingsSearchRank("rounded corners", entries)[0].title = "Rounded Guide Logos", "every query word can match across fields")
    check(settingsSearchRank("xyzzy", entries).count() = 0, "unmatched queries are empty")

    ' Full search with gating.
    results = settingsSearch("timeout", full)
    check(results.count() >= 1 and results[0].key = "networkTimeoutSeconds" and results[0].page = "general" and results[0].pageTitle = "General", "results carry title and page")
    results = settingsSearch("dvr", full)
    check(hasKey(results, "dvrPreRollMinutes") and hasKey(results, "recordingSkipBackSeconds"), "DVR rows appear when the account manages recordings")
    limited = {version: "1.0.0", movies: "denied", series: "denied", dvr: "none", catchup: "denied"}
    results = settingsSearch("dvr", limited)
    check(not hasKey(results, "dvrPreRollMinutes") and not hasKey(results, "recordingSkipBackSeconds"), "capability-gated rows stay hidden")
    check(not hasKey(settingsSearch("skip back", limited), "archiveSkipBackSeconds"), "catch-up rows follow the catch-up permission")
    check(not hasPage(settingsSearch("profiles", limited), "profiles"), "baseline profiles page is hidden without the baseline")
    childModel = {userRole: "child", version: "1.0.0", movies: "allowed", series: "allowed", dvr: "manage", catchup: "allowed"}
    check(settingsSearch("timeout", childModel).count() = 0, "Child search never reaches General")
    check(settingsSearch("theme", childModel).count() > 0, "Child search reaches Appearance")
    check(hasPage(settingsSearch("manage", childModel), "manage-profiles"), "Child search reaches Manage Profiles")
    check(not hasPage(settingsSearch("recommended", childModel), "recommended"), "Child search cannot open Recommended Settings")
    check(hasPage(settingsSearch("recommended", full), "recommended"), "Recommended Settings is searchable")
    remote = settingsSearch("play/pause", full)
    check(remote.count() = 2 and remote[0].action = "remoteSlot" and remote[0].slot = "playPause", "remote slots are searchable on both remote pages")
    check(settingsSearchRootPage("remoteGuide") = "remote" and settingsSearchRootPage("permissions") = "connection" and settingsSearchRootPage("licenses") = "about" and settingsSearchRootPage("live") = "live", "sub-pages resolve to their rail category")
    print "ALL TESTS PASSED"
end sub

function indexHasPage(index as object, page as string) as boolean
    for each entry in index
        if entry.page = page and entry.key = invalid and entry.action = invalid then return true
    end for
    return false
end function

function hasKey(results as object, key as string) as boolean
    for each result in results
        if result.key = key then return true
    end for
    return false
end function

function hasPage(results as object, page as string) as boolean
    for each result in results
        if result.page = page then return true
    end for
    return false
end function

sub check(passed as boolean, message as string)
    if not passed then print "FAIL: "; message : stop
end sub
