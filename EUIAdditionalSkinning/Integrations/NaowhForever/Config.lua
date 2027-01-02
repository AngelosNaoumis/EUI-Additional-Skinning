local ADDON, A = ...
-- The Naowh Forever integration: its namespace, settings and the
-- small colour helpers. Runtime.lua is the styling engine; Auras.lua the aura-icon borders;
-- Options.lua its page in EUI's options. Settings live in EUIAdditionalSkinningDB.naowh and
-- apply after a /reload.
local NS = {}
A.Naowh = NS
NS.NAOWH = "NaowhForever"
NS.NAOWH_COMBAT = "NaowhForever_Combat"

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
    petBar = true,
    petBarHover = true,
    petBarWidth = 200,
    petBarHeight = 24,
    petBarFontSize = 12,
    petBarLevel = true,
}

Config.PET_WIDTH_MIN, Config.PET_WIDTH_MAX = 50, 1000
Config.PET_HEIGHT_MIN, Config.PET_HEIGHT_MAX = 2, 50
Config.PET_FONT_MIN, Config.PET_FONT_MAX = 6, 30

local Clamp = A.Clamp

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
    db.petBarWidth = Clamp(math.floor(db.petBarWidth + 0.5), self.PET_WIDTH_MIN, self.PET_WIDTH_MAX)
    db.petBarHeight = Clamp(math.floor(db.petBarHeight + 0.5), self.PET_HEIGHT_MIN, self.PET_HEIGHT_MAX)
    db.petBarFontSize = Clamp(math.floor(db.petBarFontSize + 0.5), self.PET_FONT_MIN, self.PET_FONT_MAX)

    self.db = db
    return db
end

function Config:Get()
    return self.db or self:Load()
end

function Config:Reset()
    local db = self:Get()
    for key, value in pairs(self.DEFAULTS) do db[key] = value end
end
