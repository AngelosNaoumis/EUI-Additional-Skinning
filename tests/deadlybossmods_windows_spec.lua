-- DBM's windows and on-screen boxes (Integrations/DeadlyBossMods/Windows.lua): options window with
-- its list, tabs, areas and controls, raid checks, dialogs built on demand, info and range frames,
-- combat, switches and warm passes.
local function Start(features)
    local T = dofile('tests/support.lua')
    EUIAdditionalSkinningDB = {skinFeatures = features and {DeadlyBossMods = features} or nil}
    for _, name in ipairs({'DBM_GUI_OptionsFrame', 'DBM_GUI_OptionsFrameList', 'DBMRaidChecksFrame', 'DBMNotesEditor',
        'DBMUpdateReminder', 'DBM_GUI_ModOptions', 'DBMInfoFrame', 'DBMRangeCheck', 'DBMRangeCheckRadar'}) do _G[name] = nil end
    local ns = T.Load('Skins/DeadlyBossMods.lua')
    UIParent = T.Frame('Frame', nil, 'UIParent')
    local borders = {}
    ns.ApplyConfiguredBorder = function(frame, id, kind)
        assert(id == 'DeadlyBossMods' and kind == 'hud', 'a DBM box took another border kind')
        borders[frame] = (borders[frame] or 0) + 1
        return true
    end
    DBT = {CreateBar = function() end, GetBar = function() end}
    DBM = {InfoFrame = {Show = function() end}, RangeCheck = {Show = function() end}, RaidChecks = {}}
    function DBM.RaidChecks:Show()
        local frame = _G.DBMRaidChecksFrame or T.Frame('Frame', UIParent, 'DBMRaidChecksFrame')
        frame.selectedTab = 2
    end
    function DBM:ShowNoteEditor() if not _G.DBMNotesEditor then T.Frame('Frame', UIParent, 'DBMNotesEditor') end end
    return T, ns, borders
end

local function Options(T)
    local frame = T.Frame('Frame', UIParent, 'DBM_GUI_OptionsFrame')
    frame.tab = 1
    function frame:ShowTab(tab) self.tab = tab end
    function frame:DisplayFrame() end
    function frame:DisplayButton(row) row.text:SetFont('native', 12) end
    local wrapper = T.Frame('Frame', frame); wrapper.backdrop = {edgeFile = 'tooltip'}
    local list = T.Frame('ScrollFrame', wrapper, 'DBM_GUI_OptionsFrameList')
    local row = T.Frame('Button', list)
    row.text, row.highlight, row.toggle = T.FontString(row, 'General'), T.Texture(row, 'HIGHLIGHT'), T.Frame('Button', row)
    row.label = row.text; row.toggle.label = T.FontString(row.toggle, '+')
    local page = T.Frame('Frame', wrapper); page.mytype = 'panel'
    local area = T.Frame('Frame', page); area.mytype = 'area'; area.backdrop = {edgeFile = 'tooltip'}
    local button = T.Frame('Button', area); button.label = T.FontString(button, 'Reset')
    local swatch = T.Frame('Button', area); swatch.label = T.FontString(swatch, 'Colour')
    swatch.r, swatch.g, swatch.b = 1, 0, 0
    local hidden = T.Frame('Frame', wrapper); hidden.mytype, hidden.shown = 'panel', false
    local hiddenButton = T.Frame('Button', hidden); hiddenButton.label = T.FontString(hiddenButton, 'Later')
    local tabs = {}
    for index = 1, 2 do
        tabs[index] = T.Frame('Button', frame, 'DBM_GUI_OptionsFrameTab' .. index)
        tabs[index].label = T.FontString(tabs[index], 'Tab')
    end
    local close = T.Frame('Button', frame); close:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', -2, -2)
    return {frame = frame, wrapper = wrapper, list = list, row = row, page = page, area = area, button = button,
        swatch = swatch, hidden = hidden, hiddenButton = hiddenButton, tabs = tabs, close = close}
end

