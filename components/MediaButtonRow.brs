sub init()
    m.top.focusable = true
    m.cells = []
end sub

' Pills as on the other AerioTV apps' TV title pages: 60 high, the first button filled with the
' accent, the rest faint; a request in its blue; the status pill 380 wide and not focusable, with
' its percent and a bar while downloading. They wrap onto a second line when the row is full.
sub drawButtons()
    m.top.removeChildrenIndex(m.top.getChildCount(), 0)
    m.cells = []
    x = 0
    y = 0
    height = 60
    for each item in m.top.items
        kind = item.kind
        if kind = invalid then kind = "normal"
        cell = m.top.createChild("Group")
        label = CreateObject("roSGNode", "Label")
        font = CreateObject("roSGNode", "Font")
        font.uri = "font:BoldSystemFontFile"
        font.size = 22
        label.font = font
        label.text = item.label
        width = label.localBoundingRect().width + 52
        percent = -1
        if item.percent <> invalid then percent = item.percent
        if kind = "status" then width = 380
        if width < 120 then width = 120
        if x > 0 and x + width > m.top.maxWidth
            x = 0
            y += height + 12
        end if
        cell.translation = [x, y]
        cell.scaleRotateCenter = [width / 2, height / 2]
        ring = cell.createChild("AerioSurface")
        ring.translation = [-3, -3]
        ring.width = width + 6
        ring.height = height + 6
        ring.radius = (height + 6) / 2
        fill = cell.createChild("AerioSurface")
        fill.width = width
        fill.height = height
        fill.radius = height / 2
        cell.appendChild(label)
        label.height = height
        label.vertAlign = "center"
        bar = invalid
        tail = invalid
        if kind = "status"
            ' Title and percent on one line, the bar under them; the time left is not drawn on TV.
            small = CreateObject("roSGNode", "Font")
            small.uri = "font:BoldSystemFontFile"
            small.size = 18
            label.font = small
            label.translation = [24, 8]
            label.width = width - 48
            label.height = 26
            label.horizAlign = "left"
            if percent >= 0
                tail = cell.createChild("Label")
                tail.font = small
                tail.text = percent.toStr() + "%"
                tail.width = width - 48
                tail.height = 26
                tail.horizAlign = "right"
                tail.translation = [24, 8]
                track = cell.createChild("AerioSurface")
                track.translation = [24, 40]
                track.width = width - 48
                track.height = 6
                track.radius = 3
                track.color = "0xE8F3FA24"
                bar = cell.createChild("AerioSurface")
                bar.translation = [24, 40]
                bar.width = (width - 48) * percent / 100
                if bar.width < 6 then bar.width = 6
                bar.height = 6
                bar.radius = 3
            else
                label.translation = [24, 0]
                label.height = height
            end if
        else
            label.width = width
            label.horizAlign = "center"
        end if
        m.cells.push({group: cell, ring: ring, fill: fill, label: label, tail: tail, bar: bar, kind: kind, id: item.id, percent: percent})
        x += width + 12
    end for
    m.top.bottom = y + height
    if m.top.focusIndex >= m.cells.count() or not focusable(m.top.focusIndex) then m.top.focusIndex = nextFocusable(-1, 1)
    paint()
end sub

function msNote(item as object) as string
    if item.note = invalid then return ""
    return item.note
end function

function focusable(index as integer) as boolean
    return index >= 0 and index < m.cells.count() and m.cells[index].kind <> "status"
end function

function nextFocusable(from as integer, direction as integer) as integer
    i = from + direction
    while i >= 0 and i < m.cells.count()
        if focusable(i) then return i
        i += direction
    end while
    if focusable(from) then return from
    return 0
end function

sub activate()
    if m.top.active then m.top.setFocus(true)
    paint()
end sub

sub paint()
    for i = 0 to m.cells.count() - 1
        cell = m.cells[i]
        fill = "0xE8F3FA1F"
        ink = "0xE8F3FAFF"
        ring = "0x1AC4D8FF"
        if cell.kind = "primary"
            fill = "0x1AC4D8FF"
            ink = "0x0A1628FF"
            ring = "0xFFFFFFFF"
        else if cell.kind = "request"
            fill = "0x3B9BFFFF"
            ink = "0xFFFFFFFF"
            ring = "0xFFFFFFFF"
        else if cell.kind = "status"
            ' Downloading in its violet, otherwise the requested amber, faint behind the text.
            tone = {fill: "0xFFB02033", ink: "0xFFC24DFF"}
            if cell.percent >= 0 then tone = {fill: "0x8B5CF633", ink: "0xC4B0FFFF"}
            fill = tone.fill
            ink = tone.ink
            ring = left(ink, 8) + "66"
        end if
        focused = m.top.active and i = m.top.focusIndex and cell.kind <> "status"
        if not focused and cell.kind <> "status" then ring = "0x00000000"
        cell.fill.color = fill
        cell.ring.color = ring
        if cell.kind = "status"
            ' A 2-pixel outline in the text color: the ring sits just outside the fill.
            cell.ring.translation = [-2, -2]
            cell.ring.width = cell.fill.width + 4
            cell.ring.height = cell.fill.height + 4
        end if
        cell.label.color = ink
        if cell.tail <> invalid then cell.tail.color = ink
        if cell.bar <> invalid then cell.bar.color = ink
        scale = 1.0
        if focused then scale = 1.04
        cell.group.scale = [scale, scale]
    end for
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or not m.top.active then return false
    if key = "left" or key = "right"
        direction = 1
        if key = "left" then direction = -1
        m.top.focusIndex = nextFocusable(m.top.focusIndex, direction)
        paint()
        return true
    end if
    if key = "OK"
        if focusable(m.top.focusIndex) then m.top.selection = m.cells[m.top.focusIndex].id
        return true
    end if
    if key = "up" or key = "down"
        m.top.exitRequested = key
        return true
    end if
    return false
end function
