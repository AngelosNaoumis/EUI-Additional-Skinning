-- Runtime.lua: paints Naowh Forever's flat "Naowh" look with EllesmereUI's theme.
--
-- Naowh Forever builds nearly every frame from a handful of shared parts on its namespace
-- (_G.NaowhForever): the colour palette ns.THEME, ns.Border, ns.Solid, ns.Font, ns.Button and
-- ns.Color. Its modules hold ns.THEME by reference and never keep their own copy of those
-- functions, so the skin only has to:
--   1. repaint the ns.THEME colour tables in place with EllesmereUI's colours,
--   2. wrap ns.ApplyThemeColors so that repaint happens right after Naowh paints its own,
--   3. wrap ns.UIFontPath (EllesmereUI's font), ns.Button (EllesmereUI's softer button edge)
--      and ns.Color (so a live accent change reaches text colour codes too),
-- all before Naowh Forever's modules load. Nothing in Naowh Forever's files is changed.
--
-- Naowh's metal "Forever" look draws Blizzard frame art instead of flat colours, so the skin
-- stays out of its way and asks for the "Naowh" look instead.

local ADDON, A = ...
local NS = A.Naowh
local NAOWH = NS.NAOWH
local NAOWH_COMBAT = NS.NAOWH_COMBAT

-- Border strength is "white at this percent over the background", like EllesmereUI's borders.
-- useShell: EllesmereUI's window backdrop and border on Naowh windows. itemPlates: a dark slot
-- behind Naowh's item buttons, like EllesmereUI's action buttons.
local ITEM_PLATE_ALPHA = 0.85
local PERCENT = 100
-- Naowh's own steps for the derived colours (Core.lua: ACCENT_SOFT_STEP, GREY_STEP).
local ACCENT_SOFT_STEP, GREY_STEP = 0.33, 0.03
local WHITE = { r = 1, g = 1, b = 1 }
local MUTED_TEXT_ALPHA = 0.53

local db, ns
local installed, foreverSkinSeen, painted, naowhFirst
local hooks = {}
-- One table for every button's resting edge, repainted in place so all buttons share it.
local BUTTON_REST = { r = 0.3, g = 0.3, b = 0.3 }

local function Print(text)
    NS:Print(text)
end

local function Report(err)
    NS:Report(err)
end

-------------------------------------------------------------------------------
--  EllesmereUI's colours
-------------------------------------------------------------------------------
local Rgb = NS.Utils.Rgb

-- `over` drawn at alpha `a` on top of `base`, as one solid colour.
local Blend = NS.Utils.Blend

local function Lighten(c, amount)
    return Blend(c, WHITE, amount)
end

local skin -- the public EllesmereUI facade, once dispatched
local windowControls, RefreshAccentBorders
local itemPlates = setmetatable({}, {__mode = "k"})

local function Accent()
    if skin and skin.GetAccentColor then
        local r, g, b = skin.GetAccentColor()
        if r and g and b then return Rgb(r, g, b) end
    end
    return Rgb(12 / 255, 210 / 255, 157 / 255)
end

local function PanelColor()
    local r, g, b = A.PanelColor(skin, 0.06, 0.06, 0.07)
    return Rgb(r, g, b)
end

local function BorderLineColor(edgeStyle)
    if type(edgeStyle) == "table" and (type(edgeStyle.size) ~= "number" or edgeStyle.size > 0)
            and type(edgeStyle.r) == "number" and type(edgeStyle.g) == "number"
            and type(edgeStyle.b) == "number" then
        return { r = edgeStyle.r, g = edgeStyle.g, b = edgeStyle.b }
    end
    return WHITE
end

local function Palette(edgeStyle)
    local bg, accent = PanelColor(), Accent()
    local line = Blend(bg, BorderLineColor(edgeStyle), db.borderAlpha / PERCENT)
    return {
        bg = bg,
        panel = bg,
        line = line,
        fg = WHITE,
        muted = Blend(bg, WHITE, MUTED_TEXT_ALPHA),
        accent = accent,
        accentSoft = Lighten(accent, ACCENT_SOFT_STEP),
        grey = Lighten(line, GREY_STEP),
        buttonRest = Blend(bg, WHITE, db.buttonBorderAlpha / PERCENT),
    }
end

-------------------------------------------------------------------------------
--  Painting Naowh Forever
-------------------------------------------------------------------------------
local function Set(t, c)
    t.r, t.g, t.b = c.r, c.g, c.b
end

local function Skinned()
    return ns and skin and NS.Live() and (not skin.IsEnabled or skin.IsEnabled()) and not ns.foreverSkin
end

-- Blizzard aura containers can hand addon code restricted/forbidden buttons. Reading basic
-- properties may be allowed, but attaching scripts is blocked and produces a visible taint error.
-- These frames must retain Blizzard's own presentation; never attempt to watch or skin them.
local AccessibleFrame = NS.Utils.IsAccessibleFrame

local function Paint()
    if not ns or not skin or not NS.Live() or (skin.IsEnabled and not skin.IsEnabled()) then return end
    if ns.foreverSkin then
        foreverSkinSeen = true
        return
    end
    if not db.useColors then return end
    local colours = Palette(EdgeStyle and EdgeStyle() or nil)
    local accent = ns.THEME.accent
    local accentChanged = accent and (accent.r ~= colours.accent.r or accent.g ~= colours.accent.g or accent.b ~= colours.accent.b)
    for key, c in pairs(colours) do
        local t = ns.THEME[key]
        if type(t) == "table" then Set(t, c) end
    end
    Set(BUTTON_REST, colours.buttonRest)
    windowControls.RefreshPalette(ns.THEME)
    if accentChanged and RefreshAccentBorders then RefreshAccentBorders() end
    for plate, color in pairs(itemPlates) do
        local bg = colours.bg
        if color.r ~= bg.r or color.g ~= bg.g or color.b ~= bg.b then
            plate:SetColorTexture(bg.r, bg.g, bg.b, ITEM_PLATE_ALPHA)
            Set(color, bg)
        end
    end
    painted = true
end

