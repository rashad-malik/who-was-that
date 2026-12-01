-- Fuzzy search. Pure Lua.
--
-- Each player gets a search text: full name, earlier names, guild, places, class and note,
-- lowercased with accents stripped. It's built once and cached in memory (never saved),
-- and rebuilt only when the record changes, so typing never rebuilds it.
--
-- Every word of the query must match something. Each word scores by how it matched, best
-- first: exact word > start of a word > anywhere > letters in order with gaps ("brkzg"
-- finds Brukzag) > typo. Typos use Damerau-Levenshtein distance: none for words of 4
-- letters or fewer, 1 for 5-8, 2 for 9 or more, and only run for players the cheaper
-- checks missed. A match in the name scores a little higher than one elsewhere.
local _, ns = ...

local Search = {}
ns.Search = Search

Search.EXACT, Search.PREFIX, Search.SUBSTRING, Search.SUBSEQUENCE, Search.TYPO = 100, 80, 60, 40, 20
Search.NAME_BONUS = 5
Search.SUGGESTIONS = 5

---------------------------------------------------------------- normalising text

-- One UTF-8 character (an ASCII byte, or a lead byte and its continuation bytes).
local CHAR = "[%z\1-\127\194-\244][\128-\191]*"
-- Runs of letters and digits (any non-ASCII byte counts as a letter).
local WORD = "[%w\128-\255]+"

local FOLD = {}
do
    local groups = {
        a = "àáâãäåāăąÀÁÂÃÄÅĀĂĄ", c = "çćĉċčÇĆĈĊČ", d = "ďđðĎĐÐ", e = "èéêëēĕėęěÈÉÊËĒĔĖĘĚ",
        g = "ĝğġģĜĞĠĢ", h = "ĥħĤĦ", i = "ìíîïĩīĭįıÌÍÎÏĨĪĬĮİ", j = "ĵĴ", k = "ķĶ",
        l = "ĺļľŀłĹĻĽĿŁ", n = "ñńņňŉÑŃŅŇ", o = "òóôõöøōŏőÒÓÔÕÖØŌŎŐ", r = "ŕŗřŔŖŘ",
        s = "śŝşšŚŜŞŠ", t = "ţťŧŢŤŦ", u = "ùúûüũūŭůűųÙÚÛÜŨŪŬŮŰŲ", w = "ŵŴ",
        y = "ýÿŷÝŸŶ", z = "źżžŹŻŽ",
    }
    for plain, accented in pairs(groups) do
        for ch in accented:gmatch(CHAR) do FOLD[ch] = plain end
    end
    FOLD["ß"], FOLD["æ"], FOLD["Æ"], FOLD["œ"], FOLD["Œ"], FOLD["þ"], FOLD["Þ"] = "ss", "ae", "ae", "oe", "oe", "th", "th"
end

local function foldChar(ch)
    return FOLD[ch] or ch:lower()
end

-- Lowercase with accents stripped: "Néphélées" -> "nephelees". Lowercases in one go,
-- then looks up only the multi-byte characters (unknown ones stay as they are).
function Search.Normalize(s)
    if type(s) ~= "string" then return "" end
    return (s:lower():gsub("[\194-\244][\128-\191]*", FOLD))
end

