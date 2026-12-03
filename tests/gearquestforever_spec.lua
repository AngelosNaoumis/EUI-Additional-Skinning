-- GearQuest Forever window (BeautifulSkins port): the side-tab rail sits 3px further right than GearQuest puts it and one strata under the window, after every GearQuest layout and when GearQuest drops the window to MEDIUM; the window gets EllesmereUI's window border instead of the 1px black edge, kept out of the walk; buttons are a flat fill with 1px black lines on their own edges (the Game Menu style uses the facade), and a button style change offers a reload; GearQuest's building/refreshing methods queue one pass (tooltip and scroll methods do not) and still run; a watch timer runs only while the window is shown; the chrome loses its metal frame, portrait and backgrounds and gets a flat panel; the title keeps its size in the EUI font; the X, template buttons, checkboxes, edit boxes and scroll bars go through the facade; parchment and fills become our greys and stay so; dark and gold text become light and accent and stay so; backdrops become flat with mapped colours; the portrait setting keeps the portrait; popups are walked when shown; nothing runs while the skin is off.
local T = dofile('tests/support.lua')
local ns = T.Load('Skins/GearQuestForever.lua')

local calls = {}
local function Method(name) return function() calls[name] = (calls[name] or 0) + 1 end end
UIParent = T.Frame('Frame', nil, 'UIParent')
local GQ = {Log = {Init = Method('Init'), RefreshSettings = Method('RefreshSettings'), ShowTooltip = Method('ShowTooltip'),
    UpdateScroll = Method('UpdateScroll'), Helper = Method('Helper')},
    Toast = {ShowNext = Method('ShowNext')}, Popup = {ShowForSlot = Method('ShowForSlot')}, PortraitGuide = {}}
_G.GearQuest = GQ
-- GearQuest's side-tab rail layout: on UIParent, at the window's strata, 8px over the window.
function GQ.Log:LayoutSideTabs(frame)
    calls.Layout = (calls.Layout or 0) + 1
    local rail = frame.sideTabRail
    rail:SetFrameStrata('DIALOG'); rail:ClearAllPoints(); rail:SetPoint('TOPLEFT', frame, 'TOPRIGHT', -8, -48)
end
function GQ.Log:ReleaseMouseForGameUI()
    self.frame:SetFrameStrata('MEDIUM'); self.frame.sideTabRail:SetFrameStrata('MEDIUM')
end

-- The window exists before the skin installs (GearQuest builds it at login).
local win = T.Frame('Frame', UIParent, 'GearQuestLogFrame'); win.shown = false; win.strata = 'DIALOG'
win.sideTabRail = T.Frame('Frame', UIParent)
GQ.Log.frame = win
GQ.Log:LayoutSideTabs(win)
win.NineSlice = T.Frame('Frame', win); win.Bg = T.Texture(win, 'BACKGROUND')
win.PortraitContainer = T.Frame('Frame', win)
win.TitleContainer = T.Frame('Frame', win); win.TitleContainer.TitleText = T.FontString(win.TitleContainer, 'GearQuest')
win.TitleContainer.TitleText.size = 14
win.CloseButton = T.Frame('Button', win)
local button = T.Frame('Button', win); button.Left = T.Texture(button); button.Middle = T.Texture(button)
button.Right = T.Texture(button); button.label = T.FontString(button, 'Track')
local check = T.Frame('CheckButton', win); check.checkedTexture = T.Texture(check)
check.Text = T.FontString(check, 'Only upgrades'); check.Text:SetTextColor(0.1, 0.1, 0.1)
local edit = T.Frame('EditBox', win); edit.Left = T.Texture(edit)
local bar = T.Frame('Slider', win); bar.ScrollUpButton = T.Frame('Button', bar)
local thumb = T.Texture(bar, 'OVERLAY'); local barArt = T.Texture(bar, 'BACKGROUND'); barArt.path = 'track'
function bar:GetThumbTexture() return thumb end
local detail = T.Frame('Frame', win)
detail.gqParchment = T.Texture(detail, 'BACKGROUND'); detail.gqFill = T.Texture(detail, 'BACKGROUND')
detail.gqEdgeTop = T.Texture(detail, 'BORDER')
local lore = T.FontString(detail, 'Lore'); lore:SetTextColor(0.2, 0.15, 0.1)
local heading = T.FontString(detail, 'Heading'); heading:SetTextColor(1, 0.82, 0)
local epic = T.FontString(detail, 'Epic'); epic:SetTextColor(0.64, 0.21, 0.93)
local menu = T.Frame('Frame', win); menu.backdropInfo = {bgFile = 'x', edgeFile = 'y'}
menu.backdropColor = {0, 0, 0, 0.9}
local edgeOnly = T.Frame('Frame', win); edgeOnly.backdropInfo = {edgeFile = 'y'}

-- EllesmereUI's window engine: AtlasBorder adds a border host child registered in FFD.
local ffd = {}
local function AtlasBorder(frame)
    local host = T.Frame('Frame', frame); host.border = true
    ffd[frame] = {atlasBorderFrame = host}; ffd[host] = {windowBorderBody = frame}
