local Addon = require("helpers.addon")

describe("Format", function()
    local ns, Format, L

    before_each(function()
        ns = Addon.loadOnly("Locale/enUS.lua", "Core/Format.lua")
        Format, L = ns.Format, ns.L
    end)

    it("adds thousands separators", function()
        assert.equals("0", Format.Thousands(0))
        assert.equals("999", Format.Thousands(999))
        assert.equals("1,284", Format.Thousands(1284))
        assert.equals("1,234,567", Format.Thousands(1234567))
    end)

    describe("DayLabel", function()
        local now = os.time({ year = 2026, month = 12, day = 1, hour = 21, min = 40 })
        local function label(t) return Format.DayLabel(L, os.date, os.time, t, now) end

        it("says Today and Yesterday", function()
            assert.equals("Today", label(os.time({ year = 2026, month = 12, day = 1, hour = 0, min = 5 })))
            assert.equals("Yesterday", label(os.time({ year = 2026, month = 11, day = 30, hour = 23, min = 59 })))
            assert.equals("Yesterday", label(os.time({ year = 2026, month = 11, day = 30, hour = 0, min = 1 })))
        end)

        it("gives older days as 'Sun 29 Nov' without a leading zero", function()
            assert.equals("Sun 29 Nov", label(os.time({ year = 2026, month = 11, day = 29, hour = 12 })))
            assert.equals("Tue 3 Nov", label(os.time({ year = 2026, month = 11, day = 3, hour = 12 })))
        end)
    end)

    it("describes how long ago", function()
        assert.equals("less than a minute", Format.Duration(L, 59))
        assert.equals("25m", Format.Duration(L, 25 * 60 + 30))
        assert.equals("1h 20m", Format.Duration(L, 80 * 60))
        assert.equals("3h 0m", Format.Duration(L, 3 * 3600))
    end)

    it("describes class, level and guild", function()
        assert.equals("Rogue 26 \194\183 <Red Tide>", Format.Details(L, "Rogue", { l = 26, g = "Red Tide" }))
        assert.equals("Rogue \194\183 no guild", Format.Details(L, "Rogue", {}))
        assert.equals("no guild", Format.Details(L, nil, {}))
    end)

    it("describes a sighting", function()
        local t = os.time({ year = 2026, month = 12, day = 1, hour = 21, min = 40 })
        assert.equals("Grouped \194\183 The Deadmines \194\183 21:40",
            Format.Sighting(L, os.date, { s = "g", z = "The Deadmines", t = t }))
        assert.equals("Targeted \194\183 21:40", Format.Sighting(L, os.date, { s = "t", t = t }))
    end)
end)
