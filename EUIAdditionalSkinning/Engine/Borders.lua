local ADDON, ns = ...
ns.OwnFrames = ns.OwnFrames or setmetatable({}, {__mode = "k"})

local SOLID = "solid"
local MAX_LEVEL = 9000
local CHILD_DEPTH = 3

local provider
local layers = setmetatable({}, {__mode = "k"})
local clipHosts = setmetatable({}, {__mode = "k"})
local DIVIDER_AXES = {"vertical", "horizontal"}
local STYLE_FIELDS = {"size", "px", "texture", "r", "g", "b", "a", "offX", "offY", "shiftX", "shiftY", "sizeKey", "behind"}
local STEP_OF = { none = 0, thin = 1, normal = 2, heavy = 3, strong = 4 }
local HUD_SKINS = {
    BattlegroundEnemiesFixed = true,
    DeadlyBossMods = true,
    AnglersFieldGuide = true,
    HuntersFieldGuide = true,
}

local styleCache = {}
local windowBorderWatched = false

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

-- Identify native window edges without allocating frame data for unrelated owners.
function ns.GetNativeWindowEngine()
    local E = _G.EllesmereUI
    local package = E and E._ModuleNS and E._ModuleNS.EllesmereUIBlizzardSkin
    local engine = package and package.WSkin
    if engine and type(engine.RegisterWindowBorder) == "function" and type(engine.FFD) == "table" then
        return engine
    end
end

-- Change only the host's decorative button edge. The native fill and hover stay visible.
function ns.SetNativeButtonBorderAlpha(button, alpha)
    local engine = ns.GetNativeWindowEngine()
    local edge = engine and type(engine.ButtonBorder) == "function" and engine.ButtonBorder(button)
    local current = Owner(edge) and edge:GetAlpha()
    if type(current) == "number" and Plain(current) and current ~= alpha then edge:SetAlpha(alpha) end
end

-- Toggle native EUI button background, hover, and borders without callers reaching into WSkin internals.
-- The window engine's data for one button (bg, hover, btnBorder). Needs only GetFFD or FFD,
-- not the whole window-border API.
function ns.NativeButtonData(button)
    local E = _G.EllesmereUI
    local package = E and E._ModuleNS and E._ModuleNS.EllesmereUIBlizzardSkin
    local engine = package and package.WSkin
    if type(engine) ~= "table" then return end
    if type(engine.GetFFD) == "function" then return engine.GetFFD(button) end
    if type(engine.FFD) == "table" then return engine.FFD[button] end
end

function ns.SetNativeButtonPartsShown(button, show)
    local data = ns.NativeButtonData(button)
    if not data then return end
    if data.hover then data.hover:SetAlpha(show and 1 or 0) end
    if data.bg then data.bg:SetAlpha(show and 1 or 0) end
    if data.btnBorder then
        if show and data.btnBorder.Show then data.btnBorder:Show()
        elseif not show and data.btnBorder.Hide then data.btnBorder:Hide() end
    end
    local E = _G.EllesmereUI
    local pp = E and (E.PanelPP or E.PP)
    if show and pp and pp.ShowBorder then pp.ShowBorder(button)
    elseif not show and pp and pp.HideBorder then pp.HideBorder(button) end
end

function ns.NativeWindowBorder(frame)
    local engine = ns.GetNativeWindowEngine()
    local registry = engine and engine.FFD
    local shell = registry and registry[frame]
    local host = shell and shell.atlasBorderFrame
    local data = host and registry[host]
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

local function ValidGlobalMode(mode)
    return mode == "manual" and "manual" or "blizzWin"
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

local function LegacyNaowhManual()
    local sv = _G.EUIAdditionalSkinningDB
    local naowh = type(sv) == "table" and type(sv.naowh) == "table" and sv.naowh or nil
    if not naowh then return nil end
    local edgeMode = naowh.edgeMode
    local manualMode = edgeMode == "solid" or edgeMode == "manual"
    if type(naowh.manual) == "table" then
        local cfg = CopyBorderFields(naowh.manual, manualMode and "manual" or "default")
        if edgeMode == "blizzWin" then cfg.mode = "blizzWin" end
        return cfg
    elseif manualMode then
        return {
            mode = "manual",
            texture = SOLID,
            thickness = "thin",
            px = false,
            r = Clamp(tonumber(naowh.edgeR) or 0, 0, 1),
            g = Clamp(tonumber(naowh.edgeG) or 0, 0, 1),
            b = Clamp(tonumber(naowh.edgeB) or 0, 0, 1),
            a = 1,
            classColor = false,
            behind = false,
        }
    elseif edgeMode == "blizzWin" then
        return CopyBorderFields(DEFAULT_BORDER_CFG, "blizzWin")
    end
    return nil