-------------------------------------------------------------------------------
--  Windows: EllesmereUI's own window shell, through its public skinning API
--  (EllesmereUI.RegisterSkin, EllesmereUI/SKINNING_API.md). That is the same
--  backdrop and border its Friends window and other skinned windows wear.
--
--  S.Shell fades every texture on the frame it is given, and EllesmereUI fades
--  them again whenever its window styles refresh. Naowh draws content straight
--  onto its windows, so the shell goes on a bare frame of our own laid over the
--  window at the window's frame level: at equal levels regions interleave by
--  draw layer, so the shell's BACKGROUND art sits under Naowh's content.
--  (Naowh's own character panel uses the same trick for its backdrop.)
-------------------------------------------------------------------------------
local MIN_W, MIN_H = 160, 100
local SIZE_SLACK = 2
local outlines = setmetatable({}, { __mode = "k" }) -- frame -> its black outline (ns.Border result)
local seen = setmetatable({}, { __mode = "k" })     -- frame -> true once watched
local shelled = setmetatable({}, { __mode = "k" })  -- frame -> shell host
-- Our state about Naowh's frames, kept here rather than as fields on them.
local marks = {
    alpha = setmetatable({}, { __mode = "k" }),  -- window -> the backdrop alpha Naowh last painted
    mirror = setmetatable({}, { __mode = "k" }), -- Naowh edge -> true once its SetColor is mirrored
    hull = setmetatable({}, { __mode = "k" }),   -- cast bar -> its shared border hull
    groups = setmetatable({}, { __mode = "k" }), -- top bar -> true once its groups are bordered
    gcd = setmetatable({}, { __mode = "k" }),    -- GCD frame -> true once watched
    plate = setmetatable({}, { __mode = "k" }),  -- item button -> its plate texture
}
local shellCount = 0
local function CreateShellHost(frame)
    local host = CreateFrame("Frame", nil, frame)
    host:SetAllPoints(frame)
    host:EnableMouse(false)
    local function Level() host:SetFrameLevel(frame:GetFrameLevel()) end
    Level()
    hooksecurefunc(frame, "SetFrameLevel", Level)
    A.OwnFrames[host] = true
    return host
end

local nativeBackdrops = NS.CreateWindowBackdrops(function() return NS.Live() and Skinned() end, CreateShellHost)
windowControls = NS.CreateWindowControls(function()
    if db.useShell and Skinned() then
        return skin
    end
end)
-- Why frames were passed over, for /easnf debug.
local stats = { watched = 0, notTop = 0, small = 0, waiting = 0 }
local lastError
local evaluatePending = setmetatable({}, { __mode = "k" })
-- HUD elements (built by Shared.Parts.HudBackdrop, Shared.Parts.Panel HUD trackers/cards, alerts, restock).
-- HudBackdrop outlines them with the same black edge as a window, so a large one on UIParent
-- looked like a window and got a shell (a background its own mode may not have).
local hudFrames = setmetatable({}, { __mode = "k" })
local hudPanels = setmetatable({}, { __mode = "k" })
local Evaluate, Edge, SyncShown

-- A window: a frame on UIParent, or one laid exactly over a frame on UIParent (Naowh's
-- character panel hangs its backdrop on such a frame). Cards and bars inside windows are not.
local function TopLevel(frame, w, h)
    local parent = frame:GetParent()
    if parent == nil or parent == UIParent then return true end
    if parent:GetParent() ~= UIParent then return false end
    local pw, ph = parent:GetSize()
    return math.abs(pw - w) <= SIZE_SLACK and math.abs(ph - h) <= SIZE_SLACK
end

-- Naowh's own full-size background fills on the frame itself (the flat fill, or the backdrop's
-- gradient) would cover the shell's art, so they go see-through. Child frames are left alone.
local function FadeBackgroundRegions(w, h, ...)
    for index = 1, select("#", ...) do
        local region = select(index, ...)
        if region:GetObjectType() == "Texture" and region:GetDrawLayer() == "BACKGROUND" then
            local rw, rh = region:GetSize()
            if math.abs(rw - w) <= SIZE_SLACK and math.abs(rh - h) <= SIZE_SLACK then region:SetAlpha(0) end
        end
    end
end

local function FadeOwnBackground(frame, w, h)
    FadeBackgroundRegions(w, h, frame:GetRegions())
end

-- Naowh's profession logo ends at y=31 and the skill bar/cards begin at y=40.
local PROFESSION_HEADER_HEIGHT = 36
local OPTIONS_HEADER_HEIGHT = 64
local MODULE_HEADER_HEIGHT = 76
local BRANDED_FOOTERS = {
    scrapListWindow = true,
    shoppingListWindow = true,
    instanceTrackerWindow = true,
    marketWindow = true,
    trainingWindow = true,
}

local function Shell(frame, w, h)
    local host = CreateShellHost(frame)
    local professions = frame == _G.NaowhForeverProfessions
    NS.PaintWindowShell(skin, host, not db.windowBorders,
        professions and PROFESSION_HEADER_HEIGHT)
    shelled[frame] = host
    shellCount = shellCount + 1
    FadeOwnBackground(frame, w, h)
    if professions then windowControls.Profession(frame) end
    if marks.alpha[frame] then host:SetAlpha(marks.alpha[frame]) end
end

local function Evaluate(frame)
    if shelled[frame] or not Skinned() then return end
    if nativeBackdrops.Has(frame) then
        seen[frame] = "skip"
        return
    end
    -- A HUD element is never a window, however large: its background follows Naowh's own
    -- background mode, and its border comes from the HUD hook (HookFrames).
    if hudFrames[frame] then
        seen[frame] = "skip"
        return
    end
    local w, h = frame:GetSize()
    -- Still being built or too small to be a window: look again the next time it shows.
    if w < MIN_W or h < MIN_H then
        stats.small = stats.small + 1
        -- Too small for a window: a bar or readout on the screen (the XP bar), so it gets the edge.
        if w > 0 and outlines[frame] and frame:GetParent() == UIParent then
            if Edge(frame) then seen[frame] = "skip" end
        end
        return
    end
    if not db.useShell then return end
    if not skin or (skin.IsEnabled and not skin.IsEnabled()) then
        stats.waiting = stats.waiting + 1
        return
    end
    if not TopLevel(frame, w, h) then
        seen[frame] = "skip"
        stats.notTop = stats.notTop + 1
        return
    end
    local ok, err = pcall(Shell, frame, w, h)
    if not ok then
        lastError = tostring(err)
        Report(err)
    end
end

local function EvaluateLater(frame)
    if evaluatePending[frame] then return end
    evaluatePending[frame] = true
    C_Timer.After(0, function()
        evaluatePending[frame] = nil
        if frame:IsVisible() then Evaluate(frame) end
    end)
end

local function WatchedWindowShown(self)
    if not shelled[self] and seen[self] ~= "skip" then EvaluateLater(self) end
end

local function Watch(frame)
    if not frame or seen[frame] or nativeBackdrops.Has(frame) or not frame.HookScript then return end
    seen[frame] = true
    stats.watched = stats.watched + 1
    frame:HookScript("OnShow", WatchedWindowShown)
    EvaluateLater(frame)
end

local function OnSkin(S)
    skin = S
    nativeBackdrops.Attach(S)
    Paint()
    if db.useColors and S.OnLooksChanged then S.OnLooksChanged(Paint) end
    for frame, state in pairs(seen) do
        if state ~= "skip" and frame:IsVisible() then Evaluate(frame) end
    end
end

-------------------------------------------------------------------------------
--  HUD Edges: EllesmereUI's HUD border on Naowh's item buttons, HUD elements and bars.
--  Follows Default HUD Border or Naowh Forever's per-skin HUD Border override.
-------------------------------------------------------------------------------
local edged = setmetatable({}, { __mode = "k" })
local edgeQueue = setmetatable({}, { __mode = "k" })
local edgeCount = 0
local edgesReady = false
local SOLID = "solid"
local edgeStyleCache

local function EdgeStyle()
    if edgeStyleCache then return edgeStyleCache end
    local style = A.GetConfiguredBorderStyle and A.GetConfiguredBorderStyle("NaowhForever", "hud")
    if not style then
        if A.HasConfiguredBorder and not A.HasConfiguredBorder("NaowhForever", "hud") then
            style = {size = 0, texture = SOLID, r = 0, g = 0, b = 0, a = 0}
        elseif A.GetWindowBorderStyle then
            style = A.GetWindowBorderStyle()
        else
            style = {size = 0, texture = SOLID, r = 1, g = 1, b = 1, a = 1}
        end
    end
    if edgesReady then edgeStyleCache = style end
    return style
