local _, ns = ...
-- The damage meter card's shared parts: its settings, its look (EllesmereUI's damage meter rows,
-- or its own), and the text, bar and panel makers the card and the threat rows use.
-- Ported from the meter card of the author's own Daylight UI plugin (AUI).
-- Nothing here runs at load: the card builds only when it is switched on.

local K = {}
ns.Meter = {Kit = K}

K.DEFAULTS = {
    on = false,          -- the card (the Damage Meter Card row)
    mode = "solo",       -- "solo": only while solo; "everywhere"
    hideEUI = true,      -- hide EllesmereUI's damage meters where the card shows
    session = "current", -- "current" or "overall"
    width = 260,
    matchEUI = false,    -- the card's width follows EllesmereUI's damage meter window 1
    anchor = "placed",   -- Anchor Point: "placed" (Unlock Mode's point) or the corner that stays put (Runtime.lua R.CORNERS)
    attachedEUI = false, -- frames anchored to EllesmereUI's meter windows hide with them (Attached.lua)
    attachedCard = false, -- frames anchored to the card hide with it
    show = "always",     -- "always" or "auto" (in a fight and a few seconds after)
    hideAfter = 5,
    threat = true,       -- Show Threat Meter
    threatCombat = true, -- Show on Combat: the threat meter opens in every fight
    threatPos = "top",    -- where the threat sits against the card (Threat.lua T.POSITIONS)
    skills = 5,
    duel = true,
    gauge = true,
    follow = true,       -- rows follow EllesmereUI's damage meter
    rowHeight = 18,
    textSize = 11,
    barColor = "class",  -- "class", "accent" or "custom"
    track = 100,         -- the empty part's strength, percent
}
K.CUSTOM = {0.35, 0.55, 0.8} -- the custom bar colour before one is picked (EllesmereUI's meter default)
K.MIN_W, K.MAX_W = 160, 480
K.TEXT = {title = 18, body = 13, small = 11, tiny = 9}
K.FLAT = "Interface\\Buttons\\WHITE8X8"
K.TRACK_ALPHA = 0.06 -- a bar's empty part at full strength
K.PANEL_ALPHA = 0.75 -- the card's fill without EllesmereUI's damage meters
K.FONT_KEY = "damageMeters" -- EllesmereUI's font setting for its damage meters
K.FALLBACK_FONT = "Fonts\\FRIZQT__.TTF"

-- The card's settings table (created on first write only).
local function Stored()
    local db = ns.DB()
    return type(db.meter) == "table" and db.meter or nil
end

function K.Get(key)
    local stored = Stored()
    local value = stored and stored[key]
    local default = K.DEFAULTS[key]
    if value == nil or (default ~= nil and type(value) ~= type(default)) then return default end
    return value
end

-- Stores only what differs from the default.
function K.Set(key, value)
    local db = ns.DB()
    if value == K.DEFAULTS[key] then value = nil end
    if value == nil and not Stored() then return end
    db.meter = Stored() or {}
    db.meter[key] = value
    if next(db.meter) == nil then db.meter = nil end
end

-- Keeps the switch, the position and the record; everything else goes back to its default.
function K.Reset()
    local stored = Stored()
    if not stored then return end
    local keep = {on = stored.on, pos = stored.pos, record = stored.record}
    ns.DB().meter = next(keep) and keep or nil
end

-- With Match EllesmereUI Meter Width, window 1's width (at least K.MIN_W, the card's own layout
-- needs it); else the Width setting.
function K.Width()
    if K.Get("matchEUI") then
        local width = ns.EUI.DamageMeterWidth()
        if width then return math.max(K.MIN_W, math.floor(width + 0.5)) end
    end
    return math.max(K.MIN_W, math.min(K.MAX_W, tonumber(K.Get("width")) or K.DEFAULTS.width))
end

local function Plain(v) return v ~= nil and ns.IsPlain(v) end
K.Plain = Plain
K.Num = ns.PlainNumber -- a plain number: safe to compare and add

-- Colours ---------------------------------------------------------------------------------

function K.Accent()
    local r, g, b = ns.EUI.Call("GetAccentColor")
    if K.Num(r) and K.Num(g) and K.Num(b) then return r, g, b end
    return ns.Palette.Accent()
end

-- A class colour (EllesmereUI's, with its custom colours), or white.
function K.ClassColor(class)
    if type(class) == "string" and Plain(class) then
        local c = ns.EUI.Call("GetClassColor", class) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
        if type(c) == "table" and K.Num(c.r) then return c.r, c.g, c.b end
    end
    return 1, 1, 1
end

function K.MyColor()
    local _, class = UnitClass("player")
    return K.ClassColor(class)
end

-- Words: "label" (muted captions) or "value" (plain words); anything else is a P.TONES name.
function K.Tone(name)
    if name == "label" then return ns.Palette.Grey("muted") end
    if name == "value" then return ns.Palette.Grey("plain") end
    return ns.Palette.Tone(name)
end

-- The look -----------------------------------------------------------------------------------

-- The rows' look: EllesmereUI's damage meter's (Follow EllesmereUI's Meter), else the card's
-- own settings. Read once per draw into this table.
local look = {rowH = 18, text = 11, texture = K.FLAT, r = 1, g = 1, b = 1, tr = 1, tg = 1, tb = 1, ta = K.TRACK_ALPHA}
K.look = look

local function ColorOf(mode, custom)
    if mode == "accent" then return K.Accent() end
    if mode == "custom" and type(custom) == "table" then
        return custom.r or custom[1] or 1, custom.g or custom[2] or 1, custom.b or custom[3] or 1
    end
    return K.MyColor()
end

function K.ReadLook()
    local meter = K.Get("follow") and ns.EUI.DamageMeterSettings()
    look.follow = meter ~= nil and meter ~= false
    if look.follow then
        look.rowH = math.max(12, math.min(48, tonumber(meter.barHeight) or 18))
        look.text = math.max(7, math.min(24, tonumber(meter.fontSize) or 11))
        look.texture = ns.EUI.DamageMeterBarTexture() or K.FLAT
        local mode = meter.showClassColor ~= false and "class" or (meter.barColorUseAccent ~= false and "accent" or "custom")
        look.r, look.g, look.b = ColorOf(mode, meter.barColor)
        if meter.barBgUseClassColor then look.tr, look.tg, look.tb = K.MyColor()
        else look.tr, look.tg, look.tb = tonumber(meter.barBgR) or 0, tonumber(meter.barBgG) or 0, tonumber(meter.barBgB) or 0 end
        look.ta = tonumber(meter.barBgAlpha) or 0
        return look
    end
    look.rowH = math.max(12, math.min(48, K.Get("rowHeight")))
    look.text = math.max(7, math.min(24, K.Get("textSize")))
    look.texture = K.FLAT
    look.r, look.g, look.b = ColorOf(K.Get("barColor"), K.Get("barCustom") or K.CUSTOM)
    look.tr, look.tg, look.tb = 1, 1, 1
    look.ta = K.TRACK_ALPHA * math.max(0, math.min(100, K.Get("track"))) / 100
    return look
end

-- Text, bars and the panel -------------------------------------------------------------------

function K.Font()
    local path = ns.EUI.Call("GetFontPath", K.FONT_KEY)
    local flags = ns.EUI.Call("GetFontOutlineFlag", K.FONT_KEY)
    return type(path) == "string" and path or K.FALLBACK_FONT, type(flags) == "string" and flags or ""
end

-- A font string of a K.TEXT size (or a number), in EllesmereUI's damage meter font.
function K.Text(parent, size, justify, tone)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    local path, flags = K.Font()
    fs:SetFont(path, K.TEXT[size] or size, flags)
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetTextColor(K.Tone(tone or "value"))
    return fs
end

-- A font string's size, keeping its font and outline.
function K.TextSize(fs, size)
    local path, _, flags = fs:GetFont()
    if path then fs:SetFont(path, size, flags) end
end

-- A status bar with a faint empty part (bar.back).
function K.Bar(parent, height)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetStatusBarTexture(K.FLAT)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    if height then bar:SetHeight(height) end
    bar.back = bar:CreateTexture(nil, "BACKGROUND")
    bar.back:SetAllPoints()
    bar.back:SetColorTexture(1, 1, 1, K.TRACK_ALPHA)
    return bar
end

-- A bar in the look: its texture, colour and empty part.
function K.Paint(bar, r, g, b)
    if bar.texture ~= look.texture then
        bar.texture = look.texture
        bar:SetStatusBarTexture(look.texture)
    end
    bar:SetStatusBarColor(r or look.r, g or look.g, b or look.b)
    bar.back:SetColorTexture(look.tr, look.tg, look.tb, look.ta)
end

-- The panel behind a frame of ours: EllesmereUI's damage meter window fill, and the Default HUD
-- Border (Skins page).
function K.Panel(frame)
    if not frame.fill then
        frame.fill = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
        frame.fill:SetAllPoints()
        ns.OwnFrames[frame] = true
    end
    local meter = ns.EUI.DamageMeterSettings()
    local r, g, b, a
    if meter then
        r, g, b, a = tonumber(meter.bgR) or 0, tonumber(meter.bgG) or 0, tonumber(meter.bgB) or 0, tonumber(meter.bgAlpha) or K.PANEL_ALPHA
    else
        r, g, b = ns.Palette.Panel()
        a = K.PANEL_ALPHA
    end
    frame.fill:SetColorTexture(r, g, b, a)
    if ns.ApplyConfiguredBorder then ns.ApplyConfiguredBorder(frame, "hud", "hud") end
end