end

local function EnsureGlobalBorders(db)
    if type(db.borders) ~= "table" then
        db.borders = CopyBorderFields(DEFAULT_BORDER_CFG, "blizzWin")
    elseif db.borders.mode ~= "manual" and db.borders.mode ~= "blizzWin" then
        db.borders.mode = "blizzWin"
    end
    return db.borders
end

-- Configured global Default Border Source ("blizzWin" or "manual").
function ns.BorderMode()
    local sv = _G.EUIAdditionalSkinningDB
    local borders = type(sv) == "table" and type(sv.borders) == "table" and sv.borders or nil
    return ValidGlobalMode(borders and borders.mode)
end

-- Effective HUD border mode ("blizzWin" or "manual"), inheriting Default Border Source when unset.
function ns.HudBorderMode()
    local sv = _G.EUIAdditionalSkinningDB
    local borders = type(sv) == "table" and type(sv.borders) == "table" and sv.borders or nil
    local hudMode = borders and borders.hudMode
    if hudMode == "manual" or hudMode == "blizzWin" then return hudMode end
    return ns.BorderMode()
end

-- Configured per-skin border setting ("default", "blizzWin", or "manual").
function ns.SkinBorderSetting(id)
    if not id then return ns.BorderMode() end
    local sv = _G.EUIAdditionalSkinningDB
    local borders = type(sv) == "table" and type(sv.borders) == "table" and sv.borders or nil
    local skin = borders and type(borders.skins) == "table" and borders.skins[id] or nil
    local mode = type(skin) == "table" and skin.mode or nil
    if mode == "manual" or mode == "blizzWin" then return mode end
    if id == "NaowhForever" then
        local legacy = LegacyNaowhManual()
        if legacy and (legacy.mode == "manual" or legacy.mode == "blizzWin") then return legacy.mode end
    end
    return "default"
end

-- Effective border mode ("blizzWin" or "manual") resolved through skin -> HUD -> global Default Border Source.
function ns.ResolvedBorderMode(id)
    if id == "hud" then return ns.HudBorderMode() end
    if id then
        local setting = ns.SkinBorderSetting(id)
        if setting == "manual" or setting == "blizzWin" then return setting end
        if HUD_SKINS[id] then return ns.HudBorderMode() end
    end
    return ns.BorderMode()
end

-- Return the read-only border configuration for nil (global), "hud", or a skin id without mutating SavedVariables.
function ns.GetBorderConfig(id)
    local sv = _G.EUIAdditionalSkinningDB
    local borders = type(sv) == "table" and type(sv.borders) == "table" and sv.borders or nil
    local globalCfg = borders or DEFAULT_BORDER_CFG
    if id == nil then
        if globalCfg.mode == "manual" or globalCfg.mode == "blizzWin" then return globalCfg end
        return CopyBorderFields(globalCfg, "blizzWin")
    end
    if id == "hud" then
        local hudMode = borders and borders.hudMode
        if hudMode == "manual" and borders and type(borders.hud) == "table" then return borders.hud end
        if hudMode == "manual" or hudMode == "blizzWin" then
            return CopyBorderFields(borders and borders.hud or globalCfg, hudMode)
        end
        return ns.GetBorderConfig()
    end
    local skin = borders and type(borders.skins) == "table" and borders.skins[id] or nil
    if type(skin) == "table" and (skin.mode == "manual" or skin.mode == "blizzWin") then
        return skin
    end
    if id == "NaowhForever" then
        local legacy = LegacyNaowhManual()
        if legacy and (legacy.mode == "manual" or legacy.mode == "blizzWin") then return legacy end
    end
    if HUD_SKINS[id] then return ns.GetBorderConfig("hud") end
    return ns.GetBorderConfig()
