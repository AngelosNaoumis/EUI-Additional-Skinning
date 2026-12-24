-- Naowh Forever integration: load order, wrappers, settings, unified cog, borders and lifecycle.
local function Naowh()
    local calls = {border = 0, button = 0}
    local ns = {THEME = {bg = {r = 0, g = 0, b = 0}, accent = {r = 0, g = 0, b = 0}, accentSoft = {r = 0, g = 0, b = 0},
        line = {r = 0.2, g = 0.2, b = 0.2}, fg = {r = 1, g = 1, b = 1}, panel = {r = 0, g = 0, b = 0},
        muted = {r = 0, g = 0, b = 0}, grey = {r = 0, g = 0, b = 0}}, skin = 'naowh', calls = calls}
    function ns.ApplyThemeColors() end
    function ns.UIFontPath() return 'naowh-font' end
    function ns.Color(token, text) return token, text end
    function ns.ThemeTint(_, literal) return literal end
    function ns.Border(frame, color) calls.border = calls.border + 1; return {_frame = {SetAlpha = function() end}, SetColor = function() end} end
    function ns.Button()
        calls.button = calls.button + 1
        local btn = CreateFrame('Button')
        btn.label = btn:CreateFontString(nil, 'OVERLAY')
        btn.label:SetFont('naowh-font', 12, 'OUTLINE')
        btn.label:SetText('Naowh Button')
        return btn
    end
    ns.Shared = {Style = {BORDER_RGB = {r = 0, g = 0, b = 0}}}
    return ns
end

local function Setup(T)
    T.enabled.NaowhForever = true
    local function LegacyThemeCall()
        error('Naowh used a legacy EllesmereUI theme hook')
    end
    EllesmereUI.GetFontPath = LegacyThemeCall
    EllesmereUI.ResolveActiveAccent = LegacyThemeCall
    EllesmereUI.RegAccent = LegacyThemeCall
    EllesmereUI.Widgets = nil
    EllesmereUI.BuildInlineCog = nil
    T.S.GetFont = function() return 'eui-font' end
    T.S.GetAccentColor = function() return 0.1, 0.8, 0.6 end
end

local function DispatchNaowh(T)
    assert(T.registered[T.PREFIX .. 'Naowh Forever'], 'Naowh did not register a facade callback')(T.S)
end

