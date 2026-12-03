local ADDON, ns = ...
-- GearQuest Forever, ported from BeautifulSkins_Extras (Modules/GearQuestWindow.lua and
-- GearQuestTracker.lua; the arrow in GearQuest/Arrow.lua). Portions Copyright (c) 2026 HeartOfD2,
-- MIT License; the full notice is in GearQuest/Kit.lua. Notes: docs/skins/GearQuestForever.md.
local ID = "GearQuestForever"
local restyleTracker, arrow -- set once the skin is installed

local function RefreshArrow()
    if arrow then arrow.Refresh() end
end

ns.RegisterSkinSettings(ID, {
    {section = "WINDOW", settings = {
        {key = "hidePortrait", type = "toggle", label = "Hide Portrait", default = true,
            tooltip = "Hide GearQuest's portrait in the window's top-left corner.", reload = true},
    }},
    {section = "TRACKER", settings = {
        {key = "trackerBackground", type = "slider", label = "Background Opacity", default = 60,
            min = 0, max = 100, step = 5, tooltip = "Opacity of the tracker's background, 0 to 100 %.",
            apply = function() if restyleTracker then restyleTracker() end end},
    }},
    {section = "ARROW", settings = {
        {key = "arrowStyle", type = "dropdown", label = "Arrow Style", default = "CHEVRON",
            values = {CHEVRON = "Chevron", RING = "Ring", PILL = "Pill", CLASSIC = "Classic"},
            order = {"CHEVRON", "RING", "PILL", "CLASSIC"}, tooltip = "The look of the guide arrow.", apply = RefreshArrow},
        {key = "arrowColor", type = "dropdown", label = "Arrow Color", default = "ACCENT",
            values = {ACCENT = "Accent", DIRECTION = "By Direction"}, order = {"ACCENT", "DIRECTION"},
            tooltip = "Accent colour, or green, yellow and red by how far you must turn.", apply = RefreshArrow},
        {key = "arrowScale", type = "slider", label = "Arrow Size", default = 80, min = 50, max = 200, step = 5,
            tooltip = "Size of the arrow, 50 to 200 %.", apply = RefreshArrow},
        {key = "arrowUnit", type = "dropdown", label = "Distance Unit", default = "yd",
            values = {yd = "Yards", m = "Meters"}, order = {"yd", "m"}, tooltip = "Unit of the distance under the arrow.",
            apply = RefreshArrow},
        {key = "arrowDistance", type = "toggle", label = "Show Distance", default = true,
            tooltip = "Show the distance under the arrow.", apply = RefreshArrow},
        {key = "arrowName", type = "toggle", label = "Show Name", default = true,
            tooltip = "Show the hunt's name under the arrow.", apply = RefreshArrow},
        {key = "arrowFree", type = "toggle", label = "Free Arrow", default = false,
            tooltip = "Put the arrow on its own frame instead of above GearQuest's tracker.", apply = RefreshArrow},
        {key = "arrowLocked", type = "toggle", label = "Lock Free Arrow", default = true,
            tooltip = "Turn off to drag the free arrow; it lets clicks through while locked.", apply = RefreshArrow},
        {type = "button", label = "Reset Arrow Position",
            onClick = function() if arrow then arrow.ResetPosition() end end},
    }},
}, {reload = true})

local LOG_FRAME = "GearQuestLogFrame"
local LOG_PANELS = {"GearQuestSlotRankPanel", "GearQuestSimulateDialog", "GearQuestSourceFilterMenu"}
local POPUPS = {"GearQuestObtainToast", "GearQuestUpgradeBar", "GearQuestPortraitGuide", "GearQuestCustomSpecPanel"}
-- GearQuest.Log functions after which the window may have new parts (name patterns).
local PATTERNS = {"^Show", "^Select", "^Refresh", "^Build", "^Create", "^Toggle", "^Layout", "^Render", "^Populate",
    "^Update", "^Ensure", "^Open", "^Set"}
local SKIP = {"Tooltip", "Mouse", "Scroll", "Hover", "Pulse"}
local PASS_DELAY = 0.1
-- While the window is open a pass also runs twice a second: GearQuest rebuilds tabs and pages from
-- local functions no hook can reach. Already skinned parts are skipped.
local WATCH_EVERY = 0.5
local POPUP_TRIES, POPUP_EVERY = 30, 2
-- GearQuest keeps its decoration in fields of the frame it decorates.
local FILL_FIELDS = {"blackBg", "gqFill", "gqOpenCover"}
local EDGE_FIELDS = {"gqBorderTop", "gqBorderBottom", "gqBorderLeft", "gqBorderRight",
    "gqEdgeTop", "gqEdgeBottom", "gqEdgeLeft", "gqEdgeRight"}