end

-- Return a writable border config table inside EUIAdditionalSkinningDB.borders for nil (global), "hud", or a skin id.
function ns.EditBorderConfig(id)
    local db = EnsureGlobalBorders(ns.DB())
    if id == nil then return db end
    if id == "hud" then
        if type(db.hud) ~= "table" then
            db.hud = CopyBorderFields(db, db.hudMode == "manual" and "manual" or "blizzWin")
        end
        db.hud.mode = (db.hudMode == "manual" or db.hudMode == "blizzWin") and db.hudMode or ns.BorderMode()
        return db.hud
    end
    if type(db.skins) ~= "table" then db.skins = {} end
    if type(db.skins[id]) ~= "table" then
        local seed = (id == "NaowhForever" and LegacyNaowhManual()) or ns.GetBorderConfig(id)
        local mode = (seed and (seed.mode == "manual" or seed.mode == "blizzWin") and seed.mode)
        if id ~= "NaowhForever" and ns.SkinBorderSetting(id) == "default" then mode = "default" end
        db.skins[id] = CopyBorderFields(seed, mode or "default")
    end
    return db.skins[id]
end

-- Clear a per-skin border override so the skin inherits the global Default Border Source again.
function ns.ResetSkinBorderConfig(id)
    local db = _G.EUIAdditionalSkinningDB
    if type(db) ~= "table" or type(db.borders) ~= "table" then return end
    if id == "hud" then
        db.borders.hudMode = nil
        db.borders.hud = nil
    elseif id and type(db.borders.skins) == "table" then
        db.borders.skins[id] = nil
        if next(db.borders.skins) == nil then db.borders.skins = nil end
    end
end

function ns.SetSkinBorderMode(id, mode)
    if id == "hud" then
        local db = EnsureGlobalBorders(ns.DB())
        db.hudMode = (mode == "manual" or mode == "blizzWin") and mode or nil
        if type(db.hud) == "table" and db.hudMode then db.hud.mode = db.hudMode end
        return
    end
    if not id then
        local db = EnsureGlobalBorders(ns.DB())
        db.mode = ValidGlobalMode(mode)
        return
    end
    if mode ~= "manual" and mode ~= "blizzWin" then
        ns.ResetSkinBorderConfig(id)
        return
    end
    local cfg = ns.EditBorderConfig(id)
    cfg.mode = mode
end

function ns.InvalidateBorderStyle()
    styleCache = {}
end

local function WatchWindowBorderChanges()
    if windowBorderWatched then return end
    local engine = ns.GetNativeWindowEngine and ns.GetNativeWindowEngine()
    if not (engine and type(engine.RefreshBorders) == "function") then return end
    windowBorderWatched = true
    local queued = false
    local function Run()
        if not queued or (InCombatLockdown and InCombatLockdown()) then return end
        queued = false
        ns.InvalidateBorderStyle()
        if ns.RefreshConfiguredBorders then ns.RefreshConfiguredBorders(nil, "blizzWin") end
    end
    hooksecurefunc(engine, "RefreshBorders", function()
        if queued then return end
        queued = true
        if C_Timer and C_Timer.After then C_Timer.After(0, Run) else Run() end
    end)
    if ns.OnEvent then ns.OnEvent("PLAYER_REGEN_ENABLED", Run) end
end

