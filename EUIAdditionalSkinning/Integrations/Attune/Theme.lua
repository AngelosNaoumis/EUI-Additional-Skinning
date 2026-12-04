local _, root = ...
local ns = root.AttunePort
-- Theme tokens and status palette for Attune, ported 1:1 from BeautifulSkins (UI/Theme.lua,
-- MIT, HeartOfD2). Wired to EllesmereUI's live accent, panel colour and font via ns.S.
local L = ns.L
local unpack = unpack or table.unpack

local Theme = {}
ns.Theme = Theme

local FALLBACK_ACCENT = { 0.047, 0.824, 0.616 }

local function Hex(hex, alpha)
    return {
        tonumber(hex:sub(1, 2), 16) / 255,
        tonumber(hex:sub(3, 4), 16) / 255,
        tonumber(hex:sub(5, 6), 16) / 255,
        alpha or 1,
    }
end

local function Clamp01(v)
    return v < 0 and 0 or (v > 1 and 1 or v)
end

local function DerivePanelColors(tokens, pr, pg, pb)
    tokens.bg[1], tokens.bg[2], tokens.bg[3] = pr, pg, pb
    tokens.bgAlt[1], tokens.bgAlt[2], tokens.bgAlt[3] = Clamp01(pr + 0.025), Clamp01(pg + 0.025), Clamp01(pb + 0.025)
    tokens.control[1], tokens.control[2], tokens.control[3] = Clamp01(pr + 0.035), Clamp01(pg + 0.035), Clamp01(pb + 0.035)
    tokens.inputBg[1], tokens.inputBg[2], tokens.inputBg[3] = math.max(0.01, pr * 0.45), math.max(0.01, pg * 0.45), math.max(0.01, pb * 0.45)
    tokens.canvasBg[1], tokens.canvasBg[2], tokens.canvasBg[3] = math.max(0.01, pr * 0.78), math.max(0.01, pg * 0.78), math.max(0.01, pb * 0.78)
    tokens.sheet[1], tokens.sheet[2], tokens.sheet[3] = pr, pg, pb
    tokens.popup[1], tokens.popup[2], tokens.popup[3] = tokens.bgAlt[1], tokens.bgAlt[2], tokens.bgAlt[3]
end

local function EUITokens(label)
    return {
        label = label, mode = "dark", live = true, inset = 1, pad = 8, borderSize = 1,
        bg = { 0.06, 0.06, 0.07, 0.97 }, bgAlt = { 0.085, 0.085, 0.095, 1 }, border = { 1, 1, 1, 0.08 },
        text = { 1, 1, 1, 0.92 }, textDim = { 1, 1, 1, 0.53 }, header = { 1, 1, 1, 0.78 },
        accent = { FALLBACK_ACCENT[1], FALLBACK_ACCENT[2], FALLBACK_ACCENT[3], 1 }, onAccent = { 0.05, 0.05, 0.06, 1 },
        danger = Hex("e5484d"), control = { 0.095, 0.095, 0.105, 0.9 }, inputBg = { 0.027, 0.027, 0.032, 0.85 },
        canvasBg = { 0.047, 0.047, 0.055, 1 },
    }
end

local function Opaque(T)
    T.sheet = T.sheet or { T.bg[1], T.bg[2], T.bg[3], 1 }
    T.popup = T.popup or { T.bgAlt[1], T.bgAlt[2], T.bgAlt[3], 1 }
end

local T = EUITokens("EllesmereUI")
T.success = Hex("30a46c")
T.white = { 1, 1, 1, 1 }
Opaque(T)
T.baseAccent = { T.accent[1], T.accent[2], T.accent[3] }
T.baseOnAccent = { T.onAccent[1], T.onAccent[2], T.onAccent[3], T.onAccent[4] or 1 }

local function Lum(c)
    local function ch(v) return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
    return 0.2126 * ch(c[1]) + 0.7152 * ch(c[2]) + 0.0722 * ch(c[3])
end

local function Ratio(a, b)
    local la, lb = Lum(a), Lum(b)
    if la < lb then la, lb = lb, la end
    return (la + 0.05) / (lb + 0.05)
end
Theme.ContrastRatio = Ratio

local function AccentText(tokens)
    local a = tokens.accent
    local target = tokens.mode == "light" and 0 or 1
    local c = { a[1], a[2], a[3], 1 }
    for step = 0, 20 do
        local t = step * 0.05
        c[1], c[2], c[3] = a[1] + (target - a[1]) * t, a[2] + (target - a[2]) * t, a[3] + (target - a[3]) * t
        if Ratio(c, tokens.bg) >= 4.5 and Ratio(c, tokens.bgAlt) >= 4.5 then break end
    end
    return c
end

