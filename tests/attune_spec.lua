-- Attune: flat window shell, header (Attunes/Results switch, options, close), status strip and survey menu, list rows and thin scrollbar, graph cards/connectors/OR pills/side boxes/chain header, detail panel, results table, Next window, live looks, combat deferral and off switch.
local T = dofile('tests/support.lua')
local ns = T.Load('Skins/Attune.lua')
-- These checks start on the EllesmereUI windows button style (the default is Game Menu); Game Menu is checked below.
EUIAdditionalSkinningDB = {buttonStyle = 'window'}
-- Before EllesmereUI's panel colour is read, Attune's panel tokens are the palette's default panel
-- and its shades, not colours of its own.
do
    local tokens, Pal = ns.AttunePort.Theme.Get(), ns.Palette
    local d = Pal.DEFAULT_PANEL
    local cr, cg, cb = Pal.ShadeOf('control', d[1], d[2], d[3])
    local ir = Pal.ShadeOf('inset', d[1], d[2], d[3])
    assert(tokens.bg[1] == d[1] and tokens.bg[3] == d[3] and tokens.bg[4] == 0.97
        and tokens.control[1] == cr and tokens.control[3] == cb and tokens.control[4] == 0.9
        and tokens.inputBg[1] == ir and tokens.onAccent[3] == Pal.DARK_TEXT[3],
        'Attune starts from its own panel colours instead of the palette default')
end

-- Minimal Attune environment matching Adapters/AttuneCompat.lua.
UIParent = T.Frame('Frame', nil, 'UIParent')
UnitClass = function() return 'Hunter', 'HUNTER' end
UnitFactionGroup = function() return 'Alliance' end
GameTooltip = {SetOwner = function() end, SetText = function() end, AddLine = function() end, Show = function() end, Hide = function() end}
C_QuestLog = {IsOnQuest = function() return false end}

Attune = {}
Attune_DB = {zoom = 1, iconView = false, showNextSteps = true, toons = {Tester = {done = {['10-1'] = true}, attuned = {['10'] = 50}}}}
Attune_Data = {
    attunes = {{ID = 10, NAME = 'Molten Core', SHORT = 'MC', FACTION = 'Both', LEVELS = '60', GROUPSIZE = 40, ICON = 135818, DESC = 'Core desc'}},
    steps = {{ID = 1, ID_ATTUNE = '10', TYPE = 'Quest', ID_WOWHEAD = '111', LOCATION = 'Blackrock Depths', ICON = 134400}},
    attuneById = {}, stepsByAttune = {},
}
Attune_Data.attuneById['10'] = Attune_Data.attunes[1]
Attune_Data.stepsByAttune['10'] = Attune_Data.steps
AttuneLang = {Survey = 'Survey', Results = 'Results', Attunes = 'Attunes', WillNotDo = 'Will not do',
    NextSteps_TITLE = 'Attune: Next', Q1_111 = 'Attunement to the Core'}

Attune_SlashCommandHandler = function() end
Attune_Frame = function() end
Attune_ToggleView = function() end
Attune_UpdateWindowPortrait = function() end
Attune_PathForAttune = function(id) return 'Raids\001' .. id end
Attune_GetLastViewed = function() return 'Raids\00110' end
Attune_ReloadAttuneTree = function() end
Attune_SetIconView = function(on) Attune_DB.iconView = on end
Attune_Select = function() Attune_GraphRoot:Show() end
Attune_CreateNode = function() end
Attune_DrawSideFeeder = function() end
Attune_ApplyGraphPan = function() end
Attune_UpdateGraphPanLimits = function() end
Attune_ApplyGraphZoom = function(z) Attune_DB.zoom = z end
Attune_CreateZoomSlider = function() end
Attune_ReleaseZoomSlider = function() end
Attune_ShowQuestDetail = function() end
Attune_HideQuestDetail = function() end
Attune_ShowQuestRewards = function() end
Attune_ShowResultList = function() end
Attune_EnsureResultHolder = function() end
Attune_ResultRowHeight = function() return 26 end
Attune_UpdateResultScroll = function() end
Attune_NextFrameLayout = function() end
Attune_NextFrameUpdate = function() end
Attune_CreateSkipCheck = function() end
Attune_UpdateSkipCheck = function() end
Attune_RefreshOpenStatLabels = function() end
showPatchStep = function() return true end

