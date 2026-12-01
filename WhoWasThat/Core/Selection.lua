-- Which players are ticked in a list, by GUID. Pure Lua.
local _, ns = ...

local Selection = {}
ns.Selection = Selection
Selection.__index = Selection

function Selection.New()
    return setmetatable({ set = {}, count = 0, anchor = nil }, Selection)
end

function Selection:Has(guid)
    return self.set[guid] == true
end

function Selection:Set(guid, selected)
    selected = selected and true or nil
    if self.set[guid] == selected then return end
    self.set[guid] = selected
    self.count = self.count + (selected and 1 or -1)
end

function Selection:Clear()
    self.set, self.count, self.anchor = {}, 0, nil
end

function Selection:Count()
    return self.count
end

-- Selected GUIDs, in no particular order.
function Selection:List()
    local list = {}
    for guid in pairs(self.set) do list[#list + 1] = guid end
    return list
end

-- A click on a row. view is the ordered list of GUIDs currently shown.
-- Plain click toggles the row; Shift+click selects every row from the last clicked one
-- to this one. Either way this row becomes the new starting point.
function Selection:Click(guid, view, shift)
    if shift and self.anchor then
        local from, to
        for i, g in ipairs(view) do
            if g == self.anchor then from = i end
            if g == guid then to = i end
        end
        if from and to then
            if from > to then from, to = to, from end
            for i = from, to do self:Set(view[i], true) end
            self.anchor = guid
            return
        end
    end
    self:Set(guid, not self:Has(guid))
    self.anchor = guid
end

function Selection:SelectAll(view)
    for _, guid in ipairs(view) do self:Set(guid, true) end
end

function Selection:AllSelected(view)
    if #view == 0 then return false end
    for _, guid in ipairs(view) do
        if not self.set[guid] then return false end
    end
    return true
end

-- The group session of a player's most recent group sighting, if any.
function Selection.LatestSession(p)
    for _, s in ipairs(p.s or {}) do
        if (s.s == "g" or s.s == "r") and s.i then return s.i end
    end
    return nil
end

-- Tick everyone seen in the given group session. Returns how many that was.
function Selection:SelectSession(players, session)
    local n = 0
    if not session then return n end
    for guid, p in pairs(players) do
        for _, s in ipairs(p.s or {}) do
            if s.i == session and (s.s == "g" or s.s == "r") then
                self:Set(guid, true)
                n = n + 1
                break
            end
        end
    end
    return n
end
