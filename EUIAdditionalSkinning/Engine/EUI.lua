local _, ns = ...
-- The one gateway to EllesmereUI. Every other file reaches EllesmereUI through ns.EUI
-- (scripts/lint.py [eui] enforces it). Public API: EUI.Host() (the EllesmereUI table) and
-- EUI.Call. Internals (fields with no public API yet) each get one guarded function here,
-- are listed in EUI.INTERNALS and are reported by /eas when they go missing.

local EUI = {}
ns.EUI = EUI

-- The oldest EllesmereUI this addon runs with (major, minor). Its internals were checked on 10.0.7.
EUI.MIN_VERSION = {10, 0}
-- The oldest skin API (the facade's apiVersion) the skins are written for; 10.0.7 offers 4.
EUI.MIN_SKIN_API = 4

local ICONS = "Interface\\AddOns\\EllesmereUI\\media\\icons\\"

-- The public EllesmereUI table, or nil.
function EUI.Host()
    local host = _G.EllesmereUI
    if type(host) == "table" then return host end
end

-- Call a public EllesmereUI function by name: its results, or nil when missing or failing.
function EUI.Call(name, ...)
    local host = EUI.Host()
    local fn = host and host[name]
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e = pcall(fn, ...)
    if ok then return a, b, c, d, e end
end

-- One EllesmereUI setting (EllesmereUIDB), read only.
function EUI.Setting(key)
    local db = _G.EllesmereUIDB
    if type(db) == "table" then return db[key] end
end

-- The active window look ("classic", ...): the profile's, or the active style slot's on an
-- EllesmereUI without ProfileWindowSkinLook.
function EUI.WindowLook()
    local look = EUI.Call("ProfileWindowSkinLook", EUI.Call("GetActiveProfileData"), EUI.Setting("fonts"))
    if look then return look end
    local slots = EUI.Setting("windowSkinStyleSlots")
    return type(slots) == "table" and slots.active or nil
end

-- The style of a Blizzard window's card ("auctionhouse", "professions", ...) when it leaves the
-- window on stock art ("off", "blizzard" or "classic"), else nil.
function EUI.StockWindowStyle(key)
    local style = EUI.Call("GetBlizzWindowStyle", key)
    if style == "off" or style == "blizzard" or style == "classic" then return style end
end

-- An EllesmereUI icon texture path (media/icons/<name>.png).
function EUI.Icon(name)
    return ICONS .. name .. ".png"
end

function EUI.Version()
    local getter = C_AddOns and C_AddOns.GetAddOnMetadata
    if type(getter) ~= "function" then return nil end
    local ok, version = pcall(getter, "EllesmereUI", "Version")
    if ok and type(version) == "string" and version ~= "" then return version end
end

-- Pixel-perfect helpers (PP, or PanelPP for panels).
local function PixelHelpers(panel)
    local host = EUI.Host()
    local pp = host and (panel and host.PanelPP or host.PP)
    if type(pp) == "table" then return pp end
end

-- The size of one screen pixel in UI units.
function EUI.PixelScale()
    local pp = PixelHelpers()
    return pp and type(pp.mult) == "number" and pp.mult or 1
end

-- EllesmereUI's border step for a thickness label (its BORDER_STEP_OF_LABEL), or nil.
function EUI.BorderStepOfLabel(label)
    local host = EUI.Host()
    local steps = host and host.BORDER_STEP_OF_LABEL
    local step = type(steps) == "table" and steps[label]
    if type(step) == "number" then return step end
end

-- EllesmereUI's own accent green ({r, g, b}), or nil.
function EUI.BrandAccent()
    local host = EUI.Host()
    local color = host and host.ELLESMERE_GREEN
    if type(color) == "table" then return color end
end

-- Remove EllesmereUI's border from a frame. False when HideBorderStyle is missing or fails.
function EUI.HideBorder(frame)
    local host = EUI.Host()
    local hide = host and host.HideBorderStyle
    if type(hide) ~= "function" then return false end
    return (pcall(hide, frame))
end

-- The window reskin's default border opacity (RESKIN.BRD_ALPHA), or nil.
function EUI.ReskinBorderAlpha()
    local host = EUI.Host()
    local reskin = host and host.RESKIN
    local alpha = type(reskin) == "table" and reskin.BRD_ALPHA
    if type(alpha) == "number" then return alpha end
end

-- Draw a vertical divider in a textured border style with EllesmereUI's own art (the style's
-- "sepV" companion). near: the side it hugs (true: left edge). False when the style has no such
-- art or the call is missing or fails; the caller then draws a flat line.
function EUI.PlaceNativeDividerV(texture, frame, near, style, scale)
    local host = EUI.Host()
    if not (host and type(host.GetBorderCompanion) == "function"
        and type(host.PlaceBorderDividerV) == "function") then return false end
    local ok, art = pcall(host.GetBorderCompanion, style.texture, "sepV")
    if not (ok and art) then return false end
    return (pcall(host.PlaceBorderDividerV, texture, frame, near, true, style.texture, style.size, style.px, scale))
