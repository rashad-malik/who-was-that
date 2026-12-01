-- A small stand-in for the game's API. install() puts it in _G, uninstall() takes it out.
--
-- Secret values are opaque tables: joining one to a string or using it like a string
-- errors, much as in the game, so a test fails if Compat touches one before checking.
--
-- Frames are permissive: methods the fake doesn't know do nothing, so the real UI code can
-- be built and clicked through in tests.
local Fake = {}

local SECRET_MT = { __tostring = function() return "<secret>" end }

function Fake.secret()
    return setmetatable({}, SECRET_MT)
end

function Fake.isSecret(v)
    return getmetatable(v) == SECRET_MT
end

---------------------------------------------------------------- frames

local function noop() end

local Methods = {}
-- Unknown CamelCase keys are game methods (do nothing); anything else is a plain missing
-- field, as on a real frame, so our own fields like row.built start out nil.
local ObjectMT = {
    __index = function(_, key)
        if Methods[key] then return Methods[key] end
        if type(key) == "string" and key:find("^%u") then return noop end
        return nil
    end,
}

local function newObject(kind, name, parent)
    return setmetatable({
        kind = kind, name = name, parent = parent, scripts = {}, events = {},
        shown = true, text = "", width = 400, height = 300, enabled = true,
    }, ObjectMT)
end
Fake.newObject = newObject

