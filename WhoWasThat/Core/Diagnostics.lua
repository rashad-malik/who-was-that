-- /wwt check: a colour-coded report of what the game gives us. Build() is pure and gets
-- every fact passed in; Run() gathers the facts through Compat and prints them.
local _, ns = ...

local Diagnostics = {}
ns.Diagnostics = Diagnostics

local GOOD = "|cff4ade80"
local BAD = "|cffff6b6b"
local WARN = "|cfffbbf24"
local MUTED = "|cff9ca3af"
local HEAD = "|cff7cc4ff"
local RESET = "|r"

Diagnostics.UNITS = { "player", "target", "party1" }

-- Chat treats "|" as the start of a colour or link code, so double it in raw game text.
local function escape(s)
    return (s:gsub("|", "||"))
end

local function bytesOf(s)
    local out = {}
    for i = 1, #s do out[i] = tostring(s:byte(i)) end
    return table.concat(out, " ")
end
Diagnostics.BytesOf = bytesOf

local function showValue(L, secret, v)
    if v == secret then return WARN .. L.CHECK_HIDDEN .. RESET end
    if type(v) == "string" then
        if v == "" then return MUTED .. L.CHECK_EMPTY .. RESET end
        return '"' .. escape(v) .. '" ' .. MUTED .. "[" .. bytesOf(v) .. "]" .. RESET
    end
    return MUTED .. tostring(v) .. RESET
end

local function sizeText(bytes)
    if bytes < 1024 then return bytes .. " B" end
    if bytes < 1024 * 1024 then return ("%.1f KB"):format(bytes / 1024) end
    return ("%.1f MB"):format(bytes / (1024 * 1024))
end

