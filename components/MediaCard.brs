sub init()
    m.poster = m.top.findNode("poster")
    m.badge = m.top.findNode("badge")
    m.badgeFill = m.top.findNode("badgeFill")
    m.logo = m.top.findNode("logo")
end sub

sub showCard()
    content = m.top.itemContent
    if content = invalid or content.card = invalid then return
    ' A Browse tile's art arrives after the tile is drawn, on the same item.
    if m.watched = invalid or not m.watched.isSameNode(content)
        if m.watched <> invalid then m.watched.unobserveFieldScoped("card")
        content.observeFieldScoped("card", "showCard")
        m.watched = content
    end if
    card = content.card
    action = card.kind = "action"
    for each id in ["actionPlate", "actionLabel"]
        m.top.findNode(id).visible = action
    end for
    for each id in ["back", "placeholder", "poster", "title", "subtitle", "ring", "cornerTl", "cornerTr", "cornerBl", "cornerBr"]
        m.top.findNode(id).visible = not action
    end for
    if action
        m.top.findNode("actionLabel").text = card.title
        plate = "0x14283FFF"
        ink = "0xE8F3FAFF"
        if card.key = "action:signin"
            plate = "0x1AC4D8FF"
            ink = "0x0A1628FF"
        end if
        m.top.findNode("actionPlate").color = plate
        m.top.findNode("actionLabel").color = ink
        for each id in ["badge", "badgeFill", "ratingFill", "rating", "progressTrack", "progressFill", "logoPlate", "logo", "shade", "shadeLow", "artName", "ring", "cornerTl", "cornerTr", "cornerBl", "cornerBr"]
            m.top.findNode(id).visible = false
        end for
        return
    end if
    m.top.findNode("title").text = card.title
    m.top.findNode("placeholder").text = card.title
    subtitle = card.subtitle
    if subtitle = "" and card.year > 0 then subtitle = card.year.toStr()
    m.top.findNode("subtitle").text = subtitle
    ' A Browse tile's art: a studio's or network's logo on its plate, or a collection's backdrop.
    logoTile = card.kind = "brand" and card.poster <> ""
    artTile = card.kind = "collection" and card.poster <> ""
    picture = card.poster
    if logoTile then picture = ""
    m.top.findNode("placeholder").visible = not logoTile
    for each id in ["logoPlate", "logo"]
        m.top.findNode(id).visible = logoTile
    end for
    if logoTile and m.logo.uri <> card.poster then m.logo.uri = card.poster
    ' The logo sits on a tint of its own, as on the other AerioTV apps.
    if logoTile then m.top.findNode("logoPlate").color = msTileHue(card.title)
    for each id in ["shade", "shadeLow", "artName"]
        m.top.findNode(id).visible = artTile
    end for
    if artTile then m.top.findNode("artName").text = card.title
    if m.poster.uri <> picture
        ' Playlist artwork lives on the playlist server and takes the playlist's headers. A card is
        ' reused as rows scroll, so any other picture starts from a plain agent again.
        signed = content.headers <> invalid and content.headers.count() > 0 and msPlaylistArt(picture, msText(content.playlistBase))
        if signed or m.signed = true
            agent = CreateObject("roHttpAgent")
            agent.setCertificatesFile("common:/certs/ca-bundle.crt")
            if signed then agent.setHeaders(content.headers)
            m.poster.setHttpAgent(agent)
        end if
        m.signed = signed
        m.poster.uri = picture
    end if
    shown = card.badge <> ""
    m.badge.visible = shown
    m.badgeFill.visible = shown
    if shown
        m.badge.text = card.badge
        m.badge.width = 0
        width = m.badge.localBoundingRect().width + 28
        if width > 200 then width = 200
        m.badgeFill.width = width
        ' A pill, top right, in the other AerioTV apps' badge colors.
        m.badgeFill.radius = 14
        m.badgeFill.translation = [210 - width, 10]
        m.badge.translation = [224 - width, 10]
        m.badge.width = width - 28
        tone = msPosterBadge(card.badge)
        ' A collection's "This season" tag: amber on dark, top left.
        if card.kind = "collection"
            m.badgeFill.radius = 10
            m.badgeFill.translation = [10, 10]
            m.badge.translation = [24, 10]
            tone = {fill: "0x00000073", ink: "0xFFC24DFF"}
        end if
        m.badgeFill.color = tone.fill
        m.badge.color = tone.ink
    end if
    rating = msRatingText(card.rating)
    if card.kind = "brand" or card.kind = "collection" then rating = ""
    m.top.findNode("rating").visible = rating <> ""
    m.top.findNode("ratingFill").visible = rating <> ""
    if rating <> ""
        label = m.top.findNode("rating")
        label.width = 0
        label.text = rating
        fill = m.top.findNode("ratingFill")
        fill.width = label.localBoundingRect().width + 16
        if fill.width < 44 then fill.width = 44
        fill.translation = [214 - fill.width, 296]
        label.width = fill.width
        label.translation = fill.translation
    end if
    progress = card.progress > 0
    m.top.findNode("progressTrack").visible = progress
    m.top.findNode("progressFill").visible = progress
    if progress then m.top.findNode("progressFill").width = 220 * card.progress
end sub

sub showFocus()
    m.top.findNode("ring").opacity = m.top.focusPercent
    scale = 1.0 + 0.08 * m.top.focusPercent
    m.top.scaleRotateCenter = [110, 165]
    m.top.scale = [scale, scale]
end sub
