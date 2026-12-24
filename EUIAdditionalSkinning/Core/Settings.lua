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

-- The settings a registered section lists (a table, or a function that builds one).
function ns.SectionSettings(section)
    local source = section.settings or section.rows or section[2] or {}
    if type(source) == "function" then source = source() end
    return source
end

-- The settings with a saved override and an apply callback, read before a reset clears them.
local function OverriddenSettings(id, entry)
    local stored, list = StoredTable(id), {}
    if not (stored and entry) then return list end
    for _, section in ipairs(entry.sections) do
        for _, setting in ipairs(ns.SectionSettings(section)) do
            if setting.key and stored[setting.key] ~= nil and type(setting.apply) == "function" then
                list[#list + 1] = setting
            end
        end
    end
    return list
end

-- Reset just this skin's preferences (switch, button style, features, settings and borders) and
-- apply the defaults of the settings that were changed.
function ns.ResetSkinSettings(id)
    if not ValidKey(id) then return end
    local db = ns.DB()
    local entry = ns.skinSettings[id]
    local changed = OverriddenSettings(id, entry)
    for _, field in ipairs({"buttonStyles", "skinFeatures", "skinSettings"}) do
        if type(db[field]) == "table" then
            db[field][id] = nil
            if next(db[field]) == nil then db[field] = nil end
        end
    end
    if entry and type(entry.reset) == "function" then entry.reset() end
    for _, setting in ipairs(changed) do setting.apply(setting.default) end
    if ns.ResetSkinBorderConfig then ns.ResetSkinBorderConfig(id) end
    if ns.RefreshButtonStyle then ns.RefreshButtonStyle(id) end
    if ns.RefreshConfiguredBorders then ns.RefreshConfiguredBorders(id) end
end

-------------------------------------------------------------------------------
--  Manual border options, shared by the Skins pages and Naowh Forever's page.
--  A manual border config holds EllesmereUI's window-border keys: texture, thickness (a size
--  label), px, r, g, b, a, classColor, offX, offY, shiftX, shiftY, behind. Built from
--  EllesmereUI's own border controls ("blizzardSkin" registry) when its options are loaded.
-------------------------------------------------------------------------------
local THICKNESS_NAMES = {none = "None", thin = "Thin", normal = "Normal", heavy = "Heavy", strong = "Strong"}
local THICKNESS_ORDER = {"none", "thin", "normal", "heavy", "strong"}

-- The style's own shifts for the config's size, shown while no override is set.
local function ShiftDefaults(cfg)
    local _, _, sx, sy = ns.EUI.Call("GetBorderDefaults", "blizzardSkin", cfg.texture or "solid", cfg.thickness or "thin")
    return sx or 0, sy or 0
end

-- A style pick resets what EllesmereUI's action bar page resets (offsets, shifts, exact size)
-- and takes the style's default size, colour and Show Behind.
local function PickBorderStyle(cfg, texture)
    cfg.texture = texture
    cfg.offX, cfg.offY, cfg.shiftX, cfg.shiftY, cfg.px = nil, nil, nil, nil, false
    local size = ns.EUI.Call("GetBorderDefaultSize", "blizzardSkin", texture)
    if type(size) == "number" then size = ns.BORDER_LABEL_OF_STEP[size] end
    if ns.BORDER_STEP_OF[size] then cfg.thickness = size end
    local color, behind = ns.EUI.Call("GetBorderStyleSelectDefaults", texture)
    if type(color) == "table" then
        cfg.r, cfg.g, cfg.b, cfg.a, cfg.classColor = color.r or 0, color.g or 0, color.b or 0, 1, false
        cfg.behind = behind == true
    end
end

