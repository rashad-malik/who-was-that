-- Loads the addon's files the way the game does: in TOC order, each with (name, ns).
local Addon = {}

Addon.DIR = "WhoWasThat/"
Addon.TOC = Addon.DIR .. "WhoWasThat_Camelot.toc"

function Addon.tocLines()
    local lines = {}
    for line in io.lines(Addon.TOC) do
        lines[#lines + 1] = (line:gsub("\r$", ""))
    end
    return lines
end

-- The files the TOC loads, with forward slashes.
function Addon.files()
    local files = {}
    for _, line in ipairs(Addon.tocLines()) do
        if line:match("%S") and not line:match("^%s*#") then
            files[#files + 1] = (line:gsub("\\", "/"):gsub("%s+$", ""))
        end
    end
    return files
end

local function loadInto(ns, file)
    local chunk = assert(loadfile(Addon.DIR .. file))
    chunk("WhoWasThat", ns)
end

-- Load every file. Needs the fake game installed first.
function Addon.load()
    local ns = {}
    for _, file in ipairs(Addon.files()) do loadInto(ns, file) end
    return ns
end

-- Load just the named files (pure modules that don't need the game), in TOC order.
function Addon.loadOnly(...)
    local wanted = {}
    for _, f in ipairs({ ... }) do wanted[f] = true end
    local ns = {}
    for _, file in ipairs(Addon.files()) do
        if wanted[file] then loadInto(ns, file) end
    end
    return ns
end

return Addon
