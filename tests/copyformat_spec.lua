local Addon = require("helpers.addon")

describe("CopyFormat", function()
    local CopyFormat
    local players = {
        ["Player-6945-00977D4A"] = { n = "Fredward Lightsmith", ls = 100, nt = "rude", g = "Pulse" },
        ["Player-6947-007924B4"] = { n = "Mirabella Gildenblade", ls = 300 },
        ["Player-1-AAAA"] = { n = "Néphélées Krastinov", ls = 300 },
    }

    before_each(function()
        CopyFormat = Addon.loadOnly("Core/CopyFormat.lua").CopyFormat
    end)

    it("writes one player per line: full name, a space, the GUID", function()
        local text, n = CopyFormat.Build(players, { "Player-6945-00977D4A" })
        assert.equals("Fredward Lightsmith Player-6945-00977D4A", text)
        assert.equals(1, n)
    end)

    it("orders newest first, then by name, with no notes or other details", function()
        local text, n = CopyFormat.Build(players, { "Player-6945-00977D4A", "Player-6947-007924B4", "Player-1-AAAA" })
        assert.equals(table.concat({
            "Mirabella Gildenblade Player-6947-007924B4",
            "Néphélées Krastinov Player-1-AAAA",
            "Fredward Lightsmith Player-6945-00977D4A",
        }, "\n"), text)
        assert.equals(3, n)
    end)

    it("skips players that are no longer saved", function()
        local text, n = CopyFormat.Build(players, { "Player-gone", "Player-1-AAAA" })
        assert.equals("Néphélées Krastinov Player-1-AAAA", text)
        assert.equals(1, n)
    end)

    it("returns nothing for nothing", function()
        local text, n = CopyFormat.Build(players, {})
        assert.equals("", text)
        assert.equals(0, n)
    end)
end)
