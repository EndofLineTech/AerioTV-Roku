' Stands in for source/MediaServerRegistry.brs: an in-memory registry with the same calls the
' store makes (read, write, exists, delete, flush, getKeyList; getSectionList on the root).

sub tRegistryReset()
    g = GetGlobalAA()
    g.tRegistryData = {}
    g.tRegistryFlushes = 0
    ' A profile a task held to belongs to the registry being thrown away.
    g.msOwnerPin = invalid
end sub

function tRegistryData() as object
    g = GetGlobalAA()
    if g.tRegistryData = invalid then tRegistryReset()
    return g.tRegistryData
end function

' BrightScript objects fold their keys to lower case when listed, so each section keeps the names
' it was given beside the values, as the real registry lists them.
function msRegistrySection(name as string) as object
    return {
        name: name
        store: tRegistryData()
        read: function(key as string) as string
            section = m.store[m.name]
            if section = invalid or section.values[key] = invalid then return ""
            return section.values[key]
        end function
        write: function(key as string, value as string) as boolean
            if m.store[m.name] = invalid then m.store[m.name] = {name: m.name, values: {}, keys: {}}
            m.store[m.name].values[key] = value
            m.store[m.name].keys[key] = key
            return true
        end function
        exists: function(key as string) as boolean
            section = m.store[m.name]
            return section <> invalid and section.values.doesExist(key)
        end function
        delete: function(key as string) as boolean
            section = m.store[m.name]
            if section = invalid or not section.values.doesExist(key) then return false
            section.values.delete(key)
            section.keys.delete(key)
            if section.values.count() = 0 then m.store.delete(m.name)
            return true
        end function
        flush: function() as boolean
            g = GetGlobalAA()
            g.tRegistryFlushes = g.tRegistryFlushes + 1
            return true
        end function
        getKeyList: function() as object
            out = []
            section = m.store[m.name]
            if section <> invalid
                for each key in section.keys
                    out.push(section.keys[key])
                end for
            end if
            return out
        end function
    }
end function

function msRegistryRoot() as object
    return {
        store: tRegistryData()
        getSectionList: function() as object
            out = []
            for each name in m.store
                out.push(m.store[name].name)
            end for
            return out
        end function
        delete: function(name as string) as boolean
            if not m.store.doesExist(name) then return false
            m.store.delete(name)
            return true
        end function
        flush: function() as boolean
            return true
        end function
    }
end function

' The real one is the identity's MD5; any stable name that holds no account name will do here.
function msOwnerKey(identity as string) as string
    return "owner-" + CreateObject("roRegex", "[^a-z0-9]", "").replaceAll(lcase(identity), "")
end function
