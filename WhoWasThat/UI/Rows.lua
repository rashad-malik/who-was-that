-- One row in a player list: either a day heading or a player. Rows are recycled frames,
-- so Init must set (or clear) everything it shows.
local _, ns = ...

local Compat, Theme, Format, L = ns.Compat, ns.Theme, ns.Format, ns.L
local C = Theme.colors

local Rows = {}
ns.Rows = Rows

Rows.HEADER_HEIGHT = 28
Rows.ROW_HEIGHT = 38
Rows.PAD = 12

function Rows.Extent(item)
    return item.header and Rows.HEADER_HEIGHT or Rows.ROW_HEIGHT
end

-- Hover details: everything we know, "as of" when we saw it, plus the GUID.
local function tinted(text, color, wrap)
    return { text = text, r = color[1], g = color[2], b = color[3], wrap = wrap }
end

function Rows.TooltipLines(guid, p)
    local fmt = Compat.FormatTime
    local r, g, b = Compat.ClassColor(p.c)
    local lines = {
        { text = p.n or L.UNKNOWN, r = r, g = g, b = b },
        tinted(L.AS_OF:format(Format.DateTime(fmt, p.a or p.ls or 0)), C.faint),
    }
    local who = {}
    if p.l then who[#who + 1] = L.LEVEL:format(p.l) end
    if p.r then who[#who + 1] = p.r end
    if p.c then who[#who + 1] = Compat.ClassName(p.c) end
    if #who > 0 then lines[#lines + 1] = { text = table.concat(who, " ") } end
    lines[#lines + 1] = tinted(p.g and ("<" .. p.g .. ">") or L.NO_GUILD, C.muted)
    if p.o and #p.o > 0 then
        lines[#lines + 1] = tinted(L.PREVIOUSLY:format(table.concat(p.o, ", ")), C.muted, true)
    end
    if p.s and #p.s > 0 then
        lines[#lines + 1] = { text = " " }
        lines[#lines + 1] = tinted(L.SEEN, C.muted)
        for _, s in ipairs(p.s) do
            local place = Format.Source(L, s.s) .. (s.z and (Format.DOT .. s.z) or "")
            lines[#lines + 1] = { left = place, right = Format.DateTime(fmt, s.t) }
        end
    end
    if p.nt then
        lines[#lines + 1] = { text = " " }
        lines[#lines + 1] = tinted(L.NOTE, C.muted)
        lines[#lines + 1] = tinted(p.nt, C.text, true)
    end
    lines[#lines + 1] = { text = " " }
    lines[#lines + 1] = { left = L.GUID, right = guid }
    return lines
end

-- What rows do when clicked. The list that owns them sets this:
--   isSelected(guid) -> bool
--   onClick(item)             tick or untick (Shift for a range)
--   onCopy(item)              copy just this player
--   onSelectGroup(item)       tick everyone from their group session
Rows.context = {
    isSelected = function() return false end,
    onClick = function() end,
    onCopy = function() end,
    onSelectGroup = function() end,
}

local TEXT_LEFT = Rows.PAD + 36   -- after the checkbox and the dot

-- The frame tips sit beside (the window that owns the rows); set by that window.
Rows.tipSide = nil

-- Lay out the hover links right to left, showing only the ones that apply.
local function layoutActions(row)
    local item = row.item
    local p = item and item.p
    local links = { row.copyButton }
    row.noteLink:SetShown(ns.Store.CanEditNote(p))
    if row.noteLink:IsShown() then
        row.noteLink:SetLabel(p.nt and L.EDIT_NOTE or L.ADD_NOTE)
        links[#links + 1] = row.noteLink
    end
    row.groupLink:SetShown(Rows.CanSelectGroup(item) and true or false)
    if row.groupLink:IsShown() then links[#links + 1] = row.groupLink end
    local width = 0
    for i, link in ipairs(links) do
        link:ClearAllPoints()
        if i == 1 then
            link:SetPoint("RIGHT", row.actions, "RIGHT")
        else
            link:SetPoint("RIGHT", links[i - 1], "LEFT", -10, 0)
            width = width + 10
        end
        width = width + link:GetWidth()
    end
    row.actions:SetWidth(width)
end

-- Hover actions sit just left of the star; the text makes room for them.
local function setHover(row, on)
    local item = row.item
    on = (on and item and not item.header) and true or false
    row.hover:SetShown(on)
    row.actions:SetShown(on)
    if on then layoutActions(row) end
    local edge = on and row.actions or row.rightEdge
    row.details:SetPoint("RIGHT", edge, "LEFT", -Rows.PAD, 0)
    row.line2:SetPoint("RIGHT", edge, "LEFT", -Rows.PAD, 0)
end

-- The mouse can move from the row onto its own buttons; only leave when it's gone.
local function onLeave(row)
    if row:IsMouseOver() then return end
    setHover(row, false)
    ns.Tips.Leave()
end

function Rows.CanSelectGroup(item)
    return item and item.p and ns.Selection.LatestSession(item.p) ~= nil
end

local function build(row)
    row.built = true
    row.selectedBg = Theme.Fill(row, C.selected, "BACKGROUND")
    row.selectedBg:SetAllPoints()
    row.hover = Theme.Fill(row, C.hover, "BACKGROUND")
    row.hover:SetAllPoints()
    row.hover:Hide()

    -- Heading parts
    row.heading = Theme.Text(row, "tiny", C.faint)
    row.heading:SetPoint("BOTTOMLEFT", Rows.PAD, 6)
    row.rule = Theme.Fill(row, C.divider, "ARTWORK")
    row.rule:SetHeight(1)
    row.rule:SetPoint("LEFT", row.heading, "RIGHT", 8, 0)
    row.rule:SetPoint("RIGHT", -Rows.PAD, 0)

    -- Player parts
    row.check = Theme.Checkbox(row)
    row.check:SetPoint("LEFT", Rows.PAD, 0)
    row.dot = Theme.Dot(row, 8)
    row.dot:SetPoint("LEFT", Rows.PAD + 22, 0)
    row.name = Theme.Text(row, "body", C.text)
    row.name:SetPoint("TOPLEFT", TEXT_LEFT, -5)
    row.details = Theme.Text(row, "small", C.muted)
    row.details:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
    row.line2 = Theme.Text(row, "small", C.faint)
    row.line2:SetPoint("TOPLEFT", TEXT_LEFT, -21)

    -- Always on the right: the star, and a note icon when there's a note.
    row.star = Theme.StarButton(row, 16, function() ns.Stars.Toggle(row.item.guid) end)
    row.star:SetPoint("RIGHT", -Rows.PAD, 0)
    row.rightEdge = row.star
    row.noteIcon = Compat.CreateFrame("Button", nil, row)
    row.noteIcon:SetSize(14, 14)
    row.noteIcon:SetPoint("RIGHT", row.star, "LEFT", -6, 0)
    row.noteIcon.icon = row.noteIcon:CreateTexture(nil, "ARTWORK")
    row.noteIcon.icon:SetAllPoints()
    row.noteIcon.icon:SetTexture(Theme.NOTE_FILE)
    row.noteIcon:SetScript("OnClick", function() ns.Stars.EditNote(row.item.guid) end)
    -- The note replaces the row's tip while the mouse is on the icon.
    row.noteIcon:SetScript("OnEnter", function()
        local p = row.item and row.item.p
        if p and p.nt then
            ns.Tips.Enter(row, { tinted(L.NOTE, C.muted), tinted(p.nt, C.text, true) }, Rows.tipSide)
        end
    end)
    row.noteIcon:SetScript("OnLeave", function() onLeave(row) end)

    -- Hover actions, left of the star and note
    row.actions = Compat.CreateFrame("Frame", nil, row)
    row.actions:SetSize(150, 20)
    row.copyButton = Theme.Link(row.actions, L.COPY, function() Rows.context.onCopy(row.item) end)
    row.noteLink = Theme.Link(row.actions, L.ADD_NOTE, function() ns.Stars.EditNote(row.item.guid) end)
    row.groupLink = Theme.Link(row.actions, L.SELECT_THEIR_GROUP, function() Rows.context.onSelectGroup(row.item) end)
    for _, child in ipairs({ row.copyButton, row.noteLink, row.groupLink, row.star }) do
        child:HookScript("OnLeave", function() onLeave(row) end)
    end

    row:RegisterForClicks("LeftButtonUp")
    row:SetScript("OnClick", function(self)
        if self.item and not self.item.header then Rows.context.onClick(self.item) end
    end)
    row:SetScript("OnEnter", function(self)
        local item = self.item
        if not item or item.header then return end
        setHover(self, true)
        ns.Tips.Enter(self, Rows.TooltipLines(item.guid, item.p), Rows.tipSide)
    end)
    row:SetScript("OnLeave", onLeave)
end

local function showParts(row, isHeader)
    local header = { row.heading, row.rule }
    local player = { row.check, row.dot, row.name, row.details, row.line2, row.star }
    for _, part in ipairs(header) do part:SetShown(isHeader) end
    for _, part in ipairs(player) do part:SetShown(not isHeader) end
    if isHeader then row.noteIcon:Hide() end
end

function Rows.Init(row, item)
    if not row.built then build(row) end
    row.item = item
    if item.header then
        showParts(row, true)
        setHover(row, false)
        row.selectedBg:Hide()
        row.heading:SetText(item.header)
        return
    end
    showParts(row, false)
    local p = item.p
    local selected = Rows.context.isSelected(item.guid)
    row.check:SetChecked(selected)
    row.selectedBg:SetShown(selected)
    row.dot:SetVertexColor(Compat.ClassColor(p.c))
    row.name:SetText(p.n or L.UNKNOWN)
    row.details:SetText(Format.Details(L, Compat.ClassName(p.c), p))
    row.star:SetStarred(p.st)
    row.noteIcon:SetShown(p.nt ~= nil)
    row.rightEdge = p.nt and row.noteIcon or row.star
    row.actions:ClearAllPoints()
    row.actions:SetPoint("RIGHT", row.rightEdge, "LEFT", -10, 0)
    if item.showNote and p.nt then
        row.line2:SetText(p.nt)
    else
        local s = p.s and p.s[1]
        row.line2:SetText(s and Format.Sighting(L, Compat.FormatTime, s) or "")
    end
    setHover(row, false)
    -- Redrawn under the mouse (after a click): keep the hover actions up.
    if row:IsMouseOver() then setHover(row, true) end
end
