local ADDON, A = ...
-- Naowh Forever's Hunter Pet XP, moved out of the XP bar: a bar of its own, centred under the XP
-- bar, with the pet's XP percent inside and, when there is room, its level at the left. Its edges
-- show on the left, right and bottom (its top edge lies on the XP bar's bottom edge). Its width, height and text size are settings, and it can show
-- only while the mouse is over the XP bar or the pet bar.
--
-- Naowh draws the pet's experience in XPBarLook.Pet(bar, width, share), on every XP bar update.
-- That function is post-hooked: Naowh's own line under the fill is faded with alpha and ours is
-- drawn from the same share. Only the live bar (NaowhForeverXPBar) is touched, never the preview in
-- Naowh's settings. Colours are Naowh's own XP bar colours. The edge is the XP bar's own: the
-- configured HUD border (EllesmereUI's border) while Naowh elements get one, with the fill running
-- under it as on the XP bar, else Naowh's Border Color as one-pixel lines with the fill inside them.
local NS = A.Naowh
local Config = NS.Config

local QOL = "NaowhForever_QoL"
local BAR = "NaowhForeverXPBar"
local HIDDEN_BELOW = 0.5 -- a fill narrower than this is hidden (Naowh does the same)
local EDGES = {"left", "right", "bottom"}
local TENTHS = 1000 -- share -> tenths of a percent
local LEVEL_INSET = 6 -- the level text's gap to the bar's edge, and at least twice that to the percent
local FALLBACK_FONT, FALLBACK_FLAGS = "Fonts\\FRIZQT__.TTF", "OUTLINE" -- when the XP bar has no inside font
-- The pet bar sits one strata below the XP bar, so the part of it under the XP bar (its top edge)
-- is covered by the XP bar and its border.

local state = setmetatable({}, {__mode = "k"}) -- XP bar -> our pieces
local hovered = setmetatable({}, {__mode = "k"}) -- our frame -> mouse over it
local hooked

local function Settings()
    local db = Config:Get()
    return db.petBar and db
end

local function Colour(naowh, key)
    local get = naowh and naowh.XPBarColor
    local ok, c = false, nil
    if type(get) == "function" then ok, c = pcall(get, key) end
    if ok and type(c) == "table" and A.IsPlain(c.r) then return c.r, c.g, c.b, c.a or 1 end
end

local function ApplyHover(parts)
    local show = not parts.hoverOnly or hovered[parts.holder] or (parts.zone and hovered[parts.zone])
    local alpha = show and 1 or 0
    if parts.holder:GetAlpha() ~= alpha then parts.holder:SetAlpha(alpha) end
end

local function Track(parts, frame)
    frame:SetScript("OnEnter", function() hovered[frame] = true; ApplyHover(parts) end)
    frame:SetScript("OnLeave", function() hovered[frame] = nil; ApplyHover(parts) end)
end

-- Motion only: clicks fall through to the XP bar, and the XP bar still sees the mouse arrive
-- (its own hover texts and breakdown).
local function MotionOnly(frame)
    if frame.SetMouseClickEnabled then frame:SetMouseClickEnabled(false) end
    if frame.SetMouseMotionEnabled then frame:SetMouseMotionEnabled(true) end
end

local function Build(bar, db)
    local holder = CreateFrame("Frame", nil, bar)
    A.OwnFrames[holder] = true
    local parts = {holder = holder, hoverOnly = db.petBarHover, lines = {}}
    parts.back = holder:CreateTexture(nil, "BACKGROUND")
    parts.back:SetAllPoints()
    parts.fill = holder:CreateTexture(nil, "ARTWORK")
    parts.fill:SetColorTexture(1, 1, 1, 1) -- until Naowh's bar texture is known
    for _, edge in ipairs(EDGES) do
        local line = holder:CreateTexture(nil, "OVERLAY")
        line:SetColorTexture(1, 1, 1, 1)
        A.PixelLine(line)
        line:Hide()
        parts.lines[edge] = line
    end
    parts.text = holder:CreateFontString(nil, "OVERLAY")
    parts.text:SetPoint("CENTER")
    parts.level = holder:CreateFontString(nil, "OVERLAY")
    parts.level:SetPoint("LEFT", LEVEL_INSET, 0)
    parts.level:Hide()
    if db.petBarHover then
        MotionOnly(holder)
        Track(parts, holder)
        -- A motion layer over the XP bar, passing the mouse on to it. Without motion propagation
        -- the layer would hide the mouse from the XP bar, so it is left out and only the pet
        -- bar's own spot reveals it.
        local zone = CreateFrame("Frame", nil, bar)
        if zone.SetPropagateMouseMotion then
            A.OwnFrames[zone] = true
            zone:SetAllPoints(bar)
            zone:SetPropagateMouseMotion(true)
            MotionOnly(zone)
            Track(parts, zone)
            parts.zone = zone
        else
            zone:Hide()
        end
    end
    state[bar] = parts
    return parts
end

local function ShowLines(parts, show)
    if parts.linesShown == show then return end
    parts.linesShown = show
    for _, key in ipairs(EDGES) do parts.lines[key]:SetShown(show) end
end

-- Returns the edge thickness and whether it is EllesmereUI's border (drawn inside the frame on all
-- four sides, so the pet bar moves up by that much to lay its top edge on the XP bar's).
local function PaintEdge(parts, naowh, db)
    local holder = parts.holder
    if db.genericBorders then
        ShowLines(parts, false)
        local style = A.GetConfiguredBorderStyle("NaowhForever", "hud")
        if style and A.ApplyConfiguredBorder(holder, "NaowhForever", "hud") then
            return math.max(1, style.size) * A.OnePixel(holder), true
        end
        return 0, false -- the HUD border is off: the XP bar has none either
    end
    ShowLines(parts, true)
    local r, g, b, a = Colour(naowh, "xpBarBorderColor")
    if not r then r, g, b, a = 0, 0, 0, 1 end
    if parts.r ~= r or parts.g ~= g or parts.b ~= b or parts.a ~= a then
        parts.r, parts.g, parts.b, parts.a = r, g, b, a
        for _, key in ipairs(EDGES) do parts.lines[key]:SetVertexColor(r, g, b, a) end
    end
    return A.OnePixel(holder), false
end

local function Paint(parts, naowh, line)
    local texture = line and line.GetTexture and line:GetTexture()
    if texture and parts.texture ~= texture then
        parts.texture = texture
        parts.fill:SetTexture(texture)
    end
    -- Runs on every XP update: colours are written only when they change.
    local fr, fg, fb = Colour(naowh, "xpBarPetColor")
    if fr and (parts.fr ~= fr or parts.fg ~= fg or parts.fb ~= fb) then
        parts.fr, parts.fg, parts.fb = fr, fg, fb
        parts.fill:SetVertexColor(fr, fg, fb, 1)
    end
    local br, bg, bb = Colour(naowh, "xpBarBgColor")
    if br and (parts.br ~= br or parts.bg ~= bg or parts.bb ~= bb) then
        parts.br, parts.bg, parts.bb = br, bg, bb
        parts.back:SetColorTexture(br, bg, bb, 1)
    end
end

-- Before the border is drawn, so its frames start in the same strata (and after a strata change).
local function Strata(holder, bar)
    local strata = A.STRATA_BELOW[bar:GetFrameStrata()]
    if strata and holder:GetFrameStrata() ~= strata then holder:SetFrameStrata(strata) end
end

local function Layout(parts, bar, width, height, edge, joined)
    local holder = parts.holder
    if parts.width ~= width or parts.height ~= height then
        parts.width, parts.height = width, height
        holder:SetSize(width, height)
    end
    if parts.edge == edge and parts.joined == joined then return end
    parts.edge, parts.joined = edge, joined
    holder:ClearAllPoints()
    holder:SetPoint("TOP", bar, "BOTTOM", 0, joined and edge or 0)
    local lines = parts.lines
    lines.left:ClearAllPoints()
    lines.left:SetPoint("TOPLEFT"); lines.left:SetPoint("BOTTOMLEFT"); lines.left:SetWidth(edge)
    lines.right:ClearAllPoints()
    lines.right:SetPoint("TOPRIGHT"); lines.right:SetPoint("BOTTOMRIGHT"); lines.right:SetWidth(edge)
    lines.bottom:ClearAllPoints()
    lines.bottom:SetPoint("BOTTOMLEFT"); lines.bottom:SetPoint("BOTTOMRIGHT"); lines.bottom:SetHeight(edge)
    -- Under EllesmereUI's border the fill starts at the frame's edge, as on the XP bar: a textured
    -- border's art does not reach exactly `edge` inward, and a fill inset by `edge` left a strip of
    -- the dark track between the art and the fill. Its top stays below the XP bar's edge.
    local inset = joined and 0 or edge
    parts.fill:ClearAllPoints()
    parts.fill:SetPoint("TOPLEFT", inset, joined and -edge or 0)
    parts.fill:SetPoint("BOTTOMLEFT", inset, inset)
end

-- The fill's full width: the whole frame under EllesmereUI's border, else inside the edges.
local function FillSpan(width, edge, joined)
    if joined then return width end
    return math.max(width - 2 * edge, 0)
end

-- EllesmereUI puts a textured border's frame at its owner's level, where the owner's own fill can
-- draw over it. One level above keeps the art on top.
local function RaiseBorder(holder)
    local _, backdrop = A.GetConfiguredBorderHosts(holder)
    if not backdrop or backdrop == holder then return end
    local level = holder:GetFrameLevel() + 1
    if backdrop:GetFrameLevel() ~= level then backdrop:SetFrameLevel(level) end
end

-- The percent in the XP bar's own inside font, at the chosen size.
local function Text(parts, bar, size, share)
    local text = parts.text
    local path, flags
    if bar.pct and bar.pct.GetFont then
        local font, _, outline = bar.pct:GetFont()
        path, flags = font, outline
    end
    if not path then path, flags = FALLBACK_FONT, FALLBACK_FLAGS end
    if parts.fontPath ~= path or parts.fontSize ~= size or parts.fontFlags ~= flags then
        parts.fontPath, parts.fontSize, parts.fontFlags = path, size, flags
        text:SetFont(path, size, flags)
        parts.level:SetFont(path, size, flags)
    end
    local tenths = math.floor(share * TENTHS + 0.5)
    if parts.tenths ~= tenths then
        parts.tenths = tenths
        text:SetFormattedText("%.1f%%", tenths / 10)
    end
end

-- The pet's level at the bar's left, shown only while it does not crowd the percent in the middle.
local function Level(parts, db)
    local text = parts.level
    local level = db.petBarLevel and UnitLevel("pet")
    if not A.PlainNumber(level) or level < 1 then
        if text:IsShown() then text:Hide() end
        return
    end
    if parts.levelValue ~= level then
        parts.levelValue = level
        text:SetFormattedText(UNIT_LEVEL_TEMPLATE or "Level %d", level)
    end
    local room = (db.petBarWidth - parts.text:GetStringWidth()) / 2 - 3 * LEVEL_INSET
    local fits = text:GetStringWidth() <= room
    if text:IsShown() ~= fits then text:SetShown(fits) end
end

-- Post-hook of XPBarLook.Pet(bar, width, share). share is nil when the pet line is off, there is no
-- hunter pet, or it is at max level.
local function OnPet(bar, _, share)
    if not NS.Live() or bar ~= _G[BAR] then return end
    local db = Settings()
    if not db then return end
    local naowh = _G[NS.NAOWH]
    if bar.pet then bar.pet:SetAlpha(0) end
    if bar.petBack then bar.petBack:SetAlpha(0) end
    local parts = state[bar]
    if share == nil or not A.PlainNumber(share) then
        if parts and parts.holder:IsShown() then parts.holder:Hide() end
        return
    end
    parts = parts or Build(bar, db)
    local width = db.petBarWidth
    Strata(parts.holder, bar)
    Paint(parts, naowh, bar.pet)
    local edge, joined = PaintEdge(parts, naowh, db)
    Layout(parts, bar, width, db.petBarHeight, edge, joined)
    if joined then RaiseBorder(parts.holder) end
    Text(parts, bar, db.petBarFontSize, share)
    Level(parts, db)
    local fill = FillSpan(width, edge, joined) * share
    if fill >= HIDDEN_BELOW then
        if parts.fillWidth ~= fill then
            parts.fillWidth = fill
            parts.fill:SetWidth(fill)
        end
        if not parts.fill:IsShown() then parts.fill:Show() end
    elseif parts.fill:IsShown() then
        parts.fill:Hide()
    end
    if not parts.holder:IsShown() then parts.holder:Show() end
    ApplyHover(parts)
end

local function Install()
    if hooked or not (NS.Live() and Settings()) then return end
    local naowh = _G[NS.NAOWH]
    local look = type(naowh) == "table" and naowh.XPBarLook
    if type(look) ~= "table" or type(look.Pet) ~= "function" then return end
    hooked = true
    hooksecurefunc(look, "Pet", function(...)
        local ok, err = pcall(OnPet, ...)
        if not ok then NS:Report(err) end
    end)
    -- Naowh listens for the pet's experience only; the level is read again when it changes.
    local events = CreateFrame("Frame")
    events:RegisterUnitEvent("UNIT_LEVEL", "pet")
    events:SetScript("OnEvent", function()
        local parts, db = state[_G[BAR] or events], Settings()
        if parts and db and NS.Live() then Level(parts, db) end
    end)
end

A.OnEvent("ADDON_LOADED", function(_, name)
    if name == QOL then Install() end
end)
A.OnEvent("PLAYER_LOGIN", function()
    if A.AddOnLoaded(QOL) then Install() end
end)