end

-- Show or hide EllesmereUI's stock pixel border on a frame. onlyExisting: leave frames without
-- one alone. Returns false when nothing was done.
function EUI.SetPixelBorderShown(frame, show, onlyExisting)
    local pp = PixelHelpers(true)
    if not pp or (onlyExisting and not (pp.GetBorders and pp.GetBorders(frame))) then return false end
    local fn = show and pp.ShowBorder or pp.HideBorder
    if fn then fn(frame) end
    return true
end

------------------------------------------------------------------------------------------------
-- Internals. Each is guarded: a missing field returns nil or false and the caller falls back.
------------------------------------------------------------------------------------------------

-- EllesmereUIBlizzardSkin's window engine (WSkin), or nil.
local function Engine()
    local host = EUI.Host()
    local modules = host and host._ModuleNS
    local package = type(modules) == "table" and modules.EllesmereUIBlizzardSkin
    local engine = type(package) == "table" and package.WSkin
    if type(engine) == "table" then return engine end
end

-- True when the window engine can draw and track native window borders.
function EUI.HasWindowBorders()
    local engine = Engine()
    return engine ~= nil and type(engine.RegisterWindowBorder) == "function" and type(engine.FFD) == "table"
end

-- The window engine's data for one frame (bg, hover, btnBorder, topBar, zoneHost, ...), or nil.
function EUI.FrameData(frame)
    local engine = Engine()
    if not (engine and frame) then return nil end
    if type(engine.GetFFD) == "function" then
        local ok, data = pcall(engine.GetFFD, frame)
        return ok and type(data) == "table" and data or nil
    end
    local data = type(engine.FFD) == "table" and engine.FFD[frame]
    return type(data) == "table" and data or nil
end

-- Existing data only: never creates a record for a frame the engine does not know.
function EUI.KnownFrameData(frame)
    local engine = Engine()
    local data = engine and frame and type(engine.FFD) == "table" and engine.FFD[frame]
    return type(data) == "table" and data or nil
end

-- The decorative edge texture of a skinned button, or nil.
function EUI.ButtonEdge(button)
    local engine = Engine()
    if not (engine and type(engine.ButtonBorder) == "function") then return nil end
    local ok, edge = pcall(engine.ButtonBorder, button)
    if ok then return edge end
end

-- Recolour a skinned button's edge. Returns false when the engine cannot.
function EUI.ButtonBorderColor(button, r, g, b, a)
    local engine = Engine()
    if not (engine and type(engine.ButtonBorderColor) == "function") then return false end
    return pcall(engine.ButtonBorderColor, button, r, g, b, a)
end

-- Draw the native window border (the atlas edge) on a frame. Returns true when drawn.
function EUI.AtlasBorder(frame)
    local engine = Engine()
    if not (engine and type(engine.AtlasBorder) == "function") then return false end
    return (pcall(engine.AtlasBorder, frame))
end

function EUI.CanDrawAtlasBorder()
    local engine = Engine()
    return engine ~= nil and type(engine.AtlasBorder) == "function"
end

-- Run fn after the window border settings change (they fire no S.OnLooksChanged). Returns true
-- once watching.
function EUI.WatchWindowBorders(fn)
    local engine = Engine()
    if not (engine and type(engine.RefreshBorders) == "function") then return false end
    hooksecurefunc(engine, "RefreshBorders", fn)
    return true
end

