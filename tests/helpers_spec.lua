-- Shared helpers: Once, Pixel, Shift, Strip (keeps art), ScrollBar (both generations),
-- Glyph (and its no-atlas fallback), Squared (pooled re-square), Pooled (row restyle), readable/secret-safe colours, Font skip.
local T = dofile('tests/support.lua')
local ns = T.Load()
local H = ns.CreateSkinHelper(T.S, {skin = T.S})

-- Once: true the first time per frame and key.
local f = T.Frame()
assert(H.Once(f, 'a') and not H.Once(f, 'a') and H.Once(f, 'b'), 'Once')

-- Pixel follows the frame's scale; Shift keeps every anchor and offsets it.
PixelUtil = {GetPixelToUIUnitFactor = function() return 1 end}
f.GetEffectiveScale = function() return 2 end
assert(H.Pixel(f) == 0.5, 'Pixel')
-- ns.OnePixel: one screen pixel in the region's units; a texture uses its parent's scale; 1
-- when the pixel size or the scale is unknown, zero or secret.
PixelUtil = {GetPixelToUIUnitFactor = function() return 0.5 end}
local line = T.Texture(f)
assert(ns.OnePixel(f) == 0.25 and ns.OnePixel(line) == 0.25, 'OnePixel not one screen pixel at the region scale')
line.snap = true
assert(ns.PixelLine(line) == 0.25 and line.snap == false and line.snapBias == 0,
    'PixelLine left pixel-grid snapping on (a one-pixel line can vanish) or wrong width')
f.GetEffectiveScale = function() return 0 end
assert(ns.OnePixel(f) == 1, 'OnePixel with a zero scale')
f.GetEffectiveScale = function() return 2 end
PixelUtil = {GetPixelToUIUnitFactor = function() return 0 end}
assert(ns.OnePixel(f) == 1, 'OnePixel with no screen size')
PixelUtil = nil
assert(ns.OnePixel(f) == 1, 'OnePixel without PixelUtil')
PixelUtil = {GetPixelToUIUnitFactor = function() return 1 end}
f:SetPoint('TOPLEFT', nil, 'TOPLEFT', 10, -5); f:SetPoint('BOTTOMRIGHT', nil, 'BOTTOMRIGHT', -3, 4)
H.Shift(f, 2, 1)
assert(f.points[1][4] == 12 and f.points[1][5] == -4 and f.points[2][4] == -1 and f.points[2][5] == 5, 'Shift')

-- Readable: dark ink is lifted, while any non-numeric or secret channel is left untouched.
local ink = T.FontString(T.Frame(), 'Ink')
ink.textColor = {0.1, 0.1, 0.1, 1}; H.Readable(ink)
assert(ink.textColor[1] == 1 and ink.textColor[2] == 1 and ink.textColor[3] == 1, 'Readable dark ink')
local writes, setTextColor = 0, ink.SetTextColor
ink.SetTextColor = function(self, ...) writes = writes + 1; return setTextColor(self, ...) end
ink.textColor = {0.1, {}, 0.1, 1}; H.Readable(ink)
assert(writes == 0, 'Readable used a non-numeric colour channel')
ink.textColor = {0.1, 0.2, 0.1, 1}
issecretvalue = function(value) return value == 0.2 end
H.Readable(ink); issecretvalue = nil
assert(writes == 0, 'Readable used a secret colour channel')

-- Strip clears the panel but restores its spinner; once per frame.
local inset = T.Frame()
local spinner = T.Texture(inset, 'OVERLAY')
T.S.Inset = function(frame) frame.skin.Inset = (frame.skin.Inset or 0) + 1; spinner:SetAlpha(0) end
H.Strip(inset); H.Strip(inset)
assert(inset.skin.Inset == 1 and spinner.alpha == 1, 'Strip')

-- ScrollBar: trim bars lose their caps and Background track; classic sliders take the legacy path.
local bar = T.Frame('EventFrame')
local cap = T.Texture(bar)
bar.Background = T.Frame('Frame', bar); local track = T.Texture(bar.Background)
H.ScrollBar(bar)
assert(cap.alpha == 0 and track.alpha == 0 and bar.skin.ScrollBar, 'trim scroll bar')

