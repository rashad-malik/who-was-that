-- The only file that talks to the game. Every Blizzard function, event and UI global the
-- addon uses goes through here, and each one is listed in tools/api_usage.txt (luacheck
-- refuses any global that isn't). When a patch changes something, this is the file to fix.
--
-- Rules for everything in here:
--   * Values from the game may be "secret" (hidden from addons). Check with IsSecret before
--     comparing, joining or storing them, and hand back nil instead.
--   * Anything outside the core API (Settings, Menu, AddonCompartmentFrame...) may not exist
--     on Forever. Check for it and quietly do without.
local ADDON_NAME, ns = ...

local Compat = {}
ns.Compat = Compat

local Names = ns.Names

---------------------------------------------------------------- secret values

function Compat.IsSecret(v)
    if v == nil or issecretvalue == nil then return false end
    return issecretvalue(v) == true
end

-- The value, or nil if the game has hidden it.
function Compat.Safe(v)
    if Compat.IsSecret(v) then return nil end
    return v
end
local Safe = Compat.Safe

-- A non-empty string that isn't secret, or nil. Second return: true if it was secret.
local function safeString(v)
    if Compat.IsSecret(v) then return nil, true end
    if type(v) == "string" and v ~= "" then return v, false end
    return nil, false
end
Compat.SafeString = safeString

-- Call a game function that may be missing or may error on odd input.
local function call(fn, ...)
    if type(fn) ~= "function" then return false end
    return pcall(fn, ...)
end

-- The n-th value a game function returns, or nil if it's missing or errored (so an error
-- message never passes for a real value).
local function nth(n, fn, ...)
    local results = { call(fn, ...) }
    if not results[1] then return nil end
    return results[n + 1]
end

---------------------------------------------------------------- events and timers

local handlers = {}
local missingEvents = {}
local eventFrame

