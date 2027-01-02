local ADDON, ns = ...
-- Zygor Guides Viewer (Forever): the guide viewer (its "tracker"), the arrow and the action
-- buttons in EllesmereUI's look (its other windows: Integrations/Zygor/Windows.lua). Ideas and media from Zygor Bridge (Daylight UI plugin),
-- Copyright (c) 2026 riotinprogress, MIT License (notice in LICENSE). Notes and frame map:
-- docs/skins/ZygorGuidesViewerForever.md.
local ID = "ZygorGuidesViewerForever"
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Zygor\\"
local GOAL = MEDIA .. "goal"
local Palette = ns.Palette

-- 1. State --------------------------------------------------------------------------------

local S, H, C -- the facade, helper and context, set at install
local borderGeneration = 1 -- bumped when the HUD border style changes: every border is drawn again
local shell = {} -- our frames behind and around the viewer
local dressed = setmetatable({}, {__mode = "k"}) -- icon button -> its file
local hovered = setmetatable({}, {__mode = "k"}) -- icon button -> true while the mouse is on it
local synced = setmetatable({}, {__mode = "k"}) -- the share button
local underlines = setmetatable({}, {__mode = "k"}) -- tab button -> accent line
local rowFills = setmetatable({}, {__mode = "k"}) -- goal row background -> our fill
local flashWatched = setmetatable({}, {__mode = "k"}) -- step line -> true
local stepBackdrops = setmetatable({}, {__mode = "k"}) -- Zygor style -> its step backdrop without art
local fonted = setmetatable({}, {__mode = "k"}) -- arrow frame -> true once its text is in our font
local arrowHooked = setmetatable({}, {__mode = "k"}) -- arrow frame -> true
local designTextures = setmetatable({}, {__mode = "k"}) -- arrow sprite holder -> our texture
local designFrames = setmetatable({}, {__mode = "k"}) -- our design texture -> the sheet frame it shows
local actionBorders = setmetatable({}, {__mode = "k"}) -- action overlay -> {host, drawn}
local highlights = setmetatable({}, {__mode = "k"}) -- action overlay highlight -> looks generation
local hiddenByUs = setmetatable({}, {__mode = "k"}) -- Zygor button frame -> true while we hide it
local quest = {} -- the quest tracker option: our checkbox (check), what we hide (hidden, "eui" or "blizzard")
local looksGeneration = 1 -- bumped when our colours or font change: what depends on them is redone
local windows = {} -- the other windows (Integrations/Zygor/Windows.lua): patch, repaint, dress
local arrowColorsFor -- the looks generation and colour mode the arrow colours were last set for

-- 2. Settings -----------------------------------------------------------------------------

local function Setting(key, default) return ns.SkinSetting(ID, key, default) end
local function Refresh() if C then C.refresh() end end

