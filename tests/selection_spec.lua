local Addon = require("helpers.addon")

describe("Selection", function()
    local Selection, sel
    local view = { "a", "b", "c", "d", "e" }

    local function ticked()
        local list = sel:List()
        table.sort(list)
        return list
    end

    before_each(function()
        Selection = Addon.loadOnly("Core/Selection.lua").Selection
        sel = Selection.New()
    end)

    it("toggles a row on click", function()
        sel:Click("b", view, false)
        assert.is_true(sel:Has("b"))
        assert.equals(1, sel:Count())
        sel:Click("b", view, false)
        assert.is_false(sel:Has("b"))
        assert.equals(0, sel:Count())
    end)

    it("selects a range with Shift, in either direction", function()
        sel:Click("b", view, false)
        sel:Click("d", view, true)
        assert.same({ "b", "c", "d" }, ticked())
        sel:Clear()
        sel:Click("e", view, false)
        sel:Click("c", view, true)
        assert.same({ "c", "d", "e" }, ticked())
    end)

    it("treats Shift without an earlier click as a plain click", function()
        sel:Click("c", view, true)
        assert.same({ "c" }, ticked())
    end)

    it("falls back to a plain click when the start of the range is no longer shown", function()
        sel:Click("a", view, false)
        sel:Click("d", { "c", "d" }, true)
        assert.same({ "a", "d" }, ticked())
    end)

    it("selects everything in view, and knows when it has", function()
        assert.is_false(sel:AllSelected(view))
        sel:SelectAll(view)
        assert.equals(5, sel:Count())
        assert.is_true(sel:AllSelected(view))
        assert.is_false(sel:AllSelected({}))
    end)

    it("counts correctly when setting the same value twice", function()
        sel:Set("a", true)
        sel:Set("a", true)
        assert.equals(1, sel:Count())
        sel:Set("a", false)
        sel:Set("a", false)
        assert.equals(0, sel:Count())
    end)

    describe("their group", function()
        local players = {
            a = { s = { { s = "g", i = 7 } } },
            b = { s = { { s = "t" }, { s = "r", i = 7 } } },
            c = { s = { { s = "g", i = 8 } } },
            d = { s = { { s = "t" } } },
        }

        it("finds a player's latest group session", function()
            assert.equals(7, Selection.LatestSession(players.b))
            assert.is_nil(Selection.LatestSession(players.d))
        end)

        it("ticks everyone from that session", function()
            assert.equals(2, sel:SelectSession(players, 7))
            assert.same({ "a", "b" }, ticked())
        end)

        it("does nothing without a session", function()
            assert.equals(0, sel:SelectSession(players, nil))
        end)
    end)
end)
