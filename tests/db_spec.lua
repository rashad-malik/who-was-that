local Addon = require("helpers.addon")

describe("DB", function()
    local DB

    before_each(function()
        DB = Addon.loadOnly("Core/DB.lua").DB
    end)

    it("creates fresh data on first run", function()
        local db, status = DB.Load(nil)
        assert.is_nil(status)
        assert.equals(DB.VERSION, db.version)
        assert.same({}, db.players)
        assert.equals(1, db.nextSession)
        assert.same(DB.DEFAULT_SETTINGS, db.settings)
        assert.same({}, db.ui)
    end)

    it("replaces saved data that isn't a table", function()
        local db = DB.Load("garbage")
        assert.equals(DB.VERSION, db.version)
    end)

    it("migrates unversioned data without losing players or settings", function()
        local saved = {
            players = { ["Player-1-AAAA"] = { n = "Sifinja Gadeema", ls = 5 } },
            settings = { keepDays = 7 },
        }
        local db = DB.Load(saved)
        assert.equals(saved, db)
        assert.equals(DB.VERSION, db.version)
        assert.equals("Sifinja Gadeema", db.players["Player-1-AAAA"].n)
        assert.equals(7, db.settings.keepDays)
        assert.is_false(db.settings.logTargets)
    end)

    it("fixes settings of the wrong type", function()
        local db = DB.Load({ version = 1, settings = { keepDays = "30", minimap = "yes" } })
        assert.equals(30, db.settings.keepDays)
        assert.is_true(db.settings.minimap)
    end)

    it("leaves data from a newer version untouched", function()
        local saved = { version = DB.VERSION + 1, players = "something new", extra = true }
        local db, status = DB.Load(saved)
        assert.equals("newer", status)
        assert.same({ version = DB.VERSION + 1, players = "something new", extra = true }, db)
    end)

    describe("Stats", function()
        it("counts players, starred players and the oldest", function()
            local db = DB.Load({
                players = {
                    a = { n = "A", ls = 300 },
                    b = { n = "B", ls = 100, st = true },
                    c = { n = "C", ls = 200 },
                },
            })
            local stats = DB.Stats(db)
            assert.equals(3, stats.players)
            assert.equals(1, stats.starred)
            assert.equals(100, stats.oldest)
            assert.is_true(stats.bytes > 0)
        end)

        it("copes with no data", function()
            local stats = DB.Stats({})
            assert.equals(0, stats.players)
            assert.is_nil(stats.oldest)
        end)
    end)
end)
