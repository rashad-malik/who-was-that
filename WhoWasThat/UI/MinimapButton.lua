-- A small round button on the minimap edge, no library. Left-click: target card.
-- Right-click: main window. Drag it to move it around the edge: it follows the mouse
-- freely and snaps to the nearest point on the edge when let go (no OnUpdate needed).
local _, ns = ...

local Compat, Theme, L = ns.Compat, ns.Theme, ns.L

local MinimapButton = {}
ns.MinimapButton = MinimapButton

MinimapButton.DEFAULT_ANGLE = 225   -- degrees, 0 = right, counter-clockwise; 225 = lower left
MinimapButton.EDGE_OFFSET = 10      -- how far outside the minimap's radius the centre sits

local button

-- Pure helpers, tested directly.
function MinimapButton.AngleFrom(dx, dy)
    local degrees = math.deg(math.atan2(dy, dx))
    if degrees < 0 then degrees = degrees + 360 end
    return degrees
end

function MinimapButton.Offset(angle, radius)
    local r = math.rad(angle)
    return math.cos(r) * radius, math.sin(r) * radius
end

local function ui()
    local db = ns.db
    return db and db.ui or {}
end

local function place(minimap)
    local angle = ui().minimapAngle or MinimapButton.DEFAULT_ANGLE
    local x, y = MinimapButton.Offset(angle, minimap:GetWidth() / 2 + MinimapButton.EDGE_OFFSET)
    button:ClearAllPoints()
    button:SetPoint("CENTER", minimap, "CENTER", x, y)
end

local function build(minimap)
    local b = Compat.CreateFrame("Button", "WhoWasThatMinimapButton", minimap)
    button = b
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:SetMovable(true)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")

    local background = b:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(20, 20)
    background:SetPoint("CENTER")
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(Theme.ICON)
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.icon = icon
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    b:SetScript("OnClick", function(_, mouseButton)
        if b.justDragged then return end
        if mouseButton == "RightButton" then ns.Window.Toggle() else ns.Card.Toggle() end
    end)
    b:SetScript("OnDragStart", function()
        Compat.HideGameTooltip(b)
        b:StartMoving()
    end)
    b:SetScript("OnDragStop", function()
        b:StopMovingOrSizing()
        local bx, by = b:GetCenter()
        local mx, my = minimap:GetCenter()
        ui().minimapAngle = math.floor(MinimapButton.AngleFrom(bx - mx, by - my) + 0.5)
        place(minimap)
        -- Some clients also send a click when a drag ends; ignore that one.
        b.justDragged = true
        Compat.After(0, function() b.justDragged = false end)
    end)
    -- The game's standard tooltip, shown at once, like every other minimap button.
    b:SetScript("OnEnter", function()
        Compat.ShowGameTooltip(b, {
            { text = L.ADDON_TITLE },
            { text = L.MINIMAP_TIP_LEFT, r = 0.8, g = 0.8, b = 0.8 },
            { text = L.MINIMAP_TIP_RIGHT, r = 0.8, g = 0.8, b = 0.8 },
            { text = L.MINIMAP_TIP_DRAG, r = 0.8, g = 0.8, b = 0.8 },
        })
    end)
    b:SetScript("OnLeave", function() Compat.HideGameTooltip(b) end)
    place(minimap)
end

-- Show or hide the button to match the setting. Builds it the first time it's needed.
function MinimapButton.Apply()
    -- Data from a newer version is left as it is, so it may not have settings we know.
    local settings = ns.db and type(ns.db.settings) == "table" and ns.db.settings or {}
    local wanted = settings.minimap ~= false
    local minimap = Compat.GetMinimap()
    if not minimap then return end
    if wanted and not button then build(minimap) end
    if button then button:SetShown(wanted and true or false) end
end

function MinimapButton.Get()
    return button
end
