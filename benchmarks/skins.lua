-- Warm work in three frame skins, each on a fresh mock with its spec's fixture:
--   BugSack: 1000 tab selections, every tenth followed by a full skin pass (T.Refresh);
--   What's Training?: 1000 list refreshes, each in its own frame (worst case: one full pass each;
--   refreshes in the same frame share one pass);
--   Whisper Messenger: 1000 whispers and 250 window opens and closes (the chat button's badge).
-- Warm work must create no frame. Each skin is then switched off and the same work repeated: the
-- fake addon's own cost. Mock host, not WoW CPU/FPS profiling.
-- Prints: MEASURE bugsack <s> <KB> <frames> <s off> <KB off> whatstraining ... whisper ...
local ROOT = BENCH_ROOT
local results = {}

-- A copy without this skin (an older release) reports dashes.
local function Has(file)
    local handle = io.open((ROOT and ROOT .. '/' or 'EUIAdditionalSkinning/') .. file, 'r')
    if handle then handle:close(); return true end
    return false
end

local function Fresh(file)
    local T = dofile('tests/support.lua')
    -- Measure the copy BENCH_ROOT names (scripts/benchmark.py sets it; this repository's addon otherwise).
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

local function Run(name, id, T, work)
    local time, heap, frames = Measure(work)
    assert(frames == 0, name .. ': warm work created a frame')
    EUIAdditionalSkinningDB.skins = {[id] = false}
    local offTime, offHeap = Measure(work)
    results[#results + 1] = string.format('%s %.6f %.3f %d %.6f %.3f', name, time, heap, frames, offTime, offHeap)
end

local function Skip(name) results[#results + 1] = name .. ' - - - - -' end

if not Has('Skins/BugSack.lua') then Skip('bugsack') else -- BugSack, as in tests/bugsack_spec.lua.
    local T = Fresh('Skins/BugSack.lua')
    BugSack = {OpenSack = function() end, OpenConfig = function() end, CreateOptionsTab = function() end}
    PanelTemplates_SelectTab = function() end
    PanelTemplates_DeselectTab = function() end
    local window = T.Frame('Frame', nil, 'BugSackFrame')
    local tabs = {}
    for _, name in ipairs({'BugSackTabAll', 'BugSackTabSession', 'BugSackTabLast'}) do
        local tab = T.Frame('Button', window, name); tab.label = T.FontString(tab, name); tabs[#tabs + 1] = tab
    end
    for _, name in ipairs({'BugSackPrevButton', 'BugSackHighlightButton', 'BugSackNextButton'}) do
        local button = T.Frame('Button', window, name); button.label = T.FontString(button, name)
    end
    T.Frame('Button', window, 'BugSackSendButton')
    local viewport = T.Frame('ScrollFrame', window)
    local text = T.Frame('EditBox', viewport, 'BugSackScrollText')
    text.IsMultiLine = function() return true end
    T.Install('BugSack')
    Run('bugsack', 'BugSack', T, function()
        for i = 1, 1000 do
            PanelTemplates_SelectTab(tabs[i % 3 + 1])
            if i % 10 == 0 then T.Refresh('BugSack') end
        end
        T.Flush()
    end)
end

if not Has('Skins/WhatsTraining.lua') then Skip('whatstraining') else -- as in tests/whatstraining_spec.lua.
    local T = Fresh('Skins/WhatsTraining.lua')
    local overlay = T.Frame('Frame', nil, 'WhatsTrainingOverlay')
    local window = T.Frame('Frame', overlay, 'WhatsTrainingFrame')
    local filter = T.Frame('Button', window); filter.label = T.FontString(filter, 'All')
    function window:Refresh() end
    for _ = 1, 20 do
        local row = T.Frame('Button', window)
        row.spell = {icon = T.Texture(row)}
    end
    LibStub = function() return nil end
    T.Install('WhatsTraining')
    Run('whatstraining', 'WhatsTraining', T, function()
        for _ = 1, 1000 do window:Refresh(); T.Flush() end
    end)
end

if not Has('Skins/WhisperMessenger.lua') then Skip('whisper') else -- tests/whispermessenger_spec.lua, no EUI Chat.
    local T = Fresh('Skins/WhisperMessenger.lua')
    GameTooltip = T.Frame('Frame', nil, 'GameTooltip')
    UIParent = T.Frame('Frame', nil, 'UIParent')
    T.Frame('Frame', UIParent, 'ChatFrame1')
    local window = T.Frame('Frame', UIParent, 'WhisperMessengerWindow'); window:Hide()
    function WhisperMessenger_Toggle() end
    local own = T.Frame('Button', UIParent, 'WhisperMessengerToggleIcon')
    T.FontString(T.Frame('Frame', own), '')
    T.Install('WhisperMessenger'); T.Flush()
    Run('whisper', 'WhisperMessenger', T, function()
        for i = 1, 1000 do
            T.Fire(i % 2 == 0 and 'CHAT_MSG_WHISPER' or 'CHAT_MSG_BN_WHISPER')
            if i % 4 == 0 then window:Show(); window:Hide() end
        end
        T.Flush()
    end)
end

print('MEASURE ' .. table.concat(results, ' '))
