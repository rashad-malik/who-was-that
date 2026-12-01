local Addon = require("helpers.addon")

describe("Store", function()
    local Store, db
    local NOW = 1764600000
    local DAY = 86400

    local function info(extra)
        local i = { name = "Brukzag Ironhide", class = "WARRIOR", race = "Orc", level = 20, guild = "Red Tide" }
        for k, v in pairs(extra or {}) do i[k] = v end
        return i
    end

    before_each(function()
        local ns = Addon.loadOnly("Core/DB.lua", "Core/Store.lua")
        Store = ns.Store
        db = ns.DB.Load(nil)
    end)

    describe("Record", function()
        it("saves a new player with their details as of now", function()
            local p = Store.Record(db, "Player-1-A", info(), { s = "g", z = "The Deadmines", i = 1 }, NOW)
            assert.same({
                n = "Brukzag Ironhide", c = "WARRIOR", r = "Orc", l = 20, g = "Red Tide", a = NOW, ls = NOW,
                s = { { t = NOW, s = "g", z = "The Deadmines", l = 20, g = "Red Tide", i = 1 } },
            }, p)
            assert.equals(p, db.players["Player-1-A"])
        end)

        it("won't save a new player without a name", function()
            local nameless = info()
            nameless.name = nil
            assert.is_nil(Store.Record(db, "Player-1-A", nameless, nil, NOW))
            assert.is_nil(db.players["Player-1-A"])
        end)

        it("ignores a missing GUID", function()
            assert.is_nil(Store.Record(db, nil, info(), nil, NOW))
            assert.is_nil(Store.Record(db, "", info(), nil, NOW))
        end)

        it("never replaces a known detail with an empty one", function()
            Store.Record(db, "Player-1-A", info(), nil, NOW)
            local p = Store.Record(db, "Player-1-A", {}, nil, NOW + 60)
            assert.equals("Brukzag Ironhide", p.n)
            assert.equals(20, p.l)
            assert.equals("Red Tide", p.g)
            assert.equals("WARRIOR", p.c)
            assert.equals(NOW, p.a)
            assert.equals(NOW + 60, p.ls)
        end)

        it("treats level 0 and an empty guild as unknown", function()
            Store.Record(db, "Player-1-A", info(), nil, NOW)
            local p = Store.Record(db, "Player-1-A", info({ level = 0, guild = "" }), nil, NOW + 60)
            assert.equals(20, p.l)
            assert.equals("Red Tide", p.g)
        end)

        it("updates details and their 'as of' time when they change", function()
            Store.Record(db, "Player-1-A", info(), nil, NOW)
            local p = Store.Record(db, "Player-1-A", info({ level = 21, guild = "Blue Moon" }), nil, NOW + 60)
            assert.equals(21, p.l)
            assert.equals("Blue Moon", p.g)
            assert.equals(NOW + 60, p.a)
        end)

        it("remembers up to three earlier names after a rename", function()
            Store.Record(db, "Player-1-A", info({ name = "One A" }), nil, NOW)
            for i, name in ipairs({ "Two B", "Three C", "Four D", "Five E" }) do
                Store.Record(db, "Player-1-A", info({ name = name }), nil, NOW + i)
            end
            local p = db.players["Player-1-A"]
            assert.equals("Five E", p.n)
            assert.same({ "Four D", "Three C", "Two B" }, p.o)
        end)
    end)

    describe("sightings", function()
        local function sight(source, place, session, t)
            return Store.Record(db, "Player-1-A", info(), { s = source, z = place, i = session }, t)
        end

        it("adds no new sighting for the same place and session", function()
            sight("g", "The Deadmines", 1, NOW)
            local p = sight("g", "The Deadmines", 1, NOW + 300)
            assert.equals(1, #p.s)
            assert.equals(NOW, p.s[1].t)
        end)

        it("adds a sighting when the group moves somewhere else", function()
            sight("g", "The Deadmines", 1, NOW)
            local p = sight("g", "Wailing Caverns", 1, NOW + 300)
            assert.equals(2, #p.s)
            assert.equals("Wailing Caverns", p.s[1].z)
        end)

        it("adds a sighting for a new group session in the same place", function()
            sight("g", "The Deadmines", 1, NOW)
            local p = sight("g", "The Deadmines", 2, NOW + 300)
            assert.equals(2, #p.s)
            assert.equals(2, p.s[1].i)
        end)

        it("turns the sighting into a raid when the party converts", function()
            sight("g", "The Deadmines", 1, NOW)
            local p = sight("r", "The Deadmines", 1, NOW + 60)
            assert.equals(1, #p.s)
            assert.equals("r", p.s[1].s)
        end)

        it("fills in level and guild on the current sighting", function()
            local partial = info()
            partial.level, partial.guild = nil, nil
            Store.Record(db, "Player-1-A", partial, { s = "g", z = "X", i = 1 }, NOW)
            local p = Store.Record(db, "Player-1-A", info({ level = 22 }), { s = "g", z = "X", i = 1 }, NOW + 5)
            assert.equals(22, p.s[1].l)
            assert.equals("Red Tide", p.s[1].g)
        end)

        it("keeps only the five most recent", function()
            for i = 1, 7 do sight("g", "Place " .. i, 1, NOW + i) end
            local p = db.players["Player-1-A"]
            assert.equals(5, #p.s)
            assert.equals("Place 7", p.s[1].z)
            assert.equals("Place 3", p.s[5].z)
        end)

        it("counts a repeat target in the same place within 30 minutes as one sighting", function()
            sight("t", "Goldshire", nil, NOW)
            assert.equals(1, #sight("t", "Goldshire", nil, NOW + 29 * 60).s)
            assert.equals(2, #sight("t", "Goldshire", nil, NOW + 61 * 60).s)
        end)

        it("keeps target and group sightings apart", function()
            sight("g", "Goldshire", 1, NOW)
            assert.equals(2, #sight("t", "Goldshire", nil, NOW + 10).s)
        end)
    end)

    describe("group sessions", function()
        it("starts numbered sessions", function()
            assert.equals(1, Store.SessionForGroup(db, NOW))
            Store.EndSession(db)
            assert.equals(2, Store.SessionForGroup(db, NOW + 10))
        end)

        it("carries on a recent session after a reload", function()
            local id = Store.SessionForGroup(db, NOW)
            Store.TouchSession(db, NOW + 100)
            assert.equals(id, Store.SessionForGroup(db, NOW + 100 + Store.SESSION_RESUME))
        end)

        it("starts a new session when the saved one is stale", function()
            local id = Store.SessionForGroup(db, NOW)
            assert.are_not.equal(id, Store.SessionForGroup(db, NOW + Store.SESSION_RESUME + 1))
        end)
    end)

    describe("stars and notes", function()
        before_each(function()
            Store.Record(db, "Player-1-A", info(), nil, NOW)
        end)

        it("stars a player and remembers when", function()
            local p = Store.Star(db, "Player-1-A", NOW + 5)
            assert.is_true(p.st)
            assert.equals(NOW + 5, p.sa)
            assert.is_nil(Store.Star(db, "Player-unknown", NOW))
        end)

        it("only lets starred players get a new note", function()
            assert.is_false(Store.SetNote(db, "Player-1-A", "rude in chat"))
            Store.Star(db, "Player-1-A", NOW)
            assert.is_true(Store.SetNote(db, "Player-1-A", "rude in chat"))
            assert.equals("rude in chat", db.players["Player-1-A"].nt)
        end)

        it("keeps notes to one tidy line", function()
            Store.Star(db, "Player-1-A", NOW)
            Store.SetNote(db, "Player-1-A", "  ninja looted\n\nthe   boots  ")
            assert.equals("ninja looted the boots", db.players["Player-1-A"].nt)
        end)

        it("removes the note when saved empty", function()
            Store.Star(db, "Player-1-A", NOW)
            Store.SetNote(db, "Player-1-A", "x")
            Store.SetNote(db, "Player-1-A", "   ")
            assert.is_nil(db.players["Player-1-A"].nt)
        end)

        it("caps notes at 250 characters, counting accented letters as one", function()
            Store.Star(db, "Player-1-A", NOW)
            Store.SetNote(db, "Player-1-A", string.rep("é", 300))
            local note = db.players["Player-1-A"].nt
            assert.equals(250, Store.Utf8Len(note))
            assert.equals(500, #note)
        end)

        it("unstars and drops the note, or keeps it if asked", function()
            Store.Star(db, "Player-1-A", NOW)
            Store.SetNote(db, "Player-1-A", "kept")
            Store.Unstar(db, "Player-1-A", true)
            local p = db.players["Player-1-A"]
            assert.is_nil(p.st)
            assert.is_nil(p.sa)
            assert.equals("kept", p.nt)
            assert.is_true(Store.CanEditNote(p))
            Store.Star(db, "Player-1-A", NOW)
            Store.Unstar(db, "Player-1-A", false)
            assert.is_nil(p.nt)
            assert.is_false(Store.CanEditNote(p))
        end)

        it("counts and truncates UTF-8 by character", function()
            assert.equals(3, Store.Utf8Len("aéb"))
            assert.equals("aé", Store.Utf8Truncate("aéb", 2))
            assert.equals("abc", Store.Utf8Truncate("abc", 5))
        end)
    end)

    describe("Prune", function()
        local function add(guid, lastSeen, starred)
            db.players[guid] = { n = guid, ls = lastSeen, st = starred or nil }
        end

        it("removes players not seen within the kept days", function()
            add("old", NOW - 31 * DAY)
            add("recent", NOW - 29 * DAY)
            assert.equals(1, Store.Prune(db, NOW, 30))
            assert.is_nil(db.players.old)
            assert.is_table(db.players.recent)
        end)

        it("keeps everyone when set to forever", function()
            add("ancient", NOW - 5000 * DAY)
            assert.equals(0, Store.Prune(db, NOW, 0))
            assert.is_table(db.players.ancient)
        end)

        it("never removes starred players", function()
            add("starred", NOW - 400 * DAY, true)
            Store.Prune(db, NOW, 7)
            assert.is_table(db.players.starred)
        end)

        it("removes unstarred players who kept a note, like anyone else", function()
            db.players.noted = { n = "noted", ls = NOW - 40 * DAY, nt = "kept note" }
            Store.Prune(db, NOW, 30)
            assert.is_nil(db.players.noted)
        end)

        it("removes the oldest players over the cap, ignoring starred ones", function()
            for i = 1, 6 do add("p" .. i, NOW - i) end
            add("s1", NOW - 100, true)
            add("s2", NOW - 200, true)
            assert.equals(2, Store.Prune(db, NOW, 0, 4))
            assert.is_nil(db.players.p6)
            assert.is_nil(db.players.p5)
            assert.is_table(db.players.p4)
            assert.is_table(db.players.s1)
            assert.is_table(db.players.s2)
        end)
    end)
end)