-- The manual border rows in EllesmereUI's row format (text, getValue, setValue).
-- spec: get() reads the config, edit() returns it for writing, changed() after an edit,
-- picked() after a style pick (default changed), decorate(row, textured) adds the page's
-- lock, text[id] and tooltip[id] override a row's label and tooltip (ids: style, size,
-- thickness, shiftX, shiftY, color, classColor, behind), thicknessFallback adds a
-- Thickness dropdown when EllesmereUI's size slider is missing.
function ns.ManualBorderRows(spec)
    local Call = ns.EUI.Call
    local Cfg, Edit, Changed = spec.get, spec.edit or spec.get, spec.changed
    local text, tooltip = spec.text or {}, spec.tooltip or {}
    local rows = {}
    local function Add(id, row, textured)
        row.text = text[id] or row.text
        row.tooltip = tooltip[id] or row.tooltip
        spec.decorate(row, textured)
        rows[#rows + 1] = row
    end
    local function Step() return ns.BORDER_STEP_OF[Cfg().thickness or "thin"] or 1 end
    local function Texture() return Cfg().texture or "solid" end

    local values, order = Call("GetBorderTextureDropdown")
    Add("style", {type = "dropdown", text = "Border Style", values = values or {solid = "Solid"},
        order = order or {"solid"}, getValue = Texture,
        setValue = function(texture)
            PickBorderStyle(Edit(), texture)
            ;(spec.picked or Changed)()
        end})
    -- EllesmereUI's size slider and offset rows (EllesmereUIOptions; EUI.INTERNALS).
    local size = Call("BorderPxSliderCfg", {text = "Border Size", getStep = Step,
        setStep = function(step) Edit().thickness = ns.BORDER_LABEL_OF_STEP[step] or "thin" end,
        getTex = Texture, getPx = function() return Cfg().px end,
        setPx = function(v) Edit().px = v end, apply = Changed})
    if size then
        Add("size", size)
    elseif spec.thicknessFallback then
        Add("thickness", {type = "dropdown", text = "Thickness", values = THICKNESS_NAMES, order = THICKNESS_ORDER,
            getValue = function() return Cfg().thickness or "thin" end,
            setValue = function(value) Edit().thickness = value; Changed() end})
    end
    local width, height = Call("BorderOffsetRowCfgs", {addonKey = "blizzardSkin", getTex = Texture, getStep = Step,
        getSizeKey = function() return Cfg().thickness or "thin" end, getPx = function() return Cfg().px end,
        getX = function() return Cfg().offX end, setX = function(v) Edit().offX = v end,
        getY = function() return Cfg().offY end, setY = function(v) Edit().offY = v end,
        apply = Changed})
    if width and height then
        Add("width", width, true)
        Add("height", height, true)
    end
    for _, axis in ipairs({"X", "Y"}) do
        local key, y = "shift" .. axis, axis == "Y"
        local function Default(cfg)
            local sx, sy = ShiftDefaults(cfg)
            if y then return sy end
            return sx
        end
        Add(key, {type = "slider", text = "Shift " .. axis, min = -10, max = 10, step = 1,
            getValue = function()
                local cfg = Cfg()
                if cfg[key] ~= nil then return cfg[key] end
                return Default(cfg)
            end,
            setValue = function(v)
                v = math.floor(v + 0.5)
                Edit()[key] = (v ~= Default(Cfg())) and v or nil
                Changed()
            end}, true)
    end
    Add("color", {type = "colorpicker", text = "Border Color", hasAlpha = true,
        getValue = function()
            local cfg = Cfg()
            return cfg.r or 0, cfg.g or 0, cfg.b or 0, cfg.a or 1
        end,
        setValue = function(r, g, b, a)
            local cfg = Edit()
            cfg.r, cfg.g, cfg.b, cfg.a, cfg.classColor = r, g, b, a or cfg.a, false
            Changed()
        end})
    Add("classColor", {type = "toggle", text = "Class Color",
        getValue = function() return Cfg().classColor == true end,
        setValue = function(on) Edit().classColor = on and true or false; Changed() end})
    Add("behind", {type = "toggle", text = "Show Behind",
        getValue = function() return Cfg().behind == true end,
        setValue = function(on) Edit().behind = on and true or false; Changed() end})
    return rows
end
