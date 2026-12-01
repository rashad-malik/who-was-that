-- Start-up and the recording state. Loaded last, so every module is ready.
local _, ns = ...

local Compat, DB, Recording, Store, Signals, L = ns.Compat, ns.DB, ns.Recording, ns.Store, ns.Signals, ns.L

local Main = {}
ns.Main = Main

-- Pruning waits until the login rush is over.
Main.PRUNE_DELAY = 5

local state = { newerData = false, inBattleground = false, restrictions = nil, secretSeen = false }
local paused, reason, detail = false, nil, nil

function Main.RefreshRecordingState()
    state.inBattleground = Compat.IsInBattleground()
    state.restrictions = Compat.GetRestrictions()
    local wasPaused, oldReason = paused, reason
    paused, reason, detail = Recording.Evaluate(state)
    if paused ~= wasPaused or reason ~= oldReason then
        Signals.Fire("RecordingChanged", paused, reason, detail)
    end
end

function Main.Prune()
    local db = ns.db
    if not db or state.newerData then return 0 end
    local removed = Store.Prune(db, Compat.Now(), db.settings.keepDays)
    if removed > 0 then Signals.Fire("DataChanged") end
    return removed
end

function Main.GetRecordingState()
    return paused, reason, detail
end

function Main.IsRecording()
    return not paused
end

-- Saved data from a newer version of the addon must stay exactly as it is.
function Main.CanEdit()
    return ns.db ~= nil and not state.newerData
end

-- Called when the game hid a name or GUID: pause until the next zone change.
function Main.NoteSecret()
    if state.secretSeen then return end
    state.secretSeen = true
    Main.RefreshRecordingState()
end

local function onZoneChange()
    state.secretSeen = false
    Main.RefreshRecordingState()
end

Compat.OnSavedDataReady(function(saved)
    local db, status = DB.Load(saved)
    ns.db = db
    ns.Session.Start(Compat.Now())
    state.newerData = status == "newer"
    if state.newerData then
        Compat.Print("|cfffbbf24" .. L.CHAT_PREFIX .. "|r " .. L.DATA_FROM_NEWER_VERSION)
    end
    Main.RefreshRecordingState()
    Compat.After(Main.PRUNE_DELAY, Main.Prune)
    Signals.Fire("Loaded")
    return db
end)

Compat.On("PLAYER_ENTERING_WORLD", onZoneChange)
Compat.On("ZONE_CHANGED_NEW_AREA", onZoneChange)
-- The game reports restrictions as inactive while this event is being handled, so look
-- again a moment later.
Compat.On("ADDON_RESTRICTION_STATE_CHANGED", function()
    Compat.After(0, Main.RefreshRecordingState)
end)

Compat.RegisterSlash(ns.Commands.Handle)
