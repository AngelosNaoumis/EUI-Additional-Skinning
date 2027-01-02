local ADDON, A = ...
-- Naowh Forever's component toggles and divider/button border sliders.
-- Window and HUD border source/manual settings live on this skin's unified Border sections.
local NS = A.Naowh
local Config = NS.Config

local function DB() return Config:Get() end
local function Changed(what)
    A.SettingChanged(true, what)
    A.RefreshConfiguredBorders("NaowhForever")
end

local function Toggle(text, key, tooltip, get, set)
    return {type = "toggle", text = text, tooltip = tooltip,
        getValue = get or function() return DB()[key] end,
        setValue = set or function(on) DB()[key] = on and true or false; Changed("this change") end}
end
local function Slider(text, key, max, tooltip, min)
    return {type = "slider", text = text, tooltip = tooltip, min = min or 0, max = max, step = 1,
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
    {"PET EXPERIENCE BAR", {
        Toggle("Pet XP below the XP bar", "petBar",
            "Show your hunter pet's experience as its own bar under the XP bar."),
        Toggle("Show on mouseover", "petBarHover",
            "Show the pet bar only while the mouse is over the XP bar or the pet bar."),
        Slider("Pet bar width", "petBarWidth", Config.PET_WIDTH_MAX, "The pet bar's width.", Config.PET_WIDTH_MIN),
        Slider("Pet bar height", "petBarHeight", Config.PET_HEIGHT_MAX, "The pet bar's height.", Config.PET_HEIGHT_MIN),
        Slider("Pet XP text size", "petBarFontSize", Config.PET_FONT_MAX,
            "The size of the pet's XP percent and level.", Config.PET_FONT_MIN),
        Toggle("Show pet level", "petBarLevel",
            "Show the pet's level at the left of the pet bar. It hides when the bar is too narrow for it."),
    }},
}

A.RegisterSkinSettings("NaowhForever", SECTIONS, {reload = true, reset = function() Config:Reset() end})
