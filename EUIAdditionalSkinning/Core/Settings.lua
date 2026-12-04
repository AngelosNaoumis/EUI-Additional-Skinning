local ADDON, ns = ...
ns.skinSettings = ns.skinSettings or {}

local function ValidKey(key)
    return type(key) == "string" and key ~= ""
end

local function StoredTable(id)
    local root = ns.DB().skinSettings
    return type(root) == "table" and type(root[id]) == "table" and root[id] or nil
end

local function ClearEmpty(id)
    local db = ns.DB()
    local root = db.skinSettings
    if type(root) == "table" and type(root[id]) == "table" and next(root[id]) == nil then
        root[id] = nil
        if next(root) == nil then db.skinSettings = nil end
    end
end

-- Associate declarative option sections with a known skin.
function ns.RegisterSkinSettings(id, sections, options)
    assert(ValidKey(id), "skin id must be a non-empty string")
    assert(type(sections) == "table", "skin settings sections must be a table")
    assert(ns.skinCatalogByID[id], "Unknown skin settings: " .. id)
    assert(not ns.skinSettings[id], "Duplicate skin settings: " .. id)
    options = type(options) == "table" and options or {}
    ns.skinSettings[id] = {sections = sections, reload = options.reload == true, reset = options.reset}
end

local function MatchesDefault(value, default)
    return value == default
end

-- Read one typed setting and use its default if the stored value is absent or invalid.
function ns.SkinSetting(id, key, default)
    local stored = StoredTable(id)
    local value = stored and stored[key]
    if value == nil or (default ~= nil and type(value) ~= type(default)) then return default end
    return value
end

-- Persist only an override. False is a valid override for a default-on setting.
function ns.SetSkinSetting(id, key, value, default)
    if not (ValidKey(id) and ValidKey(key)) then return end
    local db = ns.DB()
    if value == nil or (default ~= nil and MatchesDefault(value, default)) then
        if type(db.skinSettings) == "table" and type(db.skinSettings[id]) == "table" then
            db.skinSettings[id][key] = nil
            ClearEmpty(id)
        end
        return
    end
    db.skinSettings = type(db.skinSettings) == "table" and db.skinSettings or {}
    db.skinSettings[id] = type(db.skinSettings[id]) == "table" and db.skinSettings[id] or {}
    db.skinSettings[id][key] = value
end

-- Reset just this skin's preferences, including its legacy style and component tables.
function ns.ResetSkinSettings(id)
    if not ValidKey(id) then return end
    local db = ns.DB()
    for _, field in ipairs({"buttonStyles", "skinFeatures", "skinSettings"}) do
        if type(db[field]) == "table" then
            db[field][id] = nil
            if next(db[field]) == nil then db[field] = nil end
        end
    end
    local entry = ns.skinSettings[id]
    if entry and type(entry.reset) == "function" then entry.reset() end
    if ns.ResetSkinBorderConfig then ns.ResetSkinBorderConfig(id) end
    if ns.RefreshButtonStyle then ns.RefreshButtonStyle(id) end
    if ns.RefreshConfiguredBorders then ns.RefreshConfiguredBorders(id) end
end
