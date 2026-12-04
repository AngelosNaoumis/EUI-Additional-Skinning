local ADDON, ns = ...
local LABEL = "Additional Skinning"
local MODULE_KEY = "Skins"

local function RefreshOptions()
    local EUI = _G.EllesmereUI
    if not (EUI and EUI.RefreshPage) then return end
    local key = EUI.GetPluginModuleKey and EUI.GetPluginModuleKey(ADDON, MODULE_KEY)
    if key and EUI.GetActiveModule and EUI:GetActiveModule() ~= key then
        if EUI.InvalidateModulePageCache then EUI:InvalidateModulePageCache(key) end
        return
    end
    EUI:RefreshPage()
end

local function MasterOff() return ns.DB().disabled and true or false end

local generation = 0
local function QueueReload(message)
    local EUI = _G.EllesmereUI
    generation = generation + 1
    local mine = generation
    C_Timer.After(0.4, function()
        if mine ~= generation or not EUI.ShowConfirmPopup then return end
        EUI:ShowConfirmPopup({
            title = "Reload Required", message = message,
            confirmText = "Reload Now", cancelText = "Later", reload = true,
        })
    end)
end

function ns.SettingChanged(on, what)
    if on then ns.Apply() end
    RefreshOptions()
    QueueReload((on and "Applying " or "Removing ") .. what .. " requires a UI reload.")
end

local function SkinLockReason(entry)
    if not ns.TargetLoaded(entry) then
        return entry.label .. " is not enabled. Enable it in the AddOns list and reload."
    end
    if MasterOff() then return "Turn on Enable Skinning." end
end

local function SkinRow(entry)
    return {
        type = "toggle", text = entry.label,
        tooltip = "Skin " .. entry.label .. " in the EllesmereUI style. It also needs its toggle under Blizzard Skins+ > Window Skins > Third-Party Addons.",
        disabled = function() return SkinLockReason(entry) ~= nil end,
        disabledTooltip = function() return SkinLockReason(entry) end, rawTooltip = true,
        getValue = function() return ns.IsSwitchedOn(entry.id) end,
        setValue = function(on)
            local db = ns.DB()
            db.skins = db.skins or {}
            if on then db.skins[entry.id] = nil else db.skins[entry.id] = false end
            ns.SettingChanged(on, entry.label .. "'s skin")
        end,
    }
end

local function BorderLockReason()
    if MasterOff() then return "Turn on Enable Skinning." end
end

local function SetBagBorders(on)
    ns.DB().euiBags = on and true or false
    ns.SettingChanged(on, "this border")
end

local function BagBorderRow()
    return {
        type = "toggle", text = "Border EllesmereUI bags",
        tooltip = "Adds EllesmereUI's active window border style to bags, reagent bags, keyring and bank windows so they match Blizzard and Naowh windows.",
        disabled = function() return BorderLockReason() ~= nil end,
        disabledTooltip = BorderLockReason, rawTooltip = true,
        getValue = ns.BagBordersEnabled, setValue = SetBagBorders,
    }
end

local STYLE_NAMES = {gamemenu = "Game Menu", window = "EllesmereUI windows"}
local function ButtonDefaultRow()
    return {
        type = "dropdown", text = "Default button style",
        tooltip = "How buttons in the skinned addons look, unless a skin below has its own choice. EllesmereUI windows (default): the window skins' dark grey button. Game Menu: your EllesmereUI Popup Menu button colour and border, like the Game Menu.",
        values = STYLE_NAMES, order = {"window", "gamemenu"},
        getValue = function() return ns.ButtonStyle() end,
        setValue = function(value)
            ns.DB().buttonStyle = value == "gamemenu" and "gamemenu" or nil
            ns.RefreshButtonStyle()
        end,
    }
end

local function SetButtonStyle(entry, value)
    local db = ns.DB()
    if type(db.buttonStyles) ~= "table" then db.buttonStyles = {} end
    db.buttonStyles[entry.id] = (value == "gamemenu" or value == "window") and value or nil
    if next(db.buttonStyles) == nil then db.buttonStyles = nil end
    ns.RefreshButtonStyle(entry.id)
end

local function SetFeature(entry, feature, on)
    local db = ns.DB()
    if type(db.skinFeatures) ~= "table" then db.skinFeatures = {} end
    if type(db.skinFeatures[entry.id]) ~= "table" then db.skinFeatures[entry.id] = {} end
    if on then db.skinFeatures[entry.id][feature.key] = nil
    else db.skinFeatures[entry.id][feature.key] = false end
    if next(db.skinFeatures[entry.id]) == nil then db.skinFeatures[entry.id] = nil end
    if next(db.skinFeatures) == nil then db.skinFeatures = nil end
    ns.SettingChanged(on, entry.label .. " " .. feature.label:lower())
