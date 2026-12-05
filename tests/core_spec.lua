-- Core: TOC load order and versions, lazy skin activation (factory runs only for an enabled, loaded target), EUI toggles only for enabled targets, GUID enable state, single install, no old-addon guard or settings import, combat-end pass only after a combat deferral, slash commands.
local T = dofile('tests/support.lua')
local toc = assert(io.open(T.TOC)):read('*a')

-- The TOC loads the catalog first and every listed file exists.
local first
for line in toc:gmatch('[^\r\n]+') do
    if not line:match('^#') and line:match('%S') then
        first = first or line
        assert(io.open(T.DIR .. (line:gsub('\\', '/'))), 'TOC lists a missing file: ' .. line)
    end
end
assert(first == 'Core\\Catalog.lua', 'Core/Catalog.lua must load first')
assert(not toc:find('## Dependencies:[^\n]*EllesmereUIBlizzardSkin'), 'EllesmereUIBlizzardSkin must stay optional')

-- A test skin whose factory counts its runs.
local ns = T.Load()
assert(toc:match('## Version: (%S+)') == ns.VERSION, 'TOC and Core versions differ')
-- The AddOns list icon: a TGA in this addon's Media folder.
local icon = toc:match('## IconTexture: Interface\\AddOns\\EUIAdditionalSkinning\\(Media\\[%w\\]+)')
assert(icon and io.open(T.DIR .. icon:gsub('\\', '/') .. '.tga'), 'TOC icon missing, or not a TGA in Media')
local factoryRuns, installs = 0, 0
ns.skinCatalog[#ns.skinCatalog + 1] = {id = 'Foo', label = 'Foo Addon', targets = {'Foo'}}
ns.skinCatalogByID.Foo = ns.skinCatalog[#ns.skinCatalog]
ns.DefineSkin('Foo', function()
    factoryRuns = factoryRuns + 1
    ns.RegisterModule('Foo', 'Foo Addon', function() return _G.Foo ~= nil end, function() installs = installs + 1 end)
end)
local entry = ns.skinCatalogByID.Foo

-- Not enabled for this character (enable state is fixed for the session): no EUI toggle.
ns.skinCatalog[#ns.skinCatalog + 1] = {id = 'Baz', label = 'Baz Addon', targets = {'Baz'}}
ns.skinCatalogByID.Baz = ns.skinCatalog[#ns.skinCatalog]
-- Enabled but not loaded yet: the toggle appears, the factory still waits.
T.enabled.Foo = true
T.Fire('ADDON_LOADED', 'Other')
assert(not T.registered['EUI Additional Skinning - Baz Addon'], 'disabled target registered')
local register = assert(T.registered['EUI Additional Skinning - Foo Addon'], 'enabled target has no EUI toggle')
register(T.S)
-- Facade API 4: Shell is wrapped too, so the window border follows the border setting.
assert(entry.skin ~= T.S and entry.skin.Button ~= T.S.Button and type(entry.skin.Shell) == 'function',
    'the facade a skin receives does not draw the chosen button style')
assert(factoryRuns == 0 and #ns.modules == 0, 'factory ran before its target loaded')
-- Loaded: the factory runs once, the module waits for available(), then installs once.
T.loaded.Foo = true
T.Fire('ADDON_LOADED', 'Foo'); T.Fire('ADDON_LOADED', 'Foo')
assert(factoryRuns == 1 and entry.loaded and not entry.factory, 'factory must run exactly once')
assert(installs == 0, 'installed before available()')
Foo = {}
T.Fire('ADDON_LOADED', 'Foo'); T.Fire('ADDON_LOADED', 'Foo')
assert(installs == 1 and T.Module('Foo').active and ns.Status(entry) == 'active', 'single install')

-- A factory may already exist when its target finishes creating frames in combat.
local canInstall, lateInstalls = false, 0
local late = {id = 'LateFrames', label = 'Late Frames', targets = {'Foo'}, skin = T.S}
ns.skinCatalog[#ns.skinCatalog + 1] = late
ns.skinCatalogByID.LateFrames = late
ns.DefineSkin('LateFrames', function()
    ns.RegisterModule('LateFrames', 'Late Frames', function() return canInstall end,
        function() lateInstalls = lateInstalls + 1 end)
end)
canInstall = true
T.combat = true; T.Fire('ADDON_LOADED', 'Unrelated')
assert(lateInstalls == 0, 'a pending module installed in combat')
T.combat = false; T.Fire('PLAYER_REGEN_ENABLED')
assert(lateInstalls == 1, 'a pending module did not install when combat ended')

-- The modern enable-state API is asked with the player's GUID, never the name.
local seen
C_AddOns.GetAddOnEnableState = function(name, character) seen = character; return 2 end
T.enabled.Bar = true; ns.TargetEnabled({targets = {'Bar'}})
assert(seen == 'Player-Test', 'enable state asked with ' .. tostring(seen))

-- Switched off on the options page: no activation for a fresh entry, status says so.
EUIAdditionalSkinningDB.skins = {Foo = false}
assert(not ns.IsEnabled(T.Module('Foo')) and ns.Status(entry) == 'switched off', 'per-skin switch')
EUIAdditionalSkinningDB.skins = nil

-- Slash commands: /eas (master switch, refresh, status) and /easnf for Naowh Forever, nothing else:
-- the old /euiangelos and /nfeui are gone, and there is one handler each.
assert(SLASH_EUIADDITIONALSKINNING1 == '/eas' and SLASH_EUIADDITIONALSKINNING2 == nil, 'slash names')
assert(SLASH_EASNF1 == '/easnf' and type(SlashCmdList.EASNF) == 'function', '/easnf not registered')
local commands = {}
for key, value in pairs(_G) do
    if type(key) == 'string' and key:match('^SLASH_') then
        assert(value ~= '/euiangelos' and value ~= '/nfeui', 'legacy command still registered: ' .. key .. ' = ' .. value)
        assert(not commands[value], 'two handlers for ' .. value); commands[value] = true
    end
end
assert(SlashCmdList.NAOWHELLESMERESKIN == nil and ns.SlashCommands.naowh == nil, 'old Naowh command routes left')
local function said(fragment)
    for _, line in ipairs(T.chat) do if line:find(fragment, 1, true) then return true end end
end
-- Help lists the dev commands only in Debug Mode (off by default).
assert(ns.DebugMode() == false, 'Debug Mode on by default')
T.chat = {}; SlashCmdList.EUIADDITIONALSKINNING('')
assert(said('/easnf') and not said('dump') and not said('probe') and not said('perf'), 'dev commands in help with Debug Mode off')
EUIAdditionalSkinningDB.debug = true
T.chat = {}; SlashCmdList.EUIADDITIONALSKINNING(''); assert(said('probe') and said('dump') and said('perf') and said('attached'), 'Debug Mode help')
EUIAdditionalSkinningDB.debug = nil
T.chat = {}; SlashCmdList.EUIADDITIONALSKINNING('off')
assert(EUIAdditionalSkinningDB.disabled and not ns.IsEnabled() and said('Disabled'), 'off')
T.chat = {}; SlashCmdList.EUIADDITIONALSKINNING('refresh'); assert(said('inactive'), 'refresh while off')
SlashCmdList.EUIADDITIONALSKINNING('on'); assert(not EUIAdditionalSkinningDB.disabled and ns.IsEnabled(), 'on')
T.chat = {}; SlashCmdList.EUIADDITIONALSKINNING(''); assert(said('Foo Addon: active'), 'status lists entries')


-- The combat-end event does nothing unless a skin load was held back by combat.
local loads = 0
local load = ns.LoadSkin
ns.LoadSkin = function(e) loads = loads + 1; return load(e) end
T.Fire('PLAYER_REGEN_ENABLED')
assert(loads == 0, 'combat end re-ran the load pass with nothing deferred')
local heldRuns = 0
ns.skinCatalog[#ns.skinCatalog + 1] = {id = 'Held', label = 'Held Addon', targets = {'Foo'}, skin = T.S}
ns.skinCatalogByID.Held = ns.skinCatalog[#ns.skinCatalog]
InCombatLockdown = function() return true end
ns.DefineSkin('Held', function() heldRuns = heldRuns + 1 end)
assert(heldRuns == 0, 'a skin loaded in combat')
InCombatLockdown = function() return false end
loads = 0; T.Fire('PLAYER_REGEN_ENABLED')
assert(loads > 0 and heldRuns == 1, 'a load deferred by combat did not resume when it ended')
loads = 0; T.Fire('PLAYER_REGEN_ENABLED')
assert(loads == 0, 'the deferral was not cleared after it resumed')
ns.LoadSkin = load

-- No old-addon guard: another skinning addon being loaded changes nothing here, and nothing is
-- imported from its settings.
assert(ns.Conflict == nil and ns.REPLACED == nil, 'old-addon guard still present')
T.loaded.OtherSkins = true
OtherSkinsDB = {skins = {Auctionator = false}}
T.chat = {}; T.Fire('PLAYER_LOGIN')
assert(ns.IsEnabled() and ns.Status(entry) == 'active' and not said('still enabled'), 'an old addon deactivated this one')
assert(not (EUIAdditionalSkinningDB.skins and EUIAdditionalSkinningDB.skins.Auctionator == false)
    and EUIAdditionalSkinningDB.imported == nil, 'old settings imported')
T.loaded.OtherSkins = nil
-- The panel colour: EllesmereUI's when plain, the caller's fallback when missing or secret.
assert(select('#', ns.PanelColor(nil, 1, 2, 3)) == 4 and ns.PanelColor(nil, 1, 2, 3) == 1, 'no fallback without a facade')
local panelFacade = {GetPanelColor = function() return 0.1, 0.2, 0.3, 0.9 end}
local pr, pg, pb, pa = ns.PanelColor(panelFacade, 1, 1, 1)
assert(pr == 0.1 and pg == 0.2 and pb == 0.3 and pa == 0.9, 'panel colour not read')
local secret = {}
issecretvalue = function(v) return v == secret end
panelFacade.GetPanelColor = function() return 0.1, secret, 0.3, 1 end
assert(ns.PanelColor(panelFacade, 1, 1, 1) == 1, 'a secret panel colour was used')
panelFacade.GetPanelColor = function() return 0.1, 0.2, 0.3, secret end
assert(select(4, ns.PanelColor(panelFacade)) == nil, 'a secret panel alpha was returned')
-- The shared secret checks and clamp (Engine, Naowh Forever and the meter card use them).
assert(ns.IsSecret(secret) and not ns.IsPlain(secret) and ns.IsPlain('text') and ns.IsPlain(nil)
    and not ns.PlainNumber(secret) and ns.PlainNumber(2), 'secret checks wrong')
-- Shown and visible reads: plain true only; no frame, no method, a failing call or a secret answer is false.
local function Reader(answer) return {IsShown = function() return answer end, IsVisible = function() return answer end} end
assert(ns.IsShown(Reader(true)) == true and ns.IsVisible(Reader(1)) == true, 'a shown frame read as hidden')
assert(ns.IsShown(Reader(false)) == false and ns.IsVisible(Reader(nil)) == false and ns.IsShown(nil) == false
    and ns.IsVisible({}) == false, 'a hidden or missing frame read as shown')
assert(ns.IsShown(Reader(secret)) == false and ns.IsVisible(Reader(secret)) == false, 'a secret answer read as shown')
local failing = {IsShown = function() error('restricted') end, IsVisible = function() error('restricted') end}
assert(ns.IsShown(failing) == false and ns.IsVisible(failing) == false, 'a failing read leaked or read as shown')
issecretvalue = nil
assert(ns.IsPlain(secret) and not ns.IsSecret(secret), 'a client without secret values treated a value as secret')
assert(ns.Clamp(5, 0, 4) == 4 and ns.Clamp(-1, 0, 4) == 0 and ns.Clamp(2, 0, 4) == 2, 'Clamp wrong')
print('PASS: TOC order and versions, lazy activation, EUI toggles for enabled targets, GUID enable state, single install, per-skin switch, slash commands, no old-addon guard or import, combat-end pass only after a deferral')
