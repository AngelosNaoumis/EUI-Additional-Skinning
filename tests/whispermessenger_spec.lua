-- Whisper Messenger chat button: idle without Whisper Messenger; in ChatFrame1's corner without EllesmereUI Chat; below EllesmereUI's last shown sidebar icon (its chain order, its shows/hides move ours) once the sidebar exists; the click calls Whisper Messenger's toggle; whispers while the window is closed count up on an accent badge, opening the window clears them; Whisper Messenger's own badge number counts too; nothing of Whisper Messenger or EllesmereUI is replaced.
local T = dofile('tests/support.lua')
local ns = T.Load('Skins/WhisperMessenger.lua')
GameTooltip = T.Frame('Frame', nil, 'GameTooltip')
function GameTooltip:SetOwner() end
function GameTooltip:SetText(text) self.text = text end
function GameTooltip:AddLine() end

UIParent = T.Frame('Frame', nil, 'UIParent')
local chat = T.Frame('Frame', UIParent, 'ChatFrame1')
local window = T.Frame('Frame', UIParent, 'WhisperMessengerWindow'); window:Hide()
local toggles = 0
function WhisperMessenger_Toggle()
    toggles = toggles + 1
    if window:IsShown() then window:Hide() else window:Show() end
end
-- Whisper Messenger's own floating icon with its unread badge.
local own = T.Frame('Button', UIParent, 'WhisperMessengerToggleIcon')
local ownBadge = T.Frame('Frame', own); ownBadge.width = 16
local ownCount = T.FontString(ownBadge, '')
-- Its whisper pop-up: a card child of the icon with sender and message lines and a dismiss button,
-- anchored to the icon (its "right" position).
local card = T.Frame('Frame', own); card.width = 240
T.FontString(card, 'Sender'); T.FontString(card, 'Message')
T.Frame('Button', card)
card:SetPoint('LEFT', own, 'RIGHT', 8, 0)

