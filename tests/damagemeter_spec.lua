-- Damage meter card (Integrations/DamageMeter): off costs nothing; Show Solo / Show Everywhere;
-- Hide EllesmereUI Damage Meters through their own toggle; drawing after and in a fight (secret
-- numbers); coalesced redraws; In a Fight with its fade; the record; threat and its tab; the
-- look; Unlock Mode; settings and their options.
local T = dofile('tests/support.lua')

-- The game -------------------------------------------------------------------------------------
local SECRET = 777.25 -- a number the fake client treats as secret
issecretvalue = function(v) return v == SECRET end
local group, raid, pet, now = false, false, false, 100
IsInGroup = function() return group end
IsInRaid = function() return raid end
GetNumGroupMembers = function() return group and 2 or 0 end
UnitIsUnit = function(a, b) return a == b end
UnitExists = function(u)
    if u == 'pet' then return pet end
    if u == 'party1' then return group end
    return u == 'player' or u == 'target'
end
UnitClass = function() return 'Hunter', 'HUNTER' end
UnitLevel = function() return 60 end
UnitCanAttack = function(_, u) return u == 'target' end
UnitClassification = function() return 'elite' end
UnitCreatureType = function() return 'Beast' end
UnitHealth = function() return 50 end
UnitHealthMax = function() return 100 end
UnitAffectingCombat = function() return T.combat end
UnitDetailedThreatSituation = function(u)
    if u == 'player' then return true, 3, 100 end
    if u == 'pet' then return false, 1, 60 end
end
GetTime = function() return now end
BreakUpLargeNumbers = function(n) return tostring(n) end
AbbreviateNumbers = function(n) return tostring(n) end
SetPortraitTexture = function(tex, unit) tex.portrait = unit end
C_Spell = {GetSpellName = function(id) return 'Spell' .. id end, GetSpellTexture = function(id) return 1000 + id end}
GameTooltip = {SetOwner = function() end, AddLine = function() end, Show = function() end, Hide = function() end}
UIParent = T.Frame('Frame', nil, 'UIParent')

Enum = {DamageMeterSessionType = {Current = 1, Overall = 0}, DamageMeterType = {DamageDone = 0, DamageTaken = 2}}
local meter = {
    fights = {{sessionID = 5, name = 'Boar', durationSeconds = 20}},
    total = 900, dps = 45.67, taken = 120,
    spells = {{spellID = 1, totalAmount = 600}, {spellID = 2, totalAmount = 300, creatureName = 'Wolf'}},
}
local function Session(_, kind)
    if kind == Enum.DamageMeterType.DamageTaken then
        return {combatSources = {{isLocalPlayer = true, totalAmount = meter.taken}}}
    end
    return {combatSources = {{isLocalPlayer = false, totalAmount = 5}, {isLocalPlayer = true, totalAmount = meter.total, amountPerSecond = meter.dps}}}
end
local function Source() return {combatSpells = meter.spells} end
C_DamageMeter = {
    GetAvailableCombatSessions = function() return meter.fights end,
    GetCombatSessionFromType = Session, GetCombatSessionFromID = Session,
    GetCombatSessionSourceFromType = Source, GetCombatSessionSourceFromID = Source,
    GetSessionDurationSeconds = function() return 30 end,
}

-- EllesmereUI and its damage meters ------------------------------------------------------------
local unlock, toggles = {}, 0
local dmSettings = {barHeight = 22, fontSize = 13, showClassColor = true, barBgAlpha = 0.3, barBgR = 0.1, barBgG = 0.2, barBgB = 0.3,
    bgR = 0.02, bgG = 0.03, bgB = 0.04, bgAlpha = 0.8}
local dm = {_toggleHidden = false, EDM = {DB = function() return dmSettings end},
    _dmInternals = {GetBarTexturePath = function() return 'dm-bar' end}}
