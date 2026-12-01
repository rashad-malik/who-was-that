-- The target card: a compact panel that follows my current target live. Shows the full
-- name, class and level, guild and GUID, with Keep (star) and Copy. When recording is
-- paused (battlegrounds), an amber notice explains why and both buttons are struck
-- through and disabled.
local _, ns = ...

local Compat, Theme, Format, Signals, L = ns.Compat, ns.Theme, ns.Format, ns.Signals, ns.L
local C = Theme.colors

local Card = {}
ns.Card = Card

Card.NAME = "WhoWasThatCard"
Card.WIDTH = 300
Card.GUID_FONT = "Fonts\\ARIALN.TTF"

local frame
local shown   -- what the card shows now: { guid =, name = } or nil

local function ui()
    local db = ns.db
    return db and db.ui or {}
end

local function savePosition()
    local point, _, relPoint, x, y = frame:GetPoint()
    ui().card = { p = point, rp = relPoint, x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
end

local function restorePosition()
    local pos = ui().card
    frame:ClearAllPoints()
    if type(pos) == "table" and pos.p then
        frame:SetPoint(pos.p, frame:GetParent(), pos.rp, pos.x, pos.y)
    else
        frame:SetPoint("TOP", 0, -140)
    end
end

-- A flat button that can be struck through and disabled while paused.
local function cardButton(parent, label, onClick)
    local b = Theme.Button(parent, label, onClick)
    b.strike = Theme.Fill(b, C.muted, "OVERLAY")
    b.strike:SetHeight(1)
    b.strike:SetPoint("LEFT", b.label, "LEFT", -2, 0)
    b.strike:SetPoint("RIGHT", b.label, "RIGHT", 2, 0)
    b.strike:Hide()
    function b.SetPaused(self, paused)
        self.strike:SetShown(paused)
        if paused then self:Disable() else self:Enable() end
        self.label:SetTextColor(unpack(paused and C.faint or C.text))
    end
    return b
end

local function build()
    local f = Compat.CreateFrame("Frame", Card.NAME, nil, "BackdropTemplate")
    frame = f
    f:Hide()
    Theme.Backdrop(f, C.bg)
    f:SetWidth(Card.WIDTH)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function() f:StartMoving() end)
    f:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        savePosition()
    end)

    f.dot = Theme.Dot(f, 8)
    f.dot:SetPoint("TOPLEFT", 14, -17)
    f.name = Theme.Text(f, "body", C.text)
    f.name:SetPoint("TOPLEFT", 28, -12)
    f.name:SetPoint("RIGHT", -34, 0)
    local close = Theme.IconButton(f, 14, "uitools-icon-close", "Interface\\Buttons\\UI-StopButton",
        function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -10, -12)

    f.details = Theme.Text(f, "small", C.muted)
    f.details:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -4)
    f.details:SetPoint("RIGHT", -14, 0)

    f.empty = Theme.Text(f, "small", C.faint)
    f.empty:SetPoint("TOPLEFT", 14, -14)
    f.empty:SetPoint("RIGHT", -34, 0)
    f.empty:SetText(L.CARD_EMPTY)

    -- GUID in a dark inset box
    f.guidBox = Compat.CreateFrame("Frame", nil, f, "BackdropTemplate")
    Theme.Backdrop(f.guidBox, { 0, 0, 0, 0.35 })
    f.guidBox:SetPoint("TOPLEFT", f.details, "BOTTOMLEFT", 0, -8)
    f.guidBox:SetPoint("RIGHT", -14, 0)
    f.guidBox:SetHeight(24)
    f.guid = f.guidBox:CreateFontString(nil, "OVERLAY")
    f.guid:SetFontObject(Compat.MakeFontFromFile("WhoWasThatFontGuid", Card.GUID_FONT, 13))
    f.guid:SetTextColor(unpack(C.text))
    f.guid:SetPoint("LEFT", 8, 0)
    f.guid:SetJustifyH("LEFT")

    f.keep = cardButton(f, L.KEEP, function()
        if shown then ns.Stars.ToggleUnit("target") end
    end)
    f.keep.star = f.keep:CreateTexture(nil, "ARTWORK")
    f.keep.star:SetSize(13, 13)
    f.keep.star:SetPoint("RIGHT", f.keep.label, "LEFT", -5, 0)
    f.keep:SetPoint("TOPLEFT", f.guidBox, "BOTTOMLEFT", 0, -10)
    f.copy = cardButton(f, L.COPY, function()
        if shown then ns.CopyBox.Show(shown.name .. " " .. shown.guid, L.COPY_ONE) end
    end)
    f.copy:SetPoint("LEFT", f.keep, "RIGHT", 8, 0)

    f.notice = Compat.CreateFrame("Frame", nil, f, "BackdropTemplate")
    Theme.Backdrop(f.notice, C.amberBg, { C.amber[1], C.amber[2], C.amber[3], 0.35 })
    f.notice:SetPoint("LEFT", 12, 0)
    f.notice:SetPoint("RIGHT", -12, 0)
    f.notice.text = Theme.Text(f.notice, "small", C.amber)
    f.notice.text:SetPoint("TOPLEFT", 8, -6)
    f.notice.text:SetPoint("RIGHT", -8, 0)
    f.notice.text:SetWordWrap(true)

    restorePosition()
