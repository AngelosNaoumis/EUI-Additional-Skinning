local ADDON, ns = ...

local SOLID = "solid"
local MAX_LEVEL = 9000

local layers = setmetatable({}, {__mode = "k"})
local clipHosts = setmetatable({}, {__mode = "k"})
local DIVIDER_AXES = {"vertical", "horizontal"}
local STYLE_FIELDS = {"size", "px", "texture", "r", "g", "b", "a", "offX", "offY", "shiftX", "shiftY", "sizeKey", "behind"}
-- Border size steps, as EllesmereUI.BORDER_LABEL_OF_STEP (copied: we load before its options).
-- EllesmereUI's default accent, for an EllesmereUI without its accent colour.
local ACCENT_FALLBACK = {r = ns.Palette.DEFAULT_ACCENT[1], g = ns.Palette.DEFAULT_ACCENT[2], b = ns.Palette.DEFAULT_ACCENT[3]}
local STEP_OF = { none = 0, thin = 1, normal = 2, heavy = 3, strong = 4 }
ns.BORDER_STEP_OF = STEP_OF
ns.BORDER_LABEL_OF_STEP = { [0] = "none", "thin", "normal", "heavy", "strong" }
local styleCache = {}
local windowBorderWatched = false

local function DefaultKind(id, kind)
    if kind == "window" or kind == "hud" then return kind end
    if id == "hud" then return "hud" end
    local entry = id and ns.skinCatalogByID and ns.skinCatalogByID[id] or nil
    if entry and entry.hudBorder and not entry.windowBorder then return "hud" end
    return "window"
end

local function Plain(value)
    return not (issecretvalue and issecretvalue(value))
end

local function Owner(frame)
    local kind = type(frame)
    return (kind == "table" or kind == "userdata")
        and type(frame.GetObjectType) == "function"
        and not (frame.IsForbidden and frame:IsForbidden())
        and not (frame.IsProtected and frame:IsProtected())
end

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local EUI = ns.EUI

-- Change only the host's decorative button edge. The native fill and hover stay visible.
function ns.SetNativeButtonBorderAlpha(button, alpha)
    local edge = EUI.ButtonEdge(button)
    local current = Owner(edge) and edge:GetAlpha()
    if type(current) == "number" and Plain(current) and current ~= alpha then edge:SetAlpha(alpha) end
end

-- The window engine's data for one button (bg, hover, btnBorder).
ns.NativeButtonData = EUI.FrameData

-- Toggle native EUI button background, hover, and borders.
function ns.SetNativeButtonPartsShown(button, show)
    local data = EUI.FrameData(button)
    if not data then return end
    if data.hover then data.hover:SetAlpha(show and 1 or 0) end
    if data.bg then data.bg:SetAlpha(show and 1 or 0) end
    if data.btnBorder then
        if show and data.btnBorder.Show then data.btnBorder:Show()
        elseif not show and data.btnBorder.Hide then data.btnBorder:Hide() end
    end
    EUI.SetPixelBorderShown(button, show)
end

-- The frame holding the native window border drawn for frame, or nil.
function ns.NativeWindowBorder(frame)
    if not EUI.HasWindowBorders() then return nil end
    local shell = EUI.KnownFrameData(frame)
    local host = shell and shell.atlasBorderFrame
    local data = host and EUI.KnownFrameData(host)
    if data and data.windowBorderBody == frame then return host end
end

-- Return the highest frame level in a subtree while skipping addon-owned border hosts.
local function HighestChildLevel(depth, top, ...)
    for index = 1, select("#", ...) do
        local child = select(index, ...)
        if not ns.OwnFrames[child] and not (child.IsForbidden and child:IsForbidden()) then
            local level = ns.HighestFrameLevel(child, depth - 1)
            if level > top then top = level end
        end
    end
    return top
end

function ns.HighestFrameLevel(frame, depth)
    local top = frame.GetFrameLevel and frame:GetFrameLevel() or 0
    if not depth or depth <= 0 or not frame.GetChildren then return top end
    return HighestChildLevel(depth, top, frame:GetChildren())
end