local function ResolveBlizzWindowBorderStyle()
    local E = _G.EllesmereUI
    local db = _G.EllesmereUIDB or {}
    local tex = db.blizzWinBorderTexture or SOLID
    local thickness = db.blizzWinBorderThickness or "thin"
    local step = STEP_OF[thickness] or (E and E.BORDER_STEP_OF_LABEL and E.BORDER_STEP_OF_LABEL[thickness]) or 1
    local px
    if db.blizzWinBorderThicknessPx and E and E.BorderPx then
        local ok, value = pcall(E.BorderPx, db.blizzWinBorderThicknessPx, step, tex)
        if ok then px = value end
    end
    local colorMode = db.blizzWinBorderColorMode or "custom"
    local color
    if colorMode == "accent" then
        color = (E and E.ELLESMERE_GREEN) or {r = 0.27, g = 0.86, b = 0.49}
    elseif colorMode == "class" and UnitClass and RAID_CLASS_COLORS then
        local _, class = UnitClass("player")
        color = RAID_CLASS_COLORS[class]
    else
        color = db.blizzWinBorderColor
    end
    color = type(color) == "table" and color or {r = 1, g = 1, b = 1}
    if tex == "pixels-textured" and (colorMode ~= "custom"
        or (color.r or 1) ~= 1 or (color.g or 1) ~= 1 or (color.b or 1) ~= 1) then
        tex = "pixels"
    end
    local alpha = db.blizzWinBorderOpacity
    if alpha == nil then
        alpha = (colorMode == "custom") and ((E and E.RESKIN and E.RESKIN.BRD_ALPHA) or 0.18) or 0.5
    end
    return {
        size = step, px = px, texture = tex,
        r = color.r or 1, g = color.g or 1, b = color.b or 1, a = alpha,
        offX = db.blizzWinBorderOffsetX, offY = db.blizzWinBorderOffsetY,
        shiftX = db.blizzWinBorderShiftX, shiftY = db.blizzWinBorderShiftY,
        sizeKey = thickness, behind = db.blizzWinBorderBehind == true,
        addonKey = "blizzardSkin",
    }
end
ns.GetWindowBorderStyle = ResolveBlizzWindowBorderStyle

local function ResolveManualBorderStyle(cfg)
    local E = _G.EllesmereUI
    local thickness = cfg.thickness or "thin"
    local step = STEP_OF[thickness] or 1
    local texture = cfg.texture or SOLID
    local px
    if cfg.px and E and E.BorderPx then
        local ok, value = pcall(E.BorderPx, cfg.px, step, texture)
        if ok then px = value end
    end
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

local function ResolveBorderStyle(id)
    local key = id or "__default"
    if styleCache[key] then return styleCache[key] end
    local mode = ns.ResolvedBorderMode(id)
    local style
    if mode == "manual" then
        style = ResolveManualBorderStyle(ns.GetBorderConfig(id))
    else
        style = ResolveBlizzWindowBorderStyle()
    end
    styleCache[key] = style
    return style
end

local combatQueue = {}
function ns.AfterCombat(fn)
    if type(fn) ~= "function" then return end
    combatQueue[fn] = true
end

if ns.OnEvent then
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
end

-- Register a custom style resolver; when unset, unified Element/Window Borders config is used.
function ns.SetConfiguredBorderStyleProvider(resolve)
    if type(resolve) == "function" or resolve == nil then
        provider = resolve
        ns.InvalidateBorderStyle()
    end
end

function ns.GetConfiguredBorderStyle(id)
    local style = provider and provider(id) or ResolveBorderStyle(id)
    if type(style) == "table" and type(style.size) == "number" and style.size > 0 then return style end
end

-- Whether a configured border style is set (ns.ApplyConfiguredBorder can draw one).
function ns.HasConfiguredBorder(id)
    return ns.GetConfiguredBorderStyle(id) ~= nil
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
function ns.GetConfiguredBorderHosts(frame)
    local E = _G.EllesmereUI
    local pp, bd
    if E and E.PP and E.PP.GetBorders then
        local ok, result = pcall(E.PP.GetBorders, frame)
        if ok then pp = result end
    end
    if E and E._bdBorderData then bd = E._bdBorderData[frame] end
    return pp, bd
end

local function OwnChildren(frame)
    local pp, bd = ns.GetConfiguredBorderHosts(frame)
    if pp and pp ~= frame then ns.OwnFrames[pp] = true end
    if bd and bd ~= frame then ns.OwnFrames[bd] = true end
end

-- Raise or lower border hosts relative to `frame`'s child depth according to `behind`.
function ns.ApplyBorderFrameLevel(frame, behind)
    local pp, bd = ns.GetConfiguredBorderHosts(frame)
    if not (pp or bd) then return end
    OwnChildren(frame)
    local level = behind and frame:GetFrameLevel()
        or math.min(ns.HighestFrameLevel(frame, CHILD_DEPTH) + 1, MAX_LEVEL)
    if pp and pp.SetFrameLevel then pp:SetFrameLevel(level) end
    if bd and bd.SetFrameLevel then bd:SetFrameLevel(level) end
end