end

-- EllesmereUI draws a textured border at its frame's own level, so a status bar, cooldown or icon
-- on a child frame covers it. The border goes one level above the highest child instead.
local CHILD_DEPTH, LEVEL_CAP = 3, 9000
local ours = A.OwnFrames -- our border frames, left out of the level search and every skin
local applied = setmetatable({}, { __mode = "k" }) -- frame -> custom border is tracked (also across style changes)
local refreshCastBar
local tints = setmetatable({}, { __mode = "k" })   -- frame -> colour Naowh last gave its own edge
local SyncShown

local clipHosts = setmetatable({}, { __mode = "k" }) -- clipping frame -> unclipped border host beside it
local overlayHosts = setmetatable({}, { __mode = "k" }) -- protected HUD button -> unprotected child border host

local function BorderHost(frame)
    return overlayHosts[frame] or clipHosts[frame] or frame
end

local function BorderFrames(frame)
    return A.GetConfiguredBorderHosts(BorderHost(frame))
end

local function Raise(frame)
    if not applied[frame] then return end
    local pp, bd = BorderFrames(frame)
    if not (pp or bd) then return end
    if pp then ours[pp] = true end
    if bd then ours[bd] = true end
    local level = EdgeStyle().behind and frame:GetFrameLevel()
        or math.min(A.HighestFrameLevel(frame, CHILD_DEPTH) + 1, LEVEL_CAP)
    if pp then pp:SetFrameLevel(level) end
    if bd then bd:SetFrameLevel(level) end
end

-- The border's colour: the one Naowh asked its own edge for when that is not its resting colour
-- (an equipped gear set in the accent, a hovered button), the HUD border's colour otherwise.
local function Tint(frame)
    if not applied[frame] then return end
    local E = A.EUI.Host()
    if not E.SetBorderStyleColor then return end
    local style = EdgeStyle()
    if style.size <= 0 then return end
    local tint = tints[frame]
    local color = tint and ns and ns.THEME[tint.role] or style
    pcall(E.SetBorderStyleColor, BorderHost(frame), color.r, color.g, color.b, tint and tint.a or style.a)
end

RefreshAccentBorders = function()
    for frame in pairs(tints) do
        if applied[frame] and AccessibleFrame(frame) then Tint(frame) end
    end
end

local function EnsureBorderTarget(frame)
    if frame and frame.IsProtected and frame:IsProtected() then
        local host = overlayHosts[frame]
        if not host then
            if InCombatLockdown and InCombatLockdown() then return nil end
            host = CreateFrame("Frame", nil, frame)
            host:SetAllPoints(frame)
            host:EnableMouse(false)
            ours[host] = true
            overlayHosts[frame] = host
        end
        return host
    end
    local target = A.GetOrCreateClipHost(frame)
    if target ~= frame then clipHosts[frame] = target end
    return target
end

local function ApplyEdge(frame, preserveHidden)
    local style = EdgeStyle()
    if style.size <= 0 then
        local hide = (A.EUI.Host() or {}).HideBorderStyle
        if hide then hide(BorderHost(frame)) end
        if not applied[frame] then
            edgeCount = edgeCount + 1
            applied[frame] = true
        end
        return
    end
    local target = EnsureBorderTarget(frame)
    if not target then return end
    -- EllesmereUI's solid-border path calls borderFrame:Show(). Many Naowh frames are built and
    -- styled while intentionally hidden (Flight Timer, craft timer, HUD movers, pooled elements).
    -- Preserve that lifecycle state so creating a border never activates its owner.
    local wasShown, restoreHidden
    if preserveHidden ~= false then
        wasShown = target:IsShown()
        restoreHidden = not (issecretvalue and issecretvalue(wasShown))
    end
    local ok, err = A.DrawConfiguredBorder(target, style)
    if restoreHidden and not wasShown then target:Hide() end
    if not ok then
        lastError = tostring(err)
        return
    end
    if not applied[frame] then edgeCount = edgeCount + 1 end
    applied[frame] = true
    Raise(frame)
    if tints[frame] then Tint(frame) end
    -- Borders are positioned once after construction. Known elements with mutable geometry have
    -- their own narrow layout hooks below; a generic OnShow tree walk made every pooled element
    -- pay repeatedly for a hierarchy that normally never changes.
    SyncShown(frame)
end

-- The border shows exactly when Naowh would show its own: a HUD element set to the "Soft" or
-- "None" background hides its edge, and so does this. Elements Naowh draws no edge for (aura
-- icons, GCD icons) always show it.
local follows = setmetatable({}, { __mode = "k" }) -- frame -> Naowh's own edge frame
local shownState = setmetatable({}, { __mode = "k" }) -- frame -> last applied visibility/style

SyncShown = function(frame)
    local naowh = follows[frame]
    if not (naowh and applied[frame]) or EdgeStyle().size <= 0 then return end
    local shown = naowh:IsShown()
    if issecretvalue and issecretvalue(shown) then return end
    local pp, bd = BorderFrames(frame)
    local textured = EdgeStyle().texture ~= SOLID
    local key = shown and (textured and 2 or 1) or 0
    if shownState[frame] == key then return end
    shownState[frame] = key
    if bd then bd:SetShown(shown and textured) end
    if pp and not textured then pp:SetShown(shown) end
end

local function Follow(frame, naowhFrame)
    if follows[frame] then return end
    follows[frame] = naowhFrame
    local function Sync() SyncShown(frame) end
    hooksecurefunc(naowhFrame, "Show", Sync)
    hooksecurefunc(naowhFrame, "Hide", Sync)
    hooksecurefunc(naowhFrame, "SetShown", Sync)
end

local function SameColour(r, g, b, c)
    return c and math.abs(r - c.r) < 0.01 and math.abs(g - c.g) < 0.01 and math.abs(b - c.b) < 0.01
end

-- Naowh's own edge is see-through from here on. Of the colours it is given, only the accent
-- carries over (an equipped gear set, a hovered button): item quality and other per-element
-- colours (loot rows) would make borders that should match each other differ.
local function Mirror(frame, naowhEdge)
    if not (naowhEdge and type(naowhEdge.SetColor) == "function") or marks.mirror[naowhEdge] then return end
    marks.mirror[naowhEdge] = true
    local setColor = naowhEdge.SetColor
    naowhEdge.SetColor = function(self, r, g, b, a, ...)
        setColor(self, r, g, b, a, ...)
        local T = ns.THEME
        local role
        if r and SameColour(r, g, b, T.accent) then role = "accent"
        elseif r and SameColour(r, g, b, T.accentSoft) then role = "accentSoft" end
        local tint = tints[frame]
        if role then
            local alpha = a or 1
            if tint and tint.role == role and tint.a == alpha then return end
            tints[frame] = {role = role, a = alpha}
        elseif tint then
            tints[frame] = nil
        else
            return
        end
        Tint(frame)
    end
end

-- Elements that keep no border at all: on-screen alerts and the layer readout on the minimap,
-- and the top bar, whose three groups get one each instead (TopBarGroups below). A frame is
-- left out when it or any frame it sits in has one of these names.
local EXCLUDED = {
    NaowhForeverAlerts = true, NaowhForeverCampNearby = true, NaowhForeverCombatAlert = true,
    NaowhForeverLayerTracker = true, NaowhForeverTopBar = true,
}
local CAST_BAR = "NaowhForeverFocusCastBar"
local GCD = "NaowhForeverGcdTracker"

