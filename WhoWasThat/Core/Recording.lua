-- Whether the addon is recording right now, and if not, why. Pure Lua.
local _, ns = ...

local Recording = {}
ns.Recording = Recording

-- Restrictions that don't hide who players are (they cover combat data), so they don't
-- pause recording. Secret names or GUIDs still pause it if they turn up.
Recording.HARMLESS_RESTRICTIONS = { Combat = true, Encounter = true }

-- state = {
--   newerData = bool,        -- saved data from a newer addon version
--   inBattleground = bool,
--   restrictions = { { name =, active = } } or nil,
--   secretSeen = bool,       -- a name or GUID came back hidden since the last zone change
-- }
-- Returns paused (bool), reason ("newer" | "battleground" | "restricted" | "secret"), detail.
function Recording.Evaluate(state)
    if state.newerData then return true, "newer" end
    if state.inBattleground then return true, "battleground" end
    for _, r in ipairs(state.restrictions or {}) do
        if r.active and not Recording.HARMLESS_RESTRICTIONS[r.name] then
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
    if reason == "battleground" then return L.PAUSED_BATTLEGROUND end
    if reason == "restricted" then return L.PAUSED_RESTRICTED:format(tostring(detail)) end
    return L.PAUSED_SECRET
end
