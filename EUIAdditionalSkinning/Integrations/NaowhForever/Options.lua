local ADDON, A = ...
-- Naowh Forever's component toggles and divider/button border sliders.
-- Window and HUD border source/manual settings live on this skin's unified Border sections.
local NS = A.Naowh
local Config = NS.Config

local function DB() return Config:Get() end
local function Changed(what)
    A.SettingChanged(true, what)
    if A.InvalidateBorderStyle then A.InvalidateBorderStyle() end
    if A.RefreshConfiguredBorders then A.RefreshConfiguredBorders("NaowhForever") end
end

local function Toggle(text, key, tooltip, get, set)
    return {type = "toggle", text = text, tooltip = tooltip,
        getValue = get or function() return DB()[key] end,
        setValue = set or function(on) DB()[key] = on and true or false; Changed("this change") end}
end
local function Slider(text, key, max, tooltip)
    return {type = "slider", text = text, tooltip = tooltip, min = 0, max = max, step = 1,
        getValue = function() return DB()[key] end,
        setValue = function(value) DB()[key] = math.floor(value + 0.5); Changed("this change") end}
end

local SECTIONS = {
    {"APPEARANCE", {
        Toggle("Use EllesmereUI font", "useFont", "Use EllesmereUI's selected font in Naowh Forever."),
        Toggle("Use EllesmereUI colors", "useColors", "Apply EllesmereUI's palette and accent colors."),
        Toggle("Use EllesmereUI window shells", "useShell", "Use neutral window backgrounds while keeping native Naowh borders."),
        Toggle("Dark item-button plates", "itemPlates", "Place a dark slot behind supported item buttons."),
        Slider("Divider strength", "borderAlpha", Config.PERCENT, "Naowh Forever's divider and inner line strength, in percent."),
        Slider("Button-border strength", "buttonBorderAlpha", Config.PERCENT, "Naowh Forever's button border strength, in percent."),
    }},
    {"SKINNED COMPONENTS", {
        Toggle("Naowh window borders", "windowBorders", "Use the EllesmereUI window border on Naowh windows with a themed shell."),
        Toggle("General element borders", "genericBorders", "Other supported Naowh buttons, bars and outlined elements."),
        Toggle("Item-button borders", "itemBorders", "Borders on consumable and other item-bar buttons."),
        Toggle("HUD and tracker borders", "hudBorders", "Supported HUD cards, timers, trackers and status elements."),
        Toggle("PvP and Raid aura borders", "auraBorders", "Aura icons, during their safe initialization phase."),
        Toggle("Focus cast-bar border", "focusCastBorder", "One joined border around the focus cast bar and icon."),
        Toggle("GCD tracker borders", "gcdBorders", "Dynamically pooled GCD tracker icons."),
        Toggle("Top-bar group borders", "topBarBorders", "The left, center and right top-bar groups."),
    }},
}

A.RegisterSkinSettings("NaowhForever", SECTIONS, {reload = true, reset = function() Config:Reset() end})
