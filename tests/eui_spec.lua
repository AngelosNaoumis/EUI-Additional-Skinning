-- Engine/EUI.lua, the one gateway to EllesmereUI: public calls, read-only settings, guarded
-- internals (nil or false when missing, never an error), the EllesmereUI 10.0 and skin API 4
-- minimums (no skin loads below them, chat and /eas say why) and the /eas report of missing internals.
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

-- The window look: the profile's first, else the active style slot. Stock window cards.
assert(EUI.WindowLook() == nil and EUI.StockWindowStyle('auctionhouse') == nil, 'look or style without EllesmereUI data')
EllesmereUIDB = {fonts = 'fonts', windowSkinStyleSlots = {active = 'classic'}}
assert(EUI.WindowLook() == 'classic', 'the active style slot was not read')
EllesmereUI.GetActiveProfileData = function() return {look = 'modern'} end
EllesmereUI.ProfileWindowSkinLook = function(profile, fonts) return fonts == 'fonts' and profile.look end
assert(EUI.WindowLook() == 'modern', "the profile's look does not win over the slot")
for style, stock in pairs({off = true, blizzard = true, classic = true, modern = false}) do
    EllesmereUI.GetBlizzWindowStyle = function(key) return key == 'professions' and style or nil end
    assert((EUI.StockWindowStyle('professions') == style) == stock, 'stock answer for ' .. style)
end
EllesmereUIDB, EllesmereUI.GetActiveProfileData, EllesmereUI.ProfileWindowSkinLook, EllesmereUI.GetBlizzWindowStyle = nil
assert(EUI.Icon('eui-close') == 'Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-close.png', 'icon path')

-- Without the window engine every internal answers "no" quietly.
local frame = T.Frame('Frame')
assert(not EUI.HasWindowBorders() and EUI.FrameData(frame) == nil and EUI.KnownFrameData(frame) == nil, 'engine guard')
assert(EUI.AtlasBorder(frame) == false and EUI.ButtonBorderColor(frame, 1, 1, 1, 1) == false, 'engine calls guard')
assert(EUI.WatchWindowBorders(function() end) == false and EUI.ButtonEdge(frame) == nil, 'watch guard')
assert(not EUI.HasGameMenuBorder() and EUI.ApplyGameMenuBorder(frame) == false, 'menu guard')
assert(EUI.ChatFrameData(frame) == nil and EUI.ChatSettings() == nil, 'chat guard')
assert(EUI.PixelScale() == 1 and EUI.SetPixelBorderShown(frame, false) == false, 'pixel guard')
local solid = {texture = 'solid', size = 1}
assert(EUI.BorderStepOfLabel('thin') == nil and EUI.BrandAccent() == nil and EUI.ReskinBorderAlpha() == nil, 'border constants guard')
assert(EUI.HideBorder(frame) == false and EUI.PlaceNativeDividerV(frame, frame, true, solid, 1) == false, 'border calls guard')

