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

-- Switching off bag borders hides hosts cleanly.
EUIAdditionalSkinningDB.euiBags = false
ns.RefreshConfiguredBorders()
assert(not main.children[1]:IsShown(), 'bag border host stayed shown when disabled')
print('ellesmereuibags_spec: ok')
