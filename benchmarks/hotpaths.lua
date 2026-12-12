-- Hooks that run every frame or every second, each on a fresh mock with its spec's fixture:
--   GearQuest's guide arrow: 10000 SetTexCoord calls (GearQuest picks a sheet cell every frame),
--   the cell changing every 10th call and the distance text every 50th;
--   Forever Dungeon Journal's run tracker: 3600 UpdateRunTracker calls (an hour at one a second),
--   the time text changing on each.
-- Warm work must create no frame. Each skin is then switched off and the same work repeated: the
-- fake addon's own cost. Mock host, not WoW CPU/FPS profiling.
-- Prints: MEASURE gearquest_arrow <s> <KB> <frames> <s off> <KB off> fdj_tracker ...
local ROOT = BENCH_ROOT
local results = {}

local function Has(file)
    local handle = io.open((ROOT and ROOT .. '/' or 'EUIAdditionalSkinning/') .. file, 'r')
    if handle then handle:close(); return true end
    return false
end

local function Fresh(file)
    local T = dofile('tests/support.lua')
    if ROOT then T.DIR = ROOT .. '/'; T.TOC = T.DIR .. 'EUIAdditionalSkinning.toc' end
    local ns = T.Load(file)
    return T, ns
end

local function Measure(fn)
    local frames, create = 0, CreateFrame
    CreateFrame = function(...) frames = frames + 1; return create(...) end
    collectgarbage('collect'); collectgarbage('stop')
    local heap, started = collectgarbage('count'), os.clock()
    fn()
    local elapsed, allocated = os.clock() - started, collectgarbage('count') - heap
    collectgarbage('restart')
    CreateFrame = create
    return elapsed, allocated, frames
end

local function Run(name, id, work)
    local time, heap, frames = Measure(work)
    assert(frames == 0, name .. ': warm work created a frame')
    EUIAdditionalSkinningDB.skins = {[id] = false}
    local offTime, offHeap = Measure(work)
    results[#results + 1] = string.format('%s %.6f %.3f %d %.6f %.3f', name, time, heap, frames, offTime, offHeap)
end

local function Skip(name) results[#results + 1] = name .. ' - - - - -' end

if not Has('Integrations/GearQuest/Arrow.lua') then Skip('gearquest_arrow') else
    -- As in tests/gearquestforever_hud_spec.lua.
    local T = Fresh('Skins/GearQuestForever.lua')
    PixelUtil = {GetPixelToUIUnitFactor = function() return 0.75 end}
    UIParent = T.Frame('Frame', nil, 'UIParent')
    local GQ = {Log = {}, Guide = {Init = function() end},
        Tracker = {Refresh = function() end, UpdateCollapseButton = function() end}}
    _G.GearQuest = GQ
    T.Install('GearQuestForever'); T.Flush()
    STANDARD_TEXT_FONT = 'Fonts/FRIZQT__.TTF'
    GameTooltip = {SetOwner = function() end, SetText = function() end, AddLine = function() end,
        Show = function() end, Hide = function() end}
    local guide = T.Frame('Frame', UIParent, 'GearQuestGuide')
    guide.arrow = T.Texture(guide, 'ARTWORK'); guide.distance = T.FontString(guide, '120 yards')
    local close = T.Frame('Button', guide); T.FontString(close, 'X')
    GQ.Guide.frame = guide
    GQ.Guide.Dismiss = function() end
    GQ.Data = {GetEntryById = function(_, id) return {id = id} end, GetEntryDisplayName = function() return 'Shadow Goggles' end}
    GQ.Guide:Init(); T.Flush()
    guide.distanceText = '120 yards'
    guide.arrow:SetTexCoord(0, 1 / 32, 0, 1) -- the first draw builds our arrow
    local texts = {}
    for i = 1, 200 do texts[i] = (120 - i % 100) .. ' yards' end
    Run('gearquest_arrow', 'GearQuestForever', function()
        local cell = 0
        for i = 1, 10000 do
            if i % 10 == 0 then cell = (cell + 1) % 32 end
            if i % 50 == 0 then guide.distanceText = texts[i / 50 % 200 + 1] end
            guide.arrow:SetTexCoord(cell / 32, (cell + 1) / 32, 0, 1)
        end
    end)
end

if not Has('Skins/ForeverDungeonJournal.lua') then Skip('fdj_tracker') else
    -- As in tests/foreverdungeonjournal_spec.lua (the second session: the run tracker).
    local T = Fresh('Skins/ForeverDungeonJournal.lua')
    local tracker
    local function BuildTracker()
        local t = T.Frame('Frame', nil, 'ForeverDungeonJournalRunTracker')
        function t:SetBackdropColor(...) self.backdropColor = {...} end
        function t:SetBackdropBorderColor(...) self.backdropBorder = {...} end
        t.title = T.FontString(t, 'Ragefire Chasm')
        t.close = T.Frame('Button', t)
        t.reset = T.Frame('Button', t); t.reset.Icon = T.Texture(t.reset, 'ARTWORK')
        t.timeLabel = T.FontString(t, 'Time'); t.timeLabel:SetPoint('TOPLEFT', t, 'TOPLEFT', 10, -30)
        t.xpLabel = T.FontString(t, 'Mob XP'); t.xpLabel:SetPoint('TOPLEFT', t, 'TOPLEFT', 82, -30)
        t.goldLabel = T.FontString(t, 'Gold'); t.goldLabel:SetPoint('TOPLEFT', t, 'TOPLEFT', 152, -30)
        t.time = T.FontString(t, '0:00'); t.xp = T.FontString(t, '120'); t.gold = T.FontString(t, '3g')
        t.line = T.Texture(t, 'ARTWORK')
        t.portraits = {}
        for i = 1, 2 do
            local f = T.Frame('Frame', t); f:SetSize(38, 38)
            f.tex = T.Texture(f, 'ARTWORK'); f.dim = T.Texture(f, 'OVERLAY'); f.x = T.Texture(f, 'OVERLAY')
            f.boss = {name = 'Boss ' .. i}
            t.portraits[i] = f
        end
        return t
    end
    local times = {}
    for i = 1, 3600 do times[i] = string.format('%d:%02d', math.floor(i / 60), i % 60) end
    local second = 0
    ForeverDungeonJournal_NS = {ToggleJournal = function() end, questRefreshWorker = T.Frame('Frame'),
        THEMES = {current = {}}, TrackerLootToggle = function() end,
        UpdateRunTracker = function()
            tracker = tracker or BuildTracker(); tracker:Show()
            if second > 0 then tracker.time:SetText(times[second]) end
        end}
    T.Frame('Frame', nil, 'ForeverDungeonJournalFrame')
    T.S.apiVersion = 4
    T.Install('ForeverDungeonJournal'); T.Flush()
    ForeverDungeonJournal_NS.UpdateRunTracker(); T.Flush() -- the first draw decorates the tracker
    Run('fdj_tracker', 'ForeverDungeonJournal', function()
        for i = 1, 3600 do
            second = i
            ForeverDungeonJournal_NS.UpdateRunTracker()
        end
        T.Flush()
    end)
end

print('MEASURE ' .. table.concat(results, ' '))
