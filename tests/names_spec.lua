local Addon = require("helpers.addon")

describe("Names", function()
    local Names

    before_each(function()
        Names = Addon.loadOnly("Core/Names.lua").Names
    end)

    describe("Join", function()
        it("joins the first name and the surname with a space", function()
            assert.equals("Sifinja Gadeema", Names.Join("Sifinja", "Gadeema"))
        end)

        it("keeps a first name alone when there is no surname", function()
            assert.equals("Sifinja", Names.Join("Sifinja", nil))
            assert.equals("Sifinja", Names.Join("Sifinja", ""))
        end)

        it("doesn't add the surname twice when the first value already has both", function()
            assert.equals("Sifinja Gadeema", Names.Join("Sifinja-Gadeema", "Gadeema"))
        end)

        it("splits on a learned separator", function()
            assert.equals("Sifinja Gadeema", Names.Join("Sifinja\226\128\162Gadeema", nil, { "\226\128\162" }))
        end)

        it("returns nil for nothing", function()
            assert.is_nil(Names.Join(nil, "Gadeema"))
            assert.is_nil(Names.Join("", nil))
            assert.is_nil(Names.Join("   ", nil))
        end)
    end)

    describe("FromChat", function()
        it("turns First-Last into First Last", function()
            assert.equals("Sifinja Gadeema", Names.FromChat("Sifinja-Gadeema"))
        end)

        it("keeps accented letters", function()
            assert.equals("Zoë Ångström", Names.FromChat("Zoë-Ångström"))
        end)

        it("strips control characters and extra spaces", function()
            assert.equals("Sifinja Gadeema", Names.FromChat("  Sifinja\1  Gadeema \n"))
        end)
    end)

    describe("LearnSeparator", function()
        it("finds the bytes that differ between a name and its link form", function()
            assert.equals("-", Names.LearnSeparator("Sifinja-Gadeema", "Sifinja:Gadeema"))
            assert.equals("\194\160", Names.LearnSeparator("Ab\194\160Cd", "Ab:Cd"))
        end)

        it("returns nil when nothing changed", function()
            assert.is_nil(Names.LearnSeparator("Sifinja", "Sifinja"))
        end)
    end)

    it("AddSeparator ignores duplicates and empty values", function()
        local list = {}
        assert.is_true(Names.AddSeparator(list, "-"))
        assert.is_false(Names.AddSeparator(list, "-"))
        assert.is_false(Names.AddSeparator(list, ""))
        assert.is_false(Names.AddSeparator(list, nil))
        assert.same({ "-" }, list)
    end)

    it("Best picks the name with the most words, then the longest", function()
        assert.equals("Sifinja Gadeema", Names.Best({ "Sifinja", "Sifinja Gadeema", "Sif" }))
        assert.is_nil(Names.Best({}))
    end)
end)
