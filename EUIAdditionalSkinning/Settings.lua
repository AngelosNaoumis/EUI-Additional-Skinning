local ADDON, ns = ...
local definitions = {}

ns.skinSettings = definitions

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

-- Reset just this skin's preferences, including its legacy style and component tables.
function ns.ResetSkinSettings(id)
    local db = ns.DB()
    RemoveEntry(db, "skinSettings", id)
    RemoveEntry(db, "buttonStyles", id)
    RemoveEntry(db, "skinFeatures", id)
    local definition = definitions[id]
    if definition and definition.reset then definition.reset() end
    if ns.RefreshButtonStyle then ns.RefreshButtonStyle(id) end
end
