-- Recording the players I group with.
--
-- A scan reads every party or raid member and records them with the current group session
-- and my current place. Scans are throttled: roster events can arrive in bursts.
local _, ns = ...

local Compat, Store, Signals = ns.Compat, ns.Store, ns.Signals

local Capture = {}
ns.Capture = Capture

Capture.THROTTLE = 0.5

local sessionId      -- the current group session, once we're grouped
local queued = false
local rosterChanged = false

-- reason: "roster" when the group itself may have changed. Only a roster change ends a
-- session: right after login the game can briefly report no group before the roster loads.
function Capture.ScanGroup(reason)
    local db = ns.db
    if not db then return end
    local units, inRaid = Compat.GetGroupUnits()
    if not units then
        if reason == "roster" and (sessionId or db.session) then
            Store.EndSession(db)
            sessionId = nil
        end
        return
    end
    if not ns.Main.IsRecording() then return end

    local now = Compat.Now()
    sessionId = sessionId or Store.SessionForGroup(db, now)
    Store.TouchSession(db, now)
    local sighting = { s = inRaid and Store.RAID or Store.GROUP, z = Compat.GetPlace(), i = sessionId }
    local changed = false
    for _, unit in ipairs(units) do
        local info, secret = Compat.GetUnitInfo(unit)
        if secret then
            ns.Main.NoteSecret()
            if not ns.Main.InBattleground() then break end
        elseif info and Store.Record(db, info.guid, info, sighting, now) then
            changed = true
        end
    end
    if changed then Signals.Fire("DataChanged") end
end

function Capture.QueueScan(reason)
    if reason == "roster" then rosterChanged = true end
    if queued then return end
    queued = true
    Compat.After(Capture.THROTTLE, function()
        queued = false
        local why = rosterChanged and "roster" or reason
        rosterChanged = false
        Capture.ScanGroup(why)
    end)
end

function Capture.GetSessionId()
    return sessionId
end

---------------------------------------------------------------- targets and whispers
-- These go on the This session list (memory only), and into the saved log as well when
-- the matching setting is on.

local function recordMet(info, source, alsoLog)
    local now = Compat.Now()
    local sighting = { s = source, z = Compat.GetPlace() }
    ns.Session.Record(info.guid, info, sighting, now)
    if alsoLog then Store.Record(ns.db, info.guid, info, sighting, now) end
    Signals.Fire("DataChanged")
end

-- Not in a battleground: teammates already come in with the group, and other players
-- there aren't wanted.
function Capture.Target()
    local db = ns.db
    if not db or not ns.Main.IsRecording() or ns.Main.InBattleground() then return end
    local info, secret = Compat.GetUnitInfo("target")
    if secret then
        ns.Main.NoteSecret()
        return
    end
    if info then recordMet(info, Store.TARGET, db.settings.logTargets) end
end

-- A hidden whisper sender is skipped on its own: the game's "Chat" limit can hide
-- senders without hiding anyone else, so it doesn't pause recording.
function Capture.Whisper(chatName, guid)
    local db = ns.db
    if not db or not ns.Main.IsRecording() then return end
    local info = Compat.GetPlayerByGUID(chatName, guid)
    if not info or info.guid == Compat.GetUnitGUID("player") then return end
    recordMet(info, Store.WHISPER, db.settings.logWhispers)
end

Compat.On("PLAYER_TARGET_CHANGED", Capture.Target)
-- Arguments: text, playerName, languageName, channelName, playerName2, specialFlags,
-- zoneChannelID, channelIndex, channelBaseName, languageID, lineID, guid, ...
-- Battle.net whispers arrive as a different event, so they never get here.
Compat.On("CHAT_MSG_WHISPER", function(_, playerName, _, _, _, _, _, _, _, _, _, guid)
    Capture.Whisper(playerName, guid)
end)

Compat.On("GROUP_ROSTER_UPDATE", function() Capture.QueueScan("roster") end)
Compat.On("PLAYER_ENTERING_WORLD", function() Capture.QueueScan("zone") end)
Compat.On("ZONE_CHANGED_NEW_AREA", function() Capture.QueueScan("zone") end)
-- Details like level and guild arrive later for players who were out of range.
local function onUnitUpdate(unit)
    if Compat.IsGroupUnit(unit) then Capture.QueueScan("details") end
end
Compat.On("UNIT_NAME_UPDATE", onUnitUpdate)
Compat.On("UNIT_LEVEL", onUnitUpdate)
Signals.On("RecordingChanged", function(paused)
    if not paused then Capture.QueueScan("resume") end
end)
