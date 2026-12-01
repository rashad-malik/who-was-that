-- A tiny publish/subscribe bus between the core and the UI, so neither has to know
-- about the other. Signals in use:
--   "DataChanged"       saved players changed
--   "RecordingChanged"  recording paused or resumed
--   "Loaded"            saved data is ready (once, at login or /reload)
local _, ns = ...

local Signals = {}
ns.Signals = Signals

local listeners = {}

function Signals.On(name, fn)
    listeners[name] = listeners[name] or {}
    local list = listeners[name]
    list[#list + 1] = fn
end

function Signals.Fire(name, ...)
    local list = listeners[name]
    if not list then return end
    for i = 1, #list do list[i](...) end
end
