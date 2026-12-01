local Addon = require("helpers.addon")
local Fake = require("helpers.fake_wow")

describe("start-up", function()
    local w, ns

    before_each(function()
        w = Fake.install()
        ns = Addon.load()
    end)

    after_each(function()
        w.uninstall()
    end)

    it("loads saved data when the game says the addon is loaded", function()
        _G.WhoWasThatDB = { players = { a = { n = "A", ls = 1 } } }
        w.fire("ADDON_LOADED", "SomeOtherAddon")
        assert.is_nil(ns.db)
        w.fire("ADDON_LOADED", "WhoWasThat")
        assert.equals(_G.WhoWasThatDB, ns.db)
        assert.equals(ns.DB.VERSION, _G.WhoWasThatDB.version)
        assert.equals("A", ns.db.players.a.n)
    end)

    it("creates saved data on first run", function()
        w.fire("ADDON_LOADED", "WhoWasThat")
        assert.is_table(_G.WhoWasThatDB)
        assert.is_table(_G.WhoWasThatDB.players)
    end)

    it("stops recording and warns when the data is from a newer version", function()
        _G.WhoWasThatDB = { version = 999 }
        w.fire("ADDON_LOADED", "WhoWasThat")
        assert.is_false(ns.Main.IsRecording())
        assert.matches("newer version", w.chat[#w.chat])
        assert.equals(999, _G.WhoWasThatDB.version)
    end)

    it("won't star or note anyone in data from a newer version", function()
        _G.WhoWasThatDB = { version = 999, players = { a = { n = "A", ls = 1 } } }
        w.fire("ADDON_LOADED", "WhoWasThat")
        ns.Stars.Toggle("a")
        assert.is_nil(_G.WhoWasThatDB.players.a.st)
        assert.is_false(ns.Main.CanEdit())
    end)

    it("pauses in a battleground and resumes after leaving", function()
        w.fire("ADDON_LOADED", "WhoWasThat")
        w.inBattleground = true
        w.fire("PLAYER_ENTERING_WORLD", false, false)
        assert.is_false(ns.Main.IsRecording())
        w.inBattleground = false
        w.fire("ZONE_CHANGED_NEW_AREA")
        assert.is_true(ns.Main.IsRecording())
    end)

    it("looks at restrictions again after the restriction event", function()
        w.fire("ADDON_LOADED", "WhoWasThat")
        w.restricted[3] = true
        w.fire("ADDON_RESTRICTION_STATE_CHANGED", 3, 1)
        assert.is_true(ns.Main.IsRecording())
        w.runTimers()
        assert.is_false(ns.Main.IsRecording())
    end)

    it("pauses after a secret value until the next zone change", function()
        w.fire("ADDON_LOADED", "WhoWasThat")
        ns.Main.NoteSecret()
        assert.is_false(ns.Main.IsRecording())
        w.fire("ZONE_CHANGED_NEW_AREA")
        assert.is_true(ns.Main.IsRecording())
    end)

    describe("/wwt", function()
        it("registers the command", function()
            assert.equals("/wwt", _G.SLASH_WHOWASTHAT1)
            assert.is_function(_G.SlashCmdList.WHOWASTHAT)
        end)

        it("shows help for an unknown command", function()
            w.slash("nonsense")
            assert.matches("Commands", w.chat[1])
        end)

        it("runs the check", function()
            w.fire("ADDON_LOADED", "WhoWasThat")
            w.slash("CHECK")
            assert.matches("Check", w.chat[1])
            assert.is_true(#w.chat > 10)
        end)
    end)
end)
