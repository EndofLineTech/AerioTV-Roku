sub showPill()
    content = m.top.itemContent
    if content = invalid then return
    label = m.top.findNode("label")
    label.text = content.title
    picked = content.picked <> invalid and content.picked = true
    focused = m.top.rowListHasFocus and m.top.focusPercent > 0.5
    fill = "0x14283FFF"
    ink = "0xE8F3FAFF"
    ring = "0x00000000"
    if picked
        fill = "0x1AC4D8FF"
        ink = "0x0A1628FF"
    end if
    if focused
        ring = "0xE8F3FAFF"
        if not picked
            fill = "0xE8F3FAFF"
            ink = "0x0A1628FF"
        end if
    end if
    m.top.findNode("fill").color = fill
    m.top.findNode("ring").color = ring
    label.color = ink
end sub