local main = T.Frame('Frame', UIParent, 'Attune_MainFrame')
local chrome = T.Frame('Frame', main, 'AttuneBronzeChrome')
chrome.CloseButton = T.Frame('Button', chrome)
local guildBtn = T.Frame('Button', main, 'GuildButton')
local surveyBtn = T.Frame('Button', main); surveyBtn.text = 'Survey'
function surveyBtn:GetText() return self.text end
local closeBtn = T.Frame('Button', main)
local titleBar = T.Frame('Frame', main)
local statusbg = T.Frame('Button', main)
local sizerSE = T.Frame('Frame', main); T.Texture(sizerSE, 'OVERLAY')
local widget = {
    frame = main, content = T.Frame('Frame', main),
    statustext = T.FontString(statusbg, 'Attune v16001-46'),
    titletext = T.FontString(titleBar, 'Attune'),
    sizer_se = sizerSE, sizer_s = T.Frame('Frame', main), sizer_e = T.Frame('Frame', main),
}
closeBtn.obj = widget
main.obj = widget

local surveyMenu = T.Frame('Frame', main, 'Attune_SurveyMenuFrame')
surveyMenu.obj = {children = {}}

-- TreeGroup + ScrollFrame + GraphRoot
local treeframe = T.Frame('Frame', main)
local border = T.Frame('Frame', main)
local dragger = T.Frame('Frame', main)
local scrollbar = T.Frame('Slider', treeframe); local thumb = T.Texture(scrollbar, 'OVERLAY')
function scrollbar:GetThumbTexture() return thumb end
local treeRow = T.Frame('Button', treeframe)
treeRow.text = T.FontString(treeRow, 'Molten Core (60)')
treeRow.icon = T.Texture(treeRow, 'ARTWORK')
treeRow.toggle = T.Frame('Button', treeRow)
treeRow.treeline = {level = 2, text = 'Molten Core (60)', value = '10', icon = 135818}
treeRow.selected = true

local outer = T.Frame('Frame', border)
local scroll = {
    type = 'ScrollFrame', frame = outer, scrollframe = T.Frame('ScrollFrame', outer),
    content = T.Frame('Frame', outer), scrollbar = T.Frame('Slider', outer),
    DoLayout = function() end, children = {},
}
scroll.scrollframe.width, scroll.scrollframe.height = 500, 500
scroll.content.width, scroll.content.height = 500, 900
local headLabel = {type = 'Label', frame = T.Frame('Frame', scroll.content), label = T.FontString(scroll.content, 'Molten Core')}
headLabel.frame.level = 40 -- Attune 52 nests the title deeper than the card's usual level
local headGroup = {type = 'SimpleGroup', frame = T.Frame('Frame', scroll.content), children = {headLabel}}
local maskGroup = {type = 'SimpleGroup', frame = T.Frame('Frame', scroll.content), SetHeight = function(s, h) s.frame.height = h end}
scroll.children = {headGroup, maskGroup}
local art = T.Texture(outer, 'BACKGROUND'); art.path = 12345; art.alpha = 0.08

local tree = {
    type = 'TreeGroup', frame = T.Frame('Frame', main),
    treeframe = treeframe, border = border, dragger = dragger, scrollbar = scrollbar,
    buttons = {treeRow}, localstatus = {groups = {}},
    SelectByPath = function() end, RefreshTree = function() end, OnRelease = function() end,
    children = {{children = {scroll}}},
}
treeRow.obj = tree
widget.children = {tree}

Attune_GraphRoot = T.Frame('Frame', scroll.content, 'Attune_GraphRoot')
Attune_GraphRoot:SetPoint('TOP', scroll.content, 'TOP', 0, -50)
local node1 = T.Frame('Frame', Attune_GraphRoot, 'Attune_Node_1')
node1:SetBackdropColor(0.373, 0.729, 0.275, 1)
node1:SetPoint('TOP', Attune_GraphRoot, 'TOP', 0, -20)
_G.Attune_Icon_1 = T.Texture(node1, 'ARTWORK')
_G.Attune_Title_1 = T.FontString(node1, 'Attunement to the Core')
_G.Attune_Type_1 = T.FontString(node1, 'Quest')
-- Its completion badge: Attune's notif button with its count and completion art.
_G.Attune_Notif_1 = T.Frame('Button', node1)
local notifArt = T.Texture(_G.Attune_Notif_1); notifArt:SetTexture('Interface/Attune/Completion')
_G.Attune_Notif_1.GetNormalTexture = function() return notifArt end
_G.Attune_NotifText_1 = T.FontString(node1, '3')
local or1 = T.Frame('Frame', Attune_GraphRoot, 'Attune_OrLabel_1')
or1.ring = T.Texture(or1); or1.fill = T.Texture(or1); or1.label = T.FontString(or1, 'OR')
local sideBox = T.Frame('Frame', Attune_GraphRoot, 'Attune_SideBox')
local sideTitle = T.FontString(sideBox, 'Inside')
_G.Attune_SideBoxTitle = sideTitle

