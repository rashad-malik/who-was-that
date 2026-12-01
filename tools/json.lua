-- A small JSON decoder in plain Lua 5.1, enough for the API reference's api.json.
-- json.decode(text) -> value. Objects become tables, arrays become lists, null becomes nil.
local json = {}

local escapes = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }

local function utf8char(code)
    if code < 0x80 then return string.char(code) end
    if code < 0x800 then
        return string.char(0xC0 + math.floor(code / 0x40), 0x80 + code % 0x40)
    end
    return string.char(0xE0 + math.floor(code / 0x1000), 0x80 + math.floor(code / 0x40) % 0x40, 0x80 + code % 0x40)
end

function json.decode(text)
    local pos = 1
    local value

    local function fail(what)
        error(("JSON error at byte %d: %s"):format(pos, what), 0)
    end

    local function skip()
        pos = text:find("[^ \t\r\n]", pos) or #text + 1
    end

    local function str()
        pos = pos + 1
        local parts = {}
        while true do
            local a = text:find('["\\]', pos)
            if not a then fail("unterminated string") end
            parts[#parts + 1] = text:sub(pos, a - 1)
            if text:sub(a, a) == '"' then
                pos = a + 1
                return table.concat(parts)
            end
            local c = text:sub(a + 1, a + 1)
            if c == "u" then
                parts[#parts + 1] = utf8char(tonumber(text:sub(a + 2, a + 5), 16) or fail("bad \\u escape"))
                pos = a + 6
            else
                parts[#parts + 1] = escapes[c] or fail("bad escape")
                pos = a + 2
            end
        end
    end

    function value()
        skip()
        local c = text:sub(pos, pos)
        if c == "{" then
            pos = pos + 1
            local obj = {}
            skip()
            if text:sub(pos, pos) == "}" then pos = pos + 1 return obj end
            while true do
                skip()
                if text:sub(pos, pos) ~= '"' then fail("expected key") end
                local key = str()
                skip()
                if text:sub(pos, pos) ~= ":" then fail("expected ':'") end
                pos = pos + 1
                obj[key] = value()
                skip()
                local d = text:sub(pos, pos)
                pos = pos + 1
                if d == "}" then return obj end
                if d ~= "," then fail("expected ',' or '}'") end
            end
        elseif c == "[" then
            pos = pos + 1
            local arr, n = {}, 0
            skip()
            if text:sub(pos, pos) == "]" then pos = pos + 1 return arr end
            while true do
                n = n + 1
                arr[n] = value()
                skip()
                local d = text:sub(pos, pos)
                pos = pos + 1
                if d == "]" then return arr end
                if d ~= "," then fail("expected ',' or ']'") end
            end
        elseif c == '"' then
            return str()
        elseif text:sub(pos, pos + 3) == "true" then
            pos = pos + 4 return true
        elseif text:sub(pos, pos + 4) == "false" then
            pos = pos + 5 return false
        elseif text:sub(pos, pos + 3) == "null" then
            pos = pos + 4 return nil
        else
            local num = text:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
            if not num or num == "" then fail("unexpected character") end
            pos = pos + #num
            return tonumber(num)
        end
    end

    local result = value()
    skip()
    if pos <= #text then fail("trailing data") end
    return result
end

return json
