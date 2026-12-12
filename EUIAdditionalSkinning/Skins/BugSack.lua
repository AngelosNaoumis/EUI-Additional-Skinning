local ADDON, ns = ...
-- Notes: docs/skins/BugSack.md.
local function DefineSkin()
local Palette = ns.Palette

-- 1. State: what we know about BugSack's frames, keyed by the frame.
local selected = setmetatable({}, {__mode = "k"}) -- tab -> selected, from PanelTemplates_*
local styledTabs = setmetatable({}, {__mode = "k"})
local glyphs = setmetatable({}, {__mode = "k"})   -- send button -> our glyph texture
local presses = setmetatable({}, {__mode = "k"})  -- send button -> our press tint texture
local sendPopup -- BugSack's "Send bugs" dialog, once found (BugSack keeps no reference we can reach)

local TABS = {BugSackTabAll = true, BugSackTabSession = true, BugSackTabLast = true, BugSackTabOptions = true}
-- SharedButtonTemplate buttons along the bottom (Wipe shows on the Options tab in Highlight's place).
local ACTIONS = {BugSackPrevButton = true, BugSackNextButton = true, BugSackHighlightButton = true,
    BugSackWipeButton = true}
local BUTTON_ART = {"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture"}
local LABEL_KEYS = {"Text", "text"}
local SEND_ICON = ns.EUI.Icon("export")
local SEND_GLYPH = 14
local DISABLED_ALPHA = 0.4
local PRESS_ALPHA = 0.12 -- accent tint over the send button while it is held down

local function TabName(tab)
    local name = tab and tab.GetName and tab:GetName()
    return name and TABS[name] and name
end

-- 4. Controls.
local function FadeArt(H, button)
    for _, getter in ipairs(BUTTON_ART) do
        local art = button[getter] and button[getter](button)
        if art then H.Fade(art) end
    end
end

-- SharedButtonTemplate draws a red three-slice (Left, Center, Right regions) and re-sets its atlas
-- on every state change: fade those regions once, before EllesmereUI adds its own.
local function Action(C, button)
    local H, S = C.H, C.S
    if H.Once(button, "art") then
        local label = button.GetFontString and button:GetFontString()
        for _, region in ipairs(H.Regions(button)) do
            if region ~= label and region.GetObjectType and region:GetObjectType() == "Texture" then H.Fade(region) end
        end
        FadeArt(H, button)
    end
    S.Button(button, LABEL_KEYS)
    if S.StateButtonLabel then S.StateButtonLabel(button) end
end

local function PaintGlyph(button, hover)
    local glyph = glyphs[button]
    if not glyph then return end
    local enabled = not button.IsEnabled or button:IsEnabled()
    if ns.IsSecret(enabled) then enabled = true end
    if not enabled then
        glyph:SetVertexColor(Palette.Grey("muted")); glyph:SetAlpha(DISABLED_ALPHA)
    elseif hover then
        glyph:SetVertexColor(1, 1, 1); glyph:SetAlpha(1)
    else
        glyph:SetVertexColor(Palette.Grey("icon")); glyph:SetAlpha(1)
    end
end

-- BugSack builds the send dialog on UIParent with no name, the first time Send is clicked, and
-- focuses its recipient box. The click's post-hook follows that focus to the dialog once; it is
-- then a window root, and its OnShow hook skins later opens in the same frame.
local function FindSendPopup(C)
    local H = C.H
    if sendPopup or not GetCurrentKeyBoardFocus then return end
    local box = GetCurrentKeyBoardFocus()
    if ns.IsSecret(box) or not H.Allowed(box) or box:GetObjectType() ~= "EditBox" then return end
    local popup = box:GetParent()
    if ns.IsSecret(popup) or not H.Allowed(popup) or popup:GetObjectType() ~= "Frame"
        or popup:GetParent() ~= UIParent or not popup.TitleContainer or not popup.PortraitContainer then
        return
    end
    sendPopup = popup
    C.AddRoot(popup, "window")
    C.RefreshNow()
end

-- The red pop-out "Send bugs" button beside the close button: its atlases faded, a white glyph in
-- EllesmereUI's icon style drawn instead, and an accent tint while held (its pushed art is faded
-- with the rest). Its size and anchor stay BugSack's.
local function SendButton(C, button)
    local H = C.H
    if glyphs[button] or not button.CreateTexture then return end
    FadeArt(H, button)
    local glyph = button:CreateTexture(nil, "OVERLAY", nil, 7)
    glyph:SetTexture(SEND_ICON)
    glyph:SetSize(SEND_GLYPH, SEND_GLYPH)
    glyph:SetPoint("CENTER")
    glyphs[button] = glyph
    local press = button:CreateTexture(nil, "ARTWORK")
    press:SetAllPoints(button)
    press:Hide()
    presses[button] = press
    H.Script(button, "OnMouseDown", function()
        local enabled = not button.IsEnabled or button:IsEnabled()
        if ns.IsSecret(enabled) or not enabled then return end
        local r, g, b = Palette.Accent(C.S)
        press:SetColorTexture(r, g, b, PRESS_ALPHA)
        press:Show()
    end)
    H.Script(button, "OnMouseUp", function() press:Hide() end)
    H.Script(button, "OnHide", function() press:Hide() end)
    local function Repaint() PaintGlyph(button, false) end
    H.Script(button, "OnEnter", function() PaintGlyph(button, true) end)
    H.Script(button, "OnLeave", Repaint)
    H.Script(button, "OnClick", function() FindSendPopup(C) end)
    -- Post-hooks on the methods: they run after the state switch (see Engine/Controls.lua).
    for _, method in ipairs({"Enable", "Disable", "SetEnabled"}) do H.Hook(button, method, Repaint) end
    Repaint()