-- Border constants and calls: plain values only, failures reported as false.
EllesmereUI.BORDER_STEP_OF_LABEL = {thin = 2, odd = 'x'}
EllesmereUI.ELLESMERE_GREEN = {r = 0, g = 1, b = 0}
EllesmereUI.RESKIN = {BRD_ALPHA = 0.3}
assert(EUI.BorderStepOfLabel('thin') == 2 and EUI.BorderStepOfLabel('odd') == nil, 'border step')
assert(EUI.BrandAccent() == EllesmereUI.ELLESMERE_GREEN and EUI.ReskinBorderAlpha() == 0.3, 'accent or alpha')
local hidden, placed = {}, {}
EllesmereUI.HideBorderStyle = function(f) hidden[f] = true end
assert(EUI.HideBorder(frame) == true and hidden[frame], 'hide border')
EllesmereUI.HideBorderStyle = function() error('gone') end
assert(EUI.HideBorder(frame) == false, 'a failing hide was reported as done')
EllesmereUI.GetBorderCompanion = function(tex, kind) return tex == 'pixels' and kind == 'sepV' and 'art' or nil end
EllesmereUI.PlaceBorderDividerV = function(tex, f, near, _, style, size, px, scale) placed[tex] = {f, near, style, size, px, scale} end
assert(EUI.PlaceNativeDividerV(frame, frame, true, solid, 1) == false and not placed[frame], 'a style without divider art was placed')
assert(EUI.PlaceNativeDividerV(frame, frame, false, {texture = 'pixels', size = 2, px = 3}, 0.5) == true, 'divider')
local p = placed[frame]
assert(p[1] == frame and p[2] == false and p[3] == 'pixels' and p[4] == 2 and p[5] == 3 and p[6] == 0.5, 'divider arguments')
EllesmereUI.PlaceBorderDividerV = function() error('gone') end
assert(EUI.PlaceNativeDividerV(frame, frame, true, {texture = 'pixels'}, 1) == false, 'a failing divider was reported as done')
for _, key in ipairs({'BORDER_STEP_OF_LABEL', 'ELLESMERE_GREEN', 'RESKIN', 'HideBorderStyle', 'GetBorderCompanion', 'PlaceBorderDividerV'}) do
    EllesmereUI[key] = nil
end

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

