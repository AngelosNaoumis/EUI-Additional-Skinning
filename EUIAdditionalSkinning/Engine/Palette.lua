local _, ns = ...
-- The one palette: EllesmereUI's live panel and accent colours (S.GetPanelColor,
-- S.GetAccentColor), the shades every skin derives from them, one brightness measure and one
-- contrast test. Values are read live on each call (no cache to refresh); skins that keep
-- derived colours in tables refresh them from S.OnLooksChanged. No tables are created per call.

local P = {}
ns.Palette = P

-- Used only when the facade has no colour (an EllesmereUI without the skin API).
P.DEFAULT_PANEL = {0.06, 0.06, 0.06}
P.DEFAULT_ACCENT = {0.047, 0.824, 0.616} -- EllesmereUI's default accent
-- The dark used for text on a light accent fill.
P.DARK_TEXT = {0.05, 0.05, 0.06}

-- Fixed greys for text and small art on EllesmereUI's dark panels, brightest first. EllesmereUI
-- has no getter for muted text, so these stay fixed; read them with P.Grey.
P.GREYS = {
    -- Cool greys (a touch of blue), for text on EllesmereUI panels.
    heading = {0.94, 0.94, 0.96},  -- section headings
    title = {0.93, 0.93, 0.95},    -- window and page titles
    body = {0.9, 0.9, 0.92},       -- labels and dropdown text
    text = {0.86, 0.86, 0.89},     -- running text
    label = {0.91, 0.91, 0.93},    -- control labels
    soft = {0.85, 0.85, 0.88},     -- secondary labels
    icon = {0.8, 0.8, 0.82},       -- carets, small glyphs and soft white text
    arrow = {0.75, 0.75, 0.78},    -- menu arrows
    dim = {0.72, 0.72, 0.75},      -- empty-state text
    hint = {0.68, 0.68, 0.71},     -- hints under a value
    muted = {0.65, 0.65, 0.68},    -- captions, placeholders, grips
    inactive = {0.63, 0.63, 0.65}, -- labels of disabled controls
    -- Neutral greys.
    plain = {0.92, 0.92, 0.92},    -- tracker text
    tooltip = {0.82, 0.82, 0.82},  -- tooltip detail lines
    tooltipHint = {0.75, 0.75, 0.75}, -- tooltip usage hints
    plainSoft = {0.72, 0.72, 0.72}, -- secondary tracker text
    dimIcon = {0.7, 0.7, 0.7},     -- tint for a dimmed icon
    disabledText = {0.63, 0.63, 0.63}, -- text of a disabled action
    disabled = {0.5, 0.5, 0.5},    -- tint for a disabled check mark
    faded = {0.45, 0.45, 0.45},    -- faded tracker text, disabled check marks
    menuDisabled = {0.4, 0.4, 0.4}, -- a disabled menu entry's marker
    menuUnchecked = {0.3, 0.3, 0.3}, -- an unchecked menu entry's marker
}

-- Fixed colours that carry a meaning on the damage meter card (EllesmereUI has none of its own).
P.TONES = {
    good = {0.3, 0.9, 0.4},  -- your health, the damage you do
    bad = {1, 0.3, 0.3},     -- enemies, the damage you take
    gold = {1, 0.85, 0.3},   -- your best fight
    pet = {1, 0.7, 0.2},     -- your pet's share
}

-- A meaning colour from P.TONES: r, g, b. No table is created.
function P.Tone(name)
    local c = P.TONES[name]
    return c[1], c[2], c[3]
end

-- A fixed grey from P.GREYS: r, g, b. No table is created.
function P.Grey(name)
    local c = P.GREYS[name]
    return c[1], c[2], c[3]
end

-- EllesmereUI's panel colour: r, g, b and its alpha (nil when not plain).
function P.Panel(S)
    local d = P.DEFAULT_PANEL
    return ns.PanelColor(S, d[1], d[2], d[3])
end

-- EllesmereUI's accent colour: r, g, b.
function P.Accent(S)
    if S and S.GetAccentColor then
        local r, g, b = S.GetAccentColor()
        -- Core loads after this file: read ns.PlainNumber at call time.
        local Plain = ns.PlainNumber
        if Plain(r) and Plain(g) and Plain(b) then return r, g, b end
    end
    local d = P.DEFAULT_ACCENT
    return d[1], d[2], d[3]
end

-- The shared shades of the panel, one value each for every skin. lift adds to each channel,
-- scale multiplies it; "line" has its own rule (P.ShadeOf).
P.SHADES = {
    raised = {lift = 0.025},  -- alternate rows, headers, popups
    control = {lift = 0.04},  -- buttons and other control fills
    track = {lift = 0.15},    -- scroll and slider tracks, control edges, highlight lines
    inset = {scale = 0.5},    -- input fields, check boxes, sunken side panels
    canvas = {scale = 0.78},  -- large content canvases (graphs, trees)
    strip = {scale = 0.4},    -- dark strips behind list column headers
    selected = {scale = 0.25}, -- a selected row: a shade of the accent, not the panel
}

