-- Starring and notes, the same way everywhere (rows, the session list, the target card):
--   star     -> starred at once, then the optional note box
--   unstar   -> straight away, or if they have a note, ask whether to keep it
local _, ns = ...

local Compat, Store, Signals, L = ns.Compat, ns.Store, ns.Signals, ns.L

local Stars = {}
ns.Stars = Stars

local function changed()
    Signals.Fire("DataChanged", true)
end

-- nil when the saved data mustn't be changed (it's from a newer version), which turns
-- every star and note action here into a no-op.
local function db()
    if ns.Main.CanEdit() then return ns.db end
    return nil
end

function Stars.EditNote(guid)
    local p = db() and db().players[guid]
    if not Store.CanEditNote(p) then return end
    ns.NoteBox.Show(p.n or L.UNKNOWN, p.nt, function(text)
        Store.SetNote(db(), guid, text)
        changed()
    end, p.nt ~= nil)
end

function Stars.Star(guid)
    local d = db()
    -- Someone only on the This session list is copied into the saved log first.
    local p = d and Store.Star(d, guid, Compat.Now(), ns.Session.Get(guid))
    if not p then return end
    changed()
    ns.NoteBox.Show(p.n or L.UNKNOWN, p.nt, function(text)
        Store.SetNote(d, guid, text)
        changed()
    end, false)
end

function Stars.Unstar(guid)
    local d = db()
    local p = d and d.players[guid]
    if not p then return end
    if not p.nt then
        Store.Unstar(d, guid, false)
        changed()
        return
    end
    local days = d.settings.keepDays
    local text = days > 0 and L.UNSTAR_TEXT:format(p.n or L.UNKNOWN, days) or L.UNSTAR_TEXT_FOREVER:format(p.n or L.UNKNOWN)
    ns.Confirm.Show(L.UNSTAR_TITLE, text, {
        { label = L.KEEP_NOTE, primary = true, onClick = function()
            Store.Unstar(d, guid, true)
            changed()
        end },
        { label = L.DELETE_NOTE, onClick = function()
            Store.Unstar(d, guid, false)
            changed()
        end },
        { label = L.CANCEL },
    })
end

function Stars.IsStarred(guid)
    local p = db() and db().players[guid]
    return p ~= nil and p.st == true
end

-- Star or unstar a player we may not have recorded yet (the target card, a right-click
-- menu, the key binding): put them on the This session list first so there's a record.
-- Does nothing while recording is paused.
local function ensureRecorded(info)
    if not info or not ns.Main.IsRecording() then return false end
    if not (db() and db().players[info.guid]) and not ns.Session.Get(info.guid) then
        ns.Session.Record(info.guid, info, nil, Compat.Now())
    end
    return true
end

function Stars.ToggleUnit(unit)
    local info = Compat.GetUnitInfo(unit)
    if ensureRecorded(info) then Stars.Toggle(info.guid) end
end

function Stars.ToggleGUID(guid, name, unit)
    local info = unit and Compat.GetUnitInfo(unit)
    if not info or info.guid ~= guid then info = Compat.GetPlayerByGUID(name, guid) end
    if not info and (db() and db().players[guid] or ns.Session.Get(guid)) then
        info = { guid = guid }
    end
    if ensureRecorded(info) then Stars.Toggle(guid) end
end

function Stars.Toggle(guid)
    local saved = db() and db().players[guid]
    if saved and saved.st then
        Stars.Unstar(guid)
    elseif saved or ns.Session.Get(guid) then
        Stars.Star(guid)
    end
end
