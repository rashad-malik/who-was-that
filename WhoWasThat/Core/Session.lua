-- "This session": players I targeted or who whispered me since login. Kept in memory only,
-- so it's gone after a logout or /reload. Records have the same shape as saved ones (see
-- DB.lua) and use the same rules (Store.Record), so the UI shows them the same way.
local _, ns = ...

local Store = ns.Store

local Session = {}
ns.Session = Session

Session.MAX = 1000   -- oldest drop off first; a busy city can mean a lot of targets

local list = { players = {} }   -- shaped like saved data, so Store.Record works on it
local count = 0
local startedAt

function Session.Start(now)
    list.players, count, startedAt = {}, 0, now
end

function Session.StartedAt()
    return startedAt
end

function Session.Get(guid)
    return list.players[guid]
end

function Session.Players()
    return list.players
end

function Session.Count()
    return count
end

local function dropOldest()
    local oldestGuid, oldest
    for guid, p in pairs(list.players) do
        if not oldest or (p.ls or 0) < oldest then oldestGuid, oldest = guid, p.ls or 0 end
    end
    if oldestGuid then
        list.players[oldestGuid] = nil
        count = count - 1
    end
end

-- Same arguments as Store.Record. Returns the session record.
function Session.Record(guid, info, sighting, now)
    local isNew = list.players[guid] == nil
    local p = Store.Record(list, guid, info, sighting, now)
    if p and isNew then
        count = count + 1
        if count > Session.MAX then dropOldest() end
    end
    return p
end
