local _, ns = ...
-- The one gateway to EllesmereUI. Every other file reaches EllesmereUI through ns.EUI
-- (scripts/lint.py [eui] enforces it). Public API: EUI.Host() (the EllesmereUI table) and
-- EUI.Call. Internals (fields with no public API yet) each get one guarded function here,
-- are listed in EUI.INTERNALS and are reported by /eas when they go missing.

local EUI = {}
ns.EUI = EUI

-- EllesmereUI versions these internals were checked against.
EUI.TESTED_VERSIONS = {"10.0.7"}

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

-- Show or hide EllesmereUI's stock pixel border on a frame. onlyExisting: leave frames without
-- one alone. Returns false when nothing was done.
function EUI.SetPixelBorderShown(frame, show, onlyExisting)
    local pp = PixelHelpers(true)
    if not pp or (onlyExisting and not (pp.GetBorders and pp.GetBorders(frame))) then return false end
    local fn = show and pp.ShowBorder or pp.HideBorder
    if fn then fn(frame) end
    return true
end

-- Draw EllesmereUI's legacy pixel border (only when ApplyBorderStyle is missing).
function EUI.CreatePixelBorder(frame, r, g, b, a, size)
    local pp = PixelHelpers()
    if not (pp and pp.CreateBorder) then return false end
    return pcall(pp.CreateBorder, frame, r, g, b, a, size, "OVERLAY", 7)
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

-- True when EllesmereUI reskins popups and menus (and so our menu skin should follow it).
function EUI.PopupMenusSkinned()
    return EUI.HasGameMenuBorder() and EUI.Setting("reskinPopupsMenus") ~= false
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

-- Every internal this file reads, with a test for whether it is still there.
EUI.INTERNALS = {
    {"EllesmereUIBlizzardSkin WSkin", function() return Engine() ~= nil end},
    {"WSkin.FFD", function() local e = Engine(); return e and type(e.FFD) == "table" end},
    {"WSkin.AtlasBorder", EUI.CanDrawAtlasBorder},
    {"WSkin.RefreshBorders", function() local e = Engine(); return e and type(e.RefreshBorders) == "function" end},
    {"WSkin.ButtonBorder", function() local e = Engine(); return e and type(e.ButtonBorder) == "function" end},
    {"_applyBlizzardConfiguredBorder", EUI.HasGameMenuBorder},
    {"_bdBorderData", function() local h = EUI.Host(); return h and type(h._bdBorderData) == "table" end},
}

-- Names of internals that are gone (only those whose module is loaded), for /eas.
function EUI.MissingInternals()
    local missing = {}
    if not EUI.Host() then return missing end
    local skins = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUIBlizzardSkin")
    for _, item in ipairs(EUI.INTERNALS) do
        local engineItem = item[1]:find("WSkin", 1, true)
        if (skins or not engineItem) and not item[2]() then missing[#missing + 1] = item[1] end
    end
    return missing
end

function EUI.IsTestedVersion()
    local version = EUI.Version()
    for _, tested in ipairs(EUI.TESTED_VERSIONS) do
        if tested == version then return true end
    end
    return false
end
