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

-- Hover actions sit over the right end of the row; the text makes room for them.
local function setHover(row, on)
    local item = row.item
    on = on and item and not item.header
    row.hover:SetShown(on and true or false)
    row.actions:SetShown(on and true or false)
    row.groupLink:SetShown((on and Rows.CanSelectGroup(item)) and true or false)
    local edge, point = row, "RIGHT"
    if on then edge, point = row.actions, "LEFT" end
    row.details:SetPoint("RIGHT", edge, point, -Rows.PAD, 0)
    row.line2:SetPoint("RIGHT", edge, point, -Rows.PAD, 0)
end

-- The mouse can move from the row onto its own buttons; only leave when it's gone.
local function onLeave(row)
    if row:IsMouseOver() then return end
    setHover(row, false)
    Compat.HideTooltip()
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

    -- Hover actions
    row.actions = Compat.CreateFrame("Frame", nil, row)
    row.actions:SetPoint("RIGHT", -Rows.PAD, 0)
    row.actions:SetSize(150, 20)
    row.copyButton = Theme.Link(row.actions, L.COPY, function() Rows.context.onCopy(row.item) end)
    row.copyButton.tooltip = { { text = L.COPY_THIS_PLAYER } }
    row.copyButton:SetPoint("RIGHT")
    row.groupLink = Theme.Link(row.actions, L.SELECT_THEIR_GROUP, function() Rows.context.onSelectGroup(row.item) end)
    row.groupLink:SetPoint("RIGHT", row.copyButton, "LEFT", -10, 0)
    for _, child in ipairs({ row.copyButton, row.groupLink }) do
        child:HookScript("OnLeave", function() onLeave(row) end)
    end
    setHover(row, false)

    row:RegisterForClicks("LeftButtonUp")
    row:SetScript("OnClick", function(self)
        if self.item and not self.item.header then Rows.context.onClick(self.item) end
    end)
    row:SetScript("OnEnter", function(self)
        local item = self.item
        if not item or item.header then return end
        setHover(self, true)
        Compat.ShowTooltip(self, Rows.TooltipLines(item.guid, item.p))
    end)
    row:SetScript("OnLeave", onLeave)
end

local function showParts(row, isHeader)
    local header = { row.heading, row.rule }
    local player = { row.check, row.dot, row.name, row.details, row.line2 }
    for _, part in ipairs(header) do part:SetShown(isHeader) end
    for _, part in ipairs(player) do part:SetShown(not isHeader) end
end

function Rows.Init(row, item)
    if not row.built then build(row) end
    row.item = item
    setHover(row, false)
    if item.header then
        showParts(row, true)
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
    local s = p.s and p.s[1]
    row.line2:SetText(s and Format.Sighting(L, Compat.FormatTime, s) or "")
    -- Redrawn under the mouse (after a click): keep the hover actions up.
    if row:IsMouseOver() then setHover(row, true) end
end
