-- Compares the APIs and events in tools/api_usage.txt against the Forever API reference
-- (docs/api.json from https://github.com/Atraeau/WoW-Addons). Run from the repo root:
--
--   lua tools/check_api.lua path/to/api.json                    report, exit 1 on problems
--   lua tools/check_api.lua path/to/api.json --write-baseline   save today's signatures
--
-- Reports anything we use that has disappeared, or whose arguments, returns or event
-- payload differ from tools/api_baseline.txt. "ui" entries aren't in the reference, so
-- they're listed as "check in game" (/wwt check covers them).
local json = dofile("tools/json.lua")
local readList = dofile("tools/usage_list.lua")

local LIST = "tools/api_usage.txt"
local BASELINE = "tools/api_baseline.txt"

local apiPath, flag = arg[1], arg[2]
if not apiPath then
    io.stderr:write("usage: lua tools/check_api.lua path/to/api.json [--write-baseline]\n")
    os.exit(2)
end

local function readFile(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

local data = json.decode(assert(readFile(apiPath), "can't read " .. apiPath))
local globals = data.globals or {}

local function fields(list)
    local out = {}
    for _, f in ipairs(list or {}) do
        out[#out + 1] = ("%s: %s%s"):format(f.name, f.type, f.nilable and "?" or "")
    end
    return table.concat(out, ", ")
end

-- name -> signature text for every documented function and event
local functions, events = {}, {}
for _, system in ipairs(data.systems or {}) do
    local namespaced = type(globals[system.name]) == "table"
    for _, fn in ipairs(system.functions or {}) do
        local name = namespaced and (system.name .. "." .. fn.name) or fn.name
        functions[name] = "(" .. fields(fn.arguments) .. ") -> " .. fields(fn.returns)
    end
    for _, ev in ipairs(system.events or {}) do
        events[ev.literalName] = "(" .. fields(ev.payload) .. ")"
    end
end

local function exists(name)
    if functions[name] or globals[name] == "function" then return true end
    local namespace, member = name:match("^([^.]+)%.(.+)$")
    if namespace and type(globals[namespace]) == "table" then
        for _, m in ipairs(globals[namespace]) do
            if m == member then return true end
        end
    end
    return false
end

local baseline = {}
for line in (readFile(BASELINE) or ""):gmatch("[^\r\n]+") do
    local name, sig = line:match("^([^\t]+)\t(.*)$")
    if name then baseline[name] = sig end
end

local list = readList(LIST)
local current, missing, changed, uiOnly = {}, {}, {}, {}
for _, e in ipairs(list) do
    if e.kind == "ui" then
        uiOnly[#uiOnly + 1] = e.name
    else
        local found, sig
        if e.kind == "event" then
            sig = events[e.name]
            found = sig ~= nil
        else
            found = exists(e.name)
            sig = functions[e.name]
        end
        if not found then
            missing[#missing + 1] = ("`%s` (%s)"):format(e.name, e.kind)
        elseif sig then
            current[#current + 1] = { e.name, sig }
            if baseline[e.name] and baseline[e.name] ~= sig then
                changed[#changed + 1] = ("`%s`\n  - was: `%s`\n  - now: `%s`"):format(e.name, baseline[e.name], sig)
            end
        end
    end
end

if flag == "--write-baseline" then
    table.sort(current, function(a, b) return a[1] < b[1] end)
    local f = assert(io.open(BASELINE, "wb"))
    for _, c in ipairs(current) do f:write(c[1], "\t", c[2], "\n") end
    f:close()
    print(("Wrote %s (%d signatures)"):format(BASELINE, #current))
    os.exit(0)
end

local meta = data.meta or {}
print(("## API check against Forever %s (build %s, interface %s)\n"):format(
    tostring(meta.version), tostring(meta.build), tostring(meta.interface)))
if #missing == 0 and #changed == 0 then
    print("Everything in `tools/api_usage.txt` is still there, with the same signatures.")
else
    if #missing > 0 then
        print("### Gone from the API\n")
        for _, m in ipairs(missing) do print("- " .. m) end
        print("")
    end
    if #changed > 0 then
        print("### Signature changed\n")
        for _, c in ipairs(changed) do print("- " .. c) end
        print("")
    end
    print("Fix these in `WhoWasThat/Compat.lua`, then run `lua tools/check_api.lua <api.json> --write-baseline`.")
end
print("\nNot in the reference, check in game with `/wwt check`: " .. table.concat(uiOnly, ", "))
os.exit((#missing > 0 or #changed > 0) and 1 or 0)