-- Build a non-interactive overlay host parented to `parent` and tracked in ns.OwnFrames.
function ns.CreateLayerHost(parent, offset, maxLevel)
    local host = CreateFrame("Frame", nil, parent)
    if host.EnableMouse then host:EnableMouse(false) end
    if host.SetFrameStrata and parent.GetFrameStrata then host:SetFrameStrata(parent:GetFrameStrata()) end
    if host.SetFrameLevel and parent.GetFrameLevel then
        host:SetFrameLevel(math.min(parent:GetFrameLevel() + (offset or 2), maxLevel or MAX_LEVEL))
    end
    ns.OwnFrames[host] = true
    return host
end

-- Place `dividerFrame` at matching strata and strictly below `borderOwner`'s rendered border hosts.
function ns.PlaceBelowBorder(dividerFrame, borderOwner, minLevel)
    if not (dividerFrame and borderOwner) then return end
    if dividerFrame.SetFrameStrata and borderOwner.GetFrameStrata then
        dividerFrame:SetFrameStrata(borderOwner:GetFrameStrata())
    end
    local ownerLevel = borderOwner.GetFrameLevel and borderOwner:GetFrameLevel() or 1
    local pp, bd = ns.GetConfiguredBorderHosts(borderOwner)
    local borderLevel
    if pp and pp.GetFrameLevel then
        local lvl = pp:GetFrameLevel()
        if type(lvl) == "number" then borderLevel = lvl end
    end
    if bd and bd.GetFrameLevel then
        local lvl = bd:GetFrameLevel()
        if type(lvl) == "number" then
            borderLevel = borderLevel and math.min(borderLevel, lvl) or lvl
        end
    end
    borderLevel = borderLevel or ownerLevel
    local floorLevel = type(minLevel) == "number" and minLevel or 1
    if borderLevel <= floorLevel then
        local targetBorder = math.min(floorLevel + 1, MAX_LEVEL)
        if not (borderOwner.IsProtected and borderOwner:IsProtected()) and borderOwner.SetFrameLevel then
            borderOwner:SetFrameLevel(math.max(ownerLevel, targetBorder))
        end
        if pp and pp.SetFrameLevel then pp:SetFrameLevel(math.max(pp:GetFrameLevel() or 1, targetBorder)) end
        if bd and bd.SetFrameLevel then bd:SetFrameLevel(math.max(bd:GetFrameLevel() or 1, targetBorder)) end
        borderLevel = targetBorder
    end
    if dividerFrame.SetFrameLevel then
        dividerFrame:SetFrameLevel(math.max(1, math.min(floorLevel, borderLevel - 1)))
    end
end

-- Provide a sibling border host when a frame clips its children (`SetClipsChildren`).
function ns.GetOrCreateClipHost(frame)
    if not (frame and frame.DoesClipChildren and frame:DoesClipChildren() and frame:GetParent() ~= nil) then
        return frame
    end
    local host = clipHosts[frame]
    if host then return host end
    host = CreateFrame("Frame", nil, frame:GetParent())
    host:SetAllPoints(frame)
    host:EnableMouse(false)
    ns.OwnFrames[host] = true
    clipHosts[frame] = host
    local function Sync() host:SetShown(frame:IsShown()) end
    hooksecurefunc(frame, "Show", Sync)
    hooksecurefunc(frame, "Hide", Sync)
    hooksecurefunc(frame, "SetShown", Sync)
    Sync()
    return host
end

-- ---------------------------------------------------------------------------
-- Unified Border Configuration (EllesmereUI Windows default + per-skin Manual)
-- ---------------------------------------------------------------------------
local DEFAULT_BORDER_CFG = {
    mode = "blizzWin",
    texture = SOLID,
    thickness = "thin",
    px = false,
    r = 0,
    g = 0,
    b = 0,
    a = 1,
    classColor = false,
    behind = false,
}

local function ValidOverride(mode)
    return mode == "manual" or mode == "blizzWin" or mode == "off"
end

local function ValidGlobalMode(mode)
    return ValidOverride(mode) and mode or "blizzWin"
end

local function CopyBorderFields(src, mode)
    src = type(src) == "table" and src or DEFAULT_BORDER_CFG
    return {
        mode = mode or ValidGlobalMode(src.mode),
        texture = type(src.texture) == "string" and src.texture ~= "" and src.texture or SOLID,
        thickness = STEP_OF[src.thickness] and src.thickness or "thin",
        px = src.px or false,
        r = Clamp(tonumber(src.r) or 0, 0, 1),
        g = Clamp(tonumber(src.g) or 0, 0, 1),
        b = Clamp(tonumber(src.b) or 0, 0, 1),
        a = Clamp(tonumber(src.a) or 1, 0, 1),
        classColor = src.classColor == true,
        behind = src.behind == true,
        offX = type(src.offX) == "number" and src.offX or nil,
        offY = type(src.offY) == "number" and src.offY or nil,
        shiftX = type(src.shiftX) == "number" and src.shiftX or nil,
        shiftY = type(src.shiftY) == "number" and src.shiftY or nil,
    }
