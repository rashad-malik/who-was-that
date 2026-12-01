-- Keeps the API usage list honest. Run from the repo root:
--
--   lua tools/check_usage.lua           check (CI runs this)
--   lua tools/check_usage.lua --write   regenerate WhoWasThat/Core/ApiUsage.lua
--
-- Checks that:
--   * WhoWasThat/Core/ApiUsage.lua (the in-game copy /wwt check uses) matches the list
--   * every event the addon registers is in the list
-- luacheck covers the rest: it only lets Compat.lua use globals from the list, and no other
-- file use any game global at all.
local readList = dofile("tools/usage_list.lua")

local LIST = "tools/api_usage.txt"
local GENERATED = "WhoWasThat/Core/ApiUsage.lua"
local TOC = "WhoWasThat/WhoWasThat_Camelot.toc"

local function readFile(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

local function generate(list)
    local out = {
        "-- Generated from tools/api_usage.txt by tools/check_usage.lua --write. Don't edit by hand.",
        "local _, ns = ...",
        "",
        "ns.ApiUsage = {",
    }
    for _, e in ipairs(list) do
        out[#out + 1] = ('    { kind = "%s", name = "%s" },'):format(e.kind, e.name)
    end
    out[#out + 1] = "}"
    return table.concat(out, "\n") .. "\n"
end

local list = readList(LIST)
local expected = generate(list)
local problems = {}

if arg[1] == "--write" then
    local f = assert(io.open(GENERATED, "wb"))
    f:write(expected)
    f:close()
    print("Wrote " .. GENERATED)
elseif readFile(GENERATED) ~= expected then
    problems[#problems + 1] = GENERATED .. " is out of date. Run: lua tools/check_usage.lua --write"
end

local events = {}
for _, e in ipairs(list) do
    if e.kind == "event" then events[e.name] = true end
end

for line in assert(readFile(TOC)):gmatch("[^\r\n]+") do
    if not line:match("^%s*#") and line:match("%.lua%s*$") then
        local path = "WhoWasThat/" .. line:gsub("\\", "/"):gsub("%s+$", "")
        local source = readFile(path)
        if not source then
            problems[#problems + 1] = TOC .. " lists " .. path .. ", which doesn't exist"
        else
            for event in source:gmatch('Compat%.On%(%s*"([%w_]+)"') do
                if not events[event] then
                    problems[#problems + 1] = path .. " registers " .. event .. ", which isn't in " .. LIST
                end
            end
        end
    end
end

if #problems > 0 then
    for _, p in ipairs(problems) do io.stderr:write("error: ", p, "\n") end
    os.exit(1)
end
print(("API usage list OK (%d entries)"):format(#list))
