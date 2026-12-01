-- Saved data: shape, defaults and migrations. Pure Lua.
--
-- WhoWasThatDB = {
--   version = 1,
--   players = {
--     ["Player-1234-0ABC1234"] = {
--       n  = "First Last",   -- full name
--       c  = "ROGUE",        -- class (classFilename)
--       r  = "Human",        -- race
--       l  = 26,             -- level   } all "as of" a
--       g  = "Red Tide",     -- guild   }
--       a  = 1764000000,     -- when the details above were seen
--       ls = 1764000000,     -- last seen
--       st = true,           -- starred (absent when not)
--       sa = 1764000000,     -- when they were starred (absent when not)
--       nt = "text",         -- note (absent when none)
--       o  = { "Old Name" }, -- up to 3 earlier names, newest first (absent when none)
--       s  = {               -- up to 5 sightings, newest first
--         { t = time, s = "g"|"r"|"t"|"w", z = "The Deadmines", l = 26, g = "Red Tide", i = sessionId },
--       },
--     },
--   },
--   nextSession = 1,        -- next group session id
--   session = { i = 7, t = time },  -- the group session in progress, if any
--   settings = { keepDays = 30, logTargets = false, logWhispers = false, minimap = true },
--   ui = {},                -- window position and size, minimap button angle
-- }
local _, ns = ...

local DB = {}
ns.DB = DB

DB.VERSION = 1

DB.DEFAULT_SETTINGS = {
    keepDays = 30,       -- 0 means forever
    logTargets = false,
    logWhispers = false,
    minimap = true,
    skipShortGroups = true,   -- e.g. layer-swap invites
}

-- MIGRATIONS[n] turns version n-1 data into version n. Never edit one that has shipped;
-- add a new step instead.
local MIGRATIONS = {}

MIGRATIONS[1] = function(db)
    if type(db.players) ~= "table" then db.players = {} end
    if type(db.nextSession) ~= "number" then db.nextSession = 1 end
end

local function fillDefaults(db)
    if type(db.settings) ~= "table" then db.settings = {} end
    for key, value in pairs(DB.DEFAULT_SETTINGS) do
        if type(db.settings[key]) ~= type(value) then db.settings[key] = value end
    end
    if type(db.ui) ~= "table" then db.ui = {} end
end

-- Takes whatever the game loaded (nil on a first run) and returns the table to use.
-- The second return is "newer" when the data comes from a newer version of the addon:
-- it is then left exactly as it is, and the addon must not record anything.
function DB.Load(saved)
    if type(saved) ~= "table" then saved = {} end
    local version = tonumber(saved.version) or 0
    if version > DB.VERSION then
        return saved, "newer"
    end
    for step = version + 1, DB.VERSION do
        MIGRATIONS[step](saved)
    end
    saved.version = DB.VERSION
    fillDefaults(saved)
    return saved
end

---------------------------------------------------------------- statistics

-- Rough size of a table as the game would write it, in bytes.
local function estimateSize(value, seen)
    local kind = type(value)
    if kind == "string" then return #value + 3 end
    if kind == "number" then return 8 end
    if kind == "boolean" then return 5 end
    if kind ~= "table" or seen[value] then return 0 end
    seen[value] = true
    local size = 4
    for k, v in pairs(value) do
        size = size + estimateSize(k, seen) + estimateSize(v, seen) + 4
    end
    return size
end

function DB.Stats(db)
    local stats = { players = 0, starred = 0, bytes = 0 }
    for _, p in pairs(db.players or {}) do
        stats.players = stats.players + 1
        if p.st then stats.starred = stats.starred + 1 end
        if type(p.ls) == "number" and (not stats.oldest or p.ls < stats.oldest) then
            stats.oldest = p.ls
        end
    end
    stats.bytes = estimateSize(db, {})
    return stats
end
