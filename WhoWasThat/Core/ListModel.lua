-- What the Log list shows: players matching a filter, newest first, with a heading
-- before each day. Pure Lua.
local _, ns = ...

local ListModel = {}
ns.ListModel = ListModel

ListModel.FILTERS = { "all", "group", "target", "whisper", "starred" }

local SOURCES = {
    group = { g = true, r = true },
    target = { t = true },
    whisper = { w = true },
}

function ListModel.Matches(p, filter)
    if not filter or filter == "all" then return true end
    if filter == "starred" then return p.st == true end
    local wanted = SOURCES[filter]
    for _, s in ipairs(p.s or {}) do
        if wanted[s.s] then return true end
    end
    return false
end

-- The Starred tab: starred players only, most recently starred first, no day headings.
-- Items carry showNote so rows show the note as their second line.
function ListModel.BuildStarred(players)
    local items = {}
    for guid, p in pairs(players) do
        if p.st then items[#items + 1] = { guid = guid, p = p, showNote = true } end
    end
    table.sort(items, function(a, b)
        local ta, tb = a.p.sa or 0, b.p.sa or 0
        if ta ~= tb then return ta > tb end
        return (a.p.n or "") < (b.p.n or "")
    end)
    return items, #items
end

-- The This session tab: newest first, no day headings. Each row shows the session
-- record (how we met this session) with the star and note from the saved one, if any.
function ListModel.BuildSession(session, saved)
    local items = {}
    for guid, sp in pairs(session) do
        local view = {}
        for k, v in pairs(sp) do view[k] = v end
        local kept = saved[guid]
        view.st, view.sa, view.nt = kept and kept.st, kept and kept.sa, kept and kept.nt
        items[#items + 1] = { guid = guid, p = view }
    end
    table.sort(items, function(a, b)
        local ta, tb = a.p.ls or 0, b.p.ls or 0
        if ta ~= tb then return ta > tb end
        return (a.p.n or "") < (b.p.n or "")
    end)
    return items, #items
end

function ListModel.CountStarred(players)
    local n = 0
    for _, p in pairs(players) do
        if p.st then n = n + 1 end
    end
    return n
end

-- The players matching a filter, in no order (search ranks them). Returns items, count.
function ListModel.Collect(players, filter)
    local items = {}
    for guid, p in pairs(players) do
        if ListModel.Matches(p, filter) then items[#items + 1] = { guid = guid, p = p } end
    end
    return items, #items
end

-- Returns the list items and how many players are in it. Items are
-- { header = "Today" } or { guid = "...", p = record }.
-- dayLabel(t) gives the heading for a time.
function ListModel.Build(players, filter, dayLabel)
    local matched = {}
    for guid, p in pairs(players) do
        if ListModel.Matches(p, filter) then
            matched[#matched + 1] = { guid = guid, p = p }
        end
    end
    table.sort(matched, function(a, b)
        local ta, tb = a.p.ls or 0, b.p.ls or 0
        if ta ~= tb then return ta > tb end
        return (a.p.n or "") < (b.p.n or "")
    end)
    local items, lastLabel = {}, nil
    for _, item in ipairs(matched) do
        local label = dayLabel(item.p.ls or 0)
        if label ~= lastLabel then
            items[#items + 1] = { header = label }
            lastLabel = label
        end
        items[#items + 1] = item
    end
    return items, #matched
end
