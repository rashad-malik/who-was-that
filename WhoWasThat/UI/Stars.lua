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

local function db() return ns.db end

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

function Stars.Toggle(guid)
    local saved = db() and db().players[guid]
    if saved and saved.st then
        Stars.Unstar(guid)
    elseif saved or ns.Session.Get(guid) then
        Stars.Star(guid)
    end
end