local function CaptureOptions()
    local state = {pages = {}, rows = {}, cogs = {}}
    EllesmereUI.RegisterPlugin = function(_, spec) state.pages = spec.modules end
    EllesmereUI.Widgets = {
        SectionHeader = function() return nil, 30 end,
        Spacer = function() return nil, 10 end,
        DualRow = function(_, _, _, left, right)
            local frame = {_leftRegion = {}}
            state.rows[#state.rows + 1] = left
            state.rows[#state.rows + 1] = right
            return frame, 40
        end,
    }
    EllesmereUI.BuildInlineCog = function(region, opts)
        state.cogs[#state.cogs + 1] = opts
        region.cog = opts
    end
    return state
end

local function BuildSkinSettings(state, label)
    state.rows, state.cogs = {}, {}
    local page
    for _, module in ipairs(state.pages) do if module.key == 'Skins' then page = module end end
    assert(page, 'no Skins page')
    page.buildPage('Skins', {}, -10)
    local main = {}
    for _, row in ipairs(state.rows) do if row and row.text then main[row.text] = row end end
    local popup
    for _, cog in ipairs(state.cogs) do if cog.title == label .. ' Settings' then popup = cog end end
    assert(popup, 'no settings cog for ' .. label)
    local settings, sections = {}, {}
    for _, section in ipairs(popup.sections or {}) do
        local map = {}
        for _, row in ipairs(section.rows or {}) do
            if row.label then
                settings[row.label] = row
                map[row.label] = row
            end
        end
        if section.title then sections[section.title] = map end
    end
    return settings, main, popup, sections
end

-- 1. Load order: visual hooks require the target and the host's granted facade.
local T = dofile('tests/support.lua'); Setup(T)
local A = T.Load()
T.Fire('ADDON_LOADED', T.ADDON)
local original = Naowh()
NaowhForever = original
local border, font, button = original.Border, original.UIFontPath, original.Button
assert(original.Border == border, 'wrapped before Naowh Forever finished loading')
T.loaded.NaowhForever = true
T.Fire('ADDON_LOADED', 'NaowhForever')
assert(original.Border == border and original.UIFontPath == font and original.Button == button
    and not T.ns.skinCatalogByID.NaowhForever.active(), 'Naowh painted before the host granted its facade')
DispatchNaowh(T)
assert(original.Border ~= border and original.UIFontPath ~= font and original.Button ~= button, 'factories not wrapped after dispatch')
assert(original.UIFontPath() == 'eui-font', 'EUI font not handed to Naowh')
local publicFont = T.S.GetFont
T.S.GetFont = nil
assert(original.UIFontPath() == 'naowh-font', 'Naowh lost its own font without a facade font')
T.S.GetFont = publicFont
local naowhButton = original.Button()
assert(select(2, naowhButton.label:GetFont()) == 12,
    'Naowh native button typography was modified')
original.ApplyThemeColors()
assert(math.abs(original.THEME.accent.g - 0.8) < 1e-6, 'theme not repainted with the EUI accent')
-- Naowh's settings window asks for its panel shades here, with its own blue as the fallback.
local naowhBlue = {r = 0.14, g = 0.18, b = 0.23}
assert(original.ThemeTint('panel', naowhBlue) == original.THEME.panel and original.ThemeTint('bg', naowhBlue) == original.THEME.bg,
    'the settings window kept its own panel shades')
assert(original.ThemeTint('unknown', naowhBlue) == naowhBlue, 'a shade without a theme colour was replaced')
-- Without the facade's colours, Naowh gets the palette's defaults.
local publicAccent, publicPanel = T.S.GetAccentColor, T.S.GetPanelColor
T.S.GetAccentColor, T.S.GetPanelColor = nil, nil
original.ApplyThemeColors()
local defaultAccent = T.ns.Palette.DEFAULT_ACCENT
assert(math.abs(original.THEME.accent.r - defaultAccent[1]) < 1e-6 and math.abs(original.THEME.accent.b - defaultAccent[3]) < 1e-6,
    'theme accent did not fall back to the palette default')
assert(math.abs(original.THEME.bg.b - T.ns.Palette.DEFAULT_PANEL[3]) < 1e-6, 'theme panel did not fall back to the palette default')
T.S.GetAccentColor, T.S.GetPanelColor = publicAccent, publicPanel
original.ApplyThemeColors()
original.Border(T.Frame('Frame'), original.THEME.line)
assert(original.calls.border == 1, 'wrapped Border did not call through')
assert(T.ns.skinCatalogByID.NaowhForever.active(), 'integration not reported active')
-- The GCD watcher listens to the player's casts only (the client filters other units out).
local gcd = T.Frame('Frame', nil, 'NaowhForeverGcdTracker')
T.Fire('PLAYER_LOGIN'); T.Flush()
local unit
for _, f in ipairs(T.events) do if f.registered.UNIT_SPELLCAST_SUCCEEDED then unit = f.registered.UNIT_SPELLCAST_SUCCEEDED end end
assert(unit == 'player', 'GCD watcher not filtered to the player: ' .. tostring(unit))

-- 2. Saved settings: useFont off leaves Naowh's own font; Naowh loaded before this addon still activates.
T = dofile('tests/support.lua'); Setup(T)
EUIAdditionalSkinningDB = {naowh = {useFont = false, borderAlpha = 40}}
original = Naowh(); NaowhForever = original; border, font = original.Border, original.UIFontPath
T.loaded.NaowhForever = true
A = T.Load()
T.Fire('ADDON_LOADED', T.ADDON)
DispatchNaowh(T)
assert(original.Border ~= border and original.UIFontPath == font, 'useFont = false not honoured, or not activated when Naowh loaded first')
assert(EUIAdditionalSkinningDB.naowh.borderAlpha == 40 and EUIAdditionalSkinningDB.naowh.useFont == false, 'saved values changed on load')

-- A granted facade can also arrive before a load-on-demand target.
T = dofile('tests/support.lua'); Setup(T)
A = T.Load()
T.Fire('ADDON_LOADED', T.ADDON)
DispatchNaowh(T)
T.Fire('PLAYER_LOGIN')
assert(not A.skinCatalogByID.NaowhForever.active(), 'facade alone started the skin')
original = Naowh(); NaowhForever = original; border = original.Border
T.loaded.NaowhForever = true
T.Fire('ADDON_LOADED', 'NaowhForever')
assert(original.Border ~= border and A.skinCatalogByID.NaowhForever.active(), 'late target did not activate')

-- 3. With either skin switch off or no granted facade: inert.
for _, case in ipairs({'switch', 'host', 'no dispatch'}) do
    T = dofile('tests/support.lua'); Setup(T)
    EUIAdditionalSkinningDB = {skins = {NaowhForever = case ~= 'switch'}}
    if case == 'host' then T.S.IsEnabled = function() return false end end
    original = Naowh(); NaowhForever = original; border = original.Border
    A = T.Load()
    T.Fire('ADDON_LOADED', T.ADDON)
    T.loaded.NaowhForever = true
    T.Fire('ADDON_LOADED', 'NaowhForever')
    if case ~= 'no dispatch' then DispatchNaowh(T) end
    assert(original.Border == border, case .. ': Naowh factories wrapped although inactive')
    T.Fire('PLAYER_LOGIN')
    assert(not T.ns.skinCatalogByID.NaowhForever.active(), case .. ': reported active')
end

-- 4. Another Naowh skin addon loaded changes nothing (no guard) and nothing is imported from it.
T = dofile('tests/support.lua'); Setup(T)
EUIAdditionalSkinningDB = nil
OtherNaowhSkinDB = {useFont = false}
original = Naowh(); NaowhForever = original; border = original.Border
A = T.Load()
T.Fire('ADDON_LOADED', T.ADDON)
T.loaded.OtherNaowhSkin = true
T.loaded.NaowhForever = true
T.Fire('ADDON_LOADED', 'NaowhForever')
DispatchNaowh(T)
T.Fire('PLAYER_LOGIN')
assert(original.Border ~= border and A.Naowh.Config:Get().useFont == true and EUIAdditionalSkinningDB.imported == nil,
    'another Naowh skin addon deactivated the integration, or its settings were imported')

-- 5. Every Naowh setting is consolidated in its three-dot popup; no duplicate page remains.
T = dofile('tests/support.lua'); Setup(T)
local optionState = CaptureOptions()
A = T.Load()
local texts, skinTexts, popup, sections = BuildSkinSettings(optionState, 'Naowh Forever')
for _, module in ipairs(optionState.pages) do
    assert(module.key ~= 'NaowhForever', 'obsolete standalone Naowh page is still registered')
end
local config = A.Naowh.Config
for key, default in pairs(config.DEFAULTS) do
    local found = type(default) ~= 'boolean' -- the on/off components; numbers are sliders
    for _, row in pairs(texts) do
        if row.get and row.type == 'toggle' then
            local before = config:Get()[key]
            config:Get()[key] = not before
            if row.get() ~= (not before) then config:Get()[key] = before else found = true; config:Get()[key] = before end
        end
        if found then break end
    end
    assert(found, 'no toggle for ' .. key)
end
local BORDER_ROWS = {'Window Border', 'HUD Border', 'Divider strength', 'Button-border strength',
    'Border Style', 'Shift X', 'Shift Y', 'Border Color', 'Class Colored', 'Behind Frame'}
for _, text in ipairs(BORDER_ROWS) do
    assert(texts[text], 'border control not in the Naowh cog: ' .. text)
    assert(not skinTexts[text], 'border control leaked onto the main Skins page: ' .. text)
end
assert(not texts['Enable custom borders'] and not texts['Enable All'] and not texts['Disable All']
    and not sections['BORDERS'] and not sections['ALL SETTINGS'],
    'removed Enable custom borders / bulk buttons still present in Naowh cog')
assert(sections['APPEARANCE'] and sections['APPEARANCE']['Divider strength']
    and sections['APPEARANCE']['Button-border strength'],
    'Divider strength and Button-border strength did not move under APPEARANCE')
local order = {}
for idx, sec in ipairs(popup.sections or {}) do if sec.title then order[sec.title] = idx end end
assert(order['APPEARANCE'] and order['WINDOW BORDER'] and order['HUD BORDER']
    and order['SKINNED COMPONENTS'] and order['RESET']
    and order['APPEARANCE'] < order['WINDOW BORDER']
    and order['WINDOW BORDER'] < order['HUD BORDER']
    and order['HUD BORDER'] < order['SKINNED COMPONENTS']
    and order['SKINNED COMPONENTS'] < order['RESET'],
    'Naowh Forever popup section order is not APPEARANCE -> WINDOW BORDER -> HUD BORDER -> SKINNED COMPONENTS -> RESET')
assert(sections['WINDOW BORDER'] and sections['WINDOW BORDER']['Window Border']
    and sections['HUD BORDER'] and sections['HUD BORDER']['HUD Border'],
    'Naowh Forever missing separate Window Border and HUD Border sections')
for _, text in ipairs({'Use EllesmereUI font', 'Naowh window borders', 'Reset to Defaults'}) do
    assert(texts[text] and not skinTexts[text], 'Naowh control not isolated in its cog: ' .. text)
end
assert(popup.title == 'Naowh Forever Settings', 'popup title is wrong: ' .. tostring(popup.title))
texts['Divider strength'].set(30)
assert(config:Get().borderAlpha == 30, 'slider does not save')
-- Disabled and absent skins remain configurable before they are enabled.
EUIAdditionalSkinningDB.skins = {NaowhForever = false}
-- A row without a disabled function is always enabled.
local function Locked(text) local row = texts[text]; return row.disabled ~= nil and row.disabled() end
assert(not Locked('Window Border') and not Locked('HUD Border'), 'border style locked with Naowh Forever off')
assert(not Locked('Use EllesmereUI font') and not Locked('Divider strength'),
    'Naowh settings cannot be prepared while its row is off')
EUIAdditionalSkinningDB.skins = nil
-- The pet bar's sliders: width, height and text size, always open; no same-width switch.
local pet = sections['PET EXPERIENCE BAR']
assert(pet and pet['Pet bar width'] and pet['Pet bar height'] and pet['Pet XP text size'], 'pet bar sliders missing')
assert(not pet['Same width as the XP bar'], 'the removed same-width switch is still offered')
assert(not Locked('Pet bar width'), 'pet bar width slider locked')
texts['Pet bar width'].set(260)
texts['Pet XP text size'].set(16)
assert(config:Get().petBarWidth == 260 and config:Get().petBarFontSize == 16, 'pet bar sliders do not save')

-- 5b. Window Border & HUD Border overrides: built from EllesmereUI's own border controls ("blizzardSkin"
-- registry), hidden while not Manual, independent between Window and HUD domains, kept across mode toggles.
T = dofile('tests/support.lua'); Setup(T)
OtherNaowhSkinDB = nil
EUIAdditionalSkinningDB = {naowh = {}}
local E = EllesmereUI
E.GetBorderTextureDropdown = function() return {solid = 'Solid', pixels = 'Pixels'}, {'solid', 'pixels'} end
E.BorderPxSliderCfg = function(spec)
    return {type = 'slider', text = spec.text, getValue = spec.getStep,
        setValue = function(v) spec.setStep(math.min(v, 4)); spec.setPx(v > 4 and (v .. 'px') or false); spec.apply() end}
end
E.BorderOffsetRowCfgs = function(spec)
    assert(spec.addonKey == 'blizzardSkin', 'offsets must use the blizzardSkin registry')
    local function Make(text, get, set) return {type = 'slider', text = text, getValue = get, setValue = function(v) set(v); spec.apply() end} end
    return Make('Border Width Offset', spec.getX, spec.setX), Make('Border Height Offset', spec.getY, spec.setY)
end
E.GetBorderDefaults = function() return 2, 2, 0, 0 end
E.GetBorderDefaultSize = function(_, tex) return tex == 'pixels' and 2 or 1 end
E.GetBorderStyleSelectDefaults = function(tex) return {r = 0.1, g = 0.2, b = 0.3}, tex == 'pixels' end
E.BorderPx = function(value) return type(value) == 'string' and tonumber(value:match('%d+')) or nil end
local styled = {}
E.ApplyBorderStyle = function(target, size, r, g, b, a, texture, offX, offY, shiftX, shiftY, key, sizeKey, _, px)
    styled[target] = {size = size, r = r, g = g, b = b, a = a, texture = texture, offX = offX, offY = offY,
        shiftX = shiftX, shiftY = shiftY, key = key, sizeKey = sizeKey, px = px}
end
optionState = CaptureOptions()
A = T.Load()
T.Fire('ADDON_LOADED', T.ADDON)
config = A.Naowh.Config
texts, _, _, sections = BuildSkinSettings(optionState, 'Naowh Forever')
local hudSec, winSec = sections['HUD BORDER'], sections['WINDOW BORDER']
local MANUAL = {'Border Style', 'Border Size', 'Border Width Offset', 'Border Height Offset', 'Shift X', 'Shift Y',
    'Border Color', 'Class Colored', 'Behind Frame'}
for _, text in ipairs(MANUAL) do
    assert(hudSec[text] and hudSec[text].hidden(), 'HUD manual option visible while Default: ' .. text)
    assert(winSec[text] and winSec[text].hidden(), 'Window manual option visible while Default: ' .. text)
end
hudSec['HUD Border'].set('manual')
assert(A.SkinBorderSetting('NaowhForever', 'hud') == 'manual' and A.SkinBorderSetting('NaowhForever', 'window') == 'default',
    'switching Naowh HUD Border to Manual altered Window Border')
assert(not hudSec['Border Style'].hidden() and winSec['Border Style'].hidden(), 'Window manual rows did not stay hidden')
assert(hudSec['Shift X'].hidden(), 'shift open on a solid style')
hudSec['Border Style'].set('pixels')
local hm = A.GetBorderConfig('NaowhForever', 'hud')
assert(hm.texture == 'pixels' and hm.thickness == 'normal' and hm.behind == true and hm.r == 0.1, 'style pick did not take its defaults')
assert(not hudSec['Shift X'].hidden(), 'shift locked on a textured style')
hudSec['Border Size'].set(6); hudSec['Border Width Offset'].set(3); hudSec['Border Height Offset'].set(-1)
hudSec['Shift X'].set(2); hudSec['Shift Y'].set(0)
hudSec['Border Color'].set(0.9, 0.8, 0.7, 0.6); hudSec['Behind Frame'].set(false)
assert(hm.thickness == 'strong' and hm.px == '6px' and hm.offX == 3 and hm.offY == -1 and hm.shiftX == 2 and hm.shiftY == nil
    and hm.r == 0.9 and hm.a == 0.6 and hm.behind == false, 'a manual value did not save')
hudSec['Class Colored'].set(true); assert(hm.classColor == true, 'class colour did not save')
hudSec['Class Colored'].set(false)
-- Resetting HUD Border clears override; setting Manual again starts cleanly unless kept via Edit.
hudSec['HUD Border'].set('default')
assert(A.SkinBorderSetting('NaowhForever', 'hud') == 'default' and hudSec['Border Style'].hidden(),
    'HUD Border Default did not clear override')
hudSec['HUD Border'].set('manual')
assert(A.SkinBorderSetting('NaowhForever', 'hud') == 'manual', 'switching back to Manual failed')

-- The renderer draws the manual border or inherits EllesmereUI Windows; Show Behind keeps the element's level.
local function Render(db)
    local T = dofile('tests/support.lua'); Setup(T)
    OtherNaowhSkinDB = nil
    EUIAdditionalSkinningDB = db
    E = EllesmereUI
    EllesmereUIDB = {blizzWinBorderTexture = 'win-tex', blizzWinBorderThickness = 'heavy', blizzWinBorderColorMode = 'custom',
        blizzWinBorderColor = {r = 0.4, g = 0.4, b = 0.4}, blizzWinBorderOpacity = 1}
    styled = {}
    E.ApplyBorderStyle = function(target, size, r, g, b, a, texture, offX, offY, shiftX, shiftY, key, sizeKey, _, px)
        styled[target] = {size = size, r = r, a = a, texture = texture, offX = offX, offY = offY, shiftX = shiftX,
            sizeKey = sizeKey, px = px}
    end
    E.BorderPx = function(value) return type(value) == 'string' and tonumber(value:match('%d+')) or nil end
    E.PP = {GetBorders = function(f) return f.ppBorder end}
    -- EllesmereUIBlizzardSkin's WSkin: RefreshBorders runs after a window border setting changes.
    local windowEngine = {RefreshBorders = function() end, RegisterWindowBorder = function() end, FFD = {}}
    E._ModuleNS = {EllesmereUIBlizzardSkin = {WSkin = windowEngine}}
    local hidden, tinted = {}, {}
    E.HideBorderStyle = function(target) styled[target] = nil; hidden[target] = true end
    E.SetBorderStyleColor = function(target, r, g, b, a) tinted[#tinted + 1] = {r = r, a = a} end
    -- The focus cast bar, its icon on the right: one hull with the style's divider between them.
    local castBar = T.Frame('Frame'); castBar.left, castBar.right = 0, 100
    castBar.icon = T.Frame('Frame', castBar); castBar.icon.shown = true; castBar.icon.centerX = 110
    NaowhForeverFocusCastBar = castBar
    local divided = {}
    E.GetBorderCompanion = function(texture, kind) return texture == 'pixels' and kind == 'sepV' and 'art' or nil end
    E.PlaceBorderDividerV = function(texture, _, near) divided[#divided + 1] = {texture = texture, near = near} end
    local naowh = Naowh()
    function naowh.Border(frame) local edge = T.Frame('Frame', frame); edge.shown = true; return {_frame = edge, SetColor = function() end} end
    NaowhForever = naowh
    local LoadedA = T.Load()
    T.Fire('ADDON_LOADED', T.ADDON)
    T.loaded.NaowhForever = true
    T.Fire('ADDON_LOADED', 'NaowhForever')
    DispatchNaowh(T)
    T.Fire('PLAYER_LOGIN'); T.Flush()
    local item = T.Frame('Button', T.Frame('Frame')); item.width, item.height = 36, 36
    local child = T.Frame('Frame', item); child.level = 9
    item.ppBorder = T.Frame('Frame', item)
    naowh.Shared.ItemBar = nil
    -- An outlined element: the generic border path.
    local edge = naowh.Border(item, naowh.THEME.line)
    T.Flush(); T.Flush()
    NaowhForeverFocusCastBar = nil
    local initial, level = styled[item], item.ppBorder.level
    -- Naowh asking its edge for the accent (an equipped set, a hovered button) tints the border.
    local accent = naowh.THEME.accent
    edge:SetColor(accent.r, accent.g, accent.b, 0.5)
    local tint = tinted[#tinted]
    assert(not initial or (tint and tint.r == accent.r and tint.a == 0.5), 'accent edge colour did not tint the border')
    EllesmereUIDB.blizzWinBorderColor.r = 0.7
    T.combat = true
    windowEngine.RefreshBorders()
    T.Flush()
    assert(styled[item] == initial, 'window border style applied in combat')
    T.combat = false
    T.Fire('PLAYER_REGEN_ENABLED')
    local hud = db.borders and db.borders.hudSkins and db.borders.hudSkins.NaowhForever
    if not (hud and hud.mode == 'manual') then
        assert(styled[item].r == 0.7 and styled[item].texture == 'win-tex',
            'EllesmereUI Windows border change did not repaint an existing border')
        EllesmereUIDB.blizzWinBorderThickness = 'thin'
        windowEngine.RefreshBorders()
        T.Flush()
        assert(styled[item].size == 1, 'EllesmereUI Windows thickness change did not update the border')
    else
        assert(styled[item] == initial, 'window border style overrode the manual border')
    end
    return initial, level, LoadedA, hidden, divided, castBar, T
end
-- The flat divider line: a colour texture somewhere in the cast bar's hull.
local function FlatDivider(frame)
    for _, region in ipairs(frame.regions or {}) do if region.color then return region end end
    for _, child in ipairs(frame.children or {}) do
        local found = FlatDivider(child)
        if found then return found end
    end
end
local manual = {borders = {hudSkins = {NaowhForever = {mode = 'manual', texture = 'pixels', thickness = 'strong', px = '6px',
    r = 0.9, g = 0.8, b = 0.7, a = 0.6, offX = 3, offY = -1, shiftX = 2, behind = false}}}}
local drawn, level, _, _, divided, _, session = Render(manual)
-- A textured style draws the cast bar divider with EllesmereUI's art, on the icon's (right) side.
local last = divided[#divided]
assert(last and last.near == true and last.texture.vertex, 'textured cast bar divider not drawn with the style art')
assert(drawn and drawn.texture == 'pixels' and drawn.size == 4 and drawn.px == 6 and drawn.r == 0.9 and drawn.a == 0.6
    and drawn.offX == 3 and drawn.offY == -1 and drawn.shiftX == 2 and drawn.sizeKey == 'strong', 'manual border not drawn as set')
assert(level == 10, 'border not raised above the element by default')
-- Naowh's divider lines are tinted with the HUD border's colour (12 % over the panel by default).
local lineTheme = NaowhForever.THEME
for channel, value in pairs({r = 0.9, g = 0.8, b = 0.7}) do
    local base = lineTheme.bg[channel]
    assert(math.abs(lineTheme.line[channel] - (base + (value - base) * 0.12)) < 0.001, 'divider lines ignore the HUD border colour')
end
-- A protected element first met in combat gets its border when combat ends.
local lateDrawn = {}
EllesmereUI.ApplyBorderStyle = function(target) lateDrawn[target] = true end
local secureItem = session.Frame('Button', session.Frame('Frame')); secureItem.width, secureItem.height, secureItem.protected = 36, 36, true
session.combat = true
NaowhForever.Border(secureItem, lineTheme.line); session.Flush()
assert(not next(lateDrawn), 'a protected element was bordered in combat')
session.combat = false
session.Fire('PLAYER_REGEN_ENABLED'); session.Flush()
local secureHost
for _, child in ipairs(secureItem.children) do if lateDrawn[child] then secureHost = child end end
assert(secureHost, 'a protected element first met in combat got no border afterwards')
manual.borders.hudSkins.NaowhForever.behind = true
drawn, level = Render(manual)
assert(level ~= 10, 'Show Behind still raised the border above the content')
local castBar
drawn, _, _, _, divided, castBar = Render({})
assert(drawn and drawn.texture == 'win-tex' and drawn.size == 3, 'default mode does not inherit EllesmereUI Windows border')
assert(#divided == 0 and FlatDivider(castBar), 'a style without divider art did not get a flat divider')
-- A manual border of no thickness removes EllesmereUI's border instead of drawing one.
local _, _, _, hidden = Render({borders = {hudSkins = {NaowhForever = {mode = 'manual', thickness = 'none'}}}})
assert(next(hidden) ~= nil, 'a border of no thickness left the old border in place')

-- 6. In-game issues A-D (Phase 3), on mirrors of the real frames.
T = dofile('tests/support.lua'); Setup(T)
T.enabled.NaowhForever = true -- installed and enabled before it loads, as in game
EUIAdditionalSkinningDB = nil
local applied = {}
EllesmereUI.ApplyBorderStyle = function(target) applied[target] = (applied[target] or 0) + 1 end
local shellCalls = {}
local WSkin = {Shell = function() end, GetFFD = function() return {} end}
EllesmereUI._ModuleNS = {EllesmereUIBlizzardSkin = {WSkin = WSkin}}
original = Naowh()
local BORDER = original.Shared.Style.BORDER_RGB
original.Border = function(frame, color)
    local edge = T.Frame('Frame', frame); edge.shown = true
    return {_frame = edge, SetColor = function() end}
end
original.Shared.Parts = {
    HudBackdrop = function(frame) return {frame = frame, border = original.Border(frame, BORDER)} end,
    Backdrop = function(frame) return setmetatable({frame = frame, gradient = T.Texture(frame)}, {__index = {Paint = function() end}}) end,
}
NaowhForever = original
A = T.Load()
T.Fire('ADDON_LOADED', T.ADDON)
T.loaded.NaowhForever = true
T.Fire('ADDON_LOADED', 'NaowhForever')
T.loaded.EllesmereUIBlizzardSkin = true
T.Fire('PLAYER_LOGIN'); T.Flush()
T.registered[T.PREFIX .. 'Naowh Forever'](T.S); T.Flush()

-- The public divider companion used by DBM creates one texture, reuses the resolved global style,
-- and only rewrites anchors when its requested icon side actually changes.
local divider = T.Frame('Frame'); divider:SetSize(20, 20)
assert(A.ApplyConfiguredDividerV(divider, false), 'configured divider helper rejected a valid frame')
local dividerTexture = divider.regions[1]
assert(#divider.regions == 1 and dividerTexture.points[1][3] == 'TOPRIGHT', 'left-icon divider is on the wrong edge')
local dividerPoints = #dividerTexture.points
assert(A.ApplyConfiguredDividerV(divider, false) and #divider.regions == 1 and #dividerTexture.points == dividerPoints,
    'unchanged configured divider was recreated or reanchored')
assert(A.ApplyConfiguredDividerV(divider, true) and #divider.regions == 1
    and dividerTexture.points[1][3] == 'TOPLEFT', 'right-icon divider was not reoriented in place')

local horizontal = T.Frame('Frame'); horizontal:SetSize(100, 8)
assert(A.ApplyConfiguredDividerH(horizontal, true), 'horizontal divider helper rejected a valid frame')
local horizontalTexture = horizontal.regions[1]
assert(#horizontal.regions == 1 and horizontalTexture.points[1][3] == 'TOPLEFT',
    'health/power divider was not placed on the requested top edge')
local horizontalPoints = #horizontalTexture.points
assert(A.ApplyConfiguredDividerH(horizontal, true) and #horizontal.regions == 1
    and #horizontalTexture.points == horizontalPoints, 'unchanged horizontal divider was recreated or reanchored')
assert(A.ApplyConfiguredDividerH(horizontal, false) and horizontalTexture.points[1][3] == 'BOTTOMLEFT',
    'horizontal divider was not reoriented in place')

-- A: a large HUD element on UIParent (Restock: five lines, transparent "none" background) is a
-- HUD element, never a window: no shell (no background), but it keeps its HUD border.
local restock = T.Frame('Frame', nil, 'NaowhForeverRestock'); restock.width, restock.height = 220, 130
original.Shared.Parts.HudBackdrop(restock)
T.Flush()
for _, child in ipairs(restock.children) do assert(not child.skin.Shell, 'A: HUD element got a window shell') end
assert(applied[restock] == 1, 'A: HUD element lost its border')

-- B: a HUD card that clips its children (the waypoint's Quest Objectives card) gets its border on
-- an unclipped host beside it, one frame after the factory, so the module's SetClipsChildren counts.
local pin = T.Frame('Frame')
local objectives = T.Frame('Frame', pin); objectives.width, objectives.height = 240, 40
function objectives:DoesClipChildren() return self.clips end
original.Shared.Parts.HudBackdrop(objectives)
objectives.clips = true
T.Flush()
assert(not applied[objectives], 'B: border drawn inside a clipping frame')
local host
for _, child in ipairs(pin.children) do if applied[child] then host = child end end
assert(host and host.all == objectives, 'B: no unclipped host beside the clipping card')
objectives:Hide(); assert(not host.shown, 'B: host does not hide with its card')
objectives:Show(); assert(host.shown, 'B: host does not show with its card')
T.Refresh = nil

-- Stock loot surfaces belong to the window engine even without a native border registry.
local roll = T.Frame('Frame', nil, 'GroupLootFrame1')
local toast = T.Frame('Frame')
WSkin.Shell('lootroll', roll, {noTopBar = true})
WSkin.Shell('loottoast', toast, {noTopBar = true})
T.Flush()
assert(#roll.children == 0 and #toast.children == 0, 'stock loot window received a fallback border')

-- Native EllesmereUI 10 window chrome owns the edge even when a native color/texture
-- has not been selected. An explicitly borderless shell is also intentional.
T = dofile('tests/support.lua'); Setup(T)
local nativeFFD, customEdges = {}, {}
local function NativeShell(_, frame, opts)
    local data = {}
    nativeFFD[frame] = data
    if opts and opts.noTopBar == false then
        data.topBar = T.Texture(frame, 'BACKGROUND')
        data.topBar:SetHeight(25)
    end
    if opts and opts.bottomBar then
        data.bottomBar = T.Texture(frame, 'BACKGROUND')
        data.bottomBar:SetHeight(opts.bottomBar)
    end
    if opts and opts.noBorder then return end
    local host = T.Frame('Frame', frame)
    data.atlasBorderFrame = host
    nativeFFD[host] = {windowBorderBody = frame}
end
EllesmereUI._ModuleNS = {
    EllesmereUIBlizzardSkin = {WSkin = {
        Shell = NativeShell, RegisterWindowBorder = function() end, FFD = nativeFFD,
    }},
    EllesmereUIFriends = {FR_ChromeShell = function() return false end},
}
local friends = T.Frame('Frame', UIParent, 'FriendsFrame'); friends:SetSize(300, 240)
T.loaded.EllesmereUIFriends = true
EllesmereUI.ApplyBorderStyle = function(frame) customEdges[frame] = true end
original = Naowh()
original.Shared.Parts = {}
original.Shared.Style.WINDOW_HEADER = 52
original.Shared.Style.WINDOW_FOOTER = 20
CreateColor = function(r, g, b, a)
    return {GetRGBA = function() return r, g, b, a end}
end
local backdropClass = {Paint = function(self, alpha)
    self.bottom = CreateColor(0, 0, 0, alpha)
    for _, texture in ipairs(self.cardTextures) do
        local color = texture.color
        texture:SetColorTexture(color.r, color.g, color.b, texture.alpha * alpha)
        -- Real textures keep SetColorTexture values outside arbitrary Lua fields.
        texture.painted = texture.color
        texture.color = color
    end
end}
backdropClass.__index = backdropClass
function backdropClass.Card(self)
    local fill = T.Texture(self.frame, 'BACKGROUND')
    local edge = T.Texture(self.frame, 'BORDER')
    fill.color, fill.alpha = {r = 1, g = 1, b = 1}, 0.035
    edge.color, edge.alpha = {r = 0, g = 0, b = 0}, 0.7
    self.cardTextures[#self.cardTextures + 1] = fill
    self.cardTextures[#self.cardTextures + 1] = edge
    return {fill, edge}
end
function original.Shared.Parts.Backdrop(frame)
    return setmetatable({frame = frame, gradient = T.Texture(frame), cardTextures = {}}, backdropClass)
end
function original.Shared.Parts.WindowEdge(frame, fill)
    local mask = T.Texture(frame, 'BACKGROUND', 'MaskTexture')
    fill:AddMaskTexture(mask)
    local host = T.Frame('Frame', frame)
    return {window = frame, fill = fill, _frame = host, mask = mask, line = T.Texture(host), shadow = T.Texture(host)}
end
function original.Shared.Parts.SearchBox(parent, _, onSearch)
    local box = T.Frame('EditBox', parent)
    box.fill = T.Texture(box, 'BACKGROUND')
    box.icon = T.Texture(box, 'ARTWORK')
    box.border = {_frame = T.Frame('Frame', box)}
    box:SetScript('OnTextChanged', onSearch)
    return box
end
function original.Button(parent, text, _, _, action)
    local btn = T.Frame('Button', parent)
    btn._border = {_frame = T.Frame('Frame', btn)}
    btn.label = btn:CreateFontString()
    btn.label:SetText(text)
    btn:SetScript('OnClick', action)
    return btn
end
function original.Shared.Parts.PaintTabs(bar, key)
    bar.shown = key
    for _, tab in ipairs(bar.buttons) do tab.fill:SetAlpha(1) end
end
function original.AccentBorder(button)
    button._rest = original.THEME.accent
    return button
end
function original.NewEditBox(parent)
    local box = T.Frame('EditBox', parent)
    box.fill = T.Texture(box, 'BACKGROUND')
    box.icon = T.Texture(box, 'ARTWORK')
    box.border = {_frame = T.Frame('Frame', box)}
    return box
end
function original.Font(parent, size, flags, color)
    local label = T.FontString(parent)
    local tone = color or original.THEME.fg
    label:SetTextColor(tone.r, tone.g, tone.b, 1)
    return label
end
function original.Solid(frame, layer, color, alpha)
    local fill = T.Texture(frame, layer)
    fill:SetColorTexture(color.r, color.g, color.b, alpha)
    return fill
end
function original.Border(frame)
    return {_frame = T.Frame('Frame', frame), SetColor = function() end}
end
original.UI = {BuildDropdownControl = function(parent)
    local button = T.Frame('Button', parent)
    button._originalEdge = original.Border(button)
    button:SetScript('OnMouseDown', function(self) self.menuOpened = true end)
    return button, button:CreateFontString()
end}
NaowhForever = original
T.enabled.NaowhForever = true
A = T.Load()
T.Fire('ADDON_LOADED', T.ADDON)
T.loaded.NaowhForever = true
T.Fire('ADDON_LOADED', 'NaowhForever')
T.Fire('PLAYER_LOGIN'); T.Flush()
local engine = EllesmereUI._ModuleNS.EllesmereUIBlizzardSkin.WSkin
local borderCalls = 0
engine.AtlasBorder = function(frame)
    borderCalls = borderCalls + 1
    NativeShell(nil, frame)
end
local hostShell = T.S.Shell
T.S.apiVersion = 4
local liveAccent, livePanel = 0.25, 0.06
T.S.GetAccentColor = function() return liveAccent, 0.55, 0.75 end
T.S.GetPanelColor = function() return livePanel, livePanel, livePanel, 1 end
T.S.GetFont = function() return 'registered-font', '' end
T.S.Shell = function(frame, opts)
    hostShell(frame, opts)
    engine.Shell('tp:Naowh Forever', frame, opts)
    frame.nativeBackground = T.Texture(frame, 'BACKGROUND')
    frame.nativeTint = T.Texture(frame, 'BACKGROUND')
    frame.nativeModern = T.Texture(frame, 'BACKGROUND')
    local data = nativeFFD[frame]
    data.bg, data.modernBg = frame.nativeBackground, frame.nativeModern
end
T.S.Button = function(btn) btn.nativeButton = true end
T.S.CloseButton = function(btn) btn.nativeClose = true end
T.S.Tab = function(tab)
    assert(tab.Text == tab.text, "EllesmereUI cannot read Naowh's dynamic tab label")
    tab.nativeTab = (tab.nativeTab or 0) + 1
end
T.S.SetTabSelection = function(tab, selected) tab.nativeSelected = selected end
T.S.Dropdown = function(btn) btn.nativeDropdown = true end
T.S.ApplyBarFill = function(bar) bar.nativeBar = true end
T.S.EditBox = function(box)
    box.nativeEdit = true
    box.icon:SetAlpha(0)
    box.fill:SetAlpha(0)
end
T.registered[T.PREFIX .. 'Naowh Forever'](T.S)

for _, key in ipairs({'charsheet', 'merchant', 'quest', 'worldmap', 'lootroll', 'loottoast', 'tp:Attune'}) do
    local frame = T.Frame('Frame', UIParent)
    frame:SetSize(300, 240)
    engine.Shell(key, frame)
    T.Flush()
    assert(#frame.children == 1 and A.NativeWindowBorder(frame):IsShown(),
        key .. ' lost its native EllesmereUI border or got a second one')
end
local borderless = T.Frame('Frame', UIParent); borderless:SetSize(300, 240)
engine.Shell('charsheet', borderless, {noBorder = true}); T.Flush()
assert(#borderless.children == 0, 'native borderless shell was given a fallback border')
assert(#friends.children == 0, 'native Friends chrome was given a fallback border')

local nativeWindow = T.Frame('Frame', UIParent); nativeWindow:SetSize(300, 240)
local nativeBackdrop = original.Shared.Parts.Backdrop(nativeWindow)
nativeWindow.backdrop = nativeBackdrop
backdropClass.Paint(nativeBackdrop, 0.6)
local edge = original.Shared.Parts.WindowEdge(nativeWindow, nativeBackdrop.gradient)
T.Flush()
local function BackdropHost(frame)
    for _, child in ipairs(frame.children) do
        if child.nativeBackground then return child end
    end
end
local backgroundHost = BackdropHost(nativeWindow)
assert(#nativeWindow.children == 2 and nativeWindow.children[1] == edge._frame and not customEdges[nativeWindow],
    'Naowh window acquired a second border')
assert(backgroundHost and A.OwnFrames[backgroundHost] and backgroundHost.skin.Shell.noBorder
    and backgroundHost.skin.Shell.noTopBar and #nativeWindow.regions == 2 and nativeBackdrop.gradient:GetAlpha() == 0,
    'Naowh did not replace its custom gradient with one native shell')
for _, layer in ipairs({backgroundHost.nativeBackground, backgroundHost.nativeTint, backgroundHost.nativeModern}) do
    assert(layer:GetMaskTexture(1) == edge.mask, 'A native shell layer lost the Naowh corner mask')
end
assert(backgroundHost.nativeBackground.desaturated and backgroundHost.nativeBackground.vertex[1] == 1
    and backgroundHost.nativeBackground.vertex[3] == 0.87 and not backgroundHost.nativeModern.desaturated,
    'native backdrop was not neutralized or the custom Modern fill changed')
assert(backgroundHost:GetAlpha() == 0.6, 'native opacity was not captured')
for _ = 1, 3 do backdropClass.Paint(nativeBackdrop, 0.4) end
assert(#nativeWindow.children == 2 and backgroundHost:GetAlpha() == 0.4,
    'opacity changes did not repaint the same native shell')
nativeWindow:SetFrameLevel(12)
assert(backgroundHost:GetFrameLevel() == 12, 'native shell did not follow its window level')
assert(original.UIFontPath() == 'registered-font', 'Naowh did not use the public facade font')

assert(borderCalls == 0, 'native border leaked outside the Junk List')
local junk = T.Frame('Frame', UIParent)
junk.positionKey = 'scrapListWindow'
junk.backdrop = original.Shared.Parts.Backdrop(junk)
backdropClass.Paint(junk.backdrop, 0.6)
local junkEdge = original.Shared.Parts.WindowEdge(junk, junk.backdrop.gradient)
backdropClass.Paint(junk.backdrop, 0.5)
assert(borderCalls == 1 and A.NativeWindowBorder(junk)
    and junkEdge.line:GetAlpha() == 0 and junkEdge.shadow:GetAlpha() == 0,
    'Junk List did not get one native border')
local junkShell = nativeFFD[BackdropHost(junk)]
assert(junkShell.bg:GetMaskTexture(1) == junkEdge.mask, 'Junk List lost its mask')
assert(junkShell.topBar:GetHeight() == 52 and junkShell.bottomBar:GetHeight() == 20,
    'Junk List bars did not fit the header and footer')
assert(junkShell.topBar.color[4] == 0.72 and junkShell.bottomBar.color[4] == 0.88,
    'Native bars did not keep their respective contrasts')
for _, bar in ipairs({junkShell.topBar, junkShell.bottomBar}) do
    assert(bar.color[1] == 0 and bar.color[2] == 0 and bar.color[3] == 0
        and bar:GetMaskTexture(1) == junkEdge.mask, 'Naowh window bar is not black or masked')
end
local junkCard = junk.backdrop:Card()
junk.backdrop:Paint(0.5)
assert(junkCard[1].painted[1] == 0 and junkCard[1].painted[4] == 0.05 and junkCard[2].painted[4] == 0.09,
    'Junk List retained its bright card overlay or lost the window opacity')
local untouchedCard = nativeBackdrop:Card()
nativeBackdrop:Paint(1)
assert(untouchedCard[1].painted[1] == 1, 'card treatment leaked outside the selected windows')
local training = T.Frame('Frame', UIParent)
training.positionKey = 'trainingWindow'
training.backdrop = original.Shared.Parts.Backdrop(training)
original.Shared.Parts.WindowEdge(training, training.backdrop.gradient)
local trainingCard = training.backdrop:Card()
training.backdrop:Paint(1)
local trainingShell = nativeFFD[BackdropHost(training)]
assert(trainingCard[1].painted[4] == 0.10 and trainingShell.bottomBar:GetHeight() == 20,
    'Training Planner missed the quiet cards or the black footer')
local trainingAction = original.Button(training, 'Skip')
local trainingToggle = original.Button(training, 'Hide Learned')
assert(trainingAction.nativeButton and not trainingToggle.nativeButton,
    'Training button styling changed its stateful toggle')


local heading = original.Font(junk, 14, nil, original.THEME.accent)
local stateText = original.Font(junk, 14, nil, original.THEME.accent)
stateText:SetTextColor(0, 1, 0, 0.8)
local qualityText = original.Font(junk, 14, nil, {r = 0.1, g = 0.9, b = 0.2})
local windowFill = original.Solid(junk, 'BACKGROUND', original.THEME.panel, 0.7)
local stateFill = original.Solid(junk, 'BACKGROUND', original.THEME.panel, 0.7)
stateFill:SetColorTexture(0.7, 0.1, 0.1, 0.3)
liveAccent, livePanel = 0.75, 0.12
for _, callback in ipairs(T.looks) do callback() end
assert(heading:GetTextColor() == 0.75 and original.THEME.accent.r == 0.75
    and stateText:GetTextColor() == 0 and qualityText:GetTextColor() == 0.1,
    'theme refresh missed a managed label or overrode state and quality colors')
assert(windowFill.color[1] == 0.12 and windowFill.color[4] == 0.7
    and stateFill.color[1] == 0.7 and stateFill.color[4] == 0.3,
    'theme refresh missed a managed fill or overrode a state fill')
local searchRan, clearRan = false, false
local search = original.Shared.Parts.SearchBox(junk, 'Search', function() searchRan = true end)
local clear = original.Button(junk, 'Clear All', 100, 24, function() clearRan = true end)
local close = original.Button(junk, 'x', 24, 24, function() end)
assert(search.nativeEdit and search.icon:GetAlpha() == 1 and search.fill:GetAlpha() == 0
    and search.border._frame:GetAlpha() == 0, 'Junk List search lost its native fill or glyph')
search:GetScript('OnEditFocusGained')()
assert(search.border._frame:GetAlpha() == 1, 'Junk List search lost its focus border')
search:GetScript('OnEditFocusLost')()
assert(search.border._frame:GetAlpha() == 0, 'Junk List search focus border stayed visible')
assert(clear.nativeButton and not close.nativeButton and close.nativeClose and close.label:GetAlpha() == 0
    and clear._border._frame:GetAlpha() == 0 and close._border._frame:GetAlpha() == 0,
    'Junk List buttons did not use native controls')
-- Naowh's buttons follow its own Button Style: EllesmereUI windows by default (whatever the main
-- page's default), Game Menu live once chosen for it.
local function MenuInset(button)
    for _, child in ipairs(button.children or {}) do if child.bg and A.OwnFrames[child] then return child end end
end
local applyBorder = EllesmereUI._applyBlizzardConfiguredBorder
EllesmereUI._applyBlizzardConfiguredBorder = function() end
A.RefreshButtonStyle('NaowhForever')
assert(A.ButtonStyle('NaowhForever') == 'window' and not MenuInset(clear), 'Naowh buttons not EllesmereUI windows by default')
EUIAdditionalSkinningDB.buttonStyles = {NaowhForever = 'gamemenu'}
A.RefreshButtonStyle('NaowhForever')
assert(MenuInset(clear) and MenuInset(clear).shown and not MenuInset(close), 'Naowh Button Style Game Menu not applied to its buttons')
EUIAdditionalSkinningDB.buttonStyles = nil
A.RefreshButtonStyle('NaowhForever')
assert(not MenuInset(clear).shown, 'Naowh buttons did not go back to EllesmereUI windows')
EllesmereUI._applyBlizzardConfiguredBorder = applyBorder
-- PvP and Raid aura icons: NaowhForever_Combat loading after the integration hooks their factories.
original.PvP = {Icon = {New = function() return {} end}}
T.loaded.NaowhForever_Combat = true
T.Fire('ADDON_LOADED', 'NaowhForever_Combat')
assert(next(A.Naowh.Auras.hooked), 'PvP aura icons not hooked once NaowhForever_Combat loaded')
original.PvP = nil
search:GetScript('OnTextChanged')()
clear:GetScript('OnClick')()
assert(searchRan and clearRan, 'Junk List actions changed')
local otherSearch = original.Shared.Parts.SearchBox(nativeWindow, 'Search')
local otherButton = original.Button(nativeWindow, 'Clear All')
assert(not otherSearch.nativeEdit and not otherButton.nativeButton, 'Junk List controls leaked to other windows')
T.combat = true
local combatButton = original.Button(junk, 'Clear All')
assert(not combatButton.nativeButton, 'Junk List control was styled during combat')
T.combat = false
T.Fire('PLAYER_REGEN_ENABLED')
assert(combatButton.nativeButton, 'Junk List control was not styled after combat')

local market = T.Frame('Frame', UIParent)
market.positionKey = 'marketWindow'
market.backdrop = original.Shared.Parts.Backdrop(market)
backdropClass.Paint(market.backdrop, 1)
original.Shared.Parts.WindowEdge(market, market.backdrop.gradient)
assert(A.NativeWindowBorder(market), 'Market outer chrome still uses the stock edge')
local pane = T.Frame('Frame', market)
local marketSearch = original.Shared.Parts.SearchBox(pane, 'Search')
assert(marketSearch.nativeEdit, 'Market search inside a nested pane missed the skin')
original.Market = {Style = {PANEL_FILL = 0.025}, Tabs = {Build = function(parent) return T.Frame('Frame', parent) end}}
T.Fire('ADDON_LOADED', 'NaowhForever_Market')
local dock = T.Frame('Frame', UIParent)
original.Market.Tabs.Build(dock)
assert(original.Shared.Parts.SearchBox(dock, 'Search').nativeEdit, 'Market dock was not registered')
local fill = original.Solid(pane, 'BACKGROUND', original.THEME.fg, original.Market.Style.PANEL_FILL)
local paneEdge = original.Border(pane, original.Shared.Style.BORDER_RGB)
assert(fill.color[1] == 0 and fill.color[4] == 0.10 and paneEdge._frame:GetAlpha() == 0,
    'Market results pane did not get a single, quiet wash')
local category, categoryLabel = original.UI.BuildDropdownControl(pane)
assert(category.nativeDropdown and categoryLabel and category._originalEdge._frame:GetAlpha() == 0,
    'Market dropdown did not get its native face')
category:GetScript('OnMouseDown')(category)
assert(category.menuOpened, 'Market dropdown no longer opens')
local function MarketTab(bar, key)
    local tab = T.Frame('Button', bar)
    tab.text, tab.fill, tab.mark = tab:CreateFontString(), T.Texture(tab), T.Texture(tab)
    tab.border = {_frame = T.Frame('Frame', tab)}
    tab.key = key
    return tab
end
local tabbar = T.Frame('Frame', pane)
local buy, sell = MarketTab(tabbar, 'buy'), MarketTab(tabbar, 'sell')
tabbar.buttons = {buy, sell}
original.Shared.Parts.PaintTabs(tabbar, 'buy')
assert(buy.nativeSelected and not sell.nativeSelected and buy.nativeTab == 1
    and buy.fill:GetAlpha() == 0 and buy.text:GetAlpha() == 0, 'Market selected tab did not use native visuals')
original.Shared.Parts.PaintTabs(tabbar, 'sell')
assert(not buy.nativeSelected and sell.nativeSelected and sell.nativeTab == 1
    and sell.fill:GetAlpha() == 0, 'Market pooled tabs duplicated chrome or retained stale selection')
local duration = T.Frame('Frame', pane)
duration.asButtons = true
duration.buttons = {MarketTab(duration, 'short')}
original.Shared.Parts.PaintTabs(duration, 'short')
assert(not duration.buttons[1].nativeTab, 'Sell duration buttons were treated as navigation tabs')

local professions = T.Frame('Frame', UIParent, 'NaowhForeverProfessions')
professions:SetSize(450, 450)
professions.rank = T.Frame('StatusBar', professions)
professions.search = original.Shared.Parts.SearchBox(professions, 'Search')
professions.list = T.Frame('Frame', professions)
professions.detail = T.Frame('Frame', professions)
local decorativeGold = {r = 1, g = 0.82, b = 0}
original.Professions = {Style = {GOLD_RGB = decorativeGold}}
local reagentLabel = original.Font(professions.detail, 12, nil, decorativeGold)
local otherGold = original.Font(professions, 12, nil, decorativeGold)
assert(reagentLabel:GetTextColor() == original.THEME.muted.r and otherGold:GetTextColor() == 1,
    'Profession styling missed decorative labels or affected other gold text')
local recipe = T.Frame('Button', professions.list)
local headerFill = original.Solid(recipe, 'BACKGROUND', original.THEME.line, 1)
local selectedFill = original.Solid(recipe, 'BACKGROUND', original.THEME.accent, 0.3)
assert(headerFill.color[1] == livePanel and headerFill.color[4] == 0.65
    and selectedFill.color[1] == liveAccent and selectedFill.color[4] == 0.16,
    'Professions recipe rows missed the theme-derived fills')
selectedFill:Hide()
livePanel, liveAccent = 0.09, 0.65
for _, callback in ipairs(T.looks) do callback() end
assert(headerFill.color[1] == livePanel and selectedFill.color[1] == liveAccent and not selectedFill:IsVisible(),
    'theme refresh missed pooled row colors or changed selection visibility')
local craftRan = false
local create = original.Button(professions.detail, 'Create', 100, 24, function() craftRan = true end)
local shoppingRow = T.Frame('Frame', professions.detail)
local quantity = original.NewEditBox(shoppingRow)
local add = original.Button(shoppingRow, 'Add to List', 100, 24, function() end)
assert(create.nativeButton and add.nativeButton and quantity.nativeEdit
    and create._border._frame:GetAlpha() == 0, 'nested Professions controls missed native styling')
create:GetScript('OnClick')()
assert(craftRan, 'Professions lost its craft callback')
professions.book = T.Frame('Frame', professions)
local card = T.Frame('Frame', professions.book)
card.fill = T.Texture(card, 'BACKGROUND')
card.border = original.Border(card, original.Shared.Style.BORDER_RGB)
card.bar = T.Frame('StatusBar', card)
professions.book.cards = {card}
original.Border(professions, original.Shared.Style.BORDER_RGB)
T.Flush()
assert(professions.rank.nativeBar and professions.search.nativeEdit and card.bar.nativeBar
    and card.skin.Panel.noBg and card.fill.color[4] == 0.10
    and card.border._frame:GetAlpha() == 0, 'Profession cards did not get a single, light wash')
local professionShell
for _, child in ipairs(professions.children) do
    if nativeFFD[child] and nativeFFD[child].topBar then professionShell = nativeFFD[child] end
end
assert(professionShell and professionShell.topBar:GetHeight() >= 31 and professionShell.topBar:GetHeight() < 40,
    'Professions title strip does not clear the logo and title buttons before the content starts')
_G.NaowhForeverProfessions = nil

local settings = T.Frame('Frame', UIParent)
local solid = T.Texture(settings, 'BACKGROUND')
local settingsEdge = original.Shared.Parts.WindowEdge(settings, solid)
local settingsHeader = T.Frame('Frame', settings)
local settingsClose = original.Button(settingsHeader, 'X', 26, 26, function(self) self.closed = true end)
settingsClose:GetScript('OnClick')(settingsClose)
assert(A.NativeWindowBorder(settings) and settingsEdge.line:GetAlpha() == 0 and settingsClose.nativeClose
    and settingsClose.closed, 'Naowh settings missed native chrome or lost the close handler')
local settingsShell = nativeFFD[BackdropHost(settings)]
assert(settingsShell.topBar:GetHeight() == 76 and not settingsShell.bottomBar, 'Module settings bars use the wrong layout')
local mainSettings = T.Frame('Frame', UIParent, 'NaowhForeverOptions')
original.Shared.Parts.WindowEdge(mainSettings, T.Texture(mainSettings, 'BACKGROUND'))
assert(nativeFFD[BackdropHost(mainSettings)].topBar:GetHeight() == 64, 'Main settings header has the wrong height')
engine.ButtonBorderColor = function(button, r, g, b)
    button.nativeAccent = {r, g, b}
end
local home = T.Frame('Frame', mainSettings)
local launchCount = 0
local open = original.Button(home, 'Open', 90, 24, function() launchCount = launchCount + 1 end)
local reload = original.Button(home, 'Reload UI', 90, 24, function() launchCount = launchCount + 1 end)
local editor = original.Button(home, 'HUD Editor', 90, 24, function() end)
assert(open.nativeButton and reload.nativeButton and not editor.nativeButton,
    'Home actions missed the native button or restyled the HUD Editor')
open:GetScript('OnClick')()
reload:GetScript('OnClick')()
assert(launchCount == 2, 'Home buttons lost their original actions')
original.AccentBorder(reload)
assert(reload.nativeAccent[1] == liveAccent and reload._border._frame:GetAlpha() == 0,
    'Reload Required did not keep its accent on the native border')
_G.NaowhForeverOptions = nil
local settingsTabs = T.Frame('Frame', settings)
settingsTabs.plain = true
settingsTabs.buttons = {MarketTab(settingsTabs, 'settings')}
original.Shared.Parts.PaintTabs(settingsTabs, 'settings')
assert(not settingsTabs.buttons[1].nativeTab, 'Native window tabs leaked into Naowh settings')

local combatWindow = T.Frame('Frame', UIParent)
local combatBackdrop = original.Shared.Parts.Backdrop(combatWindow)
T.combat = true
original.Shared.Parts.WindowEdge(combatWindow, combatBackdrop.gradient)
assert(#combatWindow.regions == 2 and combatBackdrop.gradient:GetAlpha() == 1,
    'backdrop changed while in combat')
backdropClass.Paint(combatBackdrop, 0.85)
assert(not BackdropHost(combatWindow), 'combat repaint installed a native shell')
T.combat = false
T.Fire('PLAYER_REGEN_ENABLED')
assert(#combatWindow.regions == 2 and BackdropHost(combatWindow):GetAlpha() == 0.85,
    'leaving combat failed to apply the native backdrop with the latest opacity')


local legacyWindow = T.Frame('Frame', UIParent); legacyWindow:SetSize(300, 240)
local legacyBackdrop = original.Shared.Parts.Backdrop(legacyWindow)
backdropClass.Paint(legacyBackdrop, 1)
T.Flush()
local host = legacyWindow.children[1]
assert(host and host.skin.Shell and A.NativeWindowBorder(host) and A.OwnFrames[A.NativeWindowBorder(host)]
    and not customEdges[legacyWindow], 'replacement Naowh shell did not inherit the native EllesmereUI border')

-- 7. Keep bag borders independent. Never decorate a Blizzard window or Friends.
local function BagCase(db, combat)
    local T = dofile('tests/support.lua'); Setup(T)
    EUIAdditionalSkinningDB = db
    NaowhForever = nil
    local styled = {}
    EllesmereUI.ApplyBorderStyle = function(target) styled[target] = true end
    local shell = function() end
    local engine = {Shell = shell}
    EllesmereUI._ModuleNS = {EllesmereUIBlizzardSkin = {WSkin = engine}}
    T.Load('Skins/EllesmereUIBags.lua') -- the bag borders live in their own file
    T.Fire('ADDON_LOADED', T.ADDON)
    T.Fire('PLAYER_LOGIN'); T.Flush()
    local bag = T.Frame('Frame', UIParent, 'EUI_MainBagFrame')
    local reagent = T.Frame('Frame', UIParent, 'EUI_ReagentBagFrame')
    local bank = T.Frame('Frame', UIParent, 'EUI_BankFrame')
    local character = T.Frame('Frame', UIParent, 'CharacterFrame')
    local friends = T.Frame('Frame', UIParent, 'FriendsFrame')
    T.combat = combat
    T.loaded.EllesmereUIBags = true
    T.Fire('ADDON_LOADED', 'EllesmereUIBags')
    assert(engine.Shell == shell and #character.children == 0 and #friends.children == 0,
        'stock EllesmereUI/Blizzard chrome is still observed')
    if combat then
        assert(#bag.children == 0, 'bag border created during combat')
        T.combat = false
        T.Fire('PLAYER_REGEN_ENABLED')
    end
    local on = not (db and (db.euiBags == false or db.disabled))
    for _, frame in ipairs({bag, reagent, bank}) do
        assert(#frame.children == (on and 1 or 0) and (not on or styled[frame.children[1]]),
            'bag toggle or deferred decoration did not apply')
    end
    _G.EUI_MainBagFrame, _G.EUI_ReagentBagFrame, _G.EUI_BankFrame = nil, nil, nil
end
BagCase(nil, false)
BagCase({skins = {NaowhForever = false}}, true)
BagCase({euiBags = false}, false)
BagCase({disabled = true}, false)

-- The toggles live on the Skins page, not the Naowh Forever page.
T = dofile('tests/support.lua'); Setup(T)
EUIAdditionalSkinningDB = {}
local modulesSpec, built = nil, {}
EllesmereUI.RegisterPlugin = function(_, spec) modulesSpec = spec.modules end
EllesmereUI.Widgets = {SectionHeader = function() return nil, 30 end, Spacer = function() return nil, 10 end,
    DualRow = function(_, _, _, left, right) built[#built + 1] = left; built[#built + 1] = right; return nil, 40 end}
A = T.Load()
local function Texts(key)
    built = {}
    for _, module in ipairs(modulesSpec) do if module.key == key then module.buildPage(key, {}, -10) end end
    local texts = {}
    for _, row in ipairs(built) do if row.text then texts[row.text] = row end end
    return texts
end
local skinsPage, naowhPage = Texts('Skins'), Texts('NaowhForever')
assert(not skinsPage['Border EllesmereUI windows'] and skinsPage['Border EllesmereUI bags']
    and not A.SlashCommands.euiwindows and A.SlashCommands.euibags, 'wrong EllesmereUI controls on the Skins page')
assert(next(naowhPage) == nil, 'obsolete Naowh settings page is still registered')
EUIAdditionalSkinningDB.skins = {NaowhForever = false}
local bags = skinsPage['Border EllesmereUI bags']
assert(not bags.disabled() and bags.getValue(), 'bag toggle locked by the Naowh row')
bags.setValue(false)
assert(EUIAdditionalSkinningDB.euiBags == false and not bags.getValue(), 'EllesmereUI bag toggle does not save')

-- /easnf (which replaced /nfeui): the status names the border mode; edge <n> sets a solid manual
-- border at that size step.
T = dofile('tests/support.lua'); Setup(T)
OtherNaowhSkinDB = nil
EUIAdditionalSkinningDB = {}
A = T.Load()
T.Fire('ADDON_LOADED', T.ADDON)
T.Fire('PLAYER_LOGIN')
local function Chat(command)
    T.chat = {}; SlashCmdList.EASNF(command); return table.concat(T.chat, '\n')
end
assert(Chat(''):find('window border default (EllesmereUI Windows)', 1, true)
    and Chat(''):find('HUD border default (EllesmereUI Windows)', 1, true),
    'status does not name the inherited window and HUD border sources')
-- /easnf debug and debug all run to the end: the status lines, then the frame list.
local debugReply = Chat('debug')
assert(debugReply:find('EllesmereUI bag borders: on', 1, true) and debugReply:find('/easnf debug all', 1, true),
    '/easnf debug did not finish: ' .. debugReply)
assert(Chat('debug all'):find('EllesmereUI bag borders: on', 1, true), '/easnf debug all did not finish')
local reply = Chat('edge 2')
assert(reply:find('Borders set to solid (normal).', 1, true)
    and A.SkinBorderSetting('NaowhForever', 'window') == 'manual'
    and A.SkinBorderSetting('NaowhForever', 'hud') == 'manual'
    and A.GetBorderConfig('NaowhForever', 'hud').texture == 'solid',
    '/easnf edge did not set the manual border: ' .. reply)
assert(Chat(''):find('window border manual (solid, normal)', 1, true)
    and Chat(''):find('HUD border manual (solid, normal)', 1, true),
    'status does not name the manual borders')
assert(Chat(''):find('/easnf edge [window|hud] default | windows | off', 1, true) and not Chat(''):find('nfeui', 1, true),
    'help names an old command')
local offReply = Chat('edge hud off')
assert(offReply:find('turned off', 1, true)
    and A.SkinBorderSetting('NaowhForever', 'hud') == 'off'
    and A.SkinBorderSetting('NaowhForever', 'window') == 'manual',
    '/easnf edge hud off leaked or failed')
local winReply = Chat('edge hud windows')
assert(winReply:find('EllesmereUI Windows', 1, true)
    and A.SkinBorderSetting('NaowhForever', 'hud') == 'blizzWin'
    and A.SkinBorderSetting('NaowhForever', 'window') == 'manual',
    '/easnf edge hud windows leaked to window border')
local defReply = Chat('edge default')
assert(defReply:find('inherit their global default', 1, true)
    and A.SkinBorderSetting('NaowhForever', 'window') == 'default'
    and A.SkinBorderSetting('NaowhForever', 'hud') == 'default',
    '/easnf edge default failed')

-- Reset to Defaults clears Naowh's settings and manual borders without touching EllesmereUI
-- border toggles, Debug Mode, or other skins' switches.
T = dofile('tests/support.lua'); Setup(T)
OtherNaowhSkinDB = nil
local function ManualSet()
    return {mode = 'manual', texture = 'pixels', thickness = 'heavy', px = '6px', r = 0.2, g = 0.3, b = 0.4, a = 0.5,
        classColor = false, offX = 2, behind = true}
end
EUIAdditionalSkinningDB = {debug = true, euiBags = false, skins = {Altoholic = false},
    naowh = {borderAlpha = 40}, borders = {skins = {NaowhForever = ManualSet()}, hudSkins = {NaowhForever = ManualSet()}}}
optionState = CaptureOptions()
local resetConfirm
EllesmereUI.ShowConfirmPopup = function(_, spec) resetConfirm = spec end
A = T.Load()
T.Fire('ADDON_LOADED', T.ADDON)
local buttons = BuildSkinSettings(optionState, 'Naowh Forever')
local function Unrelated()
    local db = EUIAdditionalSkinningDB
    return db.debug == true and db.euiBags == false and db.skins.Altoholic == false
end
local cfg = A.Naowh.Config:Get()
assert(not buttons['Enable All'] and not buttons['Disable All'], 'removed bulk buttons still shown')
assert(A.SkinBorderSetting('NaowhForever', 'window') == 'manual' and A.SkinBorderSetting('NaowhForever', 'hud') == 'manual',
    'saved Naowh border overrides not read')
buttons['Reset to Defaults'].action()
assert(resetConfirm and resetConfirm.onConfirm, 'Reset to Defaults did not ask for confirmation')
resetConfirm.onConfirm()
assert(A.SkinBorderSetting('NaowhForever', 'window') == 'default' and A.SkinBorderSetting('NaowhForever', 'hud') == 'default'
    and cfg.borderAlpha == A.Naowh.Config.DEFAULTS.borderAlpha and A.GetBorderConfig('NaowhForever', 'hud').texture ~= 'pixels',
    'Reset to Defaults kept a Naowh setting or the manual border')
assert(Unrelated(), 'Reset to Defaults changed the EllesmereUI borders, Debug Mode or a skin switch')

-- Segmented Parts.Tabs switch outside a Naowh window (e.g., Character Panel Beast / All Stats):
-- gets ONE shared outer window border and a vertical seam divider below it instead of per-button borders.
do
    T = dofile('tests/support.lua'); Setup(T)
    OtherNaowhSkinDB = nil
    EUIAdditionalSkinningDB = nil
    local styledTargets, divTargets, hideSecond = {}, {}, false
    EllesmereUI.ApplyBorderStyle = function(target) styledTargets[target] = true end
    local naowh = Naowh()
    function naowh.Border(frame)
        local edge = T.Frame('Frame', frame); edge.shown = true
        return {_frame = edge, SetColor = function() end}
    end
    naowh.Shared.Parts = {
        Backdrop = function(frame) return setmetatable({frame = frame, gradient = T.Texture(frame)}, {__index = {Paint = function() end}}) end,
        HudBackdrop = function(frame) return {frame = frame, border = naowh.Border(frame)} end,
        Tabs = function(parent)
            local bar = T.Frame('Frame', parent)
            bar.width, bar.height = 180, 26
            local b1, b2 = T.Frame('Button', bar), T.Frame('Button', bar)
            b1.width, b1.height = 90, 26; b2.width, b2.height = 90, 26
            b1.border = naowh.Border(b1); b2.border = naowh.Border(b2)
            if hideSecond then b2.shown = false end
            bar.border = naowh.Border(bar)
            bar.buttons = {b1, b2}
            return bar
        end,
        PaintTabs = function() end,
    }
    NaowhForever = naowh
    local LoadedA = T.Load()
    T.Fire('ADDON_LOADED', T.ADDON)
    T.loaded.NaowhForever = true
    T.Fire('ADDON_LOADED', 'NaowhForever')
    DispatchNaowh(T)
    T.Fire('PLAYER_LOGIN'); T.Flush()
    local origDiv = LoadedA.ApplyConfiguredDividerV
    LoadedA.ApplyConfiguredDividerV = function(f, ...) divTargets[f] = true; return origDiv(f, ...) end
    local charHost = T.Frame('Frame', UIParent)
    local switchBar = naowh.Shared.Parts.Tabs(charHost)
    T.Flush()
    local b1, b2 = switchBar.buttons[1], switchBar.buttons[2]
    assert(not styledTargets[b1] and not styledTargets[b2] and not styledTargets[switchBar],
        'segmented switch buttons received individual borders instead of a shared outer hull')
    assert(b1.border._frame.alpha == 0 and b2.border._frame.alpha == 0 and switchBar.border._frame.alpha == 0,
        'segmented switch native borders stayed opaque')
    local hostStyled, sepDivided = 0, 0
    for _, child in ipairs(switchBar.children) do
        if styledTargets[child] then hostStyled = hostStyled + 1 end
        if divTargets[child] then sepDivided = sepDivided + 1 end
    end
    assert(hostStyled == 1 and sepDivided == 1, 'expected one outer border host and one vertical divider, got ' .. hostStyled .. ' / ' .. sepDivided)
    -- A hidden button gets no divider: only shown buttons are counted.
    hideSecond = true
    local oneShown = naowh.Shared.Parts.Tabs(charHost)
    T.Flush()
    local hiddenDivided = 0
    for _, child in ipairs(oneShown.children) do if divTargets[child] then hiddenDivided = hiddenDivided + 1 end end
    assert(hiddenDivided == 0, 'a hidden segment got a divider')
end

print('PASS: Naowh load order, factory wrappers, saved settings, unified cog, manual borders, HUD/window cases, EUI borders, commands and scoped bulk actions')