-- Next window
local nextFrame = T.Frame('Frame', UIParent, 'AttuneNextFrame')
nextFrame.scroll = T.Frame('ScrollFrame', nextFrame); nextFrame.content = T.Frame('Frame', nextFrame)
nextFrame.empty = T.FontString(nextFrame, ''); nextFrame.grip = T.Frame('Frame', nextFrame)
nextFrame.minBtn = T.Frame('Button', nextFrame); nextFrame.minBtn.text = T.FontString(nextFrame.minBtn, '_')
local nextClose = T.Frame('Button', nextFrame); nextClose.width = 16; nextClose.text = T.FontString(nextClose, 'x')
local nextRow = T.Frame('Button', nextFrame); nextRow.text = T.FontString(nextRow, 'Next step')
T.Texture(nextRow, 'HIGHLIGHT')
nextFrame.rows = {nextRow}

-- Native EUI window border created by public S.Shell and tracked via WSkin.FFD.
local borderFrame
local FFD = {}
local baseShell = T.S.Shell
T.S.Shell = function(host, opts)
    baseShell(host, opts)
    if not FFD[host] then
        borderFrame = T.Frame('Frame', host)
        FFD[host] = {atlasBorderFrame = borderFrame}
        FFD[borderFrame] = {windowBorderBody = host}
    end
end
EllesmereUI._ModuleNS = {
    EllesmereUIBlizzardSkin = {
        WSkin = {
            FFD = FFD,
            GetFFD = function(f) return FFD[f] end,
            RegisterWindowBorder = function() end,
        },
    },
}

-- Combat defers install until PLAYER_REGEN_ENABLED.
T.combat = true
-- In combat the factory itself waits, so there is no module yet (T.Install's lookup fails).
assert(not pcall(T.Install, 'Attune'), 'skin factory ran in combat')
for _, module in ipairs(ns.modules) do assert(module.id ~= 'Attune' or not module.active, 'installed in combat') end
T.combat = false
T.Fire('PLAYER_REGEN_ENABLED'); T.Flush()
assert(T.Module('Attune').active, 'did not install after combat')

local P = ns.AttunePort
assert(P.Modules.IsActive('window'), 'window module not active')
assert(P.Modules.IsActive('tree'), 'tree module not active')
assert(P.Modules.IsActive('graph'), 'graph module not active')
assert(P.Modules.IsActive('nextWindow'), 'nextWindow module not active')

local W = P.Skin.Window()
assert(W and W.back and W.header and W.seg and W.survey, 'window chrome not built')
assert(W.borderHost == borderFrame and ns.OwnFrames[borderFrame], 'native S.Shell window border not attached and tracked')
assert(not W.back.fnBox.edges[1]:IsShown(), '1px edge should stay hidden when native S.Shell border is active')
assert(not chrome:IsShown(), 'bronze chrome not hidden')
assert(guildBtn.alpha == 0 and surveyBtn.alpha == 0, 'original bottom buttons not concealed')

-- Button style: gamemenu delegates Kit.Button to EUI S.Button and toggles back cleanly.
assert(not W.survey.skin.Button, 'default button style should use flat Kit.Button')
EUIAdditionalSkinningDB.buttonStyles = {Attune = 'gamemenu'}
ns.RefreshButtonStyle('Attune')
assert(W.survey.skin and W.survey.skin.Button, 'gamemenu style did not invoke S.Button')
assert(not W.survey.fnBox.bg:IsShown() and not W.survey.fnBox.edges[1]:IsShown(), 'flat box not hidden in gamemenu style')
FFD[W.survey] = {bg = T.Texture(W.survey), hover = T.Texture(W.survey), btnBorder = T.Frame('Frame', W.survey)}
EUIAdditionalSkinningDB.buttonStyles = {Attune = 'window'}
ns.RefreshButtonStyle('Attune')
assert(W.survey.fnBox.bg:IsShown() and not FFD[W.survey].btnBorder:IsShown(), 'switching back to window style did not restore flat button')
EUIAdditionalSkinningDB.buttonStyles = {Attune = 'gamemenu'}
ns.RefreshButtonStyle('Attune')
assert(FFD[W.survey].btnBorder:IsShown() and FFD[W.survey].bg.alpha == 1, 'round-trip back to gamemenu style did not restore EUI button')

Attune_CreateNode({ID = 1})
Attune_Select('10')
-- A selection notes the chain's height, which zoom needs to fit the content.
assert(P.Attune.FitGraphContent(), 'chain height not noted on selection')
local gs = P.Skin.GraphState()
assert(gs.decos[node1] and gs.decos[node1]:IsShown(), 'node decoration not shown')
-- The done badge's text is readable on its fill (the palette's text-on-fill rule).
local doneBadge = gs.decos[node1].badge
local success = P.Theme.Get().success
local br, bg, bb = T.ns.Palette.TextOn(success[1], success[2], success[3])
assert(doneBadge.kind == 'done' and doneBadge:IsShown(), 'completion badge not shown')
assert(doneBadge.text.textColor[1] == br and doneBadge.text.textColor[3] == bb, 'done badge text not readable on its fill')
assert(gs.orDecos[or1] and gs.orDecos[or1]:IsShown(), 'OR pill not shown')
assert(gs.side and gs.side:IsShown(), 'side box not styled')
assert(gs.head and gs.head.clip:IsShown(), 'chain header not shown')
assert(gs.head.card:GetFrameLevel() > headLabel.frame:GetFrameLevel(), 'Attune\'s own title draws over the chain header')
local wash
for _, region in ipairs(nextRow.regions) do if region.layer == 'HIGHLIGHT' and ns.OwnFrames[region] then wash = region end end
assert(wash and nextRow.regions[2].alpha == 0, 'Next window row wash missing, or the native highlight still shown')
local nextHudHost
for _, child in ipairs(nextFrame.children) do if ns.OwnFrames[child] then nextHudHost = child end end
assert(nextHudHost, 'Attune Next window did not receive an owned HUD border host')

