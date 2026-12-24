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
T.SetBorderStyle(ns, function() return style end)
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
-- Without EllesmereUI's border call nothing is drawn (no fallback border of our own).
local apply = EllesmereUI.ApplyBorderStyle
EllesmereUI.ApplyBorderStyle = nil
local bare = T.Frame('Frame')
assert(ns.DrawConfiguredBorder(bare, style) == false and #bare.children == 0, 'a border was drawn without ApplyBorderStyle')
EllesmereUI.ApplyBorderStyle = apply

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
-- A change made in combat is drawn once, when combat ends.
local listened = 0
ns.OnBorderStyleChanged(function() listened = listened + 1 end)
local drawnBefore = applied[first]
style.r = 0.4
T.combat = true
ns.RefreshConfiguredBorders('NaowhForever', nil, 'hud'); ns.RefreshConfiguredBorders()
assert(applied[first] == drawnBefore and listened == 0, 'borders were redrawn in combat')
T.combat = false
T.Fire('PLAYER_REGEN_ENABLED')
assert(applied[first] == drawnBefore + 1 and listened == 1, 'a border change made in combat was lost')
T.Fire('PLAYER_REGEN_ENABLED')
assert(listened == 1, 'idle combat end refreshed borders again')
applied[first] = drawnBefore
style.size = 0
ns.RefreshConfiguredBorders()
assert(hideCalls[first] and hideCalls[second] and not divider:IsVisible(), 'clearing a style left old decorations')
style.size = 2
ns.RefreshConfiguredBorders()
assert(applied[first] == 4 and #seam.regions == 1 and divider:IsVisible(), 'restoring a style lost its existing layers')
-- Applying one border after its style was cleared removes EllesmereUI's border from it.
hideCalls[first] = nil
style.size = 0
assert(ns.ApplyConfiguredBorder(first) == false and hideCalls[first], 'applying a cleared style left the old border')
style.size = 2
assert(ns.ApplyConfiguredBorder(first) and applied[first] == 5, 'a border cleared on its own was not drawn again')

assert(ns.BorderMode() == 'blizzWin' and ns.HudBorderMode() == 'blizzWin'
    and ns.ResolvedBorderMode('DeadlyBossMods', 'hud') == 'blizzWin'
    and ns.ResolvedBorderMode('NaowhForever', 'window') == 'blizzWin'
    and ns.ResolvedBorderMode('NaowhForever', 'hud') == 'blizzWin',
    'default window and HUD border modes did not resolve to EllesmereUI Windows')
EUIAdditionalSkinningDB.borders = {mode = 'unknown'}
assert(ns.BorderMode() == 'blizzWin' and ns.ResolvedBorderMode('OneForAll', 'window') == 'blizzWin',
    'an unknown mode did not fall back to EllesmereUI Windows')

-- Global Default Window Border and Default HUD Border operate completely independently.
ns.SetSkinBorderMode(nil, 'manual', 'window')
assert(ns.BorderMode() == 'manual' and ns.HudBorderMode() == 'blizzWin',
    'changing Default Window Border spilled into Default HUD Border')
assert(ns.ResolvedBorderMode('OneForAll', 'window') == 'manual'
    and ns.ResolvedBorderMode('OneForAll', 'hud') == 'blizzWin'
    and ns.ResolvedBorderMode('DeadlyBossMods', 'hud') == 'blizzWin'
    and ns.ResolvedBorderMode('AnglersFieldGuide', 'window') == 'manual'
    and ns.ResolvedBorderMode('AnglersFieldGuide', 'hud') == 'blizzWin',
    'global Window Border changed HUD border resolution')

ns.SetSkinBorderMode('hud', 'manual', 'hud')
assert(ns.HudBorderMode() == 'manual' and ns.ResolvedBorderMode('DeadlyBossMods') == 'manual'
    and ns.ResolvedBorderMode('Attune', 'hud') == 'manual',
    'global Default HUD Border did not apply to HUD elements')

ns.SetSkinBorderMode(nil, 'blizzWin', 'window')
assert(ns.BorderMode() == 'blizzWin' and ns.HudBorderMode() == 'manual'
    and ns.ResolvedBorderMode('BugSack', 'window') == 'blizzWin'
    and ns.ResolvedBorderMode('Attune', 'window') == 'blizzWin'
    and ns.ResolvedBorderMode('Attune', 'hud') == 'manual',
    'resetting global Window Border altered global HUD Border')

-- Per-skin overrides work independently per domain and reset cleanly back to Default.
ns.SetSkinBorderMode('Attune', 'manual', 'window')
ns.SetSkinBorderMode('Attune', 'blizzWin', 'hud')
assert(ns.SkinBorderSetting('Attune', 'window') == 'manual'
    and ns.ResolvedBorderMode('Attune', 'window') == 'manual'
    and ns.SkinBorderSetting('Attune', 'hud') == 'blizzWin'
    and ns.ResolvedBorderMode('Attune', 'hud') == 'blizzWin'
    and ns.ResolvedBorderMode('BugSack', 'window') == 'blizzWin'
    and ns.ResolvedBorderMode('DeadlyBossMods', 'hud') == 'manual',
    'per-skin Window vs HUD override leaked across domains or skins')

ns.ResetSkinBorderConfig('Attune', 'hud')
assert(ns.SkinBorderSetting('Attune', 'hud') == 'default'
    and ns.ResolvedBorderMode('Attune', 'hud') == 'manual'
    and ns.SkinBorderSetting('Attune', 'window') == 'manual',
    'resetting HUD override did not restore HUD default or altered Window override')
ns.ResetSkinBorderConfig('Attune', 'window')
ns.ResetSkinBorderConfig('hud', 'hud')
assert(ns.HudBorderMode() == 'blizzWin' and ns.BorderMode() == 'blizzWin')

-- Off mode disables borders cleanly per domain or per skin without affecting other domains.
T.SetBorderStyle(ns, nil) -- back to the real settings: the fixed test style would override every mode
ns.SetSkinBorderMode(nil, 'off', 'window')
assert(ns.BorderMode() == 'off' and ns.ResolvedBorderMode('BugSack', 'window') == 'off'
    and not ns.HasConfiguredBorder('BugSack', 'window')
    and ns.ResolvedBorderMode('DeadlyBossMods', 'hud') == 'blizzWin'
    and ns.HasConfiguredBorder('DeadlyBossMods', 'hud'),
    'global Window Off mode suppressed HUD borders or drew a Window border')
ns.SetSkinBorderMode('hud', 'off', 'hud')
assert(ns.HudBorderMode() == 'off' and not ns.HasConfiguredBorder('DeadlyBossMods', 'hud'),
    'global HUD Off mode did not turn HUD borders off')
ns.SetSkinBorderMode('Attune', 'blizzWin', 'hud')
assert(ns.ResolvedBorderMode('Attune', 'hud') == 'blizzWin' and ns.HasConfiguredBorder('Attune', 'hud'),
    'per-skin override did not re-enable HUD border over global Off')
ns.ResetSkinBorderConfig('Attune', 'hud')
assert(ns.ResolvedBorderMode('Attune', 'hud') == 'off' and not ns.HasConfiguredBorder('Attune', 'hud'),
    'reset per-skin override kept its cached border instead of the global Off')
ns.ResetSkinBorderConfig('hud', 'hud')
ns.SetSkinBorderMode(nil, 'blizzWin', 'window')

-- Domain-scoped refresh only touches matching frames and notifies listeners with kind.
T.SetBorderStyle(ns, function(_, kind)
    return {size = kind == 'hud' and 2 or 1, texture = 'solid', r = 0, g = 0, b = 0, a = 1}
end)
local winFrame, hudFrame = T.Frame('Frame'), T.Frame('Frame')
assert(ns.ApplyConfiguredBorder(winFrame, 'Attune', 'window')
    and ns.ApplyConfiguredBorder(hudFrame, 'Attune', 'hud'))
local wCount, hCount = applied[winFrame], applied[hudFrame]
local events = {}
ns.OnBorderStyleChanged(function(id, onlyMode, kind) events[#events + 1] = {id = id, mode = onlyMode, kind = kind} end)
T.SetBorderStyle(ns, function(_, kind)
    return {size = kind == 'hud' and 4 or 3, texture = 'solid', r = 0.2, g = 0.3, b = 0.4, a = 1}
end)
ns.RefreshConfiguredBorders(nil, nil, 'hud')
assert(applied[winFrame] == wCount and applied[hudFrame] == hCount + 1,
    'HUD refresh rebuilt a Window border')
assert(#events == 1 and events[1].kind == 'hud', 'HUD refresh did not emit kind = hud')
ns.RefreshConfiguredBorders(nil, nil, 'window')
assert(applied[winFrame] == wCount + 1 and applied[hudFrame] == hCount + 1,
    'Window refresh rebuilt a HUD border')

ns.Naowh = nil
local third = T.Frame('Frame')
assert(ns.ApplyConfiguredBorder(third) and applied[third] == 1,
    'shared border lifecycle required the public Naowh integration namespace')
-- EllesmereUI Windows border in accent mode: EllesmereUI's accent, or the palette's default
-- accent when EllesmereUI has none.
EllesmereUIDB = {blizzWinBorderColorMode = 'accent'}
EllesmereUI.ELLESMERE_GREEN = {r = 0.2, g = 0.4, b = 0.6}
local accentStyle = ns.GetWindowBorderStyle()
assert(accentStyle.r == 0.2 and accentStyle.b == 0.6, 'accent border not in EllesmereUI accent')
EllesmereUI.ELLESMERE_GREEN = nil
local fallbackStyle = ns.GetWindowBorderStyle()
local d = ns.Palette.DEFAULT_ACCENT
assert(fallbackStyle.r == d[1] and fallbackStyle.g == d[2] and fallbackStyle.b == d[3],
    'accent border without an EllesmereUI accent did not use the palette default')
-- The window engine's button edge: only its alpha changes, compared before writing; a protected
-- edge or a missing engine is left alone without an error.
local button, edge = T.Frame('Button'), T.Frame('Frame')
edge:SetAlpha(1)
ns.SetNativeButtonBorderAlpha(button, 0) -- no engine yet
EllesmereUI._ModuleNS = {EllesmereUIBlizzardSkin = {WSkin = {ButtonBorder = function(b) return b == button and edge or nil end}}}
local writes, setAlpha = 0, edge.SetAlpha
edge.SetAlpha = function(self, a) writes = writes + 1; return setAlpha(self, a) end
ns.SetNativeButtonBorderAlpha(button, 0)
assert(edge:GetAlpha() == 0 and writes == 1, 'button edge alpha not set')
ns.SetNativeButtonBorderAlpha(button, 0)
assert(writes == 1, 'button edge alpha rewritten with the same value')
edge.IsProtected = function() return true end
ns.SetNativeButtonBorderAlpha(button, 1)
assert(edge:GetAlpha() == 0 and writes == 1, 'a protected button edge was changed')
EllesmereUI._ModuleNS = nil

print('PASS: configured border ownership, inheritance, colour and lifecycle are independent from Naowh Forever; accent window borders fall back to the palette')
