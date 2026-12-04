local ADDON, A = ...
-- The Naowh Forever integration: its namespace, settings and the
-- small colour helpers. Runtime.lua is the styling engine; Auras.lua the aura-icon borders;
-- Options.lua its page in EUI's options. Settings live in EUIAdditionalSkinningDB.naowh and
-- apply after a /reload.
local NS = {Modules = {}}
A.Naowh = NS
NS.NAOWH = "NaowhForever"
NS.NAOWH_COMBAT = "NaowhForever_Combat"

function NS:RegisterModule(name, module)
    assert(type(name) == "string" and type(module) == "table", "invalid module registration")
    assert(not self.Modules[name], "duplicate module: " .. name)
    self.Modules[name] = module
end

function NS:Print(text)
    A.Print("Naowh Forever: " .. tostring(text))
end

function NS:Report(err)
    local handler = geterrorhandler and geterrorhandler()
    if handler then handler(err) end
end

-- True while the integration may do anything: skinning on and its row on.
function NS.Live()
    return A.IsEnabled() and A.IsSwitchedOn("NaowhForever")
end

-------------------------------------------------------------------------------
--  Colour helpers
-------------------------------------------------------------------------------
local Utils = {}
NS.Utils = Utils

function Utils.Rgb(r, g, b)
    return { r = r, g = g, b = b }
end

function Utils.Blend(base, over, alpha)
    return Utils.Rgb(
        base.r + (over.r - base.r) * alpha,
        base.g + (over.g - base.g) * alpha,
        base.b + (over.b - base.b) * alpha
    )
end

function Utils.IsAccessibleFrame(frame)
    if not frame then return false end
    return not (frame.IsForbidden and frame:IsForbidden())
end

-------------------------------------------------------------------------------
--  Settings
-------------------------------------------------------------------------------
local Config = {}
NS.Config = Config

Config.EDGE_MAX = 4
Config.PERCENT = 100
Config.FEATURE_KEYS = {
    "useFont", "useColors", "useShell", "itemPlates", "windowBorders",
    "genericBorders", "itemBorders", "hudBorders", "auraBorders", "focusCastBorder",
    "gcdBorders", "topBarBorders",
}

Config.DEFAULTS = {
    useFont = true,
    useColors = true,
    useShell = true,
    itemPlates = true,
    windowBorders = true,
    genericBorders = true,
    itemBorders = true,
    hudBorders = true,
    auraBorders = true,
    focusCastBorder = true,
    gcdBorders = true,
    topBarBorders = true,
    borderAlpha = 12,
    buttonBorderAlpha = 30,
}

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

-- The validated settings table: missing or wrongly typed values get their default, numbers clamp.
function Config:Load()
    local root = A.DB()
    if type(root.naowh) ~= "table" then root.naowh = {} end
    local db = root.naowh

    for key, default in pairs(self.DEFAULTS) do
        if type(db[key]) ~= type(default) then db[key] = default end
    end
    db.borderAlpha = Clamp(math.floor(db.borderAlpha + 0.5), 0, self.PERCENT)
    db.buttonBorderAlpha = Clamp(math.floor(db.buttonBorderAlpha + 0.5), 0, self.PERCENT)

    self.db = db
    return db
end

function Config:Get()
    return self.db or self:Load()
end

-- Border size steps (Engine/Borders.lua).
Config.LABEL_OF_STEP = A.BORDER_LABEL_OF_STEP
Config.STEP_OF = A.BORDER_STEP_OF

function Config:Reset()
    local db = self:Get()
    for key, value in pairs(self.DEFAULTS) do db[key] = value end
end
