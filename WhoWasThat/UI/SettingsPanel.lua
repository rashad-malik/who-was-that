-- Settings: a page in the game's Settings window (Options > AddOns > Who Was That), also
-- opened by the gear in the main window. Drawn by us so it matches the addon's look.
--
-- The game needs the page's frame when the addon loads, so an empty frame is registered
-- then; everything in it is built the first time it's shown. Without a Settings system,
-- the gear shows the same panel as a small window of our own.
local _, ns = ...

local Compat, Theme, Store, Signals, L = ns.Compat, ns.Theme, ns.Store, ns.Signals, ns.L
local C = Theme.colors

local SettingsPanel = {}
ns.SettingsPanel = SettingsPanel

SettingsPanel.KEEP_OPTIONS = { 7, 14, 30, 60, 90, 0 }   -- days; 0 is forever
SettingsPanel.PAD = 16

local panels = {}   -- every built copy of the panel (the Settings page, the fallback window)

local function settings()
    local db = ns.db
    return db and type(db.settings) == "table" and db.settings or nil
end

local function keepLabel(days)
    return days == 0 and L.KEEP_FOREVER or L.KEEP_DAYS:format(days)
end

-- Show the current settings on every built copy.
function SettingsPanel.Refresh()
    local s = settings()
    if not s then return end
    for _, p in ipairs(panels) do
        for days, chip in pairs(p.keepChips) do chip:SetActive(s.keepDays == days) end
        p.skipShortGroups:SetChecked(s.skipShortGroups)
        p.logTargets:SetChecked(s.logTargets)
        p.logWhispers:SetChecked(s.logWhispers)
        p.minimap:SetChecked(s.minimap)
    end
end

local function set(key, value)
    local s = settings()
    if not s or not ns.Main.CanEdit() then return end
    s[key] = value
    if key == "minimap" then ns.MinimapButton.Apply() end
    SettingsPanel.Refresh()
end

function SettingsPanel.DeleteAll()
    local db = ns.db
    if not db or not ns.Main.CanEdit() then return end
    local removed = Store.DeleteAll(db)
    ns.Session.Start(Compat.Now())
    ns.Search.Forget()
    ns.Window.selection:Clear()
    Signals.Fire("DataChanged", true)
    Compat.Print("|cff7cc4ff" .. L.CHAT_PREFIX .. "|r " .. L.DELETED:format(removed))
end

local function confirmDelete()
    ns.Confirm.Show(L.DELETE_TITLE, L.DELETE_TEXT, {
        { label = L.DELETE_CONFIRM, danger = true, onClick = SettingsPanel.DeleteAll },
        { label = L.CANCEL },
    })
end

-- Section heading with a short muted line under it.
local function heading(p, text, y)
    local h = Theme.Text(p, "body", C.text)
    h:SetPoint("TOPLEFT", SettingsPanel.PAD, y)
    h:SetText(text)
    return h
end