-- Live EUI accent change repaints without error.
T.accent = {0.9, 0.2, 0.3}
for _, fn in ipairs(T.looks) do fn() end
assert(P.Theme.Get().accent[1] == 0.9, 'live accent update did not reach Attune theme')

-- Quest detail and rewards: styled on show, and again when Attune finishes a later fill (it ends
-- every fill by sizing the content), with no timer of our own.
assert(P.Modules.IsActive('detail'), 'detail module not active')
local detail = T.Frame('Frame', UIParent, 'AttuneQuestDetail')
detail.title, detail.subtitle = T.FontString(detail, 'Quest'), T.FontString(detail, '')
detail.map, detail.rewardChild = T.Frame('Frame', detail), T.Frame('Frame', detail)
detail.separator = T.Texture(detail, 'ARTWORK')
local rewardsFrame = T.Frame('Frame', UIParent, 'AttuneQuestRewardFrame')
rewardsFrame.title, rewardsFrame.content = T.FontString(rewardsFrame, 'Rewards'), T.Frame('Frame', rewardsFrame)
local function Row(parent)
    local row = T.Frame('Button', parent)
    row.icon, row.name = T.Texture(row, 'ARTWORK'), T.FontString(row, 'Item')
    return row
end
T.Flush()
Attune_ShowQuestDetail(); Attune_ShowQuestRewards()
assert(#T.timers == 0, 'showing the detail or rewards queued a timer')
local deco = P.Skin.DetailState().rowDeco
detail.rows = {Row(detail.rewardChild)}; rewardsFrame.rows = {Row(rewardsFrame.content)}
detail.rewardChild:SetHeight(48); rewardsFrame.content:SetHeight(48)
assert(deco[detail.rows[1]] and deco[rewardsFrame.rows[1]], 'rows from a later Attune fill were not styled')

-- Switched off marks the skin disabled.
EUIAdditionalSkinningDB.skins = {Attune = false}
assert(not ns.IsEnabled(T.Module('Attune')), 'Attune did not respect skins.Attune = false')
-- Attune's pixel-sized lines and glyphs use the engine's one pixel (ns.OnePixel, Blizzard's PixelUtil).
PixelUtil = {GetPixelToUIUnitFactor = function() return 0.5 end}
local probe = CreateFrame('Frame', nil, UIParent)
probe.GetEffectiveScale = function() return 0.8 end
assert(P.Skin.Pixel(probe) == 0.5 / 0.8 and P.Skin.PixelFactor() == 0.5, 'Attune pixel size not the engine one')
local glyph = P.Kit.Glyph(probe, 'close', 10, 'textDim'); glyph.GetEffectiveScale = probe.GetEffectiveScale
glyph:SetKind('close')
assert(glyph.renderedUnit == 0.5 / 0.8, 'Attune glyph not drawn on the engine pixel')
PixelUtil = nil
print('PASS: Attune 1:1 BeautifulSkins port (window, tree, graph, Next window, live accent, combat, off switch)')