-- The border hosts EllesmereUI keeps for a frame: its pixel border and its backdrop child.
function EUI.BorderHosts(frame)
    local host = EUI.Host()
    if not host then return nil, nil end
    local pp, bd
    local helpers = PixelHelpers()
    if helpers and helpers.GetBorders then
        local ok, result = pcall(helpers.GetBorders, frame)
        if ok then pp = result end
    end
    local data = host._bdBorderData
    if type(data) == "table" then bd = data[frame] end
    return pp, bd
end

-- The Game Menu button border, as EllesmereUI's Popup Menu settings draw it.
function EUI.HasGameMenuBorder()
    local host = EUI.Host()
    return host ~= nil and type(host._applyBlizzardConfiguredBorder) == "function"
end

function EUI.ApplyGameMenuBorder(frame)
    local host = EUI.Host()
    local apply = host and host._applyBlizzardConfiguredBorder
    if type(apply) ~= "function" then return false end
    return (pcall(apply, frame, "popupMenuButton", 1))
end

-- EllesmereUI Chat's data for a chat frame (sidebar, _iconChainOrder, *Btn), or nil.
function EUI.ChatFrameData(chatFrame)
    local host = EUI.Host()
    local get = host and host._chatCFD
    if type(get) ~= "function" or not chatFrame then return nil end
    local ok, data = pcall(get, chatFrame)
    return ok and type(data) == "table" and type(data.sidebar) == "table" and data or nil
end

-- EllesmereUI Chat's chat settings (the active profile's chat table), or nil.
function EUI.ChatSettings()
    local db = _G._ECHAT_DB
    local profile = type(db) == "table" and type(db.profile) == "table" and db.profile
    return profile and type(profile.chat) == "table" and profile.chat or nil
end

-- EllesmereUI Damage Meters' module table, or nil.
local function DamageMeters()
    local host = EUI.Host()
    local modules = host and host._ModuleNS
    local meters = type(modules) == "table" and modules.EllesmereUIDamageMeters
    if type(meters) == "table" then return meters end
end

-- True when the damage meters' hide-all toggle (the one its hotkey flips) can be used.
function EUI.HasDamageMeterToggle()
    local meters = DamageMeters()
    return meters ~= nil and type(meters.ToggleDMWindows) == "function" and type(meters._toggleHidden) == "boolean"
end

-- Hide or show every EllesmereUI damage meter window with its own toggle: runtime only, never
-- saved. Returns false when it cannot.
function EUI.SetDamageMetersHidden(hidden)
    if not EUI.HasDamageMeterToggle() then return false end
    local meters = DamageMeters()
    if meters._toggleHidden ~= (hidden == true) then return (pcall(meters.ToggleDMWindows)) end
    return true
end

-- The damage meters' active profile settings (read only), or nil.
function EUI.DamageMeterSettings()
    local meters = DamageMeters()
    local store = meters and meters.EDM
    if not (type(store) == "table" and type(store.DB) == "function") then return nil end
    local ok, settings = pcall(store.DB)
    if ok and type(settings) == "table" then return settings end
end

-- EllesmereUI's damage meter window i (its frame, EllesmereUIDMFrame<i>), or nil.
EUI.DAMAGE_METER_WINDOWS = 10 -- the most windows looked for
function EUI.DamageMeterWindow(i)
    local window = _G["EllesmereUIDMFrame" .. i]
    if type(window) == "table" and type(window.GetObjectType) == "function" then return window end
end

-- The width of EllesmereUI's damage meter window 1: its frame's (kept while hidden, live while it
-- is resized), else its saved setting; nil without the meters.
function EUI.DamageMeterWidth()
    local window = EUI.DamageMeterWindow(1)
    local ok, width = false, nil
    if window then ok, width = pcall(window.GetWidth, window) end
    if ok and type(width) == "number" and ns.IsPlain(width) and width > 0 then return width end
    local settings = EUI.DamageMeterSettings()
    local windows = settings and settings.windows
    local first = type(windows) == "table" and windows[1]
    width = type(first) == "table" and first.width
    if type(width) == "number" and ns.IsPlain(width) and width > 0 then return width end
end

-- The frame of a registered Unlock Mode element, or nil.
local function UnlockFrame(key, element)
    local get = type(element) == "table" and element.getFrame
    if type(get) ~= "function" then return nil end
    local ok, frame = pcall(get, key)
    if ok and type(frame) == "table" then return frame end
