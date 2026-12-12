-- EllesmereUIBags: standalone outer borders driven by shared Element Borders configuration.
local T = dofile('tests/support.lua')
local applied, hidden = {}, {}
EllesmereUI = {
    ApplyBorderStyle = function(frame, texture, size)
        applied[frame] = {texture = texture, size = size}
        return true
    end,
    HideBorderStyle = function(frame)
        hidden[frame] = true
    end,
}

EUIAdditionalSkinningDB = {}
local ns = T.Load('Skins/EllesmereUIBags.lua')
local main = T.Frame('Frame', UIParent, 'EUI_MainBagFrame')
local reagent = T.Frame('Frame', UIParent, 'EUI_ReagentBagFrame')
local bank = T.Frame('Frame', UIParent, 'EUI_BankFrame')
bank.shown = false
local overview = T.Frame('Frame', UIParent, 'EUI_BagsWindowFrame')
overview.shown = false
-- The Keyring Icon is built in SyncHeaderIcons after login, and its window on the icon's first click.
local keyring
function main:SyncHeaderIcons()
    if self._keyringBtn then return end
    local button = T.Frame('Button', UIParent)
    button:SetScript('OnClick', function()
        keyring = keyring or T.Frame('Frame', UIParent, 'EUI_BagsKeyringFrame')
    end)
    self._keyringBtn = button
end

T.loaded.EllesmereUIBags = true
T.Fire('PLAYER_LOGIN')
T.Flush()

assert(#main.children == 1 and ns.OwnFrames[main.children[1]] and applied[main.children[1]], 'main bag border not applied')
assert(#reagent.children == 1 and applied[reagent.children[1]], 'reagent bag border not applied')
assert(#bank.children == 0, 'hidden bank frame received a border before showing')

-- Combat deferral attaches border once combat clears and bank frame shows.
T.combat = true
bank:Show()
assert(#bank.children == 0, 'bank border created in combat')
T.combat = false
T.Fire('PLAYER_REGEN_ENABLED')
assert(#bank.children == 1 and applied[bank.children[1]], 'deferred bank border not applied after combat')

-- The keyring window, made after login on the icon's first click, is bordered then and on later shows.
main:SyncHeaderIcons()
main._keyringBtn:GetScript('OnClick')(main._keyringBtn)
assert(keyring and #keyring.children == 1 and applied[keyring.children[1]], 'keyring made after login got no border')
keyring:Hide()
main._keyringBtn:GetScript('OnClick')(main._keyringBtn)
keyring:Show()
assert(#keyring.children == 1 and keyring.children[1]:IsShown(), 'keyring border host doubled or hidden on a later show')

-- A live border change reaches every watched window, not only those that already have a host:
-- the overview window opened while bag borders were Off gets one when they come back.
ns.SetSkinBorderMode('EllesmereUIBags', 'off', 'window'); ns.RefreshConfiguredBorders()
assert(not main.children[1]:IsShown(), 'Off did not hide the main bag border')
overview:Show()
assert(#overview.children == 0, 'overview bordered while Off')
ns.SetSkinBorderMode('EllesmereUIBags', 'default', 'window'); ns.RefreshConfiguredBorders()
assert(#overview.children == 1 and applied[overview.children[1]], 'border change skipped a window with no host')

-- Switching off bag borders hides hosts cleanly.
EUIAdditionalSkinningDB.euiBags = false
ns.RefreshConfiguredBorders()
assert(not main.children[1]:IsShown(), 'bag border host stayed shown when disabled')
print('ellesmereuibags_spec: ok')