-- The side tabs (our addition): 3px further right and one strata under the window, so their
-- overlap sits behind it.
local SIDE_TABS_SHIFT = 3
local STRATA_BELOW = {TOOLTIP = "FULLSCREEN_DIALOG", FULLSCREEN_DIALOG = "FULLSCREEN", FULLSCREEN = "DIALOG",
    DIALOG = "HIGH", HIGH = "MEDIUM", MEDIUM = "LOW", LOW = "BACKGROUND"}

local function GQ()
    local gq = rawget(_G, "GearQuest")
    return type(gq) == "table" and gq or nil
end

local function Global(name)
    local f = rawget(_G, name)
    return type(f) == "table" and f.GetObjectType and f or nil
end

local function DefineSkin()
ns.RegisterModule(ID, "GearQuest Forever", function()
    local gq = GQ()
    return gq ~= nil and gq.Log ~= nil
end, function(S, module)
    local H = ns.CreateSkinHelper(S, module)
    local K = ns.GearQuestKit(S, H, ID)
    local Skin, C, T, Track = K.Skin, K.Colors, K.T, K.Track

    local function Guard(fn)
        return function(...)
            if not ns.IsEnabled(module) then return end
            local ok, problem = pcall(fn, ...)
            if not ok then geterrorhandler()(ADDON .. " / GearQuest Forever: " .. tostring(problem)) end
        end
    end

    -- Textures GearQuest loads from its own files: parchment becomes a dark fill, the speech-bubble tail goes.
    local function TextureRule(tex)
        if Skin.done[tex] then return end
        Skin.done[tex] = "seen" -- looked at once; GearQuest sets these files when it creates the texture
        local file = tex.GetTexture and tex:GetTexture()
        if type(file) ~= "string" then return end
        local lower = file:lower()
        if lower:find("parchment", 1, true) then
            Skin.Solid(tex, C.inset, 1)
        elseif lower:find("tail", 1, true) and lower:find("gearquest", 1, true) then
            Skin.Hide(tex)
        end
    end

    local function FieldRules(frame)
        local parchment = T(frame.gqParchment)
        if parchment and Skin.done[parchment] ~= "solid" then Skin.Solid(parchment, C.inset, 1) end
        for _, key in ipairs(FILL_FIELDS) do Skin.Fill(T(frame[key])) end
        for _, key in ipairs(EDGE_FIELDS) do
            local edge = T(frame[key])
            if edge and Skin.done[edge] ~= "solid" then Skin.Solid(edge, C.border, 1) end
        end
        local icon = T(frame.gqIcon)
        if icon and Skin.done[icon] ~= "icon" and icon.SetDesaturated then
            Skin.done[icon] = "icon"
            icon:SetDesaturated(true)
        end
    end

    local function Visit(object, kind)
        if kind == "Texture" then
            TextureRule(object)
        elseif kind ~= "FontString" then
            FieldRules(object)
            Skin.Auto(object, kind)
        else
            Skin.Auto(object, kind)
        end
    end

    local function WalkIfShown(frame)
        if frame and frame:IsShown() then Skin.Walk(frame, Visit) end
    end

    local chromeDone = false

    -- The window's own chrome, once: no metal frame, no portrait, flat background, title in our font.
    local function Chrome(frame)
        if chromeDone then return end
        chromeDone = true
        Skin.Hide(T(frame.NineSlice))
        Skin.Hide(T(frame.gqOuterBorder))
        for _, key in ipairs({"Bg", "TitleBg", "TopTileStreaks"}) do Skin.Hide(T(frame[key])) end
        if ns.SkinSetting(ID, "hidePortrait", true) then
            Skin.Hide(T(frame.gqPortraitHolder))
            Skin.Hide(T(frame.PortraitContainer))
            Skin.Hide(T(frame.portrait))
        end
        local flat = Skin.Flat(frame, C.panel, C.panelAlpha)
        -- EllesmereUI's window border (our addition): it replaces their 1px black window edge.
        local engine = ns.GetNativeWindowEngine()
        if engine and type(engine.AtlasBorder) == "function" and pcall(engine.AtlasBorder, frame) then
            local host = ns.NativeWindowBorder(frame)
            if host then
                ns.OwnFrames[host] = true
                for i = 1, 4 do flat.edges[i]:Hide() end
            end
        end
        Skin.Solid(T(frame.blackBg), C.panel, C.panelAlpha)
        for _, inset in ipairs({T(frame.listInset) or false, T(frame.detailBg) or false}) do
            if inset then
                Skin.Solid(T(inset.blackBg), C.inset, 1)
                Skin.Solid(T(inset.gqParchment), C.inset, 1)
            end
        end
        local container = T(frame.TitleContainer)
        local title = container and T(container.TitleText) or T(frame.TitleText)
        if title then
            K.KeepSizeFont(title)
            Skin.Text(title)
        end
        local close = T(frame.CloseButton) or Global(LOG_FRAME .. "CloseButton")
        if close then Skin.Close(close) end
    end

    local function WindowPass()
        local frame = Global(LOG_FRAME)
        if not (frame and frame:IsShown()) then return end
        Chrome(frame)
        Skin.Walk(frame, Visit)
        for _, name in ipairs(LOG_PANELS) do WalkIfShown(Global(name)) end
    end

    local function PopupPass()
        for _, name in ipairs(POPUPS) do WalkIfShown(Global(name)) end
    end

    local queued = false
    local Pass = Guard(function()
        queued = false
        WindowPass()
        PopupPass()
    end)
    local function QueuePass()
        if queued then return end
        queued = true
        C_Timer.After(PASS_DELAY, Pass)
    end

    local function Wanted(name)
        if type(name) ~= "string" then return false end
        for _, skip in ipairs(SKIP) do
            if name:find(skip, 1, true) then return false end
        end
        for _, pattern in ipairs(PATTERNS) do
            if name:find(pattern) then return true end
        end
        return false
    end

    -- Post-hooks on the building and refreshing functions of a GearQuest table (e.g. GearQuest.Log).
    local function HookTable(tbl)
        if type(tbl) ~= "table" then return end
        local names = {}
        for key, value in pairs(tbl) do
            if type(value) == "function" and Wanted(key) then names[#names + 1] = key end
        end
        for _, key in ipairs(names) do Skin.Hook(tbl, key, QueuePass) end
    end

    local watchTicker
    local function WatchWindow(frame)
        frame:HookScript("OnShow", function()
            QueuePass()
            if watchTicker then watchTicker:Cancel() end
            -- lint-allow: polling by Angelos: BeautifulSkins' window watch, ported 1:1 as asked
            watchTicker = C_Timer.NewTicker(WATCH_EVERY, QueuePass)
        end)
        frame:HookScript("OnHide", function()
            if watchTicker then watchTicker:Cancel() end
            watchTicker = nil
        end)
    end

    -- Popups appear on their own (an upgrade found, a hunt obtained, the guide speaks): walked when shown.
    local popupHooked = {}
    local function HookPopups()
        for _, name in ipairs(POPUPS) do
            local frame = Global(name)
            if not popupHooked[name] and frame then
                popupHooked[name] = true
                frame:HookScript("OnShow", QueuePass)
            end
        end
    end

    -- The tracker in the look of the EllesmereUI quest tracker: background, title in the accent with
    -- a divider, hunt names and descriptions in the tracker's fonts and colours, flat check boxes.
    local deco -- {bg, divider} on the tracker frame
    local relayout = false

    local function Decor(frame, title)
        if not deco then
            deco = {}
            deco.bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
            deco.bg:SetPoint("TOPLEFT", frame, "TOPLEFT", -6, 4)
            deco.bg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 4, -4)
            deco.divider = frame:CreateTexture(nil, "ARTWORK")
            deco.divider:SetHeight(1)
        end
        deco.divider:ClearAllPoints()
        deco.divider:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
        deco.divider:SetPoint("RIGHT", frame, "RIGHT", -2, 0)
        return deco
    end

    local function StyleRow(row, font, titleSize, lineSize)
        local changed = false
        changed = Track.StyleFont(row.name, titleSize, font) or changed
        changed = Track.StyleFont(row.desc, lineSize, font) or changed
        changed = Track.StyleFont(row.guideLabel, lineSize, font) or changed
        Track.SetColor(row.name, Track.TitleColor())
        Track.SetColor(row.desc, Track.LINE)
        local r, g, b = K.Accent()
        if row.guideLabel then row.guideLabel:SetTextColor(r, g, b) end
        if row.guideCheck then Skin.Check(row.guideCheck) end
        local hl = row.GetHighlightTexture and row:GetHighlightTexture()
        if hl then
            hl:SetColorTexture(r, g, b, 0.10)
            hl:SetAlpha(1)
        end
        return changed
    end

    local function StyleTracker()
        local gq = GQ()
        local tracker = gq and gq.Tracker
        local frame = tracker and tracker.frame
        if not frame then return end
        local font = Track.Font()
        local headerSize, titleSize, lineSize = Track.Sizes()
        local r, g, b = K.Accent()
        local changed = false
        if tracker.title then
            changed = Track.StyleFont(tracker.title, headerSize, font) or changed
            tracker.title:SetTextColor(r, g, b)
            local d = Decor(frame, tracker.title)
            d.divider:SetColorTexture(r, g, b, 1)
            local opacity = K.Clamp(ns.SkinSetting(ID, "trackerBackground", 60), 0, 100, 60) / 100
            local br, bg, bb = Track.BackgroundColor()
            d.bg:SetColorTexture(br, bg, bb, opacity)
            d.bg:SetShown(opacity > 0)
        end
        local collapse = tracker.collapseBtn
        if collapse and collapse.GetNormalTexture then Track.Tint(collapse:GetNormalTexture(), r, g, b) end
        for _, row in ipairs(tracker.entryRows or {}) do
            changed = StyleRow(row, font, titleSize, lineSize) or changed
        end
        -- GearQuest measured the rows with the old font: lay them out once more (our hook skips that pass).
        if changed and not relayout then
            C_Timer.After(0, function()
                relayout = true
                pcall(tracker.Refresh, tracker)
                relayout = false
            end)
        end
    end
    restyleTracker = Guard(StyleTracker)

    -- GearQuest puts the rail on UIParent at the window's strata, 8px over the window, and sets it
    -- again on every page change (LayoutSideTabs) and when it drops the window to MEDIUM.
    local function LowerSideTabs(frame)
        local rail = frame and frame.sideTabRail
        local below = rail and STRATA_BELOW[frame:GetFrameStrata()]
        if below and rail:GetFrameStrata() ~= below then rail:SetFrameStrata(below) end
    end
    local function PlaceSideTabs(frame)
        local rail = frame and frame.sideTabRail
        if not rail then return end
        local point, relative, relativePoint, x, y = rail:GetPoint(1)
        if point and relative == frame and type(x) == "number" then
            rail:SetPoint(point, relative, relativePoint, x + SIDE_TABS_SHIFT, y)
        end
        LowerSideTabs(frame)
    end

    local gq = GQ()
    -- The side tabs, hooked before HookTable (Skin.Hook takes one hook per method).
    if type(gq.Log.LayoutSideTabs) == "function" then
        hooksecurefunc(gq.Log, "LayoutSideTabs", Guard(function(_, frame) PlaceSideTabs(frame) end))
    end
    if type(gq.Log.ReleaseMouseForGameUI) == "function" then
        hooksecurefunc(gq.Log, "ReleaseMouseForGameUI", Guard(function(self) LowerSideTabs(self.frame) end))
    end
    -- The window.
    HookTable(gq.Log)
    local frame = Global(LOG_FRAME)
    if frame then
        PlaceSideTabs(frame)
        WatchWindow(frame)
    elseif type(gq.Log.Init) == "function" then
        local watching = false
        hooksecurefunc(gq.Log, "Init", function()
            local f = Global(LOG_FRAME)
            if f and not watching then
                watching = true
                WatchWindow(f)
            end
        end)
    end
    -- The popups, created the first time they are needed.
    for _, key in ipairs({"Toast", "Popup", "PortraitGuide"}) do HookTable(gq[key]) end
    HookPopups()
    -- lint-allow: polling by Angelos: BeautifulSkins' popup discovery (30 tries), ported 1:1 as asked
    C_Timer.NewTicker(POPUP_EVERY, Guard(HookPopups), POPUP_TRIES)
    -- The tracker.
    if gq.Tracker then
        Skin.Hook(gq.Tracker, "Refresh", Guard(function()
            if not relayout then StyleTracker() end
        end))
        if type(gq.Tracker.UpdateCollapseButton) == "function" then
            Skin.Hook(gq.Tracker, "UpdateCollapseButton", Guard(function(self)
                local btn = self.collapseBtn
                if btn and btn.GetNormalTexture then Track.Tint(btn:GetNormalTexture(), K.Accent()) end
            end))
        end
        StyleTracker()
    end
    -- The guide arrow (GearQuest/Arrow.lua).
    arrow = ns.GearQuestArrow(K, Guard)
    arrow.Enable()
    QueuePass()

    -- The button style is read once: a change offers a reload.
    local buttonStyle = ns.ButtonStyle(ID)
    hooksecurefunc(ns, "RefreshButtonStyle", function(id)
        if (id == nil or id == ID) and ns.ButtonStyle(ID) ~= buttonStyle then
            buttonStyle = ns.ButtonStyle(ID)
            ns.SettingChanged(true, "GearQuest Forever's button style")
        end
    end)

    module.refresh = function()
        QueuePass()
        restyleTracker()
        RefreshArrow()
    end
    if S.OnLooksChanged then S.OnLooksChanged(module.refresh) end
end)
end
-- Runs once GearQuest Forever is enabled and loaded (Catalog.lua lists it).
local register = ns.DefineSkin or ns.RegisterSkinDefinition
if register then register(ID, DefineSkin) else DefineSkin() end
