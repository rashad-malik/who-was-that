-- Start-up and the recording state. Loaded last, so every module is ready.
local _, ns = ...

local Compat, DB, Recording, L = ns.Compat, ns.DB, ns.Recording, ns.L

local Main = {}
ns.Main = Main

local state = { newerData = false, inBattleground = false, restrictions = nil, secretSeen = false }
local paused, reason, detail = false, nil, nil

function Main.RefreshRecordingState()
    state.inBattleground = Compat.IsInBattleground()
    state.restrictions = Compat.GetRestrictions()
    paused, reason, detail = Recording.Evaluate(state)
end

function Main.GetRecordingState()
    return paused, reason, detail
end

function Main.IsRecording()
    return not paused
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
    state.newerData = status == "newer"
    if state.newerData then
        Compat.Print("|cfffbbf24" .. L.CHAT_PREFIX .. "|r " .. L.DATA_FROM_NEWER_VERSION)
    end
    Main.RefreshRecordingState()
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
