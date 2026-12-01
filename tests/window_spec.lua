local Addon = require("helpers.addon")
local Fake = require("helpers.fake_wow")

describe("main window", function()
    local w, ns

    before_each(function()
        w = Fake.install()
        ns = Addon.load()
        w.fire("ADDON_LOADED", "WhoWasThat")
    end)

    after_each(function()
        w.uninstall()
    end)

    local function window() return w.named.WhoWasThatWindow end

    local function addPlayers(n)
        for i = 1, n do
            ns.db.players["Player-1-" .. i] = {
                n = "Player " .. i, c = "ROGUE", l = 20, ls = w.now - i * 600,
                s = { { t = w.now - i * 600, s = (i % 2 == 0) and "g" or "t", z = "Goldshire" } },
            }
        end
    end

    it("opens and closes with /wwt", function()
        w.slash("")
        assert.is_true(window():IsShown())
        w.slash("")
        assert.is_false(window():IsShown())
    end)

    it("closes with Esc", function()
        w.slash("")
        assert.same({ "WhoWasThatWindow" }, _G.UISpecialFrames)
    end)

    it("isn't built until it's first shown", function()
        assert.is_nil(w.named and w.named.WhoWasThatWindow)
    end)

    it("shows an empty message with no players", function()
        w.slash("")
        assert.matches("Nobody here yet", window().empty.text, 1, true)
        assert.is_true(window().empty:IsShown())
    end)

    it("only creates frames for visible rows", function()
        addPlayers(2000)
        w.slash("")
        local list = window().list
        assert.equals("fallback", list.kind)
        assert.is_true(#list.items > 2000)   -- the players plus their day headings
        assert.is_true(#list.rows <= 12, "created " .. #list.rows .. " rows")
    end)

    it("shows counts in the tab and footer", function()
        addPlayers(1284)
        w.slash("")
        assert.equals("Log 1,284", window().logTab.label.text)
        assert.equals("1,284 players", window().count.text)
    end)

    it("filters with the chips and remembers the choice", function()
        addPlayers(10)
        w.slash("")
        Fake.run(window().chips.target, "OnClick")
        assert.equals("target", ns.db.ui.filter)
        assert.equals("5 players", window().count.text)
        assert.is_true(window().chips.target.active)
        assert.is_false(window().chips.all.active)
    end)

    it("fills rows with name, details and the latest sighting", function()
        addPlayers(1)
        ns.db.players["Player-1-1"].g = "Red Tide"
        w.slash("")
        local row = window().list.rows[2]
        assert.equals("Player 1", row.name.text)
        assert.equals("Rogue 20 \194\183 <Red Tide>", row.details.text)
        assert.matches("^Targeted \194\183 Goldshire \194\183 %d%d:%d%d$", row.line2.text)
    end)

    it("shows details and the GUID on hover", function()
        addPlayers(1)
        w.slash("")
        Fake.run(window().list.rows[2], "OnEnter")
        local text = table.concat(_G.GameTooltip.lines, "\n")
        assert.matches("Player 1", text, 1, true)
        assert.matches("As of ", text, 1, true)
        assert.matches("GUID | Player-1-1", text, 1, true)
    end)

    it("refreshes after new data while open", function()
        w.slash("")
        addPlayers(3)
        ns.Signals.Fire("DataChanged")
        w.runTimers()
        assert.equals("3 players", window().count.text)
    end)

    it("saves its position after moving", function()
        w.slash("")
        local header = nil
        for _, frame in ipairs(w.frames) do
            if frame.scripts.OnDragStop and frame.parent == window() then header = frame end
        end
        Fake.run(header, "OnDragStop")
        assert.same({ p = "CENTER", rp = "CENTER", x = 10, y = -20, w = 460, h = 560 }, ns.db.ui.window)
    end)

    it("reloads to save when asked", function()
        w.slash("")
        Fake.run(window().saveButton, "OnClick")
        assert.equals(1, w.reloads)
    end)
end)
