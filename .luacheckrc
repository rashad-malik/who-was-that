-- luacheck config. Run from the repo root: luacheck .
std = "lua51"
max_line_length = 130
exclude_files = { ".lua", ".luarocks", "lua_modules", ".install" }

-- Compat.lua may use exactly the game globals listed in tools/api_usage.txt (api and ui
-- entries). "C_PvP.IsBattleground" allows C_PvP with only that field.
local function addPath(root, name)
    local node, parts = root, {}
    for part in name:gmatch("[^%.]+") do parts[#parts + 1] = part end
    for i, part in ipairs(parts) do
        node[part] = node[part] or {}
        if i == #parts then
            node[part].other_fields = true
        else
            node[part].fields = node[part].fields or {}
            node = node[part].fields
        end
    end
end

local compatGlobals = {}
local list = assert(io.open("tools/api_usage.txt", "r"))
for line in list:lines() do
    local kind, name = line:match("^%s*(%a+)%s+(%S+)")
    if (kind == "api" or kind == "ui") and name ~= "SlashCmdList" then
        addPath(compatGlobals, name)
    end
end
list:close()

-- Lua globals the game doesn't have, or that we route through Compat instead.
local notInGame = { "os", "io", "require", "dofile", "loadfile", "module", "package", "debug", "print" }

files["WhoWasThat/"] = {
    not_globals = notInGame,
}

-- Sentences read better unwrapped.
files["WhoWasThat/Locale/"] = {
    not_globals = notInGame,
    max_line_length = false,
}

files["WhoWasThat/Compat.lua"] = {
    not_globals = notInGame,
    read_globals = compatGlobals,
    globals = {
        "WhoWasThatDB",
        "SLASH_WHOWASTHAT1",
        "WhoWasThatBindings",
        "BINDING_HEADER_WHOWASTHAT",
        "BINDING_NAME_WHOWASTHAT_WINDOW",
        "BINDING_NAME_WHOWASTHAT_CARD",
        "BINDING_NAME_WHOWASTHAT_STAR",
        SlashCmdList = { other_fields = true, read_only = false },
    },
}

files["tests/"] = { std = "+busted" }
