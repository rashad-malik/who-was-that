-- A small stand-in for the game's API, enough for Compat.lua. install() puts it in _G,
-- uninstall() takes it out again.
--
-- Secret values are opaque tables: joining one to a string or using it like a string
-- errors, much as in the game, so a test fails if Compat touches one before checking.
local Fake = {}

local SECRET_MT = { __tostring = function() return "<secret>" end }

function Fake.secret()
    return setmetatable({}, SECRET_MT)
end

function Fake.isSecret(v)
    return getmetatable(v) == SECRET_MT
end

function Fake.install()
    local w = {
        units = {
            player = { first = "Sifinja", surname = "Gadeema", guid = "Player-1234-0ABC1234" },
        },
        now = 1764600000,
        timers = {},
        frames = {},
        chat = {},
        restricted = {},
        invalidEvents = {},
        inBattleground = false,
        showSurname = true,
    }

    local function unit(u) return w.units[u] end
    local function unitName(u)
        local x = unit(u)
        if x then return x.first, x.surname end
    end

    local G = {}
    G.issecretvalue = Fake.isSecret
    G.CreateFrame = function()
        local frame = { events = {}, scripts = {} }
        function frame:RegisterEvent(event)
            if w.invalidEvents[event] then error("unknown event " .. event) end
            self.events[event] = true
        end
        function frame:SetScript(name, fn) self.scripts[name] = fn end
        w.frames[#w.frames + 1] = frame
        return frame
    end
    G.C_Timer = { After = function(_, fn) w.timers[#w.timers + 1] = fn end }
    G.C_EventUtils = { IsEventValid = function(event) return not w.invalidEvents[event] end }
    G.C_AddOns = {
        GetAddOnMetadata = function(_, key)
            if key == "Version" then return "1.0.0-test" end
        end,
    }
    G.GetBuildInfo = function() return "1.60.1", "70790", "Nov  3 2026", 16001 end
    G.GetServerTime = function() return w.now end
    G.date = os.date
    G.UnitName = unitName
    G.UnitFullName = unitName
    G.UnitNameUnmodified = unitName
    G.GetUnitName = function(u, showServer)
        local x = unit(u)
        if not x then return nil end
        if Fake.isSecret(x.first) or Fake.isSecret(x.surname) then return Fake.secret() end
        if showServer and x.surname then return x.first .. "-" .. x.surname end
        return x.first
    end
    G.C_NameUtil = {
        ReplaceSurnameSeparatorWithLinkSeparator = function(name) return (name:gsub("%-", ":")) end,
    }
    G.C_PlayerInfo = { ShouldDisplaySurname = function() return w.showSurname end }
    G.UnitExists = function(u) return unit(u) ~= nil end
    G.UnitGUID = function(u)
        local x = unit(u)
        return x and x.guid
    end
    G.C_PvP = { IsBattleground = function() return w.inBattleground end }
    G.Enum = { AddOnRestrictionType = { Combat = 0, Encounter = 1, PvPMatch = 3 } }
    G.C_RestrictedActions = {
        IsAddOnRestrictionActive = function(t) return w.restricted[t] == true end,
    }
    G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) w.chat[#w.chat + 1] = text end }
    G.SlashCmdList = {}

    local saved = {}
    for k, v in pairs(G) do
        saved[k] = rawget(_G, k)
        _G[k] = v
    end

    function w.fire(event, ...)
        for _, frame in ipairs(w.frames) do
            if frame.events[event] and frame.scripts.OnEvent then
                frame.scripts.OnEvent(frame, event, ...)
            end
        end
    end

    function w.runTimers()
        local due = w.timers
        w.timers = {}
        for _, fn in ipairs(due) do fn() end
    end

    function w.slash(msg)
        _G.SlashCmdList.WHOWASTHAT(msg)
    end

    function w.uninstall()
        for k in pairs(G) do _G[k] = saved[k] end
        _G.WhoWasThatDB = nil
        _G.SLASH_WHOWASTHAT1 = nil
    end

    return w
end

return Fake
