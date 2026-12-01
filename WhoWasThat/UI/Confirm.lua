-- A small question with up to three buttons, e.g. "Keep their note?".
local _, ns = ...

local Theme = ns.Theme
local C = Theme.colors

local Confirm = {}
ns.Confirm = Confirm

Confirm.NAME = "WhoWasThatConfirm"

local frame

local function build()
    local f = Theme.Dialog(Confirm.NAME, 360, 150)
    frame = f
    f.text = Theme.Text(f, "small", C.muted)
    f.text:SetPoint("TOPLEFT", 14, -40)
    f.text:SetPoint("RIGHT", -14, 0)
    f.text:SetWordWrap(true)
    f.text:SetJustifyV("TOP")
    f.buttons = {}
    for i = 1, 3 do
        f.buttons[i] = Theme.Button(f, "", function()
            local action = f.actions[i]
            f:Hide()
            if action then action() end
        end)
    end
end

-- buttons: { { label = "...", onClick = fn, primary = true, danger = true }, ... }, right
-- to left. danger shows the button in red (for things that can't be undone).
function Confirm.Show(title, text, buttons)
    if not frame then build() end
    frame.title:SetText(title)
    frame.text:SetText(text)
    frame.actions = {}
    local previous
    for i, b in ipairs(frame.buttons) do
        local spec = buttons[i]
        b:ClearAllPoints()
        if spec then
            b:SetLabel(spec.label)
            local border = (spec.danger and C.danger) or (spec.primary and C.accent) or C.border
            b:SetBackdropBorderColor(unpack(border))
            b.label:SetTextColor(unpack(spec.danger and C.danger or C.text))
            if previous then
                b:SetPoint("RIGHT", previous, "LEFT", -8, 0)
            else
                b:SetPoint("BOTTOMRIGHT", -12, 12)
            end
            frame.actions[i] = spec.onClick
            b:Show()
            previous = b
        else
            b:Hide()
        end
    end
    frame:Show()
end

function Confirm.IsShown()
    return frame ~= nil and frame:IsShown()
end

-- For tests: the visible buttons' labels, right to left.
function Confirm.Labels()
    local labels = {}
    for _, b in ipairs(frame and frame.buttons or {}) do
        if b:IsShown() then labels[#labels + 1] = b.label:GetText() end
    end
    return labels
end
