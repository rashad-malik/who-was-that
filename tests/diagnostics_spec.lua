local Addon = require("helpers.addon")
local Fake = require("helpers.fake_wow")

local function joined(lines)
    return table.concat(lines, "\n")
end

describe("/wwt check", function()
    local w, ns

    before_each(function()
        w = Fake.install()
        ns = Addon.load()
        w.fire("ADDON_LOADED", "WhoWasThat")
    end)

    after_each(function()
        w.uninstall()
    end)

    it("prints the client build and interface", function()
        ns.Diagnostics.Run()
        local text = joined(w.chat)
        assert.matches("interface 16001", text, 1, true)
        assert.matches("1.60.1.70790", text, 1, true)
    end)

    it("names missing UI parts in red", function()
        ns.Diagnostics.Run()
        local text = joined(w.chat)
        assert.matches("|cffff6b6bScrollUtil.InitScrollBoxListWithScrollBar", text, 1, true)
    end)

    it("shows each name function's values with their bytes", function()
        ns.Diagnostics.Run()
        local text = joined(w.chat)
        assert.matches('UnitNameUnmodified: "Sifinja" ', text, 1, true)
        assert.matches("[83 105 102 105 110 106 97]", text, 1, true)
        assert.matches('"Sifinja-Gadeema"', text, 1, true)
        assert.matches("Sifinja Gadeema", text, 1, true)
    end)

    it("reports units that aren't there", function()
        ns.Diagnostics.Run()
        assert.matches("party1: nobody there", joined(w.chat), 1, true)
    end)

    it("shows a hidden GUID without touching it", function()
        w.units.target = { first = "Brukzag", guid = Fake.secret() }
        ns.Diagnostics.Run()
        assert.matches("target: |cfffbbf24hidden by the game", joined(w.chat), 1, true)
    end)

    it("shows hidden names without touching them", function()
        w.units.target = { first = Fake.secret(), guid = "Player-1-C" }
        ns.Diagnostics.Run()
        assert.matches("(hidden by the game)", joined(w.chat), 1, true)
    end)

    it("doubles | so chat doesn't treat game text as a code", function()
        w.units.target = { first = "A|cff", guid = "Player-1-C" }
        ns.Diagnostics.Run()
        assert.matches('"A||cff"', joined(w.chat), 1, true)
    end)

    it("says when I'm not in a group", function()
        ns.Diagnostics.Run()
        assert.matches("Whole group: not in a group", joined(w.chat), 1, true)
    end)

    it("checks everyone in a raid, not just my party", function()
        w.setGroup("raid", {
            Fake.member("A", "One", "000A"),
            Fake.member("B", "Two", "000B", { guid = Fake.secret() }),
            Fake.member("C", "Three", "000C", { first = Fake.secret() }),
            Fake.member("D", "Four", "000D"),
        })
        ns.Diagnostics.Run()
        assert.matches("Whole raid of 4: 3 GUIDs seen, 1 hidden, 0 not loaded yet; 1 names hidden",
            joined(w.chat), 1, true)
    end)

    it("leaves me out of the raid count", function()
        w.setGroup("raid", { Fake.member("A", "One", "000A") })
        ns.Diagnostics.Run()
        assert.matches("Whole raid of 1: 1 GUIDs seen", joined(w.chat), 1, true)
    end)

    it("reports saved data stats", function()
        ns.db.players.a = { n = "A", ls = 1764500000, st = true }
        ns.Diagnostics.Run()
        assert.matches("Saved data: 1 players, 1 starred", joined(w.chat), 1, true)
    end)

    it("shows the paused reason", function()
        w.inBattleground = true
        w.fire("ZONE_CHANGED_NEW_AREA")
        ns.Diagnostics.Run()
        assert.matches("Paused in battlegrounds", joined(w.chat), 1, true)
    end)
end)