end

local function EnsureGlobalBorders(db)
    if type(db.borders) ~= "table" then
        db.borders = CopyBorderFields(DEFAULT_BORDER_CFG, "blizzWin")
    elseif not ValidOverride(db.borders.mode) then
        db.borders.mode = "blizzWin"
    end
    return db.borders
end

local function SkinTable(borders, domain, create)
    if type(borders) ~= "table" then return nil end
    local key = domain == "hud" and "hudSkins" or "skins"
    if create and type(borders[key]) ~= "table" then borders[key] = {} end
    return type(borders[key]) == "table" and borders[key] or nil
end

local function ReadSkinOverride(borders, id, domain)
    local tbl = SkinTable(borders, domain, false)
    local cfg = tbl and tbl[id] or nil
    if type(cfg) == "table" and ValidOverride(cfg.mode) then return cfg end
    return nil
end

-- Configured global Default Window Border ("blizzWin", "manual", or "off").
function ns.BorderMode()
    local sv = _G.EUIAdditionalSkinningDB
    local borders = type(sv) == "table" and type(sv.borders) == "table" and sv.borders or nil
    return ValidGlobalMode(borders and borders.mode)
end

-- Configured global Default HUD Border ("blizzWin", "manual", or "off"), independent from Default Window Border.
function ns.HudBorderMode()
    local sv = _G.EUIAdditionalSkinningDB
    local borders = type(sv) == "table" and type(sv.borders) == "table" and sv.borders or nil
    return ValidGlobalMode(borders and borders.hudMode)
end

-- Configured per-skin border setting ("default", "blizzWin", "manual", or "off") for a domain ("window" or "hud").
function ns.SkinBorderSetting(id, kind)
    local domain = DefaultKind(id, kind)
    if not id then return domain == "hud" and ns.HudBorderMode() or ns.BorderMode() end
    if id == "hud" then return ns.HudBorderMode() end
    local sv = _G.EUIAdditionalSkinningDB
    local borders = type(sv) == "table" and type(sv.borders) == "table" and sv.borders or nil
    local skin = ReadSkinOverride(borders, id, domain)
    if skin then return skin.mode end
    return "default"
end

-- Effective border mode ("blizzWin", "manual", or "off") resolved through per-domain override -> global domain default.
function ns.ResolvedBorderMode(id, kind)
    local domain = DefaultKind(id, kind)
    if id == "hud" or not id then
        return domain == "hud" and ns.HudBorderMode() or ns.BorderMode()
    end
    local setting = ns.SkinBorderSetting(id, domain)
    if ValidOverride(setting) then return setting end
    return domain == "hud" and ns.HudBorderMode() or ns.BorderMode()
end

-- Return the read-only border configuration for nil (global window), "hud" (global HUD), or (id, kind).
function ns.GetBorderConfig(id, kind)
    local domain = DefaultKind(id, kind)
    local sv = _G.EUIAdditionalSkinningDB
    local borders = type(sv) == "table" and type(sv.borders) == "table" and sv.borders or nil
    local globalCfg = borders or DEFAULT_BORDER_CFG
    if id == nil and domain ~= "hud" then
        if ValidOverride(globalCfg.mode) then return globalCfg end
        return CopyBorderFields(globalCfg, "blizzWin")
    end
    if id == "hud" or (id == nil and domain == "hud") then
        local hudMode = ValidGlobalMode(borders and borders.hudMode)
        if hudMode == "manual" and borders and type(borders.hud) == "table" then return borders.hud end
        return CopyBorderFields((borders and borders.hud) or DEFAULT_BORDER_CFG, hudMode)
    end
    local skin = ReadSkinOverride(borders, id, domain)
    if skin then return skin end
    return domain == "hud" and ns.GetBorderConfig("hud") or ns.GetBorderConfig()
end