-- Arrow pictures: one sheet of pre-turned frames each (Zygor Bridge's two sheets).
local DESIGNS = {
    questward = {file = MEDIA .. "arrow-questward", cols = 8, rows = 8, count = 64},
    waypoint = {file = MEDIA .. "arrow-waypoint-tracker", cols = 9, rows = 12, count = 108},
}

ns.RegisterSkinSettings(ID, {
    {section = "TRACKER", settings = {
        {key = "background", type = "slider", label = "Background Opacity", default = 80, min = 0, max = 100,
            step = 5, tooltip = "Opacity of the guide viewer's background, 0 to 100 %.", apply = Refresh},
        {key = "hideQuestTracker", type = "toggle", label = "Hide Quest Tracker", default = false,
            tooltip = "Hide WoW's quest tracker while the guide viewer shows. Also a checkbox on the viewer's toolbar.",
            apply = Refresh},
    }},
    {section = "ARROW", settings = {
        {key = "arrowColors", type = "dropdown", label = "Arrow Colors", default = "eui",
            values = {eui = "EllesmereUI", zygor = "Zygor's"}, order = {"eui", "zygor"},
            tooltip = "Accent ahead, gold to the side and red behind, or Zygor's own colours.", apply = Refresh},
        {key = "arrowDesign", type = "dropdown", label = "Arrow Design", default = "questward",
            values = {zygor = "Zygor's", questward = "Questward", waypoint = "Waypoint Tracker"},
            order = {"zygor", "questward", "waypoint"}, tooltip = "The arrow's picture.", reload = true},
    }},
    {section = "BUTTONS", settings = {
        {key = "hideMapButton", type = "toggle", label = "Hide Map Button", default = true,
            tooltip = "Hide Zygor's button on the world map.", apply = Refresh},
        {key = "hideAuctionButton", type = "toggle", label = "Hide Auction House Button", default = true,
            tooltip = "Hide Zygor's button on the auction house window.", apply = Refresh},
    }},
}, {reload = true})

-- 3. Context ------------------------------------------------------------------------------

local function Zygor()
    local z = rawget(_G, "ZGV")
    if type(z) == "table" and type(z.AddMessageHandler) == "function" then return z end
end

local function Field(t, key)
    local v = type(t) == "table" and t[key]
    return v ~= nil and v or nil
end

-- Our colours in Zygor's style format ({r, g, b, a}). Kept tables, changed in place, so Zygor's
-- references stay valid; UpdateColors says whether anything changed.
local accent, accentHover, tabText = {0, 0, 0, 1}, {0, 0, 0, 1}, {0, 0, 0, 1}
local gradient = {{at = 0, r = 0, g = 0, b = 0}, {at = 0.5, r = 0, g = 0, b = 0}, {at = 1, r = 0, g = 0, b = 0}}

local function Put(t, a, b, c)
    if t[1] == a and t[2] == b and t[3] == c then return false end
    t[1], t[2], t[3] = a, b, c
    return true
end

local function Stop(stop, r, g, b)
    if stop.r == r and stop.g == g and stop.b == b then return false end
    stop.r, stop.g, stop.b = r, g, b
    return true
end

local function UpdateColors()
    local r, g, b = Palette.Accent(S)
    local changed = Put(accent, r, g, b)
    changed = Put(accentHover, r + (1 - r) * 0.2, g + (1 - g) * 0.2, b + (1 - b) * 0.2) or changed
    changed = Put(tabText, Palette.Grey("soft")) or changed
    changed = Stop(gradient[1], Palette.Tone("bad")) or changed
    changed = Stop(gradient[2], Palette.Tone("gold")) or changed
    return Stop(gradient[3], r, g, b) or changed
end

-- 4. Zygor's style ------------------------------------------------------------------------
-- Zygor reads its look from the active style table on every repaint, so our values hold through
-- resizes and its opacity toggle without hooks. Runtime only: nothing reaches its saved settings.

-- Window, toolbar, tab and action bar backdrops: Zygor's own clear value, so our shell shows.
local CLEAR_KEYS = {"WindowBackdropColor", "WindowBackdropBorderColor", "WindowBottomBackdropColor",
    "WindowBottomBackdropBorderColor", "SystemBarBackdropColor", "SystemBarBackdropBorderColor",
    "TabsContainerBackdropActive", "TabsContainerBackdropInactive", "ActionBarBackdropColor",
    "ActionBarBackdropBorderColor"}
-- Keys that carry Zygor's orange accent.
local ACCENT_KEYS = {"Accent", "ButtonColor2", "NotificationBubbleColor", "GuideMenuGuideButtonDecorColor"}
local FULL_COORDS = {0, 1, 0, 1}

local function Set(style, key, value)
    if rawget(style, key) == value then return false end
    rawset(style, key, value)
    return true
end

-- The step frames' backdrop without its background art (a copy per style), so the shell shows.
local function StepBackdrop(style)
    local copy = stepBackdrops[style]
    if copy then return copy end
    local own = style.StepBackdrop
    if type(own) ~= "table" or not own.bgFile then return nil end
    copy = {}
    for k, v in pairs(own) do copy[k] = v end
    copy.bgFile = nil
    stepBackdrops[style] = copy
    return copy
end

-- Writes our values into the active style; true when one changed.
local function PatchStyle(z)
    local style = z.CurrentSkinStyle
    if type(style) ~= "table" or type(style.Transparent) ~= "table" then return false end
    local clear, changed = style.Transparent, false
    for _, key in ipairs(CLEAR_KEYS) do changed = Set(style, key, clear) or changed end
    for _, key in ipairs(ACCENT_KEYS) do changed = Set(style, key, accent) or changed end
    changed = Set(style, "ButtonHighlightColor2", accentHover) or changed
    changed = Set(style, "TabsTextColor", tabText) or changed
    if type(z.SKINSDIR) == "string" then
        changed = Set(style, "TitleLogo", z.SKINSDIR .. "blank") or changed
        changed = Set(style, "TabsDecor", z.SKINSDIR .. "blank") or changed
    end
    changed = Set(style, "ProgressBarTextureFile", GOAL) or changed
    changed = Set(style, "ProgressBarTextureFileOffset", FULL_COORDS) or changed
    local step = StepBackdrop(style)
    if step then changed = Set(style, "StepBackdrop", step) or changed end
    return windows.patch(style, Set) or changed
end

-- Step lines set their font from ZGV.Font on every redraw.
local function PatchFont(z)
    local path = S.GetFont and S.GetFont()
    if type(path) ~= "string" or path == "" or z.Font == path then return false end
    z.Font, z.FontBold = path, path
    return true
end

-- Arrow colours by direction: Zygor builds its colour table from options.color_gradient
-- (Arrows.lua SetupColors), so setting it costs nothing per frame.
local function PatchArrowColors(z)
    local skins = z.Pointer and z.Pointer.ArrowSkins
    if type(skins) ~= "table" then return end
    local ours = Setting("arrowColors", "eui") == "eui"
    local key = ours and looksGeneration or -looksGeneration
    if arrowColorsFor == key then return end
    arrowColorsFor = key
    for _, skin in pairs(skins) do
        local options = type(skin) == "table" and skin.options
        if type(options) == "table" then
            local want = ours and gradient or nil
            if options.color_gradient ~= want and (ours or options.color_gradient == gradient) then
                options.color_gradient = want
            end
            local frame = skin.frame
            if type(frame) == "table" and type(frame.SetupColors) == "function" then pcall(frame.SetupColors, frame) end
        end
    end
end

-- Everything that goes into Zygor's data, then one repaint of the viewer when something changed.
-- Our colour tables change in place, so a colour change counts on its own.
local function Patch(z, repaint)
    local looks = UpdateColors()
    looks = PatchFont(z) or looks
    if looks then looksGeneration = looksGeneration + 1 end
    local changed = PatchStyle(z) or looks
    PatchArrowColors(z)
    local viewer = z.Frame
    if repaint and changed and viewer and type(viewer.ApplySkin) == "function" then viewer:ApplySkin() end
    if changed and z.CurrentSkinStyle then windows.repaint(z) end
end

-- 5. Fonts and icons ----------------------------------------------------------------------

-- Our font face and flags at the size Zygor gave the text.
local function Refont(fs)
    if not (fs and fs.GetFont and fs.SetFont) then return end
    local path, flags = S.GetFont()
    local face, size, current = fs:GetFont()
    if type(path) ~= "string" or not size or size <= 0 then return end
    flags = flags or ""
    if face ~= path or (current or "") ~= flags then fs:SetFont(path, size, flags) end
end

-- The share button keeps Zygor's party sync meaning: good when synced, plain in a group, dim alone.
local function SyncColor(z)
    local sync = z.Sync
    if type(sync) ~= "table" or type(sync.IsInGroup) ~= "function" then return Palette.Grey("icon") end
    if not sync:IsInGroup() then return Palette.Grey("disabled") end
    if (sync.IsSlave and sync:IsSlave()) or (sync.IsMaster and sync:IsMaster()) then return Palette.Tone("good") end
    return Palette.Grey("icon")
end

local function PaintIcon(button)
    local r, g, b
    if hovered[button] then
        r, g, b = accent[1], accent[2], accent[3]
    elseif synced[button] then
        r, g, b = SyncColor(Zygor() or {})
    else
        r, g, b = Palette.Grey("icon")
    end
    local normal, pushed, disabled = button:GetNormalTexture(), button:GetPushedTexture(), button:GetDisabledTexture()
    if normal then normal:SetVertexColor(r, g, b, 1) end
    if pushed then pushed:SetVertexColor(r, g, b, 1) end
    if disabled then disabled:SetVertexColor(Palette.Grey("disabled")) end
end

local function Hover(button) hovered[button] = true; PaintIcon(button) end
local function Leave(button) hovered[button] = nil; PaintIcon(button) end

-- Zygor cuts its icons from one sheet, so a texture showing the whole image is still ours.
local function Whole(tex)
    local left, top, _, _, right = tex:GetTexCoord()
    return left == 0 and top == 0 and right == 1
end

-- Our icon on one of Zygor's buttons, its glow off, the accent on hover. Zygor puts its own icon
-- back on repaint, so this runs every pass and redoes only what Zygor changed.
local function DressIcon(button, file, inset)
    if not (H.Allowed(button) and button.GetNormalTexture) then return end
    local path = MEDIA .. file
    if not button:GetNormalTexture() then button:SetNormalTexture(path) end
    if not button:GetPushedTexture() then button:SetPushedTexture(path) end
    for _, tex in ipairs({button:GetNormalTexture(), button:GetPushedTexture(), button:GetDisabledTexture()}) do
        if tex and (dressed[button] ~= file or not Whole(tex)) then
            tex:SetTexture(path, nil, nil, "TRILINEAR")
            tex:SetTexCoord(0, 1, 0, 1)
            if inset then
                tex:ClearAllPoints()
                tex:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -inset)
                tex:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -inset, inset)
            end
        end
    end
    dressed[button] = file
    local glow = button:GetHighlightTexture()
    if glow and glow:GetAlpha() ~= 0 then glow:SetAlpha(0) end
    H.Script(button, "OnEnter", Hover)
    H.Script(button, "OnLeave", Leave)
    if button.IsMouseOver then hovered[button] = button:IsMouseOver() or nil end
    PaintIcon(button)