-- The GCD tracker is a combat-heavy pooled module. Its dedicated toggle is a hard integration
-- gate: generic/HUD styling must not fall through and touch any part of its frame tree.
local function IsGcdFrame(frame)
    if db.gcdBorders or not frame then return false end
    local root = _G[GCD]
    if not root then return false end
    local node = frame
    while node and node ~= UIParent do
        if node == root then return true end
        node = node.GetParent and node:GetParent()
    end
    return false
end

local function IsFocusCastPart(frame)
    if not frame then return false end
    if frame:GetName() == CAST_BAR then return true end
    local parent = frame:GetParent()
    return parent and parent:GetName() == CAST_BAR
end

local function Excluded(frame)
    -- The focus cast bar and its icon share one border (CastBarHull below).
    if frame:GetName() == CAST_BAR then return true end
    local parent = frame:GetParent()
    if parent and parent:GetName() == CAST_BAR and parent.icon == frame then return true end
    -- An item bar's outline (Naowh's accent box round the whole bar while it is anchored): its
    -- buttons already wear the border, so a second one round them all reads as a double edge.
    if parent and parent.outline == frame then return true end
    local node = frame
    while node and node ~= UIParent do
        local name = node.GetName and node:GetName()
        if name and EXCLUDED[name] then return true end
        node = node:GetParent()
    end
    return false
end

local drainQueued = false
local function DrainEdges()
    drainQueued = false
    for frame in pairs(edgeQueue) do
        edgeQueue[frame] = nil
        ApplyEdge(frame)
    end
end

-- defer: apply on the next frame (coalesced), once the caller has finished setting the frame up.
Edge = function(frame, naowhEdge, rest, isWindow, defer)
    if not (frame and Skinned()) then return end
    if edged[frame] then return true end
    if IsGcdFrame(frame) then return end
    if not isWindow and Excluded(frame) then return end
    edged[frame] = true
    naowhEdge = naowhEdge or outlines[frame]
    if naowhEdge and naowhEdge._frame then
        naowhEdge._frame:SetAlpha(0)
        Mirror(frame, naowhEdge)
        Follow(frame, naowhEdge._frame)
    end
    if edgesReady and not defer then
        ApplyEdge(frame)
    else
        edgeQueue[frame] = true
        if edgesReady and not drainQueued then
            drainQueued = true
            C_Timer.After(0, DrainEdges)
        end
    end
    return true
end

-------------------------------------------------------------------------------
--  Aura icons. Shared.AuraIcon is a factory for module-specific Icon tables;
--  replacing that factory taints Blizzard's CustomAuraContainer creation path.
--  PvP and Raid Debuffs expose their finished Icon tables on their namespaces.
--  A secure post-hook on Icon.New runs inside initializeFrame, after Naowh has
--  created the icon/cooldown/text regions but before Blizzard restricts the
--  aura button. The independent child overlay is created and styled exactly
--  once, inherits visibility from the pooled button, and needs no scripts.
-------------------------------------------------------------------------------
local function CreateAuraBorder(button)
    local host = CreateFrame("Frame", nil, button)
    host:SetAllPoints(button)
    host:EnableMouse(false)
    host:SetFrameLevel(math.min(button:GetFrameLevel() + 3, LEVEL_CAP))
    ours[host] = true
    -- The overlay inherits the restricted aura button's visibility. IsShown() can therefore return
    -- a secret boolean, which addon code must never branch on. New child frames are already shown
    -- by default, so this secure construction path needs no hidden-state restoration.
    ApplyEdge(host, false)
    if not applied[host] then
        host:Hide()
        return nil
    end
    return host
end

local function HookAuraIcons()
    if not (db and db.auraBorders and ns) then return end
    local module = NS.Modules.Auras
    if not module then return end
    module:Initialize(ns, db, Skinned, AccessibleFrame, CreateAuraBorder)
    hooks.auras = module:IsHooked()
end

-------------------------------------------------------------------------------
--  Every other Naowh element: anything Naowh outlines with ns.Border, in any
--  colour, gets the edge, once it has a size, except windows (the shell skins
--  those) and anything inside a window, where Naowh's own controls stay.
-------------------------------------------------------------------------------
local MIN_EDGE = 6
local naowhEdges = setmetatable({}, { __mode = "k" }) -- frame -> { edge = ns.Border result, rest = colour }
local rejected = setmetatable({}, { __mode = "k" })
local edgeWatched = setmetatable({}, { __mode = "k" })

local function WindowLike(frame)
    if shelled[frame] or nativeBackdrops.Has(frame) or windowControls.IsWindow(frame) then return true end
    if not seen[frame] or seen[frame] == "skip" then return false end
    local w, h = frame:GetSize()
    return w >= MIN_W and h >= MIN_H
end

local function InsideWindow(frame)
    local parent = frame:GetParent()
    while parent and parent ~= UIParent do
        if WindowLike(parent) or hudPanels[parent] then return true end
        parent = parent:GetParent()
    end
    return false
end

local function TryEdge(frame)
    if edged[frame] or rejected[frame] or not Skinned() then return true end
    local w, h = frame:GetSize()
    -- Not laid out yet, or a hairline track: look again the next time it shows.
    if w < MIN_EDGE or h < MIN_EDGE then return false end
    if WindowLike(frame) or InsideWindow(frame) then
        rejected[frame] = true
        return true
    end
    local entry = naowhEdges[frame]
    return Edge(frame, entry and entry.edge, entry and entry.rest) == true
end

local function EdgeLater(frame)
    if not AccessibleFrame(frame) or edgeWatched[frame] or not frame.HookScript then return end
    edgeWatched[frame] = true
    local waiting, hooksAttached, Later
    local function Try()
        waiting = false
        if TryEdge(frame) or hooksAttached then return end
        hooksAttached = true
        frame:HookScript("OnShow", Later)
        frame:HookScript("OnSizeChanged", Later)
    end
    Later = function()
        if waiting or edged[frame] or rejected[frame] then return end
        waiting = true
        C_Timer.After(0, Try)
    end
    -- Most frames finish construction before this callback and need no permanent script hooks.
    -- Unsized pooled frames receive show/size hooks only after that first attempt fails.
    Later()
end

-------------------------------------------------------------------------------
--  Elements with a layout of their own
-------------------------------------------------------------------------------

