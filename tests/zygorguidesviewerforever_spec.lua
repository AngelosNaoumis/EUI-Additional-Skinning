-- Zygor Guides Viewer: its other windows (shells, shades, repaints, switch); idle without Zygor; style keys (clear backdrops, accent, blank logo, goal.tga bar, step backdrop copy), font, arrow colours (EUI or Zygor's), shell fill and opacity, HUD border (redrawn on style change), icons with accent hover and share sync, tab underline, refonts, goal rows (tones, flash, other states), progress crop, arrow text and sheet design, action overlays (crop, border, highlight) with the secure bar untouched, map and auction house buttons hidden on request, the quest tracker checkbox (EllesmereUI suppression or Blizzard's frame, with the viewer, held in combat), looks repaint, new style tables, warm passes.
local T = dofile('tests/support.lua')
local ns = T.Load('Skins/ZygorGuidesViewerForever.lua')
local ID = 'ZygorGuidesViewerForever'

-- Without Zygor nothing installs.
T.Install(ID)
assert(not T.Module(ID).active, 'installed without Zygor')

local borders = {}
ns.ApplyConfiguredBorder = function(frame, id, kind)
    assert(id == ID and kind == 'hud', 'wrong border kind')
    borders[frame] = (borders[frame] or 0) + 1
    return true
end

local function Button(parent)
    local b = T.Frame('Button', parent)
    b.normal, b.pushed, b.highlight = T.Texture(b), T.Texture(b), T.Texture(b)
    b.normal.crop, b.pushed.crop = {0, 0.25, 0, 0.25}, {0, 0.25, 0, 0.25}
    return b
end

-- Zygor, as its source lays it out (ZygorGuidesViewer.lua, Skins\Default\ViewerFrame.xml, Tabs.lua,
-- ActionBar.lua, Arrows\*.lua, MapCoords.lua, GoldUI\Auctiontools-View.lua).
local messages, applySkins = {}, 0
local stepArt = {bgFile = 'step-bg', edgeFile = 'step-edge'}
local style = {Transparent = {0, 0, 0, 0}, StepBackdrop = stepArt, TabsDecorWidth = 3}
local profile = {goalbackgrounds = true, goalbackprogress = true, opacitymain = 1,
    goalbackincomplete = {r = 1, g = 0, b = 0, a = 0.5}, goalbackcomplete = {r = 0, g = 1, b = 0, a = 0.6}}
ZGV = {SKINSDIR = 'Zygor\\Skins\\', CurrentSkinStyle = style, db = {profile = profile}, Font = 'zygor-font'}
function ZGV:AddMessageHandler(message, fn) messages[message] = messages[message] or {}; table.insert(messages[message], fn) end
local function Send(message) for _, fn in ipairs(messages[message] or {}) do fn(ZGV, message) end end
function ZGV:DoUpdateFrame() end
ZGV.gradient3 = function(_, r, g, b) return r, g, b end
ZGV.Sync = {IsInGroup = function() return true end, IsSlave = function() return true end}

local viewer = T.Frame('Frame', nil, 'ZygorGuidesViewerFrame'); viewer.level = 5
function viewer:ApplySkin() applySkins = applySkins + 1 end
local border = T.Frame('Frame', viewer); viewer.Border = border
border.Toolbar, border.TitleBar, border.TabContainer = T.Frame('Frame', border), T.Frame('Frame', border), T.Frame('Frame', border)
local prev, close, share = Button(border.Toolbar), Button(border.TitleBar), Button(border.Toolbar)
border.Toolbar.PrevButton, border.TitleBar.CloseButton, border.Toolbar.GuideShareButton = prev, close, share
border.MenuSettingsButton = Button(border)
local stepNum = T.FontString(border)
viewer.Controls = {StepNum = {Step = stepNum}}
ZGV.Frame = viewer

local tabButton, otherTab = T.Frame('Button', border), T.Frame('Button', border)
local tab = {Button = tabButton, Text = T.FontString(tabButton, 'Leveling'), Icon = T.Texture(tabButton), Close = Button(tabButton),
    isActive = true, guide = {}}
local tab2 = {Button = otherTab, Text = T.FontString(otherTab, 'Dailies'), isActive = false, guide = {}}
ZGV.Tabs = {Pool = {tab, tab2}}

