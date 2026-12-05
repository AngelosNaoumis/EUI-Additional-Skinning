-- Engine/Palette.lua: EllesmereUI's live panel and accent (fallbacks when missing or secret),
-- the shade helpers with the exact values the skins used before the palette, one brightness
-- measure, the WCAG contrast test and text-on-accent.
local T = dofile('tests/support.lua')
local ns = T.Load()
local P = ns.Palette
local function near(a, b) return math.abs(a - b) < 1e-9 end
local function same(label, got, want)
    for i = 1, #want do assert(near(got[i], want[i]), label .. ' channel ' .. i .. ': ' .. tostring(got[i]) .. ' ~= ' .. want[i]) end
end

-- Live reads, then fallbacks.
local S = {GetPanelColor = function() return 0.1, 0.2, 0.3, 0.9 end, GetAccentColor = function() return 0.4, 0.5, 0.6 end}
same('panel', {P.Panel(S)}, {0.1, 0.2, 0.3, 0.9})
same('accent', {P.Accent(S)}, {0.4, 0.5, 0.6})
same('panel fallback', {P.Panel({})}, P.DEFAULT_PANEL)
same('accent fallback', {P.Accent({})}, P.DEFAULT_ACCENT)
local secret = {}
issecretvalue = function(v) return v == secret end
same('secret accent', {P.Accent({GetAccentColor = function() return secret, 0.5, 0.6 end})}, P.DEFAULT_ACCENT)
issecretvalue = nil

-- Shared shades: one value each for every skin.
same('raised', {P.Shade(S, 'raised')}, {0.125, 0.225, 0.325})
same('control', {P.Shade(S, 'control')}, {0.14, 0.24, 0.34})
same('track', {P.Shade(S, 'track')}, {0.25, 0.35, 0.45})
same('inset', {P.Shade(S, 'inset')}, {0.05, 0.1, 0.15})
same('canvas', {P.Shade(S, 'canvas')}, {0.078, 0.156, 0.234})
same('strip', {P.Shade(S, 'strip')}, {0.04, 0.08, 0.12})
same('selected accent', {P.ShadeOf('selected', 0.4, 0.8, 0.2)}, {0.1, 0.2, 0.05})
same('lift cap', {P.ShadeOf('track', 0.9, 0.9, 0.9)}, {1, 1, 1})
same('scale floor', {P.ShadeOf('inset', 0, 0.001, 0.3)}, {0.01, 0.01, 0.15})
-- Line: 0.8 of a dark panel, 0.55 of a lighter one.
same('dark line', {P.Shade(S, 'line')}, {0.08, 0.16, 0.24})
same('light line', {P.Shade({GetPanelColor = function() return 0.5, 0.5, 0.5 end}, 'line')}, {0.275, 0.275, 0.275})

-- Brightness and contrast.
assert(near(P.Luminance(1, 1, 1), 1) and near(P.Luminance(0, 0, 0), 0) and near(P.Luminance(0, 1, 0), 0.587), 'brightness')
assert(near(P.ContrastRatio({1, 1, 1}, {0, 0, 0}), 21) and near(P.ContrastRatio({0, 0, 0}, {1, 1, 1}), 21), 'contrast')
-- Text on the accent: dark on light fills, white on dark ones.
same('text on jade', {P.TextOn(0.047, 0.824, 0.616)}, P.DARK_TEXT)
same('text on navy', {P.TextOn(0.05, 0.05, 0.3)}, {1, 1, 1})
-- Readability. Body text: readable stays, grey turns white, a dark colour keeps its hue, lighter.
assert(P.ReadableText(0.9, 0.9, 0.9) == nil, 'readable text changed')
same('dark grey', {P.ReadableText(0.2, 0.2, 0.2)}, {1, 1, 1})
same('dark blue', {P.ReadableText(0, 0, 0.5)}, {0.4, 0.4, 1})
-- Button labels: bright enough stays; dim is lifted to the minimum; disabled becomes flat grey.
assert(P.ButtonText(1, 1, 1, 1, true) == nil and P.ButtonText(0.12, 1, 0, 1, true) == nil, 'readable label changed')
local lr = P.ButtonText(0.5, 0.5, 0.5, 1, true)
assert(near(lr, 0.9), 'dim label not lifted to 0.90: ' .. tostring(lr))
same('disabled label', {P.ButtonText(0.4, 0.1, 0.1, 1, false)}, {0.62, 0.62, 0.62})
-- Accent text reaches 4.5:1 on both backgrounds; on a light theme it moves towards black.
local bg, alt = {0.06, 0.06, 0.07}, {0.085, 0.085, 0.095}
local ar, ag, ab = P.AccentText(0.2, 0.2, 0.6, bg, alt)
assert(P.ContrastRatio({ar, ag, ab}, bg) >= 4.5 and P.ContrastRatio({ar, ag, ab}, alt) >= 4.5 and ab > 0.6, 'accent text contrast')
local dr = P.AccentText(0.6, 0.6, 0.6, {1, 1, 1}, {1, 1, 1}, true)
assert(dr < 0.6, 'light-theme accent text did not darken')
-- Dark by the brightest channel: a blue item name is coloured, not dark.
assert(P.IsDarkText(0.2, 0.3, 0.1) and not P.IsDarkText(0, 0.44, 0.87), 'dark text test')
-- Fixed greys: each keeps the value it had as a literal in the skins (same look), and P.Grey
-- reads P.GREYS on every call, so a skin never keeps its own copy.
local GREYS = {
    heading = {0.94, 0.94, 0.96}, title = {0.93, 0.93, 0.95}, label = {0.91, 0.91, 0.93},
    body = {0.9, 0.9, 0.92}, text = {0.86, 0.86, 0.89}, soft = {0.85, 0.85, 0.88},
    icon = {0.8, 0.8, 0.82}, arrow = {0.75, 0.75, 0.78}, dim = {0.72, 0.72, 0.75},
    hint = {0.68, 0.68, 0.71}, muted = {0.65, 0.65, 0.68}, inactive = {0.63, 0.63, 0.65},
    plain = {0.92, 0.92, 0.92}, tooltip = {0.82, 0.82, 0.82}, tooltipHint = {0.75, 0.75, 0.75},
    plainSoft = {0.72, 0.72, 0.72}, dimIcon = {0.7, 0.7, 0.7}, disabledText = {0.63, 0.63, 0.63},
    disabled = {0.5, 0.5, 0.5}, faded = {0.45, 0.45, 0.45}, menuDisabled = {0.4, 0.4, 0.4},
    menuUnchecked = {0.3, 0.3, 0.3},
}
for name, want in pairs(GREYS) do
    local r, g, b = P.Grey(name)
    assert(r == want[1] and g == want[2] and b == want[3], 'grey ' .. name .. ' changed')
end
for name in pairs(P.GREYS) do assert(GREYS[name], 'grey ' .. name .. ' has no expected value here') end
local saved = P.GREYS.muted
P.GREYS.muted = {0.1, 0.2, 0.3}
assert(select(3, P.Grey('muted')) == 0.3, 'P.Grey does not read P.GREYS live')
P.GREYS.muted = saved
print('PASS: palette: live panel and accent with fallbacks, shared shades, brightness, contrast, text on accent, readability rules, named greys')
