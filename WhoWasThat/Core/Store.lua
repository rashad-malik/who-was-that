-- Recording players and keeping the saved data tidy. Pure Lua: the caller passes the
-- saved data and the time. The record shape is described at the top of DB.lua.
local _, ns = ...

local Store = {}
ns.Store = Store

Store.MAX_SIGHTINGS = 5
Store.MAX_OLD_NAMES = 3
Store.CAP = 10000             -- non-starred players kept at most
Store.DAY = 86400
-- A target or whisper sighting in the same place within this long updates the last one
-- instead of adding another, so re-targeting someone doesn't push out their history.
Store.SIGHTING_GAP = 30 * 60
-- A group session survives a /reload or short disconnect if we were grouped this recently.
Store.SESSION_RESUME = 15 * 60

-- Source codes in saved data, and which kind of sighting each is.
Store.GROUP, Store.RAID, Store.TARGET, Store.WHISPER = "g", "r", "t", "w"
local IS_GROUP = { g = true, r = true }

local function present(v)
    if type(v) == "string" then return v ~= "" end
    if type(v) == "number" then return v > 0 end
    return v ~= nil
end

-- Copy each known detail onto the record; never replace a known value with an empty one.
local function mergeDetails(p, info, now)
    local changed = false
    if present(info.name) and p.n ~= info.name then
        if p.n then
            p.o = p.o or {}
            table.insert(p.o, 1, p.n)
            for i = #p.o, Store.MAX_OLD_NAMES + 1, -1 do p.o[i] = nil end
        end
        p.n = info.name
        changed = true
    end
    local fields = { c = info.class, r = info.race, l = info.level, g = info.guild }
    for key, value in pairs(fields) do
        if present(value) and p[key] ~= value then
            p[key] = value
            changed = true
        end
    end
    if changed or not p.a then p.a = now end
end

local function sameSighting(last, s, now)
    if not last or last.z ~= s.z then return false end
    if IS_GROUP[s.s] then
        return IS_GROUP[last.s] and last.i == s.i
    end
    return last.s == s.s and now - last.t < Store.SIGHTING_GAP
end

local function addSighting(p, s, now)
    p.s = p.s or {}
    local last = p.s[1]
    if sameSighting(last, s, now) then
        -- Same place and session: just fill in details and note a party that became a raid.
        if present(s.l) then last.l = s.l end
        if present(s.g) then last.g = s.g end
        if s.s == Store.RAID then last.s = Store.RAID end
        return false
    end
    table.insert(p.s, 1, {
        t = now,
        s = s.s,
        z = present(s.z) and s.z or nil,
        l = present(s.l) and s.l or nil,
        g = present(s.g) and s.g or nil,
        i = s.i,
    })
    for i = #p.s, Store.MAX_SIGHTINGS + 1, -1 do p.s[i] = nil end
    return true
end

-- Record a player. info = { name, class, race, level, guild } (any may be nil);
-- sighting = { s = source code, z = place, i = group session id }.
-- A player we've never seen needs a name. Returns the record, or nil if nothing was saved.
function Store.Record(db, guid, info, sighting, now)
    if type(guid) ~= "string" or guid == "" then return nil end
    local p = db.players[guid]
    if not p then
        if not present(info.name) then return nil end
        p = {}
        db.players[guid] = p
    end
    mergeDetails(p, info, now)
    p.ls = now
    if sighting then
        addSighting(p, {
            s = sighting.s, z = sighting.z, i = sighting.i, l = info.level, g = info.guild,
        }, now)
    end
    return p
end

---------------------------------------------------------------- group sessions

-- The session to use when we find ourselves grouped. Carries on the saved one after a
-- /reload or a short disconnect, otherwise starts a new one.
function Store.SessionForGroup(db, now)
    local saved = db.session
    if type(saved) == "table" and type(saved.i) == "number" and now - (saved.t or 0) <= Store.SESSION_RESUME then
        saved.t = now
        return saved.i
    end
    local id = db.nextSession
    db.nextSession = id + 1
    db.session = { i = id, t = now }
    return id
end

function Store.TouchSession(db, now)
    if type(db.session) == "table" then db.session.t = now end
end

function Store.EndSession(db)
    db.session = nil
end

---------------------------------------------------------------- stars and notes

Store.NOTE_MAX = 250   -- characters, not bytes

-- Characters in a UTF-8 string (continuation bytes 128-191 don't start a character).
function Store.Utf8Len(s)
    local _, continuation = s:gsub("[\128-\191]", "")
    return #s - continuation
end

-- The first n characters of a UTF-8 string.
function Store.Utf8Truncate(s, n)
    local count = 0
    for i = 1, #s do
        local byte = s:byte(i)
        if byte < 128 or byte >= 192 then
            count = count + 1
            if count > n then return s:sub(1, i - 1) end
        end
    end
    return s
end

local function deepCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = deepCopy(v) end
    return copy
end

-- Starred players are kept forever. Returns the record, or nil for an unknown GUID.
-- from: a record to copy in first if the player isn't saved yet (someone only on the
-- This session list).
function Store.Star(db, guid, now, from)
    local p = db.players[guid]
    if not p and type(from) == "table" and from.n then
        p = deepCopy(from)
        p.st, p.sa, p.nt = nil, nil, nil
        db.players[guid] = p
    end
    if not p then return nil end
    p.st = true
    p.sa = p.sa or now
    return p
end

-- Back on the normal retention clock. keepNote: whether their note stays.
function Store.Unstar(db, guid, keepNote)
    local p = db.players[guid]
    if not p then return nil end
    p.st, p.sa = nil, nil
    if not keepNote then p.nt = nil end
    return p
end

-- Only starred players get new notes; a note kept after unstarring can still be edited.
function Store.CanEditNote(p)
    return p ~= nil and (p.st == true or p.nt ~= nil)
end

-- Save a note: one line, trimmed, at most NOTE_MAX characters. Empty removes it.
-- Returns true when saved.
function Store.SetNote(db, guid, text)
    local p = db.players[guid]
    if not Store.CanEditNote(p) then return false end
    text = tostring(text or ""):gsub("[\r\n\t]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    text = Store.Utf8Truncate(text, Store.NOTE_MAX)
    p.nt = text ~= "" and text or nil
    return true
end

-- "Delete all data": every saved player, star and note. Settings and window positions
-- stay. Returns how many players were removed.
function Store.DeleteAll(db)
    local n = 0
    for _ in pairs(db.players) do n = n + 1 end
    db.players = {}
    db.session = nil
    return n
end

---------------------------------------------------------------- retention

-- Drop players not seen for keepDays (0 keeps everyone), then the oldest non-starred
-- players over the cap. Starred players always stay. Returns how many were removed.
function Store.Prune(db, now, keepDays, cap)
    cap = cap or Store.CAP
    local removed = 0
    local cutoff = (keepDays and keepDays > 0) and (now - keepDays * Store.DAY) or nil
    local kept = {}
    for guid, p in pairs(db.players) do
        if not p.st then
            if cutoff and (p.ls or 0) < cutoff then
                db.players[guid] = nil
                removed = removed + 1
            else
                kept[#kept + 1] = { guid = guid, ls = p.ls or 0 }
            end
        end
    end
    if #kept > cap then
        table.sort(kept, function(a, b) return a.ls < b.ls end)
        for i = 1, #kept - cap do
            db.players[kept[i].guid] = nil
            removed = removed + 1
        end
    end
    return removed
end
