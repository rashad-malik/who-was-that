-- The /wwt slash command.
local _, ns = ...

local Commands = {}
ns.Commands = Commands

local function printHelp()
    local L, Compat = ns.L, ns.Compat
    Compat.Print("|cff7cc4ff" .. L.CHAT_PREFIX .. "|r " .. L.HELP_HEADER)
    Compat.Print("  " .. L.HELP_TOGGLE)
    Compat.Print("  " .. L.HELP_CARD)
    Compat.Print("  " .. L.HELP_CHECK)
    Compat.Print("  " .. L.HELP_HELP)
end

Commands.HANDLERS = {
    [""] = function() ns.Window.Toggle() end,
    card = function() ns.Card.Toggle() end,
    check = function() ns.Diagnostics.Run() end,
    help = printHelp,
}

function Commands.Handle(msg)
    local word = (type(msg) == "string" and msg or ""):lower():match("^%s*(%S*)") or ""
    local handler = Commands.HANDLERS[word] or printHelp
    handler()
end
