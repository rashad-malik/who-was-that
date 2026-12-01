-- The look: colours, fonts and the flat building blocks every panel uses.
local _, ns = ...

local Compat = ns.Compat

local Theme = {}
ns.Theme = Theme

Theme.WHITE = "Interface\\Buttons\\WHITE8X8"
Theme.ICON = "Interface\\Icons\\Ability_Rogue_Disguise"
Theme.CIRCLE_MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

local C = {
    bg = { 0.055, 0.06, 0.07, 0.94 },
    header = { 0.08, 0.085, 0.1, 0.98 },
    border = { 1, 1, 1, 0.08 },
    divider = { 1, 1, 1, 0.06 },
    text = { 0.93, 0.94, 0.96, 1 },
    muted = { 0.6, 0.63, 0.68, 1 },
    faint = { 0.45, 0.48, 0.53, 1 },
    accent = { 0.36, 0.62, 1, 1 },
    hover = { 1, 1, 1, 0.045 },
    selected = { 0.36, 0.62, 1, 0.14 },
    amber = { 0.98, 0.75, 0.3, 1 },
    danger = { 0.95, 0.42, 0.42, 1 },
    amberBg = { 0.98, 0.75, 0.3, 0.1 },
    button = { 0.13, 0.14, 0.16, 1 },
    buttonHover = { 0.18, 0.19, 0.22, 1 },
    chip = { 1, 1, 1, 0.04 },
    chipActive = { 0.36, 0.62, 1, 0.18 },
}
Theme.colors = C

local fonts
function Theme.Fonts()
    if not fonts then
        fonts = {
            title = Compat.MakeFont("WhoWasThatFontTitle", "GameFontHighlight", 14),
            body = Compat.MakeFont("WhoWasThatFontBody", "GameFontHighlight", 13),
            small = Compat.MakeFont("WhoWasThatFontSmall", "GameFontHighlight", 12),
            tiny = Compat.MakeFont("WhoWasThatFontTiny", "GameFontHighlight", 11),
        }
    end
    return fonts
end

function Theme.Backdrop(frame, bg, border)
    frame:SetBackdrop({ bgFile = Theme.WHITE, edgeFile = Theme.WHITE, edgeSize = 1 })
    frame:SetBackdropColor(unpack(bg))
    frame:SetBackdropBorderColor(unpack(border or C.border))
end

function Theme.Text(parent, font, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFontObject(Theme.Fonts()[font or "body"])
    fs:SetTextColor(unpack(color or C.text))
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

function Theme.Fill(parent, color, layer)
    local tex = parent:CreateTexture(nil, layer or "BACKGROUND")
    tex:SetColorTexture(unpack(color))
    return tex
end

-- A flat button. tooltip: optional ns.Tips lines.
function Theme.Button(parent, label, onClick, tooltip)
    local b = Compat.CreateFrame("Button", nil, parent, "BackdropTemplate")
    Theme.Backdrop(b, C.button)
    b.label = Theme.Text(b, "small", C.text)
    b.label:SetPoint("CENTER")
    b.label:SetJustifyH("CENTER")
    b.tooltip = tooltip
    function b.SetLabel(self, text)
        self.label:SetText(text)
        self:SetSize(math.max(self.label:GetStringWidth() + 22, 60), 24)
    end
    b:SetLabel(label)
    b:SetScript("OnEnter", function(self)
        if self:IsEnabled() then self:SetBackdropColor(unpack(C.buttonHover)) end
        if self.tooltip then ns.Tips.Enter(self, self.tooltip) end
    end)
    b:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpack(C.button))
        if self.tooltip then ns.Tips.Leave() end
    end)
    b:SetScript("OnClick", onClick)
    return b
end

