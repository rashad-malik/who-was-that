local Addon = require("helpers.addon")

describe("Recording", function()
    local ns, Recording

    before_each(function()
        ns = Addon.loadOnly("Locale/enUS.lua", "Core/Recording.lua")
        Recording = ns.Recording
    end)

    it("records when nothing is in the way", function()
        assert.is_false(Recording.Evaluate({}))
    end)

    it("pauses in battlegrounds", function()
        local paused, reason = Recording.Evaluate({ inBattleground = true })
        assert.is_true(paused)
        assert.equals("battleground", reason)
    end)

    it("ignores combat and encounter restrictions", function()
        local paused = Recording.Evaluate({
            restrictions = { { name = "Combat", active = true }, { name = "Encounter", active = true } },
        })
        assert.is_false(paused)
    end)

    it("pauses for any other active restriction", function()
        local paused, reason, detail = Recording.Evaluate({
            restrictions = { { name = "Combat", active = false }, { name = "PvPMatch", active = true } },
        })
        assert.is_true(paused)
        assert.equals("restricted", reason)
        assert.equals("PvPMatch", detail)
    end)

    it("pauses when a secret value was seen", function()
        local paused, reason = Recording.Evaluate({ secretSeen = true })
        assert.is_true(paused)
        assert.equals("secret", reason)
    end)

    it("puts data from a newer version first", function()
        local _, reason = Recording.Evaluate({ newerData = true, inBattleground = true })
        assert.equals("newer", reason)
    end)

    it("describes each state in plain words", function()
        local L = ns.L
        assert.equals(L.RECORDING_ACTIVE, Recording.Describe(L, false))
        assert.equals(L.PAUSED_BATTLEGROUND, Recording.Describe(L, true, "battleground"))
        assert.matches("PvPMatch", Recording.Describe(L, true, "restricted", "PvPMatch"))
        assert.equals(L.PAUSED_SECRET, Recording.Describe(L, true, "secret"))
    end)
end)