local function Line(status)
    local line = T.Frame('Frame', viewer)
    line.back = T.Frame('Frame', line)
    line.status = status
    line.goal = {GetStatus = function() return line.status, 1, 4 end}
    function line:SetFadeAnimRGBA(...) self.fade = {...} end
    line.anim_fade = T.Frame('AnimationGroup', line)
    function line.anim_fade:IsPlaying() return self.playing end
    return line
end
local todo, done, odd = Line('incomplete'), Line('complete'), Line('impossible')
local stepFrame = {lines = {todo, done, odd}}
viewer.stepFramePools = {{EnumerateActive = function() return pairs({[stepFrame] = true}) end}}

ZGV.ProgressBar = {Text = T.FontString(border), Texture = T.Texture(border)}
ZGV.ProgressBar.Texture.crop = {0, 0.25, 0, 1}

local arrowFrame = T.Frame('Frame')
arrowFrame.title, arrowFrame.desc = T.FontString(arrowFrame), T.FontString(arrowFrame)
arrowFrame.arrow = T.Frame('Frame', arrowFrame); arrowFrame.arrow.width = 40
arrowFrame.arrow.arr = T.Texture(arrowFrame.arrow); arrowFrame.arrow.arr.vertex = {0.2, 0.4, 0.6, 1}
function arrowFrame:SetupColors() self.setups = (self.setups or 0) + 1 end
function arrowFrame:ShowTraveling() end
local arrowOptions = {}
ZGV.Pointer = {ArrowSkins = {starlight = {options = arrowOptions, frame = arrowFrame}}}

local secureBar = T.Frame('Frame', nil, 'ZygorGuidesViewer_ActionBar'); secureBar.protected = true
secureBar.close = Button(secureBar)
local overlay = T.Frame('Button', secureBar)
overlay.icon, overlay.highlight = T.Texture(overlay), T.Texture(overlay)
local sheetOverlay = T.Frame('Button', secureBar)
sheetOverlay.icon = T.Texture(sheetOverlay); sheetOverlay.icon.crop = {0.5, 0.75, 0, 0.25}
local overlays = {[overlay] = true, [sheetOverlay] = true}
ZGV.ActionBar = {Frame = secureBar, ButtonOverlayPool = {EnumerateActive = function() return pairs(overlays) end}}
function ZGV.ActionBar:ReanchorButtons() end
ZGV.MapCoords = {}
function ZGV.MapCoords:SetupMapButtons() self.MapButtonFrame = T.Frame('Frame', nil, 'ZygorWorldMapMenu') end
ZGV.Gold = {Appraiser = {}}
function ZGV.Gold.Appraiser:MakeOptionsButton() self.AuctionButtonFrame = self.AuctionButtonFrame or T.Frame('Frame') end

-- Zygor's other windows, already built at login, and one popup.
local repaints = {}
local function Window(owner, key, field)
    local window = T.Frame('Frame'); window.backdropColor = {1, 1, 1, 1}
    owner[field or 'MainFrame'] = window
    function owner:ApplySkin() repaints[key] = (repaints[key] or 0) + 1 end
    return window
end
ZGV.GuideMenu, ZGV.ItemScore, ZGV.Goldguide = {}, {GearFinder = {}}, {}
ZGV.BugReport = {StepFeedback = {}, ShowReportDialog = function() end}
function ZGV:ShowDump() end
local menu = Window(ZGV.GuideMenu, 'menu')
menu.Header = T.Frame('Frame', menu); menu.Header.CloseButton = Button(menu.Header)
menu.FullColumnFeatured = {Dropdown = {frame = T.Frame('Frame', menu)}}
local gear = Window(ZGV.ItemScore.GearFinder, 'gear'); gear.close = Button(gear)
local popup = {ApplySkin = function() repaints.popup = (repaints.popup or 0) + 1 end}
ZGV.PopupHandler = {popups = {popup}}

T.Install(ID)
local accent = T.accent

-- The other windows: EllesmereUI's shell, our style keys, each repainted once, close buttons ours.
assert(menu.skin.Shell and menu.skin.Shell.noTopBar and gear.skin.Shell, 'guide menu or Gear Finder has no shell')
assert(rawget(style, 'GuideMenuBackdropColor') == style.Transparent and rawget(style, 'GearFinderBackdropColor') == style.Transparent,
    'a window background key not cleared')