-- /eas names any missing internal; any EllesmereUI from 10.0 with all of them is quiet.
local version = '10.0.7'
C_AddOns.GetAddOnMetadata = function(name, key) if name == 'EllesmereUI' and key == 'Version' then return version end end
T.loaded.EllesmereUIBlizzardSkin = true
EllesmereUI._applyBlizzardConfiguredBorder = function() end
EllesmereUI._bdBorderData = {}
EllesmereUI._unlockRegisteredElements = {}
EllesmereUI.PP = {GetBorders = function() end}
EllesmereUI._ModuleNS.EllesmereUIBlizzardSkin.WSkin.ButtonBorder = function() end
assert(EUI.IsSupportedVersion() and #EUI.MissingInternals() == 0, 'supported version with every internal')
T.chat = {}; SlashCmdList.EUIADDITIONALSKINNING('')
assert(not said('EllesmereUI 10.0.7'), 'a complete EllesmereUI was reported')
EllesmereUI._ModuleNS.EllesmereUIBlizzardSkin.WSkin.AtlasBorder = nil
T.chat = {}; SlashCmdList.EUIADDITIONALSKINNING('')
assert(said('is missing: WSkin.AtlasBorder') and not said('too old'), 'missing internal not reported')
-- Engine internals count only while EllesmereUIBlizzardSkin is loaded.
T.loaded.EllesmereUIBlizzardSkin = nil
assert(#EUI.MissingInternals() == 0, 'engine internals reported without EllesmereUIBlizzardSkin')
-- The pixel border helpers always count; the manual border controls only once the options load.
EllesmereUI.PP = nil
assert(table.concat(EUI.MissingInternals(), ','):find('PP.GetBorders', 1, true), 'PP.GetBorders not reported')
EllesmereUI.PP = {GetBorders = function() end}
-- Unlock Mode's element registry (Attached Elements reads its getFrame).
EllesmereUI._unlockRegisteredElements = nil
assert(table.concat(EUI.MissingInternals(), ','):find('_unlockRegisteredElements', 1, true), 'Unlock Mode registry not reported')
EllesmereUI._unlockRegisteredElements = {}
T.loaded.EllesmereUIOptions = true
assert(table.concat(EUI.MissingInternals(), ','):find('BorderOffsetRowCfgs', 1, true), 'border controls not reported')
EllesmereUI.BorderPxSliderCfg = function() end
assert(table.concat(EUI.MissingInternals(), ','):find('BorderOffsetRowCfgs', 1, true), 'half the border controls passed')
EllesmereUI.BorderOffsetRowCfgs = function() end
assert(#EUI.MissingInternals() == 0, 'border controls reported while present')
T.loaded.EllesmereUIOptions = nil

-- The minimum: 10.0 and newer pass (any patch, later majors), older ones and unknown metadata.
local function Supported(v)
    local T2 = dofile('tests/support.lua')
    C_AddOns.GetAddOnMetadata = function(name, key) if name == 'EllesmereUI' and key == 'Version' then return v end end
    local ns2 = T2.Load()
    return ns2.EUI.IsSupportedVersion(), ns2, T2
end
assert(Supported('10.0') and Supported('10.1.3') and Supported('11.0.0') and Supported(nil), 'a supported version refused')
assert(not Supported('9.9.9') and not Supported('9'), 'an old version accepted')
-- The answer is read once, unknown versions included: ns.IsEnabled asks on every hooked call.
local CT = dofile('tests/support.lua')
local reads = 0
C_AddOns.GetAddOnMetadata = function(name, key) if name == 'EllesmereUI' and key == 'Version' then reads = reads + 1 end end
local cns = CT.Load()
cns.IsEnabled(); local after = reads
for _ = 1, 5 do cns.IsEnabled(); cns.EUI.IsSupportedVersion() end
assert(reads == after and after <= 1, 'the EllesmereUI version was read again: ' .. reads)
-- Below it nothing loads and /eas and the login line say why.
local ok, old, OT = Supported('9.4.1')
assert(not ok and not old.IsEnabled(), 'skinning enabled on an old EllesmereUI')
OT.chat = {}; OT.Fire('PLAYER_LOGIN')
local function oldSaid(fragment)
    for _, line in ipairs(OT.chat) do if line:find(fragment, 1, true) then return true end end
end
assert(oldSaid('EllesmereUI 9.4.1 is too old') and oldSaid('10.0 or newer'), 'login did not say EllesmereUI is too old')
OT.chat = {}; SlashCmdList.EUIADDITIONALSKINNING('')
assert(oldSaid('9.4.1 is too old'), '/eas did not say EllesmereUI is too old')

-- Skin API: 4 and newer pass; an older facade, or one without apiVersion, loads no skin and says why.
assert(EUI.IsSupportedSkinAPI({apiVersion = 4}) and EUI.IsSupportedSkinAPI({apiVersion = 5}), 'a current skin API refused')
assert(not EUI.IsSupportedSkinAPI({apiVersion = 3}) and not EUI.IsSupportedSkinAPI({}) and not EUI.IsSupportedSkinAPI(nil),
    'an old skin API accepted')
local AT = dofile('tests/support.lua')
local ans = AT.Load()
local runs = 0
ans.skinCatalog[#ans.skinCatalog + 1] = {id = 'Foo', label = 'Foo Addon', targets = {'Foo'}}
ans.skinCatalogByID.Foo = ans.skinCatalog[#ans.skinCatalog]
ans.DefineSkin('Foo', function() runs = runs + 1 end)
AT.enabled.Foo, AT.loaded.Foo = true, true
AT.Fire('ADDON_LOADED', 'Foo')
local function apiSaid(fragment)
    for _, line in ipairs(AT.chat) do if line:find(fragment, 1, true) then return true end end
end
AT.chat = {}
AT.registered[AT.PREFIX .. 'Foo Addon']({apiVersion = 3})
AT.registered[AT.PREFIX .. 'Foo Addon']({apiVersion = 3})
local told = 0
for _, line in ipairs(AT.chat) do if line:find('skin API 3 is too old', 1, true) then told = told + 1 end end
assert(runs == 0 and ans.skinCatalogByID.Foo.skin == nil and told == 1, 'an old skin API loaded a skin or was reported twice')
assert(ans.Status(ans.skinCatalogByID.Foo):find('too old', 1, true), 'status hides the old skin API')
AT.chat = {}; SlashCmdList.EUIADDITIONALSKINNING('')
assert(apiSaid('skin API 4 or newer'), '/eas did not say the skin API is too old')
print('PASS: EllesmereUI gateway: public calls, settings, guarded internals, border constants and calls, 10.0 and skin API 4 minimums and missing-internal report')