-- Return a writable border config table inside EUIAdditionalSkinningDB.borders for nil/"hud" or (id, kind).
function ns.EditBorderConfig(id, kind)
    local domain = DefaultKind(id, kind)
    local db = EnsureGlobalBorders(ns.DB())
    if id == nil and domain ~= "hud" then return db end
    if id == "hud" or (id == nil and domain == "hud") then
        if type(db.hud) ~= "table" then
            db.hud = CopyBorderFields(DEFAULT_BORDER_CFG, ValidGlobalMode(db.hudMode))
        end
        db.hud.mode = ValidGlobalMode(db.hudMode)
        return db.hud
    end
    local tbl = SkinTable(db, domain, true)
    if type(tbl[id]) ~= "table" then
        -- A new override starts from the inherited style and keeps inheriting until a mode is set.
        tbl[id] = CopyBorderFields(ns.GetBorderConfig(id, domain), "default")
    end
    return tbl[id]
end

-- Clear a border override so the domain/skin inherits its global default again (or resets global defaults).
function ns.ResetSkinBorderConfig(id, kind)
    styleCache = {}
    local db = _G.EUIAdditionalSkinningDB
    if type(db) ~= "table" or type(db.borders) ~= "table" then return end
    local borders = db.borders
    if id == "hud" or (id == nil and kind == "hud") then
        borders.hudMode = nil
        borders.hud = nil
        return
    end
    if id == nil then
        local preservedHudMode, preservedHud = borders.hudMode, borders.hud
        local preservedSkins, preservedHudSkins = borders.skins, borders.hudSkins
        for k in pairs(borders) do borders[k] = nil end
        local reset = CopyBorderFields(DEFAULT_BORDER_CFG, "blizzWin")
        for k, v in pairs(reset) do borders[k] = v end
        borders.hudMode, borders.hud = preservedHudMode, preservedHud
        borders.skins, borders.hudSkins = preservedSkins, preservedHudSkins
        return
    end
    local domains = (kind == "window" or kind == "hud") and {kind} or {"window", "hud"}
    for _, domain in ipairs(domains) do
        local key = domain == "hud" and "hudSkins" or "skins"
        if type(borders[key]) == "table" then
            borders[key][id] = nil
            if next(borders[key]) == nil then borders[key] = nil end
        end
    end
end

function ns.SetSkinBorderMode(id, mode, kind)
    styleCache = {}
    local domain = DefaultKind(id, kind)
    if id == "hud" or (not id and domain == "hud") then
        local db = EnsureGlobalBorders(ns.DB())
        db.hudMode = ValidGlobalMode(mode)
        if type(db.hud) == "table" then db.hud.mode = db.hudMode end
        return
    end
    if not id then
        local db = EnsureGlobalBorders(ns.DB())
        db.mode = ValidGlobalMode(mode)
        return
    end
    if not ValidOverride(mode) then
        ns.ResetSkinBorderConfig(id, domain)
        return
    end
    local cfg = ns.EditBorderConfig(id, domain)
    cfg.mode = mode
end

function ns.InvalidateBorderStyle()
    styleCache = {}
end

local function WatchWindowBorderChanges()
    if windowBorderWatched then return end
    if not EUI.HasWindowBorders() then return end
    local queued = false
    local function Run()
        if not queued or (InCombatLockdown and InCombatLockdown()) then return end
        queued = false
        ns.InvalidateBorderStyle()
        if ns.RefreshConfiguredBorders then ns.RefreshConfiguredBorders(nil, "blizzWin") end
    end
    windowBorderWatched = EUI.WatchWindowBorders(function()
        if queued then return end
        queued = true
        if C_Timer and C_Timer.After then C_Timer.After(0, Run) else Run() end
    end)
    if not windowBorderWatched then return end
    ns.OnEvent("PLAYER_REGEN_ENABLED", Run)
end

