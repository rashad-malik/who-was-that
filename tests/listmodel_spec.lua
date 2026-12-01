local Addon = require("helpers.addon")

describe("ListModel", function()
    local ListModel
    local players = {
        a = { n = "Alpha", ls = 300, s = { { s = "g" } } },
        b = { n = "Bravo", ls = 200, s = { { s = "t" } }, st = true },
        c = { n = "Charlie", ls = 100, s = { { s = "w" }, { s = "r" } } },
        d = { n = "Delta", ls = 300, s = { { s = "t" } } },
    }
    local function day(t) return t >= 200 and "Today" or "Yesterday" end
    local function names(items)
        local out = {}
        for _, item in ipairs(items) do out[#out + 1] = item.header and ("# " .. item.header) or item.p.n end
        return out
    end

    before_each(function()
        ListModel = Addon.loadOnly("Core/ListModel.lua").ListModel
    end)

    it("lists everyone newest first, with a heading per day", function()
        local items, count = ListModel.Build(players, "all", day)
        assert.equals(4, count)
        assert.same({ "# Today", "Alpha", "Delta", "Bravo", "# Yesterday", "Charlie" }, names(items))
    end)

    it("filters by how we met", function()
        assert.same({ "# Today", "Alpha", "# Yesterday", "Charlie" }, names((ListModel.Build(players, "group", day))))
        assert.same({ "# Today", "Delta", "Bravo" }, names((ListModel.Build(players, "target", day))))
        assert.same({ "# Yesterday", "Charlie" }, names((ListModel.Build(players, "whisper", day))))
        assert.same({ "# Today", "Bravo" }, names((ListModel.Build(players, "starred", day))))
    end)

    it("returns nothing for an empty log", function()
        local items, count = ListModel.Build({}, "all", day)
        assert.same({}, items)
        assert.equals(0, count)
    end)
end)
