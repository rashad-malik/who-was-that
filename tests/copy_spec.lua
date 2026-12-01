local Addon = require("helpers.addon")
local Fake = require("helpers.fake_wow")

describe("selecting and copying", function()
    local w, ns

    local function window() return w.named.WhoWasThatWindow end
    local function copyBox() return w.named.WhoWasThatCopyBox end

    -- Rows on screen, players only, top to bottom.
    local function playerRows()
        local rows = {}
        for _, row in ipairs(window().list.rows) do
            if row:IsShown() and row.item and not row.item.header then rows[#rows + 1] = row end
        end
        return rows
    end

    local function click(row, shift)
        w.shift = shift or false
        Fake.run(row, "OnClick")
        w.shift = false
    end

    before_each(function()
        w = Fake.install()
        ns = Addon.load()
        w.fire("ADDON_LOADED", "WhoWasThat")
        -- Five players seen a minute apart; the first three grouped together in session 4.
        for i = 1, 5 do
            ns.db.players["Player-1-" .. i] = {
                n = "Player " .. i, ls = w.now - i * 60,
                s = { { t = w.now - i * 60, s = i <= 3 and "g" or "t", z = "Goldshire", i = i <= 3 and 4 or nil } },
            }
        end
        w.slash("")
    end)

    after_each(function()
        w.uninstall()
    end)

    it("ticks a row when it's clicked, and shows it in the footer", function()
        local rows = playerRows()
        click(rows[2])
        assert.is_true(rows[2].check:GetChecked())
        assert.is_true(rows[2].selectedBg:IsShown())
        assert.equals("1 selected", window().count.text)
        assert.is_true(window().copyButton:IsShown())
        assert.equals("Copy 1 player", window().copyButton.label.text)
        assert.is_true(window().clear:IsShown())
    end)

    it("ticks a range with Shift+click", function()
        local rows = playerRows()
        click(rows[1])
        click(rows[4], true)
        assert.equals("4 selected", window().count.text)
        assert.equals("Copy 4 players", window().copyButton.label.text)
        assert.is_false(playerRows()[5].check:GetChecked())
    end)

    it("selects all in view, then hides the link", function()
        assert.is_true(window().selectAll:IsShown())
        Fake.run(window().selectAll, "OnClick")
        assert.equals("5 selected", window().count.text)
        assert.is_false(window().selectAll:IsShown())
    end)

    it("selects all within the current filter only", function()
        Fake.run(window().chips.target, "OnClick")
        Fake.run(window().selectAll, "OnClick")
        assert.equals("2 selected", window().count.text)
    end)

    it("clears the selection", function()
        click(playerRows()[1])
        Fake.run(window().clear, "OnClick")
        assert.equals("5 players", window().count.text)
        assert.is_false(window().copyButton:IsShown())
        assert.is_false(window().clear:IsShown())
    end)

    it("offers 'Select their group' on hover only for grouped players", function()
        local rows = playerRows()
        Fake.run(rows[1], "OnEnter")
        assert.is_true(rows[1].groupLink:IsShown())
        assert.is_true(rows[1].actions:IsShown())
        Fake.run(rows[1], "OnLeave")
        assert.is_false(rows[1].actions:IsShown())
        Fake.run(rows[5], "OnEnter")
        assert.is_false(rows[5].groupLink:IsShown())
    end)

    it("ticks everyone from the same group session", function()
        local rows = playerRows()
        Fake.run(rows[2].groupLink, "OnClick")
        assert.equals("3 selected", window().count.text)
        rows = playerRows()
        assert.is_true(rows[1].check:GetChecked())
        assert.is_true(rows[3].check:GetChecked())
        assert.is_false(rows[4].check:GetChecked())
    end)

    describe("footer in a narrow window", function()
        local function resize(width)
            window():SetWidth(width)
            Fake.run(window(), "OnSizeChanged")
        end

        it("shows everything when there's room", function()
            click(playerRows()[1])
            resize(460)
            assert.is_true(window().selectAll:IsShown())
            assert.equals("Copy 1 player", window().copyButton.label.text)
        end)

        it("drops 'Select all' before anything overlaps", function()
            click(playerRows()[1])
            resize(380)
            assert.is_false(window().selectAll:IsShown())
            assert.is_true(window().clear:IsShown())
            assert.equals("Copy 1 player", window().copyButton.label.text)
        end)

        it("shortens the copy button when even that isn't enough", function()
            click(playerRows()[1])
            resize(300)
            assert.equals("Copy 1", window().copyButton.label.text)
            assert.is_true(window().clear:IsShown())
        end)

        it("brings 'Select all' back when the window widens", function()
            click(playerRows()[1])
            resize(380)
            resize(460)
            assert.is_true(window().selectAll:IsShown())
        end)
    end)

    it("forgets ticks on players that were removed", function()
        click(playerRows()[1])
        ns.db.players["Player-1-1"] = nil
        ns.Window.Refresh()
        assert.equals(0, ns.Window.selection:Count())
    end)

    describe("the copy box", function()
        it("opens with the selected players, one per line", function()
            local rows = playerRows()
            click(rows[3])
            click(rows[1])
            Fake.run(window().copyButton, "OnClick")
            assert.is_true(copyBox():IsShown())
            assert.equals("Player 1 Player-1-1\nPlayer 3 Player-1-3", ns.CopyBox.GetText())
            assert.equals("Copy 2 players", copyBox().title.text)
            assert.equals("Press Ctrl+C to copy", copyBox().hint.text)
        end)

        it("copies a single player from the row", function()
            local rows = playerRows()
            Fake.run(rows[2], "OnEnter")
            Fake.run(rows[2].copyButton, "OnClick")
            assert.equals("Player 2 Player-1-2", ns.CopyBox.GetText())
            assert.equals(0, ns.Window.selection:Count())
        end)

        it("says Cmd+C on a Mac", function()
            w.mac = true
            Fake.run(playerRows()[1].copyButton, "OnClick")
            assert.equals("Press Cmd+C to copy", copyBox().hint.text)
        end)

        it("says Copied and closes after Ctrl+C", function()
            Fake.run(playerRows()[1].copyButton, "OnClick")
            w.ctrl = true
            Fake.run(copyBox().edit, "OnKeyDown", "C")
            assert.equals("Copied", copyBox().hint.text)
            assert.is_true(copyBox():IsShown())
            w.runTimers()
            assert.is_false(copyBox():IsShown())
        end)

        it("also closes after Cmd+C", function()
            Fake.run(playerRows()[1].copyButton, "OnClick")
            w.meta = true
            Fake.run(copyBox().edit, "OnKeyDown", "C")
            w.runTimers()
            assert.is_false(copyBox():IsShown())
        end)

        it("selects all the text again when Ctrl or Cmd goes down", function()
            Fake.run(playerRows()[1].copyButton, "OnClick")
            local edit = copyBox().edit
            for _, key in ipairs({ "LCTRL", "RCTRL", "LMETA", "RMETA" }) do
                edit.highlighted = false   -- a click or arrow key cleared it
                Fake.run(edit, "OnKeyDown", key)
                assert.is_true(edit.highlighted, key)
            end
        end)

        it("selects all the text again after a click inside", function()
            Fake.run(playerRows()[1].copyButton, "OnClick")
            local edit = copyBox().edit
            edit.highlighted = false
            Fake.run(edit, "OnMouseUp", "LeftButton")
            assert.is_true(edit.highlighted)
        end)

        it("ignores C without Ctrl", function()
            Fake.run(playerRows()[1].copyButton, "OnClick")
            Fake.run(copyBox().edit, "OnKeyDown", "C")
            w.runTimers()
            assert.is_true(copyBox():IsShown())
        end)

        it("closes with Esc", function()
            Fake.run(playerRows()[1].copyButton, "OnClick")
            Fake.run(copyBox().edit, "OnEscapePressed")
            assert.is_false(copyBox():IsShown())
            assert.is_truthy(table.concat(_G.UISpecialFrames, " "):find("WhoWasThatCopyBox", 1, true))
        end)

        it("puts the text back if it's typed over", function()
            Fake.run(playerRows()[1].copyButton, "OnClick")
            local edit = copyBox().edit
            edit:SetText("oops")
            Fake.run(edit, "OnTextChanged", true)
            assert.equals("Player 1 Player-1-1", edit.text)
        end)
    end)
end)
