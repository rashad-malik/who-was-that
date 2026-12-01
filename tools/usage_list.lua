-- Reads tools/api_usage.txt into { { kind = "api", name = "UnitGUID" }, ... }.
-- Shared by check_usage.lua and check_api.lua. Errors on a malformed line.
local KINDS = { api = true, event = true, ui = true }

return function(path)
    local file = assert(io.open(path, "r"))
    local list, seen, lineNo = {}, {}, 0
    for line in file:lines() do
        lineNo = lineNo + 1
        line = line:gsub("\r$", "")
        if not line:match("^%s*#") and line:match("%S") then
            local kind, name = line:match("^%s*(%S+)%s+(%S+)%s*$")
            if not kind or not KINDS[kind] then
                error(("%s:%d: expected '<api|event|ui> <name>', got %q"):format(path, lineNo, line))
            end
            if seen[name] then
                error(("%s:%d: %s is listed twice"):format(path, lineNo, name))
            end
            seen[name] = true
            list[#list + 1] = { kind = kind, name = name }
        end
    end
    file:close()
    return list
end
