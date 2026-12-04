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

-- The style's own offsets and shifts for the manual border's size (EllesmereUI's "blizzardSkin"
-- registry, matching EllesmereUI Windows), shown while no override is set.
local function ShiftDefaults()
    local E = _G.EllesmereUI
    local m = M()
    if not E.GetBorderDefaults then return 0, 0 end
    local ok, _, _, sx, sy = pcall(E.GetBorderDefaults, "blizzardSkin", m.texture, m.thickness)
    if not ok then return 0, 0 end
    return sx or 0, sy or 0
end
local function Shift(text, key, pick)
    return ManualCfg({type = "slider", text = text, min = -10, max = 10, step = 1,
        tooltip = "Moves the textured border. Matches the default unless changed.",
        getValue = function()
            local v = M()[key]
            if v ~= nil then return v end
            return pick(ShiftDefaults())
        end,
        setValue = function(v)
            v = math.floor(v + 0.5)
            M()[key] = (v ~= pick(ShiftDefaults())) and v or nil
            Changed("this border")
        end}, true)
end

-- A style pick resets what EllesmereUI's action bar page resets: offsets, shifts and exact size,
-- and takes the style's default size, colour and Show Behind.
local function PickStyle(v)
    local E = _G.EllesmereUI
    local m = M()
    m.texture = v
    m.offX, m.offY, m.shiftX, m.shiftY, m.px = nil, nil, nil, nil, false
    if E.GetBorderDefaultSize then
        local ok, size = pcall(E.GetBorderDefaultSize, "blizzardSkin", v)
        if ok and type(size) == "number" then size = Config.LABEL_OF_STEP[size] end
        if ok and Config.STEP_OF[size] then m.thickness = size end
    end
    if E.GetBorderStyleSelectDefaults then
        local ok, color, behind = pcall(E.GetBorderStyleSelectDefaults, v)
        if ok and type(color) == "table" then
            m.r, m.g, m.b, m.a, m.classColor = color.r or 0, color.g or 0, color.b or 0, 1, false
            m.behind = behind == true
        end
    end
    Changed("this border")
end

-- Manual border option set (EllesmereUI's Blizzard Skin registry), built from
-- EllesmereUI's own border controls, which exist once its options are loaded (page build time).
local function ManualRows()
    local E = _G.EllesmereUI
    local rows = {}
    local values, order
    if E.GetBorderTextureDropdown then values, order = E.GetBorderTextureDropdown() end
    rows[#rows + 1] = ManualCfg({type = "dropdown", text = "Border Style", values = values or {solid = "Solid"},
        order = order or {"solid"}, getValue = function() return M().texture end, setValue = PickStyle})
    local function Step() return Config.STEP_OF[M().thickness] or 1 end
    if E.BorderPxSliderCfg then
        rows[#rows + 1] = ManualCfg(E.BorderPxSliderCfg{text = "Border Size",
            getStep = Step, setStep = function(step) M().thickness = Config.LABEL_OF_STEP[step] or "thin" end,
            getTex = function() return M().texture end,
            getPx = function() return M().px end, setPx = function(v) M().px = v end,
            apply = function() Changed("this border") end})
    end
    if E.BorderOffsetRowCfgs then
        local width, height = E.BorderOffsetRowCfgs{addonKey = "blizzardSkin",
            getTex = function() return M().texture end, getStep = Step,
            getSizeKey = function() return M().thickness end, getPx = function() return M().px end,
            getX = function() return M().offX end, setX = function(v) M().offX = v end,
            getY = function() return M().offY end, setY = function(v) M().offY = v end,
            apply = function() Changed("this border") end}
        rows[#rows + 1] = ManualCfg(width, true)
        rows[#rows + 1] = ManualCfg(height, true)
    end
    rows[#rows + 1] = Shift("Shift X", "shiftX", function(x) return x end)
    rows[#rows + 1] = Shift("Shift Y", "shiftY", function(_, y) return y end)
    rows[#rows + 1] = ManualCfg({type = "colorpicker", text = "Border Color", hasAlpha = true,
        getValue = function() local m = M(); return m.r, m.g, m.b, m.a end,
        setValue = function(r, g, b, a)
            local m = M()
            m.r, m.g, m.b, m.a, m.classColor = r, g, b, a or m.a, false
            Changed("this border")
        end})
    rows[#rows + 1] = ManualCfg({type = "toggle", text = "Class Color", tooltip = "Draw the border in your class colour.",
        getValue = function() return M().classColor end,
        setValue = function(on) M().classColor = on and true or false; Changed("this border") end})
    rows[#rows + 1] = ManualCfg({type = "toggle", text = "Show Behind",
        tooltip = "Draw the border under the element's content instead of above it.",
        getValue = function() return M().behind end,
        setValue = function(on) M().behind = on and true or false; Changed("this border") end})
    return rows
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