end

local function CogRow(entry, setting)
    local row = {}
    for key, value in pairs(setting) do row[key] = value end
    row.label = setting.label or setting.text
    row.get = setting.get or setting.getValue
    row.set = setting.set or setting.setValue
    row.action = setting.action or setting.onClick
    if setting.key and not row.get then
        row.get = function() return ns.SkinSetting(entry.id, setting.key, setting.default) end
        row.set = function(value)
            ns.SetSkinSetting(entry.id, setting.key, value, setting.default)
            if setting.apply then setting.apply(value) end
            if setting.reload then ns.SettingChanged(true, setting.label or setting.text) end
        end
    end
    return row
end

local BORDER_MODES = {blizzWin = "EllesmereUI Windows", manual = "Manual"}
local SKIN_BORDER_MODES = {default = "Default", blizzWin = "EllesmereUI Windows", manual = "Manual"}
local BORDER_THICKNESS = {none = "None", thin = "Thin", normal = "Normal", heavy = "Heavy", strong = "Strong"}
local STEP_TO_THICKNESS = {[0] = "none", "thin", "normal", "heavy", "strong"}
local THICKNESS_TO_STEP = {none = 0, thin = 1, normal = 2, heavy = 3, strong = 4}

local function BorderChanged(targetId)
    if ns.InvalidateBorderStyle then ns.InvalidateBorderStyle() end
    if ns.RefreshConfiguredBorders then ns.RefreshConfiguredBorders(targetId) end
end

local function ShiftDefaults(cfg)
    local E = _G.EllesmereUI
    if not (E and E.GetBorderDefaults) then return 0, 0 end
    local ok, _, _, sx, sy = pcall(E.GetBorderDefaults, "blizzardSkin", cfg.texture or "solid", cfg.thickness or "thin")
    if not ok then return 0, 0 end
    return sx or 0, sy or 0
end

local function PickBorderStyle(targetId, texture)
    local E = _G.EllesmereUI
    local cfg = ns.EditBorderConfig(targetId)
    cfg.texture = texture
    cfg.offX, cfg.offY, cfg.shiftX, cfg.shiftY, cfg.px = nil, nil, nil, nil, false
    if E and E.GetBorderDefaultSize then
        local ok, size = pcall(E.GetBorderDefaultSize, "blizzardSkin", texture)
        if ok and type(size) == "number" then size = STEP_TO_THICKNESS[size] end
        if ok and THICKNESS_TO_STEP[size] then cfg.thickness = size end
    end
    if E and E.GetBorderStyleSelectDefaults then
        local ok, color, behind = pcall(E.GetBorderStyleSelectDefaults, texture)
        if ok and type(color) == "table" then
            cfg.r, cfg.g, cfg.b, cfg.a, cfg.classColor = color.r or 0, color.g or 0, color.b or 0, 1, false
            cfg.behind = behind == true
        end
    end
    BorderChanged(targetId); RefreshOptions()
end