local function ResolveBlizzWindowBorderStyle()
    local E, Setting = EUI.Host(), EUI.Setting
    local tex = Setting("blizzWinBorderTexture") or SOLID
    local thickness = Setting("blizzWinBorderThickness") or "thin"
    local step = STEP_OF[thickness] or (E and E.BORDER_STEP_OF_LABEL and E.BORDER_STEP_OF_LABEL[thickness]) or 1
    local px
    if Setting("blizzWinBorderThicknessPx") then
        px = EUI.Call("BorderPx", Setting("blizzWinBorderThicknessPx"), step, tex)
    end
    local colorMode = Setting("blizzWinBorderColorMode") or "custom"
    local color
    if colorMode == "accent" then
        color = (E and E.ELLESMERE_GREEN) or ACCENT_FALLBACK
    elseif colorMode == "class" and UnitClass and RAID_CLASS_COLORS then
        local _, class = UnitClass("player")
        color = RAID_CLASS_COLORS[class]
    else
        color = Setting("blizzWinBorderColor")
    end
    color = type(color) == "table" and color or {r = 1, g = 1, b = 1}
    if tex == "pixels-textured" and (colorMode ~= "custom"
        or (color.r or 1) ~= 1 or (color.g or 1) ~= 1 or (color.b or 1) ~= 1) then
        tex = "pixels"
    end
    local alpha = Setting("blizzWinBorderOpacity")
    if alpha == nil then
        alpha = (colorMode == "custom") and ((E and E.RESKIN and E.RESKIN.BRD_ALPHA) or 0.18) or 0.5
    end
    return {
        size = step, px = px, texture = tex,
        r = color.r or 1, g = color.g or 1, b = color.b or 1, a = alpha,
        offX = Setting("blizzWinBorderOffsetX"), offY = Setting("blizzWinBorderOffsetY"),
        shiftX = Setting("blizzWinBorderShiftX"), shiftY = Setting("blizzWinBorderShiftY"),
        sizeKey = thickness, behind = Setting("blizzWinBorderBehind") == true,
        addonKey = "blizzardSkin",
    }
end
ns.GetWindowBorderStyle = ResolveBlizzWindowBorderStyle

-- A manual border config (see Core/Settings.lua) as the style EllesmereUI draws.
local function ResolveManualBorderStyle(cfg)
    local thickness = cfg.thickness or "thin"
    local step = STEP_OF[thickness] or 1
    local texture = cfg.texture or SOLID
    local px = cfg.px and EUI.Call("BorderPx", cfg.px, step, texture) or nil
    local r, g, b = cfg.r or 0, cfg.g or 0, cfg.b or 0
    if cfg.classColor and UnitClass and RAID_CLASS_COLORS then
        local _, class = UnitClass("player")
        local cc = class and RAID_CLASS_COLORS[class]
        if cc then r, g, b = cc.r, cc.g, cc.b end
    end
    return {
        size = step, px = px, texture = texture, r = r, g = g, b = b, a = cfg.a or 1,
        offX = cfg.offX, offY = cfg.offY, shiftX = cfg.shiftX, shiftY = cfg.shiftY,
        sizeKey = thickness, behind = cfg.behind == true, addonKey = "blizzardSkin",
    }
end
ns.ResolveManualBorderStyle = ResolveManualBorderStyle

local function ResolveBorderStyle(id, kind)
    local domain = DefaultKind(id, kind)
    local key = (id or "__default") .. ":" .. domain
    if styleCache[key] then return styleCache[key] end
    local mode = ns.ResolvedBorderMode(id, domain)
    local style
    if mode == "off" then
        style = {size = 0, texture = SOLID, r = 0, g = 0, b = 0, a = 0, sizeKey = "none", behind = false}
    elseif mode == "manual" then
        style = ResolveManualBorderStyle(ns.GetBorderConfig(id, domain))
    else
        style = ResolveBlizzWindowBorderStyle()
    end
    styleCache[key] = style
    return style
end

local combatQueue = {}
-- Run fn once when combat ends. Only Skins/EllesmereUIBags.lua uses it (it has no skin session);
-- skins use the session's C.Defer instead.
function ns.AfterCombat(fn)
    if type(fn) ~= "function" then return end
    combatQueue[fn] = true
end

ns.OnEvent("PLAYER_LOGIN", WatchWindowBorderChanges)
ns.OnEvent("ADDON_LOADED", function(_, name)
    if name == "EllesmereUIBlizzardSkin" or name == "EllesmereUI" then WatchWindowBorderChanges() end
end)
ns.OnEvent("PLAYER_REGEN_ENABLED", function()
    for fn in pairs(combatQueue) do
        combatQueue[fn] = nil
        fn()
    end
end)

-- The border style for a skin and domain from the Window/HUD border settings, or nil when off.
function ns.GetConfiguredBorderStyle(id, kind)
    local style = ResolveBorderStyle(id, kind)
    if type(style) == "table" and type(style.size) == "number" and style.size > 0 then return style end
end

-- Whether a configured border style is set (ns.ApplyConfiguredBorder can draw one).
function ns.HasConfiguredBorder(id, kind)
    return ns.GetConfiguredBorderStyle(id, kind) ~= nil
