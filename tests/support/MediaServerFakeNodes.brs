' Stands in for components/MediaServerNodes.brs: plain objects with the node calls the media
' server screens make. Nothing runs; a test plays a task's answer back through its observer.

sub tNodesReset()
    g = GetGlobalAA()
    g.tNodes = []
    g.tNodeCount = 0
end sub

function msNewNode(kind as string) as object
    g = GetGlobalAA()
    if g.tNodes = invalid then tNodesReset()
    g.tNodeCount = g.tNodeCount + 1
    node = {
        kind: kind
        id: kind + "#" + g.tNodeCount.toStr()
        observers: {}
        children: []
        state: ""
        observeField: function(field as string, handler as string) as boolean
            m.observers[field] = handler
            return true
        end function
        unobserveField: function(field as string) as boolean
            m.observers.delete(field)
            return true
        end function
        setFocus: function(on as boolean) as boolean
            m.focused = on
            return true
        end function
        appendChild: function(child as object) as boolean
            m.children.push(child)
            return true
        end function
        isSameNode: function(other as dynamic) as boolean
            if type(other) <> "roAssociativeArray" then return false
            return other.id = m.id
        end function
    }
    if kind = "StandardKeyboardDialog" then node.textEditBox = {}
    g.tNodes.push(node)
    return node
end function

' The newest node of a kind, or invalid.
function tLastNode(kind as string) as dynamic
    nodes = GetGlobalAA().tNodes
    if nodes = invalid then return invalid
    for i = nodes.count() - 1 to 0 step -1
        if nodes[i].kind = kind then return nodes[i]
    end for
    return invalid
end function

function tNodesOf(kind as string) as object
    out = []
    if GetGlobalAA().tNodes = invalid then return out
    for each node in GetGlobalAA().tNodes
        if node.kind = kind then out.push(node)
    end for
    return out
end function

' What an observer receives: the node and its new value.
function tEvent(node as dynamic, data as dynamic) as object
    return {node: node, data: data, getRoSGNode: function() as dynamic
        return m.node
    end function, getData: function() as dynamic
        return m.data
    end function}
end function