-- Focus cast bar, like EllesmereUI's cast bar: one border round the icon and the bar together,
-- and the border style's divider between them (Pixels ships one; a solid style gets a line).
-- The icon can sit left, right, above or below; above and below it keeps a border of its own.
local function CastBarHull()
    local f = _G[CAST_BAR]
    if not (f and f.icon) then return false end
    if marks.hull[f] then return true end
    local E = A.EUI.Host()
    local icon = f.icon
    for _, piece in ipairs({ f, icon }) do
        local own = outlines[piece] or (naowhEdges[piece] and naowhEdges[piece].edge)
        if own and own._frame then own._frame:SetAlpha(0) end
    end
    local hull = CreateFrame("Frame", nil, f)
    hull:EnableMouse(false)
    ours[hull] = true
    marks.hull[f] = hull
    local alone = CreateFrame("Frame", nil, icon) -- the icon's own border when it is above or below
    alone:SetAllPoints(icon)
    alone:EnableMouse(false)
    local sep = CreateFrame("Frame", nil, hull)
    ours[sep] = true
    sep.tex = sep:CreateTexture(nil, "ARTWORK", nil, 7)

    local function Layout()
        local style = EdgeStyle()
        local side = "NONE"
        if icon:IsShown() then
            local x = icon:GetCenter()
            local l, r = f:GetLeft(), f:GetRight()
            if x and l and r then side = x < l and "LEFT" or x > r and "RIGHT" or "OTHER" end
        end
        hull:ClearAllPoints()
        if side == "LEFT" then
            hull:SetPoint("TOPLEFT", icon, "TOPLEFT")
            hull:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT")
        elseif side == "RIGHT" then
            hull:SetPoint("TOPLEFT", f, "TOPLEFT")
            hull:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT")
        else
            hull:SetAllPoints(f)
        end
        local sepLevel = math.min(A.HighestFrameLevel(f, CHILD_DEPTH) + 1, LEVEL_CAP - 2)
        hull:SetFrameLevel(sepLevel + 1)
        if applied[hull] then Raise(hull) else ApplyEdge(hull) end

        if side == "OTHER" then
            if not applied[alone] then ApplyEdge(alone) end
            alone:Show()
        else
            alone:Hide()
        end

        if style.size > 0 and (side == "LEFT" or side == "RIGHT") then
            sep:ClearAllPoints()
            sep:SetAllPoints(icon)
            if A.PlaceBelowBorder then A.PlaceBelowBorder(sep, hull, sepLevel)
            else
                sep:SetFrameStrata(hull:GetFrameStrata())
                sep:SetFrameLevel(sepLevel)
            end
            local right = side == "RIGHT"
            if style.texture ~= SOLID and E.PlaceBorderDividerV and E.GetBorderCompanion
                    and E.GetBorderCompanion(style.texture, "sepV") then
                pcall(E.PlaceBorderDividerV, sep.tex, sep, right, true, style.texture, style.size, style.px,
                    sep:GetEffectiveScale())
                sep.tex:SetVertexColor(style.r, style.g, style.b, style.a)
            else
                local px = A.EUI.PixelScale() * math.max(1, style.size or 1)
                sep.tex:SetColorTexture(style.r, style.g, style.b, style.a)
                sep.tex:ClearAllPoints()
                sep.tex:SetPoint("TOP", sep, right and "TOPLEFT" or "TOPRIGHT")
                sep.tex:SetPoint("BOTTOM", sep, right and "BOTTOMLEFT" or "BOTTOMRIGHT")
                sep.tex:SetWidth(px)
                sep.tex:Show()
            end
            sep:Show()
        else
            sep:Hide()
        end
    end

    local waiting
    local function RunLayout()
        waiting = false
        local ok, err = pcall(Layout)
        if not ok then lastError = tostring(err) end
    end
    local function Later()
        if waiting then return end
        waiting = true
        C_Timer.After(0, RunLayout)
    end
    hooksecurefunc(icon, "SetPoint", Later)
    icon:HookScript("OnShow", Later)
    icon:HookScript("OnHide", Later)
    f:HookScript("OnShow", Later)
    f:HookScript("OnSizeChanged", Later)
    refreshCastBar = Later
    Later()
    return true
end

-- Top bar: one border round each of its groups (left buttons, clock, right buttons). The groups
-- are the bar's background pills (bar.segs); each border follows its pill in and out of view.
local function TopBarGroups()
    local bar = _G.NaowhForeverTopBar
    if not (bar and type(bar.segs) == "table") then return false end
    if marks.groups[bar] then return true end
    marks.groups[bar] = true
    local level = math.min(A.HighestFrameLevel(bar, CHILD_DEPTH) + 1, LEVEL_CAP)
    for _, seg in ipairs(bar.segs) do
        local host = CreateFrame("Frame", nil, bar)
        host:EnableMouse(false)
        host:SetAllPoints(seg)
        host:SetFrameLevel(level)
        ours[host] = true
        ApplyEdge(host)
        local lastShown
        local function Sync()
            local shown = seg:IsShown()
            if shown == lastShown then return end
            lastShown = shown
            host:SetShown(shown)
        end
        hooksecurefunc(seg, "Show", Sync)
        hooksecurefunc(seg, "Hide", Sync)
        hooksecurefunc(seg, "SetShown", Sync)
        Sync()
    end
    return true
end

-- GCD tracker: its scrolling icons are pooled frames with a black edge texture of their own
-- (no ns.Border). Scan when the tracker is shown or its layout changes instead of polling every
-- half-second forever (the old ticker ran most often exactly when combat performance mattered).
local gcdChildCount = -1

local function SkinGcdChildren(...)
    for index = 1, select("#", ...) do
        local child = select(index, ...)
        if not edged[child] and child.tex and child.border and child.glow then
            child.border:SetAlpha(0)
            if db.gcdBorders then Edge(child) end
        end
    end
end

local function GcdIcons()
    local gcd = _G[GCD]
    if not gcd then return false end
    local count = gcd:GetNumChildren()
    if count == gcdChildCount then return true end
    gcdChildCount = count
    SkinGcdChildren(gcd:GetChildren())
    return true
end

local tabSwitches = setmetatable({}, { __mode = "k" })

local function SuppressTabEdges(bar)
    local own = outlines[bar] or (naowhEdges[bar] and naowhEdges[bar].edge)
    if own and own._frame then own._frame:SetAlpha(0) end
    rejected[bar] = true
    for _, btn in ipairs(bar.buttons or {}) do
        rejected[btn] = true
        if btn.border and btn.border._frame then btn.border._frame:SetAlpha(0) end
    end
end

local function SyncTabSwitch(bar)
    local entry = tabSwitches[bar]
    if not (entry and AccessibleFrame(bar) and Skinned()) then return end
    SuppressTabEdges(bar)
    local has = A.HasConfiguredBorder and A.HasConfiguredBorder("NaowhForever", "window")
    if has and A.ApplyConfiguredBorder then
        local host = entry.host
        if not host then
            host = CreateFrame("Frame", nil, bar)
            host:EnableMouse(false)
            host:SetAllPoints(bar)
            ours[host] = true
            entry.host = host
        end
        local level = math.min(A.HighestFrameLevel(bar, CHILD_DEPTH) + 1, LEVEL_CAP)
        host:SetFrameLevel(level)
        host:Show()
        A.ApplyConfiguredBorder(host, "NaowhForever", "window")
        local buttons = bar.buttons or {}
        local shownCount = 0
        for index = 1, #buttons do
            local btn = buttons[index]
            local shown = btn and btn.IsShown and btn:IsShown()
            local visible = shown and not (issecretvalue and issecretvalue(shown))
            if visible then
                shownCount = shownCount + 1
                if shownCount > 1 and A.ApplyConfiguredDividerV then
                    local sep = entry.seps[shownCount - 1]
                    if not sep then
                        sep = CreateFrame("Frame", nil, bar)
                        sep:EnableMouse(false)
                        ours[sep] = true
                        entry.seps[shownCount - 1] = sep
                    end
                    sep:ClearAllPoints()
                    sep:SetAllPoints(btn)
                    if A.PlaceBelowBorder then A.PlaceBelowBorder(sep, host, math.max(1, level - 1)) end
                    sep:Show()
                    A.ApplyConfiguredDividerV(sep, true, "NaowhForever", "window")
                end
            end
        end
        for index = math.max(1, shownCount), #entry.seps do
            entry.seps[index]:Hide()
        end
    else
        if entry.host and entry.host.Hide then entry.host:Hide() end
        for _, sep in ipairs(entry.seps) do sep:Hide() end
    end