local function ManualBorderRows(targetId, isManual)
    local E = _G.EllesmereUI
    local function Cfg() return ns.GetBorderConfig(targetId) end
    local function Edit() return ns.EditBorderConfig(targetId) end
    local function Changed() BorderChanged(targetId) end
    local function Hidden() return not isManual() end
    local function SolidHidden() return Hidden() or (Cfg().texture or "solid") == "solid" end
    local function Step() return THICKNESS_TO_STEP[Cfg().thickness or "thin"] or 1 end

    local manualRows = {}
    local texValues, texOrder
    if E and E.GetBorderTextureDropdown then texValues, texOrder = E.GetBorderTextureDropdown() end
    manualRows[#manualRows + 1] = {
        type = "dropdown", label = "Border Style",
        hidden = Hidden,
        values = texValues or {solid = "Solid"},
        order = texOrder or {"solid"},
        get = function() return Cfg().texture or "solid" end,
        set = function(texture) PickBorderStyle(targetId, texture) end,
    }
    if E and E.BorderPxSliderCfg then
        local pxCfg = E.BorderPxSliderCfg({
            text = "Border Size",
            getStep = Step,
            setStep = function(step) Edit().thickness = STEP_TO_THICKNESS[step] or "thin" end,
            getTex = function() return Cfg().texture or "solid" end,
            getPx = function() return Cfg().px end,
            setPx = function(v) Edit().px = v end,
            apply = Changed,
        })
        pxCfg.label = pxCfg.text
        pxCfg.get, pxCfg.set = pxCfg.getValue, pxCfg.setValue
        pxCfg.hidden = Hidden
        manualRows[#manualRows + 1] = pxCfg
    else
        manualRows[#manualRows + 1] = {
            type = "dropdown", label = "Thickness",
            values = BORDER_THICKNESS, order = {"none", "thin", "normal", "heavy", "strong"},
            hidden = Hidden,
            get = function() return Cfg().thickness or "thin" end,
            set = function(value) Edit().thickness = value; Changed() end,
        }
    end
    if E and E.BorderOffsetRowCfgs then
        local widthCfg, heightCfg = E.BorderOffsetRowCfgs({
            addonKey = "blizzardSkin",
            getTex = function() return Cfg().texture or "solid" end,
            getStep = Step,
            getSizeKey = function() return Cfg().thickness or "thin" end,
            getPx = function() return Cfg().px end,
            getX = function() return Cfg().offX end,
            setX = function(v) Edit().offX = v end,
            getY = function() return Cfg().offY end,
            setY = function(v) Edit().offY = v end,
            apply = Changed,
        })
        for _, cfg in ipairs({widthCfg, heightCfg}) do
            cfg.label = cfg.text
            cfg.get, cfg.set = cfg.getValue, cfg.setValue
            cfg.hidden = SolidHidden
            manualRows[#manualRows + 1] = cfg
        end
    end
    manualRows[#manualRows + 1] = {
        type = "slider", label = "Shift X", min = -10, max = 10, step = 1, hidden = SolidHidden,
        get = function()
            local cfg = Cfg()
            if cfg.shiftX ~= nil then return cfg.shiftX end
            return (ShiftDefaults(cfg))
        end,
        set = function(v)
            v = math.floor(v + 0.5)
            local sx = ShiftDefaults(Cfg())
            Edit().shiftX = (v ~= sx) and v or nil
            Changed()
        end,
    }
    manualRows[#manualRows + 1] = {
        type = "slider", label = "Shift Y", min = -10, max = 10, step = 1, hidden = SolidHidden,
        get = function()
            local cfg = Cfg()
            if cfg.shiftY ~= nil then return cfg.shiftY end
            local _, sy = ShiftDefaults(cfg)
            return sy
        end,
        set = function(v)
            v = math.floor(v + 0.5)
            local _, sy = ShiftDefaults(Cfg())
            Edit().shiftY = (v ~= sy) and v or nil
            Changed()
        end,
    }
    manualRows[#manualRows + 1] = {
        type = "colorpicker", label = "Border Color", hasAlpha = true, hidden = Hidden,
        get = function()
            local cfg = Cfg()
            return cfg.r or 0, cfg.g or 0, cfg.b or 0, cfg.a or 1
        end,
        set = function(r, g, b, a)
            local cfg = Edit()
            cfg.r, cfg.g, cfg.b, cfg.a, cfg.classColor = r, g, b, a or cfg.a, false
            Changed()
        end,
    }
    manualRows[#manualRows + 1] = {
        type = "toggle", label = "Class Colored", hidden = Hidden,
        get = function() return Cfg().classColor == true end,
        set = function(on) Edit().classColor = on and true or false; Changed() end,
    }
    manualRows[#manualRows + 1] = {
        type = "toggle", label = "Behind Frame", hidden = Hidden,
        get = function() return Cfg().behind == true end,
        set = function(on) Edit().behind = on and true or false; Changed() end,
    }
    return manualRows
end

local function PopupSections(entry)
    local sections = {}
    local appearance = {}
    if entry.buttons and not entry.integration then
        appearance[#appearance + 1] = {
            type = "dropdown", label = "Button Style",
            tooltip = "Default follows the button style on the main Skins page.",
            values = {default = "Default", gamemenu = STYLE_NAMES.gamemenu, window = STYLE_NAMES.window},
            order = {"default", "window", "gamemenu"},
            get = function() return ns.SkinButtonSetting(entry.id) end,
            set = function(value) SetButtonStyle(entry, value) end,
        }
    end
    if not entry.integration then
        local isManual = function() return ns.SkinBorderSetting(entry.id) == "manual" end
        appearance[#appearance + 1] = {
            type = "dropdown", label = "Border Source",
            tooltip = "Default follows the Default border source on the main Skins page. Choose EllesmereUI Windows or Manual to override just this skin.",
            values = SKIN_BORDER_MODES, order = {"default", "blizzWin", "manual"},
            get = function() return ns.SkinBorderSetting(entry.id) end,
            set = function(value)
                ns.SetSkinBorderMode(entry.id, value)
                BorderChanged(entry.id); RefreshOptions()
            end,
        }
        for _, row in ipairs(ManualBorderRows(entry.id, isManual)) do appearance[#appearance + 1] = row end
    end
    if #appearance > 0 then
        sections[#sections + 1] = {title = "APPEARANCE", rows = appearance}
    end
    if entry.features then
        local rows = {}
        for _, feature in ipairs(entry.features) do
            rows[#rows + 1] = {
                type = "toggle", label = feature.label, tooltip = feature.tooltip,
                get = function() return ns.SkinFeature(entry.id, feature.key) end,
                set = function(on) SetFeature(entry, feature, on) end,
            }
        end
        sections[#sections + 1] = {title = "COMPONENTS", rows = rows}
    end
    local registered = ns.skinSettings and ns.skinSettings[entry.id]
    if registered then
        for _, section in ipairs(registered.sections) do
            local source = section.settings or section.rows or section[2] or {}
            if type(source) == "function" then source = source() end
            local rows = {}
            for _, setting in ipairs(source) do rows[#rows + 1] = CogRow(entry, setting) end
            if #rows > 0 then
                sections[#sections + 1] = {
                    title = section.title or section.section or section[1],
                    rows = rows, hidden = section.hidden, stackLast = section.stackLast,
                }
            end
        end
    end
    if #sections > 0 then
        sections[#sections + 1] = {
            title = "RESET", stackLast = true,
            rows = {{
                type = "button", label = "Reset to Defaults",
                action = function()
                    local EUI = _G.EllesmereUI
                    local reset = function()
                        ns.ResetSkinSettings(entry.id)
                        local info = ns.skinSettings and ns.skinSettings[entry.id]
                        if entry.features or (info and info.reload) then
                            ns.SettingChanged(true, entry.label .. " settings")
                        else
                            RefreshOptions()
                        end
                    end
                    if EUI.ShowConfirmPopup then
                        EUI:ShowConfirmPopup({
                            title = "Reset " .. entry.label,
                            message = "Reset this skin's settings to their defaults?",
                            confirmText = "Reset", cancelText = "Cancel", onConfirm = reset,
                        })
                    else
                        reset()
                    end
                end,
            }},
        }
    end
    return sections
end

local function BorderDefaultRow()
    return {
        type = "dropdown", text = "Default border source",
        tooltip = "Shared border profile inherited by all skins by default. EllesmereUI Windows follows your EllesmereUI Window Borders; Manual lets you customize it from the settings cog.",
        disabled = function() return BorderLockReason() ~= nil end,
        disabledTooltip = BorderLockReason, rawTooltip = true,
        values = BORDER_MODES, order = {"blizzWin", "manual"},
        getValue = function() return ns.BorderMode() end,
        setValue = function(value)
            ns.SetSkinBorderMode(nil, value)
            BorderChanged(); RefreshOptions()
        end,
    }
end

local function DefaultBorderSections()
    local isManual = function() return ns.BorderMode() == "manual" end
    local rows = {
        {
            type = "dropdown", label = "Border Source",
            tooltip = "Default border profile inherited by all skins unless overridden per skin.",
            values = BORDER_MODES, order = {"blizzWin", "manual"},
            get = function() return ns.BorderMode() end,
            set = function(value)
                ns.SetSkinBorderMode(nil, value)
                BorderChanged(); RefreshOptions()
            end,
        },
    }
    for _, row in ipairs(ManualBorderRows(nil, isManual)) do rows[#rows + 1] = row end
    return {
        {title = "DEFAULT BORDERS", rows = rows},
        {
            title = "RESET", stackLast = true,
            rows = {{
                type = "button", label = "Reset Borders",
                action = function()
                    local db = ns.DB()
                    if type(db.borders) == "table" then
                        local keepHud, keepHudCfg, keepSkins = db.borders.hudMode, db.borders.hud, db.borders.skins
                        db.borders = nil
                        if keepHud or keepHudCfg or keepSkins then
                            db.borders = {mode = "blizzWin", hudMode = keepHud, hud = keepHudCfg, skins = keepSkins}
                        end
                    end
                    BorderChanged(); RefreshOptions()
                end,
            }},
        },
    }
end

local function ElementBorderSections()
    local isManual = function() return ns.HudBorderMode() == "manual" end
    local rows = {
        {
            type = "dropdown", label = "Border Source",
            tooltip = "Shared border style for HUD skins (Battleground Enemies, DBM, and Field Guides). EllesmereUI Windows matches Blizzard & Naowh windows; Manual uses the custom settings below.",
            values = BORDER_MODES, order = {"blizzWin", "manual"},
            get = function() return ns.HudBorderMode() end,
            set = function(value)
                ns.SetSkinBorderMode("hud", value)
                BorderChanged(); RefreshOptions()
            end,
        },
    }
    for _, row in ipairs(ManualBorderRows("hud", isManual)) do rows[#rows + 1] = row end

    return {
        {title = "HUD BORDERS", rows = rows},
        {
            title = "RESET", stackLast = true,
            rows = {{
                type = "button", label = "Reset Borders",
                action = function()
                    ns.ResetSkinBorderConfig("hud")
                    BorderChanged(); RefreshOptions()
                end,
            }},
        },
    }
end

local function ElementBorderRow()
    return {
        type = "dropdown", text = "HUD Borders",
        tooltip = "Shared border style used by HUD skins (Battleground Enemies, DBM, Field Guides) when their per-skin Border Source is Default.",
        disabled = function() return BorderLockReason() ~= nil end,
        disabledTooltip = BorderLockReason, rawTooltip = true,
        values = BORDER_MODES, order = {"blizzWin", "manual"},
        getValue = function() return ns.HudBorderMode() end,
        setValue = function(value)
            ns.SetSkinBorderMode("hud", value)
            BorderChanged(); RefreshOptions()
        end,
    }
end

local function MasterToggle()
    return {
        type = "toggle", text = "Enable Skinning",
        tooltip = "Master switch for every skin in " .. ns.TITLE .. ".",
        getValue = function() return not MasterOff() end,
        setValue = function(on)
            ns.DB().disabled = not on or nil
            ns.SettingChanged(on, "these skins")
        end,
    }
end

local function DebugToggle()
    return {
        type = "toggle", text = "Enable Debug Mode",
        tooltip = "Turns on the developer commands /eas dump, probe and perf.",
        getValue = ns.DebugMode,
        setValue = function(on)
            ns.DB().debug = on and true or nil
            if not on then ns.profiling = false end
        end,
    }
end

local function BuildSkins(_, parent, y)
    local host = _G.EllesmereUI
    local W = host.Widgets

    local function Section(title, gap)
        if gap then
            local _, height = W:Spacer(parent, y, gap)
            y = y - height
        end
        local _, height = W:SectionHeader(parent, title, y)
        y = y - height
    end

    local function AddRow(left, right)
        local row, height = W:DualRow(parent, y, left, right)
        y = y - height
        return row
    end

    Section("GENERAL")
    AddRow(MasterToggle(), DebugToggle())
    local defaultRow = AddRow(ButtonDefaultRow(), BorderDefaultRow())
    if defaultRow and defaultRow._rightRegion and host.BuildInlineCog then
        host.BuildInlineCog(defaultRow._rightRegion, {
            title = "Default Border Settings",
            sections = DefaultBorderSections(),
            minWidth = 280,
            gap = 8,
        })
    end

    Section("SKINS", 10)
    for _, entry in ipairs(ns.skinCatalog) do
        local row = AddRow(SkinRow(entry))
        if row and row._leftRegion and host.BuildInlineCog then
            host.BuildInlineCog(row._leftRegion, {
                title = entry.label .. " Settings",
                sections = PopupSections(entry),
                minWidth = 280,
                gap = 8,
            })
        end
    end

    Section("ELLESMEREUI", 10)
    local borderRow = AddRow(BagBorderRow(), ElementBorderRow())
    if borderRow and borderRow._rightRegion and host.BuildInlineCog then
        host.BuildInlineCog(borderRow._rightRegion, {
            title = "HUD Borders",
            sections = ElementBorderSections(),
            minWidth = 280,
            gap = 8,
        })
    end
    return math.abs(y)
end

local EUI = _G.EllesmereUI
if EUI and EUI.RegisterPlugin then
    EUI.RegisterPlugin(ADDON, {
        label = LABEL,
        modules = {{
            key = MODULE_KEY, title = "Skins",
            description = "Turn skinning on or off, as a whole or per addon. /eas for status.",
            pages = {"Skins"}, buildPage = BuildSkins,
        }},
    })
end

ns.SlashCommands = ns.SlashCommands or {}
ns.SlashCommands.euibags = function(_, Print)
    local on = not ns.BagBordersEnabled()
    ns.DB().euiBags = on
    Print((on and "On" or "Off") .. ": EllesmereUI bag borders. Run /reload to apply.")
end
ns.SlashCommands.options = function(_, Print)
    if not (EUI and EUI.OpenPlugin and EUI.OpenPlugin(ADDON)) then
        Print("Options unavailable: update EllesmereUI.")
    end
end