T.Install('WhisperMessenger'); T.Flush()
local ours = chat.children[#chat.children]
assert(ours and ours:GetParent() == chat, 'no button in the chat corner without EllesmereUI Chat')
local point, relative = ours:GetPoint(1)
assert(point == 'TOPRIGHT' and relative == chat and ours.width == 18, 'corner button misplaced')
-- The glyph art sits off-centre in Whisper Messenger's file: the crop is centred on it.
local glyph = ours.regions[2]
local left, top, _, bottom, right = glyph:GetTexCoord()
assert(math.abs((left + right) / 2 - 159.5 / 256) < 1e-6 and math.abs((top + bottom) / 2 - 162.5 / 256) < 1e-6
    and math.abs((right - left) - (bottom - top)) < 1e-6 and right - left < 0.75, 'the glyph is not cropped around its art')

-- Click: Whisper Messenger's own toggle.
ours.scripts.OnClick(ours)
assert(toggles == 1 and window:IsShown(), 'click did not call WhisperMessenger_Toggle')
window:Hide()

-- Whispers while the window is closed count on the badge; opening the window clears them.
T.Fire('CHAT_MSG_WHISPER'); T.Fire('CHAT_MSG_BN_WHISPER')
local badge = ours.children[1]
local badgeText = badge.regions[2]
assert(badge:IsShown() and badgeText:GetText() == '2', 'unread whispers not counted')
assert(badge.regions[1].color[1] == T.accent[1], 'badge not in the accent')
local tr, tg, tb = ns.Palette.TextOn(T.accent[1], T.accent[2], T.accent[3])
assert(badgeText.textColor[1] == tr and badgeText.textColor[3] == tb, 'badge text not readable on the accent')
window:Show()
assert(not badge:IsShown(), 'opening the window did not clear the count')
T.Fire('CHAT_MSG_WHISPER')
assert(not badge:IsShown(), 'whisper counted while the window is open')
window:Hide()

-- Whisper Messenger's own badge number counts too.
ownCount:SetText('5')
assert(badge:IsShown() and badgeText:GetText() == '5', 'Whisper Messenger badge not followed')
ownCount:SetText('')
assert(not badge:IsShown(), 'cleared Whisper Messenger badge kept ours')

-- Shift-click: Whisper Messenger's own mark-all-read (Shift+Left-click on its icon), not the toggle.
local marked = 0
own:SetScript('OnClick', function(_, mouseButton)
    if mouseButton == 'LeftButton' and IsShiftKeyDown() then marked = marked + 1; ownCount:SetText('') end
end)
T.Fire('CHAT_MSG_WHISPER'); ownCount:SetText('3')
assert(badgeText:GetText() == '3', 'unread whispers not counted before the shift-click')
T.shift = true
ours.scripts.OnClick(ours, 'LeftButton')
T.shift = false
assert(marked == 1 and toggles == 1 and not window:IsShown(), 'shift-click did not mark all read through Whisper Messenger')
assert(not badge:IsShown(), 'shift-click left the badge shown')

-- EllesmereUI Chat builds its sidebar at login: our button moves below its last shown icon.
local sidebar = T.Frame('Frame', UIParent)
local data = {sidebar = sidebar, _iconChainOrder = {'showCopy', 'showSettings'}}
data.copyBtn = T.Frame('Button', sidebar); data.copyBtn:SetPoint('TOP', sidebar, 'TOP', 0, -12)
data.settingsBtn = T.Frame('Button', sidebar); data.settingsBtn:SetPoint('TOP', data.copyBtn, 'BOTTOM', 0, -12)
data.friendsBtn = T.Frame('Button', sidebar)
EllesmereUI._chatCFD = function(cf) if cf == chat then return data end end
_ECHAT_DB = {profile = {chat = {sidebarIconScale = 1, sidebarIconSpacing = 12}}}
T.Fire('PLAYER_ENTERING_WORLD'); T.Flush()
point, relative = ours:GetPoint(1)
assert(ours:GetParent() == sidebar and relative == data.settingsBtn and select(5, ours:GetPoint(1)) == -12,
    'not below the last sidebar icon in chain order')
assert(ours.width == 22, 'not the sidebar icon size')
data.settingsBtn:Hide(); T.Flush()
assert(select(2, ours:GetPoint(1)) == data.copyBtn, 'hiding an EllesmereUI icon did not move ours up')
data.copyBtn:Hide(); T.Flush()
assert(not ours:IsShown(), 'shown although EllesmereUI hid its icons')
ours:Show()

-- Sidebar position: 'first' takes the first slot and shifts EllesmereUI's chain down one step.
data.copyBtn:Show(); data.settingsBtn:Show(); T.Flush()
ns.SetSkinSetting('WhisperMessenger', 'buttonPosition', 'first', 'last'); T.Refresh('WhisperMessenger')
point, relative = ours:GetPoint(1)
assert(point == 'TOP' and relative == sidebar and select(5, ours:GetPoint(1)) == -12,
    'buttonPosition=first did not take the top sidebar slot')
local cp, crel, crp, _, cy = data.copyBtn:GetPoint(1)
assert(cp == 'TOP' and crel == ours and crp == 'BOTTOM' and cy == -12,
    'buttonPosition=first did not shift the first EllesmereUI icon below ours')
data.copyBtn:Hide(); T.Flush()
assert(select(2, data.copyBtn:GetPoint(1)) == sidebar, 'hiding shifted first icon did not restore its slot')
assert(select(2, data.settingsBtn:GetPoint(1)) == ours, 'hiding first icon did not shift new first icon below ours')
data.copyBtn:Show(); ns.SetSkinSetting('WhisperMessenger', 'buttonPosition', 'last', 'last'); T.Refresh('WhisperMessenger')
assert(select(2, data.copyBtn:GetPoint(1)) == sidebar, 'switching back to last did not restore top icon')
assert(select(2, ours:GetPoint(1)) == data.settingsBtn, 'switching back to last did not restore bottom placement')

-- Hide original button: enabled by default, blocks re-show, and restores when turned off.
assert(not own:IsShown(), 'original button not hidden by default')
own:Show()
assert(not own:IsShown(), 'WhisperMessengerToggleIcon stayed visible when shown under default hideOriginal')
ns.SetSkinSetting('WhisperMessenger', 'hideOriginal', false, true); T.Refresh('WhisperMessenger')
assert(own:IsShown(), 'disabling hideOriginal did not restore WhisperMessengerToggleIcon')
ns.SetSkinSetting('WhisperMessenger', 'hideOriginal', true, true); T.Refresh('WhisperMessenger')
assert(not own:IsShown(), 're-enabling hideOriginal did not hide WhisperMessengerToggleIcon')

-- Whisper Messenger's pop-up moves onto our button while the original is hidden. Beside the sidebar
-- its gap is measured from the sidebar's edge and its top lines up with the button's top; each new
-- anchor it gets follows; turning Hide Original Button off returns it with its own anchor.
sidebar.right, ours.right = 100, 80
ns.SetSkinSetting('WhisperMessenger', 'hideOriginal', true, true); T.Refresh('WhisperMessenger')
local cp, crel, crp, cx, cy = card:GetPoint(1)
assert(card:GetParent() == ours and crel == ours and cp == 'TOPLEFT' and crp == 'TOPRIGHT' and cx == 28 and cy == 0,
    'the whisper pop-up was not moved beside the sidebar: ' .. tostring(cp) .. ' ' .. tostring(crp) .. ' ' .. tostring(cx))
card:ClearAllPoints(); card:SetPoint('RIGHT', own, 'LEFT', -8, 0) -- Whisper Messenger places it again (position: left)
cp, crel, crp, cx = card:GetPoint(1)
assert(crel == ours and cp == 'TOPRIGHT' and crp == 'TOPLEFT' and cx == -8, 'a new pop-up anchor was not placed on our button')
card:ClearAllPoints(); card:SetPoint('BOTTOM', own, 'TOP', 0, 8) -- position: top keeps its anchor
cp, crel, crp, cx, cy = card:GetPoint(1)
assert(crel == ours and cp == 'BOTTOM' and crp == 'TOP' and cx == 0 and cy == 8, 'a top pop-up anchor was changed')
ns.SetSkinSetting('WhisperMessenger', 'hideOriginal', false, true); T.Refresh('WhisperMessenger')
cp, crel = card:GetPoint(1)
assert(card:GetParent() == own and crel == own and cp == 'BOTTOM', 'the pop-up did not return to the original button')
card:ClearAllPoints(); card:SetPoint('LEFT', own, 'RIGHT', 8, 0)
assert(select(2, card:GetPoint(1)) == own, 'the pop-up followed our button with the original shown')
ns.SetSkinSetting('WhisperMessenger', 'hideOriginal', true, true); T.Refresh('WhisperMessenger')
assert(card:GetParent() == ours and select(2, card:GetPoint(1)) == ours, 'the pop-up did not move back onto our button')
-- Its "Detached" position anchors elsewhere: left alone.
local spot = T.Frame('Frame', UIParent)
card:ClearAllPoints(); card:SetPoint('TOP', spot, 'TOP', 0, 0)
assert(select(2, card:GetPoint(1)) == spot, 'a detached pop-up anchor was changed')
card:ClearAllPoints(); card:SetPoint('LEFT', own, 'RIGHT', 8, 0)

-- A protected original button shown in combat is only faded; it is hidden once combat ends.
own.protected = true
T.combat = true
own:Show()
assert(own:IsShown() and own:GetAlpha() == 0, 'protected original button hidden in combat or left visible')
T.combat = false
T.Fire('PLAYER_REGEN_ENABLED'); T.Flush()
assert(not own:IsShown(), 'protected original button not hidden after combat')
own.protected = nil

print('PASS: Whisper Messenger chat button: corner fallback, sidebar chain placement, first/last position, hide original toggle (after combat when protected), unread badge, read on open, shift-click marks all read, whisper pop-up on our button')
