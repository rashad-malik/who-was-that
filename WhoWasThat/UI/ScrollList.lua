-- A virtual list: only the rows on screen exist as frames, however long the list is.
-- Uses Blizzard's ScrollBox when the client has it (Forever does), otherwise a small
-- recycled-row list of our own with the same interface:
--   list = ScrollList.Create(parent, extentOf, initRow)
--   list.box, list.bar      frames to anchor
--   list:SetData(items)
local _, ns = ...

local Compat, Theme = ns.Compat, ns.Theme

local ScrollList = {}
ns.ScrollList = ScrollList

ScrollList.WHEEL_STEP = 60

function ScrollList.Create(parent, extentOf, initRow)
    local list = Compat.CreateScrollBoxList(parent, extentOf, initRow)
    if list then
        list.kind = "scrollbox"
        return list
    end
    return ScrollList.CreateFallback(parent, extentOf, initRow)
end

-- Index of the first item whose bottom edge is below y (binary search on offsets).
local function firstVisible(offsets, extents, y)
    local lo, hi = 1, #offsets
    while lo < hi do
        local mid = math.floor((lo + hi) / 2)
        if offsets[mid] + extents[mid] <= y then lo = mid + 1 else hi = mid end
    end
    return lo
end
ScrollList.FirstVisible = firstVisible

function ScrollList.CreateFallback(parent, extentOf, initRow)
    local box = Compat.CreateFrame("Frame", nil, parent)
    box:SetClipsChildren(true)
    box:EnableMouseWheel(true)

    local bar = Compat.CreateFrame("Slider", nil, parent)
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(8)
    local thumb = bar:CreateTexture(nil, "OVERLAY")
    thumb:SetColorTexture(1, 1, 1, 0.22)
    thumb:SetSize(6, 40)
    bar:SetThumbTexture(thumb)
    bar:SetValueStep(1)

    local list = { kind = "fallback", box = box, bar = bar, rows = {}, items = {}, offsets = {}, extents = {}, scroll = 0 }

    local function layout()
        local height = box:GetHeight() or 0
        local items, offsets, extents = list.items, list.offsets, list.extents
        local used = 0
        if #items > 0 then
            local i = firstVisible(offsets, extents, list.scroll)
            while items[i] and offsets[i] < list.scroll + height do
                used = used + 1
                local row = list.rows[used]
                if not row then
                    row = Compat.CreateFrame("Button", nil, box)
                    list.rows[used] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", box, "TOPLEFT", 0, list.scroll - offsets[i])
                row:SetPoint("RIGHT", box, "RIGHT")
                row:SetHeight(extents[i])
                initRow(row, items[i])
                row:Show()
                i = i + 1
            end
        end
        for k = used + 1, #list.rows do list.rows[k]:Hide() end
    end

    local function maxScroll()
        return math.max(0, list.total - (box:GetHeight() or 0))
    end

    local function setScroll(value)
        list.scroll = math.max(0, math.min(value, maxScroll()))
        bar:SetValue(list.scroll)
        layout()
    end

    function list.SetData(_, items)
        list.items = items
        local y = 0
        for i, item in ipairs(items) do
            list.offsets[i] = y
            list.extents[i] = extentOf(item)
            y = y + list.extents[i]
        end
        for i = #items + 1, #list.offsets do
            list.offsets[i], list.extents[i] = nil, nil
        end
        list.total = y
        bar:SetMinMaxValues(0, maxScroll())
        if maxScroll() > 0 then bar:Show() else bar:Hide() end
        setScroll(list.scroll)
    end

    function list.Redraw()
        layout()
    end

    box:SetScript("OnMouseWheel", function(_, delta) setScroll(list.scroll - delta * ScrollList.WHEEL_STEP) end)
    bar:SetScript("OnValueChanged", function(_, value)
        if math.abs(value - list.scroll) >= 1 then
            list.scroll = value
            layout()
        end
    end)
    box:SetScript("OnSizeChanged", function() list:SetData(list.items) end)

    list.total = 0
    Theme.Fill(bar, { 1, 1, 1, 0.04 })
    return list
end
