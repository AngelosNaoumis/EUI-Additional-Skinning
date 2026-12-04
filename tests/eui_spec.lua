-- Engine/EUI.lua, the one gateway to EllesmereUI: public calls, read-only settings, guarded
-- internals (nil or false when missing, never an error), and the /eas report of an untested
-- EllesmereUI version or missing internals.
local T = dofile('tests/support.lua')
local ns = T.Load()
local EUI = ns.EUI
local function said(fragment)
    for _, line in ipairs(T.chat) do if line:find(fragment, 1, true) then return true end end
end

-- Public calls: results when present, nil when missing or failing.
EllesmereUI.Double = function(x) return x * 2 end
EllesmereUI.Broken = function() error('boom') end
assert(EUI.Host() == EllesmereUI and EUI.Call('Double', 4) == 8, 'public call')
assert(EUI.Call('Broken') == nil and EUI.Call('Missing') == nil, 'a missing or failing call leaked')
EllesmereUIDB = {reskinPopupsMenus = false}
assert(EUI.Setting('reskinPopupsMenus') == false and EUI.Setting('other') == nil, 'setting read')
EllesmereUIDB = nil
assert(EUI.Setting('reskinPopupsMenus') == nil, 'settings without EllesmereUIDB')
assert(EUI.Icon('eui-close') == 'Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-close.png', 'icon path')

-- Without the window engine every internal answers "no" quietly.
local frame = T.Frame('Frame')
assert(not EUI.HasWindowBorders() and EUI.FrameData(frame) == nil and EUI.KnownFrameData(frame) == nil, 'engine guard')
assert(EUI.AtlasBorder(frame) == false and EUI.ButtonBorderColor(frame, 1, 1, 1, 1) == false, 'engine calls guard')
assert(EUI.WatchWindowBorders(function() end) == false and EUI.ButtonEdge(frame) == nil, 'watch guard')
assert(not EUI.HasGameMenuBorder() and EUI.ApplyGameMenuBorder(frame) == false and not EUI.PopupMenusSkinned(), 'menu guard')
assert(EUI.ChatFrameData(frame) == nil and EUI.ChatSettings() == nil, 'chat guard')
assert(EUI.PixelScale() == 1 and EUI.SetPixelBorderShown(frame, false) == false, 'pixel guard')

-- With the engine: data, known-only data, a failing engine call reported as false.
local data, drawn = {bg = 1}, {}
EllesmereUI._ModuleNS = {EllesmereUIBlizzardSkin = {WSkin = {
    FFD = {[frame] = data}, RegisterWindowBorder = function() end,
    AtlasBorder = function(f) drawn[f] = true end,
    ButtonBorderColor = function() error('no edge') end,
    RefreshBorders = function() end,
}}}
assert(EUI.HasWindowBorders() and EUI.FrameData(frame) == data and EUI.KnownFrameData(T.Frame('Frame')) == nil, 'frame data')
assert(EUI.AtlasBorder(frame) == true and drawn[frame], 'atlas border')
assert(EUI.ButtonBorderColor(frame, 1, 1, 1, 1) == false, 'a failing engine call was reported as done')
local refreshed = 0
assert(EUI.WatchWindowBorders(function() refreshed = refreshed + 1 end), 'not watching')
EllesmereUI._ModuleNS.EllesmereUIBlizzardSkin.WSkin.RefreshBorders()
assert(refreshed == 1, 'window border change not reported')

-- /eas names an untested EllesmereUI and any missing internal; a tested one with all of them is quiet.
local version = '10.0.7'
C_AddOns.GetAddOnMetadata = function(name, key) if name == 'EllesmereUI' and key == 'Version' then return version end end
T.loaded.EllesmereUIBlizzardSkin = true
EllesmereUI._applyBlizzardConfiguredBorder = function() end
EllesmereUI._bdBorderData = {}
EllesmereUI._ModuleNS.EllesmereUIBlizzardSkin.WSkin.ButtonBorder = function() end
assert(EUI.IsTestedVersion() and #EUI.MissingInternals() == 0, 'tested version with every internal')
T.chat = {}; SlashCmdList.EUIADDITIONALSKINNING('')
assert(not said('untested'), 'a tested EllesmereUI was reported')
version = '11.0.0'
EllesmereUI._ModuleNS.EllesmereUIBlizzardSkin.WSkin.AtlasBorder = nil
T.chat = {}; SlashCmdList.EUIADDITIONALSKINNING('')
assert(said('EllesmereUI 11.0.0 is untested') and said('WSkin.AtlasBorder'), 'untested version or missing internal not reported')
-- Engine internals count only while EllesmereUIBlizzardSkin is loaded.
T.loaded.EllesmereUIBlizzardSkin = nil
assert(#EUI.MissingInternals() == 0, 'engine internals reported without EllesmereUIBlizzardSkin')
print('PASS: EllesmereUI gateway: public calls, settings, guarded internals, version and missing-internal report')