local pr, pg, pb = ns.Palette.Shade(T.S, 'raised')
assert(style.GuideMenuMenuBackgroundColor[1] == pr and style.FloatMenuBackdropColor == style.GuideMenuMenuBackgroundColor
    and style.SearchEditBackdropColor[1] == ns.Palette.Shade(T.S, 'inset') and style.FloatMenuBackdrop.edgeSize == 1,
    'panes, fields or menus not in EllesmereUI shades')
assert(repaints.menu == 1 and repaints.gear == 1 and repaints.popup == 1, 'a built window or popup was not repainted once')
assert(menu.FullColumnFeatured.Dropdown.frame.backdropColor[1] == style.SearchEditBackdropColor[1], 'a colour Zygor writes in code stayed')
assert(menu.Header.CloseButton.normal.path:find('fontawesome-xmark', 1, true) and gear.close.normal.path:find('fontawesome-xmark', 1, true),
    'a window close button is not ours')
-- Built later: dressed right after Zygor's repaint, and the report windows when shown.
Window(ZGV.Goldguide, 'late')
ZGV.Goldguide.MainFrame.MenuFrame = {decor1 = T.Frame('Frame'), decor2 = T.Frame('Frame')}
T.Refresh(ID)
assert(ZGV.Goldguide.MainFrame.skin.Shell and ZGV.Goldguide.MainFrame.MenuFrame.decor2.backdropColor[1] == pr, 'the gold guide is not styled')
menu.FullColumnFeatured.Dropdown.frame:SetBackdropColor(1, 1, 1, 1)
ZGV.GuideMenu:ApplySkin()
assert(menu.FullColumnFeatured.Dropdown.frame.backdropColor[1] ~= 1, 'a repaint by Zygor undid our colour')
-- The viewer's redraws run the pass: a hidden window is left alone until it shows again.
local drop = menu.FullColumnFeatured.Dropdown.frame
menu:Hide(); drop:SetBackdropColor(1, 1, 1, 1); T.Refresh(ID)
assert(drop.backdropColor[1] == 1, 'a hidden window was dressed again')
menu:Show(); T.Flush()
assert(drop.backdropColor[1] ~= 1, 'a window shown again was not dressed')
local dump = T.Frame('Frame'); ZGV.BugReport.dumpFrameBasic = dump
local ok = Button(dump); ok:SetPoint('BOTTOM'); local corner = Button(dump); corner:SetPoint('TOPRIGHT', dump, 'TOPRIGHT', -5, -5)
ZGV:ShowDump()
assert(dump.skin.Shell and corner.normal.path and not ok.normal.path, 'the report window or its close button is not styled')

-- Zygor's style table, before its first draw.
for _, key in ipairs({'WindowBackdropColor', 'SystemBarBackdropColor', 'TabsContainerBackdropActive', 'ActionBarBackdropColor',
    'ActionBarBackdropBorderColor'}) do
    assert(rawget(style, key) == style.Transparent, key .. ' not cleared')
end
assert(style.Accent[1] == accent[1] and style.ButtonColor2 == style.Accent and style.ButtonHighlightColor2[1] > accent[1],
    'accent keys not set')
assert(style.TitleLogo == 'Zygor\\Skins\\blank' and style.TabsDecor == 'Zygor\\Skins\\blank', 'logo or tab art kept')
assert(style.ProgressBarTextureFile:find('Media\\Zygor\\goal', 1, true) and style.ProgressBarTextureFileOffset[2] == 1,
    'progress bar not on goal.tga')
assert(style.StepBackdrop ~= stepArt and style.StepBackdrop.bgFile == nil and style.StepBackdrop.edgeFile == 'step-edge'
    and stepArt.bgFile == 'step-bg', 'step backdrop art kept, or Zygor\'s own table changed')
assert(ZGV.Font == 'eui' and ZGV.FontBold == 'eui', 'Zygor font not ours')
assert(applySkins == 1, 'the viewer was not repainted once after the first patch')

-- Arrow colours: accent ahead, gold beside, red behind, through Zygor's own SetupColors.
local stops = arrowOptions.color_gradient
assert(stops and stops[3].r == accent[1] and stops[1].r == ns.Palette.TONES.bad[1] and stops[2].g == ns.Palette.TONES.gold[2]
    and arrowFrame.setups == 1, 'arrow colours not set')

