-- The note box: "Why are you keeping them? (optional)", with a character counter.
local _, ns = ...

local Compat, Theme, Store, L = ns.Compat, ns.Theme, ns.Store, ns.L
local C = Theme.colors

local NoteBox = {}
ns.NoteBox = NoteBox

NoteBox.NAME = "WhoWasThatNoteBox"

local frame

local function updateCounter()
    local n = Store.Utf8Len(frame.edit:GetText() or "")
    frame.counter:SetText(L.NOTE_COUNTER:format(n, Store.NOTE_MAX))
    frame.counter:SetTextColor(unpack(n >= Store.NOTE_MAX and C.amber or C.faint))
end

local function save()
    if frame.onSave then frame.onSave(frame.edit:GetText() or "") end
    frame:Hide()
end

local function build()
    local f = Theme.Dialog(NoteBox.NAME, 360, 196)
    frame = f

    f.prompt = Theme.Text(f, "small", C.muted)
    f.prompt:SetPoint("TOPLEFT", 14, -38)
    f.prompt:SetText(L.NOTE_PROMPT)

    local box = Compat.CreateFrame("Frame", nil, f, "BackdropTemplate")
    Theme.Backdrop(box, { 0, 0, 0, 0.35 })
    box:SetPoint("TOPLEFT", 12, -58)
    box:SetPoint("BOTTOMRIGHT", -12, 48)

    local edit = Compat.CreateFrame("EditBox", nil, box)
    edit:SetPoint("TOPLEFT", 8, -6)
    edit:SetPoint("BOTTOMRIGHT", -8, 6)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(Store.NOTE_MAX)
    edit:SetFontObject(Theme.Fonts().small)
    edit:SetTextColor(unpack(C.text))
    edit:SetScript("OnTextChanged", updateCounter)
    edit:SetScript("OnEnterPressed", save)
    edit:SetScript("OnEscapePressed", function() f:Hide() end)
    f.edit = edit
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function() edit:SetFocus() end)

    f.counter = Theme.Text(f, "tiny", C.faint)
    f.counter:SetPoint("BOTTOMLEFT", 14, 20)

    f.saveButton = Theme.Button(f, L.SAVE_NOTE, save)
    f.saveButton:SetBackdropBorderColor(unpack(C.accent))
    f.saveButton:SetPoint("BOTTOMRIGHT", -12, 12)
    f.skipButton = Theme.Button(f, L.SKIP, function() f:Hide() end)
    f.skipButton:SetPoint("RIGHT", f.saveButton, "LEFT", -8, 0)

    f:SetScript("OnHide", function() edit:ClearFocus() end)
end

-- name: who the note is about. note: the current note, if any.
-- onSave(text) runs on "Save note" (or Enter). editing: true to say "Cancel" not "Skip".
function NoteBox.Show(name, note, onSave, editing)
    if not frame then build() end
    frame.onSave = onSave
    frame.title:SetText((editing and L.NOTE_TITLE_EDIT or L.NOTE_TITLE_NEW):format(name))
    frame.skipButton:SetLabel(editing and L.CANCEL or L.SKIP)
    frame.edit:SetText(note or "")
    updateCounter()
    frame:Show()
    frame.edit:SetFocus()
end

function NoteBox.IsShown()
    return frame ~= nil and frame:IsShown()
end