local function build(p)
    p.built = true
    local pad = SettingsPanel.PAD

    local title = Theme.Text(p, "title", C.text)
    title:SetPoint("TOPLEFT", pad, -16)
    title:SetText(L.ADDON_TITLE)
    local intro = Theme.Text(p, "small", C.muted)
    intro:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    intro:SetPoint("RIGHT", -pad, 0)
    intro:SetWordWrap(true)
    intro:SetText(L.SETTINGS_INTRO)

    -- Keep players for
    heading(p, L.KEEP_PLAYERS_FOR, -84)
    p.keepChips = {}
    local previous
    for _, days in ipairs(SettingsPanel.KEEP_OPTIONS) do
        local chip = Theme.Chip(p, keepLabel(days), function() set("keepDays", days) end)
        if previous then
            chip:SetPoint("LEFT", previous, "RIGHT", 6, 0)
        else
            chip:SetPoint("TOPLEFT", pad, -108)
        end
        p.keepChips[days] = chip
        previous = chip
    end
    local keepNote = Theme.Text(p, "small", C.muted)
    keepNote:SetPoint("TOPLEFT", pad, -138)
    keepNote:SetPoint("RIGHT", -pad, 0)
    keepNote:SetWordWrap(true)
    keepNote:SetText(L.KEEP_FOR_NOTE)

    -- Switches, each under the one before: a long description wraps and pushes the rest down.
    p.skipShortGroups = Theme.Toggle(p, L.SKIP_SHORT_GROUPS, L.SKIP_SHORT_GROUPS_NOTE,
        function(on) set("skipShortGroups", on) end)
    p.logTargets = Theme.Toggle(p, L.LOG_TARGETS, L.LOG_TARGETS_NOTE, function(on) set("logTargets", on) end)
    p.logWhispers = Theme.Toggle(p, L.LOG_WHISPERS, L.LOG_WHISPERS_NOTE, function(on) set("logWhispers", on) end)
    p.minimap = Theme.Toggle(p, L.SHOW_MINIMAP, nil, function(on) set("minimap", on) end)
    local above
    for _, toggle in ipairs({ p.skipShortGroups, p.logTargets, p.logWhispers, p.minimap }) do
        if above then
            toggle:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -10)
        else
            toggle:SetPoint("TOPLEFT", pad, -184)
        end
        toggle:SetPoint("RIGHT", -pad, 0)
        above = toggle
    end

    -- Delete all data
    local deleteHeading = heading(p, L.DELETE_HEADING, 0)
    deleteHeading:ClearAllPoints()
    deleteHeading:SetPoint("TOPLEFT", p.minimap, "BOTTOMLEFT", 0, -26)
    p.deleteButton = Theme.Button(p, L.DELETE_BUTTON, confirmDelete)
    p.deleteButton:SetBackdropBorderColor(unpack(C.danger))
    p.deleteButton.label:SetTextColor(unpack(C.danger))
    p.deleteButton:SetPoint("TOPLEFT", deleteHeading, "BOTTOMLEFT", 0, -8)
    local deleteNote = Theme.Text(p, "small", C.muted)
    deleteNote:SetPoint("LEFT", p.deleteButton, "RIGHT", 10, 0)
    deleteNote:SetPoint("RIGHT", -pad, 0)
    deleteNote:SetWordWrap(true)
    deleteNote:SetText(L.DELETE_ALL_NOTE)

    -- Privacy and version
    local privacy = Theme.Text(p, "small", C.faint)
    privacy:SetPoint("TOPLEFT", p.deleteButton, "BOTTOMLEFT", 0, -20)
    privacy:SetPoint("RIGHT", -pad, 0)
    privacy:SetWordWrap(true)
    privacy:SetText(L.PRIVACY_LINE)
    local version = Theme.Text(p, "tiny", C.faint)
    version:SetPoint("TOPLEFT", privacy, "BOTTOMLEFT", 0, -8)
    version:SetText(L.VERSION:format(Compat.GetAddonVersion()))

    panels[#panels + 1] = p
end

-- The page registered with the game's Settings window. Empty until first shown.
local page = Compat.CreateFrame("Frame", "WhoWasThatSettingsPage")
page:Hide()
page:SetScript("OnShow", function(self)
    if not self.built then build(self) end
    SettingsPanel.Refresh()
end)
local category = Compat.AddSettingsPage(page, L.ADDON_TITLE)
SettingsPanel.category = category

local fallback

-- Open settings: the game's Settings window if there is one, otherwise our own.
function SettingsPanel.Open()
    if category and Compat.OpenSettingsPage(category) then return end
    if not fallback then
        fallback = Theme.Dialog("WhoWasThatSettings", 520, 560)
        fallback.title:Hide()
        build(fallback)
    end
    fallback:Show()
    SettingsPanel.Refresh()
end

-- For tests: the built copies.
function SettingsPanel.Panels()
    return panels
end