-- Render the resolved configured style and record the decorative children as owned.
function ns.DrawConfiguredBorder(frame, style)
    local E = _G.EllesmereUI
    if not E then return false end
    local ok, problem
    if E.ApplyBorderStyle then
        ok, problem = pcall(E.ApplyBorderStyle, frame, style.size, style.r, style.g, style.b, style.a,
            style.texture, style.offX, style.offY, style.shiftX, style.shiftY,
            style.addonKey or "blizzardSkin", style.sizeKey, nil, style.px)
    elseif E.PP and E.PP.CreateBorder then
        ok, problem = pcall(E.PP.CreateBorder, frame, style.r, style.g, style.b, style.a, style.size, "OVERLAY", 7)
    end
    if ok then OwnChildren(frame) end
    return ok, problem
end

local function Recolor(frame, color)
    local E = _G.EllesmereUI
    if color and E and E.SetBorderStyleColor then
        pcall(E.SetBorderStyleColor, frame, color.r, color.g, color.b, color.a or 1)
    end
end

local function Matches(stamp, style)
    if not stamp then return false end
    for _, key in ipairs(STYLE_FIELDS) do
        if stamp[key] ~= style[key] then return false end
    end
    return true
end

-- Apply one edge in place. The host renderer may show its owner, so restore hidden owners.
function ns.ApplyConfiguredBorder(frame, id)
    if not Owner(frame) then return false end
    WatchWindowBorderChanges()
    local style = ns.GetConfiguredBorderStyle(id)
    if not style then return false end
    local data = Layer(frame)
    if id ~= nil then data.skinId = id end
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
    local E = _G.EllesmereUI
    local thickness = (E.PP and E.PP.mult or 1) * math.max(1, style.size)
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

local function DrawDivider(frame, axis, near, refresh, id)
    if not Owner(frame) or type(frame.CreateTexture) ~= "function" then return false end
    WatchWindowBorderChanges()
    local record = Layer(frame)
    if id ~= nil then record.skinId = id end
    local divider = record[axis]
    if not refresh and divider and divider.near == near then return true end
    local style = ns.GetConfiguredBorderStyle(record.skinId)
    if not style then return false end
    if not divider then
        divider = {texture = frame:CreateTexture(nil, "ARTWORK", nil, 7)}
        record[axis] = divider
    end
    local E, texture = _G.EllesmereUI, divider.texture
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
-- to borders that resolve to that border source (an EllesmereUI Windows change skips Manual ones).
function ns.RefreshConfiguredBorders(targetId, onlyMode)
    if InCombatLockdown and InCombatLockdown() then return end
    styleCache = {}
    local hide = _G.EllesmereUI and _G.EllesmereUI.HideBorderStyle
    for frame, record in pairs(layers) do
        if Owner(frame) and (not targetId or record.skinId == targetId or (not record.skinId and HUD_SKINS[targetId]))
            and (not onlyMode or ns.ResolvedBorderMode(record.skinId) == onlyMode) then
            local style = ns.GetConfiguredBorderStyle(record.skinId)
            if record.style then
                if style then
                    ns.ApplyConfiguredBorder(frame, record.skinId)
                elseif hide then
                    hide(frame)
                    record.style = nil
                    record.hadBorder = true
                end
            elseif record.hadBorder and style then
                ns.ApplyConfiguredBorder(frame, record.skinId)
            end
            for _, axis in ipairs(DIVIDER_AXES) do
                local divider = record[axis]
                if divider then
                    if style then DrawDivider(frame, axis, divider.near, true, record.skinId)
                    else divider.texture:Hide() end
                end
            end
        end
    end
    for _, fn in ipairs(ns.borderListeners or {}) do pcall(fn, targetId, onlyMode) end
end

function ns.OnBorderStyleChanged(fn)
    if type(fn) ~= "function" then return end
    ns.borderListeners = ns.borderListeners or {}
    ns.borderListeners[#ns.borderListeners + 1] = fn
end

function ns.ApplyConfiguredDividerV(frame, iconOnRight, id)
    return DrawDivider(frame, "vertical", iconOnRight and true or false, false, id)
end

function ns.ApplyConfiguredDividerH(frame, atTop, id)
    return DrawDivider(frame, "horizontal", atTop and true or false, false, id)
end
