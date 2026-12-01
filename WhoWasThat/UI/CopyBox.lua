-- The copy box. Addons can't write to the clipboard, so we show the text already selected
-- in a focused box: the player presses Ctrl+C (Cmd+C on a Mac), we see that, say "Copied"
-- and close.
local _, ns = ...

local Compat, Theme, L = ns.Compat, ns.Theme, ns.L
local C = Theme.colors

local CopyBox = {}
ns.CopyBox = CopyBox

CopyBox.NAME = "WhoWasThatCopyBox"
CopyBox.CLOSE_DELAY = 0.6
CopyBox.MODIFIER_KEYS = { LCTRL = true, RCTRL = true, LMETA = true, RMETA = true }

local frame

local function hint()
    return Compat.IsMac() and L.COPY_HINT_MAC or L.COPY_HINT
end

local function selectAll()
    frame.edit:SetFocus()
    frame.edit:HighlightText()
end

local function build()
    local f = Compat.CreateFrame("Frame", CopyBox.NAME, nil, "BackdropTemplate")
    frame = f
    f:Hide()
    Theme.Backdrop(f, { 0.05, 0.055, 0.065, 0.98 })
    f:SetSize(440, 240)
    f:SetPoint("CENTER", 0, 60)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    Compat.CloseOnEscape(CopyBox.NAME)

    f.title = Theme.Text(f, "title", C.text)
    f.title:SetPoint("TOPLEFT", 14, -12)

    local close = Theme.IconButton(f, 14, "uitools-icon-close", "Interface\\Buttons\\UI-StopButton",
        function() f:Hide() end, { { text = L.CLOSE } })
    close:SetPoint("TOPRIGHT", -12, -12)

    local box = Compat.CreateFrame("Frame", nil, f, "BackdropTemplate")
    Theme.Backdrop(box, { 0, 0, 0, 0.35 })
    box:SetPoint("TOPLEFT", 12, -38)
    box:SetPoint("BOTTOMRIGHT", -12, 36)

    local scroll = Compat.CreateFrame("ScrollFrame", nil, box)
    scroll:SetPoint("TOPLEFT", 8, -6)
    scroll:SetPoint("BOTTOMRIGHT", -8, 6)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = self:GetVerticalScrollRange()
        local value = math.max(0, math.min(range, self:GetVerticalScroll() - delta * 30))
        self:SetVerticalScroll(value)
    end)

    local edit = Compat.CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(Theme.Fonts().small)
    edit:SetTextColor(unpack(C.text))
    edit:SetWidth(396)
    scroll:SetScrollChild(edit)
    f.edit = edit
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", selectAll)

    -- Read-only: put the text back if anything changes it.
    edit:SetScript("OnTextChanged", function(self, userInput)
        if userInput and self:GetText() ~= f.text then
            self:SetText(f.text)
            self:HighlightText()
        end
    end)
    edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    -- A click inside places the cursor and drops the selection; select everything again.
    edit:SetScript("OnMouseUp", function(self) self:HighlightText() end)
    edit:SetScript("OnEscapePressed", function() f:Hide() end)
    edit:SetScript("OnKeyDown", function(self, key)
        if CopyBox.MODIFIER_KEYS[key] then
            -- Ctrl (or Cmd) goes down before C: make sure everything is selected by then,
            -- even if a click or an arrow key cleared the selection.
            self:HighlightText()
        elseif key == "C" and (Compat.IsControlKeyDown() or Compat.IsMetaKeyDown()) then
            CopyBox.OnCopied()
        end
    end)

    f.hint = Theme.Text(f, "small", C.muted)
    f.hint:SetPoint("BOTTOMLEFT", 14, 13)

    f:SetScript("OnHide", function()
        edit:ClearFocus()
        f.closing = false
    end)
end

-- Show text to copy. title: e.g. "Copy 2 players".
function CopyBox.Show(text, title)
    if not frame then build() end
    frame.text = text
    frame.closing = false
    frame.title:SetText(title)
    frame.hint:SetText(hint())
    frame.hint:SetTextColor(unpack(C.muted))
    frame.edit:SetText(text)
    frame:Show()
    selectAll()
end

function CopyBox.OnCopied()
    if not frame or frame.closing then return end
    frame.closing = true
    frame.hint:SetText(L.COPIED)
    frame.hint:SetTextColor(0.45, 0.85, 0.55)
    Compat.After(CopyBox.CLOSE_DELAY, function()
        if frame.closing then frame:Hide() end
    end)
end

function CopyBox.IsShown()
    return frame ~= nil and frame:IsShown()
end

function CopyBox.GetText()
    return frame and frame.text
end
