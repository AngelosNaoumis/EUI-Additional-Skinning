-- GearQuest Forever window (BeautifulSkins port): the side-tab rail sits 3px further right than GearQuest puts it and one strata under the window, after every GearQuest layout and when GearQuest drops the window to MEDIUM; the window gets EllesmereUI's window border instead of the 1px black edge, kept out of the walk; buttons are a flat fill with 1px black lines on their own edges (the Game Menu style uses the facade), and a button style change offers a reload; GearQuest's building/refreshing methods queue one pass (tooltip and scroll methods do not) and still run; a watch timer runs only while the window is shown; the chrome loses its metal frame, portrait and backgrounds and gets a flat panel; the title keeps its size in the EUI font; the X, template buttons, checkboxes, edit boxes and scroll bars go through the facade; parchment and fills become our greys and stay so; dark and gold text become light and accent and stay so; backdrops become flat with mapped colours; the portrait setting keeps the portrait; popups are walked when shown; nothing runs while the skin is off.
local T = dofile('tests/support.lua')
local ns = T.Load('Skins/GearQuestForever.lua')
-- These checks start on the EllesmereUI windows button style (the default is Game Menu); Game Menu is checked below.
EUIAdditionalSkinningDB = {buttonStyle = 'window'}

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

-- EllesmereUI's window engine: AtlasBorder / S.Shell adds a border host child registered in FFD.
local ffd = {}
local baseShell = T.S.Shell
local function AttachBorder(frame)
    if not ffd[frame] then
        local host = T.Frame('Frame', frame); host.border = true
        ffd[frame] = {atlasBorderFrame = host}; ffd[host] = {windowBorderBody = frame}
    end
end
T.S.Shell = function(frame, opts)
    baseShell(frame, opts)
    AttachBorder(frame)
end
EllesmereUI._ModuleNS = {EllesmereUIBlizzardSkin = {WSkin = {FFD = ffd, AtlasBorder = AttachBorder, RegisterWindowBorder = function() end}}}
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