end

-- Zygor's buttons (Skins\Default\ViewerFrame.xml): the part of the viewer and the key of each.
local ICONS = {
    {"fontawesome-left-long", "Toolbar", "PrevButton"},
    {"fontawesome-right-long", "Toolbar", "NextButton"},
    {"fluent-navigation", nil, "MenuSettingsButton"},
    {"fontawesome-plus", "TabContainer", "TabsAddButton"},
    {"fontawesome-angles-right", "TabContainer", "TabsMoreButton"},
    {"fontawesome-xmark", "TitleBar", "CloseButton"},
    {"fontawesome-bug", "Toolbar", "ReportStep"},
    {"fontawesome-ellipsis", "Toolbar", "MenuAdditionalButton"},
    {"fontawesome-people-arrows", "Toolbar", "GuideShareButton"},
}
local SHARE = "fontawesome-people-arrows"
local TAB_CLOSE_INSET = 1

local function DressIcons(border)
    for _, icon in ipairs(ICONS) do
        local part = icon[2] and Field(border, icon[2]) or border
        local button = Field(part, icon[3])
        if button then
            synced[button] = icon[1] == SHARE or nil
            DressIcon(button, icon[1])
        end
    end
end

-- 6. The tracker --------------------------------------------------------------------------

-- Our panel behind the viewer and the HUD border around it, both children of Zygor's Border so
-- they show and hide with its chrome. The fill sits one level under the viewer; the border above.
local function BuildShell(z)
    if shell.fill then return true end
    local viewer = z.Frame
    local border = viewer and viewer.Border
    if not (H.Allowed(viewer) and H.Allowed(border)) then return false end
    local fill = CreateFrame("Frame", nil, border)
    fill:SetAllPoints(border)
    fill:EnableMouse(false)
    fill:SetFrameLevel(math.max((viewer:GetFrameLevel() or 1) - 1, 0))
    ns.OwnFrames[fill] = true
    shell.fill = fill
    shell.texture = fill:CreateTexture(nil, "BACKGROUND")
    shell.texture:SetAllPoints(fill)
    shell.edge = ns.CreateLayerHost(border, 6)
    shell.edge:SetAllPoints(border)
    return true
