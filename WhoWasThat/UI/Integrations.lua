-- Ways in from the rest of the game: the addon compartment, player right-click menus,
-- key bindings and the minimap button. Each quietly does nothing if this client lacks it.
local _, ns = ...

local Compat, Signals, Theme, L = ns.Compat, ns.Signals, ns.Theme, ns.L

local Integrations = {}
ns.Integrations = Integrations

-- Compartment: same buttons as the minimap button.
Integrations.compartment = Compat.AddToCompartment(L.ADDON_TITLE, Theme.ICON, function(mouseButton)
    if mouseButton == "RightButton" then ns.Window.Toggle() else ns.Card.Toggle() end
end)

-- "Keep (star)" on player right-click menus. Left out while recording is paused: in a
-- battleground the game hides who players are.
Integrations.menus = Compat.AddToUnitMenus(L.ADDON_TITLE, function(guid, name, unit)
    if not ns.Main.IsRecording() then return nil end
    local label = ns.Stars.IsStarred(guid) and L.MENU_UNSTAR or L.MENU_KEEP
    return label, function() ns.Stars.ToggleGUID(guid, name, unit) end
end)

Compat.SetBindings({
    ToggleWindow = function() ns.Window.Toggle() end,
    ToggleCard = function() ns.Card.Toggle() end,
    StarTarget = function() ns.Stars.ToggleUnit("target") end,
}, L.ADDON_TITLE, {
    window = L.BINDING_WINDOW,
    card = L.BINDING_CARD,
    star = L.BINDING_STAR,
})

Signals.On("Loaded", function() ns.MinimapButton.Apply() end)