-- Showing the window queues a pass without starting a polling ticker.
win:Show()
assert(#T.tickers == 0, 'unexpected polling ticker started')
T.Flush()

-- Chrome.
assert(win.NineSlice.alpha == 0 and win.Bg.alpha == 0, 'metal frame or background still shown')
assert(win.PortraitContainer.alpha == 0, 'portrait shown with Hide Portrait on')
local host = ns.NativeWindowBorder(win)
assert(host and host.border and ns.OwnFrames[host], 'no EUI window border, or not ours')
local flat, edges = nil, {}
for _, region in ipairs(win.regions) do
    if region.layer == 'BACKGROUND' and region.color and math.abs(region.color[1] - 0.07) < 0.001 then flat = region end
    if region.layer == 'BORDER' then edges[#edges + 1] = region end
end
assert(flat and math.abs(flat.color[4] - 0.97) < 0.001, 'no flat panel matching S.GetPanelColor')
assert(#edges == 4 and edges[1].shown == false and edges[4].shown == false, 'black window edge still shown under the border')
assert(win.TitleContainer.TitleText.font == 'eui' and win.TitleContainer.TitleText.size == 14, 'title not EUI font at its size')
assert(win.CloseButton.skin.CloseButton, 'X not an EUI close button')

-- Controls through the facade.
assert(not button.skin.Button and button.Left.alpha == 0 and button.Middle.alpha == 0, 'template art left or EUI button used')
local fill, lines = nil, 0
for _, region in ipairs(button.regions) do
    if region.layer == 'BACKGROUND' and region.color and math.abs(region.color[1] - (0.07 + ns.Palette.SHADES.control.lift)) < 0.001 then fill = region end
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
assert(math.abs(detail.gqParchment.color[1] - 0.07 * ns.Palette.SHADES.inset.scale) < 0.001, 'parchment not a dark fill')
detail.gqParchment:SetTexture('Interface/GearQuest/Parchment')
assert(math.abs(detail.gqParchment.color[1] - 0.07 * ns.Palette.SHADES.inset.scale) < 0.001, 'parchment came back')
assert(math.abs(detail.gqFill.color[1] - 0.07 * ns.Palette.SHADES.inset.scale) < 0.001, 'fill not our grey')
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
assert(math.abs(menu.backdropColor[1] - 0.07 * ns.Palette.SHADES.inset.scale) < 0.001 and menu.backdropColor[4] == 0.9, 'menu fill not mapped')
assert(menu.backdropBorder[1] == 0, 'menu edge not black')
menu:SetBackdropColor(1, 1, 1, 1)
assert(menu.backdropColor[1] == T.accent[1] and menu.backdropColor[4] == 0.25, 'new light fill not a faint accent')
assert(edgeOnly.backdropColor[4] == 0, 'edge-only backdrop got a fill')

-- Hooked GearQuest methods queue one pass for the next frame, not after a fixed delay.
local delays, after = {}, C_Timer.After
C_Timer.After = function(delay, fn) delays[#delays + 1] = delay; return after(delay, fn) end
GQ.Log:RefreshSettings(); GQ.Log:ShowTooltip(); GQ.Log:RefreshSettings()
C_Timer.After = after
assert(#delays == 1 and delays[1] == 0, 'GearQuest pass not queued once for the next frame: ' .. #delays .. ' / ' .. tostring(delays[1]))
T.Flush()

-- Repeat passes create nothing new.
local regions = #win.regions
for _ = 1, 3 do GQ.Log:RefreshSettings(); T.Flush() end
assert(#win.regions == regions, 'textures recreated on repeat passes')

-- A pass queued just before skinning is switched off does not block later ones.
GQ.Log:RefreshSettings()
EUIAdditionalSkinningDB.disabled = true
T.Flush()
EUIAdditionalSkinningDB.disabled = nil
local lateEdit = T.Frame('EditBox', win); lateEdit.Left = T.Texture(lateEdit)
GQ.Log:RefreshSettings(); T.Flush()
assert(lateEdit.skin.EditBox, 'no GearQuest pass after skinning was switched off and on')

-- Popups: hooked event-driven on pass and walked on show (zero tickers).
local toast = T.Frame('Frame', UIParent, 'GearQuestObtainToast'); toast.shown = false
local toastText = T.FontString(toast, 'Hunt obtained'); toastText:SetTextColor(0.1, 0.1, 0.1)
GQ.Log:RefreshSettings(); T.Flush()
toast:Show(); T.Flush()
assert(toastText.textColor[1] == 0.92, 'popup not walked on show')
-- 1.4.8's menus are built on first use: found on the next pass, walked when shown.
local languageMenu = T.Frame('Frame', UIParent, 'GearQuestLanguageMenu'); languageMenu.shown = false
local languageText = T.FontString(languageMenu, 'English'); languageText:SetTextColor(0.1, 0.1, 0.1)
GQ.Log:RefreshSettings(); T.Flush()
languageMenu:Show(); T.Flush()
assert(languageText.textColor[1] == 0.92, 'GearQuest language menu not walked on show')

-- Button style updates live without requiring a reload popup.
EUIAdditionalSkinningDB = EUIAdditionalSkinningDB or {}
EUIAdditionalSkinningDB.buttonStyles = {GearQuestForever = 'gamemenu'}
ns.RefreshButtonStyle('GearQuestForever'); T.Flush()
assert(#popups == 0 and button.skin.Button, 'gamemenu style required reload or failed to apply S.Button live')
EUIAdditionalSkinningDB.buttonStyles = {GearQuestForever = 'window'}
ns.RefreshButtonStyle('GearQuestForever'); T.Flush()
EUIAdditionalSkinningDB.buttonStyles = nil

-- The window border switches live between Manual, Off and EllesmereUI Windows, on one host of ours.
do
    local nativeHost, seen = ffd[win].atlasBorderFrame, {}
    for _, child in ipairs(win.children) do seen[child] = true end
    local function OurHosts()
        local hosts = {}
        for _, child in ipairs(win.children) do if not seen[child] then hosts[#hosts + 1] = child end end
        return hosts
    end
    local function Mode(mode)
        ns.SetSkinBorderMode('GearQuestForever', mode, 'window')
        ns.RefreshConfiguredBorders('GearQuestForever', nil, 'window')
    end
    Mode('manual')
    local host = OurHosts()[1]
    assert(host and host:IsShown() and not nativeHost:IsShown(), 'window has no manual border')
    Mode('off')
    assert(not host:IsShown() and not nativeHost:IsShown(), 'window border shown while Off')
    Mode('blizzWin')
    assert(nativeHost:IsShown() and not host:IsShown(), 'EllesmereUI window border not back')
    Mode('manual')
    assert(host:IsShown() and #OurHosts() == 1, 'a border change made another window border frame')
    Mode('default')
    for key in pairs(win) do
        assert(type(key) ~= 'string' or not key:find('^gq'), 'our state stored on the GearQuest window: ' .. tostring(key))
    end
end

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
