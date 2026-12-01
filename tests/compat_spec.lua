local Addon = require("helpers.addon")
local Fake = require("helpers.fake_wow")

describe("Compat", function()
    local w, ns, Compat

    before_each(function()
        w = Fake.install()
        ns = Addon.load()
        Compat = ns.Compat
    end)

    after_each(function()
        w.uninstall()
    end)

    describe("names", function()
        it("joins first name and surname for a unit", function()
            assert.equals("Sifinja Gadeema", Compat.GetFullName("player"))
        end)

        it("uses the first name alone when the game gives no surname", function()
            w.units.party1 = { first = "Brukzag", guid = "Player-1-B" }
            assert.equals("Brukzag", Compat.GetFullName("party1"))
        end)

        it("returns nil for a unit that isn't there", function()
            assert.is_nil(Compat.GetFullName("party4"))
        end)

        it("normalises chat names", function()
            assert.equals("Sifinja Gadeema", Compat.NormalizeChatName("Sifinja-Gadeema"))
        end)

        it("learns the surname separator from the game", function()
            _G.C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator = function(n) return (n:gsub("~", "-")) end
            assert.equals("Sifinja Gadeema", Compat.NormalizeChatName("Sifinja~Gadeema"))
            assert.same({ "~" }, Compat.GetSurnameSeparators())
        end)

        it("gets class, race, level and guild for another player", function()
            w.units.party1 = { first = "Brukzag", surname = "Ironhide", guid = "Player-1-B",
                class = "WARRIOR", race = "Orc", level = 20, guild = "Red Tide" }
            assert.same({ guid = "Player-1-B", name = "Brukzag Ironhide", class = "WARRIOR", race = "Orc",
                level = 20, guild = "Red Tide" }, Compat.GetUnitInfo("party1"))
        end)

        it("doesn't mistake an error message for a detail", function()
            w.units.party1 = { first = "Brukzag", guid = "Player-1-B" }
            _G.UnitRace = function() error("boom") end
            assert.is_nil(Compat.GetUnitInfo("party1").race)
        end)

        it("ignores non-player GUIDs", function()
            w.units.party1 = { first = "Brukzag", guid = "Creature-0-1-2-3-4" }
            assert.is_nil(Compat.GetUnitInfo("party1"))
        end)
    end)

    describe("secret values", function()
        it("treats nothing as secret when the game has no secret system", function()
            _G.issecretvalue = nil
            assert.is_false(Compat.IsSecret("x"))
            assert.equals("x", Compat.Safe("x"))
        end)

        it("hides a secret first name", function()
            w.units.target = { first = Fake.secret(), surname = "Gadeema", guid = "Player-1-C" }
            local name, secret = Compat.GetFullName("target")
            assert.is_nil(name)
            assert.is_true(secret)
        end)

        it("hides a secret surname", function()
            w.units.target = { first = "Sifinja", surname = Fake.secret(), guid = "Player-1-C" }
            local name, secret = Compat.GetFullName("target")
            assert.is_nil(name)
            assert.is_true(secret)
        end)

        it("hides a secret GUID", function()
            w.units.target = { first = "Sifinja", guid = Fake.secret() }
            local guid, secret = Compat.GetUnitGUID("target")
            assert.is_nil(guid)
            assert.is_true(secret)
        end)

        it("hides a secret chat name", function()
            local name, secret = Compat.NormalizeChatName(Fake.secret())
            assert.is_nil(name)
            assert.is_true(secret)
        end)

        it("treats a secret battleground answer as not in a battleground", function()
            w.inBattleground = Fake.secret()
            assert.is_false(Compat.IsInBattleground())
        end)
    end)

    describe("events", function()
        it("calls handlers with the event's arguments", function()
            local got
            Compat.On("PLAYER_TARGET_CHANGED", function(...) got = { ... } end)
            w.fire("PLAYER_TARGET_CHANGED", 1, "two")
            assert.same({ 1, "two" }, got)
        end)

        it("says no to an event the game doesn't have", function()
            w.invalidEvents.NOT_AN_EVENT = true
            assert.is_false(Compat.On("NOT_AN_EVENT", function() end))
            assert.is_false(Compat.ApiExists("event", "NOT_AN_EVENT"))
        end)
    end)

    it("finds nested globals and misses absent ones", function()
        assert.is_true(Compat.ApiExists("api", "C_PvP.IsBattleground"))
        assert.is_false(Compat.ApiExists("ui", "ScrollUtil.InitScrollBoxListWithScrollBar"))
        assert.is_false(Compat.ApiExists("api", "UnitGUID.Nope"))
    end)

    it("lists restrictions sorted by name", function()
        w.restricted[3] = true
        local list = Compat.GetRestrictions()
        assert.same({
            { name = "Combat", active = false },
            { name = "Encounter", active = false },
            { name = "Map", active = false },
            { name = "PvPMatch", active = true },
        }, list)
    end)

    it("returns nil restrictions when the system is missing", function()
        _G.C_RestrictedActions = nil
        assert.is_nil(Compat.GetRestrictions())
    end)
end)