end

local function Layer(frame)
    local record = layers[frame]
    if not record then
        record = {}
        layers[frame] = record
    end
    return record
end

-- The host can render with a pixel border or a backdrop child. Both belong to the edge.
ns.GetConfiguredBorderHosts = EUI.BorderHosts

local function OwnChildren(frame)
    local pp, bd = ns.GetConfiguredBorderHosts(frame)
    if pp and pp ~= frame then ns.OwnFrames[pp] = true end
    if bd and bd ~= frame then ns.OwnFrames[bd] = true end
end

-- Render the resolved configured style and record the decorative children as owned.
function ns.DrawConfiguredBorder(frame, style)
    local E = EUI.Host()
    if not E then return false end
    local ok, problem
    if E.ApplyBorderStyle then
        ok, problem = pcall(E.ApplyBorderStyle, frame, style.size, style.r, style.g, style.b, style.a,
            style.texture, style.offX, style.offY, style.shiftX, style.shiftY,
            style.addonKey or "blizzardSkin", style.sizeKey, nil, style.px)
    else
        ok, problem = EUI.CreatePixelBorder(frame, style.r, style.g, style.b, style.a, style.size)
    end
    if ok then OwnChildren(frame) end
    return ok, problem
end

local function Recolor(frame, color)
    if color then EUI.Call("SetBorderStyleColor", frame, color.r, color.g, color.b, color.a or 1) end
end

local function Matches(stamp, style)
    if not stamp then return false end
    for _, key in ipairs(STYLE_FIELDS) do
        if stamp[key] ~= style[key] then return false end
    end
    return true
end

-- Apply one edge in place. The host renderer may show its owner, so restore hidden owners.
function ns.ApplyConfiguredBorder(frame, id, kind)
    if not Owner(frame) then return false end
    WatchWindowBorderChanges()
    local data = Layer(frame)
    local domain = DefaultKind(id or data.skinId, kind or data.kind)
    if id ~= nil then data.skinId = id end
    data.kind = domain
    local style = ns.GetConfiguredBorderStyle(id or data.skinId, domain)
    if not style then
        if data.style then
            local host = EUI.Host()
            if host and host.HideBorderStyle then pcall(host.HideBorderStyle, frame) end
            data.style = nil
        end
        data.hadBorder = true
        return false
    end
    if Matches(data.style, style) then return true end

    local shown = frame.IsShown and frame:IsShown()
    local rendered = ns.DrawConfiguredBorder(frame, style)
    if Plain(shown) and shown == false then frame:Hide() end
    if not rendered then return false end

    local stamp = data.style or {}
    for _, key in ipairs(STYLE_FIELDS) do stamp[key] = style[key] end
    data.style = stamp
    if data.tint then Recolor(frame, data.tint) end
    return true
end

local function DividerColor(divider, style, color)
    if not (divider and divider.texture and (color or style)) then return end
    local c = color or style
    local r, g, b = c.r or 1, c.g or 1, c.b or 1
    local a = c.a ~= nil and c.a or (style and style.a) or 1
    if divider.native and divider.texture.SetVertexColor then
        divider.texture:SetVertexColor(r, g, b, a)
    elseif divider.texture.SetColorTexture then
        divider.texture:SetColorTexture(r, g, b, a)
    end
end

-- Tint an existing edge or divider, or restore its configured color when called without a tint.
function ns.SetConfiguredBorderColor(frame, r, g, b, a)
    local data = layers[frame]
    if not (data and (data.style or data.vertical or data.horizontal)) then return false end
    if type(r) == "number" and type(g) == "number" and type(b) == "number" and Plain(r) and Plain(g) and Plain(b) then
        if not Plain(a) then return false end
        local tint = data.tint or {}
        tint.r, tint.g, tint.b, tint.a = r, g, b, a or 1
        data.tint = tint
    else
        data.tint = nil
    end
    local style = ns.GetConfiguredBorderStyle(data.skinId)
    local effective = data.tint or style
    if data.style and effective then Recolor(frame, effective) end
    for _, axis in ipairs(DIVIDER_AXES) do
        if data[axis] then DividerColor(data[axis], style, effective) end
    end
    return true
end

