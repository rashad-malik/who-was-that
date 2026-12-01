local Addon = require("helpers.addon")
local Fake = require("helpers.fake_wow")

describe("group capture", function()
    local w, ns

    -- Most tests record straight away; "short groups" below covers the wait.
    local function login(saved, keepWait)
        _G.WhoWasThatDB = saved
        ns = Addon.load()
        w.fire("ADDON_LOADED", "WhoWasThat")
        if not keepWait then ns.db.settings.skipShortGroups = false end
        w.fire("PLAYER_ENTERING_WORLD", true, false)
        w.runTimers()
    end

    local function roster()
        w.fire("GROUP_ROSTER_UPDATE")
        w.runTimers()
    end

    local mira, fred
    before_each(function()
        w = Fake.install()
        mira = Fake.member("Mirabella", "Gildenblade", "0000AAAA", { class = "MAGE", guild = nil })
        fred = Fake.member("Fredward", "Lightsmith", "0000BBBB")
    end)

    after_each(function()
        w.uninstall()
    end)

    it("records party members, but not me", function()
        login()
        w.setGroup("party", { mira, fred })
        roster()
        local players = ns.db.players
        assert.equals("Mirabella Gildenblade", players["Player-1234-0000AAAA"].n)
        assert.equals("Fredward Lightsmith", players["Player-1234-0000BBBB"].n)
        assert.is_nil(players["Player-1234-0ABC1234"])
        local p = players["Player-1234-0000BBBB"]
        assert.equals("ROGUE", p.c)
        assert.equals("Orc", p.r)
        assert.equals(26, p.l)
        assert.equals("Red Tide", p.g)
        assert.same({ t = w.now, s = "g", z = "Elwynn Forest", l = 26, g = "Red Tide", i = 1 }, p.s[1])
    end)

    it("records raid members as raid sightings", function()
        login()
        w.setGroup("raid", { mira, fred })
        roster()
        assert.equals("r", ns.db.players["Player-1234-0000AAAA"].s[1].s)
        assert.is_nil(ns.db.players["Player-1234-0ABC1234"])
    end)

    it("uses the instance name inside a dungeon", function()
        login()
        w.instance = { name = "The Deadmines", type = "party" }
        w.setGroup("party", { mira })
        roster()
        assert.equals("The Deadmines", ns.db.players["Player-1234-0000AAAA"].s[1].z)
    end)

    it("skips non-players and players the game hasn't loaded yet", function()
        login()
        local pet = Fake.member("Wolf", nil, "0000CCCC", { isPlayer = false })
        local loading = Fake.member("Unknown", nil, "0000DDDD")
        w.setGroup("party", { pet, loading })
        roster()
        assert.same({}, ns.db.players)
    end)

    it("scans once for a burst of roster events", function()
        login()
        w.setGroup("party", { mira })
        local scans = 0
        local original = ns.Capture.ScanGroup
        ns.Capture.ScanGroup = function(...) scans = scans + 1 return original(...) end
        for _ = 1, 5 do w.fire("GROUP_ROSTER_UPDATE") end
        assert.equals(1, #w.timers)
    end)

    it("gives everyone in one group the same session, and a new group a new one", function()
        login()
        w.setGroup("party", { mira })
        roster()
        w.setGroup("party", { mira, fred })
        roster()
        local first = ns.db.players["Player-1234-0000AAAA"].s[1].i
        assert.equals(first, ns.db.players["Player-1234-0000BBBB"].s[1].i)

        w.setGroup(nil)
        roster()
        assert.is_nil(ns.db.session)
        w.now = w.now + 60
        w.setGroup("party", { fred })
        roster()
        assert.are_not.equal(first, ns.db.players["Player-1234-0000BBBB"].s[1].i)
        assert.equals(2, #ns.db.players["Player-1234-0000BBBB"].s)
    end)

    it("adds a sighting when the group moves on, not on every roster event", function()
        login()
        w.instance = { name = "The Deadmines", type = "party" }
        w.setGroup("party", { mira })
        roster()
        roster()
        w.now = w.now + 600
        w.instance = { name = "Wailing Caverns", type = "party" }
        w.fire("ZONE_CHANGED_NEW_AREA")
        w.runTimers()
        local s = ns.db.players["Player-1234-0000AAAA"].s
        assert.equals(2, #s)
        assert.equals("Wailing Caverns", s[1].z)
        assert.equals(s[1].i, s[2].i)
    end)

    it("fills in details that arrive later, without blanking known ones", function()
        login()
        mira.level = nil
        w.setGroup("party", { mira })
        roster()
        assert.is_nil(ns.db.players["Player-1234-0000AAAA"].l)
        mira.level = 31
        mira.guild = "Night Watch"
        w.fire("UNIT_LEVEL", "party1")
        w.runTimers()
        assert.equals(31, ns.db.players["Player-1234-0000AAAA"].l)
        mira.guild = nil
        w.fire("UNIT_NAME_UPDATE", "party1")
        w.runTimers()
        assert.equals("Night Watch", ns.db.players["Player-1234-0000AAAA"].g)
    end)

    it("ignores unit updates for units outside the group", function()
        login()
        w.fire("UNIT_LEVEL", "target")
        w.fire("UNIT_LEVEL", Fake.secret())
        assert.equals(0, #w.timers)
    end)

    it("keeps the group session across a reload", function()
        login()
        w.setGroup("party", { mira })
        roster()
        local saved = _G.WhoWasThatDB
        local id = saved.players["Player-1234-0000AAAA"].s[1].i

        -- /reload: the same saved data, a fresh copy of the addon, still grouped
        w.uninstall()
        w = Fake.install()
        w.setGroup("party", { mira, fred })
        w.now = w.now + 30
        login(saved)
        assert.equals(id, ns.db.players["Player-1234-0000BBBB"].s[1].i)
    end)

    it("doesn't end the session on a login scan that sees no group yet", function()
        login()
        w.setGroup("party", { mira })
        roster()
        w.setGroup(nil)
        w.fire("PLAYER_ENTERING_WORLD", false, true)
        w.runTimers()
        assert.is_table(ns.db.session)
    end)

    it("pauses and saves nothing when a GUID is hidden", function()
        login()
        mira.guid = Fake.secret()
        w.setGroup("party", { mira, fred })
        roster()
        assert.is_false(ns.Main.IsRecording())
        assert.is_nil(next(ns.db.players))
    end)

    it("pauses and saves nothing when a name is hidden", function()
        login()
        fred.first = Fake.secret()
        w.setGroup("party", { fred })
        roster()
        assert.is_false(ns.Main.IsRecording())
        assert.is_nil(next(ns.db.players))
    end)

    describe("short groups", function()
        local MIRA = "Player-1234-0000AAAA"
        local FRED = "Player-1234-0000BBBB"

        -- Roster change, then only the short throttle timer: the wait stays queued.
        local function joinParty(members)
            w.setGroup("party", members)
            w.fire("GROUP_ROSTER_UPDATE")
            w.runTimers(1)
        end

        it("are skipped by default", function()
            login(nil, true)
            assert.is_true(ns.db.settings.skipShortGroups)
        end)

        it("record a player once they've stayed 10 seconds", function()
            login(nil, true)
            joinParty({ mira })
            assert.is_nil(ns.db.players[MIRA])
            w.now = w.now + 10
            w.runTimers()
            assert.is_table(ns.db.players[MIRA])
        end)

        it("leave out a player who leaves within 10 seconds", function()
            login(nil, true)
            joinParty({ mira })
            w.now = w.now + 4
            w.setGroup(nil)
            roster()
            w.now = w.now + 10
            w.runTimers()
            assert.is_nil(ns.db.players[MIRA])
        end)

        it("only make newcomers wait", function()
            login(nil, true)
            joinParty({ mira })
            w.now = w.now + 10
            w.runTimers()
            joinParty({ mira, fred })
            assert.is_table(ns.db.players[MIRA])
            assert.is_nil(ns.db.players[FRED])
            w.now = w.now + 3
            joinParty({ mira })
            w.now = w.now + 10
            w.runTimers()
            assert.is_nil(ns.db.players[FRED])
        end)

        it("start the wait again for someone who comes back", function()
            login(nil, true)
            joinParty({ mira })
            w.now = w.now + 5
            joinParty({ fred })
            w.now = w.now + 11
            joinParty({ fred, mira })
            assert.is_nil(ns.db.players[MIRA])
            assert.is_table(ns.db.players[FRED])
        end)

        it("record straight away with the setting off", function()
            login(nil, true)
            ns.db.settings.skipShortGroups = false
            joinParty({ mira })
            assert.is_table(ns.db.players[MIRA])
        end)
    end)

    describe("in a battleground", function()
        local function enterBattleground()
            w.inBattleground = true
            w.restricted[3] = true   -- PvPMatch
            w.restricted[4] = true   -- Map
            w.fire("ZONE_CHANGED_NEW_AREA")
        end

        it("records teammates, even with the PvP and map limits on", function()
            login()
            enterBattleground()
            w.setGroup("raid", { mira, fred })
            roster()
            assert.is_true(ns.Main.IsRecording())
            assert.is_table(ns.db.players["Player-1234-0000AAAA"])
            assert.is_table(ns.db.players["Player-1234-0000BBBB"])
        end)

        it("skips a hidden teammate and records the rest", function()
            login()
            enterBattleground()
            mira.first = Fake.secret()
            w.setGroup("raid", { mira, fred })
            roster()
            assert.is_true(ns.Main.IsRecording())
            assert.is_nil(ns.db.players["Player-1234-0000AAAA"])
            assert.is_table(ns.db.players["Player-1234-0000BBBB"])
        end)

        it("leaves targets out", function()
            login()
            enterBattleground()
            w.units.target = Fake.member("Enemy", "Player", "0000CCCC")
            w.fire("PLAYER_TARGET_CHANGED")
            assert.equals(0, ns.Session.Count())
        end)

        it("pauses for the limits again after leaving, while they're on", function()
            login()
            enterBattleground()
            w.inBattleground = false
            w.fire("ZONE_CHANGED_NEW_AREA")
            assert.is_false(ns.Main.IsRecording())
        end)
    end)

    it("prunes old players a few seconds after login", function()
        local saved = {
            version = 1,
            players = {
                ["Player-1-OLD"] = { n = "Old", ls = w.now - 40 * 86400 },
                ["Player-1-NEW"] = { n = "New", ls = w.now - 2 * 86400 },
            },
        }
        _G.WhoWasThatDB = saved
        ns = Addon.load()
        w.fire("ADDON_LOADED", "WhoWasThat")
        assert.is_table(ns.db.players["Player-1-OLD"])
        w.runTimers()
        assert.is_nil(ns.db.players["Player-1-OLD"])
        assert.is_table(ns.db.players["Player-1-NEW"])
    end)

    it("never saves secret values anywhere", function()
        login()
        mira.guild = Fake.secret()
        mira.race = Fake.secret()
        mira.level = Fake.secret()
        w.setGroup("party", { mira })
        roster()
        local function walk(t)
            for k, v in pairs(t) do
                assert.is_false(Fake.isSecret(k))
                assert.is_false(Fake.isSecret(v))
                if type(v) == "table" then walk(v) end
            end
        end
        walk(_G.WhoWasThatDB)
        assert.equals("Mirabella Gildenblade", ns.db.players["Player-1234-0000AAAA"].n)
        assert.is_nil(ns.db.players["Player-1234-0000AAAA"].g)
    end)
end)