-- Defaults: the Questward arrow, Zygor's map and auction house buttons hidden.
arrowFrame:ShowTraveling(0.1, 0)
local defaultDesign
for _, region in ipairs(arrowFrame.arrow.regions) do if region.path and region.path:find('questward', 1, true) then defaultDesign = region end end
assert(defaultDesign and arrowFrame.arrow.arr.alpha == 0, 'Questward is not the default arrow design')
ZGV.MapCoords:SetupMapButtons(); T.Flush()
ZGV.Gold.Appraiser:MakeOptionsButton(); T.Flush()
assert(not ZygorWorldMapMenu.shown and not ZGV.Gold.Appraiser.AuctionButtonFrame.shown, 'map or auction house button shown by default')

-- The tracker: our fill under the viewer, the HUD border around it.
local fill
for _, child in ipairs(border.children) do if child.regions[1] and child.regions[1].color then fill = child end end
assert(fill and fill.level == 4 and fill.regions[1].color[4] == 0.8 and ns.OwnFrames[fill], 'tracker fill missing or wrong')
local edge
for frame in pairs(borders) do if frame.parent == border then edge = frame end end
assert(edge and edge.all == border, 'tracker border missing')

-- Icons: ours, whole, no glow; accent on hover; the share button in its sync colour.
assert(prev.normal.path:find('fontawesome-left-long', 1, true) and prev.normal.crop[2] == 1 and prev.highlight.alpha == 0,
    'toolbar icon not ours')
assert(close.normal.path:find('fontawesome-xmark', 1, true) and border.MenuSettingsButton.normal.path:find('fluent-navigation', 1, true),
    'title bar icons not ours')
prev.scripts.OnEnter(prev)
assert(prev.normal.vertex[1] == accent[1], 'no accent on hover')
prev.scripts.OnLeave(prev)
assert(prev.normal.vertex[1] == ns.Palette.GREYS.icon[1], 'hover colour stayed')
assert(share.normal.vertex[2] == ns.Palette.TONES.good[2], 'share button lost its sync meaning')

-- Tabs: an accent line under the active one only; tab close in our xmark; our font.
local function Underline(button)
    for _, region in ipairs(button.regions) do if region.layer == 'OVERLAY' and region.height == 2 then return region end end
end
assert(Underline(tabButton) and Underline(tabButton).shown and Underline(tabButton).color[1] == accent[1], 'active tab not underlined')
assert(Underline(otherTab) == nil or not Underline(otherTab):IsShown(), 'inactive tab underlined')
assert(tab.Close.normal.path:find('fontawesome-xmark', 1, true) and tab.Text.font == 'eui', 'tab close or text not dressed')
assert(stepNum.font == 'eui' and ZGV.ProgressBar.Text.font == 'eui', 'step number or progress text not refonted')
assert(ZGV.ProgressBar.Texture.crop[2] == 1, 'progress fill still cropped')

-- Goal rows: our tones on goal.tga, Zygor's colour layer clear, other states left to Zygor.
local function RowFill(line)
    for _, region in ipairs(line.back.regions) do if region.path and region.path:find('goal', 1, true) then return region end end