-- The words of a query, normalised. Empty for a blank query.
function Search.Words(query)
    local words = {}
    for w in Search.Normalize(query or ""):gmatch(WORD) do words[#words + 1] = w end
    return words
end

local function charCount(s)
    local _, n = s:gsub(CHAR, "")
    return n
end

-- How many typos a query word may contain.
function Search.TypoLimit(word)
    local n = charCount(word)
    if n <= 4 then return 0 end
    if n <= 8 then return 1 end
    return 2
end

---------------------------------------------------------------- distance

-- Three rows reused by every call, so comparing thousands of words allocates nothing.
local rowA, rowB, rowC = {}, {}, {}

-- Damerau-Levenshtein (optimal string alignment) distance, in bytes. Gives up and returns
-- cap + 1 as soon as the distance must be over cap.
function Search.Distance(a, b, cap)
    local la, lb = #a, #b
    if math.abs(la - lb) > cap then return cap + 1 end
    local before, prev, cur = rowA, rowB, rowC
    for j = 0, lb do prev[j] = j end
    local aPrev
    for i = 1, la do
        cur[0] = i
        local rowMin = i
        local ca = a:byte(i)
        local bPrev
        for j = 1, lb do
            local cb = b:byte(j)
            local v = prev[j - 1]
            if ca ~= cb then v = v + 1 end
            local up = prev[j] + 1
            if up < v then v = up end
            local left = cur[j - 1] + 1
            if left < v then v = left end
            if ca == bPrev and aPrev == cb then
                local swap = before[j - 2] + 1
                if swap < v then v = swap end
            end
            cur[j] = v
            if v < rowMin then rowMin = v end
            bPrev = cb
        end
        if rowMin > cap then return cap + 1 end
        before, prev, cur = prev, cur, before
        aPrev = ca
    end
    return prev[lb]
end

---------------------------------------------------------------- the per-player cache

local cache = {}   -- guid -> entry; entries are rebuilt when the record changes
-- Every distinct word in any search text, with how many of each byte it has. Typo checks
-- compare a query word against each of these once, instead of against every player's
-- words. Words from changed or removed players may linger; that's harmless, as no player
-- has them any more.
local vocabulary = {}

local function byteCounts(s)
    local counts = {}
    for i = 1, #s do
        local b = s:byte(i)
        counts[b] = (counts[b] or 0) + 1
    end
    return counts
end

local function fieldsOf(p, className)
    local fields = { p.n or "" }
    for _, old in ipairs(p.o or {}) do fields[#fields + 1] = old end
    if p.g then fields[#fields + 1] = p.g end
    for _, s in ipairs(p.s or {}) do
        if s.z then fields[#fields + 1] = s.z end
        if s.g then fields[#fields + 1] = s.g end
    end
    if p.c then
        fields[#fields + 1] = p.c
        local localised = className and className(p.c)
        if localised then fields[#fields + 1] = localised end
    end
    if p.nt then fields[#fields + 1] = p.nt end
    return fields
end

-- The search data for a player, built once and reused until the record changes.
function Search.Entry(guid, p, className)
    local e = cache[guid]
    if e and e.ls == p.ls and e.nt == p.nt and e.n == p.n then return e end
    local name = Search.Normalize(table.concat({ p.n or "", table.concat(p.o or {}, " ") }, " "))
    local all = Search.Normalize(table.concat(fieldsOf(p, className), " "))
    local has, tokens = {}, {}
    for t in all:gmatch(WORD) do
        if not has[t] then
            has[t] = true
            tokens[#tokens + 1] = t
            if not vocabulary[t] then vocabulary[t] = byteCounts(t) end
        end
    end
    e = { ls = p.ls, nt = p.nt, n = p.n, name = " " .. name .. " ", all = " " .. all .. " ",
        tokens = tokens, has = has }
    cache[guid] = e
    return e
end

function Search.Forget()
    cache, vocabulary = {}, {}
end

---------------------------------------------------------------- matching

-- Everything a query word needs, worked out once per search.
local function prepareWord(w)
    local parts = {}
    for ch in w:gmatch(CHAR) do parts[#parts + 1] = (ch:gsub("%p", "%%%0")) end
    return {
        text = w,
        exact = " " .. w .. " ",
        prefix = " " .. w,
        -- letters in order inside one word of the text
        inOrder = #parts >= 3 and table.concat(parts, "[^ ]-") or nil,
        typos = Search.TypoLimit(w),
        close = {},       -- cap -> { word = distance } for vocabulary words within cap
        closeCount = {},  -- cap -> how many words that is
    }
end

-- Plain finds only (fast, in C).
local function tierIn(text, w)
    if text:find(w.exact, 1, true) then return Search.EXACT end
    if text:find(w.prefix, 1, true) then return Search.PREFIX end
    if text:find(w.text, 1, true) then return Search.SUBSTRING end
    return nil
end

-- The whole text is checked first, so most non-matching players cost three plain finds.
-- Only on a match do we look at the name (which is part of the whole text) for the bonus.
-- "Letters in order" is a pattern search, the slowest check, so it runs on names only,
-- which are short and what it's for.
local function wordScore(e, w)
    if tierIn(e.all, w) then
        local inName = tierIn(e.name, w)
        if inName then return inName + Search.NAME_BONUS end
        return tierIn(e.all, w)
    end
    if w.inOrder and e.name:find(w.inOrder) then return Search.SUBSEQUENCE + Search.NAME_BONUS end
    return nil
end

-- Vocabulary words within cap typos of a query word, as { word = distance }, worked out
-- once per search. Usually only a handful, often none.
--
-- Before the full distance, a cheap check: each typo can explain at most one letter of the
-- query word that the vocabulary word lacks, so more missing letters than cap rules it out.
local function closeWords(w, cap)
    local found = w.close[cap]
    if found then return found end
    found = {}
    local count = 0
    local wanted = {}
    for b, n in pairs(byteCounts(w.text)) do wanted[#wanted + 1] = { b, n } end
    local length = #w.text
    for token, has in pairs(vocabulary) do
        local diff = #token - length
        if diff <= cap and -diff <= cap then
            local missing = 0
            for i = 1, #wanted do
                local need = wanted[i]
                local short = need[2] - (has[need[1]] or 0)
                if short > 0 then
                    missing = missing + short
                    if missing > cap then break end
                end
            end
            if missing <= cap then
                local d = Search.Distance(w.text, token, cap)
                if d <= cap then
                    found[token] = d
                    count = count + 1
                end
            end
        end
    end
    w.close[cap], w.closeCount[cap] = found, count
    return found
end

-- The smallest distance from a query word to any word this player has, or cap + 1.
-- Looks up whichever is shorter: the close words, or the player's own words.
local function closestToken(e, w, cap)
    local found = closeWords(w, cap)
    local best = cap + 1
    if w.closeCount[cap] <= #e.tokens then
        for token, d in pairs(found) do
            if d < best and e.has[token] then best = d end
        end
    else
        for _, token in ipairs(e.tokens) do
            local d = found[token]
            if d and d < best then best = d end
        end
    end
    return best
end

local function byScore(a, b)
    if a.score ~= b.score then return a.score > b.score end
    local ta, tb = a.item.p.ls or 0, b.item.p.ls or 0
    if ta ~= tb then return ta > tb end
    return (a.item.p.n or "") < (b.item.p.n or "")
end

local function unwrap(ranked, limit)
    local items = {}
    for i, r in ipairs(ranked) do
        if limit and i > limit then break end
        items[i] = r.item
    end
    return items
end

-- Rank candidates ({ guid =, p = } items) for a query's words (Search.Words).
-- Returns the matching items best first. When nothing matches, returns the closest typo
-- matches instead, with a second value of true ("Did you mean...").
-- opts.className(classFile) gives localised class names for searching.
function Search.Run(candidates, words, opts)
    local className = opts and opts.className
    local prepared = {}
    for i, w in ipairs(words) do prepared[i] = prepareWord(w) end

    -- Typos are checked only for words the cheaper checks missed. That check is a lookup
    -- among the few vocabulary words close to the query word, so it's cheap even when
    -- nothing is close.
    local ranked = {}
    for _, item in ipairs(candidates) do
        local e = Search.Entry(item.guid, item.p, className)
        local score = 0
        for _, w in ipairs(prepared) do
            local s = wordScore(e, w)
            if not s and w.typos > 0 then
                local d = closestToken(e, w, w.typos)
                if d <= w.typos then s = Search.TYPO - d end
            end
            if not s then
                score = nil
                break
            end
            score = score + s
        end
        if score then ranked[#ranked + 1] = { item = item, score = score } end
    end
    if #ranked > 0 then
        table.sort(ranked, byScore)
        return unwrap(ranked)
    end

    -- Nothing: suggest the closest, allowing more typos than a real match would.
    local suggestions = {}
    for _, item in ipairs(candidates) do
        local e = Search.Entry(item.guid, item.p, className)
        local total = 0
        for _, w in ipairs(prepared) do
            if not wordScore(e, w) then
                local cap = math.max(2, math.floor(charCount(w.text) / 2))
                local d = closestToken(e, w, cap)
                if d > cap then
                    total = nil
                    break
                end
                total = total + d
            end
        end
        if total then suggestions[#suggestions + 1] = { item = item, score = -total } end
    end
    table.sort(suggestions, byScore)
    return unwrap(suggestions, Search.SUGGESTIONS), true
end

---------------------------------------------------------------- highlighting

-- Wrap the characters of text that match the query words in open .. "|r", ignoring case
-- and accents. Exact runs first, else letters in order (unless exactOnly: "letters in
-- order" only counts in names, so other text shouldn't light up scattered letters).
function Search.Highlight(text, words, open, exactOnly)
    if type(text) ~= "string" or text == "" or not words or #words == 0 then return text end
    local chars, norm, byteToChar = {}, {}, {}
    local pos = 0
    for ch in text:gmatch(CHAR) do
        local folded = foldChar(ch)
        chars[#chars + 1] = ch
        norm[#norm + 1] = folded
        for _ = 1, #folded do
            pos = pos + 1
            byteToChar[pos] = #chars
        end
    end
    local normText = table.concat(norm)
    local marked = {}
    for _, w in ipairs(words) do
        local s, e = normText:find(w, 1, true)
        if s then
            for b = s, e do marked[byteToChar[b]] = true end
        elseif not exactOnly then
            -- letters in order: greedy, and only if the whole word is found
            local hits, from = {}, 1
            for ch in w:gmatch(CHAR) do
                local at = normText:find(ch, from, true)
                if not at then hits = nil break end
                hits[#hits + 1] = byteToChar[at]
                from = at + #ch
            end
            for _, c in ipairs(hits or {}) do marked[c] = true end
        end
    end
    local out, open_ = {}, false
    for i, ch in ipairs(chars) do
        if marked[i] and not open_ then
            out[#out + 1] = open
            open_ = true
        elseif not marked[i] and open_ then
            out[#out + 1] = "|r"
            open_ = false
        end
        out[#out + 1] = ch
    end
    if open_ then out[#out + 1] = "|r" end
    return table.concat(out)
end
