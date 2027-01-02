-- Naowh Forever pet XP bar (Integrations/NaowhForever/PetXP.lua): Naowh's pet line under the XP bar
-- becomes a bar of its own below the XP bar, with the XP bar's border on its left, right and bottom
-- edges, the pet's XP percent inside, its own height, the XP bar's width or its own, and an optional
-- mouseover mode. Only the live bar is touched.
local function Fake()
    local naowh = {THEME = {}}
    function naowh.Border() return {_frame = {SetAlpha = function() end}, SetColor = function() end} end
    function naowh.UIFontPath() return 'naowh-font' end
    local colours = {
        xpBarPetColor = {r = 0.2, g = 0.6, b = 1, a = 1},
        xpBarBgColor = {r = 0.05, g = 0.05, b = 0.05, a = 1},
        xpBarBorderColor = {r = 0.3, g = 0.3, b = 0.3, a = 1},
    }
    function naowh.XPBarColor(key) return colours[key] end
    naowh.XPBarLook = {Pet = function() end}
    return naowh
end

local function Bar(T, name)
    local bar = T.Frame('Frame', nil, name)
    bar.track = T.Frame('Frame', bar)
    bar.pet = T.Texture(bar.track, 'ARTWORK')
    bar.pet:SetTexture('naowh-bar-texture')
    bar.petBack = T.Texture(bar.track, 'BACKGROUND')
    bar.pct = T.FontString(bar, '22.5%')
    bar.pct:SetFont('naowh-inside-font', 14, 'OUTLINE')
    return bar
end

