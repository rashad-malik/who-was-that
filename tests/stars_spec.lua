local Addon = require("helpers.addon")
local Fake = require("helpers.fake_wow")

describe("stars and notes in the window", function()
    local w, ns

    local function window() return w.named.WhoWasThatWindow end
    local function noteBox() return w.named.WhoWasThatNoteBox end
    local function confirm() return w.named.WhoWasThatConfirm end
    local function player(i) return ns.db.players["Player-1-" .. i] end

    local function playerRows()
        local rows = {}
        for _, row in ipairs(window().list.rows) do
            if row:IsShown() and row.item and not row.item.header then rows[#rows + 1] = row end
        end
        return rows
    end

    -- The row currently showing player i.
    local function rowFor(i)
        for _, row in ipairs(playerRows()) do
            if row.item.guid == "Player-1-" .. i then return row end
        end
    end

    local function typeNote(text)
        noteBox().edit:SetText(text)
        Fake.run(noteBox().edit, "OnTextChanged", true)
    end

    before_each(function()
        w = Fake.install()
        ns = Addon.load()
        w.fire("ADDON_LOADED", "WhoWasThat")
        for i = 1, 3 do
            ns.db.players["Player-1-" .. i] = {
                n = "Player " .. i, ls = w.now - i * 60,
                s = { { t = w.now - i * 60, s = "g", z = "Goldshire", i = 1 } },
            }
        end
        w.slash("")
    end)

    after_each(function()
        w.uninstall()
    end)

    it("stars a player at once and offers a note", function()
        Fake.run(rowFor(2).star, "OnClick")
        assert.is_true(player(2).st)
        assert.is_true(noteBox():IsShown())
        assert.equals("Keep Player 2", noteBox().title.text)
        assert.equals("Why are you keeping them? (optional)", noteBox().prompt.text)
        assert.equals("Skip", noteBox().skipButton.label.text)
        assert.is_true(rowFor(2).star.starred)
    end)

    it("keeps the star when the note is skipped", function()
        Fake.run(rowFor(2).star, "OnClick")
        Fake.run(noteBox().skipButton, "OnClick")
        assert.is_false(noteBox():IsShown())
        assert.is_true(player(2).st)
        assert.is_nil(player(2).nt)
    end)

    it("saves the note and shows a note icon", function()
        Fake.run(rowFor(2).star, "OnClick")
        typeNote("Left mid-dungeon")
        assert.equals("16/250", noteBox().counter.text)
        Fake.run(noteBox().saveButton, "OnClick")
        assert.equals("Left mid-dungeon", player(2).nt)
        assert.is_true(rowFor(2).noteIcon:IsShown())
        assert.is_false(rowFor(1).noteIcon:IsShown())
    end)

    it("saves the note on Enter", function()
        Fake.run(rowFor(1).star, "OnClick")
        typeNote("Spammed")
        Fake.run(noteBox().edit, "OnEnterPressed")
        assert.equals("Spammed", player(1).nt)
    end)

    it("shows the full note when hovering the note icon and the row", function()
        Fake.run(rowFor(2).star, "OnClick")
        typeNote("A long note about what happened")
        Fake.run(noteBox().saveButton, "OnClick")
        Fake.run(rowFor(2).noteIcon, "OnEnter")
        w.runTimers()
        assert.matches("A long note about what happened", ns.Tips.Text(), 1, true)
        Fake.run(rowFor(2), "OnEnter")
        assert.matches("A long note about what happened", ns.Tips.Text(), 1, true)
    end)

    it("edits a note from the row", function()
        Fake.run(rowFor(2).star, "OnClick")
        typeNote("first")
        Fake.run(noteBox().saveButton, "OnClick")
        local row = rowFor(2)
        Fake.run(row, "OnEnter")
        assert.is_true(row.noteLink:IsShown())
        assert.equals("Edit note", row.noteLink.label.text)
        Fake.run(row.noteLink, "OnClick")
        assert.equals("Note for Player 2", noteBox().title.text)
        assert.equals("first", noteBox().edit.text)
        assert.equals("Cancel", noteBox().skipButton.label.text)
        typeNote("second")
        Fake.run(noteBox().saveButton, "OnClick")
        assert.equals("second", player(2).nt)
    end)

    it("offers 'Add note' only on starred players", function()
        Fake.run(rowFor(1), "OnEnter")
        assert.is_false(rowFor(1).noteLink:IsShown())
        Fake.run(rowFor(1).star, "OnClick")
        Fake.run(noteBox().skipButton, "OnClick")
        Fake.run(rowFor(1), "OnEnter")
        assert.is_true(rowFor(1).noteLink:IsShown())
        assert.equals("Add note", rowFor(1).noteLink.label.text)
    end)

    it("unstars a player without a note straight away", function()
        Fake.run(rowFor(1).star, "OnClick")
        Fake.run(noteBox().skipButton, "OnClick")
        Fake.run(rowFor(1).star, "OnClick")
        assert.is_nil(player(1).st)
        assert.is_falsy(confirm() and confirm():IsShown())
    end)

    describe("unstarring someone with a note", function()
        before_each(function()
            Fake.run(rowFor(3).star, "OnClick")
            typeNote("Kicked me")
            Fake.run(noteBox().saveButton, "OnClick")
            Fake.run(rowFor(3).star, "OnClick")
        end)

        it("asks whether to keep the note", function()
            assert.is_true(confirm():IsShown())
            assert.same({ "Keep note", "Delete note", "Cancel" }, ns.Confirm.Labels())
            assert.matches("removed after 30 days", confirm().text.text, 1, true)
            assert.is_true(player(3).st)
        end)

        it("keeps the note when asked", function()
            Fake.run(confirm().buttons[1], "OnClick")
            assert.is_nil(player(3).st)
            assert.equals("Kicked me", player(3).nt)
            assert.is_true(rowFor(3).noteIcon:IsShown())
        end)

        it("deletes the note when asked", function()
            Fake.run(confirm().buttons[2], "OnClick")
            assert.is_nil(player(3).st)
            assert.is_nil(player(3).nt)
        end)

        it("changes nothing on cancel", function()
            Fake.run(confirm().buttons[3], "OnClick")
            assert.is_true(player(3).st)
            assert.equals("Kicked me", player(3).nt)
        end)
    end)

    describe("hover links in a narrow window", function()
        -- Player 2: starred with a note, and grouped, so all three links apply.
        local row
        before_each(function()
            Fake.run(rowFor(2).star, "OnClick")
            typeNote("note")
            Fake.run(noteBox().saveButton, "OnClick")
            row = rowFor(2)
        end)

        local function hoverAt(width)
            row:SetWidth(width)
            Fake.run(row, "OnEnter")
        end

        -- Everything shown must fit between the text start and the star.
        local function assertNoOverlap()
            local right = row:GetWidth() - 12 - row.star:GetWidth() - 6 - row.noteIcon:GetWidth()
            local used = 48 + row.name:GetWidth()
            if row.actions:IsShown() then used = used + 10 + row.actions:GetWidth() end
            assert.is_true(used <= right, ("text and links need %d px, only %d available"):format(used, right))
        end

        it("shows all three links when there's room", function()
            hoverAt(460)
            assert.is_true(row.copyButton:IsShown())
            assert.is_true(row.noteLink:IsShown())
            assert.is_true(row.groupLink:IsShown())
            assertNoOverlap()
        end)

        it("drops 'Select their group' first", function()
            hoverAt(300)
            assert.is_true(row.copyButton:IsShown())
            assert.is_true(row.noteLink:IsShown())
            assert.is_false(row.groupLink:IsShown())
            assertNoOverlap()
        end)

        it("keeps Copy longest", function()
            hoverAt(220)
            assert.is_true(row.copyButton:IsShown())
            assert.is_false(row.noteLink:IsShown())
            assert.is_false(row.groupLink:IsShown())
            assertNoOverlap()
        end)

        it("shows no links at all when even Copy won't fit", function()
            hoverAt(150)
            assert.is_false(row.actions:IsShown())
        end)

        it("cuts a long name short instead of running under the links", function()
            player(2).n = "Néphélées Krastinovavitchelaborovskaya"
            ns.Window.Refresh()
            row = rowFor(2)
            hoverAt(300)
            assertNoOverlap()
            assert.is_true(row.name:GetWidth() < row.name:GetStringWidth())
        end)

        it("re-fits when the row is resized while hovered", function()
            hoverAt(460)
            row:SetWidth(220)
            Fake.run(row, "OnSizeChanged")
            assert.is_false(row.groupLink:IsShown())
            assertNoOverlap()
        end)
    end)

    describe("the Starred tab", function()
        it("shows its count and an empty message", function()
            assert.equals("Starred 0", window().tabs.starred.label.text)
            Fake.run(window().tabs.starred, "OnClick")
            assert.equals("starred", ns.db.ui.tab)
            assert.matches("No starred players yet", window().empty.text, 1, true)
            assert.is_false(window().chipRow:IsShown())
        end)

        it("lists starred players, newest star first, with their notes", function()
            Fake.run(rowFor(1).star, "OnClick")
            typeNote("Note one")
            Fake.run(noteBox().saveButton, "OnClick")
            w.now = w.now + 10
            Fake.run(rowFor(3).star, "OnClick")
            Fake.run(noteBox().skipButton, "OnClick")
            assert.equals("Starred 2", window().tabs.starred.label.text)

            Fake.run(window().tabs.starred, "OnClick")
            local rows = playerRows()
            assert.equals(2, #rows)
            assert.equals("Player 3", rows[1].name.text)
            assert.equals("Player 1", rows[2].name.text)
            assert.equals("Note one", rows[2].line2.text)
            assert.matches("Grouped", rows[1].line2.text, 1, true)
        end)

        it("goes back to the Log with its filters", function()
            Fake.run(window().tabs.starred, "OnClick")
            Fake.run(window().tabs.log, "OnClick")
            assert.is_true(window().chipRow:IsShown())
            assert.equals(3, #playerRows())
        end)
    end)
end)
