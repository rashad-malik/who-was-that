-- The main window. Built the first time it's shown.
local _, ns = ...

local Compat, Theme, Format, ListModel, Rows, ScrollList, Signals, L =
    ns.Compat, ns.Theme, ns.Format, ns.ListModel, ns.Rows, ns.ScrollList, ns.Signals, ns.L
local C = Theme.colors

local Window = {}
ns.Window = Window

Window.NAME = "WhoWasThatWindow"
Window.DEFAULT_WIDTH, Window.DEFAULT_HEIGHT = 460, 560
Window.MIN_WIDTH, Window.MIN_HEIGHT = 380, 320
Window.MAX_WIDTH, Window.MAX_HEIGHT = 900, 1100
Window.REFRESH_DELAY = 0.2

local frame
local refreshQueued, dirty = false, true

local FILTER_LABELS = {
    all = "FILTER_ALL", group = "FILTER_GROUP", target = "FILTER_TARGET",
    whisper = "FILTER_WHISPER", starred = "FILTER_STARRED",
}

local function ui()
    local db = ns.db
    return db and db.ui or {}
end

local function savePosition()
    local point, _, relPoint, x, y = frame:GetPoint()
    ui().window = {
        p = point, rp = relPoint, x = math.floor(x + 0.5), y = math.floor(y + 0.5),
        w = math.floor(frame:GetWidth() + 0.5), h = math.floor(frame:GetHeight() + 0.5),
    }
end

local function restorePosition()
    local pos = ui().window
    frame:ClearAllPoints()
    if type(pos) == "table" and pos.p then
        frame:SetPoint(pos.p, frame:GetParent(), pos.rp, pos.x, pos.y)
        frame:SetSize(
            math.max(Window.MIN_WIDTH, math.min(pos.w or Window.DEFAULT_WIDTH, Window.MAX_WIDTH)),
            math.max(Window.MIN_HEIGHT, math.min(pos.h or Window.DEFAULT_HEIGHT, Window.MAX_HEIGHT)))
    else
        frame:SetPoint("CENTER")
        frame:SetSize(Window.DEFAULT_WIDTH, Window.DEFAULT_HEIGHT)
    end
end

-- Day headings are worked out once per hour of time rather than once per player.
local function dayLabeller()
    local now, cache = Compat.Now(), {}
    return function(t)
        local bucket = t - t % 3600
        local label = cache[bucket]
        if not label then
            label = Format.DayLabel(L, Compat.FormatTime, Compat.MakeTime, bucket, now)
            cache[bucket] = label
        end
        return label
    end
end

local searchText, searchWords = "", {}
local highlight   -- defined with the search code below

local selection = ns.Selection.New()
Window.selection = selection
local view = {}        -- GUIDs in the order the list shows them

local function players()
    local db = ns.db
    return db and db.players or {}
end

-- Any player by GUID: saved, or only on the This session list. Used for copying and for
-- keeping ticks valid across tabs.
local lookup = setmetatable({}, {
    __index = function(_, guid) return players()[guid] or ns.Session.Get(guid) end,
})

Window.FOOTER_PAD = 14
Window.FOOTER_GAP = 10

