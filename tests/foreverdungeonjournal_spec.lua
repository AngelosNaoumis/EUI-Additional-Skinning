-- Forever Dungeon Journal: waits for its namespace, installs once, post-hooks its exports (originals still run), the quest worker repaints on hide instead of every frame, and only the journal methods 3.0.0 has are hooked.
local T = dofile('tests/support.lua')
local ns = T.Load('Skins/ForeverDungeonJournal.lua')

-- The namespace is not there yet: the skin waits.
local entry = ns.skinCatalogByID.ForeverDungeonJournal
T.loaded.ForeverDungeonJournal = true
T.Fire('ADDON_LOADED', 'ForeverDungeonJournal')
T.registered[T.PREFIX .. entry.label](T.S); T.Flush()
assert(#ns.modules == 1 and not ns.modules[1].attempted, 'installed before its namespace existed')

-- The journal renders quests privately through a one-shot worker frame.
local toggles = 0
local worker = T.Frame('Frame')
ForeverDungeonJournal_NS = {ToggleJournal = function() toggles = toggles + 1 end, questRefreshWorker = worker}
T.Fire('ADDON_LOADED', 'ForeverDungeonJournal'); T.Flush()
local module = T.Module('ForeverDungeonJournal')
assert(module.active, 'did not install once its namespace existed')
assert(worker.scripts.OnHide and not worker.scripts.OnUpdate, 'worker must repaint on hide, never per frame')
ForeverDungeonJournal_NS.ToggleJournal()
assert(toggles == 1 and #T.timers > 0, 'ToggleJournal hook missing or replaced the original')
T.Flush()
worker:Hide()
assert(#T.timers > 0, 'worker hide queued no refresh'); T.Flush()

-- A second session: the run tracker, header icons and looks.
local T2 = dofile('tests/support.lua')
local ns2 = T2.Load('Skins/ForeverDungeonJournal.lua')
local worker2 = T2.Frame('Frame')
-- The run tracker: FDJ builds it on the first UpdateRunTracker and redraws it every second.
local tracker, updates = nil, 0
local function BuildTracker()
    local t = T2.Frame('Frame', nil, 'ForeverDungeonJournalRunTracker')
    t.backdropColor = {0.07, 0.065, 0.06, 0.88}
    function t:SetBackdropColor(...) self.backdropColor = {...} end
    function t:SetBackdropBorderColor(...) self.backdropBorder = {...} end
    t.title = T2.FontString(t, 'Ragefire Chasm')
    t.close = T2.Frame('Button', t)
    t.reset = T2.Frame('Button', t); t.reset.Icon = T2.Texture(t.reset, 'ARTWORK')
    t.timeLabel = T2.FontString(t, 'Time'); t.timeLabel:SetPoint('TOPLEFT', t, 'TOPLEFT', 10, -30)
    t.xpLabel = T2.FontString(t, 'Mob XP'); t.xpLabel:SetPoint('TOPLEFT', t, 'TOPLEFT', 82, -30)
    t.goldLabel = T2.FontString(t, 'Gold'); t.goldLabel:SetPoint('TOPLEFT', t, 'TOPLEFT', 152, -30)
    t.time = T2.FontString(t, '1:02'); t.xp = T2.FontString(t, '120'); t.gold = T2.FontString(t, '3g')
    t.line = T2.Texture(t, 'ARTWORK')
    t.portraits = {}
    for i = 1, 2 do
        local f = T2.Frame('Frame', t); f:SetSize(38, 38)
        f.tex = T2.Texture(f, 'ARTWORK'); f.dim = T2.Texture(f, 'OVERLAY'); f.x = T2.Texture(f, 'OVERLAY')
        f.boss = {name = 'Boss ' .. i}
        t.portraits[i] = f
    end
    return t
end
local runLog
ForeverDungeonJournal_NS = {ToggleJournal = function() end, questRefreshWorker = worker2, THEMES = {current = {}},
    UpdateRunTracker = function() updates = updates + 1; tracker = tracker or BuildTracker(); tracker:Show() end,
    TrackerLootToggle = function() end,
    ToggleRunLog = function() runLog = runLog or T2.Frame('Frame', nil, 'ForeverDungeonJournalRunLog') end}
local journal = T2.Frame('Frame', nil, 'ForeverDungeonJournalFrame')
journal.optionsCogButton = T2.Frame('Button', journal)
journal.optionsCogButton:SetSize(16, 16)
journal.optionsCogButton.Icon = T2.Texture(journal.optionsCogButton, 'ARTWORK')
journal.foreverFilterButton = T2.Frame('Button', journal)
journal.foreverFilterButton:SetSize(36, 36)
journal.foreverFilterButton.icon = T2.Texture(journal.foreverFilterButton, 'ARTWORK')
local ordinaryIcon = T2.Frame('Button', journal); ordinaryIcon:SetSize(32, 32)
ordinaryIcon.icon = T2.Texture(ordinaryIcon, 'ARTWORK')
local header = T2.Frame('Frame', journal)
journal.lfgButton = T2.Frame('Button', header); journal.lfgButton:SetSize(38, 38)
journal.lfgButton.icon = T2.Texture(journal.lfgButton, 'ARTWORK')
journal.lootFilterWindow = T2.Frame('Frame', journal)
local filterInput = T2.Frame('EditBox', journal.lootFilterWindow)
T2.S.apiVersion = 4
-- The window and the run tracker share the session's one helper set.
local helperSets, createHelper = 0, ns2.CreateSkinHelper
ns2.CreateSkinHelper = function(...) helperSets = helperSets + 1; return createHelper(...) end
T2.Install('ForeverDungeonJournal')
ns2.CreateSkinHelper = createHelper
assert(helperSets == 1, 'the run tracker built a second helper set: ' .. helperSets)
assert(filterInput.skin.EditBox and not filterInput.skin.EditBox.noBorder and #filterInput.children == 0,
    'loot filter field missed the native edit-box border')
assert(not journal.optionsCogButton.Icon.skin and not journal.foreverFilterButton.icon.skin
    and ordinaryIcon.icon.skin.SquareIcon == ordinaryIcon, 'border exemptions spread beyond the gear and WoW logo')
assert(journal.lfgButton.icon.skin.SquareIcon == true, 'dungeon header icon kept its 1px square-icon edge')
ForeverDungeonJournal_NS.UpdateRunTracker()
assert(updates == 1, 'UpdateRunTracker replaced')
assert(tracker.skin.Panel and tracker.backdropColor[4] == 0, 'tracker kept its brown backdrop')
local trackerHudHost
for _, child in ipairs(tracker.children) do if ns2.OwnFrames[child] then trackerHudHost = child end end
assert(trackerHudHost, 'FDJ RunTracker did not receive a configured HUD border host')
assert(tracker.close.skin.CloseButton and tracker.reset.skin.Button, 'tracker header buttons not styled')
assert(tracker.timeLabel:GetText() == 'TIME' and tracker.xpLabel:GetText() == 'MOB XP', 'stat labels not capitalised')
local boss = tracker.portraits[1]
assert(boss.x.path == 'Interface\\RaidFrame\\ReadyCheck-Ready', 'killed mark not a check badge')
-- HUD border changes redraw the tracker's and rows' one host; they never add another.
tracker.lootRow = T2.Frame('Frame', tracker)
ForeverDungeonJournal_NS.UpdateRunTracker(); updates = 1
local function OwnHosts(frame)
    local n = 0
    for _, child in ipairs(frame.children) do if ns2.OwnFrames[child] then n = n + 1 end end
    return n
end
local hostsBefore = OwnHosts(tracker)
for _ = 1, 3 do ns2.RefreshConfiguredBorders('ForeverDungeonJournal', nil, 'hud') end
assert(hostsBefore == 1 and OwnHosts(tracker) == 1 and OwnHosts(tracker.lootRow) == 1, 'a HUD border change added another tracker border')
ns2.SetSkinBorderMode('ForeverDungeonJournal', 'off', 'hud')
ns2.RefreshConfiguredBorders('ForeverDungeonJournal', nil, 'hud')
assert(not trackerHudHost:IsShown(), 'HUD Border Off left the tracker border shown')
ns2.SetSkinBorderMode('ForeverDungeonJournal', 'default', 'hud')
ns2.RefreshConfiguredBorders('ForeverDungeonJournal', nil, 'hud')
assert(trackerHudHost:IsShown() and OwnHosts(tracker) == 1, 'the tracker border did not come back')
local regions = 0
for _, f in ipairs({tracker, boss}) do regions = regions + #f.regions end
boss.kill = true
for _ = 1, 3 do ForeverDungeonJournal_NS.UpdateRunTracker() end
local after = 0
for _, f in ipairs({tracker, boss}) do after = after + #f.regions end
assert(after == regions, 'repeat tracker passes created regions')
local fill
for _, region in ipairs(tracker.regions) do if region.height == 2 and region ~= tracker.line then fill = region end end
assert(fill and fill:IsShown() and fill.width and fill.width > 0, 'boss progress not shown on the divider')
assert(T2.Module('ForeverDungeonJournal').active and worker2.scripts.OnHide and not worker2.scripts.OnUpdate,
    'worker not hooked on hide, or hooked per frame')
T2.S.GetPanelColor = function() return 0.12, 0.09, 0.07, 0.85 end
for _, callback in ipairs(T2.looks) do callback() end
local content = ForeverDungeonJournal_NS.THEMES.current.content
assert(content[1] == 0.12 and content[2] == 0.09 and content[3] == 0.07 and content[4] == 0.85,
    'Journal palette did not adopt the current EllesmereUI panel color')
-- A selected row is the palette's "selected" shade of the accent.
local selected, ar, ag, ab = ForeverDungeonJournal_NS.THEMES.current.rowSelected, T2.S.GetAccentColor()
assert(math.abs(selected[1] - math.max(0.01, ar * 0.25)) < 1e-6 and math.abs(selected[2] - math.max(0.01, ag * 0.25)) < 1e-6
    and selected[4] == 0.95, 'selected row is not the palette selected shade of the accent')
-- Combat holds the journal's pass: a field added in combat is styled once combat ends.
local late = T2.Frame('EditBox', journal.lootFilterWindow)
T2.combat = true
ForeverDungeonJournal_NS.ToggleJournal(); T2.Flush()
assert(not (late.skin and late.skin.EditBox), 'journal pass ran in combat')
T2.combat = false
T2.Fire('PLAYER_REGEN_ENABLED'); T2.Flush()
assert(late.skin and late.skin.EditBox, 'journal pass did not resume after combat')

-- The search box is moved once (state in a weak table, no field on FDJ's frame): a later pass
-- leaves FDJ's own placement alone.
local search = T2.Frame('EditBox', journal)
journal.searchEditBox = search
ForeverDungeonJournal_NS.ToggleJournal(); T2.Flush()
assert(select(4, search:GetPoint(1)) == 18 and search.fdjSkinAligned == nil, 'search box not moved once, or state kept on it')
search:ClearAllPoints(); search:SetPoint('TOPLEFT', journal, 'TOPLEFT', 99, 0)
ForeverDungeonJournal_NS.ToggleJournal(); T2.Flush()
assert(select(4, search:GetPoint(1)) == 99, 'search box moved again on a later pass')

-- Windows FDJ builds on first use: the Run Log through an exported opener, the tracker menu on a
-- right-click of the tracker (a local function), each watched once with the window shell.
ForeverDungeonJournal_NS.ToggleRunLog(); T2.Flush()
assert(runLog and runLog.skin and runLog.skin.Shell, 'Run Log built after install got no shell')
local trackerMenu = T2.Frame('Frame', nil, 'ForeverDungeonJournalTrackerMenu')
tracker.scripts.OnMouseUp(tracker, 'RightButton'); T2.Flush()
assert(trackerMenu.skin and trackerMenu.skin.Shell, 'tracker menu found after a right-click got no shell')

-- Quest inset edges take the panel colour once; a warm pass writes nothing again.
local edge = T2.Texture(journal, 'ARTWORK')
local edgeWrites, setColor = 0, edge.SetColorTexture
function edge:SetColorTexture(...) edgeWrites = edgeWrites + 1; return setColor(self, ...) end
journal.questInsetEdges = {edge}
ForeverDungeonJournal_NS.ToggleJournal(); T2.Flush()
ForeverDungeonJournal_NS.ToggleJournal(); T2.Flush()
assert(edgeWrites == 1 and edge.color, 'inset edge colour not set once, or written again on a warm pass')

print('PASS: Forever Dungeon Journal namespace wait, single install, post-hooked exports, worker repaint on hide, header icons without the square edge, run tracker look, pass held through combat')