dm.ToggleDMWindows = function() toggles = toggles + 1; dm._toggleHidden = not dm._toggleHidden end
EllesmereUI = {
    _ModuleNS = {EllesmereUIDamageMeters = dm},
    GetAccentColor = function() return 0.1, 0.8, 0.6 end,
    GetClassColor = function() return {r = 0.67, g = 0.83, b = 0.45} end,
    GetFontPath = function(key) return 'font-' .. key end,
    GetFontOutlineFlag = function() return 'OUTLINE' end,
    MakeUnlockElement = function(opts) return opts end,
    RegisterUnlockElements = function(self, list) assert(self == EllesmereUI); unlock[#unlock + 1] = list[1] end,
}

EUIAdditionalSkinningDB = {}
local ns = T.Load()
local K, D, R, O = ns.Meter.Kit, ns.Meter.Data, ns.Meter.Runtime, ns.Meter.Options
local function Card() return _G.EUIAdditionalSkinningMeterCard end
local function Listening(event)
    for _, f in ipairs(T.events) do if f.registered[event] then return true end end
    return false
end

-- Off by default: no frames, no meter events, EllesmereUI's meters untouched.
T.Fire('PLAYER_LOGIN'); T.Flush()
assert(Card() == nil and #unlock == 0 and not Listening('DAMAGE_METER_COMBAT_SESSION_UPDATED') and toggles == 0,
    'the card built or listened while off')
assert(EUIAdditionalSkinningDB.meter == nil, 'settings written while untouched')
local hideRow = O.HideRow()
assert(hideRow.disabled() and hideRow.disabledTooltip():find('Damage Meter Card') and hideRow.getValue() == false,
    'Hide EllesmereUI Damage Meters clickable while the card is off')

-- On (solo, Show Solo): built, placed, in Unlock Mode, listening; the hide option is clickable.
O.CardRow().setValue(true); T.Flush()
local card = Card()
assert(card and card:IsShown() and EUIAdditionalSkinningDB.meter.on == true, 'card not shown solo after switching on')
assert(#unlock == 1 and unlock[1].key == R.UNLOCK_KEY and unlock[1].getFrame() == card and unlock[1].noResize,
    'card not registered in Unlock Mode')
assert(card.points[1][1] == R.HOME[1] and card.points[1][4] == R.HOME[3], 'card not at its home spot')
assert(Listening('DAMAGE_METER_COMBAT_SESSION_UPDATED') and Listening('GROUP_ROSTER_UPDATE'), 'shown card not listening')
-- Defaults (as on the options page): Hide EllesmereUI Damage Meters on, threat over the card.
assert(K.DEFAULTS.hideEUI == true and K.DEFAULTS.threatPos == 'top' and K.DEFAULTS.threatCombat == true and K.DEFAULTS.mode == 'solo'
    and K.DEFAULTS.width == 260 and K.DEFAULTS.skills == 5, 'defaults changed')
assert(not hideRow.disabled() and hideRow.getValue() == true and dm._toggleHidden == true and toggles == 1,
    'hide option locked, or meters not hidden by default once the card is on')
assert(EUIAdditionalSkinningDB.meter.hideEUI == nil, 'default hide stored')
-- Switched off by hand: they come back; on again: hidden.
hideRow.setValue(false); T.Flush()
assert(dm._toggleHidden == false and EUIAdditionalSkinningDB.meter.hideEUI == false, 'hide off: meters not back or not stored')
assert(card.fill.color[1] == 0.02 and card.fill.color[4] == 0.8, 'card fill not the damage meter window fill')

-- After a fight: the fight's enemy, the you / pet split, the total, the skills (the pet's in its
-- colour), "Fight over" and the gauge; the rows follow EllesmereUI's meter.
local enemy, split = card.enemy, card.split
assert(enemy.name.text == 'Boar' and enemy.time.text == '0:20' and enemy.hit.text == 'Hit you for 120', 'enemy line wrong')
assert(split.maxVal == 900 and split.val == 600 and split.you.amount.text == '600', 'you / pet split wrong')
assert(card.total.text:find('Total  900') and card.pill.text.text:find('Fight over  0:20') and card.pill.text.text:find('45.7 DPS'),
    'total or fight-over line wrong')