end

-- Unlock Mode's Anchor To keeps no real anchor: it saves the link (EllesmereUIDB.unlockAnchors[key]
-- = {target = key}) and places the element against UIParent. The frames of the elements linked that
-- way to the element whose frame is `frame`, and to those in turn; empty without that data. Also
-- returns the element keys found for `frame` itself and the linked keys (for /eas attached).
function EUI.UnlockAnchoredFrames(frame)
    local found, own, linked = {}, {}, {}
    local host = EUI.Host()
    local elements = host and host._unlockRegisteredElements
    local db = _G.EllesmereUIDB
    local anchors = type(db) == "table" and db.unlockAnchors
    if type(elements) ~= "table" or type(anchors) ~= "table" then return found, own, linked end
    local keys = {}
    for key, element in pairs(elements) do
        if UnlockFrame(key, element) == frame then keys[key] = true; own[#own + 1] = tostring(key) end
    end
    local grew = next(keys) ~= nil
    while grew do
        grew = false
        for key, info in pairs(anchors) do
            if not keys[key] and type(info) == "table" and info.target ~= nil and keys[info.target] then
                keys[key], grew = true, true
                local child = UnlockFrame(key, elements[key])
                linked[#linked + 1] = tostring(key) .. (child and "" or " (no frame)")
                if child and child ~= frame then found[#found + 1] = child end
            end
        end
    end
    return found, own, linked
end

-- The damage meters' bar texture path, or nil.
function EUI.DamageMeterBarTexture()
    local meters = DamageMeters()
    local internals = meters and meters._dmInternals
    local get = type(internals) == "table" and internals.GetBarTexturePath
    if type(get) ~= "function" then return nil end
    local ok, path = pcall(get)
    if ok and (type(path) == "string" or type(path) == "number") then return path end
end

-- Runs fn after each RegisterUnlockElements call (a post-hook). EllesmereUI's modules register their
-- Unlock Mode elements once their frames exist: the damage meter windows, made one per frame after
-- login, register when the last one is made. True when hooked.
function EUI.AfterUnlockRegistered(fn)
    local host = EUI.Host()
    if not (host and type(host.RegisterUnlockElements) == "function") then return false end
    hooksecurefunc(host, "RegisterUnlockElements", fn)
    return true
end

-- Register a frame of ours in EllesmereUI's Unlock Mode (public API). opts are
-- EllesmereUI.MakeUnlockElement's. Returns true when registered.
function EUI.RegisterUnlockElement(opts)
    local host = EUI.Host()
    if not (host and type(host.MakeUnlockElement) == "function" and type(host.RegisterUnlockElements) == "function") then
        return false
    end
    local ok, element = pcall(host.MakeUnlockElement, opts)
    if not (ok and type(element) == "table") then return false end
    return (pcall(host.RegisterUnlockElements, host, {element}))
end

-- EllesmereUI Bags' main frame, for its keyring internals below, or nil.
local function BagsFrame()
    local bags = rawget(_G, "EUI_MainBagFrame")
    if type(bags) == "table" and type(bags.SyncHeaderIcons) == "function" then return bags end
end

-- Runs fn after each click of EllesmereUI Bags' Keyring Icon (WoW Forever). The icon
-- (EUI_MainBagFrame._keyringBtn) is built in SyncHeaderIcons the first time it is turned on, and
-- its window (EUI_BagsKeyringFrame) on its first click, so both come after login. True when hooked.
function EUI.AfterBagsKeyringClick(fn)
    local bags = BagsFrame()
    if not bags then return false end
    local hooked = false
    local function Watch()
        local button = bags._keyringBtn
        if hooked or type(button) ~= "table" or type(button.HookScript) ~= "function" then return end
        hooked = true
        button:HookScript("OnClick", fn)
    end
    hooksecurefunc(bags, "SyncHeaderIcons", Watch)
    Watch()
    return true
end

-- EllesmereUI Quest Tracker's suppression call (_EQT_SetSuppressed, the global its Mythic+ timer
-- uses): hides or shows whichever quest tracker it draws (its own or Blizzard's), combat safe;
-- callers stack by key. Runtime only, never saved. Returns false when it cannot.
local function QuestTrackerSuppress()
    local fn = rawget(_G, "_EQT_SetSuppressed")
    if type(fn) == "function" then return fn end
end

function EUI.SetQuestTrackerSuppressed(key, hidden)
    local fn = QuestTrackerSuppress()
    if not fn then return false end
    return (pcall(fn, key, hidden == true))
end

-- Every internal this file reads, with a test for whether it is still there, and the addon that
-- must be loaded before its absence counts.
EUI.INTERNALS = {
    {"EllesmereUIBlizzardSkin WSkin", function() return Engine() ~= nil end, "EllesmereUIBlizzardSkin"},
    {"WSkin.FFD", function() local e = Engine(); return e and type(e.FFD) == "table" end, "EllesmereUIBlizzardSkin"},
    {"WSkin.AtlasBorder", EUI.CanDrawAtlasBorder, "EllesmereUIBlizzardSkin"},
    {"WSkin.RefreshBorders", function() local e = Engine(); return e and type(e.RefreshBorders) == "function" end,
        "EllesmereUIBlizzardSkin"},
    {"WSkin.ButtonBorder", function() local e = Engine(); return e and type(e.ButtonBorder) == "function" end,
        "EllesmereUIBlizzardSkin"},
    {"_applyBlizzardConfiguredBorder", EUI.HasGameMenuBorder},
    {"_bdBorderData", function() local h = EUI.Host(); return h and type(h._bdBorderData) == "table" end},
    {"PP.GetBorders", function() local pp = PixelHelpers(); return pp ~= nil and type(pp.GetBorders) == "function" end},
    {"BorderPxSliderCfg, BorderOffsetRowCfgs", function()
        local h = EUI.Host()
        return h ~= nil and type(h.BorderPxSliderCfg) == "function" and type(h.BorderOffsetRowCfgs) == "function"
    end, "EllesmereUIOptions"},
    {"_unlockRegisteredElements", function() local h = EUI.Host(); return h and type(h._unlockRegisteredElements) == "table" end},
    {"DamageMeters ToggleDMWindows, _toggleHidden", EUI.HasDamageMeterToggle, "EllesmereUIDamageMeters"},
    {"DamageMeters EDM.DB", function() return EUI.DamageMeterSettings() ~= nil end, "EllesmereUIDamageMeters"},
    {"DamageMeters _dmInternals.GetBarTexturePath", function() return EUI.DamageMeterBarTexture() ~= nil end,
        "EllesmereUIDamageMeters"},
    {"QuestTracker _EQT_SetSuppressed", function() return QuestTrackerSuppress() ~= nil end, "EllesmereUIQuestTracker"},
    {"Bags SyncHeaderIcons (_keyringBtn)", function() return BagsFrame() ~= nil end, "EllesmereUIBags"},
}

-- Names of internals that are gone (only those whose module is loaded), for /eas.
function EUI.MissingInternals()
    local missing = {}
    if not EUI.Host() then return missing end
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
    for _, item in ipairs(EUI.INTERNALS) do
        local needs = item[3]
        if (not needs or (loaded and loaded(needs))) and not item[2]() then missing[#missing + 1] = item[1] end
    end
    return missing
end

-- True when a facade from EllesmereUI.RegisterSkin offers at least EUI.MIN_SKIN_API. A facade
-- without an apiVersion predates the field and counts as too old.
function EUI.IsSupportedSkinAPI(facade)
    local version = type(facade) == "table" and facade.apiVersion
    return type(version) == "number" and version >= EUI.MIN_SKIN_API
end

-- False when EllesmereUI's version is known and older than EUI.MIN_VERSION. An unknown version
-- (no metadata) or one that doesn't parse passes; each facade's skin API is checked on its own
-- (EUI.IsSupportedSkinAPI). EllesmereUI loads first and its version can't change during a session,
-- so the first answer is kept (ns.IsEnabled asks on every hooked call).
local supported
function EUI.IsSupportedVersion()
    if supported ~= nil then return supported end
    local major, minor = (EUI.Version() or ""):match("^v?(%d+)%.?(%d*)")
    major, minor = tonumber(major), tonumber(minor) or 0
    local need = EUI.MIN_VERSION
    supported = not major or major > need[1] or (major == need[1] and minor >= need[2])
    return supported
end
