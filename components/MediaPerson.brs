sub showPerson()
    content = m.top.itemContent
    if content = invalid or content.person = invalid then return
    person = content.person
    m.top.findNode("photo").uri = person.photo
    m.top.findNode("initial").text = left(person.name, 1)
    m.top.findNode("name").text = person.name
    m.top.findNode("role").text = person.role
end sub

sub showFocus()
    m.top.findNode("ring").opacity = m.top.focusPercent
    scale = 1.0 + 0.08 * m.top.focusPercent
    m.top.scaleRotateCenter = [110, 165]
    m.top.scale = [scale, scale]
end sub
