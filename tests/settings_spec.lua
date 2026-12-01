local Addon = require("helpers.addon")
local Fake = require("helpers.fake_wow")

describe("settings", function()
    local w, ns

    local function panel() return ns.SettingsPanel.Panels()[1] end
    local function confirm() return w.named.WhoWasThatConfirm end
    local function open()
        w.slash("")
        Fake.run(w.named.WhoWasThatWindow.gear, "OnClick")
    end

    before_each(function()
        w = Fake.install()
        ns = Addon.load()
        w.fire("ADDON_LOADED", "WhoWasThat")
        ns.db.players["Player-1-A"] = { n = "A", ls = w.now, st = true, nt = "note" }
        ns.db.players["Player-1-B"] = { n = "B", ls = w.now }
    end)

    after_each(function()
        w.uninstall()
    end)

    it("adds a Who Was That page to the game's Settings, built only when first shown", function()
        assert.equals("Who Was That", w.settingsPage.name)
        assert.equals(w.settingsPage, w.settingsRegistered)
        assert.same({}, ns.SettingsPanel.Panels())
    end)

    it("opens from the gear in the window", function()
        open()
        assert.equals(42, w.settingsOpened)
        assert.equals(1, #ns.SettingsPanel.Panels())
    end)

    it("shows the current settings", function()
        ns.db.settings.keepDays = 60
        ns.db.settings.logWhispers = true
        open()
        assert.is_true(panel().keepChips[60].active)
        assert.is_false(panel().keepChips[30].active)
        assert.is_true(panel().skipShortGroups:GetChecked())
        assert.is_false(panel().logTargets:GetChecked())
        assert.is_true(panel().logWhispers:GetChecked())
        assert.is_true(panel().minimap:GetChecked())
    end)

    it("offers 7, 14, 30, 60 and 90 days, and forever", function()
        open()
        local labels = {}
        for _, days in ipairs(ns.SettingsPanel.KEEP_OPTIONS) do
            labels[#labels + 1] = panel().keepChips[days].label.text
        end
        assert.same({ "7 days", "14 days", "30 days", "60 days", "90 days", "Forever" }, labels)
    end)

    it("changes how long players are kept", function()
        open()
        Fake.run(panel().keepChips[0], "OnClick")
        assert.equals(0, ns.db.settings.keepDays)
        assert.is_true(panel().keepChips[0].active)
        Fake.run(panel().keepChips[7], "OnClick")
        assert.equals(7, ns.db.settings.keepDays)
    end)

    it("switches skipping short groups", function()
        open()
        Fake.run(panel().skipShortGroups, "OnClick")
        assert.is_false(ns.db.settings.skipShortGroups)
        assert.is_false(panel().skipShortGroups:GetChecked())
    end)

    it("switches keeping targets and whispers in the log", function()
        open()
        Fake.run(panel().logTargets, "OnClick")
        assert.is_true(ns.db.settings.logTargets)
        Fake.run(panel().logWhispers, "OnClick")
        assert.is_true(ns.db.settings.logWhispers)
        Fake.run(panel().logTargets, "OnClick")
        assert.is_false(ns.db.settings.logTargets)
    end)

    it("hides and shows the minimap button straight away", function()
        open()
        Fake.run(panel().minimap, "OnClick")
        assert.is_false(ns.db.settings.minimap)
        assert.is_false(w.named.WhoWasThatMinimapButton:IsShown())
        Fake.run(panel().minimap, "OnClick")
        assert.is_true(w.named.WhoWasThatMinimapButton:IsShown())
    end)

    describe("deleting all data", function()
        before_each(function()
            w.whisper("Mirabella-Gildenblade", "Player-6947-007924B4")
            ns.db.settings.keepDays = 90
            open()
            Fake.run(panel().deleteButton, "OnClick")
        end)

        it("asks first, with a red button", function()
            assert.is_true(confirm():IsShown())
            assert.same({ "Delete everything", "Cancel" }, ns.Confirm.Labels())
            assert.matches("can't be undone", confirm().text.text, 1, true)
            assert.is_table(ns.db.players["Player-1-A"])
        end)

        it("removes every player, star, note and the session list, keeping settings", function()
            Fake.run(confirm().buttons[1], "OnClick")
            assert.same({}, ns.db.players)
            assert.equals(0, ns.Session.Count())
            assert.equals(90, ns.db.settings.keepDays)
            assert.matches("Deleted 2 players", w.chat[#w.chat], 1, true)
            assert.equals("Log 0", w.named.WhoWasThatWindow.tabs.log.label.text)
        end)

        it("does nothing on cancel", function()
            Fake.run(confirm().buttons[2], "OnClick")
            assert.is_table(ns.db.players["Player-1-A"])
            assert.equals(1, ns.Session.Count())
        end)
    end)

    it("shows its own window when the game has no Settings system", function()
        w.uninstall()
        w = Fake.install()
        _G.Settings = nil
        ns = Addon.load()
        w.fire("ADDON_LOADED", "WhoWasThat")
        open()
        assert.is_true(w.named.WhoWasThatSettings:IsShown())
        assert.equals(1, #ns.SettingsPanel.Panels())
    end)

    it("changes nothing in data from a newer version", function()
        w.uninstall()
        w = Fake.install()
        _G.WhoWasThatDB = { version = 999, players = { a = { n = "A" } }, settings = { keepDays = 5 } }
        ns = Addon.load()
        w.fire("ADDON_LOADED", "WhoWasThat")
        open()
        Fake.run(panel().keepChips[30], "OnClick")
        ns.SettingsPanel.DeleteAll()
        assert.equals(5, _G.WhoWasThatDB.settings.keepDays)
        assert.is_table(_G.WhoWasThatDB.players.a)
    end)
end)
