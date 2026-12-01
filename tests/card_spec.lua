local Addon = require("helpers.addon")
local Fake = require("helpers.fake_wow")

describe("target card", function()
    local w, ns
    local FRED = "Player-6945-00977D4A"

    local function card() return w.named.WhoWasThatCard end
    local function noteBox() return w.named.WhoWasThatNoteBox end

    local function target(unit)
        w.units.target = unit
        w.fire("PLAYER_TARGET_CHANGED")
    end

    local function fred()
        return Fake.member("Fredward", "Lightsmith", "00977D4A", { guid = FRED, class = "PALADIN", level = 60, guild = "Pulse" })
    end

    local function enterBattleground()
        w.inBattleground = true
        w.fire("ZONE_CHANGED_NEW_AREA")
    end

    before_each(function()
        w = Fake.install()
        ns = Addon.load()
        w.fire("ADDON_LOADED", "WhoWasThat")
    end)

    after_each(function()
        w.uninstall()
    end)

    it("toggles with /wwt card, and isn't built before", function()
        assert.is_nil(w.named.WhoWasThatCard)
        w.slash("card")
        assert.is_true(card():IsShown())
        w.slash("card")
        assert.is_false(card():IsShown())
    end)

    it("asks for a target when there isn't one", function()
        w.slash("card")
        assert.equals("Target a player to see who they are.", card().empty.text)
        assert.is_true(card().empty:IsShown())
        assert.is_false(card().keep:IsShown())
    end)

    it("follows the target live", function()
        w.slash("card")
        target(fred())
        assert.equals("Fredward Lightsmith", card().name.text)
        assert.equals("Paladin 60 \194\183 <Pulse>", card().details.text)
        assert.equals(FRED, card().guid.text)
        assert.is_false(card().empty:IsShown())
        target(nil)
        assert.is_true(card().empty:IsShown())
    end)

    it("updates when the target's details arrive", function()
        local f = fred()
        f.level = nil
        w.slash("card")
        target(f)
        assert.equals("Paladin \194\183 <Pulse>", card().details.text)
        f.level = 60
        w.fire("UNIT_LEVEL", "target")
        assert.equals("Paladin 60 \194\183 <Pulse>", card().details.text)
    end)

    it("ignores NPCs", function()
        w.slash("card")
        target(Fake.member("Wolf", nil, "0000CCCC", { isPlayer = false }))
        assert.is_true(card().empty:IsShown())
    end)

    it("keeps (stars) the target, then shows Kept", function()
        w.slash("card")
        target(fred())
        assert.equals("Keep", card().keep.label.text)
        Fake.run(card().keep, "OnClick")
        assert.is_true(ns.db.players[FRED].st)
        assert.is_true(noteBox():IsShown())
        Fake.run(noteBox().skipButton, "OnClick")
        assert.equals("Kept", card().keep.label.text)
    end)

    it("copies the target's name and GUID", function()
        w.slash("card")
        target(fred())
        Fake.run(card().copy, "OnClick")
        assert.equals("Fredward Lightsmith " .. FRED, ns.CopyBox.GetText())
    end)

    it("works as normal in a battleground", function()
        w.slash("card")
        target(fred())
        enterBattleground()
        assert.is_false(card().notice:IsShown())
        assert.is_true(card().keep:IsEnabled())
    end)

    it("doesn't pause for a hidden target in a battleground", function()
        w.slash("card")
        enterBattleground()
        target(Fake.member("Hidden", nil, "x", { guid = Fake.secret() }))
        assert.equals("The game is hiding who this player is.", card().empty.text)
        assert.is_false(card().notice:IsShown())
        assert.is_true(ns.Main.IsRecording())
    end)

    describe("while paused", function()
        before_each(function()
            w.slash("card")
            target(fred())
            ns.Main.NoteSecret()
        end)

        it("shows the amber notice", function()
            assert.is_true(card().notice:IsShown())
            assert.equals(ns.L.PAUSED_SECRET, card().notice.text.text)
        end)

        it("strikes through and disables Keep and Copy", function()
            for _, b in ipairs({ card().keep, card().copy }) do
                assert.is_false(b:IsEnabled())
                assert.is_true(b.strike:IsShown())
            end
            Fake.run(card().keep, "OnClick")
            assert.is_nil(ns.db.players[FRED])
        end)

        it("goes back to normal on leaving", function()
            w.fire("ZONE_CHANGED_NEW_AREA")
            assert.is_false(card().notice:IsShown())
            assert.is_true(card().keep:IsEnabled())
            assert.is_false(card().keep.strike:IsShown())
        end)
    end)

    it("says so when the game hides the target, and pauses", function()
        w.slash("card")
        target(Fake.member("Hidden", nil, "x", { guid = Fake.secret() }))
        assert.equals("The game is hiding who this player is.", card().empty.text)
        assert.is_true(card().notice:IsShown())
    end)

    it("refreshes on a hidden unit event without touching it", function()
        w.slash("card")
        w.fire("UNIT_NAME_UPDATE", Fake.secret())
    end)

    it("remembers where it was moved", function()
        w.slash("card")
        Fake.run(card(), "OnDragStop")
        assert.same({ p = "CENTER", rp = "CENTER", x = 10, y = -20 }, ns.db.ui.card)
    end)
end)