-- facts: see Run() for the fields. Returns a list of chat lines.
function Diagnostics.Build(L, facts)
    local lines = {}
    local function add(s) lines[#lines + 1] = s end

    add(HEAD .. L.CHAT_PREFIX .. RESET .. " " .. L.CHECK_TITLE:format(facts.version))
    local c = facts.client
    add(L.CHECK_GAME:format(c.interface, c.version .. "." .. c.build, c.date))

    -- API presence
    local found, total, missing, eventsUnknown, optional = 0, 0, {}, false, {}
    for _, entry in ipairs(facts.api) do
        total = total + 1
        if entry.exists then
            found = found + 1
        elseif entry.exists == nil then
            eventsUnknown = true
            found = found + 1
        else
            missing[#missing + 1] = entry.name
        end
        if entry.kind == "ui" and facts.highlight[entry.name] then
            optional[#optional + 1] = (entry.exists and GOOD or BAD) .. entry.name .. RESET
        end
    end
    local colour = #missing == 0 and GOOD or WARN
    add(colour .. L.CHECK_FEATURES:format(found, total) .. RESET)
    if #missing == 0 then
        add("  " .. GOOD .. L.CHECK_FEATURES_ALL .. RESET)
    else
        add("  " .. BAD .. L.CHECK_MISSING:format(table.concat(missing, ", ")) .. RESET)
    end
    if eventsUnknown then add("  " .. MUTED .. L.CHECK_EVENTS_UNKNOWN .. RESET) end
    if #optional > 0 then add("  " .. L.CHECK_UI_PARTS:format(table.concat(optional, ", "))) end
    if facts.atlases then
        local icons = {}
        for _, a in ipairs(facts.atlases) do
            icons[#icons + 1] = (a.exists and GOOD or BAD) .. a.name .. RESET
        end
        add("  " .. L.CHECK_ICONS:format(table.concat(icons, ", ")))
    end

    -- Recording state
    local r = facts.recording
    local text = ns.Recording.Describe(L, r.paused, r.reason, r.detail)
    add(L.CHECK_RECORDING:format((r.paused and WARN or GOOD) .. text .. RESET))
    add("  " .. L.CHECK_BATTLEGROUND:format(facts.inBattleground and L.YES or L.NO))
    if facts.restrictions then
        local parts = {}
        for _, x in ipairs(facts.restrictions) do
            parts[#parts + 1] = x.name .. " " .. (x.active and (WARN .. L.ON .. RESET) or L.OFF)
        end
        add("  " .. L.CHECK_RESTRICTIONS:format(#parts > 0 and table.concat(parts, ", ") or L.CHECK_NOTHING))
    else
        add("  " .. MUTED .. L.CHECK_RESTRICTIONS_NONE .. RESET)
    end

    -- Names
    local shown = facts.surnameShown
    add(HEAD .. L.CHECK_NAMES:format(shown == nil and L.UNKNOWN or (shown and L.YES or L.NO)) .. RESET)
    for _, u in ipairs(facts.units) do
        if not u.names then
            add(MUTED .. L.CHECK_NO_UNIT:format(u.unit) .. RESET)
        else
            add(L.CHECK_NAMES_UNIT:format(u.unit))
            for _, p in ipairs(u.names.probes) do
                if p.missing then
                    add("    " .. p.label .. ": " .. BAD .. L.CHECK_NOT_FOUND .. RESET)
                else
                    add("    " .. p.label .. ": " .. showValue(L, facts.secret, p.values[1])
                        .. ", " .. showValue(L, facts.secret, p.values[2]))
                end
            end
            if u.names.link ~= nil then
                add(L.CHECK_LINK_FORM:format(showValue(L, facts.secret, u.names.link)))
            end
            add(L.CHECK_WOULD_STORE:format(u.names.stored and (GOOD .. escape(u.names.stored) .. RESET)
                or (WARN .. L.CHECK_NOTHING .. RESET)))
        end
    end

    -- GUIDs
    add(HEAD .. L.CHECK_GUIDS .. RESET)
    for _, g in ipairs(facts.guids) do
        local value
        if g.secret then
            value = WARN .. L.CHECK_GUID_SECRET .. RESET
        elseif g.guid then
            value = GOOD .. escape(g.guid) .. RESET
        else
            value = MUTED .. L.CHECK_NOTHING .. RESET
        end
        add(L.CHECK_GUID_LINE:format(g.unit, value))
    end
    local group = facts.group
    if not group then
        add(MUTED .. L.CHECK_GROUP_NONE .. RESET)
    else
        local groupColour = (group.hidden > 0 or group.namesHidden > 0) and WARN or GOOD
        add(groupColour .. L.CHECK_GROUP:format(group.raid and L.CHECK_RAID or L.CHECK_PARTY, group.total,
            group.seen, group.hidden, group.missing, group.namesHidden) .. RESET)
    end

    -- Data
    local s = facts.stats
    local oldest = s.oldest and facts.formatTime("%Y-%m-%d", s.oldest) or L.CHECK_NOTHING
    add(L.CHECK_DATA:format(s.players, s.starred, oldest, sizeText(s.bytes)))
    return lines
end

-- The optional UI parts worth calling out by name in the report.
Diagnostics.HIGHLIGHT = {
    ["Menu.ModifyMenu"] = true,
    ["Settings.RegisterCanvasLayoutCategory"] = true,
    ["AddonCompartmentFrame.RegisterAddon"] = true,
    ["ScrollUtil.InitScrollBoxListWithScrollBar"] = true,
    ["Minimap"] = true,
}

-- Icon atlases the UI tries first (each has a fallback). Listed so we know which look we get.
Diagnostics.ATLASES = {
    "auctionhouse-icon-favorite",
    "auctionhouse-icon-favorite-off",
    "PetJournal-FavoritesIcon",
    "common-icon-checkmark",
    "uitools-icon-close",
}

-- Everyone else in my party or raid (every subgroup): how many GUIDs and names the game
-- shows us. nil when not grouped.
function Diagnostics.GroupSummary()
    local Compat = ns.Compat
    local units, inRaid = Compat.GetGroupUnits()
    if not units then return nil end
    local me = Compat.GetUnitGUID("player")
    local summary = { raid = inRaid, total = 0, seen = 0, hidden = 0, missing = 0, namesHidden = 0 }
    for _, unit in ipairs(units) do
        local guid, secret = Compat.GetUnitGUID(unit)
        if not (guid and guid == me) and (secret or Compat.UnitExists(unit)) then
            summary.total = summary.total + 1
            if secret then
                summary.hidden = summary.hidden + 1
            elseif guid then
                summary.seen = summary.seen + 1
            else
                summary.missing = summary.missing + 1
            end
            local _, nameSecret = Compat.GetFullName(unit)
            if nameSecret then summary.namesHidden = summary.namesHidden + 1 end
        end
    end
    return summary
end

function Diagnostics.Run()
    local Compat, L = ns.Compat, ns.L
    local api = {}
    for _, entry in ipairs(ns.ApiUsage) do
        api[#api + 1] = { kind = entry.kind, name = entry.name, exists = Compat.ApiExists(entry.kind, entry.name) }
    end
    local units, guids = {}, {}
    for _, unit in ipairs(Diagnostics.UNITS) do
        units[#units + 1] = { unit = unit, names = Compat.ProbeNames(unit) }
        if unit ~= "player" then
            local guid, secret = Compat.GetUnitGUID(unit)
            guids[#guids + 1] = { unit = unit, guid = guid, secret = secret }
        end
    end
    local atlases = {}
    for _, name in ipairs(Diagnostics.ATLASES) do
        atlases[#atlases + 1] = { name = name, exists = Compat.AtlasExists(name) }
    end
    local paused, reason, detail = ns.Main.GetRecordingState()
    local facts = {
        version = Compat.GetAddonVersion(),
        client = Compat.GetClientInfo(),
        api = api,
        highlight = Diagnostics.HIGHLIGHT,
        atlases = atlases,
        group = Diagnostics.GroupSummary(),
        recording = { paused = paused, reason = reason, detail = detail },
        inBattleground = Compat.IsInBattleground(),
        restrictions = Compat.GetRestrictions(),
        surnameShown = Compat.ShouldDisplaySurname(),
        units = units,
        guids = guids,
        secret = Compat.SECRET,
        stats = ns.DB.Stats(ns.db or {}),
        formatTime = Compat.FormatTime,
    }
    for _, line in ipairs(Diagnostics.Build(L, facts)) do
        Compat.Print(line)
    end
end