-- Footer: "4 players · Select all" or "2 selected · Select all · Clear", and the copy button.
-- In a narrow window it drops "Select all" first, then shortens the copy button, so
-- nothing overlaps.
function Window.UpdateFooter()
    local f = frame
    local selected = selection:Count()
    local amount = Format.Thousands(selected)
    if selected > 0 then
        f.count:SetText(L.SELECTED:format(amount))
        f.copyButton:SetLabel(selected == 1 and L.COPY_ONE or L.COPY_MANY:format(amount))
        f.copyButton:Show()
    else
        f.count:SetText(L.PLAYERS_SHOWN:format(Format.Thousands(#view)))
        f.copyButton:Hide()
    end

    local gap = Window.FOOTER_GAP
    local function leftEnd(withSelectAll)
        local x = Window.FOOTER_PAD + f.count:GetStringWidth()
        if withSelectAll then x = x + gap + f.selectAll:GetWidth() end
        if selected > 0 then x = x + gap + f.clear:GetWidth() end
        return x
    end
    local function rightStart()
        local x = f:GetWidth() - 24 - f.saveButton:GetWidth()
        if selected > 0 then x = x - 8 - f.copyButton:GetWidth() end
        return x
    end
    local showSelectAll = #view > 0 and not selection:AllSelected(view)
    if showSelectAll and leftEnd(true) + gap > rightStart() then showSelectAll = false end
    if selected > 0 and leftEnd(false) + gap > rightStart() then
        f.copyButton:SetLabel(L.COPY_SHORT:format(amount))
    end

    f.selectAll:SetShown(showSelectAll)
    f.clear:SetShown(selected > 0)
    f.selectAll:ClearAllPoints()
    f.selectAll:SetPoint("LEFT", f.count, "RIGHT", 10, 0)
    f.clear:ClearAllPoints()
    f.clear:SetPoint("LEFT", f.selectAll:IsShown() and f.selectAll or f.count, "RIGHT", 10, 0)
end

local function selectionChanged()
    frame.list:Redraw()
    Window.UpdateFooter()
end

function Window.Refresh()
    refreshQueued = false
    if not frame or not frame:IsShown() then
        dirty = true
        return
    end
    dirty = false
    local all = players()
    local tab = Window.CurrentTab()
    local filter = ui().filter or "all"
    local items
    if tab == "starred" then
        items = ListModel.BuildStarred(all)
    elseif tab == "session" then
        items = ListModel.BuildSession(ns.Session.Players(), all)
    elseif #searchWords > 0 then
        items = ListModel.Collect(all, filter)
    else
        items = ListModel.Build(all, filter, dayLabeller())
    end
    if #searchWords > 0 then
        -- Best match first; no day headings. Nothing found: the closest, as suggestions.
        local suggested
        items, suggested = ns.Search.Run(items, searchWords, { className = Compat.ClassName })
        if suggested and #items > 0 then table.insert(items, 1, { header = L.DID_YOU_MEAN }) end
    end
    Rows.context.highlight = (#searchWords > 0) and highlight or nil
    view = {}
    for _, item in ipairs(items) do
        if item.guid then view[#view + 1] = item.guid end
    end
    -- Forget ticks on players that have since been removed.
    for _, guid in ipairs(selection:List()) do
        if not lookup[guid] then selection:Set(guid, false) end
    end
    frame.list:SetData(items)

    local total = 0
    for _ in pairs(all) do total = total + 1 end
    frame.tabs.log:SetLabel(L.TAB_LOG:format(Format.Thousands(total)))
    frame.tabs.session:SetLabel(L.TAB_SESSION:format(Format.Thousands(ns.Session.Count())))
    frame.tabs.starred:SetLabel(L.TAB_STARRED:format(Format.Thousands(ListModel.CountStarred(all))))
    for key, button in pairs(frame.tabs) do button:SetActive(key == tab) end
    for key, chip in pairs(frame.chips) do chip:SetActive(key == filter) end
    Window.LayoutChips(frame)
    if #items == 0 then
        local empty = L.EMPTY_FILTER
        if #searchWords > 0 then
            empty = L.SEARCH_NONE:format(searchText)
        elseif tab == "starred" then
            empty = L.EMPTY_STARRED
        elseif tab == "session" then
            empty = L.EMPTY_SESSION
        elseif filter == "all" then
            empty = L.EMPTY_LOG
        end
        frame.empty:SetText(empty)
        frame.empty:Show()
    else
        frame.empty:Hide()
    end
    Window.UpdateFooter()
end

---------------------------------------------------------------- search

Window.SEARCH_DELAY = 0.15
Window.HIGHLIGHT = "|cff5c9eff"   -- the accent colour

local searchGeneration = 0

function highlight(text, exactOnly)
    return ns.Search.Highlight(text, searchWords, Window.HIGHLIGHT, exactOnly)
end

-- Search now (tests, and the debounce below).
function Window.SetSearch(text)
    searchText = text or ""
    searchWords = ns.Search.Words(searchText)
    Window.Refresh()
end

-- Typing: search once the player pauses for SEARCH_DELAY.
function Window.QueueSearch(text)
    searchGeneration = searchGeneration + 1
    local mine = searchGeneration
    Compat.After(Window.SEARCH_DELAY, function()
        if mine == searchGeneration then Window.SetSearch(text) end
    end)
end

function Window.CopyPlayers(guids)
    local text, n = ns.CopyFormat.Build(lookup, guids)
    if n == 0 then return end
    ns.CopyBox.Show(text, n == 1 and L.COPY_ONE or L.COPY_MANY:format(Format.Thousands(n)))
end

Rows.context = {
    isSelected = function(guid) return selection:Has(guid) end,
    onClick = function(item)
        selection:Click(item.guid, view, Compat.IsShiftKeyDown())
        selectionChanged()
    end,
    onCopy = function(item) Window.CopyPlayers({ item.guid }) end,
    onSelectGroup = function(item)
        selection:SelectSession(players(), ns.Selection.LatestSession(item.p))
        selectionChanged()
    end,
}

function Window.QueueRefresh()
    if not frame or not frame:IsShown() then
        dirty = true
        return
    end
    if refreshQueued then return end
    refreshQueued = true
    Compat.After(Window.REFRESH_DELAY, Window.Refresh)
end

local function setFilter(key)
    ui().filter = key
    Window.Refresh()
end

Window.TABS = { "log", "session", "starred" }

function Window.CurrentTab()
    local tab = ui().tab
    for _, key in ipairs(Window.TABS) do
        if key == tab then return tab end
    end
    return "log"
end

function Window.SetTab(key)
    ui().tab = key
    Window.Refresh()
end

local function buildHeader(f)
    local header = Compat.CreateFrame("Frame", nil, f)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(36)
    Theme.Fill(header, C.header):SetAllPoints()
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() f:StartMoving() end)
    header:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        savePosition()
    end)

    local icon = header:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("LEFT", 12, 0)
    icon:SetTexture(Theme.ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local title = Theme.Text(header, "title", C.text)
    title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    title:SetText(L.ADDON_TITLE)

    local close = Theme.IconButton(header, 16, "uitools-icon-close", "Interface\\Buttons\\UI-StopButton",
        function() f:Hide() end)
    close:SetPoint("RIGHT", -10, 0)

    local gear = Theme.IconButton(header, 16, nil, "Interface\\Icons\\INV_Misc_Gear_01",
        function() ns.SettingsPanel.Open() end)
    gear.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    gear.icon:SetDesaturated(true)
    gear:SetPoint("RIGHT", close, "LEFT", -10, 0)
    f.gear = gear

    local rule = header:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(unpack(C.divider))
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    return header
end

local function buildSearch(f, above)
    local box = Compat.CreateFrame("Frame", nil, f, "BackdropTemplate")
    box:SetPoint("TOPLEFT", above, "BOTTOMLEFT", Window.SIDE_PAD, -6)
    box:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", -Window.SIDE_PAD, -6)
    box:SetHeight(28)
    Theme.Backdrop(box, { 0, 0, 0, 0.3 })
    box:EnableMouse(true)

    local icon = box:CreateTexture(nil, "ARTWORK")
    icon:SetSize(14, 14)
    icon:SetPoint("LEFT", 9, 0)
    Compat.SetIcon(icon, "common-search-magnifyingglass", "Interface\\Common\\UI-Searchbox-Icon")
    icon:SetVertexColor(unpack(C.muted))

    local edit = Compat.CreateFrame("EditBox", nil, box)
    edit:SetPoint("LEFT", icon, "RIGHT", 7, 0)
    edit:SetPoint("RIGHT", -28, 0)
    edit:SetHeight(20)
    edit:SetAutoFocus(false)
    edit:SetFontObject(Theme.Fonts().body)
    edit:SetTextColor(unpack(C.text))
    f.searchBox = edit

    local placeholder = Theme.Text(box, "body", C.faint)
    placeholder:SetPoint("LEFT", edit, "LEFT")
    placeholder:SetText(L.SEARCH_PLACEHOLDER)
    f.searchPlaceholder = placeholder

    local clear = Theme.IconButton(box, 12, "uitools-icon-close", "Interface\\Buttons\\UI-StopButton", function()
        edit:SetText("")
        edit:ClearFocus()
    end)
    clear:SetPoint("RIGHT", -9, 0)
    clear:Hide()
    f.searchClear = clear

    edit:SetScript("OnTextChanged", function(self)
        local text = self:GetText() or ""
        placeholder:SetShown(text == "")
        clear:SetShown(text ~= "")
        Window.QueueSearch(text)
    end)
    -- Esc clears the search first; a second Esc leaves the box.
    edit:SetScript("OnEscapePressed", function(self)
        if (self:GetText() or "") ~= "" then self:SetText("") else self:ClearFocus() end
    end)
    edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEditFocusGained", function() box:SetBackdropBorderColor(unpack(C.accent)) end)
    edit:SetScript("OnEditFocusLost", function() box:SetBackdropBorderColor(unpack(C.border)) end)
    box:SetScript("OnMouseDown", function() edit:SetFocus() end)
    return box
end

local function buildTabs(f, header)
    local tabs = Compat.CreateFrame("Frame", nil, f)
    tabs:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, 0)
    tabs:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, 0)
    tabs:SetHeight(34)

    f.tabs = {}
    local previous
    for _, key in ipairs(Window.TABS) do
        local tab = Compat.CreateFrame("Button", nil, tabs)
        tab:SetHeight(34)
        if key == "starred" then
            tab.icon = tab:CreateTexture(nil, "ARTWORK")
            tab.icon:SetSize(13, 13)
            tab.icon:SetPoint("LEFT")
            Theme.SetStarIcon(tab.icon, true)
        end
        tab.label = Theme.Text(tab, "body", C.text)
        tab.label:SetPoint("LEFT", tab.icon and 17 or 0, 0)
        tab.underline = Theme.Fill(tab, C.accent, "ARTWORK")
        tab.underline:SetHeight(2)
        tab.underline:SetPoint("BOTTOMLEFT", 0, 0)
        tab.underline:SetPoint("BOTTOMRIGHT", 0, 0)
        function tab.SetLabel(self, text)
            self.label:SetText(text)
            self:SetWidth(self.label:GetStringWidth() + (self.icon and 17 or 0))
        end
        function tab.SetActive(self, active)
            self.active = active
            self.underline:SetShown(active)
            self.label:SetTextColor(unpack(active and C.text or C.muted))
        end
        tab:SetScript("OnClick", function() Window.SetTab(key) end)
        tab:SetScript("OnEnter", function(self) self.label:SetTextColor(unpack(C.text)) end)
        tab:SetScript("OnLeave", function(self) self:SetActive(self.active) end)
        if previous then
            tab:SetPoint("LEFT", previous, "RIGHT", 20, 0)
        else
            tab:SetPoint("LEFT", 14, 0)
        end
        f.tabs[key] = tab
        previous = tab
    end
    return tabs
end

Window.CHIP_GAP = 6
Window.CHIP_LINE = 28
Window.SIDE_PAD = 12

-- The row under the tabs: filter chips on the Log, a short explanation on This session,
-- nothing on Starred. Chips go left to right, starting a new line when the next one won't
-- fit. Runs whenever the window is resized or the tab changes.
function Window.LayoutChips(f)
    local row = f.chipRow
    local tab = Window.CurrentTab()
    row:SetShown(tab ~= "starred")
    for _, chip in pairs(f.chips) do chip:SetShown(tab == "log") end
    f.sessionIntro:SetShown(tab == "session")
    if tab == "starred" then
        row:SetHeight(1)
        return
    end
    if tab == "session" then
        local started = ns.Session.StartedAt() or Compat.Now()
        f.sessionIntro:SetWidth(f:GetWidth() - Window.SIDE_PAD * 2)
        f.sessionIntro:SetText(L.SESSION_INTRO:format(Format.Duration(L, Compat.Now() - started)))
        row:SetHeight(math.max(f.sessionIntro:GetStringHeight() or 0, 14) + 4)
        return
    end
    local right = f:GetWidth() - Window.SIDE_PAD
    local x, y = Window.SIDE_PAD, 0
    for _, key in ipairs(ListModel.FILTERS) do
        local chip = f.chips[key]
        local width = chip:GetWidth()
        if x > Window.SIDE_PAD and x + width > right then
            x, y = Window.SIDE_PAD, y + Window.CHIP_LINE
        end
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", row, "TOPLEFT", x, -y)
        x = x + width + Window.CHIP_GAP
    end
    row:SetHeight(y + Window.CHIP_LINE - 4)
end

local function buildChips(f, above)
    -- Below the search box, but as wide as the window: chips and text place themselves
    -- SIDE_PAD in from its edges, in line with the search box.
    local row = Compat.CreateFrame("Frame", nil, f)
    row:SetPoint("TOP", above, "BOTTOM", 0, -6)
    row:SetPoint("LEFT", f, "LEFT")
    row:SetPoint("RIGHT", f, "RIGHT")
    f.chipRow = row
    f.chips = {}
    for _, key in ipairs(ListModel.FILTERS) do
        f.chips[key] = Theme.Chip(row, L[FILTER_LABELS[key]], function() setFilter(key) end)
    end
    f.sessionIntro = Theme.Text(row, "small", C.muted)
    f.sessionIntro:SetPoint("TOPLEFT", Window.SIDE_PAD, 0)
    f.sessionIntro:SetPoint("RIGHT", -Window.SIDE_PAD, 0)
    f.sessionIntro:SetWordWrap(true)
    Window.LayoutChips(f)
    return row
end

local function buildFooter(f)
    local footer = Compat.CreateFrame("Frame", nil, f)
    footer:SetPoint("BOTTOMLEFT", 1, 1)
    footer:SetPoint("BOTTOMRIGHT", -1, 1)
    footer:SetHeight(40)
    Theme.Fill(footer, C.header):SetAllPoints()
    local rule = footer:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(unpack(C.divider))
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT")
    rule:SetPoint("TOPRIGHT")

    f.count = Theme.Text(footer, "small", C.muted)
    f.count:SetPoint("LEFT", 14, 0)

    local save = Theme.Button(footer, L.SAVE_NOW, function() Compat.ReloadUI() end, {
        { text = L.SAVE_NOW },
        { text = L.SAVE_NOW_TIP, r = C.muted[1], g = C.muted[2], b = C.muted[3], wrap = true },
    })
    save:SetPoint("RIGHT", -24, 0)
    f.saveButton = save

    f.selectAll = Theme.Link(footer, L.SELECT_ALL, function()
        selection:SelectAll(view)
        selectionChanged()
    end)
    f.selectAll.tooltip = { { text = L.SELECT_ALL_TIP } }
    f.clear = Theme.Link(footer, L.CLEAR, function()
        selection:Clear()
        selectionChanged()
    end)

    f.copyButton = Theme.Button(footer, L.COPY_ONE, function() Window.CopyPlayers(selection:List()) end)
    f.copyButton:SetBackdropBorderColor(unpack(C.accent))
    f.copyButton:SetPoint("RIGHT", save, "LEFT", -8, 0)
    f.copyButton:Hide()

    local grip = Compat.CreateFrame("Button", nil, f)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        savePosition()
        Window.Refresh()
    end)
    return footer
end

local function build()
    local f = Compat.CreateFrame("Frame", Window.NAME, nil, "BackdropTemplate")
    frame = f
    f:Hide()
    Theme.Backdrop(f, C.bg)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetResizable(true)
    if f.SetResizeBounds then
        f:SetResizeBounds(Window.MIN_WIDTH, Window.MIN_HEIGHT, Window.MAX_WIDTH, Window.MAX_HEIGHT)
    end
    f:EnableMouse(true)
    Compat.CloseOnEscape(Window.NAME)
    Rows.tipSide = f

    local header = buildHeader(f)
    local tabs = buildTabs(f, header)
    local search = buildSearch(f, tabs)
    local chips = buildChips(f, search)
    local footer = buildFooter(f)

    local area = Compat.CreateFrame("Frame", nil, f)
    area:SetPoint("TOPLEFT", chips, "BOTTOMLEFT", 0, -6)
    area:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", 0, 0)

    f.list = ScrollList.Create(area, Rows.Extent, Rows.Init)
    f.list.box:SetPoint("TOPLEFT", area, "TOPLEFT", 0, 0)
    f.list.box:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -24, 4)
    f.list.bar:SetPoint("TOPLEFT", f.list.box, "TOPRIGHT", 6, 0)
    f.list.bar:SetPoint("BOTTOMLEFT", f.list.box, "BOTTOMRIGHT", 6, 0)

    f.empty = Theme.Text(area, "body", C.faint)
    f.empty:SetPoint("CENTER", 0, 20)
    f.empty:SetWidth(300)
    f.empty:SetWordWrap(true)
    f.empty:SetJustifyH("CENTER")

    f:SetScript("OnShow", function()
        if dirty then Window.Refresh() end
    end)
    f:SetScript("OnHide", function() ns.Tips.Leave() end)
    f:SetScript("OnSizeChanged", function()
        Window.LayoutChips(f)
        Window.UpdateFooter()
    end)
    restorePosition()
    Window.LayoutChips(f)
end

function Window.Show()
    if not frame then build() end
    frame:Show()
    Window.Refresh()
end

function Window.Toggle()
    if frame and frame:IsShown() then
        frame:Hide()
    else
        Window.Show()
    end
end

function Window.IsShown()
    return frame ~= nil and frame:IsShown()
end

-- now: refresh straight away (the player just clicked something) rather than batching.
Signals.On("DataChanged", function(now)
    if now then Window.Refresh() else Window.QueueRefresh() end
end)