-- A small rounded-looking toggle for filters.
function Theme.Chip(parent, label, onClick)
    local chip = Compat.CreateFrame("Button", nil, parent, "BackdropTemplate")
    Theme.Backdrop(chip, C.chip, C.border)
    chip.label = Theme.Text(chip, "small", C.muted)
    chip.label:SetPoint("CENTER")
    chip.label:SetText(label)
    chip:SetSize(chip.label:GetStringWidth() + 18, 22)
    function chip.SetActive(self, active)
        self.active = active
        self:SetBackdropColor(unpack(active and C.chipActive or C.chip))
        self:SetBackdropBorderColor(unpack(active and C.accent or C.border))
        self.label:SetTextColor(unpack(active and C.text or C.muted))
    end
    chip:SetScript("OnClick", onClick)
    chip:SetScript("OnEnter", function(self)
        if not self.active then self.label:SetTextColor(unpack(C.text)) end
    end)
    chip:SetScript("OnLeave", function(self)
        if not self.active then self.label:SetTextColor(unpack(C.muted)) end
    end)
    return chip
end

-- A square icon button with an atlas (or file fallback).
function Theme.IconButton(parent, size, atlas, file, onClick, tooltip)
    local b = Compat.CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    Compat.SetIcon(b.icon, atlas, file)
    b.icon:SetVertexColor(unpack(C.muted))
    b.tooltip = tooltip
    b:SetScript("OnEnter", function(self)
        self.icon:SetVertexColor(unpack(C.text))
        if self.tooltip then ns.Tips.Enter(self, self.tooltip) end
    end)
    b:SetScript("OnLeave", function(self)
        self.icon:SetVertexColor(unpack(C.muted))
        if self.tooltip then ns.Tips.Leave() end
    end)
    b:SetScript("OnClick", onClick)
    return b
end

-- A text-only button in the accent colour.
function Theme.Link(parent, label, onClick)
    local b = Compat.CreateFrame("Button", nil, parent)
    b.label = Theme.Text(b, "small", C.accent)
    b.label:SetPoint("CENTER")
    function b.SetLabel(self, text)
        self.label:SetText(text)
        self:SetSize(self.label:GetStringWidth() + 4, 18)
    end
    b:SetLabel(label)
    b:SetScript("OnEnter", function(self)
        self.label:SetTextColor(1, 1, 1, 1)
        if self.tooltip then ns.Tips.Enter(self, self.tooltip) end
    end)
    b:SetScript("OnLeave", function(self)
        self.label:SetTextColor(unpack(C.accent))
        if self.tooltip then ns.Tips.Leave() end
    end)
    b:SetScript("OnClick", onClick)
    return b
end

-- A flat checkbox look. It ignores the mouse: clicking anywhere on the row toggles it.
function Theme.Checkbox(parent)
    local box = Compat.CreateFrame("Frame", nil, parent, "BackdropTemplate")
    box:SetSize(14, 14)
    box:EnableMouse(false)
    Theme.Backdrop(box, { 0, 0, 0, 0.3 }, { 1, 1, 1, 0.25 })
    box.mark = box:CreateTexture(nil, "OVERLAY")
    box.mark:SetPoint("CENTER")
    box.mark:SetSize(12, 12)
    Compat.SetIcon(box.mark, "common-icon-checkmark", "Interface\\Buttons\\UI-CheckBox-Check")
    function box.SetChecked(self, checked)
        self.checked = checked
        self.mark:SetShown(checked and true or false)
        if checked then
            self:SetBackdropColor(unpack(C.accent))
            self:SetBackdropBorderColor(unpack(C.accent))
        else
            self:SetBackdropColor(0, 0, 0, 0.3)
            self:SetBackdropBorderColor(1, 1, 1, 0.25)
        end
    end
    function box.GetChecked(self) return self.checked end
    box:SetChecked(false)
    return box
end

