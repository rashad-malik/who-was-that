local Addon = require("helpers.addon")
local Fake = require("helpers.fake_wow")

describe("tips", function()
    local w, ns, Tips
    local a, b

    before_each(function()
        w = Fake.install()
        ns = Addon.load()
        Tips = ns.Tips
        a = Fake.newObject("Button")
        b = Fake.newObject("Button")
    end)

    after_each(function()
        w.uninstall()
    end)

    local function panel() return w.named.WhoWasThatTip end

    it("waits for the mouse to rest before showing", function()
        Tips.Enter(a, { { text = "Alpha" } })
        assert.is_false(Tips.IsShown())
        w.runTimers()
        assert.is_true(Tips.IsShown())
        assert.equals("Alpha", Tips.Text())
    end)

    it("shows nothing when the mouse passes straight over", function()
        Tips.Enter(a, { { text = "Alpha" } })
        Tips.Leave()
        w.runTimers()
        assert.is_false(Tips.IsShown())
    end)

    it("shows only the last thing the mouse rested on", function()
        Tips.Enter(a, { { text = "Alpha" } })
        Tips.Leave()
        Tips.Enter(b, { { text = "Bravo" } })
        w.runTimers()
        assert.equals("Bravo", Tips.Text())
    end)

    it("swaps the text in place once a tip is open", function()
        Tips.Enter(a, { { text = "Alpha" } })
        w.runTimers()
        Tips.Leave()
        Tips.Enter(b, { { text = "Bravo" } })
        -- no waiting: it changed straight away, without closing
        assert.is_true(Tips.IsShown())
        assert.equals("Bravo", Tips.Text())
        w.runTimers()
        assert.is_true(Tips.IsShown())
    end)

    it("fades in when it first appears, and not when swapping", function()
        Tips.Enter(a, { { text = "Alpha" } })
        w.runTimers()
        assert.is_true(panel().fadeIn.playing)
        panel().fadeIn.playing = false
        Tips.Enter(b, { { text = "Bravo" } })
        assert.is_false(panel().fadeIn.playing)
    end)

    it("fades out a moment after the mouse leaves", function()
        Tips.Enter(a, { { text = "Alpha" } })
        w.runTimers()
        Tips.Leave()
        assert.is_true(Tips.IsShown())
        w.runTimers()
        assert.is_false(Tips.IsShown())
        assert.is_true(panel().fadeOut.playing)
        assert.is_false(panel():IsShown())
    end)

    it("shows two-column lines", function()
        Tips.Enter(a, { { text = "Name" }, { left = "GUID", right = "Player-1-A" } })
        w.runTimers()
        assert.equals("Name\nGUID | Player-1-A", Tips.Text())
    end)

    it("hides lines left over from a longer tip", function()
        Tips.Enter(a, { { text = "1" }, { text = "2" }, { text = "3" } })
        w.runTimers()
        Tips.Enter(b, { { text = "only" } })
        assert.equals("only", Tips.Text())
    end)

    it("sits beside the given frame", function()
        _G.UIParent.width = 2000   -- plenty of room right of the frame (its right edge is 900)
        local side = Fake.newObject("Frame")
        Tips.Enter(a, { { text = "Alpha" } }, side)
        w.runTimers()
        local point = panel().points[#panel().points]
        assert.equals("TOPLEFT", point[1])
        assert.equals(side, point[2])
        assert.equals("TOPRIGHT", point[3])
    end)

    it("goes on the left when there's no room on the right", function()
        _G.UIParent.width = 950
        local side = Fake.newObject("Frame")
        Tips.Enter(a, { { text = "Alpha" } }, side)
        w.runTimers()
        local point = panel().points[#panel().points]
        assert.equals("TOPRIGHT", point[1])
        assert.equals("TOPLEFT", point[3])
    end)

    it("closes with the main window", function()
        ns.db = ns.DB.Load(nil)
        w.slash("")
        Tips.Enter(a, { { text = "Alpha" } })
        w.runTimers()
        w.slash("")
        w.runTimers()
        assert.is_false(Tips.IsShown())
    end)

    it("adds no hint to close buttons", function()
        w.fire("ADDON_LOADED", "WhoWasThat")
        w.slash("")
        ns.CopyBox.Show("x", "Copy 1 player")
        assert.is_nil(w.named.WhoWasThatCopyBox.closeButton.tooltip)
        for _, frame in ipairs(w.frames) do
            if frame.icon and frame.parent and frame.parent.parent == w.named.WhoWasThatWindow then
                assert.is_nil(frame.tooltip)
            end
        end
    end)

    it("adds no hint to stars or the row's Copy link", function()
        w.fire("ADDON_LOADED", "WhoWasThat")
        ns.db.players["Player-1-1"] = { n = "P", ls = w.now, s = { { t = w.now, s = "t" } } }
        w.slash("")
        local row
        for _, r in ipairs(w.named.WhoWasThatWindow.list.rows) do
            if r.item and r.item.guid then row = r end
        end
        assert.is_nil(row.star.tooltip)
        assert.is_nil(row.copyButton.tooltip)
    end)
end)