-- 1. The options window, loaded on demand.
local T, ns, borders = Start()
T.Install('DeadlyBossMods')
local o = Options(T)
T.loaded['DBM-GUI'] = true; T.Fire('ADDON_LOADED', 'DBM-GUI'); T.Flush()
assert(o.frame.skin.Shell, 'the DBM options window has no shell')
assert(o.close.skin.CloseButton, 'the options close button is not styled')
assert(o.wrapper.backdrop == nil and o.wrapper.skin.Panel.noBg, 'the list and page frame kept its tooltip border')
assert(o.area.backdrop == nil and o.area.skin.Panel.shade, 'an option area is not a shaded panel')
assert(o.button.skin.Button, 'an option button is not styled')
assert(not o.swatch.skin.Button, 'a colour swatch lost its colour to a button fill')
assert(not o.row.skin.Button and not o.row.toggle.skin.Button, 'a list row or its fold button got a button fill')
assert(o.row.highlight.color[1] == T.accent[1] and o.row.text.font == 'eui', 'a list row has no accent highlight or font')
assert(o.tabs[1].skin.Tab and o.tabs[1].selected == true and o.tabs[2].selected == false, 'the options tabs are not styled')
assert(not o.hiddenButton.skin.Button, 'a hidden option page was walked')

-- DBM's own changes: another tab, a page shown, a row filled again.
o.frame:ShowTab(2); T.Flush()
assert(o.tabs[1].selected == false and o.tabs[2].selected == true, 'the selected tab did not follow DBM')
o.hidden.shown = true; o.frame:DisplayFrame(); T.Flush()
assert(o.hiddenButton.skin.Button, 'an option page shown later is not styled')
o.frame:DisplayButton(o.row)
assert(o.row.text.font == 'eui', 'a refilled list row lost the font')

-- Warm passes add nothing.
local regions, children = #o.wrapper.regions, #o.frame.children
for _ = 1, 3 do T.Refresh('DeadlyBossMods') end
assert(#o.wrapper.regions == regions and #o.frame.children == children, 'a warm pass created regions or frames')

-- 2. Windows DBM builds on first use; in combat they wait.
DBM.RaidChecks:Show(); T.Flush()
assert(DBMRaidChecksFrame.skin.Shell, 'the raid check window is not styled')
T.combat = true
DBM:ShowNoteEditor(); T.Flush()
assert(not DBMNotesEditor.skin.Shell, 'a window was styled in combat')
T.combat = false; T.Fire('PLAYER_REGEN_ENABLED'); T.Flush()
assert(DBMNotesEditor.skin.Shell, 'a window held in combat was not styled after it')

-- 3. The boxes: dressed when shown, in combat too, once.
T.combat = true
local info, radar = T.Frame('Frame', UIParent, 'DBMInfoFrame'), T.Frame('Frame', UIParent, 'DBMRangeCheckRadar')
info.Center, radar.background = T.Texture(info), T.Texture(radar)
DBM.InfoFrame:Show(); DBM.RangeCheck:Show()
local edge = info.children[1]
assert(edge and borders[edge] == 1 and ns.OwnFrames[edge], 'the info frame has no HUD border')
assert(info.Center.alpha == 0 and radar.background.alpha == 0, 'the info frame or radar kept DBM background')
DBM.InfoFrame:Show()
assert(#info.children == 1 and borders[edge] == 1, 'the info frame was dressed twice')
T.combat = false
for _, fn in ipairs(ns.borderListeners) do fn(nil, nil, 'hud') end
assert(borders[edge] == 2, 'a border style change did not reach the info frame')
local fill = info.regions[#info.regions]
T.S.GetPanelColor = function() return 0.3, 0.2, 0.1, 1 end
for _, fn in ipairs(T.looks) do fn() end
assert(fill.color[1] == 0.3 and fill.color[4] == 0.8, 'the info frame fill did not follow the panel colour')

-- 4. Switched off: both parts stay DBM's.
T, ns, borders = Start({windows = false, frames = false})
T.Install('DeadlyBossMods')
o = Options(T)
T.loaded['DBM-GUI'] = true; T.Fire('ADDON_LOADED', 'DBM-GUI'); T.Flush()
info = T.Frame('Frame', UIParent, 'DBMInfoFrame'); DBM.InfoFrame:Show()
assert(not o.frame.skin.Shell and #info.children == 0, 'a switched-off DBM part was styled')
print('PASS: DBM windows: options, tabs, list rows, areas, swatches, pages, raid checks, dialogs after combat, info and range frames, switches')