local function Derive(tokens)
    local a = tokens.accent
    tokens.accentText = AccentText(tokens)
    tokens.accentSoft = { a[1], a[2], a[3], 0.22 }
    tokens.select = { a[1], a[2], a[3], 0.16 }
    tokens.thumb = { a[1], a[2], a[3], 0.6 }
    if tokens.mode == "light" then
        tokens.hover = { 0, 0, 0, 0.07 }
        tokens.track = { 0, 0, 0, 0.08 }
    else
        tokens.hover = { 1, 1, 1, 0.06 }
        tokens.track = { 1, 1, 1, 0.06 }
    end
end

local function OnAccentFor(r, g, b)
    local fill, dark, white = { r, g, b }, { 0.05, 0.05, 0.06 }, { 1, 1, 1 }
    if Ratio(dark, fill) >= Ratio(white, fill) then return 0.05, 0.05, 0.06 end
    return 1, 1, 1
end

local function SetAccent(tokens, r, g, b)
    tokens.accent[1], tokens.accent[2], tokens.accent[3], tokens.accent[4] = r, g, b, 1
    tokens.onAccent[1], tokens.onAccent[2], tokens.onAccent[3] = OnAccentFor(r, g, b)
    tokens.onAccent[4] = 1
    Derive(tokens)
end
SetAccent(T, FALLBACK_ACCENT[1], FALLBACK_ACCENT[2], FALLBACK_ACCENT[3])

local liveSignature
local bindings = setmetatable({}, { __mode = "k" })
local listeners = {}

function Theme.Get()
    return T
end

function Theme.FontPath()
    local S = ns.S
    if S and type(S.GetFont) == "function" then
        local ok, p, f = pcall(S.GetFont)
        if ok and type(p) == "string" and p ~= "" then return p, f or "" end
    end
    return STANDARD_TEXT_FONT, ""
end

function Theme.SetFont(fontObject, size)
    local path, flag = Theme.FontPath()
    if fontObject:SetFont(path, size, flag) == false then
        fontObject:SetFont(STANDARD_TEXT_FONT, size, flag)
    end
end

function Theme.Paint(region, color, alpha)
    if not (region and color) then return end
    local a = (color[4] or 1) * (alpha or 1)
    local kind = region:GetObjectType()
    if kind == "FontString" or kind == "EditBox" then
        region:SetTextColor(color[1], color[2], color[3], a)
    else
        region:SetColorTexture(color[1], color[2], color[3], a)
    end
end

local function PixelSize(frame, size)
    if PixelUtil and type(PixelUtil.GetNearestPixelSize) == "function" then
        return PixelUtil.GetNearestPixelSize(size, frame:GetEffectiveScale(), size)
    end
    return size
end

function Theme.Crisp(texture)
    if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(true) end
    if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
end

local function EnsureBox(frame)
    local box = frame.fnBox
    if box then return box end
    box = { edges = {} }
    box.bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    box.bg:SetAllPoints()
    for i = 1, 4 do
        box.edges[i] = frame:CreateTexture(nil, "BORDER", nil, 7)
        Theme.Crisp(box.edges[i])
    end
    local top, bottom, left, right = box.edges[1], box.edges[2], box.edges[3], box.edges[4]
    top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT")
    bottom:SetPoint("BOTTOMLEFT"); bottom:SetPoint("BOTTOMRIGHT")
    left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT")
    right:SetPoint("TOPRIGHT"); right:SetPoint("BOTTOMRIGHT")
    frame.fnBox = box
    return box
end

function Theme.Box(frame, tokens, bgKey, edgeKey, role)
    local box = EnsureBox(frame)
    local art = role and tokens.backdrop and tokens.backdrop[role]
    if art and frame.SetBackdrop then
        frame:SetBackdrop(art.def)
        frame:SetBackdropColor(unpack(art.color))
        frame:SetBackdropBorderColor(unpack(art.edge))
        box.art = art
        box.bg:Hide()
        for i = 1, 4 do box.edges[i]:Hide() end
        return
    end
    if box.art then
        frame:SetBackdrop(nil)
        box.art = nil
    end
    if bgKey and tokens[bgKey] then
        Theme.Paint(box.bg, tokens[bgKey])
        box.bg:Show()
    else
        box.bg:Hide()
    end
    local size = PixelSize(frame, tokens.borderSize or 1)
    for i = 1, 4 do
        local edge = box.edges[i]
        if edgeKey and tokens[edgeKey] then
            if i <= 2 then edge:SetHeight(size) else edge:SetWidth(size) end
            Theme.Paint(edge, tokens[edgeKey])
            edge:Show()
        else
            edge:Hide()
        end
    end
end

function Theme.Edge(frame, color)
    local box = frame.fnBox
    if not box then return end
    if box.art then
        frame:SetBackdropBorderColor(unpack(color or box.art.edge))
    elseif color then
        for i = 1, 4 do Theme.Paint(box.edges[i], color) end
    end
end

local function Run(obj, fn)
    local ok, err = pcall(fn, obj, T)
    if not ok then geterrorhandler()(err) end
end