end

local function RegisterTabSwitch(bar)
    if tabSwitches[bar] then SyncTabSwitch(bar); return end
    tabSwitches[bar] = {seps = {}}
    SyncTabSwitch(bar)
end

local function SyncTabSwitches()
    for bar in pairs(tabSwitches) do SyncTabSwitch(bar) end
end

local function WatchGcd()
    local gcd = _G[GCD]
    if not gcd then return false end
    if marks.gcd[gcd] then return true end
    marks.gcd[gcd] = true
    local waiting
    local function RunScan()
        waiting = false
        if gcd:IsVisible() then GcdIcons() end
    end
    local function Scan()
        -- Once Naowh's pool has reached its working size, most casts create no child. Avoid
        -- allocating a timer for those casts; only a changed child count can require skinning.
        if waiting or gcd:GetNumChildren() == gcdChildCount then return end
        waiting = true
        C_Timer.After(0, RunScan)
    end
    gcd:HookScript("OnShow", Scan)
    gcd:HookScript("OnSizeChanged", Scan)
    -- New pooled icons are created by successful player casts.  An event costs nothing between
    -- casts and catches those icons without a combat-time polling ticker.
    local casts = CreateFrame("Frame")
    -- The client filters to the player's casts; every other unit's cast never reaches Lua.
    if casts.RegisterUnitEvent then casts:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    else casts:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED") end
    casts:SetScript("OnEvent", function(_, _, unit)
        if unit == "player" and gcd:IsVisible() then Scan() end
    end)
    if gcd:IsVisible() then Scan() end
    return true
end

local extrasWaiting, extrasPending = false, true
local function Extras()
    extrasWaiting = false
    if not Skinned() then return end
    local castDone = not db.focusCastBorder or CastBarHull()
    local topDone = not db.topBarBorders or TopBarGroups()
    local gcdDone = not db.gcdBorders or WatchGcd()
    extrasPending = not (castDone and topDone and gcdDone)
    hooks.extras = true
end

-- Frame factories call this while Naowh modules initialize. Coalescing gives each module the rest
-- of the current frame to finish wiring its globals, without polling when modules are disabled.
local function QueueExtras()
    if extrasWaiting or not extrasPending then return end
    extrasWaiting = true
    C_Timer.After(0, Extras)
end

local function QueueExtrasFor(frame)
    if not extrasPending then return end
    local node = frame
    for _ = 1, 4 do
        if not node then return end
        local name = node.GetName and node:GetName()
        if name == CAST_BAR or (db.gcdBorders and name == GCD) or name == "NaowhForeverTopBar" then
            QueueExtras()
            return
        end
        node = node.GetParent and node:GetParent()
    end
end

local function FlushEdges()
    edgesReady = true
    if not NS.Live() then return end
    edgeStyleCache = nil
    EdgeStyle()
    for frame in pairs(edgeQueue) do
        edgeQueue[frame] = nil
        ApplyEdge(frame)
    end
    if db.focusCastBorder or db.topBarBorders or db.gcdBorders then
        local ok, err = pcall(QueueExtras)
        if not ok then lastError = tostring(err) end
    end
end

-- Naowh's item buttons (consumable bar and other item bars): a dark slot behind the icon like
-- EllesmereUI's action buttons.
local function Plate(button)
    if not Skinned() or marks.plate[button] then return end
    local plate = button:CreateTexture(nil, "BACKGROUND", nil, -7)
    plate:SetAllPoints(button)
    local color = PanelColor()
    plate:SetColorTexture(color.r, color.g, color.b, ITEM_PLATE_ALPHA)
    itemPlates[plate] = color
    marks.plate[button] = plate
end

