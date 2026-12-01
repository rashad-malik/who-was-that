local Addon = require("helpers.addon")
local Fake = require("helpers.fake_wow")

describe("This session", function()
    local w, ns
    local FRED = "Player-6945-00977D4A"
    local MIRA = "Player-6947-007924B4"

    local function window() return w.named.WhoWasThatWindow end
    local function noteBox() return w.named.WhoWasThatNoteBox end

    local function target(unit)
        w.units.target = unit
        w.fire("PLAYER_TARGET_CHANGED")
    end

    local function playerRows()
        local rows = {}
        for _, row in ipairs(window().list.rows) do
            if row:IsShown() and row.item and not row.item.header then rows[#rows + 1] = row end
        end
        return rows
    end

    before_each(function()
        w = Fake.install()
        ns = Addon.load()
        w.fire("ADDON_LOADED", "WhoWasThat")
    end)

    after_each(function()
        w.uninstall()
    end)

    describe("targets", function()
        it("go on the session list, not the saved log", function()
            target(Fake.member("Fredward", "Lightsmith", "00977D4A", { guid = FRED, guild = "Pulse" }))
            local p = ns.Session.Get(FRED)
            assert.equals("Fredward Lightsmith", p.n)
            assert.equals("Pulse", p.g)
            assert.same({ t = w.now, s = "t", z = "Elwynn Forest", l = 26, g = "Pulse" }, p.s[1])
            assert.is_nil(ns.db.players[FRED])
            assert.equals(1, ns.Session.Count())
        end)

        it("also go in the log when that setting is on", function()
            ns.db.settings.logTargets = true
            target(Fake.member("Fredward", "Lightsmith", "00977D4A", { guid = FRED }))
            assert.equals("t", ns.db.players[FRED].s[1].s)
        end)

        it("skip me, non-players and clearing the target", function()
            target(w.units.player)
            target(Fake.member("Wolf", nil, "0000CCCC", { isPlayer = false }))
            target(nil)
            assert.equals(0, ns.Session.Count())
        end)

        it("count re-targeting in the same place as one sighting", function()
            local fred = Fake.member("Fredward", "Lightsmith", "00977D4A", { guid = FRED })
            target(fred)
            w.now = w.now + 60
            target(fred)
            assert.equals(1, #ns.Session.Get(FRED).s)
            assert.equals(w.now, ns.Session.Get(FRED).ls)
        end)

        it("pause recording when hidden, like group members", function()
            target(Fake.member("Hidden", nil, "0000DDDD", { guid = Fake.secret() }))
            assert.is_false(ns.Main.IsRecording())
            assert.equals(0, ns.Session.Count())
        end)

        it("aren't recorded while paused", function()
            w.inBattleground = true
            w.fire("ZONE_CHANGED_NEW_AREA")
            target(Fake.member("Fredward", "Lightsmith", "00977D4A", { guid = FRED }))
            assert.equals(0, ns.Session.Count())
        end)
    end)

    describe("whispers", function()
        it("take the sender's GUID from the event and their full name", function()
            w.whisper("Mirabella-Gildenblade", MIRA)
            local p = ns.Session.Get(MIRA)
            assert.equals("Mirabella Gildenblade", p.n)
            assert.equals("w", p.s[1].s)
            assert.is_nil(ns.db.players[MIRA])
        end)

        it("add class, race and level when the game knows them", function()
            w.byGuid[MIRA] = { first = "Mirabella", surname = "Gildenblade", class = "MAGE", race = "Gnome", level = 44 }
            w.whisper("Mirabella-Gildenblade", MIRA)
            local p = ns.Session.Get(MIRA)
            assert.equals("MAGE", p.c)
            assert.equals("Gnome", p.r)
            assert.equals(44, p.l)
        end)

        it("use the fuller name when chat leaves out the surname", function()
            w.byGuid[MIRA] = { first = "Mirabella", surname = "Gildenblade" }
            w.whisper("Mirabella", MIRA)
            assert.equals("Mirabella Gildenblade", ns.Session.Get(MIRA).n)
        end)

        it("also go in the log when that setting is on", function()
            ns.db.settings.logWhispers = true
            w.whisper("Mirabella-Gildenblade", MIRA)
            assert.equals("w", ns.db.players[MIRA].s[1].s)
        end)

        it("skip a hidden sender without pausing recording", function()
            w.whisper("Mirabella-Gildenblade", Fake.secret())
            w.whisper(Fake.secret(), MIRA)
            w.byGuid[MIRA] = { first = Fake.secret() }
            w.whisper("Mirabella-Gildenblade", MIRA)
            assert.equals(0, ns.Session.Count())
            assert.is_true(ns.Main.IsRecording())
        end)

        it("ignore anything that isn't a player, and myself", function()
            w.whisper("Some NPC", "Creature-0-1-2-3-4-5")
            w.whisper("Sifinja-Gadeema", "Player-1234-0ABC1234")
            w.whisper("Nobody", nil)
            assert.equals(0, ns.Session.Count())
        end)
    end)

    it("is empty again after a reload", function()
        w.whisper("Mirabella-Gildenblade", MIRA)
        w.uninstall()
        w = Fake.install()
        ns = Addon.load()
        w.fire("ADDON_LOADED", "WhoWasThat")
        assert.equals(0, ns.Session.Count())
    end)

    it("is never written to saved data", function()
        target(Fake.member("Fredward", "Lightsmith", "00977D4A", { guid = FRED }))
        w.whisper("Mirabella-Gildenblade", MIRA)
        assert.is_nil(next(_G.WhoWasThatDB.players))
    end)

    it("drops the oldest when it gets very long", function()
        ns.Session.MAX = 3
        for i = 1, 5 do
            w.now = w.now + 1
            w.whisper("P-" .. i, "Player-1-" .. i)
        end
        assert.equals(3, ns.Session.Count())
        assert.is_nil(ns.Session.Get("Player-1-1"))
        assert.is_table(ns.Session.Get("Player-1-5"))
    end)

    describe("the tab", function()
        before_each(function()
            w.now = w.now + 80 * 60
            target(Fake.member("Fredward", "Lightsmith", "00977D4A", { guid = FRED }))
            w.now = w.now + 60
            w.whisper("Mirabella-Gildenblade", MIRA)
            w.runTimers()
            w.slash("")
            Fake.run(window().tabs.session, "OnClick")
        end)

        it("shows its count and when the session started", function()
            assert.equals("This session 2", window().tabs.session.label.text)
            assert.equals("Since login, 1h 21m ago. Cleared when you log out or reload. Star anyone you want to keep.",
                window().sessionIntro.text)
            assert.is_true(window().sessionIntro:IsShown())
            assert.is_false(window().chips.all:IsShown())
        end)

        it("keeps the intro text inside the window's padding, in line with the search box", function()
            local function point(frame, name)
                for _, p in ipairs(frame.points) do
                    if p[1] == name then return p end
                end
            end
            local row = window().chipRow
            -- the row spans the whole window, so the 12 px padding isn't added twice
            assert.equals(window(), point(row, "LEFT")[2])
            assert.equals(window(), point(row, "RIGHT")[2])
            local intro = window().sessionIntro
            assert.equals(12, point(intro, "TOPLEFT")[2])
            assert.equals(-12, point(intro, "RIGHT")[2])
            -- and the search box uses the same 12 px
            local search = window().searchBox:GetParent()
            assert.equals(12, point(search, "TOPLEFT")[4])
            assert.equals(-12, point(search, "TOPRIGHT")[4])
        end)

        it("lists newest first, with how we met", function()
            local rows = playerRows()
            assert.equals("Mirabella Gildenblade", rows[1].name.text)
            assert.matches("^Whispered", rows[1].line2.text)
            assert.matches("^Targeted", rows[2].line2.text)
        end)

        it("stars someone only on this list by copying them into the log", function()
            Fake.run(playerRows()[1].star, "OnClick")
            Fake.run(noteBox().skipButton, "OnClick")
            local saved = ns.db.players[MIRA]
            assert.equals("Mirabella Gildenblade", saved.n)
            assert.is_true(saved.st)
            assert.equals("w", saved.s[1].s)
            assert.are_not.equal(ns.Session.Get(MIRA), saved)
            assert.is_true(playerRows()[1].star.starred)
            assert.equals("Starred 1", window().tabs.starred.label.text)
        end)

        it("copies players who are only on this list", function()
            Fake.run(window().selectAll, "OnClick")
            Fake.run(window().copyButton, "OnClick")
            assert.equals("Mirabella Gildenblade " .. MIRA .. "\nFredward Lightsmith " .. FRED, ns.CopyBox.GetText())
        end)

        it("keeps ticks on session players when switching tabs", function()
            Fake.run(playerRows()[1], "OnClick")
            Fake.run(window().tabs.log, "OnClick")
            assert.equals(1, ns.Window.selection:Count())
        end)

        it("shows an empty message after a reload", function()
            ns.Session.Start(w.now)
            ns.Window.Refresh()
            assert.matches("Nobody yet", window().empty.text, 1, true)
        end)
    end)
end)
