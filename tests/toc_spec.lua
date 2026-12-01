local Addon = require("helpers.addon")

local function listLuaFiles(dir)
    -- No lfs in plain Lua: ask the shell (works in CI and in the test container).
    local files = {}
    local pipe = assert(io.popen('find "' .. dir .. '" -name "*.lua" | sort'))
    for line in pipe:lines() do
        files[#files + 1] = line:sub(#dir + 1)
    end
    pipe:close()
    return files
end

describe("the TOC", function()
    local text

    before_each(function()
        text = table.concat(Addon.tocLines(), "\n")
    end)

    it("targets WoW: Forever", function()
        assert.matches("## Interface: 16001\n", text, 1, true)
    end)

    it("has the required fields", function()
        assert.matches("## Title: Who Was That\n", text, 1, true)
        assert.matches("## Version: @project-version@\n", text, 1, true)
        assert.matches("## SavedVariables: WhoWasThatDB\n", text, 1, true)
        assert.matches("## IconTexture: Interface\\Icons\\Ability_Rogue_Disguise\n", text, 1, true)
        assert.matches("## Notes: ", text, 1, true)
    end)

    it("lists every Lua file exactly once, and only files that exist", function()
        local listed = {}
        for _, file in ipairs(Addon.files()) do
            if file:match("%.lua$") then
                assert.is_nil(listed[file], file .. " is listed twice")
                listed[file] = true
                assert.is_truthy(io.open(Addon.DIR .. file), file .. " doesn't exist")
            end
        end
        for _, file in ipairs(listLuaFiles(Addon.DIR)) do
            assert.is_true(listed[file] == true, file .. " is missing from the TOC")
        end
    end)

    it("loads Compat before anything that uses it, and Main last", function()
        local files = Addon.files()
        local position = {}
        for i, f in ipairs(files) do position[f] = i end
        assert.is_true(position["Locale/enUS.lua"] < position["Compat.lua"])
        assert.is_true(position["Core/Names.lua"] < position["Compat.lua"])
        assert.equals(#files, position["Core/Main.lua"])
    end)
end)