end
local bad, good = ns.Palette.TONES.bad, ns.Palette.TONES.good
assert(RowFill(todo).vertex[1] == bad[1] and RowFill(todo).vertex[2] == bad[2] and RowFill(todo).vertex[4] == 0.5 and todo.fade[4] == 0, 'unfinished row')
assert(RowFill(done).vertex[2] == good[2] and RowFill(done).vertex[4] == 0.6, 'finished row')
assert(RowFill(odd) == nil and odd.fade == nil, 'another state was recoloured')
todo.anim_fade.playing = true
ZGV:DoUpdateFrame()
assert(not RowFill(todo).shown, 'row fill covers a flash')
todo.anim_fade.playing = false
todo.anim_fade.scripts.OnFinished(todo.anim_fade)
assert(RowFill(todo).shown, 'row fill not back after the flash')
todo.status = 'impossible'; ZGV:DoUpdateFrame()
assert(not RowFill(todo).shown, 'a reused row kept our fill')
todo.status = 'incomplete'
-- A redraw while the viewer is hidden (Zygor's own redraw returns at once): no rows, no pass.
viewer:Hide(); T.Flush()
todo.status = 'impossible'; ZGV:DoUpdateFrame()
assert(RowFill(todo).shown and #T.timers == 0, 'hidden viewer redraw dressed rows or queued a pass')
todo.status = 'incomplete'; viewer:Show(); T.Flush()

-- Arrow text in our font.
assert(arrowFrame.title.font == 'eui' and arrowFrame.desc.font == 'eui', 'arrow text not refonted')

-- Action buttons: icon cropped (sheet icons kept), border, accent highlight; the secure bar untouched.
assert(overlay.icon.crop[1] == 0.08 and sheetOverlay.icon.crop[1] == 0.5, 'action icon crop')
local actionBorder
for frame in pairs(borders) do if frame.parent == overlay then actionBorder = frame end end
assert(actionBorder and overlay.highlight.color[1] == accent[1] and overlay.highlight.color[4] == 0.25, 'action button not dressed')
assert(#secureBar.children == 3 and #secureBar.regions == 0, 'the secure action bar was changed')
assert(secureBar.close.normal.path:find('fontawesome-xmark', 1, true), 'action bar close not dressed')

-- Warm passes create nothing and repaint nothing.
local regions, children, painted = #border.regions, #border.children, applySkins
local drawn, painting = borders[edge], fill.regions[1].color
for _ = 1, 3 do T.Refresh(ID) end
assert(#border.regions == regions and #border.children == children and applySkins == painted and borders[edge] == drawn
    and fill.regions[1].color == painting, 'warm pass created, repainted or redrew')

-- Settings: opacity, Zygor's arrow colours.
EUIAdditionalSkinningDB.skinSettings = {[ID] = {background = 40, arrowColors = 'zygor'}}
T.Refresh(ID)
assert(fill.regions[1].color[4] == 0.4, 'background opacity not applied')
assert(arrowOptions.color_gradient == nil and arrowFrame.setups == 2, 'Zygor arrow colours not restored')

-- Map and auction house buttons: hidden on request, kept hidden, shown again when switched back.
EUIAdditionalSkinningDB.skinSettings[ID].hideMapButton = true
EUIAdditionalSkinningDB.skinSettings[ID].hideAuctionButton = true
ZGV.MapCoords:SetupMapButtons(); T.Flush()
ZGV.Gold.Appraiser:MakeOptionsButton(); T.Flush()
local mapButton, ahButton = ZygorWorldMapMenu, ZGV.Gold.Appraiser.AuctionButtonFrame
assert(not mapButton.shown and not ahButton.shown, 'map or auction house button not hidden')
mapButton:Show()
assert(not mapButton.shown, 'map button shown again')
EUIAdditionalSkinningDB.skinSettings[ID].hideMapButton = false
EUIAdditionalSkinningDB.skinSettings[ID].hideAuctionButton = false
T.Refresh(ID)
assert(mapButton.shown and ahButton.shown, 'buttons not given back')
mapButton:Hide(); mapButton:Show()
assert(mapButton.shown, 'map button still hidden after switching off')

-- Quest tracker: our checkbox left of the share button, off by default.
local questCheck
for _, child in ipairs(border.Toolbar.children) do if child.kind == 'CheckButton' then questCheck = child end end
local anchor = questCheck and questCheck.points[1]
assert(questCheck and ns.OwnFrames[questCheck] and questCheck.skin.Checkbox and anchor[1] == 'RIGHT' and anchor[2] == share
    and anchor[3] == 'LEFT' and anchor[4] < 0, 'quest tracker checkbox missing or not left of the share button')
assert(not questCheck:GetChecked(), 'quest tracker checkbox on by default')
local function Click(on) questCheck:SetChecked(on); questCheck.scripts.OnClick(questCheck); T.Flush() end
local function Visibility(shown) viewer.shown = shown; Send('ZGV_FRAME_VISIBILITY'); T.Flush() end

-- With EllesmereUI Quest Tracker: its suppression call, Blizzard's frame untouched.
local suppressed = {}
_EQT_SetSuppressed = function(key, on) suppressed[#suppressed + 1] = {key, on} end
local blizzard = T.Frame('Frame', nil, 'ObjectiveTrackerFrame')
Click(true)
assert(EUIAdditionalSkinningDB.skinSettings[ID].hideQuestTracker == true, 'checkbox not saved')
assert(#suppressed == 1 and suppressed[1][2] == true and blizzard.shown, 'EllesmereUI quest tracker not suppressed')
T.Refresh(ID)
assert(#suppressed == 1, 'suppression called again on a warm pass')
Visibility(false)
assert(#suppressed == 2 and suppressed[2][2] == false, 'quest tracker not given back when the viewer hid')
Visibility(true)
Click(false)
assert(EUIAdditionalSkinningDB.skinSettings[ID].hideQuestTracker == nil and suppressed[#suppressed][2] == false,
    'unticking did not give the quest tracker back')
_EQT_SetSuppressed = nil

-- Without it: Blizzard's frame, kept hidden, given back; held through combat.
EUIAdditionalSkinningDB.skinSettings[ID].hideQuestTracker = true
T.Refresh(ID)
assert(questCheck:GetChecked() and not blizzard.shown, 'Blizzard quest tracker not hidden from the setting')
blizzard:Show()
assert(not blizzard.shown, 'Blizzard quest tracker shown again')
Visibility(false)
assert(blizzard.shown, 'Blizzard quest tracker not given back when the viewer hid')
Visibility(true)
assert(not blizzard.shown, 'Blizzard quest tracker not hidden when the viewer showed')
T.combat = true
Click(false)
assert(not blizzard.shown, 'Blizzard quest tracker changed in combat')
T.combat = false; T.Fire('PLAYER_REGEN_ENABLED'); T.Flush()
assert(blizzard.shown, 'Blizzard quest tracker not given back after combat')
blizzard.protectedExplicit = true
Click(true)
assert(blizzard.shown, 'an explicitly protected quest tracker was hidden')
Click(false)
blizzard.protectedExplicit = nil

-- EllesmereUI's looks change: accent tables in place, one repaint, underline recoloured.
T.accent = {0.9, 0.1, 0.2}
painted = applySkins
T.Refresh(ID)
assert(style.Accent[1] == 0.9 and applySkins == painted + 1 and Underline(tabButton).color[1] == 0.9
    and overlay.highlight.color[1] == 0.9, 'looks change not applied')

-- A border style change draws every border again.
for _, fn in ipairs(ns.borderListeners) do fn(nil, nil, 'hud') end
T.Flush()
assert(borders[edge] == drawn + 1 and borders[actionBorder] == 2, 'border style change not drawn')

-- A new style table (Zygor's opacity toggle) is patched on SKIN_UPDATED, before Zygor repaints.
local glass = {Transparent = {0, 0, 0, 0}}
ZGV.CurrentSkinStyle = glass
Send('SKIN_UPDATED')
assert(glass.WindowBackdropColor == glass.Transparent and glass.Accent[1] == 0.9, 'new style table not patched')

-- A sheet design: our texture on the frame for the angle, tinted, Zygor's sprite clear.
EUIAdditionalSkinningDB.skinSettings[ID].arrowDesign = 'questward'
T.Refresh(ID)
arrowFrame:ShowTraveling(0.1, math.pi / 2)
local design
for _, region in ipairs(arrowFrame.arrow.regions) do if region.path and region.path:find('questward', 1, true) then design = region end end
-- 90 degrees on a 64-frame sheet is frame 16: column 0, row 2 of 8.
assert(design and design.crop[1] == 0 and design.crop[3] == 0.25 and design.vertex[3] == 0.6
    and arrowFrame.arrow.arr.alpha == 0 and design.width == 40, 'arrow design not drawn')

-- Other windows switched off: Zygor's keys and frames stay, the viewer is still ours.
T = dofile('tests/support.lua')
EUIAdditionalSkinningDB = {skinFeatures = {[ID] = {windows = false}}}
ns = T.Load('Skins/ZygorGuidesViewerForever.lua')
local plain = {Transparent = {0, 0, 0, 0}}
ZGV.CurrentSkinStyle, ZGV.Frame, ZGV.ActionBar, ZGV.Tabs, ZGV.Pointer = plain, nil, nil, nil, nil
local untouched = Window(ZGV.GuideMenu, 'off')
T.Install(ID)
assert(rawget(plain, 'WindowBackdropColor') == plain.Transparent, 'the viewer is off with the other windows')
assert(rawget(plain, 'GuideMenuBackdropColor') == nil and not untouched.skin.Shell, 'a switched-off window was styled')
print('PASS: Zygor Guides Viewer: idle without Zygor, style keys, font, arrow colours and design, shell and HUD border, icons, tabs, goal rows, progress, action overlays, hidden map/AH buttons, quest tracker checkbox, looks, new style tables, warm passes, other windows')
