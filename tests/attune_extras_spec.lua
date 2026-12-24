-- Attune extras: status scheme, window scale, icon view, line weight, zoom bar (live, stored, limit, Fit, Ctrl + wheel, login), skip check, dungeon banner/background/off, search (normalizing, faction, status, filters, keys, jump, marks, Esc) and detail/results modules.
local T = dofile('tests/support.lua')
local ns = T.Load()
local settings
local register = ns.RegisterSkinSettings
ns.RegisterSkinSettings = function(id, sections, options)
    if id == 'Attune' then settings = sections end
    return register(id, sections, options)
end
assert(loadfile(T.DIR .. 'Skins/Attune.lua'))(T.ADDON, ns)
local function Setting(key, value)
    for _, section in ipairs(settings) do
        for _, s in ipairs(section.settings) do
            if s.key == key then ns.SetSkinSetting('Attune', key, value, s.default); s.apply(value); T.Flush(); return end
        end
    end
    error('no setting ' .. key)
end

UIParent = T.Frame('Frame', nil, 'UIParent')
local ctrl = false
UnitClass = function() return 'Hunter', 'HUNTER' end
UnitFactionGroup = function() return 'Alliance' end
IsControlKeyDown = function() return ctrl end
IsShiftKeyDown = function() return false end
strsplit = function(sep, text)
    local out = {}
    for part in (text .. sep):gmatch('(.-)' .. sep) do out[#out + 1] = part end
    return table.unpack(out)
end
GameTooltip = {SetOwner = function() end, SetText = function() end, AddLine = function() end, Show = function() end, Hide = function() end}
C_QuestLog = {IsOnQuest = function(id) return id == 222 end}

Attune = {}
Attune_DB = {zoom = 1, iconView = true, toons = {Tester = {done = {['10-1'] = true}, attuned = {['10'] = 40}}}}
Attune_Data = {
    attunes = {{ID = 10, NAME = 'Molten Core', SHORT = 'MC', FACTION = 'Both', LEVELS = '60', ICON = 135818},
        {ID = 11, NAME = 'Onyxia Core', FACTION = 'Horde'}},
    steps = {{ID = 1, ID_ATTUNE = '10', TYPE = 'Quest', ID_WOWHEAD = '111', LOCATION = 'Blackrock Depths'},
        {ID = 2, ID_ATTUNE = '10', TYPE = 'Item', ID_WOWHEAD = '555', FOLLOWS = '1'},
        {ID = 3, ID_ATTUNE = '10', TYPE = 'Quest', ID_WOWHEAD = '222', FOLLOWS = '2'},
        {ID = 4, ID_ATTUNE = '11', TYPE = 'Quest', ID_WOWHEAD = '333'}},
}
-- Attune builds these indexes at load (Attune_BuildStepIndex).
Attune_Data.attuneById, Attune_Data.stepsByAttune = {}, {}
for _, a in ipairs(Attune_Data.attunes) do Attune_Data.attuneById[tostring(a.ID)] = a end
for _, step in ipairs(Attune_Data.steps) do
    local list = Attune_Data.stepsByAttune[step.ID_ATTUNE] or {}
    list[#list + 1] = step
    Attune_Data.stepsByAttune[step.ID_ATTUNE] = list
end
AttuneLang = {Q1_111 = 'Attunement to the Core', I_555 = 'Eternal Quintessence', Q1_222 = 'The Core Shard',
    Q1_333 = 'Horde Core Quest', Survey = 'Survey', Results = 'Results', Attunes = 'Attunes', WillNotDo = 'Will not do'}

local main = T.Frame('Frame', UIParent, 'Attune_MainFrame')
local chrome = T.Frame('Frame', main, 'AttuneBronzeChrome'); chrome.CloseButton = T.Frame('Button', chrome)
local guildBtn = T.Frame('Button', main, 'GuildButton')
local surveyBtn = T.Frame('Button', main); function surveyBtn:GetText() return 'Survey' end
local statusbg = T.Frame('Button', main)
T.Frame('Frame', main, 'Attune_SurveyMenuFrame') -- the window module needs it
local widget = {frame = main, content = T.Frame('Frame', main), statustext = T.FontString(statusbg, 'v16001-46'),
    titletext = T.FontString(T.Frame('Frame', main), 'Attune'),
    sizer_se = T.Frame('Frame', main), sizer_s = T.Frame('Frame', main), sizer_e = T.Frame('Frame', main)}
main.obj = widget
local viewToggle = T.Frame('Button', main); _G.attunelocal_viewToggle = viewToggle

local treeframe = T.Frame('Frame', main)
local outer = T.Frame('Frame', widget.content)
local scroll = {type = 'ScrollFrame', frame = outer, scrollframe = T.Frame('ScrollFrame', outer),
    content = T.Frame('Frame', outer), scrollbar = T.Frame('Frame', outer), DoLayout = function() end, children = {},
    localstatus = {offset = 0}}
function scroll.scrollbar:SetValue(v) self.value = v end
scroll.scrollframe.width, scroll.scrollframe.height = 364, 500
scroll.content.top, scroll.content.height = 1000, 1500
local headLabel = {type = 'Label', frame = T.Frame('Frame', scroll.content), label = T.FontString(scroll.content, 'Molten Core')}
local headGroup = {type = 'SimpleGroup', frame = T.Frame('Frame', scroll.content), children = {headLabel}}
local maskGroup = {type = 'SimpleGroup', frame = T.Frame('Frame', scroll.content), SetHeight = function(s, h) s.frame.height = h end}
scroll.children = {headGroup, maskGroup}

local selectedPath
local tree = {type = 'TreeGroup', frame = T.Frame('Frame', main), treeframe = treeframe,
    border = T.Frame('Frame', main), dragger = T.Frame('Frame', main), scrollbar = T.Frame('Slider', treeframe),
    buttons = {}, localstatus = {groups = {}}, RefreshTree = function() end, OnRelease = function() end,
    children = {{children = {scroll}}}}
function tree:SelectByPath(...) selectedPath = {...}; Attune_Select(selectedPath[#selectedPath]) end
widget.children = {tree}

local slider = T.Frame('Frame', outer); slider.obj = {type = 'Slider', frame = slider}
local art = T.Texture(outer, 'BACKGROUND'); art.path = 12345; art.alpha = 0.08
Attune_GraphRoot = T.Frame('Frame', scroll.content, 'Attune_GraphRoot'); Attune_GraphRoot:Hide()
Attune_GraphRoot:SetPoint('TOP', scroll.content, 'TOP', 0, -50)
local nodes = {}
for i, x in ipairs({-150, 0, 150}) do
    local node = T.Frame('Frame', Attune_GraphRoot, 'Attune_Node_' .. i)
    node:SetPoint('TOP', Attune_GraphRoot, 'TOP', x, -20)
    node:SetBackdropColor(0.851, 0.608, 0.0, 1)
    node.width, node.height, node.top = 170, 48, 500
    _G['Attune_Title_' .. i] = T.FontString(node, 'Step ' .. i)
    _G['Attune_Icon_' .. i] = T.Texture(node)
    _G['Attune_Type_' .. i] = T.FontString(node, 'Quest')
    _G['Attune_Notif_' .. i] = T.Frame('Button', node); _G['Attune_Notif_' .. i]:Hide()
    nodes[i] = node
end

AttuneSkipCheck = T.Frame('Button', outer, 'AttuneSkipCheck')
AttuneSkipCheck.text = T.FontString(AttuneSkipCheck, 'Will not do')

local selects, applied = {}, {}
Attune_SlashCommandHandler = function() end
Attune_Frame = function() end
Attune_ToggleView = function() end
Attune_UpdateWindowPortrait = function() end
Attune_CreateNode = function() end
Attune_DrawSideFeeder = function() end
Attune_CreateZoomSlider = function() end
Attune_ReleaseZoomSlider = function() end
Attune_ApplyGraphPan = function() end
Attune_UpdateGraphPanLimits = function() Attune_GraphRoot:SetScale(Attune_DB.zoom) end
Attune_ReloadAttuneTree = function() end
Attune_SetIconView = function(on) Attune_DB.iconView = on end
Attune_PathForAttune = function(id) return 'Raids\001' .. id end
Attune_GetLastViewed = function() return 'Raids\00110' end
Attune_ApplyGraphZoom = function(zoom) applied[#applied + 1] = zoom; Attune_DB.zoom = zoom; Attune_GraphRoot:SetScale(zoom) end
Attune_Select = function(id, quiet)
    selects[#selects + 1] = {id = id, quiet = quiet}
    art:Show(); art.alpha = 0.08
    Attune_GraphRoot:Show()
end
Attune_NextFrameLayout = function() end
Attune_NextFrameUpdate = function() end
Attune_CreateSkipCheck = function() end
Attune_UpdateSkipCheck = function() end
Attune_RefreshOpenStatLabels = function() end
Attune_ShowQuestDetail = function() end
Attune_HideQuestDetail = function() end
Attune_ShowQuestRewards = function() end
Attune_ShowResultList = function() end
Attune_EnsureResultHolder = function() end
Attune_ResultRowHeight = function() return 26 end
Attune_UpdateResultScroll = function() end
showPatchStep = function() return true end

T.Install('Attune')
local P = ns.AttunePort
local function Near(a, b) return type(a) == 'number' and math.abs(a - b) < 0.001 end

-- Window scale, status scheme and icon view.
assert(main.scale == nil and Attune_DB.iconView == false, 'scale written at 100 % or icon view left on')
assert(not viewToggle:IsShown(), 'list/icon switch shown')
Setting('windowScale', 120)
assert(Near(main.scale, 1.2), 'window scale not applied')
Setting('statusScheme', 'classic')
assert(P.Theme.StatusScheme() == 'classic', 'status scheme not updated')
Setting('statusScheme', 'modern')
Setting('hideIconView', false); assert(viewToggle:IsShown(), 'switch not shown')
Setting('hideIconView', true); assert(not viewToggle:IsShown(), 'switch not hidden')

-- The status scheme repaints at once, and Reset to Defaults applies the defaults.
local painted, repaints = nil, 0
local bound = {} -- held: Theme's bindings are weak
P.Theme.Bind(bound, function() painted = P.Theme.StatusScheme(); repaints = repaints + 1 end)
Setting('statusScheme', 'classic')
assert(painted == 'classic' and repaints == 2, 'a new status scheme did not repaint')
ns.ResetSkinSettings('Attune'); T.Flush()
assert(painted == 'modern' and Near(main.scale, 1), 'Reset to Defaults kept the old look')
assert(bound)

-- Lines and chain selection.
local function Line(name) local l = T.Texture(Attune_GraphRoot, 'ARTWORK', 'Line'); l.thickness = 6; l.sublevel = 1; _G[name] = l; return l end
local l1, l2, l3 = Line('Attune_Line1_2_1'), Line('Attune_Line2_2_1'), Line('Attune_Line3_2_1')
Attune_CreateNode({ID = 2, FOLLOWS = '1'})
Attune_CreateZoomSlider()
Attune_Select('10')
assert(l1.thickness == 3 and l2.thickness == 3 and l3.thickness == 3, 'lines not at normal weight')
assert(not slider.shown, 'Attune zoom slider not hidden')
local zbar = P.Skin.ZoomState().bar
assert(zbar and zbar:IsShown() and zbar.value.text.text == '100 %', 'zoom bar missing or wrong text')

-- Zoom steps, Ctrl + wheel, Fit and limit.
zbar.plus.scripts.OnClick(zbar.plus)
assert(Near(Attune_DB.zoom, 1.25) and Near(ns.SkinSetting('Attune', 'zoom', 0), 1.25), '125 % zoom not applied/saved')
zbar.minus.scripts.OnClick(zbar.minus)
assert(Near(Attune_DB.zoom, 1.0), '100 % zoom not applied')
ctrl = true; scroll.scrollframe.scripts.OnMouseWheel(scroll.scrollframe, -1); ctrl = false
assert(Near(Attune_DB.zoom, 0.9), 'Ctrl + wheel did not zoom down')
Setting('zoomAbove100', false)
zbar.plus.scripts.OnClick(zbar.plus); zbar.plus.scripts.OnClick(zbar.plus)
assert(Near(Attune_DB.zoom, 1.0), 'zoom went above 100 % with limit')
Setting('zoomAbove100', true)
Attune_ApplyGraphZoom(0.75); zbar.plus.scripts.OnClick(zbar.plus); zbar.plus.scripts.OnClick(zbar.plus)
assert(Near(Attune_DB.zoom, 1.25))
Attune_ApplyGraphZoom(1) -- Attune applies its own stored zoom
T.Fire('PLAYER_LOGIN'); T.Flush()
assert(Near(Attune_DB.zoom, 1.25), 'saved zoom not restored after PLAYER_LOGIN')

-- Dungeon picture modes.
Setting('dungeonArt', 'background')
assert(art.alpha == 0.08 and not P.Skin.GraphState().head.card.art:IsShown(), 'background art wrong')
Setting('dungeonArt', 'off')
assert(art.alpha == 0 and not P.Skin.GraphState().head.card.art:IsShown(), 'off art wrong')
Setting('dungeonArt', 'banner')
assert(P.Skin.GraphState().head.card.art:IsShown(), 'banner art not restored')

-- Search: normalize, hits, filter chips, onlyOpen, jump, marks, Esc.
assert(P.Search.Normalize("Atal'Hakkar") == 'atal hakkar', 'normalize failed')
assert(P.Search.Normalize('D\195\188sterbruch') == 'dusterbruch', 'umlaut folding failed')
local ss = P.Skin.SearchState()
local field = ss.W().field
field:SetFocus()
field.edit:SetText('core')
field.edit.scripts.OnTextChanged(field.edit, true)
assert(ss.W().overlay:IsShown() and ss.S.result.total == 3, 'search overlay/hits wrong')
ss.setFilter('quest')
assert(ss.S.result.total == 2, 'quest filter wrong')
ss.setOnlyOpen(true)
assert(ss.S.result.total == 1, 'onlyOpen filter wrong')
-- "+N more" goes away once its group is expanded, even with more matches than an expanded list holds.
local run = P.Search.Run
P.Search.Run = function(...)
    local result = run(...)
    for _, group in ipairs(result.groups) do group.total = #group.items + 50 end
    return result
end
ss.render()
local more = ss.W().pool.more[1]
assert(more:IsShown(), 'no row for the matches left out')
more.scripts.OnClick(more)
assert(not more:IsShown(), 'the "+N more" row stayed after its group was expanded')
P.Search.Run = run
ss.setFilter('all'); ss.setOnlyOpen(false)
ss.move(1)
local queued = #T.delays
field.edit.scripts.OnEnterPressed(field.edit)
assert(selectedPath and selectedPath[2] == '10', 'jump did not select attunement')
assert(T.Delayed(0, queued) and T.Delayed(0.3, queued), 'jump reveal is not a next-frame pass plus a final pass at 0.3 s')
T.Flush()
queued = #T.delays
field.edit:ClearFocus()
assert(T.Delayed(0.15, queued), 'results list does not wait 0.15 s after the search box loses focus')
T.Flush()

-- SkipCheck
Attune_CreateSkipCheck()
assert(P.Skin.SkipCheckState() and P.Skin.SkipCheckState():IsShown(), 'SkipCheck not styled')

print('PASS: Attune extras (status scheme, scale, icon view, line weight, zoom bar, dungeon picture, search, SkipCheck)')
