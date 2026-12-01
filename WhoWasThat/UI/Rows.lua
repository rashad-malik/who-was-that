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

local function build(row)
    row.built = true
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
    row.dot = Theme.Dot(row, 8)
    row.dot:SetPoint("LEFT", Rows.PAD, 0)
    row.name = Theme.Text(row, "body", C.text)
    row.name:SetPoint("TOPLEFT", Rows.PAD + 16, -5)
    row.details = Theme.Text(row, "small", C.muted)
    row.details:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
    row.details:SetPoint("RIGHT", row, "RIGHT", -Rows.PAD, 0)
    row.line2 = Theme.Text(row, "small", C.faint)
    row.line2:SetPoint("TOPLEFT", Rows.PAD + 16, -21)
    row.line2:SetPoint("RIGHT", row, "RIGHT", -Rows.PAD, 0)

    row:SetScript("OnEnter", function(self)
        local item = self.item
        if not item or item.header then return end
        self.hover:Show()
        Compat.ShowTooltip(self, Rows.TooltipLines(item.guid, item.p))
    end)
    row:SetScript("OnLeave", function(self)
        self.hover:Hide()
        Compat.HideTooltip()
    end)
end

local function showParts(row, isHeader)
    local header = { row.heading, row.rule }
    local player = { row.dot, row.name, row.details, row.line2 }
    for _, part in ipairs(header) do if isHeader then part:Show() else part:Hide() end end
    for _, part in ipairs(player) do if isHeader then part:Hide() else part:Show() end end
end

function Rows.Init(row, item)
    if not row.built then build(row) end
    row.item = item
    row.hover:Hide()
    if item.header then
        showParts(row, true)
        row.heading:SetText(item.header)
        return
    end
    showParts(row, false)
    local p = item.p
    row.dot:SetVertexColor(Compat.ClassColor(p.c))
    row.name:SetText(p.n or L.UNKNOWN)
    row.details:SetText(Format.Details(L, Compat.ClassName(p.c), p))
    local s = p.s and p.s[1]
    row.line2:SetText(s and Format.Sighting(L, Compat.FormatTime, s) or "")
end
