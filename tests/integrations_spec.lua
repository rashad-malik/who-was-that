local Addon = require("helpers.addon")
local Fake = require("helpers.fake_wow")

describe("ways in", function()
    local w, ns
    local FRED = "Player-6945-00977D4A"

    before_each(function()
        w = Fake.install()
        ns = Addon.load()
        w.fire("ADDON_LOADED", "WhoWasThat")
    end)

    after_each(function()
        w.uninstall()
    end)

    describe("minimap button", function()
        local function button() return w.named.WhoWasThatMinimapButton end

        it("is on the minimap edge by default", function()
            assert.is_true(button():IsShown())
            local p = button().points[#button().points]
            assert.equals(_G.Minimap, p[2])
            -- 225 degrees at radius 70 + 10
            assert.is_true(math.abs(p[4] - (-56.57)) < 0.1)
            assert.is_true(math.abs(p[5] - (-56.57)) < 0.1)
        end)

        it("opens the card on click and the window on right-click", function()
            Fake.run(button(), "OnClick", "LeftButton")
            assert.is_true(ns.Card.IsShown())
            Fake.run(button(), "OnClick", "RightButton")
            assert.is_true(ns.Window.IsShown())
        end)

        it("snaps to the edge where it's dropped and remembers the angle", function()
            button().cx, button().cy = 1000, 760   -- straight above the minimap's centre
            Fake.run(button(), "OnDragStop")
            assert.equals(90, ns.db.ui.minimapAngle)
            local p = button().points[#button().points]
            assert.is_true(math.abs(p[4]) < 0.01)
            assert.is_true(math.abs(p[5] - 80) < 0.01)
        end)

        it("ignores the click that some clients send at the end of a drag", function()
            Fake.run(button(), "OnDragStop")
            Fake.run(button(), "OnClick", "LeftButton")
            assert.is_false(ns.Card.IsShown())
            w.runTimers()
            Fake.run(button(), "OnClick", "LeftButton")
            assert.is_true(ns.Card.IsShown())
        end)

        it("shows the game's own tooltip at once, without our fade", function()
            Fake.run(button(), "OnEnter")
            assert.is_true(_G.GameTooltip:IsShown())
            assert.equals(button(), _G.GameTooltip.owner)
            assert.equals("Who Was That", _G.GameTooltip.lines[1])
            assert.same({ 1, 0.82, 0 }, _G.GameTooltip.titleColor)   -- the usual gold title
            assert.equals(4, #_G.GameTooltip.lines)
            assert.is_false(ns.Tips.IsShown())
            Fake.run(button(), "OnLeave")
            assert.is_false(_G.GameTooltip:IsShown())
        end)

        it("can be turned off", function()
            ns.db.settings.minimap = false
            ns.MinimapButton.Apply()
            assert.is_false(button():IsShown())
        end)

        it("works out angles all the way round", function()
            local M = ns.MinimapButton
            assert.equals(0, M.AngleFrom(1, 0))
            assert.equals(90, M.AngleFrom(0, 1))
            assert.equals(180, M.AngleFrom(-1, 0))
            assert.equals(270, M.AngleFrom(0, -1))
        end)
    end)

    describe("addon compartment", function()
        it("adds an entry that opens the card or the window", function()
            assert.equals(1, #w.compartment)
            local entry = w.compartment[1]
            assert.equals("Who Was That", entry.text)
            entry.func("WhoWasThat", "LeftButton")
            assert.is_true(ns.Card.IsShown())
            entry.func(nil, { buttonName = "RightButton" })
            assert.is_true(ns.Window.IsShown())
        end)
    end)

    describe("right-click menus", function()
        local function labels(entries)
            local out = {}
            for _, e in ipairs(entries) do out[#out + 1] = e.label or e.kind end
            return out
        end

        before_each(function()
            w.units.target = Fake.member("Fredward", "Lightsmith", "00977D4A", { guid = FRED })
        end)

        it("adds Keep (star) to player menus", function()
            local entries = w.openMenu("MENU_UNIT_TARGET", { unit = "target", name = "Fredward" })
            assert.same({ "divider", "Who Was That", "Keep (star)" }, labels(entries))
        end)

        it("stars the player from the menu, and then offers Unstar", function()
            local entries = w.openMenu("MENU_UNIT_TARGET", { unit = "target" })
            entries[3].onClick()
            assert.is_true(ns.db.players[FRED].st)
            entries = w.openMenu("MENU_UNIT_TARGET", { unit = "target" })
            assert.equals("Unstar", entries[3].label)
        end)

        it("works for chat names, by GUID", function()
            local guid = "Player-6947-007924B4"
            local entries = w.openMenu("MENU_UNIT_FRIEND", { name = "Mirabella", server = "Gildenblade",
                playerLocation = { GetGUID = function() return guid end } })
            entries[3].onClick()
            assert.equals("Mirabella Gildenblade", ns.db.players[guid].n)
        end)

        it("adds nothing for NPCs, myself or hidden players", function()
            assert.same({}, w.openMenu("MENU_UNIT_PLAYER", { guid = "Creature-0-1-2-3" }))
            assert.same({}, w.openMenu("MENU_UNIT_PLAYER", { unit = "player" }))
            w.units.target.guid = Fake.secret()
            assert.same({}, w.openMenu("MENU_UNIT_TARGET", { unit = "target" }))
        end)

        it("adds nothing while paused", function()
            w.inBattleground = true
            w.fire("ZONE_CHANGED_NEW_AREA")
            assert.same({}, w.openMenu("MENU_UNIT_TARGET", { unit = "target" }))
        end)

        it("quietly does without a menu system", function()
            w.uninstall()
            w = Fake.install()
            _G.Menu = nil
            ns = Addon.load()
            assert.is_false(ns.Integrations.menus)
        end)
    end)

    describe("key bindings", function()
        it("have names in the Key Bindings screen", function()
            assert.equals("Star your target", _G.BINDING_NAME_WHOWASTHAT_STAR)
        end)

        it("sit in their own Who Was That section, not the shared AddOns one", function()
            local xml = assert(io.open("WhoWasThat/Bindings.xml")):read("*a")
            local count = 0
            for binding in xml:gmatch("<Binding [^>]*>") do
                count = count + 1
                assert.matches('category="Who Was That"', binding, 1, true)
            end
            assert.equals(3, count)
        end)

        it("toggle the window and card, and star the target", function()
            _G.WhoWasThatBindings.ToggleWindow()
            assert.is_true(ns.Window.IsShown())
            _G.WhoWasThatBindings.ToggleCard()
            assert.is_true(ns.Card.IsShown())
            w.units.target = Fake.member("Fredward", "Lightsmith", "00977D4A", { guid = FRED })
            _G.WhoWasThatBindings.StarTarget()
            assert.is_true(ns.db.players[FRED].st)
        end)

        it("match the functions in Bindings.xml", function()
            local xml = assert(io.open("WhoWasThat/Bindings.xml")):read("*a")
            for call in xml:gmatch("WhoWasThatBindings%.(%w+)%(%)") do
                assert.is_function(_G.WhoWasThatBindings[call], call)
            end
            for name in xml:gmatch('name="WHOWASTHAT_(%w+)"') do
                assert.is_string(_G["BINDING_NAME_WHOWASTHAT_" .. name], name)
            end
        end)
    end)
end)
