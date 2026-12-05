-- Options: compact skin rows with native EUI cogs, declarative popup settings, live style,
-- persistence, reload-gated components, target switches and /eas options.
local T = dofile('tests/support.lua')
local plugin, popups, opened, refreshes = nil, {}, nil, 0
EllesmereUI.RegisterPlugin = function(id, spec) plugin = {id = id, spec = spec}; return true end
EllesmereUI.OpenPlugin = function(id) opened = id; return true end
EllesmereUI.ShowConfirmPopup = function(_, opts) popups[#popups + 1] = opts end
local moduleKey = 'plugin:' .. T.ADDON .. ':Skins'
local activeModule, invalidated = moduleKey, nil
EllesmereUI.GetPluginModuleKey = function(id, key)
    assert(id == T.ADDON and key == 'Skins')
    return moduleKey
end
EllesmereUI.GetActiveModule = function() return activeModule end
EllesmereUI.InvalidateModulePageCache = function(_, key) invalidated = key end
EllesmereUI.RefreshPage = function(_, force)
    assert(not force, 'settings refresh rebuilt the page')
    refreshes = refreshes + 1
end
-- Records each row's configs, as EUI's widget factory would build them.
local rows, cogs = {}, {}
local function Record(_, _, _, left, right)
    local row = {_leftRegion = {}, _rightRegion = {}}
    rows[#rows + 1] = {left, right, frame = row}
    return row, 40
end
EllesmereUI.Widgets = {
    SectionHeader = function(_, _, text) rows[#rows + 1] = {header = text}; return nil, 30 end,
    Spacer = function(_, _, _, height) return nil, height end,
    DualRow = Record, Slider = function() return nil, 40 end,
}
EllesmereUI.BuildInlineCog = function(region, opts)
    cogs[#cogs + 1] = opts
    region.cog = opts
    return {opts = opts}
end
-- Every skin the TOC lists, so the row check below covers future skins too.
local skins = {}
for line in io.open(T.TOC):read('*a'):gmatch('[^\r\n]+') do
    if line:match('^Skins\\') then skins[#skins + 1] = (line:gsub('\\', '/')) end
end
local ns = T.Load(table.unpack(skins))
-- EllesmereUIBags.lua is the bags border overlay (its own switch, /eas euibags), not a catalog skin.
local catalogSkins = #skins - 1

assert(plugin and plugin.id == T.ADDON, 'plugin not registered under the folder name')
assert(plugin.spec.label == 'Additional Skinning' and not plugin.spec.label:find('^EUI'), 'EUI refuses labels starting with EUI')
local page = plugin.spec.modules[1]
assert(page.key == 'Skins' and page.pages[1] == 'Skins', 'one Skins page first')
local height = page.buildPage('Skins', {}, -10)
assert(height > 0, 'page height')

local byText = {}
for _, row in ipairs(rows) do
    for _, cfg in ipairs(row) do if type(cfg) == 'table' and cfg.text then byText[cfg.text] = cfg end end
end
local function CogRows(id, sectionTitle)
    local wanted = ns.skinCatalogByID[id].label .. ' Settings'
    local result, sections, found = {}, {}, nil
    for _, cog in ipairs(cogs) do if cog.title == wanted then found = cog end end
    assert(found, 'no three-dot settings popup for ' .. id)
    for _, section in ipairs(found.sections or {}) do
        local map = {}
        for _, row in ipairs(section.rows or {}) do
            if row.label then
                map[row.label] = row
                if not sectionTitle then result[row.label] = row end
            end
        end
        if section.title then sections[section.title] = map end
    end
    if sectionTitle then return sections[sectionTitle], found, sections end
    return result, found, sections
end
local master, skin = byText['Enable Skinning'], byText['Auctionator']
assert(master and skin, 'master and Auctionator toggles built')
-- Debug Mode: on the Skins page, off by default, saved at once without a reload prompt; off stops perf timing.
local debug = assert(byText['Enable Debug Mode'], 'no Debug Mode toggle on the Skins page')
assert(debug.getValue() == false, 'Debug Mode on by default')
local before = #popups
debug.setValue(true); T.Flush()
assert(EUIAdditionalSkinningDB.debug == true and debug.getValue() and #popups == before, 'Debug Mode not saved, or asked for a reload')
ns.profiling = true
debug.setValue(false); T.Flush()
assert(EUIAdditionalSkinningDB.debug == nil and not ns.profiling and #popups == before, 'Debug Mode off left perf timing on')

-- Button style: EllesmereUI windows by default, Game Menu opt-in. In the Game Menu style a button
-- the facade styles gets one inset 2px inside it with the Popup Menu button colour and
-- EllesmereUI's configured border (the Game Menu's calls); the window fill, border and the window
-- engine's dark button edge frame are hidden (its alpha left alone).
-- The dropdown switches live, both ways, without a reload.
local styleRow = assert(byText['Default button style'], 'no Default button style setting on the Skins page')
local borderDefaultRow = assert(byText['Default Window Border'], 'no Default Window Border setting on the Skins page')
local hudBorderRow = assert(byText['Default HUD Border'], 'no Default HUD Border setting on the Skins page')
-- Default Window Border (left cog) and Default HUD Border (right cog) sit under General; Border EllesmereUI bags stays under EllesmereUI.
local section, borderSection, bagSection = nil, nil, nil
for _, row in ipairs(rows) do
    if row.header then section = row.header end
    if row[1] == borderDefaultRow then
        borderSection = section
        assert(row[2] == hudBorderRow
            and row.frame._leftRegion.cog and row.frame._leftRegion.cog.title == 'Default Window Border Settings'
            and row.frame._rightRegion.cog and row.frame._rightRegion.cog.title == 'Default HUD Border Settings',
            'Default Window/HUD Borders do not have independent cogs under General')
    end
    if row[1] and row[1].text == 'Border EllesmereUI bags' then bagSection = section end
end
assert(borderSection == 'GENERAL' and bagSection == 'ELLESMEREUI', 'Default borders not under General, or bag border moved')
assert(not byText['HUD borders follow Action Bar 1'] and not byText['Default border source'] and not byText['HUD Borders'],
    'legacy border setting name still shown')
assert(borderDefaultRow.getValue() == 'blizzWin' and hudBorderRow.getValue() == 'blizzWin',
    'border defaults are not EllesmereUI Windows')
assert(not borderDefaultRow.values.actionbars and not hudBorderRow.values.actionbars,
    'Action Bar 1 border option was not removed')
assert(borderDefaultRow.values.off == 'Off' and hudBorderRow.values.off == 'Off',
    'global Window or HUD border dropdown missing Off option')
hudBorderRow.setValue('off')
assert(ns.HudBorderMode() == 'off' and ns.BorderMode() == 'blizzWin', 'Default HUD Border Off modified Default Window Border')
hudBorderRow.setValue('manual')
assert(ns.HudBorderMode() == 'manual' and ns.BorderMode() == 'blizzWin', 'Default HUD Border modified Default Window Border')
hudBorderRow.setValue('blizzWin')
assert(not byText['Default Button Font Size'] and not byText['Disable Button Text Wrapping'],
    'removed font settings still on the Skins page')
assert(styleRow.getValue() == 'gamemenu' and styleRow.order[1] == 'gamemenu', 'Button style not Game Menu by default')
local function FindInset(frame)
    for _, child in ipairs(frame.children) do
        if child.bg then return child end
    end
end
local borders, ffd = {}, {}
EllesmereUI._applyBlizzardConfiguredBorder = function(owner, prefix, legacy) borders[#borders + 1] = {owner, prefix, legacy} end
EllesmereUI.PP = {HideBorder = function(f) f.ppHidden = true end, ShowBorder = function(f) f.ppHidden = false end}
EllesmereUI._ModuleNS = {EllesmereUIBlizzardSkin = {WSkin = {GetFFD = function(f) ffd[f] = ffd[f] or {}; return ffd[f] end}}}
EllesmereUIDB = {popupMenuButtonBackgroundColor = {r = 0.54, g = 0, b = 0, a = 0.4}}
styleRow.setValue('window'); T.Flush()
assert(EUIAdditionalSkinningDB.buttonStyle == 'window' and styleRow.getValue() == 'window', 'choosing EllesmereUI windows not saved')
local early = T.Frame('Button', T.Frame('Frame')); ffd[early] = {bg = T.Texture(early, 'BACKGROUND')}
ns.StyledFacade(T.S).Button(early)
assert(#early.children == 0 and #borders == 0 and ffd[early].bg.alpha == 1, 'a button changed in the EllesmereUI windows style')
styleRow.setValue('gamemenu'); T.Flush()
assert(EUIAdditionalSkinningDB.buttonStyle == nil and styleRow.getValue() == 'gamemenu' and #early.children == 1,
    'choosing Game Menu as the default not saved or not applied live')
borders = {}
local facade = ns.StyledFacade(T.S)
local btn = T.Frame('Button', T.Frame('Frame')); btn.label = T.FontString(btn, 'Search')
ffd[btn] = {bg = T.Texture(btn, 'BACKGROUND'), hover = T.Texture(btn, 'HIGHLIGHT'), btnBorder = T.Frame('Frame')}
ffd[btn].btnBorder.alpha = 0.5
facade.Button(btn)
local inset = FindInset(btn)
assert(btn.skin.Button and inset and ns.OwnFrames[inset] and #btn.children == 2, 'no Game Menu inset or overlay label host')
assert(btn.label.alpha == 0, 'native button label alpha not suppressed under overlay host')
assert(inset.points[1][2] == 2 and inset.points[1][3] == -2 and inset.points[2][2] == -2 and inset.points[2][3] == 2, 'inset not 2px inside the button')
assert(inset.bg.color[1] == 0.54 and inset.bg.color[4] == 0.4, 'inset not in the Popup Menu button colour')
assert(#borders == 1 and borders[1][1] == inset and borders[1][2] == 'popupMenuButton' and borders[1][3] == 1, 'Popup Menu border not applied')
assert(ffd[btn].bg.alpha == 0 and btn.ppHidden == true and inset.shown, 'window fill or border still showing')
assert(not ffd[btn].btnBorder.shown and ffd[btn].btnBorder.alpha == 0.5, 'black button edge still showing, or its alpha changed')
assert(ffd[btn].hover.all == inset, 'hover wash not on the inset (it shows in the corners around the border)')
facade.Button(btn)
assert(#btn.children == 2 and #borders == 1, 'a second pass rebuilt the inset, overlay host or border')
before = #popups
styleRow.setValue('window'); T.Flush()
assert(EUIAdditionalSkinningDB.buttonStyle == 'window' and not inset.shown and ffd[btn].bg.alpha == 1 and btn.ppHidden == false
    and ffd[btn].hover.all == btn and #popups == before, 'switching to the window style is not live')
assert(ffd[btn].btnBorder.shown and ffd[btn].btnBorder.alpha == 0.5, 'button edge not back in the window style')
styleRow.setValue('gamemenu'); T.Flush()
assert(EUIAdditionalSkinningDB.buttonStyle == nil and inset.shown and ffd[btn].bg.alpha == 0 and btn.ppHidden == true
    and ffd[btn].hover.all == inset and #btn.children == 2, 'switching back to the Game Menu style is not live')
assert(not ffd[btn].btnBorder.shown, 'button edge back in the Game Menu style')
-- A Popup Menu colour missing some fields takes them from EllesmereUI's default fill (0.1 grey, 0.8).
EllesmereUIDB.popupMenuButtonBackgroundColor = {r = 0.3}
styleRow.setValue('window'); T.Flush(); styleRow.setValue('gamemenu'); T.Flush()
local c = inset.bg.color
assert(c[1] == 0.3 and c[2] == 0.1 and c[3] == 0.1 and c[4] == 0.8, 'missing Popup Menu colour fields not filled from the default')
-- Without EllesmereUI's configured-border call, buttons keep the window style untouched.
-- The main page contains only one toggle and one native three-dot control per skin; the global
-- default remains above the SKINS header.
local headerAt, defaultAt = {}, nil
for i, row in ipairs(rows) do
    if row.header then headerAt[row.header] = i end
    if row[1] and row[1].text == 'Default button style' then defaultAt = i end
end
assert(defaultAt and defaultAt < headerAt.SKINS, 'Default button style not above the skin rows')
for _, entry in ipairs(ns.skinCatalog) do
    local mainRow
    for _, row in ipairs(rows) do
        if row[1] and row[1].text == entry.label then mainRow = row end
    end
    assert(mainRow and mainRow[2] == nil and mainRow.frame._leftRegion.cog,
        entry.label .. ' main row contains inline settings or has no cog')
end
-- One cog per skin, plus Default Window Border Settings, Default HUD Border Settings and Damage
-- Meter Card Settings.
assert(#cogs == #ns.skinCatalog + 3, 'a skin, global border or the meter card created missing or duplicate cogs')
-- EllesmereUI's hidden search pre-build gets the rows but no cogs (no side effects).
local cogCount, rowCount = #cogs, #rows
EllesmereUI.IsSearchPrebuild = function() return true end
page.buildPage('Skins', {}, -10)
EllesmereUI.IsSearchPrebuild = nil
assert(#cogs == cogCount and #rows > rowCount, 'cogs built during the search pre-build')
-- Per button-bearing skin: "Default" until set (OneForAll and Naowh Forever start on EllesmereUI
-- windows); a skin's own choice wins over the default,
-- live; "Default" again clears it. Every skin exposes only its applicable Window Border and/or
-- HUD Border sections (set to Default initially); Whisper Messenger exposes neither.
for _, entry in ipairs(ns.skinCatalog) do
    local popup, _, sections = CogRows(entry.id)
    local row = popup['Button Style']
    if entry.buttons then
        assert(row and row.get() == (entry.buttonStyle or 'default'), entry.label .. ' has no popup button style at its default')
    else assert(not row, entry.label .. ' exposes a meaningless button style') end
    local winSec, hudSec = sections['WINDOW BORDER'], sections['HUD BORDER']
    if entry.noBorders then
        assert(not winSec and not hudSec and not popup['Border Style'], entry.label .. ' draws no border but offers border settings')
    else
        if entry.windowBorder then
            local wr = winSec and winSec['Window Border']
            assert(wr and wr.get() == 'default' and wr.values.off == 'Off' and not wr.values.actionbars, entry.label .. ' missing Window Border or Off option')
        else
            assert(not winSec, entry.label .. ' exposes Window Border without window elements')
        end
        if entry.hudBorder then
            local hr = hudSec and hudSec['HUD Border']
            assert(hr and hr.get() == 'default' and hr.values.off == 'Off' and not hr.values.actionbars, entry.label .. ' missing HUD Border or Off option')
        else
            assert(not hudSec, entry.label .. ' exposes HUD Border without HUD elements')
        end
    end
end
assert(ns.skinCatalogByID.WhisperMessenger.noBorders, 'Whisper Messenger lost its noBorders flag')
local sackPopup = CogRows('BugSack', 'WINDOW BORDER')
local sackAppearance = CogRows('BugSack', 'APPEARANCE')
local sackRow = sackAppearance['Button Style']
local sackBorderRow = sackPopup['Window Border']
assert(not sackRow.disabled and not sackBorderRow.disabled, 'popup settings are locked while the target is absent')
local sack = T.Frame('Button', T.Frame('Frame')); ffd[sack] = {bg = T.Texture(sack, 'BACKGROUND')}
ns.StyledFacade(T.S, 'BugSack').Button(sack)
local sackInset = FindInset(sack)
assert(sackInset and sackInset.shown, 'BugSack button not in the default (Game Menu) style')
sackRow.set('window'); T.Flush()
assert(EUIAdditionalSkinningDB.buttonStyles.BugSack == 'window' and sackRow.get() == 'window', 'per-skin choice not saved')
assert(not sackInset.shown and ffd[sack].bg.alpha == 1, 'per-skin choice not applied live')
assert(inset.shown and ffd[btn].bg.alpha == 0, 'one skin\'s choice changed another skin\'s buttons')
styleRow.setValue('window'); styleRow.setValue('gamemenu'); T.Flush()
assert(not sackInset.shown, 'the default overrode a skin\'s own choice')
sackRow.set('default'); T.Flush()
assert(EUIAdditionalSkinningDB.buttonStyles == nil and sackInset.shown, '"Default" did not hand the skin back to the default')
-- OneForAll and Naowh Forever start on EllesmereUI windows; "Default" hands them to the main page.
assert(ns.skinCatalogByID.OneForAll.buttonStyle == 'window' and ns.skinCatalogByID.NaowhForever.buttonStyle == 'window',
    'OneForAll or Naowh Forever lost their EllesmereUI windows default')
local ofaRow = CogRows('OneForAll', 'APPEARANCE')['Button Style']
local naowhRow = CogRows('NaowhForever', 'APPEARANCE')['Button Style']
assert(naowhRow and naowhRow.get() == 'window', 'Naowh Forever has no Button Style at EllesmereUI windows')
local ofa = T.Frame('Button', T.Frame('Frame')); ffd[ofa] = {bg = T.Texture(ofa, 'BACKGROUND')}
ns.StyledFacade(T.S, 'OneForAll').Button(ofa)
assert(ofaRow.get() == 'window' and ns.ButtonStyle('OneForAll') == 'window' and not FindInset(ofa), 'OneForAll not EllesmereUI windows by default')
ofaRow.set('default'); T.Flush()
assert(EUIAdditionalSkinningDB.buttonStyles.OneForAll == 'default' and ofaRow.get() == 'default'
    and ns.ButtonStyle('OneForAll') == 'gamemenu' and FindInset(ofa).shown, 'OneForAll Default did not follow the main page')
ofaRow.set('window'); T.Flush()
assert(EUIAdditionalSkinningDB.buttonStyles == nil and not FindInset(ofa).shown, 'OneForAll back to its default kept a stored choice')
sackBorderRow.set('manual'); T.Flush()
assert(ns.SkinBorderSetting('BugSack', 'window') == 'manual' and ns.ResolvedBorderMode('BugSack', 'window') == 'manual', 'per-skin window border override failed')
-- The manual rows (shared with Naowh Forever) keep this page's labels, show only with Manual
-- (shifts only for a textured style), fall back to a Thickness dropdown and save per skin.
for _, label in ipairs({'Border Style', 'Thickness', 'Shift X', 'Shift Y', 'Border Color', 'Class Colored', 'Behind Frame'}) do
    assert(sackPopup[label] and not sackPopup[label].hidden() == (label ~= 'Shift X' and label ~= 'Shift Y'),
        'manual row missing or wrongly shown: ' .. label)
end
sackPopup['Thickness'].set('heavy'); sackPopup['Behind Frame'].set(true); sackPopup['Class Colored'].set(true)
local sackCfg = ns.GetBorderConfig('BugSack', 'window')
assert(sackCfg.thickness == 'heavy' and sackCfg.behind == true and sackCfg.classColor == true, 'a manual value did not save')
sackPopup['Border Color'].set(0.2, 0.3, 0.4, 0.5)
assert(sackCfg.r == 0.2 and sackCfg.a == 0.5 and sackCfg.classColor == false, 'colour did not save or kept class colour')
sackPopup['Border Style'].set('pixels')
assert(sackCfg.texture == 'pixels' and sackCfg.px == false and not sackPopup['Shift X'].hidden(), 'style pick not saved or shift still hidden')
sackPopup['Shift X'].set(3)
assert(sackCfg.shiftX == 3 and sackPopup['Shift X'].get() == 3, 'shift did not save')
sackBorderRow.set('default'); T.Flush()
assert(ns.SkinBorderSetting('BugSack', 'window') == 'default' and ns.ResolvedBorderMode('BugSack', 'window') == 'blizzWin', 'Window Border Default failed')
local attuneWin, _, attuneSections = CogRows('Attune', 'WINDOW BORDER')
local attuneHud = attuneSections['HUD BORDER']
attuneWin['Window Border'].set('blizzWin'); attuneHud['HUD Border'].set('manual'); T.Flush()
assert(ns.SkinBorderSetting('Attune', 'window') == 'blizzWin' and ns.SkinBorderSetting('Attune', 'hud') == 'manual',
    'dual-domain Attune Window/HUD border settings interfered')
attuneWin['Window Border'].set('default'); attuneHud['HUD Border'].set('default'); T.Flush()
EllesmereUI._applyBlizzardConfiguredBorder = nil
local plain = T.Frame('Button', T.Frame('Frame')); ffd[plain] = {bg = T.Texture(plain, 'BACKGROUND')}
facade.Button(plain)
assert(#plain.children == 0 and ffd[plain].bg.alpha == 1 and not plain.ppHidden, 'a button changed without the Game Menu style available')
EllesmereUI.PP, EllesmereUI._ModuleNS, EllesmereUIDB = nil, nil, nil
-- Rows come from the catalog, so a skin has its row before its code loads.
for _, entry in ipairs(ns.skinCatalog) do assert(byText[entry.label], entry.id .. ' has no row on the options page') end
-- Each TOC skin file defines a catalog entry (ns.DefineSkin), and each skin entry has a file.
local defined = 0
for _, entry in ipairs(ns.skinCatalog) do if entry.defined then defined = defined + 1 end end
assert(defined == catalogSkins, 'a TOC skin file did not define a catalog entry (' .. defined .. ' of ' .. catalogSkins .. ')')
for _, entry in ipairs(ns.skinCatalog) do
    assert(entry.defined or entry.integration, entry.id .. ' is in the catalog but no skin file defines it')
end

-- Its addon not enabled (not loaded): the row is locked and says why.
assert(skin.disabled() and skin.rawTooltip and skin.disabledTooltip():find('not enabled', 1, true), 'row of an absent addon must be locked')
Auctionator = {Tabs = {State = {knownTabs = {}}}}
T.Install('Auctionator')
local entry = ns.skinCatalogByID.Auctionator
assert(master.getValue() and skin.getValue() and not skin.disabled() and skin.disabledTooltip() == nil, 'both on by default')
assert(ns.Status(entry) == 'active', 'installed skin reads active: ' .. ns.Status(entry))

-- A skin switched off: the module turns off and a reload is offered once the changes settle.
local module = T.Module('Auctionator')
local queued = #T.delays
skin.setValue(false)
assert(T.Delayed(0.4, queued), 'the reload prompt is not delayed 0.4 s to let quick toggles settle')
assert(EUIAdditionalSkinningDB.skins.Auctionator == false and not skin.getValue() and not ns.IsEnabled(module), 'skin not switched off')
assert(#popups == 0, 'the prompt waits for the changes to settle')
T.Flush()
assert(#popups == 1 and popups[1].reload and popups[1].message:find('Removing', 1, true), 'switching off must offer a reload')
assert(ns.Status(entry) == 'switched off', 'status names the switch')
-- Switched on again: the saved value is cleared, Apply runs, and a reload is offered too.
local applied = 0
local apply = ns.Apply
ns.Apply = function() applied = applied + 1; apply() end
skin.setValue(true); T.Flush()
assert(EUIAdditionalSkinningDB.skins.Auctionator == nil and skin.getValue() and applied == 1, 'switch-on not applied')
assert(#popups == 2 and popups[2].message:find('Applying', 1, true), 'switching on must offer a reload')

-- Rapid changes (a slider drag) give one prompt, for the last change.
skin.setValue(false); skin.setValue(true); T.Flush()
assert(#popups == 3 and popups[3].message:find('Applying', 1, true), 'rapid changes must prompt once')

-- The master switch disables every row and also offers a reload.
master.setValue(false); T.Flush()
assert(EUIAdditionalSkinningDB.disabled and not ns.IsEnabled() and skin.disabled() and #popups == 4, 'master off')
master.setValue(true); T.Flush()
assert(not EUIAdditionalSkinningDB.disabled and ns.IsEnabled() and not skin.disabled() and #popups == 5, 'master on')
-- Six switch changes, three Default HUD Border changes, two BugSack and four Attune border-mode
-- changes and one border style pick above (they show or hide rows).
assert(refreshes == 16, 'page refreshed after each change')

-- Another skinning addon being loaded locks nothing (no old-addon guard).
T.loaded.OtherSkins = true
assert(not skin.disabled() and not master.disabled and ns.IsEnabled(), 'a row locked beside another skinning addon')
T.loaded.OtherSkins = nil

-- Optional components live only in their popup, default on, persist only explicit false, and stay
-- configurable before the target is loaded.
local dbmPopup = CogRows('DeadlyBossMods')
local dbmBars = assert(dbmPopup['Unified timer border'], 'DBM unified-border option missing')
local dbmIcons = assert(dbmPopup['Icon/bar dividers'], 'DBM divider option missing')
assert(dbmBars.get(), 'DBM timer-bar feature not on by default')
assert(dbmIcons.get(), 'DBM timer-icon feature not on by default')
assert(not dbmBars.disabled, 'DBM feature locked while its target is absent')
T.loaded['DBM-StatusBarTimers'] = true
local featurePopups, featureRefreshes = #popups, refreshes
dbmIcons.set(false); T.Flush()
assert(not ns.SkinFeature('DeadlyBossMods', 'icons')
    and EUIAdditionalSkinningDB.skinFeatures.DeadlyBossMods.icons == false,
    'DBM divider switch was not persisted')
dbmIcons.set(true); T.Flush()
assert(ns.SkinFeature('DeadlyBossMods', 'icons') and EUIAdditionalSkinningDB.skinFeatures == nil,
    'DBM divider default did not clear the saved override')
assert(#popups == featurePopups + 2 and refreshes == featureRefreshes + 2,
    'DBM feature changes did not use the standard reload/refresh lifecycle')

local bgeRows = CogRows('BattlegroundEnemiesFixed')
local bgeFeatures = {
    assert(bgeRows['Unit-frame borders'], 'BGE unit-frame option missing'),
    assert(bgeRows['Health/Power dividers'], 'BGE Health/Power option missing'),
    assert(bgeRows['Buff/debuff borders'], 'BGE aura option missing'),
    (assert(bgeRows['Additional icon borders'], 'BGE icon option missing')),
}
assert(not bgeRows['Castbar borders'], 'BGE still exposes obsolete castbar skinning')
for _, option in ipairs(bgeFeatures) do
    assert(option.get() and not option.disabled, 'BGE feature default or absent-target configuration is wrong')
end
T.loaded.BattleGroundEnemiesFixed = true
local bgePopups, bgeRefreshes = #popups, refreshes
bgeFeatures[2].set(false); T.Flush()
assert(not ns.SkinFeature('BattlegroundEnemiesFixed', 'dividers')
    and EUIAdditionalSkinningDB.skinFeatures.BattlegroundEnemiesFixed.dividers == false,
    'BGE Health/Power divider switch was not persisted')
bgeFeatures[2].set(true); T.Flush()
assert(ns.SkinFeature('BattlegroundEnemiesFixed', 'dividers') and EUIAdditionalSkinningDB.skinFeatures == nil,
    'BGE divider default did not clear the saved override')
assert(#popups == bgePopups + 2 and refreshes == bgeRefreshes + 2,
    'BGE feature changes did not use the standard reload/refresh lifecycle')

-- No skin offers font size, wrapping or auto-resize settings any more.
for _, id in ipairs({'BugSack', 'Attune', 'NaowhForever'}) do
    local popup = CogRows(id)
    assert(not popup['Button Font Size'] and not popup['Auto Resize Button Text'] and not popup['Button Text Wrapping']
        and not popup['Minimum Auto Font Size'], id .. ' still shows typography settings')
end

-- Changes made through another entry point invalidate this plugin's cached page only.
local earlierRefreshes = refreshes
activeModule = 'another-module'
ns.SettingChanged(false, 'button styling')
assert(refreshes == earlierRefreshes and invalidated == moduleKey,
    'settings changes refreshed another module or left the plugin page cached')

-- The Default Window/HUD Border cogs: each Border Source changes only its own domain, and each
-- Reset clears only its own domain.
local function GlobalRow(cogTitle, sectionTitle, label)
    for _, cog in ipairs(cogs) do
        if cog.title == cogTitle then
            for _, sec in ipairs(cog.sections) do
                if sec.title == sectionTitle then
                    for _, row in ipairs(sec.rows) do if row.label == label then return row end end
                end
            end
        end
    end
end
local winSource = assert(GlobalRow('Default Window Border Settings', 'DEFAULT WINDOW BORDER', 'Border Source'), 'no window Border Source row')
local hudSource = assert(GlobalRow('Default HUD Border Settings', 'DEFAULT HUD BORDER', 'Border Source'), 'no HUD Border Source row')
local winReset = assert(GlobalRow('Default Window Border Settings', 'RESET', 'Reset Window Border'), 'no Reset Window Border')
local hudReset = assert(GlobalRow('Default HUD Border Settings', 'RESET', 'Reset HUD Border'), 'no Reset HUD Border')
winSource.set('manual'); hudSource.set('off'); T.Flush()
assert(ns.BorderMode() == 'manual' and winSource.get() == 'manual' and ns.HudBorderMode() == 'off' and hudSource.get() == 'off',
    'Default Window/HUD Border Source rows did not set their own domain')
winReset.action(); T.Flush()
assert(ns.BorderMode() == 'blizzWin' and ns.HudBorderMode() == 'off', 'Reset Window Border reset the wrong domain')
hudReset.action(); T.Flush()
assert(ns.HudBorderMode() == 'blizzWin', 'Reset HUD Border did not reset the HUD domain')
borderDefaultRow.setValue('manual'); T.Flush()
assert(ns.BorderMode() == 'manual' and ns.HudBorderMode() == 'blizzWin', 'Default Window Border row changed the HUD domain')
borderDefaultRow.setValue('blizzWin'); T.Flush()

-- A skin's own saved setting (Whisper Messenger's Hide Original Button) saves, applies and asks for a reload only if marked.
local hideRow = assert(CogRows('WhisperMessenger')['Hide Original Button'], 'no Hide Original Button row')
assert(hideRow.get() == true, 'Hide Original Button not on by default')
local hideSetting, applied
for _, section in ipairs(ns.skinSettings.WhisperMessenger.sections) do
    for _, setting in ipairs(section.rows or section.settings) do if setting.key == 'hideOriginal' then hideSetting = setting end end
end
local hideApply = hideSetting.apply
hideSetting.apply = function(value) applied = value; return hideApply(value) end
hideRow.set(false); T.Flush()
assert(hideRow.get() == false and ns.SkinSetting('WhisperMessenger', 'hideOriginal', true) == false, 'skin setting not saved')
assert(applied == false, 'skin setting saved but not applied')
hideSetting.apply = hideApply
hideRow.set(true); T.Flush()
assert(hideRow.get() == true, 'skin setting did not return to its default')

-- /eas euibags flips the bag border switch and says a reload applies it.
local said
local bagsBefore = ns.BagBordersEnabled()
ns.SlashCommands.euibags(nil, function(msg) said = msg end)
assert(ns.BagBordersEnabled() == not bagsBefore and said and said:find('/reload', 1, true), '/eas euibags did not toggle or explain')
ns.SlashCommands.euibags(nil, function(msg) said = msg end)
assert(ns.BagBordersEnabled() == bagsBefore, '/eas euibags did not toggle back')

SlashCmdList.EUIADDITIONALSKINNING('options')
assert(opened == T.ADDON, '/eas options does not open the page')
print('PASS: compact skin rows, native cog settings, optional components, persistence, reload lifecycle and /eas options')
