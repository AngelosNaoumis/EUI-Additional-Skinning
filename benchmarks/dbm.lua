-- Deadly Boss Mods timers: 40 bars appear (cold), then 4000 warm updates: DBM restyles a bar, an
-- icon shows or hides, and every fourth update reuses a pooled bar for a new timer. Warm updates
-- must draw no border or divider and create no frame. Mock host, not WoW CPU/FPS profiling: the
-- mock's hooksecurefunc packs a table per hooked call (ApplyStyle, four SetAlpha), so most warm KB
-- is the mock's, not the skin's.
-- Prints: MEASURE cold <seconds> <KB> <borders> <frames> warm <seconds> <KB> <borders> <dividers> <frames>
-- off <seconds> <KB> (the warm updates with the skin switched off: the fake DBM's own cost).
local T = dofile('tests/support.lua')
-- Measure the copy BENCH_ROOT names (scripts/benchmark.py sets it; this repository's addon otherwise).
if BENCH_ROOT then T.DIR = BENCH_ROOT .. '/'; T.TOC = T.DIR .. 'EUIAdditionalSkinning.toc' end
local ns = T.Load('Skins/DeadlyBossMods.lua')
UIParent = T.Frame('Frame', nil, 'UIParent')

local counts = {borders = 0, dividers = 0, frames = 0}
ns.ApplyConfiguredBorder = function() counts.borders = counts.borders + 1; return true end
ns.ApplyConfiguredDividerV = function() counts.dividers = counts.dividers + 1; return true end
local create = CreateFrame
CreateFrame = function(...) counts.frames = counts.frames + 1; return create(...) end

-- DBT, as in tests/deadlybossmods_spec.lua: a pooled bar per id, two icons, native edges.
local DBT = {bars = {}, byID = {}}
_G.DBT = DBT
local barPrototype = {}
local barMeta = {__index = barPrototype}
function DBT:GetBar(id) return self.byID[id] end
function DBT:GetBarIterator() return pairs(self.bars) end
function DBT:CreateBar(_, id)
    local object = self.byID[id]
    if not object then
        local name = 'DBT_Bar_' .. tostring(id)
        local frame = T.Frame('Frame', UIParent, name)
        object = setmetatable({frame = frame}, barMeta)
        self.byID[id] = object
        self.bars[object] = true
        local bar = T.Frame('StatusBar', frame, name .. 'Bar')
        bar:SetSize(195, 20)
        for _, suffix in ipairs({'Icon1', 'Icon2'}) do
            local icon = T.Texture(frame, 'ARTWORK')
            icon.shown = true
            icon:SetSize(20, 20)
            function icon:IsShown() return self.shown end
            _G[name .. 'Bar' .. suffix] = icon
        end
    end
    object:ApplyStyle()
    return object
end
function barPrototype:ApplyStyle()
    local name = self.frame:GetName()
    for _, side in ipairs({'Top', 'Bottom', 'Left', 'Right'}) do
        local key = name .. 'BarBorder' .. side
        _G[key] = _G[key] or T.Texture(_G[name .. 'Bar'], 'ARTWORK')
        _G[key]:SetAlpha(1)
    end
end
function DBT:ApplyStyle() for object in pairs(self.bars) do object:ApplyStyle() end end
function DBT:UpdateBars() end

T.Install('DeadlyBossMods')
local BARS = 40

local function Measure(fn)
    for key in pairs(counts) do counts[key] = 0 end
    collectgarbage('collect'); collectgarbage('stop')
    local heap, started = collectgarbage('count'), os.clock()
    fn()
    local elapsed, allocated = os.clock() - started, collectgarbage('count') - heap
    collectgarbage('restart')
    return elapsed, allocated
end

local coldTime, coldHeap = Measure(function()
    for id = 1, BARS do DBT:CreateBar(10, id) end
    T.Flush()
end)
local coldBorders, coldFrames = counts.borders, counts.frames

local function Warm()
    for i = 1, 4000 do
        local id = i % BARS + 1
        local object = DBT:GetBar(id)
        _G[object.frame:GetName() .. 'BarIcon2'].shown = i % 3 ~= 0
        if i % 4 == 0 then DBT:CreateBar(8, id) else object:ApplyStyle() end
    end
    T.Flush()
end
local warmTime, warmHeap = Measure(Warm)
assert(counts.borders == 0 and counts.frames == 0, 'warm DBM updates drew a border or created a frame')
local borders, dividers, frames = counts.borders, counts.dividers, counts.frames
-- The same updates with the skin switched off: what the fake DBM costs by itself.
EUIAdditionalSkinningDB.skins = {DeadlyBossMods = false}
local offTime, offHeap = Measure(Warm)
print(string.format('MEASURE cold %.6f %.3f %d %d warm %.6f %.3f %d %d %d off %.6f %.3f', coldTime, coldHeap,
    coldBorders, coldFrames, warmTime, warmHeap, borders, dividers, frames, offTime, offHeap))