local function dispatch(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do list[i](...) end
end

-- Run fn(...) whenever the event fires. Returns false if this game version doesn't have it.
function Compat.On(event, fn)
    if not handlers[event] then
        if C_EventUtils and C_EventUtils.IsEventValid then
            local ok, valid = call(C_EventUtils.IsEventValid, event)
            if ok and valid == false then
                missingEvents[event] = true
                return false
            end
        end
        if not eventFrame then
            eventFrame = CreateFrame("Frame")
            eventFrame:SetScript("OnEvent", dispatch)
        end
        if not pcall(eventFrame.RegisterEvent, eventFrame, event) then
            missingEvents[event] = true
            return false
        end
        handlers[event] = {}
    end
    local list = handlers[event]
    list[#list + 1] = fn
    return true
end

function Compat.After(seconds, fn)
    C_Timer.After(seconds, fn)
end

---------------------------------------------------------------- addon, chat and commands

-- Hands the saved data to `load` once the game has read it from disk, and stores whatever
-- table `load` returns, so the game writes that back on logout or reload.
function Compat.OnSavedDataReady(load)
    Compat.On("ADDON_LOADED", function(name)
        if name ~= ADDON_NAME then return end
        WhoWasThatDB = load(WhoWasThatDB)
    end)
end

-- Local chat output only: this goes to your own chat window and nobody else sees it.
function Compat.Print(text)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(text)
    end
end

function Compat.RegisterSlash(handler)
    SLASH_WHOWASTHAT1 = "/wwt"
    SlashCmdList.WHOWASTHAT = handler
end

function Compat.GetAddonVersion()
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        local ok, version = call(C_AddOns.GetAddOnMetadata, ADDON_NAME, "Version")
        -- The packager replaces @project-version@; a working copy still has the token.
        if ok and type(version) == "string" and not version:find("^@") then return version end
        if ok and type(version) == "string" then return ns.L.DEV_VERSION end
    end
    return "?"
end

function Compat.GetClientInfo()
    local version, build, buildDate, interface = GetBuildInfo()
    return {
        version = tostring(version),
        build = tostring(build),
        date = tostring(buildDate),
        interface = tostring(interface),
    }
end

---------------------------------------------------------------- time

function Compat.Now()
    return GetServerTime()
end

-- Local date and time text for a timestamp, e.g. Compat.FormatTime("%H:%M", t).
-- "*t" returns a date table instead, as in Lua's os.date.
function Compat.FormatTime(pattern, t)
    return date(pattern, t)
end

-- A timestamp from a local date table.
function Compat.MakeTime(dateTable)
    return time(dateTable)
end

-- Writes saved data to disk by reloading the interface (WoW only writes it on logout or
-- reload).
function Compat.ReloadUI()
    C_UI.Reload()
end

---------------------------------------------------------------- UI building blocks
-- Methods on frames we created (SetPoint, SetText...) are called directly by the UI files;
-- everything global goes through here.

local function keyDown(fn)
    local ok, down = call(fn)
    return ok and Safe(down) == true
end

function Compat.IsShiftKeyDown() return keyDown(IsShiftKeyDown) end
function Compat.IsControlKeyDown() return keyDown(IsControlKeyDown) end
function Compat.IsMetaKeyDown() return keyDown(IsMetaKeyDown) end
function Compat.IsMac() return keyDown(IsMacClient) end

function Compat.CreateFrame(kind, name, parent, template)
    return CreateFrame(kind, name, parent or UIParent, template)
end

-- Let Esc close a named frame.
function Compat.CloseOnEscape(frameName)
    if type(UISpecialFrames) == "table" then
        table.insert(UISpecialFrames, frameName)
    end
end

-- A font object copied from one of Blizzard's standard ones, at our own size.
function Compat.MakeFont(name, baseName, size)
    local font = CreateFont(name)
    local base = _G[baseName]
    if base then font:CopyFontObject(base) end
    local path, _, flags = font:GetFont()
    if path then font:SetFont(path, size, flags or "") end
    return font
end

function Compat.ClassColor(classFile)
    if classFile and C_ClassColor and C_ClassColor.GetClassColor then
        local ok, color = call(C_ClassColor.GetClassColor, classFile)
        if ok and type(color) == "table" and color.GetRGB then return color:GetRGB() end
    end
    return 0.55, 0.57, 0.6
end

-- The class name in the player's language, from the stored class file name ("ROGUE").
function Compat.ClassName(classFile)
    if type(classFile) ~= "string" then return nil end
    if type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE[classFile] then
        return LOCALIZED_CLASS_NAMES_MALE[classFile]
    end
    return classFile:sub(1, 1) .. classFile:sub(2):lower()
end

function Compat.AtlasExists(atlas)
    if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
    local ok, info = call(C_Texture.GetAtlasInfo, atlas)
    return ok and info ~= nil
end

-- Use the first atlas this client has (atlas may be a name or a list of names), otherwise
-- a texture file. Returns true when an atlas was used.
function Compat.SetIcon(texture, atlas, file)
    local atlases = type(atlas) == "table" and atlas or { atlas }
    for i = 1, #atlases do
        if Compat.AtlasExists(atlases[i]) then
            texture:SetAtlas(atlases[i])
            return true
        end
    end
    if file then texture:SetTexture(file) end
    return false
end

-- The game's own tooltip, shown at once. Only for things that live in the game's UI
-- rather than ours (the minimap button), where players expect the standard behaviour.
-- lines: { { text =, r =, g =, b = } }; the first line is the title, in the game's usual
-- gold unless a colour is given.
Compat.TOOLTIP_TITLE = { 1, 0.82, 0 }

function Compat.ShowGameTooltip(owner, lines)
    if not (GameTooltip and GameTooltip.SetOwner) then return end
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    local gold = Compat.TOOLTIP_TITLE
    for i, l in ipairs(lines) do
        if i == 1 then
            GameTooltip:SetText(l.text, l.r or gold[1], l.g or gold[2], l.b or gold[3])
        else
            GameTooltip:AddLine(l.text, l.r or 1, l.g or 1, l.b or 1)
        end
    end
    GameTooltip:Show()
end

function Compat.HideGameTooltip(owner)
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

-- A font object from a font file. (WoW has no monospace font; Arial Narrow keeps GUIDs
-- compact and clear.)
function Compat.MakeFontFromFile(name, path, size)
    local font = CreateFont(name)
    font:SetFont(path, size, "")
    return font
end

---------------------------------------------------------------- minimap, compartment, menus, keys

function Compat.GetMinimap()
    if type(Minimap) == "table" and Minimap.GetCenter then return Minimap end
    return nil
end

-- Which mouse button opened a compartment entry. Clients have passed it as a string
-- argument or inside a table, so look for either.
local function compartmentButton(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "string" and v:find("Button$") then return v end
        if type(v) == "table" and type(v.buttonName) == "string" then return v.buttonName end
    end
    return "LeftButton"
end

-- An entry in the addon compartment (the addons button by the minimap), if this client
-- has one. onClick(mouseButton). Returns true when added.
function Compat.AddToCompartment(text, icon, onClick)
    if not (AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon) then return false end
    return (pcall(AddonCompartmentFrame.RegisterAddon, AddonCompartmentFrame, {
        text = text,
        icon = icon,
        notCheckable = true,
        func = function(...) onClick(compartmentButton(...)) end,
    }))
end

-- Our own panel as a page in the game's Settings (Options > AddOns). Returns the category,
-- or nil if this client has no Settings system (then the caller shows the panel itself).
function Compat.AddSettingsPage(frame, name)
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then
        return nil
    end
    local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, frame, name)
    if not ok or not category then return nil end
    if not pcall(Settings.RegisterAddOnCategory, category) then return nil end
    return category
end

-- Open the Settings window at our page. Returns true when it worked.
function Compat.OpenSettingsPage(category)
    if not (category and Settings and Settings.OpenToCategory) then return false end
    local id = (type(category.GetID) == "function" and category:GetID()) or category.ID
    return (pcall(Settings.OpenToCategory, id))
end

-- Right-click menus on players: unit frames, chat names, the friends and raid lists.
Compat.UNIT_MENU_TAGS = {
    "MENU_UNIT_PLAYER", "MENU_UNIT_ENEMY_PLAYER", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER",
    "MENU_UNIT_RAID", "MENU_UNIT_FRIEND", "MENU_UNIT_TARGET", "MENU_UNIT_FOCUS",
}

-- The player a menu is about: GUID and the name it shows, or nil. Every value is checked
-- for secrets; in a battleground the unit's GUID may be hidden, and then we add nothing.
local function menuPlayer(context)
    if type(context) ~= "table" then return nil end
    local guid
    local unit = safeString(context.unit)
    if unit then guid = Compat.GetUnitGUID(unit) end
    local location = context.playerLocation
    if not guid and type(location) == "table" and location.GetGUID then
        local ok, value = pcall(location.GetGUID, location)
        guid = ok and (safeString(value)) or nil
    end
    guid = guid or (safeString(context.guid))
    if not guid or not guid:find("^Player%-") then return nil end
    if guid == Compat.GetUnitGUID("player") then return nil end
    local name, server = safeString(context.name), safeString(context.server)
    return guid, name and (server and (name .. "-" .. server) or name) or nil, unit
end

-- Add our entry to every player right-click menu, if this client has Menu.ModifyMenu.
-- describe(guid, name, unit) returns label, onClick (or nil to add nothing).
function Compat.AddToUnitMenus(title, describe)
    if not (Menu and Menu.ModifyMenu) then return false end
    for _, tag in ipairs(Compat.UNIT_MENU_TAGS) do
        pcall(Menu.ModifyMenu, tag, function(_, root, context)
            local guid, name, unit = menuPlayer(context)
            if not guid then return end
            local label, onClick = describe(guid, name, unit)
            if not label then return end
            root:CreateDivider()
            root:CreateTitle(title)
            root:CreateButton(label, onClick)
        end)
    end
    return true
end

-- Key bindings (Bindings.xml) call WhoWasThatBindings.<name>(); the labels show in the
-- game's Key Bindings screen, in a "Who Was That" section (Bindings.xml sets that).
function Compat.SetBindings(actions, labels)
    WhoWasThatBindings = actions
    BINDING_NAME_WHOWASTHAT_WINDOW = labels.window
    BINDING_NAME_WHOWASTHAT_CARD = labels.card
    BINDING_NAME_WHOWASTHAT_STAR = labels.star
end

-- Width of the screen in UI units, for placing tips on the side with room.
function Compat.ScreenWidth()
    return UIParent:GetWidth()
end

-- A virtual list using Blizzard's ScrollBox: only visible rows exist as frames.
-- extentOf(item) gives a row's height; initRow(button, item) fills a recycled Button.
-- Returns { box =, bar =, SetData = function(self, items) } or nil if this client can't.
function Compat.CreateScrollBoxList(parent, extentOf, initRow)
    if not (CreateScrollBoxListLinearView and CreateDataProvider and ScrollUtil
        and ScrollUtil.InitScrollBoxListWithScrollBar) then
        return nil
    end
    local ok, list = pcall(function()
        local box = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
        local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
        local view = CreateScrollBoxListLinearView()
        view:SetElementExtentCalculator(function(_, item) return extentOf(item) end)
        view:SetElementInitializer("Button", initRow)
        ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
        return { box = box, bar = bar }
    end)
    if not ok then return nil end
    local retain = ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition
    function list.SetData(_, items)
        list.box:SetDataProvider(CreateDataProvider(items), retain)
    end
    -- Re-run initRow on the rows on screen (e.g. after a selection change).
    function list.Redraw()
        if list.box.ForEachFrame then
            list.box:ForEachFrame(function(row, item) initRow(row, item) end)
        end
    end
    return list
end

---------------------------------------------------------------- names

-- The game's surname separators, learned from C_NameUtil as names go by.
local separators = {}

local function learnSeparator(full)
    if not (C_NameUtil and C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator) then return end
    local ok, linked = call(C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator, full)
    linked = ok and safeString(linked)
    if linked then
        Names.AddSeparator(separators, Names.LearnSeparator(full, linked))
    end
end

local function joinedName(fn, unit)
    local ok, first, surname = call(fn, unit)
    if not ok then return nil, false end
    if Compat.IsSecret(first) or Compat.IsSecret(surname) then return nil, true end
    -- "Unknown" is what the game says before it has loaded a player's details.
    if first == UNKNOWNOBJECT then return nil, false end
    if type(first) == "string" then learnSeparator(first) end
    return Names.Join(first, safeString(surname), separators), false
end

-- The most complete name the game gives for a unit, as "First Last".
-- Returns nil, true when the game hid it.
function Compat.GetFullName(unit)
    local candidates = {}
    -- A plain loop: ipairs would stop at the first function this client lacks.
    local sources = { UnitNameUnmodified, UnitFullName, UnitName }
    for i = 1, 3 do
        local name, secret = joinedName(sources[i], unit)
        if secret then return nil, true end
        if name then candidates[#candidates + 1] = name end
    end
    return Names.Best(candidates), false
end

-- A sender name from a chat event, as "First Last". Returns nil, true when hidden.
function Compat.NormalizeChatName(name)
    local raw, secret = safeString(name)
    if not raw then return nil, secret end
    learnSeparator(raw)
    return Names.FromChat(raw, separators), false
end

function Compat.GetSurnameSeparators()
    return separators
end

function Compat.ShouldDisplaySurname()
    if not (C_PlayerInfo and C_PlayerInfo.ShouldDisplaySurname) then return nil end
    local ok, show = call(C_PlayerInfo.ShouldDisplaySurname)
    if ok then return Safe(show) end
    return nil
end

---------------------------------------------------------------- units

function Compat.UnitExists(unit)
    local ok, exists = call(UnitExists, unit)
    return ok and Safe(exists) == true
end

-- A unit's GUID. Returns nil, true when the game hid it.
function Compat.GetUnitGUID(unit)
    local ok, guid = call(UnitGUID, unit)
    if not ok then return nil, false end
    return safeString(guid)
end

local function safeNumber(v)
    v = Safe(v)
    if type(v) == "number" then return v end
    return nil
end

-- Whether an event's unit argument is the given token, without touching a secret one.
function Compat.IsUnitToken(unit, token)
    if Compat.IsSecret(unit) then return false end
    return unit == token
end

function Compat.IsGroupUnit(unit)
    if Compat.IsSecret(unit) or type(unit) ~= "string" then return false end
    return unit:find("^party%d") ~= nil or unit:find("^raid%d") ~= nil
end

-- The unit tokens of everyone else in my group, and whether it's a raid.
-- Returns nil when I'm not in a group.
function Compat.GetGroupUnits()
    local okRaid, inRaid = call(IsInRaid)
    local okGroup, inGroup = call(IsInGroup)
    inRaid = okRaid and Safe(inRaid) == true
    inGroup = okGroup and Safe(inGroup) == true
    if not inRaid and not inGroup then return nil end
    local okCount, count = call(GetNumGroupMembers)
    count = okCount and safeNumber(count) or 0
    local units = {}
    if inRaid then
        for i = 1, count do units[#units + 1] = "raid" .. i end
    else
        for i = 1, count - 1 do units[#units + 1] = "party" .. i end
    end
    return units, inRaid
end

-- Everything we keep about another player unit:
-- { guid, name, class, race, level, guild }; level and guild may be nil (out of range).
-- Returns nil for myself, non-players and units that aren't there; nil, true when the
-- game hid who they are.
function Compat.GetUnitInfo(unit)
    if not Compat.UnitExists(unit) then return nil end
    local ok, isPlayer = call(UnitIsPlayer, unit)
    if Compat.IsSecret(isPlayer) then return nil, true end
    if not ok or not isPlayer then return nil end
    local okMe, isMe = call(UnitIsUnit, unit, "player")
    if Compat.IsSecret(isMe) then return nil, true end
    if not okMe or isMe then return nil end

    local guid, guidSecret = Compat.GetUnitGUID(unit)
    if guidSecret then return nil, true end
    if not guid or not guid:find("^Player%-") then return nil end
    local name, nameSecret = Compat.GetFullName(unit)
    if nameSecret then return nil, true end

    local classFile = nth(2, UnitClass, unit)
    local raceName = nth(1, UnitRace, unit)
    local level = safeNumber(nth(1, UnitLevel, unit))
    local guild = nth(1, GetGuildInfo, unit)
    return {
        guid = guid,
        name = name,
        class = (safeString(classFile)),
        race = (safeString(raceName)),
        level = (level and level > 0) and level or nil,
        guild = (safeString(guild)),
    }
end

-- A player known by GUID and a chat-style name (a whisper sender, a name in a menu).
-- Same shape as GetUnitInfo, without guild (the game doesn't say). Returns nil for
-- anything that isn't a player; nil, true when the game hid who it was.
function Compat.GetPlayerByGUID(chatName, guid)
    local id, guidSecret = safeString(guid)
    if guidSecret then return nil, true end
    if not id or not id:find("^Player%-") then return nil end
    local fromChat, chatSecret = Compat.NormalizeChatName(chatName)
    if chatSecret then return nil, true end

    local candidates = { fromChat }
    local info = { guid = id }
    -- localizedClass, englishClass, localizedRace, englishRace, sex, name, realmName, level
    local r = { call(GetPlayerInfoByGUID, id) }
    if r[1] then
        for i = 2, 9 do
            if Compat.IsSecret(r[i]) then return nil, true end
        end
        info.class = safeString(r[3])
        info.race = safeString(r[4])
        local level = safeNumber(r[9])
        info.level = (level and level > 0) and level or nil
        if r[7] ~= UNKNOWNOBJECT then
            -- As with units, the surname comes back where a realm would be.
            candidates[#candidates + 1] = Names.Join(safeString(r[7]), safeString(r[8]), separators)
        end
    end
    local names = {}
    for i = 1, 2 do
        if candidates[i] then names[#names + 1] = candidates[i] end
    end
    info.name = Names.Best(names)
    if not info.name then return nil end
    return info
end

-- Where I am: the instance name inside a dungeon or raid, otherwise the zone.
function Compat.GetPlace()
    local ok, name, instanceType = call(GetInstanceInfo)
    if ok and safeString(instanceType) and instanceType ~= "none" then
        local place = safeString(name)
        if place then return place end
    end
    local okZone, zone = call(GetRealZoneText)
    return okZone and (safeString(zone)) or nil
end

---------------------------------------------------------------- recording restrictions

function Compat.IsInBattleground()
    if not (C_PvP and C_PvP.IsBattleground) then return false end
    local ok, inBattleground = call(C_PvP.IsBattleground)
    return ok and Safe(inBattleground) == true
end

-- Every addon restriction the game knows about, as { name = "...", active = bool }.
-- Returns nil when this game version has no restriction system.
function Compat.GetRestrictions()
    local types = Enum and Enum.AddOnRestrictionType
    if type(types) ~= "table" or not (C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive) then
        return nil
    end
    local list = {}
    for name, value in pairs(types) do
        local ok, active = call(C_RestrictedActions.IsAddOnRestrictionActive, value)
        list[#list + 1] = { name = tostring(name), active = ok and Safe(active) == true }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

---------------------------------------------------------------- diagnostics

-- Whether a listed API exists: "C_PvP.IsBattleground", "Menu.ModifyMenu", or an event.
-- Returns true, false, or nil when it can't be told (events on old clients).
function Compat.ApiExists(kind, name)
    if kind == "event" then
        if missingEvents[name] then return false end
        if C_EventUtils and C_EventUtils.IsEventValid then
            local ok, valid = call(C_EventUtils.IsEventValid, name)
            if ok then return Safe(valid) == true end
        end
        return nil
    end
    local value = _G
    for part in name:gmatch("[^%.]+") do
        if type(value) ~= "table" then return false end
        value = value[part]
    end
    return value ~= nil
end

-- What each name function returns for a unit, for the name test in /wwt check.
-- Each entry: { label = "UnitName", values = { v1, v2 } } with secret values replaced by
-- the marker Compat.SECRET.
Compat.SECRET = {}
local function probe(label, fn, ...)
    local ok, a, b = call(fn, ...)
    if not ok then return { label = label, missing = true } end
    if Compat.IsSecret(a) then a = Compat.SECRET end
    if Compat.IsSecret(b) then b = Compat.SECRET end
    return { label = label, values = { a, b } }
end

function Compat.ProbeNames(unit)
    if not Compat.UnitExists(unit) then return nil end
    local result = {
        probe("UnitName", UnitName, unit),
        probe("UnitFullName", UnitFullName, unit),
        probe("GetUnitName(unit, true)", GetUnitName, unit, true),
        probe("UnitNameUnmodified", UnitNameUnmodified, unit),
    }
    local fullName = result[3].values and result[3].values[1]
    local link
    if type(fullName) == "string" and C_NameUtil and C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator then
        local ok, linked = call(C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator, fullName)
        if ok then link = Compat.IsSecret(linked) and Compat.SECRET or linked end
    end
    return { probes = result, link = link, stored = (Compat.GetFullName(unit)) }
end