function Theme.Bind(obj, fn)
    local list = bindings[obj]
    if not list then
        list = {}
        bindings[obj] = list
    end
    list[#list + 1] = fn
    Run(obj, fn)
end

function Theme.Refresh(obj)
    local list = bindings[obj]
    if not list then return end
    for i = 1, #list do Run(obj, list[i]) end
end

local function RepaintAll()
    for obj, list in pairs(bindings) do
        for i = 1, #list do Run(obj, list[i]) end
    end
end

local function Notify()
    for i = 1, #listeners do listeners[i]("eui") end
end

function Theme.OnChange(fn)
    listeners[#listeners + 1] = fn
end

local function ReadEUI()
    local S = ns.S
    local er, eg, eb = FALLBACK_ACCENT[1], FALLBACK_ACCENT[2], FALLBACK_ACCENT[3]
    if S and type(S.GetAccentColor) == "function" then
        local ok, r, g, b = pcall(S.GetAccentColor)
        if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
            er, eg, eb = r, g, b
        end
    end
    local pr, pg, pb
    if S and type(S.GetPanelColor) == "function" then
        local ok, r, g, b = pcall(S.GetPanelColor)
        if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
            pr, pg, pb = r, g, b
        end
    end
    return er, eg, eb, pr, pg, pb
end

function Theme.CheckLive()
    local er, eg, eb, pr, pg, pb = ReadEUI()
    local path, flag = Theme.FontPath()
    local signature = ("%s %s %s|%s %s %s|%s|%s"):format(
        tostring(er), tostring(eg), tostring(eb),
        tostring(pr), tostring(pg), tostring(pb), path, flag)
    if signature == liveSignature then return end
    liveSignature = signature
    if type(pr) == "number" then
        DerivePanelColors(T, pr, pg, pb)
    end
    SetAccent(T, er, eg, eb)
    RepaintAll()
    Notify()
end

---------------------------------------------------------------------------
-- Status palette
---------------------------------------------------------------------------

local STATUS_ORDER = { "modern", "classic" }

local STATUS = {
    modern = {
        done = { stripe = Hex("30a46c"), line = Hex("30a46c") },
        ready = { stripe = Hex("ffb224"), fill = Hex("ffb224", 0.07), edge = Hex("ffb224", 0.55), line = Hex("ffb224") },
        locked = { stripe = Hex("4b5058"), line = Hex("4b5058"), dim = true },
        key_open = {
            stripe = Hex("e5484d"), fill = Hex("e5484d", 0.10), edge = Hex("e5484d"),
            edgeSize = 2, line = Hex("e5484d"),
        },
        key_done = {
            stripe = Hex("3d9bff"), fill = Hex("3d9bff", 0.10), edge = Hex("3d9bff"),
            edgeSize = 2, line = Hex("3d9bff"),
        },
        other_class = { stripe = Hex("4b5058"), line = Hex("4b5058"), dim = true, alpha = 0.5 },
        unknown = { stripeKey = "textDim", lineKey = "textDim" },
    },
    classic = {
        done = { stripe = Hex("5fba46"), fill = Hex("5fba46", 0.30), edge = Hex("5fba46"), line = Hex("63af63") },
        ready = { stripe = Hex("d99b00"), fill = Hex("d99b00", 0.30), edge = Hex("d99b00"), line = Hex("d99b00") },
        locked = { stripe = Hex("666666"), fill = Hex("1a1a1a", 0.5), edge = Hex("666666"), line = Hex("737373") },
        key_open = { stripe = Hex("8e0e13"), fill = Hex("8e0e13", 0.70), edge = Hex("ffffff"), line = Hex("8e0e13") },
        key_done = { stripe = Hex("0e4e93"), fill = Hex("0e4e93", 0.70), edge = Hex("ffffff"), line = Hex("0e4e93") },
        other_class = {
            stripe = Hex("666666"), fill = Hex("1a1a1a", 0.5), edge = Hex("666666"),
            line = Hex("737373"), alpha = 0.5,
        },
        unknown = { stripeKey = "textDim", lineKey = "textDim" },
    },
}

function Theme.StatusScheme()
    local key = ns.Setting("statusScheme", "modern")
    return STATUS[key] and key or "modern"
end

function Theme.Status(state)
    local scheme = STATUS[Theme.StatusScheme()]
    return scheme[state] or scheme.unknown
end

function Theme.StatusSchemes()
    local labels = { modern = L["Modern"], classic = L["Attune classic"] }
    local values, order = {}, {}
    for _, key in ipairs(STATUS_ORDER) do
        values[key] = labels[key]
        order[#order + 1] = key
    end
    return values, order
end

function Theme.SetStatusScheme(key)
    if not STATUS[key] then return false end
    if ns.Setting("statusScheme", "modern") == key then return true end
    ns.SetSetting("statusScheme", key, "modern")
    RepaintAll()
    Notify()
    return true
end

ns.OnReady(function()
    local S = ns.S
    if S and type(S.OnLooksChanged) == "function" then
        S.OnLooksChanged(function()
            if ns.IsLive() then Theme.CheckLive() end
        end)
    end
    Theme.CheckLive()
end)