local function Brightness(r, g, b) return 0.299 * r + 0.587 * g + 0.114 * b end

-- A shade of the colour r, g, b: one of P.SHADES, or "line" (window edges and seams: darker,
-- less so on a very dark panel).
function P.ShadeOf(name, r, g, b)
    if name == "line" then
        local factor = Brightness(r, g, b) < 0.2 and 0.8 or 0.55
        return r * factor, g * factor, b * factor
    end
    local shade = P.SHADES[name]
    if shade.lift then
        local d = shade.lift
        return math.min(1, r + d), math.min(1, g + d), math.min(1, b + d)
    end
    local f = shade.scale
    return math.max(0.01, r * f), math.max(0.01, g * f), math.max(0.01, b * f)
end

-- A shade of EllesmereUI's live panel colour.
function P.Shade(S, name)
    local r, g, b = P.Panel(S)
    return P.ShadeOf(name, r, g, b)
end

-- Perceived brightness, 0..1 (Rec. 601 weights): how light a colour looks.
function P.Luminance(r, g, b)
    return Brightness(r or 0, g or 0, b or 0)
end

-- WCAG contrast ratio of two colours {r, g, b}, 1..21.
local function Linear(v) return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
local function Relative(c) return 0.2126 * Linear(c[1]) + 0.7152 * Linear(c[2]) + 0.0722 * Linear(c[3]) end
function P.ContrastRatio(a, b)
    local la, lb = Relative(a), Relative(b)
    if la < lb then la, lb = lb, la end
    return (la + 0.05) / (lb + 0.05)
end

-- Text colour for a fill: dark or white, whichever contrasts more.
local WHITE, fillScratch = {1, 1, 1}, {0, 0, 0}
function P.TextOn(r, g, b)
    fillScratch[1], fillScratch[2], fillScratch[3] = r, g, b
    local dark = P.DARK_TEXT
    if P.ContrastRatio(dark, fillScratch) >= P.ContrastRatio(WHITE, fillScratch) then return dark[1], dark[2], dark[3] end
    return 1, 1, 1
end

------------------------------------------------------------------------------------------------
-- Text readability on EllesmereUI's dark panels. Each returns the colour to show, or nil when
-- the text is readable as it is. All use P.Luminance.
------------------------------------------------------------------------------------------------

-- Body text written for a light page (H.Readable): grey becomes white, a dark colour keeps its
-- hue at full strength and moves 40% towards white.
function P.ReadableText(r, g, b)
    if P.Luminance(r, g, b) >= 0.3 then return nil end
    local high, low = math.max(r, g, b), math.min(r, g, b)
    if high - low < 0.2 or high <= 0 then return 1, 1, 1 end
    r, g, b = r / high, g / high, b / high
    return r + (1 - r) * 0.4, g + (1 - g) * 0.4, b + (1 - b) * 0.4
end

-- A button label: at least 0.90 bright when enabled (0.62 grey when disabled). A clear colour
-- that is bright enough stays.
P.BUTTON_TEXT_MIN, P.BUTTON_TEXT_MIN_DISABLED = 0.90, 0.62
function P.ButtonText(r, g, b, a, enabled)
    local minimum = enabled and P.BUTTON_TEXT_MIN or P.BUTTON_TEXT_MIN_DISABLED
    local light = P.Luminance(r, g, b)
    local chroma = math.max(r, g, b) - math.min(r, g, b)
    if (light >= minimum and a >= 0.95) or (chroma > 0.18 and light * a >= 0.44) then return nil end
    if not enabled then return minimum, minimum, minimum end
    local mix = light < minimum and (minimum - light) / math.max(0.01, 1 - light) or 0
    return r + (1 - r) * mix, g + (1 - g) * mix, b + (1 - b) * mix
end

-- Text tinted with the accent: the accent moved towards white (towards black on a light theme)
-- until it has 4.5:1 contrast with both backgrounds ({r, g, b} each).
local accentScratch = {0, 0, 0}
function P.AccentText(r, g, b, background, altBackground, light)
    local target = light and 0 or 1
    local c = accentScratch
    for step = 0, 20 do
        local t = step * 0.05
        c[1], c[2], c[3] = r + (target - r) * t, g + (target - g) * t, b + (target - b) * t
        if P.ContrastRatio(c, background) >= 4.5 and P.ContrastRatio(c, altBackground or background) >= 4.5 then break end
    end
    return c[1], c[2], c[3]
end

-- Dark text by its brightest channel (so blue and purple item names count as coloured, not dark).
function P.IsDarkText(r, g, b)
    return math.max(r, g or 0, b or 0) < 0.5
end