end

local function PaintShell()
    local r, g, b = Palette.Panel(S)
    local a = Setting("background", 80) / 100
    if shell.r ~= r or shell.g ~= g or shell.b ~= b or shell.a ~= a then
        shell.r, shell.g, shell.b, shell.a = r, g, b, a
        shell.texture:SetColorTexture(r, g, b, a)
    end
    if shell.drawn ~= borderGeneration then
        shell.drawn = ns.ApplyConfiguredBorder(shell.edge, ID, "hud") and borderGeneration or false
        shell.edge:SetShown(shell.drawn and true or false)
    end
end

-- An accent line under the selected tab, as EllesmereUI's chat tabs; Zygor's tab close in our xmark.
local UNDERLINE = 2
local function DressTabs(z)
    local pool = z.Tabs and z.Tabs.Pool
    if type(pool) ~= "table" then return end
    local style = z.CurrentSkinStyle
    local decor = type(style) == "table" and type(style.TabsDecorWidth) == "number" and style.TabsDecorWidth or 0
    for _, tab in ipairs(pool) do
        if type(tab) == "table" then
            if tab.Close then DressIcon(tab.Close, "fontawesome-xmark", TAB_CLOSE_INSET) end
            Refont(tab.Text)
            local button, text, icon = tab.Button, tab.Text, tab.Icon
            if H.Allowed(button) and text then
                local line = underlines[button]
                if not line then
                    line = button:CreateTexture(nil, "OVERLAY")
                    line:SetHeight(UNDERLINE)
                    underlines[button] = line
                end
                if tab.isActive and tab.guide and button:IsShown() then
                    -- Zygor's own left edges (Tabs.lua): icon at 4 + decor, title right after it.
                    local showIcon = icon and icon:IsShown()
                    local width = (showIcon and (icon:GetWidth() + 2) or 0)
                        + math.min(text:GetStringWidth() or 0, text:GetWidth() or 0)
                    line:ClearAllPoints()
                    line:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", showIcon and (4 + decor) or 5, 0)
                    line:SetWidth(math.max(width, 1))
                    line:SetColorTexture(accent[1], accent[2], accent[3], 1)
                    line:Show()
                elseif line:IsShown() then
                    line:Hide()
                end
            end
        end
    end