end

local function setPlayerPartsShown(on)
    for _, part in ipairs({ frame.dot, frame.name, frame.details, frame.guidBox, frame.keep, frame.copy }) do
        part:SetShown(on)
    end
    frame.empty:SetShown(not on)
end

function Card.Refresh()
    if not frame or not frame:IsShown() then return end
    local paused, reason, detail = ns.Main.GetRecordingState()
    local info, hidden = Compat.GetUnitInfo("target")
    shown = nil
    local bottom
    if info and info.name then
        shown = { guid = info.guid, name = info.name }
        setPlayerPartsShown(true)
        frame.dot:SetVertexColor(Compat.ClassColor(info.class))
        frame.name:SetText(info.name)
        frame.details:SetText(Format.Details(L, Compat.ClassName(info.class),
            { l = info.level, g = info.guild }))
        frame.guid:SetText(info.guid)
        local starred = ns.Stars.IsStarred(info.guid)
        Theme.SetStarIcon(frame.keep.star, starred)
        frame.keep:SetLabel(starred and L.KEPT or L.KEEP)
        frame.keep:SetWidth(frame.keep:GetWidth() + 18)
        frame.keep:SetPaused(paused)
        frame.copy:SetPaused(paused)
        bottom = frame.keep
    else
        setPlayerPartsShown(false)
        frame.empty:SetText(hidden and L.CARD_HIDDEN or L.CARD_EMPTY)
        bottom = frame.empty
    end

    frame.notice:SetShown(paused)
    local height
    if paused then
        frame.notice.text:SetText(ns.Recording.Describe(L, paused, reason, detail))
        local textHeight = math.max(frame.notice.text:GetStringHeight() or 0, 14)
        frame.notice:SetHeight(textHeight + 12)
        frame.notice:ClearAllPoints()
        frame.notice:SetPoint("TOPLEFT", bottom, "BOTTOMLEFT", -2, -10)
        frame.notice:SetPoint("RIGHT", -12, 0)
        height = (shown and 132 or 40) + textHeight + 22
    else
        height = shown and 132 or 40
    end
    frame:SetHeight(height)
end

function Card.Show()
    if not frame then build() end
    frame:Show()
    Card.Refresh()
end

function Card.Toggle()
    if frame and frame:IsShown() then
        frame:Hide()
    else
        Card.Show()
    end
end

function Card.IsShown()
    return frame ~= nil and frame:IsShown()
end

-- What the card shows, for tests.
function Card.Shown()
    return shown
end

Compat.On("PLAYER_TARGET_CHANGED", Card.Refresh)
local function onUnit(unit)
    if Compat.IsUnitToken(unit, "target") then Card.Refresh() end
end
Compat.On("UNIT_NAME_UPDATE", onUnit)
Compat.On("UNIT_LEVEL", onUnit)
Signals.On("RecordingChanged", Card.Refresh)
Signals.On("DataChanged", Card.Refresh)
