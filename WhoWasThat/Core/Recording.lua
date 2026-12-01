-- Whether the addon is recording right now, and if not, why. Pure Lua.
local _, ns = ...

local Recording = {}
ns.Recording = Recording

-- The game's restriction types on Forever 1.60.1 (seen with /wwt check, 2026-12-01) are
-- ChallengeMode, Chat, Combat, Encounter, Map and PvPMatch. Only these two are about who
-- players are, so only they pause recording. The others cover combat data or chat; if one
-- ever hides a name or GUID, the secret-value check still catches it.
--
-- Battlegrounds turn both on, but teammates' names and GUIDs stayed visible there (tested
-- 2026-12-01), so they don't pause recording in a battleground. Anyone the game does hide
-- there is skipped on their own (see Capture).
Recording.PAUSING_RESTRICTIONS = { PvPMatch = true, Map = true }

-- state = {
--   newerData = bool,        -- saved data from a newer addon version
--   inBattleground = bool,
--   restrictions = { { name =, active = } } or nil,
--   secretSeen = bool,       -- a name or GUID came back hidden since the last zone change
-- }
-- Returns paused (bool), reason ("newer" | "restricted" | "secret"), detail.
function Recording.Evaluate(state)
    if state.newerData then return true, "newer" end
    for _, r in ipairs(state.restrictions or {}) do
        if r.active and Recording.PAUSING_RESTRICTIONS[r.name] and not state.inBattleground then
            return true, "restricted", r.name
        end
    end
    if state.secretSeen then return true, "secret" end
    return false
end

-- The sentence to show for a paused reason.
function Recording.Describe(L, paused, reason, detail)
    if not paused then return L.RECORDING_ACTIVE end
    if reason == "newer" then return L.PAUSED_NEWER_DATA end
    if reason == "restricted" then return L.PAUSED_RESTRICTED:format(tostring(detail)) end
    return L.PAUSED_SECRET
end