local function SkillRows()
    local list = {}
    for _, child in ipairs(card.children) do
        if child.icon and child.bar and child:IsShown() then list[#list + 1] = child end
    end
    return list
end
local skills = SkillRows()
assert(#skills == 2 and skills[1].name.text == 'Spell1' and skills[1].amount.text:find('67%%') and skills[1].icon.path == 1001,
    'skill rows wrong')
assert(skills[1].height == 22 and skills[1].name.size == 13 and skills[1].bar:GetStatusBarTexture().path == 'dm-bar',
    'skill rows do not follow EllesmereUI meter row height, text size and texture')
assert(skills[1].bar.barColor[1] == 0.67 and skills[2].bar.barColor[1] == ns.Palette.TONES.pet[1], 'skill colours wrong')
assert(skills[1].bar.back.color[1] == 0.1 and skills[1].bar.back.color[4] == 0.3, 'empty part not the meter bar background')

-- Own look: the card's settings instead.
K.Set('follow', false); K.Set('rowHeight', 30); K.Set('barColor', 'accent'); R.Apply(); T.Flush()
skills = SkillRows()
assert(skills[1].height == 30 and skills[1].bar:GetStatusBarTexture().path == K.FLAT and skills[1].bar.barColor[2] == 0.8,
    'own look not used')
K.Set('follow', true); K.Set('rowHeight', nil); K.Set('barColor', nil); R.Apply(); T.Flush()
assert(EUIAdditionalSkinningDB.meter.follow == nil and EUIAdditionalSkinningDB.meter.rowHeight == nil, 'defaults stored')

-- Hide EllesmereUI Damage Meters with Show Solo: hidden solo, back in a group (card away), hidden
-- again solo. Only their own toggle is used.
hideRow.setValue(true); T.Flush()
assert(dm._toggleHidden == true and toggles == 3 and EUIAdditionalSkinningDB.meter.hideEUI == nil, 'meters not hidden solo')
group = true; T.Fire('GROUP_ROSTER_UPDATE'); T.Flush()
assert(dm._toggleHidden == false and not card:IsShown(), 'group: meters not back, or card still shown')
assert(not Listening('DAMAGE_METER_COMBAT_SESSION_UPDATED') and Listening('GROUP_ROSTER_UPDATE'),
    'hidden card still listens to the meter, or stopped listening for the group')
group = false; T.Fire('GROUP_ROSTER_UPDATE'); T.Flush()
assert(dm._toggleHidden == true and card:IsShown(), 'solo again: meters not hidden or card not back')
-- Their own hotkey or a profile swap shows them: the next group change puts our choice back.
dm._toggleHidden = false; T.Fire('PLAYER_ENTERING_WORLD'); T.Flush()
assert(dm._toggleHidden == true, 'meters not hidden again after their toggle was reset')

-- Show Everywhere: card and hidden meters in a group too.
K.Set('mode', 'everywhere'); R.Apply(); group = true; T.Fire('GROUP_ROSTER_UPDATE'); T.Flush()
assert(card:IsShown() and dm._toggleHidden == true, 'Show Everywhere: card or hide wrong in a group')
group = false; T.Fire('GROUP_ROSTER_UPDATE'); T.Flush()

-- In a fight: the fight face; numbers redraw coalesced into one delayed draw; secret numbers go
-- straight to SetFormattedText and the skills wait.
T.combat = true; T.Fire('PLAYER_REGEN_DISABLED'); T.Flush()
assert(not enemy:IsShown() and card.big:IsShown() and card.duel:IsShown() and not card.skills:IsShown(), 'fight face wrong')
assert(card.duel.them.name.text == 'Tester' and card.duel.you.dmg.text == '120', 'duel wrong')
assert(Listening('UNIT_HEALTH'), 'duel health not followed in a fight')
meter.dps, meter.total = SECRET, SECRET
local since = #T.delays
T.Fire('DAMAGE_METER_COMBAT_SESSION_UPDATED'); T.Fire('DAMAGE_METER_COMBAT_SESSION_UPDATED'); T.Fire('DAMAGE_METER_CURRENT_SESSION_UPDATED')
assert(#T.delays == since + 1 and T.delays[#T.delays] == R.REDRAW_DELAY, 'meter events not coalesced into one delayed redraw')
T.Flush()
assert(card.big.dps.text == '777.2' or card.big.dps.text == '777.3', 'secret DPS not drawn through SetFormattedText')
assert(split.you.amount.text == '' and split.maxVal == 2, 'secret numbers compared or split by hand')
meter.dps, meter.total = 45.67, 900

-- The fight ends (20 s): back to the after face; once settled, a record is kept.
now = 120; T.combat = false; T.Fire('PLAYER_REGEN_ENABLED'); T.Flush()
assert(enemy:IsShown() and not card.duel:IsShown() and not Listening('UNIT_HEALTH'), 'after face not back')
assert(EUIAdditionalSkinningDB.meter.record == 45.7 and card.gauge.record.text == 'Record 45.7', 'record not kept')
meter.dps = 30; T.combat = true; T.Fire('PLAYER_REGEN_DISABLED'); now = 140; T.combat = false; T.Fire('PLAYER_REGEN_ENABLED'); T.Flush()
assert(EUIAdditionalSkinningDB.meter.record == 45.7, 'a weaker fight replaced the record')
-- A fight shorter than ten seconds sets no record, however strong.
meter.dps, meter.fights[1].durationSeconds = 99, 5
T.combat = true; T.Fire('PLAYER_REGEN_DISABLED'); T.combat = false; T.Fire('PLAYER_REGEN_ENABLED'); T.Flush()
assert(EUIAdditionalSkinningDB.meter.record == 45.7, 'a fight under ten seconds set the record')
meter.fights[1].durationSeconds = 20
meter.dps = 45.67
R.ResetRecord()
assert(EUIAdditionalSkinningDB.meter.record == nil, 'Reset Best DPS kept the record')

-- The picker: a past fight picked stays until the next fight.
D.state.chosen = 5
assert(D.Read().fight.sessionID == 5, 'picked fight not read')

-- Threat with the meters hidden: out in a fight with a pet, the tab under it; a click puts it away.
pet = true; T.combat = true; T.Fire('PLAYER_REGEN_DISABLED'); T.Flush()
local threat = ns.Meter.Threat
assert(threat.Shown() and threat.frame.points[1][2] == card, 'threat not out under the card')
local threatRows = {}
for _, child in ipairs(threat.frame.children) do if child.name and child:IsShown() then threatRows[#threatRows + 1] = child end end
assert(#threatRows == 2 and threatRows[1].pct.text == '100%' and threatRows[1].mine.color[4] == threat.MINE_ALPHA, 'threat rows wrong')
local tab
for _, f in ipairs(UIParent.children) do if f.glyph then tab = f end end
assert(tab and tab:IsShown() and tab.points[1][2] == threat.frame, 'threat tab not under the threat')
tab.scripts.OnClick(tab)
assert(not threat.Shown() and tab.points[#tab.points][2] == card, 'tab click did not put threat away')
tab.scripts.OnClick(tab)
-- Position: over the card at its width; beside it at its width with the top (Top) or the bottom
-- (Bottom) edges lined up. The tab follows: on the threat meter's outer edge (upright on the sides),
-- and on the card's same edge while threat is put away.
local gap, width = threat.GAP, K.Width()
local function TabAt(pos, over)
    local place, p = R.TAB_PLACES[pos], tab.points[#tab.points]
    local upright = place[3] ~= 0
    assert(#tab.points == 1 and p[1] == place[1] and p[2] == over and p[3] == place[2]
        and p[4] == place[3] * R.TAB_GAP and p[5] == place[4] * R.TAB_GAP, pos .. ': tab not on the right edge')
    assert(tab.width == (upright and R.TAB_H or R.TAB_W) and tab.height == (upright and R.TAB_W or R.TAB_H), pos .. ': tab size wrong')
end
local function At(pos)
    K.Set('threatPos', pos); R.Apply(); T.Flush()
    local f = threat.frame
    assert(threat.Shown(), pos .. ': threat hidden')
    TabAt(pos, f)
    tab.scripts.OnClick(tab)
    assert(not threat.Shown(), pos .. ': tab did not put threat away')
    TabAt(pos, card)
    tab.scripts.OnClick(tab)
    return f.points, f.width
end
local points = At('top')
assert(#points == 2 and points[1][1] == 'BOTTOMLEFT' and points[1][3] == 'TOPLEFT' and points[1][5] == gap
    and points[2][1] == 'BOTTOMRIGHT' and points[2][3] == 'TOPRIGHT', 'Top: not over the card at its width')
local expect = {leftTop = {'TOPRIGHT', 'TOPLEFT', -gap}, leftBottom = {'BOTTOMRIGHT', 'BOTTOMLEFT', -gap},
    rightTop = {'TOPLEFT', 'TOPRIGHT', gap}, rightBottom = {'BOTTOMLEFT', 'BOTTOMRIGHT', gap}}
for pos, e in pairs(expect) do
    local pts, w = At(pos)
    assert(#pts == 1 and pts[1][1] == e[1] and pts[1][2] == card and pts[1][3] == e[2] and pts[1][4] == e[3] and pts[1][5] == 0
        and w == width, pos .. ': edges not lined up with the card, or width not the card width')
end
K.Set('width', 300); R.Apply(); T.Flush()
assert(threat.frame.width == 300, 'side threat did not follow the card width')
K.Set('width', nil); K.Set('threatPos', 'sideways'); R.Apply(); T.Flush()
assert(threat.frame.points[1][1] == 'BOTTOMLEFT' and threat.frame.points[1][3] == 'TOPLEFT', 'unknown position not back to the default, Top')
TabAt('top', threat.frame)
K.Set('threatPos', 'bottom'); R.Apply(); T.Flush()
assert(threat.frame.points[1][1] == 'TOPLEFT' and threat.frame.points[1][3] == 'BOTTOMLEFT', 'Bottom: not under the card')
TabAt('bottom', threat.frame)
K.Set('threatPos', nil)
T.combat = false; T.Fire('PLAYER_REGEN_ENABLED'); T.Flush()
-- Show on Combat (on by default): the fight opened it whatever its state; after it, back as before.
assert(not threat.Shown(), 'threat not back to its hidden state after the fight')
local function Fight(body)
    T.combat = true; T.Fire('PLAYER_REGEN_DISABLED'); T.Flush()
    if body then body() end
    T.combat = false; T.Fire('PLAYER_REGEN_ENABLED'); T.Flush()
end
tab.scripts.OnClick(tab) -- shown by hand out of a fight
Fight(function() assert(threat.Shown(), 'Show on Combat: not shown in the fight') end)
assert(threat.Shown(), 'threat shown before the fight not shown after it')
tab.scripts.OnClick(tab)
assert(not threat.Shown(), 'tab did not hide it out of a fight')
-- Off: only the button shows or hides it, and it stays as left across fights.
K.Set('threatCombat', false); R.Apply(); T.Flush()
Fight(function()
    assert(not threat.Shown(), 'Show on Combat off: threat opened by the fight')
    tab.scripts.OnClick(tab)
    assert(threat.Shown(), 'Show on Combat off: tab did not show it in a fight')
end)
assert(threat.Shown(), 'Show on Combat off: threat put away when the fight ended')
Fight(function() assert(threat.Shown(), 'Show on Combat off: threat closed by the next fight') end)
tab.scripts.OnClick(tab)
assert(not threat.Shown() and EUIAdditionalSkinningDB.meter.threatCombat == false, 'tab did not hide it, or option not stored')
K.Set('threatCombat', nil)
K.Set('threat', false); R.Apply(); T.Flush()
assert(not threat.Active() and not tab:IsShown(), 'Show Threat Meter off still shows the tab')
pet = false

-- In a Fight: away out of a fight, back in one, then the fade after it (its start delay is the
-- wait) and away when it ends.
K.Set('show', 'auto'); K.Set('hideAfter', 7); R.Apply(); T.Flush()
assert(not card:IsShown() and Listening('PLAYER_REGEN_DISABLED') and not Listening('DAMAGE_METER_RESET'),
    'In a Fight: shown or listening out of a fight')
T.combat = true; T.Fire('PLAYER_REGEN_DISABLED'); T.Flush()
assert(card:IsShown(), 'In a Fight: not shown in a fight')
T.combat = false; T.Fire('PLAYER_REGEN_ENABLED'); T.Flush()
assert(card:IsShown() and card.fade.playing and card.fadeOut.delay == 7, 'no fade with its wait after the fight')
card.fade:Finish()
assert(not card:IsShown() and card:GetAlpha() == 1, 'card not away after the fade')
K.Set('show', nil); K.Set('hideAfter', nil); R.Apply(); T.Flush()

-- Settings: Width, Skills Shown, gauge and duel switches apply at once.
K.Set('width', 300); K.Set('skills', 1); K.Set('gauge', false); R.Apply(); T.Flush()
assert(card.width == 300 and #SkillRows() == 1 and not card.gauge:IsShown(), 'width, skills or gauge setting not applied')
K.Set('width', 9999); ns.Meter.Card.Relayout(); ns.Meter.Card.Draw()
assert(card.width == K.MAX_W, 'width not clamped')

-- Reset to Defaults keeps the switch and the spot.
K.Set('pos', {point = 'TOP', relPoint = 'TOP', x = 1, y = -2})
local reset
for _, section in ipairs(O.Sections()) do
    for _, row in ipairs(section.rows) do if row.label == 'Reset to Defaults' then reset = row end end
end
reset.action()
local saved = EUIAdditionalSkinningDB.meter
assert(saved.on == true and saved.pos.point == 'TOP' and saved.width == nil and saved.hideEUI == nil, 'reset lost the switch or spot, or kept settings')
assert(card.points[#card.points][1] == 'TOP', 'saved spot not applied')
assert(dm._toggleHidden == true, 'reset did not bring back the default: meters hidden where the card shows')

-- Unlock Mode: save and clear the spot.
unlock[1].savePos(nil, 'BOTTOM', 'BOTTOM', 5, 6)
assert(EUIAdditionalSkinningDB.meter.pos.point == 'BOTTOM' and unlock[1].loadPos().x == 5, 'Unlock Mode spot not saved')
unlock[1].clearPos()
assert(EUIAdditionalSkinningDB.meter.pos == nil, 'Unlock Mode spot not cleared')

-- The options: three-dot sections, hidden rows, the hide toggle's locks.
local sections = O.Sections()
assert(sections[1].title == 'DAMAGE METER CARD' and sections[3].title == 'LOOK' and sections[4].stackLast, 'option sections wrong')
for _, row in ipairs(sections[1].rows) do assert(not row.key and not tostring(row.label):find('Threat') and row.label ~= 'Position' and row.label ~= 'Show on Combat', 'threat setting left in DAMAGE METER CARD') end
local byLabel = {}
for _, section in ipairs(sections) do for _, row in ipairs(section.rows) do byLabel[row.label] = row end end
assert(byLabel['Seconds Shown After a Fight'].hidden() and byLabel['Row Height'].hidden() and byLabel.Position.hidden() == false
    and sections[2].title == 'THREAT METER CARD' and not sections[2].hidden() and byLabel['Show Threat Meter'].hidden == nil,
    'rows for other choices not hidden, or the threat section hidden by default')
K.Set('hideEUI', false)
assert(sections[2].hidden(), 'threat section shown with EllesmereUI meters not hidden')
K.Set('hideEUI', nil)
byLabel.Show.set('solo')
assert(K.Get('mode') == 'solo' and EUIAdditionalSkinningDB.meter.mode == nil, 'Show not stored as a difference')

-- Off again: meters back, card away, nothing meter-related listening; the hide option locked.
hideRow.setValue(true); T.Flush()
assert(dm._toggleHidden == true, 'meters not hidden before switching off')
O.CardRow().setValue(false); T.Flush()
assert(dm._toggleHidden == false and not card:IsShown() and not Listening('GROUP_ROSTER_UPDATE') and not Listening('DAMAGE_METER_RESET'),
    'switching off left meters hidden, the card shown or events registered')
assert(hideRow.disabled() and hideRow.getValue() == false, 'hide option clickable with the card off')
-- The master switch locks both.
O.CardRow().setValue(true)
EUIAdditionalSkinningDB.disabled = true
assert(O.CardRow().disabled() and hideRow.disabled() and not R.On(), 'master switch does not lock the card')
EUIAdditionalSkinningDB.disabled = nil

-- Without EllesmereUI Damage Meters: the hide option is locked; the card still works.
EllesmereUI._ModuleNS.EllesmereUIDamageMeters = nil
assert(hideRow.disabled() and hideRow.disabledTooltip():find('EllesmereUI Damage Meters'), 'hide option not locked without the meters')
R.Apply(); T.Flush()
assert(card:IsShown() and card.fill.color[4] == K.PANEL_ALPHA, 'card without the meters lost its panel')
-- /eas names the meter internals only while that addon is loaded.
assert(not table.concat(ns.EUI.MissingInternals(), ','):find('DamageMeters'), 'meter internals reported missing while the addon is not loaded')
T.loaded.EllesmereUIDamageMeters = true
local missing = table.concat(ns.EUI.MissingInternals(), ',')
assert(missing:find('ToggleDMWindows') and missing:find('EDM.DB') and missing:find('GetBarTexturePath'), 'missing meter internals not reported')

assert(#T.tickers == 0, 'a repeating timer was started')
print('PASS: damage meter card: off costs nothing, Show Solo / Everywhere, EllesmereUI meters hidden through their toggle and given back, after/in-fight faces, secret numbers, coalesced redraws, record, threat and tab, In a Fight fade, look, Unlock Mode, settings and options')
