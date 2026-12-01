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
function Compat.FormatTime(pattern, t)
    return date(pattern, t)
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
