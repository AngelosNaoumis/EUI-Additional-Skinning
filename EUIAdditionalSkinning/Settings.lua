local ADDON, ns = ...
local definitions, resizeAtLogin = {}, {}
local DEFAULT_SIZE, MIN_SIZE, MAX_SIZE = 8, 4, 32
local FONT_KEY, WRAP_KEY = "buttonFontSize", "buttonTextWrapping"

ns.skinSettings = definitions

local function FontSize(value)
    if type(value) ~= "number" or value ~= value then return DEFAULT_SIZE end
    return math.max(MIN_SIZE, math.min(MAX_SIZE, math.floor(value + 0.5)))
end

local function Values(db, id)
    local skins = db.skinSettings
    local entry = type(skins) == "table" and skins[id]
    return type(entry) == "table" and entry or nil
end

local function RemoveEntry(db, key, id)
    local group = db[key]
    if type(group) ~= "table" then return end
    group[id] = nil
    if next(group) == nil then db[key] = nil end
end

function ns.SupportsButtonTypography(id)
    local skin = ns.skinCatalogByID[id]
    return skin ~= nil and skin.typography == true
end

-- Associate declarative option sections with a known skin.
function ns.RegisterSkinSettings(id, sections, options)
    assert(ns.skinCatalogByID[id], "Unknown skin settings: " .. tostring(id))
    assert(not definitions[id], "Duplicate skin settings: " .. tostring(id))
    definitions[id] = {
        sections = sections or {},
        reset = options and options.reset,
        reload = options and options.reload == true,
    }
end

-- Read one typed setting and use its default if the stored value is absent or invalid.
function ns.SkinSetting(id, key, default)
    local values = Values(ns.DB(), id)
    if values and type(values[key]) == type(default) then return values[key] end
    return default
end

-- Persist only an override. False is a valid override for a default-on setting.
function ns.SetSkinSetting(id, key, value, default)
    local db = ns.DB()
    local values = Values(db, id)
    if value == default or value == nil then
        if not values then return end
        values[key] = nil
        if not next(values) then RemoveEntry(db, "skinSettings", id) end
        return
    end
    if not values then
        if type(db.skinSettings) ~= "table" then db.skinSettings = {} end
        values = {}
        db.skinSettings[id] = values
    end
    values[key] = value
end

function ns.DefaultButtonFontSize()
    return FontSize(ns.DB().defaultButtonFontSize)
end

function ns.SetDefaultButtonFontSize(value)
    local size = FontSize(value)
    ns.DB().defaultButtonFontSize = size ~= DEFAULT_SIZE and size or nil
end

function ns.ButtonFontSelection(id)
    local values = Values(ns.DB(), id)
    local font = values and values[FONT_KEY]
    if font == "addon" then return font end
    if type(font) == "number" then return FontSize(font) end
    return "default"
end

function ns.SetButtonFontSelection(id, value)
    if value ~= "addon" then
        local size = tonumber(value)
        value = size and FontSize(size) or "default"
    end
    ns.SetSkinSetting(id, FONT_KEY, value, "default")
end

function ns.ResolveButtonFontSize(id, originalSize)
    local selection = ns.ButtonFontSelection(id)
    if type(selection) == "number" then return "fixed", selection end
    if selection == "addon" then return "addon", originalSize end
    return "default", ns.DefaultButtonFontSize()
end

-- The global wrapping preference applies when a skin inherits the default.
function ns.DisableButtonTextWrapping()
    return ns.DB().disableButtonTextWrapping == true
end

function ns.SetDisableButtonTextWrapping(on)
    ns.DB().disableButtonTextWrapping = on and true or nil
end

function ns.ButtonTextWrappingSelection(id)
    if not ns.SupportsButtonTypography(id) then return "default" end
    local value = ns.SkinSetting(id, WRAP_KEY, "default")
    if value == "disabled" or value == "enabled" then return value end
    return "default"
end

function ns.SetButtonTextWrappingSelection(id, value)
    if not ns.SupportsButtonTypography(id) then return end
    if value ~= "disabled" and value ~= "enabled" then value = "default" end
    ns.SetSkinSetting(id, WRAP_KEY, value, "default")
end

function ns.ButtonTextWrappingDisabled(id)
    if not ns.SupportsButtonTypography(id) then return false end
    local value = ns.ButtonTextWrappingSelection(id)
    if value == "default" then return ns.DisableButtonTextWrapping() end
    return value == "disabled"
end

function ns.ConfiguredAutoResizeButtonText(id)
    return ns.SupportsButtonTypography(id) and ns.SkinSetting(id, "autoResizeButtonText", false)
end

-- Snapshot the running choice separately from the value pending a reload.
for _, skin in ipairs(ns.skinCatalog) do
    if skin.typography then resizeAtLogin[skin.id] = ns.ConfiguredAutoResizeButtonText(skin.id) end
end

function ns.AutoResizeButtonText(id)
    if not ns.SupportsButtonTypography(id) then return false end
    if resizeAtLogin[id] == nil then resizeAtLogin[id] = ns.ConfiguredAutoResizeButtonText(id) end
    return resizeAtLogin[id]
end

function ns.ButtonFontSelectionLocked(id)
    return ns.AutoResizeButtonText(id) or ns.ConfiguredAutoResizeButtonText(id)
end

function ns.MinimumAutoFontSize(id)
    return FontSize(ns.SkinSetting(id, "minimumAutoFontSize", DEFAULT_SIZE))
end

-- Reset just this skin's preferences, including its legacy style and component tables.
function ns.ResetSkinSettings(id)
    local db = ns.DB()
    RemoveEntry(db, "skinSettings", id)
    RemoveEntry(db, "buttonStyles", id)
    RemoveEntry(db, "skinFeatures", id)
    local definition = definitions[id]
    if definition and definition.reset then definition.reset() end
    if ns.RefreshButtonStyle then ns.RefreshButtonStyle(id) end
    if ns.RefreshButtonTypography then ns.RefreshButtonTypography(id) end
end