-- A setting you switch on and off: checkbox, label, and an optional muted line under it.
-- Clicking anywhere on it toggles; onChange(checked) runs after.
function Theme.Toggle(parent, label, description, onChange)
    local b = Compat.CreateFrame("Button", nil, parent)
    b.check = Theme.Checkbox(b)
    b.check:SetPoint("TOPLEFT", 0, -2)
    b.label = Theme.Text(b, "body", C.text)
    b.label:SetPoint("TOPLEFT", 24, 0)
    b.label:SetText(label)
    b:SetHeight(18)
    if description then
        b.description = Theme.Text(b, "small", C.muted)
        b.description:SetPoint("TOPLEFT", b.label, "BOTTOMLEFT", 0, -3)
        b.description:SetPoint("RIGHT", 0, 0)
        b.description:SetJustifyH("LEFT")
        b.description:SetWordWrap(true)
        b.description:SetText(description)
        b:SetHeight(36)
        -- A long description wraps, so grow to fit it once our width is known.
        b:SetScript("OnSizeChanged", function(self)
            local h = 21 + (self.description:GetStringHeight() or 15)
            if math.abs((self:GetHeight() or 0) - h) > 0.5 then self:SetHeight(h) end
        end)
    end
    function b.SetChecked(self, checked) self.check:SetChecked(checked and true or false) end
    function b.GetChecked(self) return self.check:GetChecked() end
    b:SetScript("OnClick", function(self)
        self:SetChecked(not self:GetChecked())
        onChange(self:GetChecked())
    end)
    b:SetScript("OnEnter", function(self) self.label:SetTextColor(1, 1, 1, 1) end)
    b:SetScript("OnLeave", function(self) self.label:SetTextColor(unpack(C.text)) end)
    return b
end

-- Stars: Blizzard's favourite icons when the client has them, otherwise the star raid
-- marker, which every client has. /wwt check lists which atlases exist.
Theme.STAR_ON = { "auctionhouse-icon-favorite", "PetJournal-FavoritesIcon" }
Theme.STAR_OFF = { "auctionhouse-icon-favorite-off" }
Theme.STAR_FILE = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
Theme.NOTE_FILE = "Interface\\Buttons\\UI-GuildButton-PublicNote-Up"

function Theme.SetStarIcon(texture, starred)
    if starred then
        Compat.SetIcon(texture, Theme.STAR_ON, Theme.STAR_FILE)
        texture:SetDesaturated(false)
        texture:SetAlpha(1)
    elseif Compat.SetIcon(texture, Theme.STAR_OFF) then
        texture:SetDesaturated(false)
        texture:SetAlpha(0.75)
    else
        Compat.SetIcon(texture, Theme.STAR_ON, Theme.STAR_FILE)
        texture:SetDesaturated(true)
        texture:SetAlpha(0.3)
    end
end

-- A star toggle, with no hint of its own (the note box title says what starring does).
-- Call SetStarred to show the state; onClick decides what happens.
function Theme.StarButton(parent, size, onClick)
    local b = Compat.CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    function b.SetStarred(self, starred)
        self.starred = starred and true or false
        Theme.SetStarIcon(self.icon, self.starred)
    end
    b:SetStarred(false)
    b:SetScript("OnEnter", function(self)
        if not self.starred then self.icon:SetAlpha(0.8) end
    end)
    b:SetScript("OnLeave", function(self)
        Theme.SetStarIcon(self.icon, self.starred)
    end)
    b:SetScript("OnClick", onClick)
    return b
end

-- A small floating panel with a title and a close button, closed by Esc.
function Theme.Dialog(name, width, height)
    local f = Compat.CreateFrame("Frame", name, nil, "BackdropTemplate")
    f:Hide()
    Theme.Backdrop(f, { 0.05, 0.055, 0.065, 0.98 })
    f:SetSize(width, height)
    f:SetPoint("CENTER", 0, 60)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    Compat.CloseOnEscape(name)

    f.title = Theme.Text(f, "title", C.text)
    f.title:SetPoint("TOPLEFT", 14, -12)
    f.title:SetPoint("RIGHT", -36, 0)
    f.closeButton = Theme.IconButton(f, 14, "uitools-icon-close", "Interface\\Buttons\\UI-StopButton",
        function() f:Hide() end)
    f.closeButton:SetPoint("TOPRIGHT", -12, -12)
    return f
end

-- A coloured dot (circle when the client can mask textures).
function Theme.Dot(parent, size)
    local dot = parent:CreateTexture(nil, "ARTWORK")
    dot:SetSize(size, size)
    dot:SetTexture(Theme.WHITE)
    if parent.CreateMaskTexture then
        local mask = parent:CreateMaskTexture()
        mask:SetTexture(Theme.CIRCLE_MASK, "CLAMPTOBLACKADDITIONAL", "CLAMPTOBLACKADDITIONAL")
        mask:SetAllPoints(dot)
        dot:AddMaskTexture(mask)
    end
    return dot
end
