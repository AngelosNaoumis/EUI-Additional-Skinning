local ADDON, A = ...
-- Naowh Forever's declarative three-dot settings. The border style is also what the EllesmereUI
-- window and bag borders draw. Every change is saved at once and applies after /reload.
local NS = A.Naowh
local Config = NS.Config

local function DB() return Config:Get() end
local function M() return Config:Manual() end
local function Changed(what)
    A.SettingChanged(true, what)
    if A.InvalidateBorderStyle then A.InvalidateBorderStyle() end
    if A.RefreshConfiguredBorders then A.RefreshConfiguredBorders("NaowhForever") end
end
local function IsManual()
    local mode = DB().edgeMode
    return mode == "manual" or mode == "solid"
end
local function ManualLocked()
    if not IsManual() then return "Switch Border Source to Manual to customize the border here." end
end
local function ManualDisabled() return ManualLocked() ~= nil end
-- Offsets and shifts exist for textured styles only (as on the action bar page).
local function TexturedLocked()
    local why = ManualLocked()
    if why then return why end
    if M().texture == "solid" then return "Textured border styles only." end
end
local function TexturedDisabled() return TexturedLocked() ~= nil end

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
local function Button(text, onClick)
    return {type = "button", text = text, buttonText = text, onClick = onClick}
end
local function ManualCfg(cfg, textured)
    cfg.disabled = textured and TexturedDisabled or ManualDisabled
    cfg.disabledTooltip = textured and TexturedLocked or ManualLocked
    cfg.rawTooltip = true
    return cfg
end

-- Manual border option set (Core/Settings.lua), locked unless Border Source is Manual;
-- offsets and shifts also need a textured style.
local SHIFT_TIP = "Moves the textured border. Matches the default unless changed."
local function ManualRows()
    return A.ManualBorderRows({
        get = M,
        changed = function() Changed("this border") end,
        decorate = ManualCfg,
        tooltip = {shiftX = SHIFT_TIP, shiftY = SHIFT_TIP,
            classColor = "Draw the border in your class colour.",
            behind = "Draw the border under the element's content instead of above it."},
    })
end

local BORDER_SOURCE_VALUES = {
    default = "Default",
    blizzWin = "EllesmereUI Windows",
    manual = "Manual",
}
local function SourceRow()
    return {type = "dropdown", text = "Border Source",
        tooltip = "Default inherits the global Default border source. Choose EllesmereUI Windows or Manual to override Naowh Forever independently.",
        values = BORDER_SOURCE_VALUES, order = {"default", "blizzWin", "manual"},
        getValue = function()
            local mode = DB().edgeMode
            if mode == "manual" or mode == "solid" then return "manual" end
            if mode == "blizzWin" then return "blizzWin" end
            return "default"
        end,
        setValue = function(value)
            DB().edgeMode = (value == "manual" or value == "blizzWin") and value or "default"
            if A.SetSkinBorderMode then A.SetSkinBorderMode("NaowhForever", value) end
            Changed("this change")
        end}
end
local BORDER_SECTIONS = {
    {"BORDERS", {
        Toggle("Enable custom borders", "useEdges", "EllesmereUI-style borders on Naowh Forever's elements."),
        SourceRow(),
        Slider("Divider strength", "borderAlpha", Config.PERCENT, "Naowh Forever's divider and inner line strength, in percent."),
        Slider("Button-border strength", "buttonBorderAlpha", Config.PERCENT, "Naowh Forever's button border strength, in percent."),
    }},
    {"MANUAL BORDER", ManualRows},
}
local SECTIONS = {
    {"APPEARANCE", {
        Toggle("Use EllesmereUI font", "useFont", "Use EllesmereUI's selected font in Naowh Forever."),
        Toggle("Use EllesmereUI colors", "useColors", "Apply EllesmereUI's palette and accent colors."),
        Toggle("Use EllesmereUI window shells", "useShell", "Use neutral window backgrounds while keeping native Naowh borders."),
        Toggle("Dark item-button plates", "itemPlates", "Place a dark slot behind supported item buttons."),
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
    {"ALL SETTINGS", {
        Button("Enable All", function() Config:SetAll(true); Changed("these changes") end),
        Button("Disable All", function() Config:SetAll(false); A.SettingChanged(false, "these changes") end),
    }},
}

for _, section in ipairs(BORDER_SECTIONS) do SECTIONS[#SECTIONS + 1] = section end
A.RegisterSkinSettings("NaowhForever", SECTIONS, {reload = true, reset = function() Config:Reset() end})
