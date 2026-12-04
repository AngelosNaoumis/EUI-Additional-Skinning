local ADDON, ns = ...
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

local function BorderChanged(targetId)
    if ns.InvalidateBorderStyle then ns.InvalidateBorderStyle() end
    if ns.RefreshConfiguredBorders then ns.RefreshConfiguredBorders(targetId) end
end

-- The manual border rows (Core/Settings.lua) in this page's row format, hidden unless the
-- border source is Manual; offsets and shifts also need a textured style.
local function ManualBorderRows(targetId, isManual)
    local function Cfg() return ns.GetBorderConfig(targetId) end
    local function Hidden() return not isManual() end
    local function SolidHidden() return Hidden() or (Cfg().texture or "solid") == "solid" end
    local function Changed() BorderChanged(targetId) end
    return ns.ManualBorderRows({
        get = Cfg,
        edit = function() return ns.EditBorderConfig(targetId) end,
        changed = Changed,
        picked = function() Changed(); RefreshOptions() end,
        thicknessFallback = true,
        text = {classColor = "Class Colored", behind = "Behind Frame"},
        decorate = function(row, textured)
            row.label = row.text
            row.get, row.set = row.getValue, row.setValue
            row.hidden = textured and SolidHidden or Hidden
        end,
    })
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
    local hudRow = AddRow(ElementBorderRow())
    if hudRow and hudRow._leftRegion and host.BuildInlineCog then
        host.BuildInlineCog(hudRow._leftRegion, {
            title = "HUD Borders",
            sections = ElementBorderSections(),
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
    AddRow(BagBorderRow())
    return math.abs(y)
end

local EUI = _G.EllesmereUI
if EUI and EUI.RegisterPlugin then
    EUI.RegisterPlugin(ADDON, {
        label = ns.TITLE,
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