end

-- 9. Visit.
local function Visit(C, f, kind)
    local H = C.H
    local name = f.GetName and f:GetName()
    if name == "BugSackFrame" or f == sendPopup then
        H.Portrait(f, false)
        return
    end
    -- The send dialog's Send and Close are SharedButtonTemplate buttons, as the bottom row.
    if kind == "Button" and sendPopup and f:GetParent() == sendPopup and f.GetFontString and f:GetFontString() then
        Action(C, f)
        return true
    end
    -- The error log keeps BugSack's font (its Font size option) and gets no input box.
    if name == "BugSackScrollText" then return true end
    if kind ~= "Button" or not name then return end
    if TABS[name] then
        styledTabs[f] = true
        H.Tab(f, selected[f] == true)
        return true
    end
    if ACTIONS[name] then Action(C, f); return true end
    if name == "BugSackSendButton" then SendButton(C, f); return true end
end

-- 10. Install.
ns.Skin("BugSack", {
    label = "BugSack",
    autoControls = true, softBorders = true, immediateShow = true,
    available = function() return _G.BugSack ~= nil end,
    roots = function() return ns.SkinRoots({"BugSackFrame"}) end,
    setup = function(C)
        local H = C.H
        -- BugSack selects and deselects every tab on each redraw (a new error included): repaint
        -- the changed tab only, with no skin pass.
        local function Follow(tab, value)
            if not TabName(tab) or selected[tab] == value then return end
            selected[tab] = value
            if styledTabs[tab] then H.Tab(tab, value) end
        end
        H.Hook(_G, "PanelTemplates_SelectTab", function(tab) Follow(tab, true) end)
        H.Hook(_G, "PanelTemplates_DeselectTab", function(tab) Follow(tab, false) end)
        -- The window is built on first open: skin it in the same frame, before it is drawn.
        H.Hook(_G.BugSack, "OpenSack", C.RefreshNow)
        H.Hook(_G.BugSack, "OpenConfig", C.RefreshNow)
    end,
    visit = Visit,
})

end
ns.DefineSkin("BugSack", DefineSkin)