function Methods.SetScript(self, script, fn) self.scripts[script] = fn end
function Methods.GetScript(self, script) return self.scripts[script] end
function Methods.Show(self)
    local was = self.shown
    self.shown = true
    if not was and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Methods.Hide(self)
    local was = self.shown
    self.shown = false
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Methods.IsShown(self) return self.shown end
function Methods.IsVisible(self) return self.shown end
function Methods.SetShown(self, shown) if shown then self:Show() else self:Hide() end end
function Methods.SetText(self, text) self.text = text end
function Methods.GetText(self) return self.text end
function Methods.GetStringWidth(self) return #(self.text or "") * 6 end
function Methods.GetWidth(self) return self.width end
function Methods.GetHeight(self) return self.height end
function Methods.SetWidth(self, w) self.width = w end
function Methods.SetHeight(self, h) self.height = h end
function Methods.SetSize(self, w, h) self.width, self.height = w, h end
function Methods.GetParent(self) return self.parent end
function Methods.GetPoint() return "CENTER", nil, "CENTER", 10, -20 end
function Methods.SetPoint(self, ...)
    self.points = self.points or {}
    self.points[#self.points + 1] = { ... }
end
function Methods.ClearAllPoints(self) self.points = {} end
function Methods.IsEnabled(self) return self.enabled end
function Methods.Enable(self) self.enabled = true end
function Methods.Disable(self) self.enabled = false end
function Methods.CreateFontString(self) return newObject("FontString", nil, self) end
function Methods.CreateTexture(self) return newObject("Texture", nil, self) end
function Methods.CreateMaskTexture(self) return newObject("MaskTexture", nil, self) end
function Methods.GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
function Methods.HighlightText(self) self.highlighted = true end
function Methods.GetTop() return 500 end
function Methods.GetCenter(self) return self.cx or 0, self.cy or 0 end
function Methods.GetRight() return 900 end
function Methods.GetStringHeight() return 14 end
function Methods.SetAlpha(self, alpha) self.alpha = alpha end
-- Animations finish at once in tests.
function Methods.CreateAnimationGroup(self)
    local group = newObject("AnimationGroup", nil, self)
    group.CreateAnimation = function(g) return newObject("Animation", nil, g) end
    group.Play = function(g)
        g.playing = true
        if g.scripts.OnFinished then g.scripts.OnFinished(g) end
    end
    group.Stop = function(g) g.playing = false end
    return group
end
function Methods.SetChecked(self, checked) self.checked = checked end
function Methods.GetChecked(self) return self.checked end

-- Simulate a click or other script on a fake frame.
function Fake.run(frame, script, ...)
    local fn = frame.scripts[script]
    assert(fn, "no " .. script .. " script on this frame")
    return fn(frame, ...)
end

---------------------------------------------------------------- the game

function Fake.install()
    local w = {
        units = {
            player = { first = "Sifinja", surname = "Gadeema", guid = "Player-1234-0ABC1234",
                class = "PRIEST", race = "Human", level = 30 },
        },
        group = nil,          -- nil, "party" or "raid"
        now = 1764600000,
        zone = "Elwynn Forest",
        instance = nil,       -- e.g. { name = "The Deadmines", type = "party" }
        timers = {},
        frames = {},
        chat = {},
        restricted = {},
        invalidEvents = {},
        inBattleground = false,
        showSurname = true,
        reloads = 0,
        tooltip = nil,
    }

    local function unit(u) return w.units[u] end
    local function unitName(u)
        local x = unit(u)
        if x then return x.first, x.surname end
    end
    local function groupSize()
        local n = 1
        for token in pairs(w.units) do
            if token:find("^party") or token:find("^raid") then n = n + 1 end
        end
        if w.group == "raid" then n = n - 1 end   -- in a raid, "player" is one of the raidN units
        return n
    end

    local G = {}
    G.issecretvalue = Fake.isSecret
    G.UIParent = newObject("Frame", "UIParent")
    G.CreateFrame = function(kind, name, parent)
        local frame = newObject(kind, name, parent)
        function frame:RegisterEvent(event)
            if w.invalidEvents[event] then error("unknown event " .. event) end
            self.events[event] = true
        end
        w.frames[#w.frames + 1] = frame
        if name then w.named = w.named or {}; w.named[name] = frame end
        return frame
    end
    G.CreateFont = function(name) return newObject("Font", name) end
    G.GameFontHighlight = newObject("Font", "GameFontHighlight")
    G.UISpecialFrames = {}
    -- The game's tooltip: records its owner and lines.
    G.GameTooltip = newObject("GameTooltip", "GameTooltip")
    G.GameTooltip.shown = false
    function G.GameTooltip.SetOwner(self, owner) self.owner, self.lines = owner, {} end
    function G.GameTooltip.SetText(self, text, r, g, b)
        self.lines, self.titleColor = { text }, { r, g, b }
    end
    function G.GameTooltip.AddLine(self, text) self.lines[#self.lines + 1] = text end
    function G.GameTooltip.IsOwned(self, owner) return self.owner == owner end
    G.Minimap = newObject("Frame", "Minimap")
    G.Minimap.width, G.Minimap.cx, G.Minimap.cy = 140, 1000, 700
    w.compartment = {}
    G.AddonCompartmentFrame = {
        RegisterAddon = function(_, spec) w.compartment[#w.compartment + 1] = spec end,
    }
    -- The game's Settings window: records our page and whether it was opened.
    G.Settings = {
        RegisterCanvasLayoutCategory = function(frame, name)
            w.settingsPage = { ID = 42, frame = frame, name = name }
            function w.settingsPage.GetID(self) return self.ID end
            return w.settingsPage
        end,
        RegisterAddOnCategory = function(category) w.settingsRegistered = category end,
        OpenToCategory = function(id)
            w.settingsOpened = id
            w.settingsPage.frame:Show()
        end,
    }
    w.menus = {}
    G.Menu = {
        ModifyMenu = function(tag, fn)
            w.menus[tag] = w.menus[tag] or {}
            table.insert(w.menus[tag], fn)
        end,
    }
    G.C_Timer = { After = function(seconds, fn) w.timers[#w.timers + 1] = { fn = fn, seconds = seconds } end }
    G.C_EventUtils = { IsEventValid = function(event) return not w.invalidEvents[event] end }
    G.C_AddOns = {
        GetAddOnMetadata = function(_, key)
            if key == "Version" then return "1.0.0-test" end
        end,
    }
    G.C_UI = { Reload = function() w.reloads = w.reloads + 1 end }
    G.GetBuildInfo = function() return "1.60.1", "70790", "Nov  3 2026", 16001 end
    G.GetServerTime = function() return w.now end
    G.date = os.date
    G.time = os.time
    G.UNKNOWNOBJECT = "Unknown"
    G.LOCALIZED_CLASS_NAMES_MALE = { PRIEST = "Priest", ROGUE = "Rogue", WARRIOR = "Warrior", MAGE = "Mage" }
    G.C_ClassColor = {
        GetClassColor = function()
            return { GetRGB = function() return 1, 1, 1 end }
        end,
    }
    G.C_Texture = { GetAtlasInfo = function() return nil end }

    G.UnitName = unitName
    G.UnitFullName = unitName
    G.UnitNameUnmodified = unitName
    G.GetUnitName = function(u, showServer)
        local x = unit(u)
        if not x then return nil end
        if Fake.isSecret(x.first) or Fake.isSecret(x.surname) then return Fake.secret() end
        if showServer and x.surname then return x.first .. " " .. x.surname end
        return x.first
    end
    G.C_NameUtil = {
        ReplaceSurnameSeparatorWithLinkSeparator = function(name) return (name:gsub(" ", "-")) end,
    }
    G.C_PlayerInfo = { ShouldDisplaySurname = function() return w.showSurname end }
    G.UnitExists = function(u) return unit(u) ~= nil end
    G.UnitGUID = function(u)
        local x = unit(u)
        return x and x.guid
    end
    G.UnitIsPlayer = function(u)
        local x = unit(u)
        if not x then return false end
        if x.isPlayer ~= nil then return x.isPlayer end
        return true
    end
    G.UnitIsUnit = function(a, b)
        local x, y = unit(a), unit(b)
        return x ~= nil and x == y
    end
    G.UnitClass = function(u)
        local x = unit(u)
        if x then return G.LOCALIZED_CLASS_NAMES_MALE[x.class or ""], x.class, 1 end
    end
    G.UnitRace = function(u)
        local x = unit(u)
        if x then return x.race, x.race, 1 end
    end
    G.UnitLevel = function(u)
        local x = unit(u)
        return x and (x.level or 0) or 0
    end
    G.GetGuildInfo = function(u)
        local x = unit(u)
        if x and x.guild then return x.guild, "Member", 3 end
    end
    -- Players the game knows by GUID (whisperers): guid -> unit-like table.
    w.byGuid = {}
    G.GetPlayerInfoByGUID = function(guid)
        local x = w.byGuid[guid]
        if not x then return nil end
        return G.LOCALIZED_CLASS_NAMES_MALE[x.class or ""], x.class, x.race, x.race, 2, x.first, x.surname, x.level or 0
    end
    G.IsInGroup = function() return w.group ~= nil end
    G.IsInRaid = function() return w.group == "raid" end
    G.GetNumGroupMembers = function() return w.group and groupSize() or 0 end
    G.GetInstanceInfo = function()
        if w.instance then return w.instance.name, w.instance.type, 1 end
        return "Eastern Kingdoms", "none", 0
    end
    G.GetRealZoneText = function() return w.zone end

    G.IsShiftKeyDown = function() return w.shift == true end
    G.IsControlKeyDown = function() return w.ctrl == true end
    G.IsMetaKeyDown = function() return w.meta == true end
    G.IsMacClient = function() return w.mac == true end

    G.C_PvP = { IsBattleground = function() return w.inBattleground end }
    G.Enum = { AddOnRestrictionType = { Combat = 0, Encounter = 1, PvPMatch = 3, Map = 4 } }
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

    -- Run every queued timer, including ones queued while running (up to a limit). With
    -- upTo, only timers of at most that many seconds run; the rest stay queued.
    function w.runTimers(upTo)
        for _ = 1, 10 do
            local due, later = {}, {}
            for _, t in ipairs(w.timers) do
                if upTo and t.seconds > upTo then later[#later + 1] = t else due[#due + 1] = t end
            end
            w.timers = later
            if #due == 0 then return end
            for _, t in ipairs(due) do t.fn() end
        end
    end

    -- A whisper from a player, as the game sends it (sender "First-Last", GUID 12th).
    function w.whisper(sender, guid, text)
        w.fire("CHAT_MSG_WHISPER", text or "hi", sender, "Common", "", sender, "", 0, 0, "", 7, 123, guid, 0)
    end

    -- Open a right-click menu: runs every ModifyMenu callback for the tag and returns
    -- what they added, as { kind =, label =, onClick = } entries.
    function w.openMenu(tag, context)
        local entries = {}
        local root = {}
        function root.CreateDivider() entries[#entries + 1] = { kind = "divider" } end
        function root.CreateTitle(_, text) entries[#entries + 1] = { kind = "title", label = text } end
        function root.CreateButton(_, label, onClick)
            entries[#entries + 1] = { kind = "button", label = label, onClick = onClick }
        end
        for _, fn in ipairs(w.menus[tag] or {}) do fn(nil, root, context) end
        return entries
    end

    function w.slash(msg)
        _G.SlashCmdList.WHOWASTHAT(msg)
    end

    -- Put players in my party ("party") or raid ("raid"). members: list of unit tables.
    function w.setGroup(kind, members)
        for token in pairs(w.units) do
            if token ~= "player" and (token:find("^party") or token:find("^raid")) then w.units[token] = nil end
        end
        w.group = kind
        if not kind then return end
        if kind == "raid" then
            w.units.raid1 = w.units.player
            for i, m in ipairs(members) do w.units["raid" .. (i + 1)] = m end
        else
            for i, m in ipairs(members) do w.units["party" .. i] = m end
        end
    end

    function w.uninstall()
        for k in pairs(G) do _G[k] = saved[k] end
        _G.WhoWasThatDB = nil
        _G.SLASH_WHOWASTHAT1 = nil
    end

    return w
end

-- A ready-made group member.
function Fake.member(first, surname, guidSuffix, extra)
    local m = { first = first, surname = surname, guid = "Player-1234-" .. guidSuffix,
        class = "ROGUE", race = "Orc", level = 26, guild = "Red Tide" }
    for k, v in pairs(extra or {}) do m[k] = v end
    return m
end

return Fake
