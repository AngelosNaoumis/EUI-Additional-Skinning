-- Shared configured borders remain independent from the Naowh Forever target addon and its toggle.
local T = dofile('tests/support.lua')
local applied, colours = {}, {}
EllesmereUI.ApplyBorderStyle = function(frame, ...)
    applied[frame] = (applied[frame] or 0) + 1
    frame.configuredStyle = {...}
    EllesmereUI._bdBorderData = EllesmereUI._bdBorderData or setmetatable({}, {__mode = 'k'})
    EllesmereUI._bdBorderData[frame] = EllesmereUI._bdBorderData[frame] or T.Frame('Frame', frame)
end
EllesmereUI.SetBorderStyleColor = function(frame, ...)
    colours[frame] = {...}
end

EUIAdditionalSkinningDB = {skins = {NaowhForever = false}}
local ns = T.Load()
local style = {size = 1, texture = 'solid', r = 0, g = 0, b = 0, a = 1}
ns.SetConfiguredBorderStyleProvider(function() return style end)
assert(not T.loaded.NaowhForever and not ns.IsSwitchedOn('NaowhForever'),
    'test precondition did not represent absent/disabled Naowh Forever')

local first, second = T.Frame('Frame'), T.Frame('Frame')
assert(ns.ApplyConfiguredBorder(first) and ns.ApplyConfiguredBorder(second),
    'shared borders depended on the Naowh Forever target being installed or enabled')
assert(EUIAdditionalSkinningDB.naowh == nil,
    'standalone shared borders created Naowh Forever SavedVariables')
assert(applied[first] == 1 and applied[second] == 1, 'shared border was not created once per owner')
assert(ns.OwnFrames[EllesmereUI._bdBorderData[first]],
    'the textured border child was exposed to the generic skin walker')
assert(ns.ApplyConfiguredBorder(first) and applied[first] == 1, 'shared border lifecycle was not idempotent')

local borderChild = EllesmereUI._bdBorderData[first]
style.size, style.texture, style.a = 3, 'changed-border', 0.6
assert(ns.ApplyConfiguredBorder(first) and applied[first] == 2
    and EllesmereUI._bdBorderData[first] == borderChild,
    'a configured style change did not update the existing border in place')
assert(ns.ApplyConfiguredBorder(first) and applied[first] == 2,
    'an unchanged configured style rebuilt the border')

assert(ns.SetConfiguredBorderColor(first, 1, 0.2, 0.1, 1)
    and colours[first][1] == 1 and colours[first][2] == 0.2,
    'independent highlight colour was not applied')
assert(not colours[second], 'one border tint leaked into another border owner')
assert(ns.SetConfiguredBorderColor(first) and colours[first][1] == 0 and colours[first][2] == 0,
    'configured normal border colour was not restored')

local seam = T.Frame('Frame')
assert(ns.ApplyConfiguredDividerV(seam))
local divider = seam.regions[1]
assert(divider:GetDrawLayer() == 'ARTWORK', 'divider texture did not use lower ARTWORK draw layer')
local borderHost = T.Frame('Frame')
borderHost:SetFrameLevel(2)
borderHost:SetFrameStrata('MEDIUM')
assert(ns.ApplyConfiguredBorder(borderHost))
local divHost = T.Frame('Frame', borderHost)
divHost:SetFrameStrata('HIGH')
ns.PlaceBelowBorder(divHost, borderHost, 4)
assert(divHost:GetFrameStrata() == 'MEDIUM' and divHost:GetFrameLevel() < borderHost:GetFrameLevel()
    and divHost:GetFrameLevel() < EllesmereUI._bdBorderData[borderHost]:GetFrameLevel(),
    'PlaceBelowBorder did not keep divider strictly below border strata and level')
assert(ns.ApplyConfiguredDividerH(divHost))
assert(ns.SetConfiguredBorderColor(divHost, 0.9, 0.2, 0.1, 1) and divHost.regions[1].color[1] == 0.9,
    'SetConfiguredBorderColor did not tint a divider host')
assert(ns.SetConfiguredBorderColor(divHost) and divHost.regions[1].color[1] == style.r,
    'SetConfiguredBorderColor did not restore divider color to configured style')
local hideCalls = {}
EllesmereUI.HideBorderStyle = function(frame) hideCalls[frame] = true end
style.r, style.g, style.b = 0.3, 0.6, 0.9
ns.RefreshConfiguredBorders()
assert(applied[first] == 3 and applied[second] == 2 and divider.color[1] == 0.3
    and divider.color[2] == 0.6, 'existing shared outlines or seams kept the old color')
assert(divHost.regions[1].color[1] == 0.3 and divHost.regions[1].color[2] == 0.6,
    'refreshing border color did not clear highlight or update horizontal divider color')
style.size = 0
ns.RefreshConfiguredBorders()
assert(hideCalls[first] and hideCalls[second] and not divider:IsVisible(), 'clearing a style left old decorations')
style.size = 2
ns.RefreshConfiguredBorders()
assert(applied[first] == 4 and #seam.regions == 1 and divider:IsVisible(), 'restoring a style lost its existing layers')

assert(ns.BorderMode() == 'blizzWin' and ns.HudBorderMode() == 'blizzWin'
    and ns.ResolvedBorderMode('DeadlyBossMods') == 'blizzWin'
    and ns.ResolvedBorderMode('NaowhForever') == 'blizzWin',
    'default border mode did not resolve to EllesmereUI Windows')
EUIAdditionalSkinningDB.borders = {mode = 'actionbars'}
assert(ns.BorderMode() == 'blizzWin' and ns.ResolvedBorderMode('OneForAll') == 'blizzWin',
    'legacy actionbars mode did not resolve to EllesmereUI Windows')
ns.SetSkinBorderMode(nil, 'manual')
assert(ns.BorderMode() == 'manual' and ns.HudBorderMode() == 'manual'
    and ns.ResolvedBorderMode('OneForAll') == 'manual',
    'global manual mode did not propagate to inheriting skins')
ns.SetSkinBorderMode('OneForAll', 'blizzWin')
assert(ns.SkinBorderSetting('OneForAll') == 'blizzWin' and ns.ResolvedBorderMode('OneForAll') == 'blizzWin'
    and ns.ResolvedBorderMode('BugSack') == 'manual',
    'per-skin override did not isolate from global default')
ns.ResetSkinBorderConfig('OneForAll')
assert(ns.SkinBorderSetting('OneForAll') == 'default' and ns.ResolvedBorderMode('OneForAll') == 'manual',
    'resetting per-skin border did not return to global default inheritance')
ns.SetSkinBorderMode(nil, 'blizzWin')

ns.Naowh = nil
local third = T.Frame('Frame')
assert(ns.ApplyConfiguredBorder(third) and applied[third] == 1,
    'shared border lifecycle required the public Naowh integration namespace')
print('PASS: configured border ownership, inheritance, colour and lifecycle are independent from Naowh Forever')