local function HookFrames()
    local St = ns.Shared and ns.Shared.Style
    local black = St and St.BORDER_RGB
    local specialBorders = db.focusCastBorder or db.gcdBorders or db.topBarBorders
    local needBorderHook = db.useShell or db.genericBorders or specialBorders
    local trackGeneric = db.genericBorders
    local trackFocus = db.focusCastBorder

    -- Every Naowh window outline is ns.Border(frame, Style.BORDER_RGB). It is remembered so the
    -- shell's border can take its place, and a frame on UIParent drawn this way is a window
    -- candidate (the options windows use a flat fill, not a backdrop).
    local border = ns.Border
    if needBorderHook and type(border) == "function" and type(black) == "table" then
        ns.Border = function(frame, color, alpha)
            local result = border(frame, color, alpha)
            if windowControls.Border(frame, result, color == black) then return result end
            if frame and type(result) == "table" and not IsGcdFrame(frame) then
                local focusPart = trackFocus and IsFocusCastPart(frame)
                if color == black and (db.useShell or focusPart) then
                    outlines[frame] = result
                    if db.useShell and frame:GetParent() == UIParent then Watch(frame) end
                end
                if trackGeneric or focusPart then
                    local entry = naowhEdges[frame]
                    if entry then
                        entry.edge, entry.rest = result, color or ns.THEME.line
                    else
                        naowhEdges[frame] = { edge = result, rest = color or ns.THEME.line }
                    end
                end
                if trackGeneric then EdgeLater(frame) end
                if specialBorders then QueueExtrasFor(frame) end
            end
            return result
        end
        hooks.border = true
    end

    -- Every other window and panel paints through one backdrop class. It is reached through a
    -- throwaway backdrop, so this holds even where a module kept its own Parts.Backdrop.
    local Parts = ns.Shared and ns.Shared.Parts
    if db.useShell and Parts and type(Parts.WindowEdge) == "function" then
        local windowEdge = Parts.WindowEdge
        Parts.WindowEdge = function(frame, body)
            local edge = windowEdge(frame, body)
            local windowKind = windowControls.Register(frame, body)
            local header, footer
            if windowKind == "settings" then
                header = frame:GetName() == "NaowhForeverOptions" and OPTIONS_HEADER_HEIGHT or MODULE_HEADER_HEIGHT
            elseif windowKind and St then
                header = St.WINDOW_HEADER
                if BRANDED_FOOTERS[windowKind] then footer = St.WINDOW_FOOTER end
            end
            local paintedWindow, paintError = pcall(nativeBackdrops.Watch, frame, body,
                windowKind and db.windowBorders and edge, header, footer)
            if not paintedWindow then lastError = tostring(paintError) end
            return edge
        end
    end
    if db.useShell and Parts then
        windowControls.Hook(ns, Parts, db.useColors)
        windowControls.HookMarket(ns.Market)
    end
    if db.useShell and Parts and type(Parts.Backdrop) == "function" then
        local probe = CreateFrame("Frame")
        probe:Hide()
        local ok, sample = pcall(Parts.Backdrop, probe)
        local class = ok and type(sample) == "table" and getmetatable(sample)
        local paint = class and class.Paint
        if type(paint) == "function" then
            windowControls.HookBackdrop(class)
            -- Preserve the known-good 2.1.3 interception: observe the shared method without
            -- replacing Naowh's implementation or altering its return/call semantics.
            hooksecurefunc(class, "Paint", function(self, alpha)
                local frame = self.frame
                if frame and Skinned() then
                    if nativeBackdrops.Repaint(self) then return end
                    marks.alpha[frame] = alpha
                    local host = shelled[frame]
                    if host then
                        host:SetAlpha(alpha or 1)
                        self.gradient:SetAlpha(0)
                        if self.pattern then self.pattern:SetAlpha(0) end
                    else
                        Watch(frame)
                    end
                end
            end)
            hooks.windows = true
        end
    end

    local ItemBar = ns.Shared and ns.Shared.ItemBar
    local addItemPlate = db.itemPlates
    local addItemEdge = db.itemBorders
    if (addItemPlate or addItemEdge)
            and ItemBar and type(ItemBar.NewButton) == "function" then
        local newButton = ItemBar.NewButton
        ItemBar.NewButton = function(...)
            local button = newButton(...)
            if button then
                if addItemPlate then Plate(button) end
                if addItemEdge then Edge(button) end
            end
            return button
        end
        hooks.items = true
    end

    -- HUD elements (trackers, timers, cast bars, text readouts) all take their backdrop from
    -- Parts.HudBackdrop; its border only shows in "card" mode, the EllesmereUI edge in every mode.
    local addHudEdge = db.hudBorders
    local findHudExtras = db.focusCastBorder or db.gcdBorders
    if (addHudEdge or findHudExtras or db.useShell)
            and Parts and type(Parts.HudBackdrop) == "function" then
        local hudBackdrop = Parts.HudBackdrop
        Parts.HudBackdrop = function(frame, ...)
            local backdrop = hudBackdrop(frame, ...)
            if frame then hudFrames[frame] = true end
            if not IsGcdFrame(frame) then
                -- Deferred one frame: the module finishes setting the element up after the
                -- factory returns (SetClipsChildren, size, Hide), and the border must see that.
                if addHudEdge and type(backdrop) == "table" then Edge(frame, backdrop.border, nil, nil, true) end
                if findHudExtras then QueueExtrasFor(frame) end
            end
            return backdrop
        end
        hooks.hud = true
    end

    -- HUD panels built via Parts.Panel (Trackers, Bags Are Full, Zone Info, Consumable Ask) pass
    -- a non-empty title; SidePanel/Settings/Anchor popups pass "" and keep Window behavior.
    if (addHudEdge or db.useShell) and Parts and type(Parts.Panel) == "function" then
        local partsPanel = Parts.Panel
        Parts.Panel = function(title, windowLook, opacity)
            local panel = partsPanel(title, windowLook, opacity)
            if panel and type(title) == "string" and title ~= "" then
                hudFrames[panel] = true
                hudPanels[panel] = true
                if addHudEdge then Edge(panel, outlines[panel], nil, nil, true) end
            end
            return panel
        end
    end

    -- Segmented switches placed on Blizzard frames (Character/Inspect Stats switch): give the
    -- whole strip one outer Window border and vertical dividers between tabs instead of per-tab edges.
    if Parts and type(Parts.Tabs) == "function" then
        local tabs = Parts.Tabs
        Parts.Tabs = function(...)
            local bar = tabs(...)
            if bar and type(bar.buttons) == "table" and not InsideWindow(bar) and not WindowLike(bar) then
                RegisterTabSwitch(bar)
            end
            return bar
        end
        if type(Parts.SetTabs) == "function" then
            hooksecurefunc(Parts, "SetTabs", function(bar)
                if tabSwitches and tabSwitches[bar] then SyncTabSwitch(bar) end
            end)
        end
        if type(Parts.PaintTabs) == "function" then
            hooksecurefunc(Parts, "PaintTabs", function(bar)
                if tabSwitches and tabSwitches[bar] then SuppressTabEdges(bar) end
            end)
        end
    end

    -- Shared.AuraIcon itself is deliberately not wrapped. Its finished module-specific Icon tables
    -- are securely post-hooked by HookAuraIcons after NaowhForever_Combat has loaded.
end

local function EllesmereFont()
    if not skin.GetFont then return end
    local path = skin.GetFont()
    if type(path) == "string" and path ~= "" then return path end
end

local function Install()
    if installed then return end
    ns = _G.NaowhForever
    if type(ns) ~= "table" or type(ns.THEME) ~= "table" or type(ns.ApplyThemeColors) ~= "function" then
        ns = nil
        return
    end
    installed = true

    if db.useColors then
        windowControls.HookPalette(ns)
        hooksecurefunc(ns, "ApplyThemeColors", function()
            local ok, err = pcall(Paint)
            if not ok then Report(err) end
        end)
    end

    -- String tokens ("muted", "accent") are cached once by Naowh; resolving them to the live table
    -- here keeps the colour codes right after a live accent change.
    local color = ns.Color
    if db.useColors and type(color) == "function" then
        ns.Color = function(token, text)
            if type(token) == "string" and type(ns.THEME[token]) == "table" then token = ns.THEME[token] end
            return color(token, text)
        end
    end

    -- EllesmereUI's font wins over the one picked in Naowh Forever's settings: Naowh looks its font
    -- up once while it loads, before font packs that load after it (SharedMedia_*) have registered
    -- theirs, and keeps its fallback for the session. /easnf font hands the choice back to Naowh.
    local uiFontPath = ns.UIFontPath
    if db.useFont and type(uiFontPath) == "function" then
        ns.UIFontPath = function()
            if Skinned() then
                local path = EllesmereFont()
                if path then return path end
            end
            return uiFontPath()
        end
    end

    -- Naowh's button rests on the palette line colour; EllesmereUI's buttons have a brighter edge.
    -- Primary buttons swap their rest colour to the accent afterwards, which is left alone.
    local button = ns.Button
    if type(button) == "function" then
        ns.Button = function(parent, text, ...)
            local btn = button(parent, text, ...)
            if db.useColors and Skinned() and btn and btn._border and btn._rest == ns.THEME.line then
                btn._rest = BUTTON_REST
                btn._border:SetColor(BUTTON_REST.r, BUTTON_REST.g, BUTTON_REST.b, 1)
            end
            windowControls.Button(parent, text, btn)
            return btn
        end
    end

    local okFrames, errFrames = pcall(HookFrames)
    if not okFrames then Report(errFrames) end

    -- Naowh normally paints its theme after this hook is in place; if it already has, paint now.
    if db.useColors and ns.skin ~= nil then
        local ok, err = pcall(Paint)
        if not ok then Report(err) end
    end
end

-------------------------------------------------------------------------------
--  Settings: /easnf
-------------------------------------------------------------------------------
local function LoadDB()
    db = NS.Config:Load()
end

local function OnOff(on) return on and "on" or "off" end

local function Hex(c)
    if type(c) ~= "table" then return "?" end
    local function Byte(v) return math.floor(v * 255 + 0.5) end
    return ("%02x%02x%02x"):format(Byte(c.r), Byte(c.g), Byte(c.b))
end

