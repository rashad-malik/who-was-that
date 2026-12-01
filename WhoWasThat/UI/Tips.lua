-- Our own tooltip, so hovering feels calm:
--   * it appears only once the mouse rests on something (SHOW_DELAY), so sweeping across a
--     row shows nothing;
--   * while one is open, moving to a neighbour swaps the text in place, with no flash;
--   * leaving waits a moment (HIDE_GRACE) before fading out, so crossing a gap doesn't
--     blink it off and on;
--   * it fades in and out with an animation (no OnUpdate polling of our own).
-- It's a flat panel in the addon's style. Rows put it beside the window, level with the
-- row, so it never covers the controls the mouse is moving across.
--
-- Lines use the same shape everywhere:
--   { text =, r =, g =, b =, wrap = }   or   { left =, right = }   ({ text = " " } is a gap)
local _, ns = ...

local Compat, Theme = ns.Compat, ns.Theme
local C = Theme.colors

local Tips = {}
ns.Tips = Tips

Tips.SHOW_DELAY = 0.4
Tips.HIDE_GRACE = 0.15
Tips.FADE = 0.15
Tips.MIN_WIDTH, Tips.MAX_WIDTH = 160, 300
Tips.PAD = 10
Tips.GAP = 6          -- space between the panel and what it sits beside

local panel
local generation = 0  -- bumps on every enter/leave, so stale timers do nothing
local current         -- { owner =, lines =, side = } of what's showing or about to show
local showing = false

local function build()
    panel = Compat.CreateFrame("Frame", "WhoWasThatTip", nil, "BackdropTemplate")
    panel:Hide()
    Theme.Backdrop(panel, { 0.06, 0.065, 0.075, 0.97 })
    panel:SetFrameStrata("TOOLTIP")
    panel:SetClampedToScreen(true)
    panel.lines = {}

    panel.fadeIn = panel:CreateAnimationGroup()
    local fadeIn = panel.fadeIn:CreateAnimation("Alpha")
    fadeIn:SetFromAlpha(0)
    fadeIn:SetToAlpha(1)
    fadeIn:SetDuration(Tips.FADE)
    panel.fadeIn:SetToFinalAlpha(true)

    panel.fadeOut = panel:CreateAnimationGroup()
    local fadeOut = panel.fadeOut:CreateAnimation("Alpha")
    fadeOut:SetFromAlpha(1)
    fadeOut:SetToAlpha(0)
    fadeOut:SetDuration(Tips.FADE)
    panel.fadeOut:SetToFinalAlpha(true)
    panel.fadeOut:SetScript("OnFinished", function() panel:Hide() end)
end

-- A pooled pair of font strings for line i.
local function lineAt(i)
    local line = panel.lines[i]
    if not line then
        line = {
            left = Theme.Text(panel, "small", C.text),
            right = Theme.Text(panel, "small", C.text),
        }
        line.right:SetJustifyH("RIGHT")
        panel.lines[i] = line
    end
    return line
end

local function fill(lines)
    local width, y = Tips.MIN_WIDTH, Tips.PAD
    for i, spec in ipairs(lines) do
        local line = lineAt(i)
        line.left:ClearAllPoints()
        line.right:ClearAllPoints()
        line.left:SetFontObject(Theme.Fonts()[i == 1 and "body" or "small"])
        line.left:SetWidth(0)
        line.left:SetWordWrap(false)
        if spec.right then
            line.left:SetText(spec.left)
            line.left:SetTextColor(unpack(C.muted))
            line.right:SetText(spec.right)
            line.right:Show()
            width = math.max(width, line.left:GetStringWidth() + line.right:GetStringWidth() + 16 + Tips.PAD * 2)
        else
            line.left:SetText(spec.text)
            line.left:SetTextColor(spec.r or C.text[1], spec.g or C.text[2], spec.b or C.text[3])
            line.right:Hide()
            width = math.max(width, line.left:GetStringWidth() + Tips.PAD * 2)
        end
        line.left:Show()
    end
    width = math.min(width, Tips.MAX_WIDTH)
    local inner = width - Tips.PAD * 2
    for i, spec in ipairs(lines) do
        local line = lineAt(i)
        line.left:SetPoint("TOPLEFT", Tips.PAD, -y)
        if spec.right then
            line.right:SetPoint("TOPRIGHT", -Tips.PAD, -y)
            line.left:SetPoint("RIGHT", line.right, "LEFT", -16, 0)
        elseif spec.wrap then
            line.left:SetWordWrap(true)
            line.left:SetWidth(inner)
        else
            line.left:SetWidth(inner)
        end
        local height = spec.text == " " and 4 or math.max(line.left:GetStringHeight() or 0, 12)
        y = y + height + 3
    end
    for i = #lines + 1, #panel.lines do
        panel.lines[i].left:Hide()
        panel.lines[i].right:Hide()
    end
    panel:SetSize(width, y - 3 + Tips.PAD)
end

-- Beside `side` (the window, for rows) on whichever side has room, level with the owner.
local function place(owner, side)
    panel:ClearAllPoints()
    local top = (owner:GetTop() or 0) - (side:GetTop() or 0)
    local room = Compat.ScreenWidth() - (side:GetRight() or 0)
    if room >= panel:GetWidth() + Tips.GAP then
        panel:SetPoint("TOPLEFT", side, "TOPRIGHT", Tips.GAP, top)
    else
        panel:SetPoint("TOPRIGHT", side, "TOPLEFT", -Tips.GAP, top)
    end
end

local function show(fade)
    if not panel then build() end
    fill(current.lines)
    place(current.owner, current.side or current.owner)
    panel.fadeOut:Stop()
    if fade then
        panel:SetAlpha(0)
        panel:Show()
        panel.fadeIn:Play()
    else
        panel.fadeIn:Stop()
        panel:SetAlpha(1)
        panel:Show()
    end
    showing = true
end

-- The mouse arrived on owner. lines: the lines, or a function returning them (or nil for
-- no tip). side: the frame to sit beside (defaults to owner).
function Tips.Enter(owner, lines, side)
    if type(lines) == "function" then lines = lines() end
    generation = generation + 1
    if not lines or #lines == 0 then
        current = nil
        if showing then Tips.Leave() end
        return
    end
    current = { owner = owner, lines = lines, side = side }
    if showing then
        show(false)   -- already open: swap the text in place
        return
    end
    local mine = generation
    Compat.After(Tips.SHOW_DELAY, function()
        if mine == generation and current then show(true) end
    end)
end

-- The mouse left. The tip fades out unless it lands on something else first.
function Tips.Leave()
    generation = generation + 1
    local mine = generation
    current = nil
    Compat.After(Tips.HIDE_GRACE, function()
        if mine ~= generation or not showing then return end
        showing = false
        panel.fadeIn:Stop()
        panel.fadeOut:Play()
    end)
end

-- Give a frame a tip. lines: a list, or a function returning one (called on each hover).
function Tips.Attach(owner, lines, side)
    owner:HookScript("OnEnter", function(self) Tips.Enter(self, lines, side) end)
    owner:HookScript("OnLeave", function() Tips.Leave() end)
end

-- For tests and /wwt check: what the tip says right now, or nil when hidden.
function Tips.Text()
    if not showing or not panel then return nil end
    local out = {}
    for _, line in ipairs(panel.lines) do
        if line.left:IsShown() then
            local text = line.left:GetText() or ""
            if line.right:IsShown() then text = text .. " | " .. (line.right:GetText() or "") end
            out[#out + 1] = text
        end
    end
    return table.concat(out, "\n")
end

function Tips.IsShown()
    return showing
end
