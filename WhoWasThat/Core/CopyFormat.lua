-- The text players copy into a report: one player per line, "Full Name Player-xxxx-xxxxxxxx".
-- No notes or other details. Pure Lua.
local _, ns = ...

local CopyFormat = {}
ns.CopyFormat = CopyFormat

-- Returns the text and how many players it holds, newest first (as the Log shows them).
-- GUIDs that are no longer saved are skipped.
function CopyFormat.Build(players, guids)
    local rows = {}
    for _, guid in ipairs(guids) do
        local p = players[guid]
        if p and p.n then rows[#rows + 1] = { guid = guid, p = p } end
    end
    table.sort(rows, function(a, b)
        local ta, tb = a.p.ls or 0, b.p.ls or 0
        if ta ~= tb then return ta > tb end
        return a.p.n < b.p.n
    end)
    local lines = {}
    for i, row in ipairs(rows) do
        lines[i] = row.p.n .. " " .. row.guid
    end
    return table.concat(lines, "\n"), #lines
end
