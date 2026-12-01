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
