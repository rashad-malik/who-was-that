local Addon = require("helpers.addon")
local Fake = require("helpers.fake_wow")

describe("searching in the window", function()
    local w, ns

    local function window() return w.named.WhoWasThatWindow end
    local function box() return window().searchBox end

    local function playerRows()
        local rows = {}
        for _, row in ipairs(window().list.rows) do
            if row:IsShown() and row.item and not row.item.header then rows[#rows + 1] = row end
        end
        return rows
    end
    local function shownNames()
        local out = {}
        for _, row in ipairs(playerRows()) do out[#out + 1] = row.item.p.n end
        return out
    end

    -- Type into the search box, then let the debounce run.
    local function type(text)
        box():SetText(text)
        Fake.run(box(), "OnTextChanged", true)
        w.runTimers()
    end

    local function add(guid, p)
        p.ls = p.ls or w.now
        ns.db.players[guid] = p
    end

    before_each(function()
        w = Fake.install()
        ns = Addon.load()
        w.fire("ADDON_LOADED", "WhoWasThat")
        add("Player-1-A", { n = "Brukzag Ironhide", g = "Red Tide", c = "WARRIOR", l = 20, ls = w.now - 60,
            s = { { t = w.now - 60, s = "g", z = "The Deadmines", i = 1 } } })
        add("Player-1-B", { n = "Néphélées Krastinov", c = "ROGUE", ls = w.now - 120, st = true, sa = w.now,
            nt = "Ninja looted", s = { { t = w.now - 120, s = "t", z = "Goldshire" } } })
        add("Player-1-C", { n = "Bruk Stonefist", c = "PALADIN", ls = w.now - 180,
            s = { { t = w.now - 180, s = "g", z = "Goldshire", i = 2 } } })
        w.slash("")
    end)

    after_each(function()
        w.uninstall()
    end)

    it("shows a placeholder until something is typed", function()
        assert.equals("Search names, guilds, places, notes", window().searchPlaceholder.text)
        assert.is_true(window().searchPlaceholder:IsShown())
        type("b")
        assert.is_false(window().searchPlaceholder:IsShown())
        assert.is_true(window().searchClear:IsShown())
    end)

    it("waits for a pause in typing before searching", function()
        box():SetText("deadmines")
        Fake.run(box(), "OnTextChanged", true)
        assert.equals(3, #playerRows())
        w.runTimers()
        assert.same({ "Brukzag Ironhide" }, shownNames())
    end)

    it("searches only once for a burst of typing, with the last text", function()
        for _, text in ipairs({ "g", "go", "gol", "gold" }) do
            box():SetText(text)
            Fake.run(box(), "OnTextChanged", true)
        end
        local searches = 0
        local original = ns.Window.SetSearch
        ns.Window.SetSearch = function(...) searches = searches + 1 return original(...) end
        w.runTimers()
        ns.Window.SetSearch = original
        assert.equals(1, searches)
        assert.same({ "Néphélées Krastinov", "Bruk Stonefist" }, shownNames())
    end)

    it("ranks best first, without day headings", function()
        type("bruk")
        assert.same({ "Bruk Stonefist", "Brukzag Ironhide" }, shownNames())
        for _, row in ipairs(window().list.rows) do
            if row:IsShown() then assert.is_nil(row.item.header) end
        end
    end)

    it("highlights the matching letters, through accents", function()
        type("nephe")
        local name = playerRows()[1].name.text
        assert.equals("|cff5c9effNéphé|rlées Krastinov", name)
    end)

    it("highlights matches in the second line, but no scattered letters there", function()
        type("deadmines")
        assert.matches("The |cff5c9effDeadmines|r", playerRows()[1].line2.text, 1, true)
        -- letters in order light up in the name only
        type("brkzg")
        assert.equals("|cff5c9effBr|ru|cff5c9effkz|ra|cff5c9effg|r Ironhide", playerRows()[1].name.text)
        assert.is_nil(playerRows()[1].details.text:find("|c", 1, true))
        assert.is_nil(playerRows()[1].line2.text:find("|c", 1, true))
    end)

    it("suggests close names when nothing matches", function()
        type("brukzzzg")
        local first = window().list.rows[1]
        assert.equals("Did you mean...", first.item.header)
        assert.equals("Brukzag Ironhide", shownNames()[1])
    end)

    it("says so when nothing is even close", function()
        type("xylophone")
        assert.equals('Nobody matches "xylophone".', window().empty.text)
        assert.is_true(window().empty:IsShown())
    end)

    it("searches within the current filter and tab", function()
        type("goldshire")
        assert.equals(2, #playerRows())
        Fake.run(window().chips.group, "OnClick")
        assert.same({ "Bruk Stonefist" }, shownNames())
        Fake.run(window().tabs.starred, "OnClick")
        assert.same({ "Néphélées Krastinov" }, shownNames())
    end)

    it("finds notes on the Starred tab", function()
        Fake.run(window().tabs.starred, "OnClick")
        type("ninja")
        assert.same({ "Néphélées Krastinov" }, shownNames())
        assert.equals("|cff5c9effNinja|r looted", playerRows()[1].line2.text)
    end)

    it("clears with Esc, then a second Esc leaves the box", function()
        type("bruk")
        Fake.run(box(), "OnEscapePressed")
        Fake.run(box(), "OnTextChanged", true)
        w.runTimers()
        assert.equals("", box().text)
        assert.equals(3, #playerRows())
        assert.is_nil(playerRows()[1].name.text:find("|c", 1, true))
    end)

    it("clears with the x button", function()
        type("bruk")
        Fake.run(window().searchClear, "OnClick")
        Fake.run(box(), "OnTextChanged", true)
        w.runTimers()
        assert.equals(3, #playerRows())
    end)

    it("copies search results like any other list", function()
        type("bruk")
        Fake.run(window().selectAll, "OnClick")
        Fake.run(window().copyButton, "OnClick")
        assert.equals("Brukzag Ironhide Player-1-A\nBruk Stonefist Player-1-C", ns.CopyBox.GetText())
    end)

    it("prepares everyone's search text a few seconds after login", function()
        w.runTimers()
        local entry = ns.Search.Entry("Player-1-A", ns.db.players["Player-1-A"])
        assert.matches(" deadmines ", entry.all, 1, true)
    end)
end)
