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

local function notYet()
    ns.Compat.Print("|cff7cc4ff" .. ns.L.CHAT_PREFIX .. "|r " .. ns.L.NOT_YET)
end

Commands.HANDLERS = {
    [""] = notYet,       -- the main window arrives in stage 2
    card = notYet,       -- the target card arrives in stage 6
    check = function() ns.Diagnostics.Run() end,
    help = printHelp,
}

function Commands.Handle(msg)
    local word = (type(msg) == "string" and msg or ""):lower():match("^%s*(%S*)") or ""
    local handler = Commands.HANDLERS[word] or printHelp
    handler()
end