-- Our frames are the bar's children that are not Naowh's track.
local function Ours(bar)
    local found = {}
    for _, child in ipairs({bar:GetChildren()}) do
        if child ~= bar.track then found[#found + 1] = child end
    end
    return found
end

-- The percent is made first, the level after it.
local function Regions(holder)
    local lines, fill, text, level = {}, nil, nil, nil
    for _, region in ipairs({holder:GetRegions()}) do
        if region:GetObjectType() == 'FontString' then
            if text then level = region else text = region end
        elseif region:GetDrawLayer() == 'OVERLAY' then lines[#lines + 1] = region
        elseif region:GetDrawLayer() == 'ARTWORK' then fill = region end
    end
    return lines, fill, text, level
end

local borders
local petLevel = 42
local function Start(db)
    local T = dofile('tests/support.lua')
    UnitLevel = function(unit) return unit == 'pet' and petLevel or 60 end
    T.enabled.NaowhForever = true
    borders = {}
    EUIAdditionalSkinningDB = nil -- each case starts from the defaults
    -- A textured border: EllesmereUI's backdrop frame, at its owner's level.
    EllesmereUI._bdBorderData = setmetatable({}, {__mode = 'k'})
    EllesmereUI.ApplyBorderStyle = function(frame, size)
        borders[frame] = size
        local backdrop = EllesmereUI._bdBorderData[frame] or T.Frame('Frame', frame)
        backdrop:SetFrameLevel(frame:GetFrameLevel())
        EllesmereUI._bdBorderData[frame] = backdrop
    end
    local A = T.Load()
    T.Fire('ADDON_LOADED', T.ADDON)
    for key, value in pairs(db or {}) do A.Naowh.Config:Get()[key] = value end
    local naowh = Fake()
    NaowhForever = naowh
    T.loaded.NaowhForever = true
    T.Fire('ADDON_LOADED', 'NaowhForever')
    T.loaded.NaowhForever_QoL = true
    T.Fire('ADDON_LOADED', 'NaowhForever_QoL')
    return T, A, naowh
end

-- 0. Defaults: on, shown on mouseover, 200 wide, 24 tall, text size 12.
local T, A, naowh = Start()
local D = A.Naowh.Config.DEFAULTS
assert(D.petBar == true and D.petBarHover == true and D.petBarWidth == 200 and D.petBarHeight == 24
    and D.petBarFontSize == 12 and D.petBarLevel == true and D.petBarMatchWidth == nil, 'pet bar defaults changed')

-- 1. With the HUD border: EllesmereUI's border on the pet bar, its top edge laid on the XP bar's.
T, A, naowh = Start({petBarHover = false, petBarWidth = 400})
local bar = Bar(T, 'NaowhForeverXPBar')
naowh.XPBarLook.Pet(bar, 400, 0.5)
assert(bar.pet:GetAlpha() == 0 and bar.petBack:GetAlpha() == 0, "Naowh's pet line was not faded")
local ours = Ours(bar)
assert(#ours == 1, 'expected one holder without mouseover, got ' .. #ours)
local holder = ours[1]
assert(A.OwnFrames[holder], 'the holder is not in OwnFrames')
local style = assert(A.GetConfiguredBorderStyle('NaowhForever', 'hud'), 'no HUD border style in the mock')
assert(borders[holder] == style.size, 'the pet bar did not get the HUD border')
local edge = math.max(1, style.size) * A.OnePixel(holder)
local point, rel, relPoint, x, y = holder:GetPoint(1)
assert(point == 'TOP' and rel == bar and relPoint == 'BOTTOM' and x == 0, 'the pet bar is not centred below the XP bar')
assert(math.abs(y - edge) < 1e-6, 'the pet bar top edge does not lie on the XP bar bottom edge: ' .. tostring(y))
assert(holder.width == 400 and holder.height == 24, 'pet bar size ' .. tostring(holder.width) .. 'x' .. tostring(holder.height))
assert(holder:IsShown() and holder:GetAlpha() == 1, 'the pet bar is not shown')
assert(holder:GetFrameStrata() == 'LOW', 'the pet bar is not one strata below the XP bar (MEDIUM)')
bar:SetFrameStrata('HIGH')
naowh.XPBarLook.Pet(bar, 400, 0.5)
assert(holder:GetFrameStrata() == 'MEDIUM', 'the pet bar did not follow the XP bar strata')
assert(A.Naowh.Config.PET_HEIGHT_MAX == 50, 'pet bar height limit is not 50')
local lines, fill, text = Regions(holder)
assert(#lines == 3, 'expected three edge lines, got ' .. #lines)
for _, line in ipairs(lines) do assert(not line:IsShown(), 'flat lines shown with the HUD border') end
-- The fill runs under the border from the frame's edge, as on the XP bar (no dark strip between
-- a textured border's art and the fill); its top stays below the XP bar's edge.
local _, fx, fy = fill:GetPoint(1) -- SetPoint(point, x, y)
assert(fx == 0 and math.abs(fy + edge) < 1e-6, 'the fill does not start at the frame edge under the border')
assert(math.abs(fill.width - 400 * 0.5) < 1e-6, 'fill width ' .. tostring(fill.width))
local backdrop = EllesmereUI._bdBorderData[holder]
assert(backdrop:GetFrameLevel() == holder:GetFrameLevel() + 1, 'the border art is not above the fill')
assert(fill:GetTexture() == 'naowh-bar-texture', "the fill does not use Naowh's bar texture")
local fr, fg, fb = fill:GetVertexColor()
assert(math.abs(fr - 0.2) < 1e-6 and math.abs(fb - 1) < 1e-6 and math.abs(fg - 0.6) < 1e-6, "the fill does not use Naowh's pet colour")

-- The pet's XP percent, in the XP bar's inside font at the text size setting.
assert(text and text:GetText() == '50.0%', 'pet XP percent text: ' .. tostring(text and text:GetText()))
local font, size, flags = text:GetFont()
assert(font == 'naowh-inside-font' and flags == 'OUTLINE' and size == 12, 'pet text font ' .. tostring(font) .. ' ' .. tostring(size))

-- An update with the same values writes nothing again.
local writes, fontWrites = 0, text.fontWrites
local setSize = holder.SetSize
holder.SetSize = function(self, ...) writes = writes + 1; return setSize(self, ...) end
local setVertex = fill.SetVertexColor
fill.SetVertexColor = function(self, ...) writes = writes + 1; return setVertex(self, ...) end
naowh.XPBarLook.Pet(bar, 400, 0.25)
assert(writes == 0 and text.fontWrites == fontWrites, 'the same size, colour or font was written again')
assert(math.abs(fill.width - 400 * 0.25) < 1e-6, 'the fill did not follow the share')
assert(text:GetText() == '25.0%', 'the text did not follow the share')
naowh.XPBarLook.Pet(bar, 500, 0.25)
assert(writes == 0 and holder.width == 400, 'the pet bar followed the XP bar width')
assert(#Ours(bar) == 1, 'an update built a second pet bar')

-- No pet (share nil): the pet bar hides; a pet again shows it.
naowh.XPBarLook.Pet(bar, 500, nil)
assert(not holder:IsShown(), 'the pet bar stayed shown without a pet')
naowh.XPBarLook.Pet(bar, 500, 0.1)
assert(holder:IsShown(), 'the pet bar did not come back')

-- The preview in Naowh's settings is not the live bar: untouched.
local preview = Bar(T, nil)
naowh.XPBarLook.Pet(preview, 300, 0.5)
assert(#Ours(preview) == 0 and preview.pet:GetAlpha() == 1, 'the settings preview was changed')

-- 2. Its own width, height and text size.
T, A, naowh = Start({petBarHover = false, petBarWidth = 220, petBarHeight = 12, petBarFontSize = 16})
bar = Bar(T, 'NaowhForeverXPBar')
naowh.XPBarLook.Pet(bar, 400, 0.5)
holder = Ours(bar)[1]
assert(holder.width == 220 and holder.height == 12, 'own width/height not used: ' .. tostring(holder.width) .. 'x' .. tostring(holder.height))
text = select(3, Regions(holder))
assert(select(2, text:GetFont()) == 16, 'the text size setting was not used')
-- Without an inside font on the XP bar, the text still gets its size (a fallback font).
bar = Bar(T, 'NaowhForeverXPBar')
bar.pct = nil
naowh.XPBarLook.Pet(bar, 400, 0.5)
text = select(3, Regions(Ours(bar)[1]))
local fallback, fallbackSize = text:GetFont()
assert(fallback and fallback ~= 'naowh-inside-font' and fallbackSize == 16, 'no fallback font at the chosen size')

-- Without general element borders: Naowh's Border Color as one-pixel lines on three edges, no shift.
T, A, naowh = Start({petBarHover = false, genericBorders = false})
bar = Bar(T, 'NaowhForeverXPBar')
naowh.XPBarLook.Pet(bar, 400, 0.5)
holder = Ours(bar)[1]
assert(not borders[holder], 'the HUD border was drawn without general element borders')
assert(select(5, holder:GetPoint(1)) == 0, 'the pet bar moved up without the HUD border')
lines = Regions(holder)
local edges = {}
for _, line in ipairs(lines) do
    assert(line:IsShown(), 'a flat edge line is hidden')
    local r, g = line:GetVertexColor()
    assert(math.abs(r - 0.3) < 1e-6 and math.abs(g - 0.3) < 1e-6, "edges do not use Naowh's border colour")
    edges[(line:GetPoint(1))] = line
end
assert(edges.TOPLEFT and edges.TOPRIGHT and edges.BOTTOMLEFT and not edges.TOP, 'edges are not left, right and bottom')
-- The fill stays inside the one-pixel lines.
fill = select(2, Regions(holder))
local px = A.OnePixel(holder)
assert(select(2, fill:GetPoint(1)) == px and math.abs(fill.width - (200 - 2 * px) * 0.5) < 1e-6, 'the fill is not inside the edge lines')
-- An update with the same border colour writes no edge colour again.
local edgeWrites = 0
for _, line in ipairs(lines) do
    local setVertex = line.SetVertexColor
    line.SetVertexColor = function(self, ...) edgeWrites = edgeWrites + 1; return setVertex(self, ...) end
end
naowh.XPBarLook.Pet(bar, 400, 0.5)
assert(edgeWrites == 0, 'the same edge colour was written again: ' .. edgeWrites)

-- HUD border Off: the XP bar has no edge, so neither has the pet bar (no border, no lines, no shift).
T, A, naowh = Start({petBarHover = false})
A.SetSkinBorderMode('NaowhForever', 'off', 'hud')
bar = Bar(T, 'NaowhForeverXPBar')
naowh.XPBarLook.Pet(bar, 400, 0.5)
holder = Ours(bar)[1]
lines, fill = Regions(holder)
assert(not borders[holder] and select(5, holder:GetPoint(1)) == 0, 'the pet bar got an edge with the HUD border off')
for _, line in ipairs(lines) do assert(not line:IsShown(), 'flat lines shown with the HUD border off') end
assert(math.abs(fill.width - 100) < 1e-6, 'the fill left room for an edge that is off') -- 200 wide, 50%

-- 3. Mouseover: hidden until the mouse is over the XP bar (a motion zone) or the pet bar.
T, A, naowh = Start()
bar = Bar(T, 'NaowhForeverXPBar')
naowh.XPBarLook.Pet(bar, 400, 0.5)
ours = Ours(bar)
assert(#ours == 2, 'mouseover mode needs a holder and a zone, got ' .. #ours)
holder = ours[1]
local zone = ours[2]
assert(A.OwnFrames[zone] and zone.all == bar and zone.propagateMotion, 'the zone does not cover the XP bar and pass the mouse on')
assert(zone.clicks == false and holder.clicks == false, 'our frames take clicks from the XP bar')
assert(holder:GetAlpha() == 0, 'the pet bar shows before the mouse is over it')
zone:GetScript('OnEnter')(zone)
assert(holder:GetAlpha() == 1, 'the pet bar did not show over the XP bar')
zone:GetScript('OnLeave')(zone)
assert(holder:GetAlpha() == 0, 'the pet bar did not hide when the mouse left')
holder:GetScript('OnEnter')(holder)
assert(holder:GetAlpha() == 1, 'the pet bar did not show over itself')
naowh.XPBarLook.Pet(bar, 400, 0.4)
assert(holder:GetAlpha() == 1, 'an update hid the pet bar under the mouse')
holder:GetScript('OnLeave')(holder)
assert(holder:GetAlpha() == 0, 'the pet bar did not hide when the mouse left it')

-- 4. Switched off: Naowh's own line stays and nothing is built or hooked.
T, A, naowh = Start({petBar = false})
local look = naowh.XPBarLook.Pet
bar = Bar(T, 'NaowhForeverXPBar')
naowh.XPBarLook.Pet(bar, 400, 0.5)
assert(naowh.XPBarLook.Pet == look, 'hooked while switched off')
assert(#Ours(bar) == 0 and bar.pet:GetAlpha() == 1, 'the pet bar changed Naowh while switched off')

-- 5. The pet's level at the bar's left: in the percent's font, followed when it changes, and left
-- out without a level, when it would crowd the percent, or when switched off.
T, A, naowh = Start({petBarHover = false, petBarWidth = 300})
bar = Bar(T, 'NaowhForeverXPBar')
naowh.XPBarLook.Pet(bar, 400, 0.5)
local level
lines, fill, text, level = Regions(Ours(bar)[1])
assert(level and level:IsShown() and level.text == 'Level 42', 'the pet level is not shown')
assert(level.points[1][1] == 'LEFT' and level.font == text.font and level.size == text.size, 'the pet level is not in the percent font at the left')
petLevel = 43
T.Fire('UNIT_LEVEL', 'pet')
assert(level.text == 'Level 43', 'the pet level did not follow a level-up')
petLevel = 0
naowh.XPBarLook.Pet(bar, 400, 0.5)
assert(not level:IsShown(), 'a pet without a level shows one')
petLevel = 43
T, A, naowh = Start({petBarHover = false, petBarWidth = 120})
bar = Bar(T, 'NaowhForeverXPBar')
naowh.XPBarLook.Pet(bar, 400, 0.5)
assert(not select(4, Regions(Ours(bar)[1])):IsShown(), 'the pet level crowds the percent on a narrow bar')
T, A, naowh = Start({petBarHover = false, petBarWidth = 300, petBarLevel = false})
bar = Bar(T, 'NaowhForeverXPBar')
naowh.XPBarLook.Pet(bar, 400, 0.5)
assert(not select(4, Regions(Ours(bar)[1])):IsShown(), 'the pet level shows while switched off')

print('naowh_petxp_spec ok')
