-- Turning the game's spellings of a character name into one display form: "First Last".
-- Pure Lua: Compat feeds it the raw values, so the rules can be tested outside the game.
--
-- Forever characters have a first name and a surname, and only the pair is unique.
-- Confirmed with /wwt check on Forever 1.60.1 (2026-12-01), even with surnames hidden in
-- the world: UnitName, UnitFullName and UnitNameUnmodified return the first name, then the
-- surname as the second value (where a realm used to go). GetUnitName(unit, true) joins
-- them with a plain space, and the link form (and chat) uses "First-Last". Any other
-- separator a future patch brings is learned from C_NameUtil rather than guessed.
local _, ns = ...

local Names = {}
ns.Names = Names

-- Strip control bytes, collapse runs of whitespace and trim. Bytes from 128 up are kept,
-- because accented letters are multi-byte UTF-8.
function Names.Clean(s)
    if type(s) ~= "string" then return nil end
    s = s:gsub("%c", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if s == "" then return nil end
    return s
end

local function wordCount(s)
    local n = 0
    for _ in s:gmatch("%S+") do n = n + 1 end
    return n
end
Names.WordCount = function(s)
    if type(s) ~= "string" then return 0 end
    return wordCount(s)
end

-- Replace every learned separator, then hyphens, with a space.
local function splitSeparators(s, separators)
    for _, sep in ipairs(separators or {}) do
        if sep ~= "" then
            local out, from = {}, 1
            while true do
                local a, b = s:find(sep, from, true)
                if not a then break end
                out[#out + 1] = s:sub(from, a - 1)
                from = b + 1
            end
            out[#out + 1] = s:sub(from)
            s = table.concat(out, " ")
        end
    end
    return (s:gsub("%-", " "))
end

-- A unit name: the first value, plus the second value as the surname when the first
-- doesn't already hold both names.
function Names.Join(first, surname, separators)
    first = Names.Clean(first and splitSeparators(first, separators))
    if not first then return nil end
    surname = Names.Clean(surname)
    if surname and wordCount(first) == 1 then
        return first .. " " .. surname
    end
    return first
end

-- A name from chat ("First-Last", or joined by the game's own separator).
function Names.FromChat(raw, separators)
    if type(raw) ~= "string" then return nil end
    return Names.Clean(splitSeparators(raw, separators))
end

-- Work out the separator from a name and the same name after the game swapped its
-- separator for a link separator: they differ exactly where the separator is.
function Names.LearnSeparator(full, linked)
    if type(full) ~= "string" or type(linked) ~= "string" or full == linked then return nil end
    local p = 0
    while p < #full and p < #linked and full:byte(p + 1) == linked:byte(p + 1) do p = p + 1 end
    local q = 0
    while q < #full - p and q < #linked - p and full:byte(#full - q) == linked:byte(#linked - q) do
        q = q + 1
    end
    local sep = full:sub(p + 1, #full - q)
    if sep == "" then return nil end
    return sep
end

-- Add a separator to the list unless it's already there. Returns true when it was new.
function Names.AddSeparator(list, sep)
    if type(sep) ~= "string" or sep == "" then return false end
    for _, known in ipairs(list) do
        if known == sep then return false end
    end
    list[#list + 1] = sep
    return true
end

-- Pick the most complete of several candidate names (most words, then longest).
function Names.Best(candidates)
    local best, bestWords
    for _, name in ipairs(candidates) do
        local words = wordCount(name)
        if not best or words > bestWords or (words == bestWords and #name > #best) then
            best, bestWords = name, words
        end
    end
    return best
end