-- Glyph: native art faded, white refresh icon drawn; without the atlas the button stays native.
local refresh = T.Frame('Button'); local art = T.Texture(refresh)
local glyph = H.Glyph(refresh)
assert(art.alpha == 0 and glyph.atlas == 'UI-RefreshButton' and glyph.desaturated and H.Glyph(refresh) == glyph, 'Glyph')
C_Texture = {GetAtlasInfo = function() return nil end}
local native = T.Frame('Button'); local nativeArt = T.Texture(native)
assert(H.Glyph(native) == nil and nativeArt.alpha == 1 and #native.regions == 1, 'Glyph without atlas')
C_Texture = nil

-- Squared: unmasked, inset, and re-squared when the pooled button is refilled.
local slot = T.Frame('Button'); local icon = T.Texture(slot); icon:AddMaskTexture({})
H.Squared(slot, icon)
assert(#icon.masks == 0 and icon.points[1][2] == 2 and icon.skin.SquareIcon == slot, 'Squared')
icon:AddMaskTexture({}); icon:SetAllPoints(slot); icon:SetTexture('next-item')
assert(#icon.masks == 0 and icon.points[1][2] == 2, 'Squared after refill')

-- Pooled: rows restyled whenever the box refills them.
local box = T.Frame(); local rows = {T.Frame(), T.Frame()}
box.ForEachFrame = function(_, fn) for _, row in ipairs(rows) do fn(row) end end
box.Update = function() end
H.Pooled(box, function(row) row.styled = (row.styled or 0) + 1 end); H.Pooled(box, error)
box:Update()
assert(rows[1].styled == 1 and rows[2].styled == 1, 'Pooled')

-- Font: applied once; a matching font is not rewritten, a new colour is applied.
local label = T.FontString(T.Frame(), 'Label')
H.Font(label); local writes = label.fontWrites
H.Font(label); assert(label.fontWrites == writes, 'Font rewrote a matching font')
H.Font(label, 1, 0.82, 0); assert(label.textColor[2] == 0.82, 'Font colour not applied')
-- Ace: AceGUI dropdown and checkbox widgets; plain frames are not claimed.
local dropFrame = T.Frame('Frame'); local drop = T.Frame('Button', dropFrame); local arrow = T.Frame('Button', dropFrame)
local arrowArt = T.Texture(arrow)
dropFrame.obj = {type = 'Dropdown', frame = dropFrame, dropdown = drop, button = arrow}
assert(H.Ace(dropFrame) and drop.skin.Dropdown and arrowArt.alpha == 0, 'Ace dropdown')
local boxFrame = T.Frame('Frame')
local checkWidget = {type = 'CheckBox', frame = boxFrame, checkbg = T.Texture(boxFrame), check = T.Texture(boxFrame),
    text = T.FontString(boxFrame, 'Option'), SetType = function() end, SetDisabled = function() end}
boxFrame.obj = checkWidget
local refreshed = 0
assert(H.Ace(boxFrame, function() refreshed = refreshed + 1 end), 'Ace checkbox')
-- Fill and edges follow EUI's panel colour (0.07 in the fake facade).
assert(math.abs(checkWidget.checkbg.color[1] - 0.07 * ns.Palette.SHADES.inset.scale) < 1e-6 and checkWidget.check.vertex[1] == T.accent[1] and checkWidget.text.font == 'eui')
local edges = #boxFrame.regions
H.Ace(boxFrame); assert(#boxFrame.regions == edges and edges == 7, 'checkbox edges added once')
checkWidget.disabled = true; H.Ace(boxFrame); assert(checkWidget.check.vertex[1] == 0.5, 'disabled check is grey')
checkWidget:SetDisabled(true); assert(refreshed == 1, 'SetDisabled does not refresh')
assert(not H.Ace(T.Frame()), 'plain frame claimed')
-- LegacySlider: a horizontal thumb becomes 8 x 14 in the accent at 0.8.
local slider = T.Frame('Slider', T.Frame())
local thumb = T.Texture(slider)
slider.GetThumbTexture = function() return thumb end
slider.GetOrientation = function() return 'HORIZONTAL' end
H.LegacySlider(slider)
assert(thumb.width == 8 and thumb.height == 14 and thumb.color and thumb.color[4] == 0.8, 'legacy slider thumb size or opacity')
-- Portrait: a 28px icon 8px from the left and 6px down by default.
local pframe = T.Frame()
pframe.portrait = T.Texture(pframe)
H.Portrait(pframe)
local icon = pframe.regions[#pframe.regions]
assert(icon.width == 28 and icon.points[1][4] == 8 and icon.points[1][5] == -6, 'portrait size or place')
print('PASS: Once, Pixel, Shift, Readable secret safety, Strip, ScrollBar, Glyph and its fallback, Squared refills, Pooled rows, Font skip, Ace dropdown/checkbox')
