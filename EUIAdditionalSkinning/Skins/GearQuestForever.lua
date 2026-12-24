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
-- Built on first use (1.4.8 adds the last four: Log.lua language and gear-sources menus, the copy-name
-- box, Orders.lua's order notice); each is walked when shown.
local POPUPS = {"GearQuestObtainToast", "GearQuestUpgradeBar", "GearQuestPortraitGuide", "GearQuestCustomSpecPanel",
    "GearQuestLanguageMenu", "GearQuestUnitGearSourcesMenu", "GearQuestCopyName", "GearQuestOrderNotice"}
-- GearQuest.Log functions after which the window may have new parts (name patterns).
local PATTERNS = {"^Show", "^Select", "^Refresh", "^Build", "^Create", "^Toggle", "^Layout", "^Render", "^Populate",
    "^Update", "^Ensure", "^Open", "^Set"}
local SKIP = {"Tooltip", "Mouse", "Scroll", "Hover", "Pulse"}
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

-- Installs the hooks, tracker and arrow once and returns the full pass.
local function Install(Ctx)
    local S, H, module = Ctx.S, Ctx.H, Ctx.module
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
        local function ApplyLogBorder()
            if not (frame and H.Allowed(frame)) then return end
            local mode = ns.ResolvedBorderMode and ns.ResolvedBorderMode(ID, "window") or "blizzWin"
            local nativeHost = ns.NativeWindowBorder and ns.NativeWindowBorder(frame)
            if mode == "off" then
                if frame.gqManualHost and frame.gqManualHost.Hide then frame.gqManualHost:Hide() end
                if nativeHost and nativeHost.Hide then nativeHost:Hide() end
                if frame.gqFallbackHost and frame.gqFallbackHost.Hide then frame.gqFallbackHost:Hide() end
                for i = 1, 4 do flat.edges[i]:Hide() end
                return
            end
            if mode == "manual" and ns.ApplyConfiguredBorder then
                if nativeHost and nativeHost.Hide then nativeHost:Hide() end
                if frame.gqFallbackHost and frame.gqFallbackHost.Hide then frame.gqFallbackHost:Hide() end
                if frame.gqManualHost == nil then
                    local host = ns.CreateLayerHost and ns.CreateLayerHost(frame, 6) or CreateFrame("Frame", nil, frame)
                    if host.SetAllPoints then host:SetAllPoints(frame) end
                    ns.OwnFrames[host] = true
                    frame.gqManualHost = host
                end
                if frame.gqManualHost then
                    if frame.gqManualHost.Show then frame.gqManualHost:Show() end
                    ns.ApplyConfiguredBorder(frame.gqManualHost, ID, "window")
                end
                for i = 1, 4 do flat.edges[i]:Hide() end
                return
            end
            if frame.gqManualHost and frame.gqManualHost.Hide then frame.gqManualHost:Hide() end
            if nativeHost and nativeHost.Show then nativeHost:Show() end
            if ns.EUI.HasWindowBorders() and ns.EUI.AtlasBorder(frame) then
                local host = ns.NativeWindowBorder and ns.NativeWindowBorder(frame)
                if host then ns.OwnFrames[host] = true end
                for i = 1, 4 do flat.edges[i]:Hide() end
            elseif frame.gqFallbackHost then
                frame.gqFallbackHost:Show()
                for i = 1, 4 do flat.edges[i]:Hide() end
            elseif type(S.Shell) == "function" then
                local borderHost = CreateFrame("Frame", nil, frame)
                borderHost:SetAllPoints(frame)
                borderHost:EnableMouse(false)
                borderHost:SetFrameLevel((frame:GetFrameLevel() or 1) + 6)
                ns.OwnFrames[borderHost] = true
                frame.gqFallbackHost = borderHost
                if pcall(S.Shell, borderHost, {noTopBar = true}) then
                    for _, r in ipairs(H.Regions(borderHost)) do
                        if r.GetObjectType and r:GetObjectType() == "Texture" and r.GetDrawLayer and r:GetDrawLayer() == "BACKGROUND" then
                            r:SetAlpha(0)
                        end
                    end
                    local host = ns.NativeWindowBorder and ns.NativeWindowBorder(borderHost)
                    if host then ns.OwnFrames[host] = true end
                    for i = 1, 4 do flat.edges[i]:Hide() end
                else
                    borderHost:Hide()
                end
            end
        end
        ApplyLogBorder()
        if ns.OnBorderStyleChanged and not frame.gqBorderWatched then
            frame.gqBorderWatched = true
            ns.OnBorderStyleChanged(function(targetId, _, kind)
                if (not targetId or targetId == ID) and (not kind or kind == "window") and ns.IsEnabled(module) then
                    ApplyLogBorder()
                end
            end)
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

    local queued, QueuePass = false
    local popupHooked = {}
    local function HookPopupList(list)
        for _, name in ipairs(list) do
            local frame = Global(name)
            if not popupHooked[name] and frame and frame.HookScript then
                popupHooked[name] = true
                frame:HookScript("OnShow", QueuePass)
            end
        end
    end
    local function HookPopups()
        HookPopupList(POPUPS)
        HookPopupList(LOG_PANELS)
    end

    local Pass = Guard(function()
        HookPopups()
        WindowPass()
        PopupPass()
    end)
    -- One pass on the next frame, however many hooked methods ran in this one. GearQuest's staged
    -- builds (rank-list warm-up, focus zone) end in a single Refresh, so no longer wait is needed.
    -- queued is cleared outside Guard, which skips the pass while the skin is off.
    local function RunPass()
        queued = false
        Pass()
    end
    QueuePass = function()
        if queued then return end
        queued = true
        C_Timer.After(0, RunPass)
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

    local function WatchWindow(frame)
        frame:HookScript("OnShow", QueuePass)
        HookPopups()
    end

    -- The tracker in the look of the EllesmereUI quest tracker: background, title in the accent with
    -- a divider, hunt names and descriptions in the tracker's fonts and colours, flat check boxes.
    local deco -- {bg, divider, border} on the tracker frame
    local relayout = false

    local function SyncTrackerBorder()
        if not (deco and deco.border) then return end
        if ns.HasConfiguredBorder and ns.HasConfiguredBorder(ID, "hud") and ns.ApplyConfiguredBorder then
            deco.border:Show()
            ns.ApplyConfiguredBorder(deco.border, ID, "hud")
        else
            deco.border:Hide()
        end
    end

    local function Decor(frame, title)
        if not deco then
            deco = {}
            deco.bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
            deco.bg:SetPoint("TOPLEFT", frame, "TOPLEFT", -6, 4)
            deco.bg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 4, -4)
            deco.divider = frame:CreateTexture(nil, "ARTWORK")
            deco.divider:SetHeight(ns.PixelLine(deco.divider))
            deco.border = CreateFrame("Frame", nil, frame)
            deco.border:SetAllPoints(deco.bg)
            deco.border:EnableMouse(false)
            deco.border:SetFrameLevel((frame:GetFrameLevel() or 1) + 6)
            ns.OwnFrames[deco.border] = true
            if ns.OnBorderStyleChanged then
                ns.OnBorderStyleChanged(function(targetId, _, kind)
                    if (not targetId or targetId == ID) and (not kind or kind == "hud") and ns.IsEnabled(module) then
                        SyncTrackerBorder()
                    end
                end)
            end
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
            SyncTrackerBorder()
        end
        local collapse = tracker.collapseBtn
        if collapse and collapse.GetNormalTexture then Track.Tint(collapse:GetNormalTexture(), r, g, b) end
        for _, row in ipairs(tracker.entryRows or {}) do
            changed = StyleRow(row, font, titleSize, lineSize) or changed
        end
        -- GearQuest measured the rows with the old font: lay them out once more (our hook skips that pass).
        -- Exception to post-hooks only: see docs/skins/GearQuestForever.md "Tracker relayout".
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
    -- Event/hook-driven discovery for popups and dialogs.
    for _, key in ipairs({"Toast", "Popup", "PortraitGuide", "CustomSpec"}) do HookTable(gq[key]) end
    HookPopups()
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
    end
    -- The guide arrow (GearQuest/Arrow.lua).
    arrow = ns.GearQuestArrow(K, Guard)
    arrow.Enable()

    hooksecurefunc(ns, "RefreshButtonStyle", function(targetId)
        if targetId == nil or targetId == ID then K.RefreshButtons() end
    end)

    return function()
        K.RefreshTheme()
        QueuePass()
        restyleTracker()
        RefreshArrow()
    end
end

-- GearQuest's window and tracker are not protected; passes run in combat as before.
local function DefineSkin()
    local pass
    ns.SkinModule(ID, {
        label = "GearQuest Forever",
        available = function()
            local gq = GQ()
            return gq ~= nil and gq.Log ~= nil
        end,
        runInCombat = true,
        install = function(Ctx) pass = Install(Ctx) end,
        refresh = function() if pass then pass() end end,
    })
end
-- Runs once GearQuest Forever is enabled and loaded (Catalog.lua lists it).
ns.DefineSkin(ID, DefineSkin)
