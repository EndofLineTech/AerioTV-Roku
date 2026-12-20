' Checks shared by the media server suites. Each check counts, and a failed one prints what it
' expected before stopping the suite, so a CI log says which rule broke.

sub tCheck(ok as boolean, label as string)
    g = GetGlobalAA()
    if g.tChecks = invalid then g.tChecks = 0
    g.tChecks = g.tChecks + 1
    if not ok
        print "FAILED: "; label
        stop
    end if
end sub

sub tEqual(actual as dynamic, expected as dynamic, label as string)
    a = tText(actual)
    e = tText(expected)
    if a <> e
        print "FAILED: "; label
        print "  expected: "; e
        print "  actual:   "; a
    end if
    tCheck(a = e, label)
end sub

' One canonical text for any value: object keys sorted and lower-cased (BrightScript keys ignore
' case), so two values compare by content. Whole numbers compare the same at any width.
function tText(value as dynamic) as string
    kind = type(value)
    if kind = "roAssociativeArray"
        keys = []
        for each key in value
            keys.push(lcase(key))
        end for
        keys.sort()
        parts = []
        for each key in keys
            parts.push(key + ":" + tText(value[key]))
        end for
        return "{" + parts.join(",") + "}"
    end if
    if kind = "roArray" or kind = "roList"
        parts = []
        for each item in value
            parts.push(tText(item))
        end for
        return "[" + parts.join(",") + "]"
    end if
    if kind = "String" or kind = "roString" then return chr(34) + value + chr(34)
    if kind = "Boolean" or kind = "roBoolean"
        if value then return "true"
        return "false"
    end if
    if kind = "Invalid" or kind = "roInvalid" or kind = "<uninitialized>" then return "null"
    if kind = "Function" or kind = "roFunction" then return "<function>"
    text = FormatJson([value])
    return mid(text, 2, len(text) - 2)
end function

' A JSON sample from tests/fixtures/media-server, by file name without ".json". test.mjs writes
' msFixtureText from those files before the suite runs, so the JSON stays the one source.
function tFixture(name as string) as dynamic
    return ParseJson(msFixtureText(name))
end function

sub tDone(suite as string)
    print suite; ": "; GetGlobalAA().tChecks; " checks"
    print "ALL TESTS PASSED"
end sub