local function Debug(all)
    local yes, no = "|cff4ade80yes|r", "|cfff87171no|r"
    Print("Naowh Forever loaded: " .. (C_AddOns.IsAddOnLoaded(NAOWH) and yes or no)
        .. (naowhFirst and " (it loaded before this skin)" or ""))
    Print("hooked in: " .. (installed and yes or no) .. ", colours painted: " .. (painted and yes or no)
        .. ", outlines: " .. (hooks.border and yes or no) .. ", windows: " .. (hooks.windows and yes or no)
        .. ", item buttons: " .. (hooks.items and yes or no))
    Print("EllesmereUI window skin handed over: " .. (skin and yes or no)
        .. (skin and skin.IsEnabled and not skin.IsEnabled() and " (but third-party skinning is off for it)" or "")
        .. (skin and skin.GetStyle and (", style " .. tostring(skin.GetStyle())) or "")
        .. ", windows skinned so far: " .. shellCount)
    Print(("frames seen %d, passed over: inside another window %d, too small %d, before the skin arrived %d")
        :format(stats.watched, stats.notTop, stats.small, stats.waiting))
    local style = EdgeStyle()
    local hudSetting = A.SkinBorderSetting and A.SkinBorderSetting("NaowhForever", "hud") or "default"
    local sourceLabel = hudSetting == "manual" and "manual"
        or hudSetting == "blizzWin" and "EllesmereUI Windows"
        or ("default (" .. (A.ResolvedBorderMode and A.ResolvedBorderMode("NaowhForever", "hud") == "manual"
            and "manual" or "EllesmereUI Windows") .. ")")
    Print(("edges: %s, style %s, size %s%s, on %d item buttons, HUD elements and bars (HUD hook %s)"):format(
        sourceLabel,
        tostring(style.texture), tostring(style.size), style.px and (" (" .. style.px .. " px)") or "",
        edgeCount, hooks.hud and yes or no))
    Print(("EllesmereUI bag borders: %s (%d)"):format(OnOff(A.BagBordersEnabled()), bagBorders.count))
    if lastError then Print("|cfff87171last error:|r " .. lastError) end
    if not skin then
        Print("No window skin: check that Blizz UI Enhanced (EllesmereUIBlizzardSkin) is enabled and that "
            .. "Third-Party Addons skinning is on under Blizzard Skins+ > Window Skins.")
    end
    if ns then
        Print(("Naowh look: %s"):format(ns.foreverSkin and "Forever (metal) - skin is off" or "Naowh (flat)"))
        local T = ns.THEME
        Print(("palette: bg #%s, panel #%s, line #%s, text #%s, muted #%s, accent #%s"):format(
            Hex(T.bg), Hex(T.panel), Hex(T.line), Hex(T.fg), Hex(T.muted), Hex(T.accent)))
        Print("font: " .. tostring(ns.UIFontPath and ns.UIFontPath()))
    end
    local ok, accent = pcall(Accent)
    if ok then Print("EllesmereUI accent: #" .. Hex(accent)) end
    if not all then
        Print("/easnf debug all - also list every Naowh frame the skin has looked at")
        return
    end
    for frame, state in pairs(seen) do
        local name = frame.GetDebugName and frame:GetDebugName() or tostring(frame)
        local w, h = frame:GetSize()
        local status = shelled[frame] and "|cff4ade80window skin|r"
            or state == "skip" and "inside another window"
            or edged[frame] and "|cff4ade80edge|r"
            or (w < MIN_W or h < MIN_H) and "too small"
            or frame:IsVisible() and "not skinned" or "not opened yet"
        Print(("  %s  %dx%d  %s"):format(name, w, h, status))
    end
end

NS.RegisterCommands(Debug)

-- Start only after the target is loaded and EllesmereUI has granted its skin facade.
local function Activate()
    if installed then return true end
    if not (skin and NS.Live() and (not skin.IsEnabled or skin.IsEnabled()) and A.AddOnLoaded(NAOWH)) then
        return false
    end
    Install()
    if not installed then return false end
    if A.AddOnLoaded(NAOWH_COMBAT) then HookAuraIcons() end
    if edgesReady then C_Timer.After(0, FlushEdges) end
    return true
end

local borderWatched
local function WatchBorders()
    if borderWatched or not A.OnBorderStyleChanged then return end
    borderWatched = true
    A.OnBorderStyleChanged(function(targetId, onlyMode, kind)
        if not (A.IsEnabled() and db and NS.Live()) then return end
        if targetId and targetId ~= "NaowhForever" then return end
        if not kind or kind == "window" then
            if not onlyMode or (A.ResolvedBorderMode and A.ResolvedBorderMode("NaowhForever", "window") == onlyMode) then
                if nativeBackdrops and nativeBackdrops.SyncBorders then nativeBackdrops.SyncBorders() end
                SyncTabSwitches()
            end
        end
        if kind and kind ~= "hud" then return end
        if onlyMode and A.ResolvedBorderMode and A.ResolvedBorderMode("NaowhForever", "hud") ~= onlyMode then return end
        edgeStyleCache = nil
        local style = EdgeStyle()
        if db.useColors and ns and painted then
            local ok, err = pcall(Paint)
            if not ok then Report(err) end
        end
        if not (InCombatLockdown and InCombatLockdown()) then
            for frame in pairs(applied) do
                if AccessibleFrame(frame) then
                    shownState[frame] = nil
                    ApplyEdge(frame, true)
                end
            end
            if style.size > 0 then FlushEdges() end
            if extrasPending then QueueExtras() end
            if refreshCastBar then refreshCastBar() end
        end
    end)
end

NS.Runtime = {}

function NS.Runtime:OnPlayerLogin()
    WatchBorders()
    local naowh = NS.Live() and db and installed
    if naowh then
        C_Timer.After(0, FlushEdges)
    else
        edgesReady = true
    end
    if installed and foreverSkinSeen then
        Print("Naowh Forever is using its metal \"Forever\" look, so the EllesmereUI skin is off. "
            .. "Pick the \"Naowh\" look in Naowh Forever's settings to use it.")
    end
end

function NS.Runtime:OnAddonLoaded(name)
    if name == ADDON then
        LoadDB()
        if C_AddOns.IsAddOnLoaded(NAOWH) then
            naowhFirst = not installed
            Activate()
        end
    elseif name == NAOWH then
        if not db then LoadDB() end
        Activate()
    elseif name == NAOWH_COMBAT then
        if installed then HookAuraIcons() end
    elseif name == NAOWH .. "_QoL" then
        if installed and db then QueueExtras() end
    elseif name == NAOWH .. "_Market" then
        if installed and db.useShell then windowControls.HookMarket(ns.Market) end
    end
end

-- EUI hands its window-skin facade over through this integration's catalog entry.
local entry = A.skinCatalogByID.NaowhForever
entry.onSkin = function(S)
    if not NS.Live() then return end
    if not db then LoadDB() end
    OnSkin(S)
    Activate()
end
-- For /eas: the Naowh integration owns only Naowh surfaces.
entry.active = function() return installed or false end

local loggedIn
A.OnEvent("PLAYER_LOGIN", function()
    if loggedIn then return end
    loggedIn = true
    NS.Runtime:OnPlayerLogin()
end)
A.OnEvent("ADDON_LOADED", function(_, name) NS.Runtime:OnAddonLoaded(name) end)
