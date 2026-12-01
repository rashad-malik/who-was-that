local Addon = require("helpers.addon")

describe("the strings file", function()
    local source = assert(io.open("WhoWasThat/Locale/enUS.lua")):read("*a")

    it("defines each string once", function()
        local seen = {}
        for key in source:gmatch("\nL%.([%w_]+)%s*=") do
            assert.is_nil(seen[key], "L." .. key .. " is defined twice")
            seen[key] = true
        end
    end)

    it("has every string the addon uses", function()
        local L = Addon.loadOnly("Locale/enUS.lua").L
        for _, file in ipairs(Addon.files()) do
            local code = assert(io.open(Addon.DIR .. file)):read("*a")
            for key in code:gmatch("%f[%w_]L%.([%u_][%u%d_]*)") do
                assert.is_string(L[key], file .. " uses L." .. key .. ", which isn't defined")
            end
        end
    end)
end)