end

-- Goal rows (Zygor's ShowGoalBackground, ViewerFrame.lua) in our tones on goal.tga: unfinished
-- red blending through gold to green as the count goes up (Zygor's own blend), finished green.
-- Other states (impossible, warning) stay Zygor's.
local function RowColor(z, profile, status, done, needed)
    local gr, gg, gb = Palette.Tone("good")
    if status == "complete" then return gr, gg, gb end
    local br, bg, bb = Palette.Tone("bad")
    local progress = 0
    if profile.goalbackprogress and needed and needed > 0 then progress = (done or 0) / needed * 0.7 end
    if type(z.gradient3) ~= "function" then return br, bg, bb end
    local yr, yg, yb = Palette.Tone("gold")
    return z.gradient3(progress, br, bg, bb, yr, yg, yb, gr, gg, gb, 0.5)
end

local DressRow
local function FlashDone(line) local z = Zygor(); if z then DressRow(z, line) end end

function DressRow(z, line)
    local back = line.back
    if not (back and back.CreateTexture) then return end
    local profile, goal, status, done, needed = z.db and z.db.profile, line.goal
    if type(profile) == "table" and profile.goalbackgrounds and type(goal) == "table"
        and type(goal.GetStatus) == "function" and not line.isheader and type(line.SetFadeAnimRGBA) == "function" then
        status, done, needed = goal:GetStatus()
    end
    local fill = rowFills[back]
    local inc, com = type(profile) == "table" and profile.goalbackincomplete, type(profile) == "table" and profile.goalbackcomplete
    if (status ~= "incomplete" and status ~= "complete") or type(inc) ~= "table" or type(com) ~= "table" then
        if fill and fill:IsShown() then fill:Hide() end
        return
    end
    if not fill then
        fill = back:CreateTexture(nil, "BACKGROUND", nil, 1)
        fill:SetAllPoints(back)
        fill:SetTexture(GOAL)
        rowFills[back] = fill
    end
    -- Zygor's own colour layer clear: our fill carries the colour; its flashes still play.
    line:SetFadeAnimRGBA(1, 1, 1, 0)
    local r, g, b = RowColor(z, profile, status, done, needed)
    fill:SetVertexColor(r, g, b, ((status == "complete" and com.a or inc.a) or 1) * (profile.opacitymain or 1))
    local anim = line.anim_fade
    if anim and not flashWatched[line] then
        flashWatched[line] = true
        H.Script(anim, "OnFinished", function() FlashDone(line) end)
    end
    fill:SetShown(not (anim and anim.IsPlaying and anim:IsPlaying()))
end

local function DressLines(z)
    local pools = z.Frame and z.Frame.stepFramePools
    if type(pools) ~= "table" then return end
    for _, pool in pairs(pools) do
        if type(pool) == "table" and pool.EnumerateActive then
            for step in pool:EnumerateActive() do
                local lines = type(step) == "table" and step.lines
                if type(lines) == "table" then
                    for _, line in ipairs(lines) do
                        if type(line) == "table" and line.IsShown and line:IsShown() then DressRow(z, line) end
                    end
                end
            end
        end
    end
end

local function Tracker(z)
    if not BuildShell(z) then return end
    PaintShell()
    local border = z.Frame.Border
    DressIcons(border)
    DressTabs(z)
    local controls = z.Frame.Controls
    Refont(controls and controls.StepNum and controls.StepNum.Step)
    local bar = z.ProgressBar
    if type(bar) == "table" then
        Refont(bar.Text)
        local fill = bar.Texture
        -- Zygor crops its bar art once, when it makes the bar; goal.tga shows whole.
        if fill and fill.GetTexCoord and not Whole(fill) then fill:SetTexCoord(0, 1, 0, 1) end
    end
    DressLines(z)
end

-- 7. The arrow ----------------------------------------------------------------------------

-- A sheet design drawn in our texture on Zygor's arrow, on the frame for the angle Zygor just
-- picked, tinted with its colour; Zygor's own sprite made clear. Runs with each arrow update
-- (ShowTraveling), so only while a design is chosen (the hook is installed only then).
local function DesignTexture(arrow)
    local tex = designTextures[arrow]
    if not tex then
        tex = arrow:CreateTexture(nil, "ARTWORK", nil, 3)
        tex:SetPoint("CENTER", arrow, "CENTER")
        designTextures[arrow] = tex
    end
    return tex
end

local function DrawDesign(design, frame, _, angle)
    local arrow = frame.arrow
    local sprite = arrow and arrow.arr
    if not sprite then return end
    local tex = DesignTexture(arrow)
    if tex:GetTexture() == nil then tex:SetTexture(design.file, nil, nil, "TRILINEAR") end
    local width = arrow:GetWidth() or 0
    if width <= 0 then width = 50 end
    if tex:GetWidth() ~= width then tex:SetSize(width, width) end
    -- Zygor's angle grows counter-clockwise from ahead, as the sheet's frames do.
    local deg = type(angle) == "number" and (angle * 180 / math.pi) % 360 or 0
    local index = math.floor(deg / (360 / design.count) + 0.5) % design.count
    if designFrames[tex] ~= index then
        designFrames[tex] = index
        local col, row = index % design.cols, math.floor(index / design.cols)
        tex:SetTexCoord(col / design.cols, (col + 1) / design.cols, row / design.rows, (row + 1) / design.rows)
    end
    local r, g, b = sprite:GetVertexColor()
    tex:SetVertexColor(r or 1, g or 1, b or 1, 1)
    if not tex:IsShown() then tex:Show() end
    if sprite:GetAlpha() ~= 0 then sprite:SetAlpha(0) end
    local shine = arrow.arrspecular
    if shine and shine:GetAlpha() ~= 0 then shine:SetAlpha(0) end
end

-- Each arrow frame once it exists (Zygor makes it when first needed): our font on its text
-- (Zygor never sets one) and the design hook.
local function Arrows(z)
    local skins = z.Pointer and z.Pointer.ArrowSkins
    if type(skins) ~= "table" then return end
    local design = DESIGNS[Setting("arrowDesign", "questward")]
    for _, skin in pairs(skins) do
        local frame = type(skin) == "table" and skin.frame
        if type(frame) == "table" then
            if fonted[frame] ~= looksGeneration then
                fonted[frame] = looksGeneration
                Refont(frame.title)
                Refont(frame.desc)
            end
            if design and not arrowHooked[frame] and type(frame.ShowTraveling) == "function" then
                arrowHooked[frame] = true
                H.Hook(frame, "ShowTraveling", function(...) DrawDesign(design, ...) end)
            end
        end
    end
end

-- 8. Action buttons -----------------------------------------------------------------------

-- The overlay buttons Zygor draws over its secure action buttons (ActionBar.lua) are plain
-- buttons: square, cropped icons, the HUD border and an accent highlight. The secure buttons
-- and the bar itself are left alone; the bar's backdrop is clear through the style keys.
local function DressAction(overlay)
    if not H.Allowed(overlay) then return end
    local icon = overlay.icon
    if icon and icon.GetTexCoord then
        local left, top, _, _, _, _, right, bottom = icon:GetTexCoord()
        if left == 0 and top == 0 and right == 1 and bottom == 1 then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    end
    local state = actionBorders[overlay]
    if not state then
        state = {host = ns.CreateLayerHost(overlay, 2)}
        state.host:SetAllPoints(overlay)
        actionBorders[overlay] = state
    end
    if state.drawn ~= borderGeneration then
        state.drawn = ns.ApplyConfiguredBorder(state.host, ID, "hud") and borderGeneration or false
        state.host:SetShown(state.drawn and true or false)
    end
    local glow = overlay.GetHighlightTexture and overlay:GetHighlightTexture()
    if glow and highlights[glow] ~= looksGeneration then
        highlights[glow] = looksGeneration
        glow:SetColorTexture(accent[1], accent[2], accent[3], 0.25)
    end
end

local function ActionButtons(z)
    local bar = z.ActionBar
    local pool = type(bar) == "table" and bar.ButtonOverlayPool
    if pool and pool.EnumerateActive then
        for overlay in pool:EnumerateActive() do DressAction(overlay) end
    end
    local frame = type(bar) == "table" and bar.Frame
    if frame and frame.close then DressIcon(frame.close, "fontawesome-xmark") end
end

-- 9. Zygor's map and auction house buttons ------------------------------------------------
-- Hidden on request (Zygor shows each once, when it makes it). Hiding also stops their
-- OnUpdate scripts, which Zygor runs every frame while they show.

local function HideOnShow(frame) if hiddenByUs[frame] then frame:Hide() end end

local function SyncHidden(frame, hide)
    if not H.Allowed(frame) then return end
    if hide then
        hiddenByUs[frame] = true
        H.Script(frame, "OnShow", HideOnShow)
        if frame:IsShown() then frame:Hide() end
    elseif hiddenByUs[frame] then
        hiddenByUs[frame] = nil
        frame:Show()
    end
end

local function MapButton(z)
    SyncHidden(rawget(_G, "ZygorWorldMapMenu") or Field(z.MapCoords, "MapButtonFrame"), Setting("hideMapButton", true))
end

local function AuctionButton(z)
    SyncHidden(Field(Field(z.Gold, "Appraiser"), "AuctionButtonFrame"), Setting("hideAuctionButton", true))
end

-- 10. WoW's quest tracker -----------------------------------------------------------------
-- Hidden while the guide viewer shows, on request (our checkbox left of Zygor's share button, or
-- the TRACKER setting). With EllesmereUI Quest Tracker, through its suppression call: it hides
-- whichever tracker it draws and handles combat. Without it, Blizzard's ObjectiveTrackerFrame:
-- Edit Mode makes its Hide and Show protected in combat, so it changes only out of combat (held
-- until combat ends) and never when explicitly protected. Runtime only: nothing is saved.

local SUPPRESS_KEY = "EUIAdditionalSkinning.Zygor"
local QUEST_GAP = 5 -- Zygor's own gap between toolbar buttons (ViewerFrame.xml)
local QUEST_SIZE = 16

local function BlizzardTracker()
    local frame = rawget(_G, "ObjectiveTrackerFrame")
    if type(frame) ~= "table" or type(frame.Hide) ~= "function" then return nil end
    local ok, forbidden = pcall(frame.IsForbidden, frame)
    if not ok or forbidden then return nil end
    local okProtected, _, explicit = pcall(frame.IsProtected, frame)
    if not okProtected or explicit then return nil end
    return frame
end

-- Blizzard shows its tracker again on its own (Edit Mode, quest updates): hide it again.
local function KeepHidden(frame)
    if quest.hidden ~= "blizzard" or not ns.IsEnabled(C.module) then return end
    if InCombatLockdown() then
        C.Defer("questTracker", C.refresh)
    else
        frame:Hide()
    end
end

local function HideBlizzard(frame, hide)
    if InCombatLockdown() then
        C.Defer("questTracker", C.refresh)
        return
    end
    if hide then
        if not quest.hooked then
            quest.hooked = true
            frame:HookScript("OnShow", KeepHidden)
        end
        quest.hidden = "blizzard"
        if frame:IsShown() then frame:Hide() end
    else
        quest.hidden = nil
        if not frame:IsShown() then frame:Show() end
    end
end

local function SyncQuestTracker(hide)
    if (quest.hidden ~= nil) == hide then return end
    if quest.hidden ~= "blizzard" and ns.EUI.SetQuestTrackerSuppressed(SUPPRESS_KEY, hide) then
        quest.hidden = hide and "eui" or nil
        return
    end
    local frame = BlizzardTracker()
    if frame then HideBlizzard(frame, hide) end
end

local function QuestCheckClick(check)
    ns.SetSkinSetting(ID, "hideQuestTracker", check:GetChecked() and true or false, false)
    Refresh()
end

local function QuestCheckEnter(check)
    GameTooltip:SetOwner(check, "ANCHOR_TOP")
    GameTooltip:SetText("Hide Quest Tracker")
    GameTooltip:AddLine("Hide WoW's quest tracker while the guide viewer shows.", 1, 1, 1, true)
    GameTooltip:Show()
end

local function QuestCheckLeave() GameTooltip:Hide() end

-- Our checkbox on Zygor's toolbar, left of its share button.
local function QuestCheck(z)
    if quest.check then return quest.check end
    local toolbar = Field(Field(z.Frame, "Border"), "Toolbar")
    local share = Field(toolbar, "GuideShareButton")
    if not (H.Allowed(toolbar) and H.Allowed(share)) then return nil end
    local check = CreateFrame("CheckButton", nil, toolbar, "UICheckButtonTemplate")
    ns.OwnFrames[check] = true
    check:SetSize(QUEST_SIZE, QUEST_SIZE)
    check:SetPoint("RIGHT", share, "LEFT", -QUEST_GAP, 0)
    S.Checkbox(check)
    check:HookScript("OnClick", QuestCheckClick)
    check:HookScript("OnEnter", QuestCheckEnter)
    check:HookScript("OnLeave", QuestCheckLeave)
    quest.check = check
    return check
end

local function QuestTracker(z)
    local on = Setting("hideQuestTracker", false)
    local check = QuestCheck(z)
    if check and (check:GetChecked() and true or false) ~= on then check:SetChecked(on) end
    SyncQuestTracker(on and ns.IsVisible(z.Frame))
end

-- 11. Passes and install ------------------------------------------------------------------

local function Pass()
    local z = Zygor()
    if not z then return end
    Patch(z, true)
    Tracker(z)
    windows.dress(z)
    Arrows(z)
    ActionButtons(z)
    MapButton(z)
    AuctionButton(z)
    QuestTracker(z)
end

local function Install(ctx)
    C, S, H = ctx, ctx.S, ctx.H
    local z = Zygor()
    windows.patch, windows.repaint, windows.dress = ns.ZygorWindows(ctx, z, DressIcon)
    -- Before Zygor draws its first steps and makes its arrow.
    Patch(z, z.CurrentSkinStyle ~= nil)
    local function Message(_, message)
        if not ns.IsEnabled(ctx.module) then return end
        -- SKIN_UPDATED comes before Zygor repaints with a (maybe new) style table.
        if message == "SKIN_UPDATED" then H.Safe(Patch, z, false) end
        ctx.refresh()
    end
    -- ZGV_FRAME_VISIBILITY: the viewer showed or hid (its OnShow / OnHide), for the quest tracker.
    for _, message in ipairs({"SKIN_UPDATED", "GUIDE_CHANGED", "ZGV_GUIDE_LOADED", "ZGV_STEP_CHANGED", "WINDOW_SHOWN",
        "ZGV_FRAME_VISIBILITY"}) do
        z:AddMessageHandler(message, Message)
    end
    -- Zygor sets step-line colours on every redraw and sends no message: rows are dressed right
    -- after, before the frame is drawn; the rest follows in the coalesced pass. Zygor's redraw
    -- returns at once while the viewer is hidden, and so does this (its show queues a pass).
    H.Hook(z, "DoUpdateFrame", function(self)
        if not ns.IsVisible(self.Frame) then return end
        DressLines(self); ctx.refresh()
    end)
    H.Hook(z.ActionBar, "ReanchorButtons", ctx.refresh)
    H.Hook(z.MapCoords, "SetupMapButtons", ctx.refresh)
    H.Hook(Field(z.Gold, "Appraiser"), "MakeOptionsButton", ctx.refresh)
    ns.OnBorderStyleChanged(function(targetId, _, kind)
        if not ns.IsEnabled(ctx.module) or (targetId and targetId ~= ID) or (kind and kind ~= "hud") then return end
        borderGeneration = borderGeneration + 1
        ctx.refresh()
    end)
end

-- Zygor's viewer, arrow and overlay buttons are not protected: passes run in combat too.
local function DefineSkin()
    ns.SkinModule(ID, {
        label = "Zygor Guides Viewer",
        available = function() return Zygor() ~= nil end,
        runInCombat = true,
        install = Install,
        refresh = Pass,
    })
end

-- Runs once ZygorGuidesViewerForever is enabled and loaded (Catalog.lua lists it).
ns.DefineSkin(ID, DefineSkin)
