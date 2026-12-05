local _, ns = ...
-- The damage meter card's options on the Skins page: its switch with the settings under its three
-- dots, and Hide EllesmereUI Damage Meters beside it. Every change applies at once.

local K, R = ns.Meter.Kit, ns.Meter.Runtime
local O = {}
ns.Meter.Options = O

local MODES = {solo = "Show Solo", everywhere = "Show Everywhere"}
local SHOW = {always = "Always", auto = "In a Fight"}
local SESSIONS = {current = "This Fight", overall = "Overall"}
local POSITIONS = {bottom = "Bottom", top = "Top", leftTop = "Left Top", rightTop = "Right Top",
    leftBottom = "Left Bottom", rightBottom = "Right Bottom"}
local COLORS = {class = "Class", accent = "Accent", custom = "Custom"}
local CORNERS = {placed = "As Placed", topLeft = "Top Left", topRight = "Top Right",
    bottomLeft = "Bottom Left", bottomRight = "Bottom Right"}

local function Refresh()
    if ns.RefreshOptions then ns.RefreshOptions() end
end

local function Changed()
    R.Apply()
end

-- A setting's get and set, applied at once.
local function Bind(key, refresh)
    return function() return K.Get(key) end, function(value)
        K.Set(key, value)
        Changed()
        if refresh then Refresh() end
    end
end

local function MasterReason()
    if not ns.IsEnabled() then return "Turn on Enable Skinning." end
end

local function HideReason()
    return MasterReason()
        or (not K.Get("on") and "Turn on Damage Meter Card first.")
        or (not ns.EUI.HasDamageMeterToggle() and "Needs EllesmereUI Damage Meters (enable it and reload).")
        or nil
end

function O.CardRow()
    return {
        type = "toggle", text = "Damage Meter Card",
        tooltip = "A card with your own damage: your skills, your pet, the fight and your best DPS. Move it in EllesmereUI's Unlock Mode.",
        disabled = function() return MasterReason() ~= nil end,
        disabledTooltip = MasterReason, rawTooltip = true,
        getValue = function() return K.Get("on") end,
        setValue = function(on)
            K.Set("on", on and true or false)
            Changed()
            Refresh()
        end,
    }
end

function O.HideRow()
    return {
        type = "toggle", text = "Hide EllesmereUI Damage Meters",
        tooltip = "Hides EllesmereUI's damage meter windows where the card shows: while solo with Show Solo, always with Show Everywhere.",
        disabled = function() return HideReason() ~= nil end,
        disabledTooltip = HideReason, rawTooltip = true,
        getValue = function() return HideReason() == nil and K.Get("hideEUI") end,
        setValue = function(on)
            K.Set("hideEUI", on and true or false)
            Changed()
        end,
    }
end

local function Row(kind, label, tooltip, key, extra)
    local row = {type = kind, label = label, tooltip = tooltip}
    row.get, row.set = Bind(key, extra and extra.refresh)
    for k, v in pairs(extra or {}) do row[k] = v end
    return row
end

local function Own() return K.Get("follow") end

function O.Sections()
    local card = {
        Row("dropdown", "Show", "Show Solo: only while you play solo. Show Everywhere: in groups too.", "mode",
            {values = MODES, order = {"solo", "everywhere"}}),
        Row("dropdown", "When It Shows", "Always, or only in a fight and a few seconds after it.", "show",
            {values = SHOW, order = {"always", "auto"}, refresh = true}),
        Row("slider", "Seconds Shown After a Fight", "How long the card stays once the fight ends.", "hideAfter",
            {min = 0, max = 60, step = 1, hidden = function() return K.Get("show") ~= "auto" end}),
        Row("dropdown", "Damage Session", "The current fight, or all fights the game's damage meter keeps.", "session",
            {values = SESSIONS, order = {"current", "overall"}}),
        Row("toggle", "Match EllesmereUI Meter Width", "The card takes the width of EllesmereUI's first damage meter window.",
            "matchEUI", {refresh = true}),
        Row("slider", "Width", "The card's width.", "width",
            {min = K.MIN_W, max = K.MAX_W, step = 2, hidden = function() return K.Get("matchEUI") end}),
        Row("dropdown", "Anchor Point", "The corner that stays put: the card grows away from it. As Placed: where Unlock Mode pins it.",
            "anchor", {values = CORNERS, order = R.CORNER_ORDER}),
        Row("slider", "Skills Shown", "How many of your skills the card lists after a fight.", "skills",
            {min = 0, max = 12, step = 1}),
        Row("toggle", "You Against Your Target", "In a fight: your health and your target's, side by side.", "duel"),
        Row("toggle", "DPS Gauge", "Your damage per second against your best fight.", "gauge"),
    }
    local function NoThreat() return not K.Get("threat") end
    local threat = {
        Row("toggle", "Show Threat Meter", "With EllesmereUI's damage meters hidden, threat beside the card, with a tab to slide it out.",
            "threat", {refresh = true}),
        Row("toggle", "Show on Combat", "Opens the threat meter in every fight and puts it back as it was after. Off: only the small button on the threat meter shows or hides it.",
            "threatCombat", {hidden = NoThreat}),
        Row("dropdown", "Position", "Where the threat meter sits. Left and Right Top line up with the card's top; Left and Right Bottom with its bottom.",
            "threatPos", {values = POSITIONS, order = ns.Meter.Threat.POSITIONS, hidden = NoThreat}),
    }
    local look = {
        Row("toggle", "Follow EllesmereUI's Meter", "Rows take EllesmereUI's damage meter row height, text size, bar texture and colours.",
            "follow", {refresh = true}),
        Row("slider", "Row Height", "How tall each skill's row is.", "rowHeight", {min = 12, max = 48, step = 1, hidden = Own}),
        Row("slider", "Text Size", "The size of the rows' words.", "textSize", {min = 7, max = 24, step = 1, hidden = Own}),
        Row("dropdown", "Bar Color", "Your bars in your class colour, EllesmereUI's accent or your own.", "barColor",
            {values = COLORS, order = {"class", "accent", "custom"}, hidden = Own, refresh = true}),
        {type = "colorpicker", label = "Custom Color", tooltip = "Your bars' colour with Bar Color set to Custom.",
            hidden = function() return Own() or K.Get("barColor") ~= "custom" end,
            get = function()
                local c = K.Get("barCustom") or K.CUSTOM
                return c[1], c[2], c[3]
            end,
            set = function(r, g, b)
                K.Set("barCustom", {r, g, b})
                Changed()
            end},
        Row("slider", "Empty Part", "How solid each bar's empty part is, in percent.", "track",
            {min = 0, max = 100, step = 5, hidden = Own}),
    }
    return {
        {title = "DAMAGE METER CARD", rows = card},
        -- Threat shows only with EllesmereUI's damage meters hidden.
        {title = "THREAT METER CARD", rows = threat, hidden = function() return not K.Get("hideEUI") end},
        {title = "LOOK", rows = look},
        {title = "ATTACHED ELEMENTS", rows = {
            Row("toggle", "Hide With EllesmereUI's Meter", "Other addons' frames attached to EllesmereUI's damage meter windows hide when those windows hide.",
                "attachedEUI"),
            Row("toggle", "Hide With the Card", "Other addons' frames attached to this card hide when the card hides.",
                "attachedCard"),
        }},
        {title = "RESET", stackLast = true, rows = {
            {type = "button", label = "Reset Best DPS", action = R.ResetRecord},
            {type = "button", label = "Reset to Defaults", action = function()
                K.Reset()
                Changed()
                Refresh()
            end},
        }},
    }
end
