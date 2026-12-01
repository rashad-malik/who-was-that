-- The look: colours, fonts and the flat building blocks every panel uses.
local _, ns = ...

local Compat = ns.Compat

local Theme = {}
ns.Theme = Theme

Theme.WHITE = "Interface\\Buttons\\WHITE8X8"
Theme.ICON = "Interface\\Icons\\INV_Misc_Spyglass_03"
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

-- A flat button. tooltip: optional Compat.ShowTooltip lines.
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
        if self.tooltip then Compat.ShowTooltip(self, self.tooltip) end
    end)
    b:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpack(C.button))
        Compat.HideTooltip()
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
        if self.tooltip then Compat.ShowTooltip(self, self.tooltip) end
    end)
    b:SetScript("OnLeave", function(self)
        self.icon:SetVertexColor(unpack(C.muted))
        Compat.HideTooltip()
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
        if self.tooltip then Compat.ShowTooltip(self, self.tooltip) end
    end)
    b:SetScript("OnLeave", function(self)
        self.label:SetTextColor(unpack(C.accent))
        if self.tooltip then Compat.HideTooltip() end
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
