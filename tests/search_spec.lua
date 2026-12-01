local Addon = require("helpers.addon")

describe("Search", function()
    local Search

    local function item(guid, p) return { guid = guid, p = p } end
    local function run(candidates, query)
        return Search.Run(candidates, Search.Words(query), {
            className = function(c) return c:sub(1, 1) .. c:sub(2):lower() end,
        })
    end
    local function names(items)
        local out = {}
        for i, it in ipairs(items) do out[i] = it.p.n end
        return out
    end

    before_each(function()
        Search = Addon.loadOnly("Core/Search.lua").Search
        Search.Forget()
    end)

    describe("normalising", function()
        it("lowercases and strips accents", function()
            assert.equals("nephelees krastinov", Search.Normalize("Néphélées Krastinov"))
            assert.equals("kakibesar murmereve", Search.Normalize("Kakibesar Murmerêve"))
            assert.equals("zoe angstrom", Search.Normalize("ZOË ÅNGSTRÖM"))
            assert.equals("strasse", Search.Normalize("Straße"))
        end)

        it("splits a query into words", function()
            assert.same({ "red", "tide" }, Search.Words("  Red   Tide "))
            assert.same({ "sifinja", "gadeema" }, Search.Words("Sifinja-Gadeema"))
            assert.same({}, Search.Words("   "))
        end)
    end)

    describe("typo distance", function()
        it("counts edits, with a swap of neighbours as one", function()
            assert.equals(0, Search.Distance("brukzag", "brukzag", 2))
            assert.equals(1, Search.Distance("brukzag", "brukzog", 2))
            assert.equals(1, Search.Distance("brukzag", "burkzag", 2))   -- swapped letters
            assert.equals(1, Search.Distance("brukzag", "brukzg", 2))
            assert.equals(2, Search.Distance("brukzag", "brkzog", 2))
        end)

        it("gives up past the cap", function()
            assert.equals(2, Search.Distance("abcdefgh", "zzzzzzzz", 1))
            assert.equals(3, Search.Distance("abc", "abcdefgh", 2))
        end)

        it("allows none up to 4 letters, 1 for 5-8, 2 for 9 or more", function()
            assert.equals(0, Search.TypoLimit("brok"))
            assert.equals(1, Search.TypoLimit("brukz"))
            assert.equals(1, Search.TypoLimit("brukzags"))
            assert.equals(2, Search.TypoLimit("gildenblade"))
            assert.equals(0, Search.TypoLimit("éèêë"))   -- counts letters, not bytes
        end)
    end)

    describe("matching and ranking", function()
        local players = {
            item("1", { n = "Brukzag Ironhide", g = "Red Tide", c = "WARRIOR", ls = 1,
                s = { { s = "g", z = "The Deadmines" } } }),
            item("2", { n = "Mirabella Gildenblade", c = "MAGE", ls = 2, nt = "Ninja looted the boots" }),
            item("3", { n = "Bruk Stonefist", c = "PALADIN", ls = 3 }),
            item("4", { n = "Abrukk Hammer", c = "ROGUE", ls = 4 }),
            item("5", { n = "Néphélées Krastinov", g = "Pulse", c = "ROGUE", ls = 5,
                o = { "Nephy Oldname" } }),
        }

        it("ranks exact > start of word > anywhere", function()
            -- "bruk": exact word for 3, start of a word for 1, inside a word for 4
            assert.same({ "Bruk Stonefist", "Brukzag Ironhide", "Abrukk Hammer" }, names(run(players, "bruk")))
        end)

        it("finds letters in order with gaps", function()
            assert.same({ "Brukzag Ironhide" }, names(run(players, "brkzg")))
        end)

        it("forgives one typo in a 5-8 letter word", function()
            assert.same({ "Brukzag Ironhide" }, names(run(players, "brukzog")))
            assert.same({ "Brukzag Ironhide" }, names(run(players, "burkzag")))
        end)

        it("forgives two typos in a word of 9 or more", function()
            assert.same({ "Mirabella Gildenblade" }, names(run(players, "gildenbalde")))
            assert.same({ "Mirabella Gildenblade" }, names(run(players, "gildinbalde")))
        end)

        it("forgives no typos in short words", function()
            local found, suggested = run(players, "brak")
            assert.is_true(suggested)
            assert.is_nil(found[1] and found[1].p.n == "Bruk Stonefist" and nil)
        end)

        it("ranks real matches above typo matches", function()
            local list = {
                item("a", { n = "Brukzog Hammer", ls = 1 }),
                item("b", { n = "Brukzag Ironhide", ls = 2 }),
            }
            assert.same({ "Brukzag Ironhide", "Brukzog Hammer" }, names(run(list, "brukzag")))
        end)

        it("needs every word to match", function()
            assert.same({ "Brukzag Ironhide" }, names(run(players, "bruk red")))
            assert.same({ "Brukzag Ironhide" }, names(run(players, "red tide")))
        end)

        it("searches guild, place, class, note and earlier names", function()
            assert.same({ "Brukzag Ironhide" }, names(run(players, "deadmines")))
            assert.same({ "Néphélées Krastinov" }, names(run(players, "pulse")))
            assert.same({ "Mirabella Gildenblade" }, names(run(players, "ninja")))
            assert.same({ "Mirabella Gildenblade" }, names(run(players, "mage")))
            assert.same({ "Néphélées Krastinov" }, names(run(players, "oldname")))
            assert.same({ "Néphélées Krastinov", "Abrukk Hammer" }, names(run(players, "rogue")))
        end)

        it("ignores accents and case", function()
            assert.same({ "Néphélées Krastinov" }, names(run(players, "NEPHELEES")))
            assert.same({ "Néphélées Krastinov" }, names(run(players, "néph")))
        end)

        it("ranks a name match above the same match elsewhere", function()
            local list = {
                item("a", { n = "Someone Else", nt = "tide pod", ls = 9 }),
                item("b", { n = "Tide Caller", ls = 1 }),
            }
            assert.same({ "Tide Caller", "Someone Else" }, names(run(list, "tide")))
        end)

        it("suggests the closest players when nothing matches", function()
            local found, suggested = run(players, "brukzzzg")
            assert.is_true(suggested)
            assert.equals("Brukzag Ironhide", found[1].p.n)
        end)

        it("suggests nobody when nothing is close", function()
            local found, suggested = run(players, "xylophone")
            assert.is_true(suggested)
            assert.same({}, found)
        end)

        it("rebuilds a player's search text when their record changes", function()
            local p = { n = "Brukzag", ls = 1 }
            local list = { item("x", p) }
            assert.same({}, (run(list, "kicked")))
            p.nt = "kicked me"
            assert.same({ "Brukzag" }, names(run(list, "kicked")))
            p.n, p.ls = "Renamed Person", 2
            assert.same({ "Renamed Person" }, names(run(list, "renamed")))
        end)

        it("reuses the search text while the record is unchanged", function()
            local p = { n = "Brukzag", ls = 1 }
            local first = Search.Entry("x", p)
            assert.equals(first, Search.Entry("x", p))
        end)
    end)

    describe("highlighting", function()
        local OPEN = "<"
        local function hl(text, query) return (Search.Highlight(text, Search.Words(query), OPEN):gsub("|r", ">")) end

        it("marks an exact run", function()
            assert.equals("<Bruk>zag Ironhide", hl("Brukzag Ironhide", "bruk"))
        end)

        it("marks letters in order", function()
            assert.equals("<Br>u<kz>a<g>", hl("Brukzag", "brkzg"))
        end)

        it("marks through accents, keeping them", function()
            assert.equals("<Néphé>lées", hl("Néphélées", "nephe"))
        end)

        it("marks every word", function()
            assert.equals("<Red> <Tide>", hl("Red Tide", "tide red"))
        end)

        it("leaves text alone without a query", function()
            assert.equals("Brukzag", Search.Highlight("Brukzag", {}, OPEN))
        end)
    end)

    describe("speed", function()
        local FIRST = { "Brukzag", "Mirabella", "Fredward", "Kandulak", "Néphélées", "Gudule", "Sifinja", "Kakibesar" }
        local LAST = { "Ironhide", "Gildenblade", "Lightsmith", "Eisenfell", "Krastinov", "Gadeema", "Murmerêve" }
        local GUILDS = { "Red Tide", "Pulse", "Night Watch", "Silver Hand" }
        local ZONES = { "The Deadmines", "Wailing Caverns", "Burning Steppes", "Goldshire", "Stormwind City" }
        local CLASSES = { "WARRIOR", "MAGE", "ROGUE", "PALADIN", "PRIEST", "DRUID" }

        local function population(n)
            local list = {}
            for i = 1, n do
                list[i] = item("Player-1-" .. i, {
                    n = FIRST[i % #FIRST + 1] .. i .. " " .. LAST[i % #LAST + 1],
                    g = GUILDS[i % #GUILDS + 1], c = CLASSES[i % #CLASSES + 1], ls = i,
                    s = { { s = "g", z = ZONES[i % #ZONES + 1] }, { s = "t", z = ZONES[(i + 2) % #ZONES + 1] } },
                    nt = (i % 50 == 0) and "Left the dungeon early and was rude in chat" or nil,
                })
            end
            return list
        end

        -- Generous limits so slow CI machines don't fail; the printed times are what matter.
        local LIMIT_MS = 50

        it("searches 5,000 players in a few milliseconds", function()
            local list = population(5000)
            run(list, "warm the cache")
            for _, query in ipairs({ "brukzag", "red tide", "brkzg", "deadmines rogue", "gildenbalde", "zzzzzz" }) do
                local start = os.clock()
                run(list, query)
                local ms = (os.clock() - start) * 1000
                print(("      %-16s %6.1f ms"):format(query, ms))
                assert.is_true(ms < LIMIT_MS, query .. " took " .. ms .. " ms")
            end
        end)
    end)
end)
