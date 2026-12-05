-- Naowh Forever elements: 60 segmented tab switches (Character Panel stats switch) and 60 HUD
-- backdrops are built (cold), then 4000 warm updates: Naowh repaints a switch, and every fourth
-- update it changes the switch's tabs (one tab shows or hides). Then 20 EllesmereUI border style
-- changes restyle everything. Mock host, not WoW CPU/FPS profiling; the fixture is the segmented
-- switch block of tests/naowh_spec.lua.
-- Prints: MEASURE cold <s> <KB> <borders> <dividers> <frames> warm <s> <KB> <borders> <dividers>
-- <frames> style <s> <KB> <borders> <dividers> off <s> <KB> (the warm updates on Naowh's own
-- factories, without this addon's hooks: the fake's own cost).
local T = dofile('tests/support.lua')
-- Measure the copy BENCH_ROOT names (scripts/benchmark.py sets it; this repository's addon otherwise).
if BENCH_ROOT then T.DIR = BENCH_ROOT .. '/'; T.TOC = T.DIR .. 'EUIAdditionalSkinning.toc' end
T.enabled.NaowhForever = true
EllesmereUI.Widgets = nil
EllesmereUI.BuildInlineCog = nil
T.S.GetFont = function() return 'eui-font' end
T.S.GetAccentColor = function() return 0.1, 0.8, 0.6 end

local counts = {borders = 0, dividers = 0, frames = 0}
EllesmereUI.ApplyBorderStyle = function() counts.borders = counts.borders + 1 end

local naowh = {THEME = {bg = {r = 0, g = 0, b = 0}, accent = {r = 0, g = 0, b = 0}, accentSoft = {r = 0, g = 0, b = 0},
    line = {r = 0.2, g = 0.2, b = 0.2}, fg = {r = 1, g = 1, b = 1}, panel = {r = 0, g = 0, b = 0},
    muted = {r = 0, g = 0, b = 0}, grey = {r = 0, g = 0, b = 0}}, skin = 'naowh'}
function naowh.ApplyThemeColors() end
function naowh.UIFontPath() return 'naowh-font' end
function naowh.Color(token, text) return token, text end
function naowh.Border(frame)
    local edge = T.Frame('Frame', frame); edge.shown = true
    return {_frame = edge, SetColor = function() end}
end
local function SetTabs(bar, count)
    for index, button in ipairs(bar.buttons) do button.shown = index <= count end
end
local function PaintTabs(bar)
    for _, button in ipairs(bar.buttons) do button.border._frame:SetAlpha(1) end
end
naowh.Shared = {Style = {BORDER_RGB = {r = 0, g = 0, b = 0}}, Parts = {
    Backdrop = function(frame) return {frame = frame, gradient = T.Texture(frame)} end,
    HudBackdrop = function(frame) return {frame = frame, border = naowh.Border(frame)} end,
    Tabs = function(parent)
        local bar = T.Frame('Frame', parent)
        bar.width, bar.height = 180, 26
        bar.buttons = {}
        for index = 1, 3 do
            local button = T.Frame('Button', bar)
            button.width, button.height = 60, 26
            button.border = naowh.Border(button)
            bar.buttons[index] = button
        end
        bar.border = naowh.Border(bar)
        return bar
    end,
    SetTabs = SetTabs,
    PaintTabs = PaintTabs,
}}
NaowhForever = naowh

local A = T.Load()
T.Fire('ADDON_LOADED', T.ADDON)
T.loaded.NaowhForever = true
T.Fire('ADDON_LOADED', 'NaowhForever')
assert(T.registered[T.PREFIX .. 'Naowh Forever'], 'Naowh did not register a facade callback')(T.S)
T.Fire('PLAYER_LOGIN'); T.Flush()
local divider = A.ApplyConfiguredDividerV
A.ApplyConfiguredDividerV = function(...) counts.dividers = counts.dividers + 1; return divider(...) end
local create = CreateFrame
CreateFrame = function(...) counts.frames = counts.frames + 1; return create(...) end

local function Measure(fn)
    for key in pairs(counts) do counts[key] = 0 end
    collectgarbage('collect'); collectgarbage('stop')
    local heap, started = collectgarbage('count'), os.clock()
    fn()
    local elapsed, allocated = os.clock() - started, collectgarbage('count') - heap
    collectgarbage('restart')
    return elapsed, allocated
end

local ELEMENTS = 60
local parts = naowh.Shared.Parts
local bars, huds = {}, {}
local coldTime, coldHeap = Measure(function()
    for index = 1, ELEMENTS do
        bars[index] = parts.Tabs(T.Frame('Frame', UIParent))
        local hud = T.Frame('Frame', UIParent); hud:SetSize(200, 40)
        huds[index] = hud
        parts.HudBackdrop(hud)
    end
    T.Flush()
end)
local cold = {counts.borders, counts.dividers, counts.frames}

local function Warm(paint, set)
    for i = 1, 4000 do
        local bar = bars[i % ELEMENTS + 1]
        if i % 4 == 0 then set(bar, i % 8 == 0 and 3 or 2) else paint(bar) end
    end
    T.Flush()
end
local warmTime, warmHeap = Measure(function() Warm(parts.PaintTabs, parts.SetTabs) end)
local warm = {counts.borders, counts.dividers, counts.frames}

local styleTime, styleHeap = Measure(function()
    for _ = 1, 20 do
        for _, listener in ipairs(A.borderListeners or {}) do listener() end
    end
    T.Flush()
end)
local style = {counts.borders, counts.dividers}

local offTime, offHeap = Measure(function() Warm(PaintTabs, SetTabs) end)
print(string.format('MEASURE cold %.6f %.3f %d %d %d warm %.6f %.3f %d %d %d style %.6f %.3f %d %d off %.6f %.3f',
    coldTime, coldHeap, cold[1], cold[2], cold[3], warmTime, warmHeap, warm[1], warm[2], warm[3],
    styleTime, styleHeap, style[1], style[2], offTime, offHeap))