end
EllesmereUI._ModuleNS = {EllesmereUIBlizzardSkin = {WSkin = {FFD = ffd, RegisterWindowBorder = function() end,
    AtlasBorder = AtlasBorder}}}
local popups = {}
EllesmereUI.ShowConfirmPopup = function(_, popup) popups[#popups + 1] = popup end

local module = T.Install('GearQuestForever')
assert(module.active, 'skin did not install')

-- Side tabs: shifted and lowered at install and after every GearQuest layout.
local function RailX() local p = win.sideTabRail.points[#win.sideTabRail.points]; return p[4], p[5] end
assert(select(1, RailX()) == -5 and select(2, RailX()) == -48 and win.sideTabRail.strata == 'HIGH', 'rail not placed at install')
GQ.Log:LayoutSideTabs(win)
assert(calls.Layout == 2 and select(1, RailX()) == -5 and win.sideTabRail.strata == 'HIGH', 'rail not placed after a layout')
GQ.Log:ReleaseMouseForGameUI()
assert(win.sideTabRail.strata == 'LOW', 'rail not under a MEDIUM window')
win.strata = 'DIALOG'; GQ.Log:LayoutSideTabs(win); T.Flush()

-- Hooks: one queued pass from a building method, none from a tooltip or scroll method; all still run.
GQ.Log:RefreshSettings(); GQ.Log:ShowTooltip(); GQ.Log:UpdateScroll(); GQ.Log:Helper()
assert(calls.RefreshSettings == 1 and calls.ShowTooltip == 1 and calls.UpdateScroll == 1, 'a GearQuest method was replaced')
assert(#T.timers == 1, 'one coalesced pass expected, got ' .. #T.timers)
T.Flush()
assert(not button.skin.Button, 'a hidden window was walked')

-- Showing the window starts the watch timer and a pass; hiding stops it.
win:Show()
assert(#T.tickers >= 1, 'no watch timer')
local watch = T.tickers[#T.tickers]
assert(watch.every == 0.5 and not watch.cancelled, 'watch timer not every 0.5 s')
T.Flush()
win:Hide()
assert(watch.cancelled, 'watch timer still running with the window hidden')
win:Show(); T.Flush()

-- Chrome.
assert(win.NineSlice.alpha == 0 and win.Bg.alpha == 0, 'metal frame or background still shown')
assert(win.PortraitContainer.alpha == 0, 'portrait shown with Hide Portrait on')
local host = ns.NativeWindowBorder(win)
assert(host and host.border and ns.OwnFrames[host], 'no EUI window border, or not ours')
local flat, edges = nil, {}
for _, region in ipairs(win.regions) do
    if region.layer == 'BACKGROUND' and region.color and region.color[1] == 0.067 then flat = region end
    if region.layer == 'BORDER' then edges[#edges + 1] = region end
end
assert(flat and flat.color[4] == 0.95, 'no flat panel on the window')
assert(#edges == 4 and edges[1].shown == false and edges[4].shown == false, 'black window edge still shown under the border')
assert(win.TitleContainer.TitleText.font == 'eui' and win.TitleContainer.TitleText.size == 14, 'title not EUI font at its size')
assert(win.CloseButton.skin.CloseButton, 'X not an EUI close button')

-- Controls through the facade.
assert(not button.skin.Button and button.Left.alpha == 0 and button.Middle.alpha == 0, 'template art left or EUI button used')
local fill, lines = nil, 0
for _, region in ipairs(button.regions) do
    if region.layer == 'BACKGROUND' and region.color and region.color[1] == 0.11 then fill = region end
    if region.layer == 'BORDER' and region.color and region.color[1] == 0 and region.color[4] == 1 then lines = lines + 1 end
end
assert(fill and fill.all == button and lines == 4, 'button not a flat fill with four black lines')
assert(button.normalFont and button.normalFont.textColor[1] == 0.92, 'button label colours not set')
assert(button.highlightFont.textColor[1] == 1 and button.disabledFont.textColor[1] == 0.45, 'button state colours')
assert(check.skin.Checkbox, 'checkbox not EUI')
assert(check.Text.textColor[1] == 0.92, 'checkbox label still dark')
assert(edit.skin.EditBox, 'edit box not EUI')
assert(thumb.color and thumb.color[1] == T.accent[1] and barArt.alpha == 0, 'scroll bar not EUI')

-- Parchment, fills and edges stay ours after GearQuest repaints them.
assert(detail.gqParchment.color[1] == 0.035, 'parchment not a dark fill')
detail.gqParchment:SetTexture('Interface/GearQuest/Parchment')
assert(detail.gqParchment.color[1] == 0.035, 'parchment came back')
assert(detail.gqFill.color[1] == 0.035, 'fill not our grey')
detail.gqFill:SetColorTexture(1, 1, 1, 1)
assert(detail.gqFill.color[1] == T.accent[1] and detail.gqFill.color[4] == 0.25, 'a light fill is not a faint accent')
assert(detail.gqEdgeTop.color[1] == 0 and detail.gqEdgeTop.color[4] == 1, 'gold edge not a black line')

-- Text: dark to light, gold to accent tint, quality colours kept; GearQuest's later colours mapped too.
assert(lore.textColor[1] == 0.92, 'dark lore text not lifted')
local ar = T.accent[1] + (1 - T.accent[1]) * 0.15
assert(math.abs(heading.textColor[1] - ar) < 1e-6, 'gold heading not accent')
assert(epic.textColor[1] == 0.64, 'quality colour changed')
lore:SetTextColor(0, 0, 0)
assert(lore.textColor[1] == 0.92, 'a new dark colour was not lifted')

-- Backdrops: flat, mapped fill, black edge; an edge-only backdrop gets no visible fill.
assert(menu.backdrop and menu.backdrop.edgeSize == 1, 'menu backdrop not flat')
assert(menu.backdropColor[1] == 0.035 and menu.backdropColor[4] == 0.9, 'menu fill not mapped')
assert(menu.backdropBorder[1] == 0, 'menu edge not black')
menu:SetBackdropColor(1, 1, 1, 1)
assert(menu.backdropColor[1] == T.accent[1] and menu.backdropColor[4] == 0.25, 'new light fill not a faint accent')
assert(edgeOnly.backdropColor[4] == 0, 'edge-only backdrop got a fill')

-- Repeat passes create nothing new.
local regions = #win.regions
for _ = 1, 3 do GQ.Log:RefreshSettings(); T.Flush() end
assert(#win.regions == regions, 'textures recreated on repeat passes')

-- Popups: hooked when they exist (discovery retries 30 times every 2 s) and walked on show.
local discovery
for _, t in ipairs(T.tickers) do if t.every == 2 then discovery = t end end
assert(discovery and discovery.count == 30, 'no popup discovery')
local toast = T.Frame('Frame', UIParent, 'GearQuestObtainToast'); toast.shown = false
local toastText = T.FontString(toast, 'Hunt obtained'); toastText:SetTextColor(0.1, 0.1, 0.1)
discovery.fn()
toast:Show(); T.Flush()
assert(toastText.textColor[1] == 0.92, 'popup not walked on show')

-- A button style change offers a reload (the style is read once).
EUIAdditionalSkinningDB = EUIAdditionalSkinningDB or {}
ns.RefreshButtonStyle('GearQuestForever'); T.Flush()
assert(#popups == 0, 'reload offered without a change')
EUIAdditionalSkinningDB.buttonStyles = {GearQuestForever = 'gamemenu'}
ns.RefreshButtonStyle('GearQuestForever'); T.Flush()
assert(#popups == 1 and popups[1].reload, 'no reload offered for a new button style')
EUIAdditionalSkinningDB.buttonStyles = nil

-- The setting keeps the portrait (read at the first pass).
local T2 = dofile('tests/support.lua')
local ns2 = T2.Load('Skins/GearQuestForever.lua')
EUIAdditionalSkinningDB = {skinSettings = {GearQuestForever = {hidePortrait = false}}}
_G.GearQuest = {Log = {}}
UIParent = T2.Frame('Frame', nil, 'UIParent')
local win2 = T2.Frame('Frame', UIParent, 'GearQuestLogFrame'); win2.PortraitContainer = T2.Frame('Frame', win2)
T2.Install('GearQuestForever'); T2.Flush()
assert(win2.PortraitContainer.alpha ~= 0, 'portrait hidden with Hide Portrait off')
-- With the Game Menu button style, buttons go through the facade.
local T4 = dofile('tests/support.lua')
T4.Load('Skins/GearQuestForever.lua')
EUIAdditionalSkinningDB = {buttonStyles = {GearQuestForever = 'gamemenu'}}
_G.GearQuest = {Log = {}}
UIParent = T4.Frame('Frame', nil, 'UIParent')
local win4 = T4.Frame('Frame', UIParent, 'GearQuestLogFrame')
local menuButton = T4.Frame('Button', win4); menuButton.Left = T4.Texture(menuButton)
menuButton.Middle = T4.Texture(menuButton); menuButton.Right = T4.Texture(menuButton)
T4.Install('GearQuestForever'); T4.Flush()
assert(menuButton.skin.Button, 'Game Menu style did not use the facade button')
assert(ns2.skinSettings.GearQuestForever, 'settings not registered')

-- Switched off: no hooks, no timers.
local T3 = dofile('tests/support.lua')
T3.Load('Skins/GearQuestForever.lua')
EUIAdditionalSkinningDB = {skins = {GearQuestForever = false}}
local log = {Refresh = function() end}
local original = log.Refresh
_G.GearQuest = {Log = log}
T3.Entry('GearQuestForever')
T3.loaded.GearQuestForever = true
T3.Fire('ADDON_LOADED', 'GearQuestForever')
assert(log.Refresh == original and #T3.tickers == 0, 'switched off but hooked or timed')
EUIAdditionalSkinningDB = nil
print('gearquestforever_spec: ok')