local function FlatDivider(texture, owner, style, vertical, near, tint)
    local thickness = EUI.PixelScale() * math.max(1, style.size)
    local c = tint or style
    texture:SetColorTexture(c.r or 1, c.g or 1, c.b or 1, c.a ~= nil and c.a or style.a or 1)
    texture:ClearAllPoints()
    if vertical then
        texture:SetPoint("TOP", owner, near and "TOPLEFT" or "TOPRIGHT")
        texture:SetPoint("BOTTOM", owner, near and "BOTTOMLEFT" or "BOTTOMRIGHT")
        texture:SetWidth(thickness)
    else
        texture:SetPoint("LEFT", owner, near and "TOPLEFT" or "BOTTOMLEFT")
        texture:SetPoint("RIGHT", owner, near and "TOPRIGHT" or "BOTTOMRIGHT")
        texture:SetHeight(thickness)
    end
end

local function DrawDivider(frame, axis, near, refresh, id, kind)
    if not Owner(frame) or type(frame.CreateTexture) ~= "function" then return false end
    WatchWindowBorderChanges()
    local record = Layer(frame)
    if id ~= nil then record.skinId = id end
    record.kind = DefaultKind(record.skinId or id, kind or record.kind)
    local divider = record[axis]
    if not refresh and divider and divider.near == near then return true end
    local style = ns.GetConfiguredBorderStyle(record.skinId, record.kind)
    if not style then return false end
    if not divider then
        divider = {texture = frame:CreateTexture(nil, "ARTWORK", nil, 7)}
        record[axis] = divider
    end
    local E, texture = EUI.Host() or {}, divider.texture
    local vertical = axis == "vertical"
    local native
    if vertical and style.texture ~= SOLID and E.GetBorderCompanion and E.PlaceBorderDividerV then
        local ok, art = pcall(E.GetBorderCompanion, style.texture, "sepV")
        if ok and art then
            native = pcall(E.PlaceBorderDividerV, texture, frame, near, true, style.texture, style.size,
                style.px, frame:GetEffectiveScale())
        end
    end
    divider.native = native and true or false
    if native then
        DividerColor(divider, style, record.tint)
    else
        FlatDivider(texture, frame, style, vertical, near, record.tint)
    end
    texture:Show()
    divider.near = near
    return true
end

-- Refresh already-owned borders and seams when their host style is edited. onlyMode limits it
-- to borders that resolve to that border source; targetKind isolates window vs hud updates.
function ns.RefreshConfiguredBorders(targetId, onlyMode, targetKind)
    if InCombatLockdown and InCombatLockdown() then return end
    styleCache = {}
    local host = EUI.Host()
    local hide = host and host.HideBorderStyle
    local kindFilter = targetKind or (targetId == "hud" and "hud") or nil
    for frame, record in pairs(layers) do
        local recKind = record.kind or DefaultKind(record.skinId)
        local matchesTarget = not targetId or (targetId == "hud" and recKind == "hud") or (record.skinId == targetId)
        local matchesKind = not kindFilter or recKind == kindFilter
        if Owner(frame) and matchesTarget and matchesKind
            and (not onlyMode or ns.ResolvedBorderMode(record.skinId, recKind) == onlyMode) then
            local style = ns.GetConfiguredBorderStyle(record.skinId, recKind)
            if record.style then
                if style then
                    ns.ApplyConfiguredBorder(frame, record.skinId, recKind)
                elseif hide then
                    hide(frame)
                    record.style = nil
                    record.hadBorder = true
                end
            elseif record.hadBorder and style then
                ns.ApplyConfiguredBorder(frame, record.skinId, recKind)
            end
            for _, axis in ipairs(DIVIDER_AXES) do
                local divider = record[axis]
                if divider then
                    if style then DrawDivider(frame, axis, divider.near, true, record.skinId, recKind)
                    else divider.texture:Hide() end
                end
            end
        end
    end
    for _, fn in ipairs(ns.borderListeners or {}) do pcall(fn, targetId, onlyMode, kindFilter) end
end

function ns.OnBorderStyleChanged(fn)
    if type(fn) ~= "function" then return end
    ns.borderListeners = ns.borderListeners or {}
    ns.borderListeners[#ns.borderListeners + 1] = fn
end

function ns.ApplyConfiguredDividerV(frame, iconOnRight, id, kind)
    return DrawDivider(frame, "vertical", iconOnRight and true or false, false, id, kind)
end

function ns.ApplyConfiguredDividerH(frame, atTop, id, kind)
    return DrawDivider(frame, "horizontal", atTop and true or false, false, id, kind)
end
