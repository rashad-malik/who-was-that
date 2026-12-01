-- Text for the UI: day headings, times, sources, "Rogue 26 · <Red Tide>". Pure Lua; the
-- clock functions (Compat.FormatTime / Compat.MakeTime) are passed in.
local _, ns = ...

local Format = {}
ns.Format = Format

local DOT = " \194\183 "   -- " · "

Format.DOT = DOT

function Format.Thousands(n)
    local s = tostring(math.floor(n or 0))
    local out
    repeat
        s, out = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
    until out == 0
    return s
end

-- "2026-12-01" for the local day of t.
local function dayKey(formatTime, t)
    return formatTime("%Y-%m-%d", t)
end
Format.DayKey = dayKey

-- "Today", "Yesterday", or "Mon 30 Nov".
function Format.DayLabel(L, formatTime, makeTime, t, now)
    local key = dayKey(formatTime, t)
    if key == dayKey(formatTime, now) then return L.TODAY end
    local y = formatTime("*t", now)
    y.day = y.day - 1
    y.hour = 12   -- midday, so a clock change can't move it to another day
    if key == dayKey(formatTime, makeTime(y)) then return L.YESTERDAY end
    return (formatTime("%a %d %b", t):gsub(" 0", " "))
end

-- "less than a minute", "25m", "1h 20m".
function Format.Duration(L, seconds)
    local minutes = math.floor((seconds or 0) / 60)
    if minutes < 1 then return L.LESS_THAN_A_MINUTE end
    if minutes < 60 then return L.MINUTES:format(minutes) end
    return L.HOURS_MINUTES:format(math.floor(minutes / 60), minutes % 60)
end

function Format.Clock(formatTime, t)
    return formatTime("%H:%M", t)
end

function Format.DateTime(formatTime, t)
    return formatTime("%Y-%m-%d %H:%M", t)
end

local SOURCE_KEYS = { g = "SOURCE_GROUP", r = "SOURCE_RAID", t = "SOURCE_TARGET", w = "SOURCE_WHISPER" }

function Format.Source(L, code)
    return L[SOURCE_KEYS[code] or ""] or L.UNKNOWN
end

-- "Rogue 26 · <Red Tide>" or "Rogue 26 · no guild". className is the localised class.
function Format.Details(L, className, p)
    local parts = {}
    local who = className or ""
    if p.l then who = (who ~= "" and (who .. " ") or "") .. p.l end
    if who ~= "" then parts[#parts + 1] = who end
    parts[#parts + 1] = p.g and ("<" .. p.g .. ">") or L.NO_GUILD
    return table.concat(parts, DOT)
end

-- "Grouped · The Deadmines · 21:40" for a sighting.
function Format.Sighting(L, formatTime, s)
    local parts = { Format.Source(L, s.s) }
    if s.z then parts[#parts + 1] = s.z end
    parts[#parts + 1] = Format.Clock(formatTime, s.t)
    return table.concat(parts, DOT)
end
